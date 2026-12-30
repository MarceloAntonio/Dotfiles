pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".." as Shell
import "../bar" as DesktopBar
import "Geometry.js" as Geometry

Scope {
    id: root
    property bool enabled: false
    property var csd: []
    property var pins: []
    property var origins: ({})      // minimizadas: endereço -> workspace de origem
    property var all: []            // todas as janelas, de baixo para cima
    property var hidden: ({})       // barrinha escondida: uma peça ou foto está no lugar da janela
    property var veiled: ({})       // janelas reais invisíveis agora; renovadas na trava do mac.lua
    property var saved: ({})        // geometria antes de maximizar ou encaixar: endereço -> {g, at}
    property var parked: ({})       // geometria das minimizadas
    property var ghosts: ({})
    property var closing: ({})
    property var known: null
    property var actors: []
    property var layers: ({})
    property var drag: null
    property string zone: ""
    property string zoneScreen: ""
    property string hovered: ""     // endereço:botão
    property var icons: ({})
    property var active: ({})       // monitor -> workspace; do clients.py, porque o Quickshell às vezes atrasa
    property var travel: null       // troca de workspace em andamento: {name, from, to, fs, moving, then}
    property var nextStop: null
    property bool mission: false    // Mission Control aberto
    property var spaces: ({})       // tela cheia em espaço próprio: endereço -> {ws, g, on}

    readonly property var screens: Hyprland.monitors.values.map(m => ({id: m.id, name: m.name, x: m.x, y: m.y, w: m.width / m.scale, h: m.height / m.scale, ws: active[m.name] ?? m.activeWorkspace?.name ?? ""}))
    readonly property var focused: all.find(w => w.f === 0) ?? null
    readonly property string focusName: focused ? appName(focused.c) : ""

    function put(map, k, v) { const n = Object.assign({}, map); if (v === undefined) delete n[k]; else n[k] = v; return n; }
    function lua(code) { Hyprland.dispatch("function() " + code + " end"); }
    function screenOf(name) { return screens.find(s => s.name === name) ?? null; }
    function find(a) { return all.find(w => w.a === a) ?? null; }
    function hasBar(w) { return w.c !== "" && !csd.includes(w.c.toLowerCase()); }
    function normal(w) { return w.c !== "" && w.w >= 120 && w.h >= 80; }
    // Janelas visíveis de um monitor, já com {bar}. Com tela cheia no workspace não há nada a desenhar.
    function windowsOn(name) {
        const s = screenOf(name);
        if (!s) return [];
        if (all.some(w => w.fs && w.ws === s.ws)) return [];
        // inclui a janela do monitor vizinho que invade este
        const list = all.filter(w => w.ws === s.ws || (!w.fs && onScreen(w) && w.x < s.x + s.w && w.x + w.w > s.x && w.y - Geometry.TITLE < s.y + s.h && w.y + w.h > s.y));
        return list.map(w => Object.assign({}, w, {bar: hasBar(w) && normal(w), fixed: !normal(w)}));
    }
    function originScreen(a) {
        const ws = Number(origins[a] ?? 0);
        return Quickshell.screens.find(s => DesktopBar.BarState.workspaceIds(s.name).includes(ws))?.name ?? Quickshell.screens[0]?.name ?? "";
    }
    function minimizedOn(name) { return all.filter(w => w.ws === "special:mac" && originScreen(w.a) === name); }
    function handle(a) { return Hyprland.toplevels.values.find(t => "0x" + String(t.address).replace(/^0x/, "") === a)?.wayland ?? null; }
    function decorated(w) { return Object.assign({}, w, {bar: hasBar(w) && normal(w)}); }
    function appName(cls) { return cls.toLowerCase() === "org.gnome.nautilus" ? Shell.Theme.tr("Arquivos", "Files") : DesktopEntries.heuristicLookup(cls)?.name ?? cls; }
    function iconOf(cls) { if (/^(com\.)?spotify/i.test(cls)) return Qt.resolvedUrl("spotify.svg");   // o do tema é um PNG pequeno, borrado
        return icons[DesktopEntries.heuristicLookup(cls)?.icon || cls] ?? icons["application-default-icon"] ?? ""; }

    // --- estado em disco
    function toggle() { if (!backend.running) backend.exec(["python3", Quickshell.shellDir + "/mac/backend.py", enabled ? "off" : "on"]); }
    function store(kind, value) { Quickshell.execDetached(["python3", Quickshell.shellDir + "/mac/backend.py", kind, JSON.stringify(value)]); }
    // várias janelas de uma vez viram uma gravação só: são processos separados e a mais velha poderia vencer
    Timer { id: saveOrigins; interval: 80; onTriggered: root.store("origins", root.origins) }
    function receive(text) {
        try {
            const s = JSON.parse(text);
            csd = s.csd; pins = s.pins; origins = s.origins;
            if (enabled !== s.enabled) { reset(); enabled = s.enabled; }
        } catch (e) { console.warn("Modo Mac: estado inválido", e); }
    }
    function reset() {
        actors.forEach(o => o.destroy()); actors = [];
        for (const a in ghosts) ghosts[a]?.destroy();
        ghosts = {}; hidden = {}; veiled = {}; saved = {}; parked = {}; closing = {}; known = null; all = []; drag = null; zone = ""; mission = false; spaces = {}; travel = null; nextStop = null; active = {}; swept = {}; carried = "";
    }
    Process { id: backend; stdout: StdioCollector { onStreamFinished: root.receive(text) } }
    Process { running: true; command: ["python3", Quickshell.shellDir + "/mac/backend.py", "status"]; stdout: StdioCollector { onStreamFinished: root.receive(text) } }
    Process {
        id: clients
        running: root.enabled
        command: ["python3", "-u", Quickshell.shellDir + "/mac/clients.py"]
        stdout: SplitParser { onRead: line => { try { const d = JSON.parse(line); if (JSON.stringify(d.active) !== JSON.stringify(root.active)) root.active = d.active; root.update(d.windows); root.follow(d.cursor); } catch (e) { console.warn("Modo Mac:", e); } } }
        onExited: if (root.enabled) revive.restart()
    }
    Timer { id: revive; interval: 1000; onTriggered: if (root.enabled) clients.running = true }
    readonly property string iconNames: JSON.stringify(["application-default-icon", ...new Set([...pins, ...all.map(w => w.c)].filter(c => c).map(c => DesktopEntries.heuristicLookup(c)?.icon || c))].sort())
    onIconNamesChanged: iconDelay.restart()
    Timer { id: iconDelay; interval: 120; onTriggered: { if (!root.enabled) return; if (iconProcess.running) restart(); else iconProcess.exec(["python3", Quickshell.shellDir + "/bar/icons.py", root.iconNames]); } }
    onEnabledChanged: { iconDelay.restart(); DesktopBar.BarState.spaceHook = enabled ? id => root.goSpace(id) : null; }
    Process { id: iconProcess; stdout: StdioCollector { onStreamFinished: { try { root.icons = Object.assign({}, root.icons, JSON.parse(text).icons); } catch (e) { console.warn("Modo Mac: ícones", e); } } } }

    // --- mudanças nas janelas
    function update(list) {
        all = list;
        const ids = list.map(w => w.a);
        if (known === null) lua("Mac.recover()");
        else list.filter(w => !known.includes(w.a)).forEach(w => Qt.callLater(born, w));
        known = ids;
        for (const a in closing) if (!ids.includes(a)) {
            const o = ghosts[a];
            closing = put(closing, a, undefined);
            if (o) { o.done.connect(() => dropGhost(a)); o.vanish(); }
        }
        for (const a in spaces) {
            const w = list.find(w => w.a === a), s = spaces[a];
            if (w?.fs && !s.on) spaces = put(spaces, a, Object.assign({}, s, {on: true}));
            else if (s.on && !w?.fs) leaveSpace(a, w);
        }
        for (const a in saved) if (!ids.includes(a)) saved = put(saved, a, undefined);
        for (const a in origins) if (!ids.includes(a)) { origins = put(origins, a, undefined); saveOrigins.restart(); }
        for (const a in ghosts) if (!ids.includes(a) && ghosts[a]?.mode !== "close") dropGhost(a);
    }
    function onScreen(w) { return screens.some(s => s.ws === w.ws); }

    // --- trava: tudo que está invisível precisa ser renovado
    function veil(a) { veiled = put(veiled, a, true); lua("Mac.hide('" + a + "')"); }
    function unveil(a) { veiled = put(veiled, a, undefined); lua("Mac.show('" + a + "')"); }
    Timer { interval: 500; repeat: true; running: Object.keys(root.veiled).length > 0; onTriggered: root.lua(Object.keys(root.veiled).map(a => "Mac.renew('" + a + "')").join("; ")) }

    // --- peça única
    Component { id: actorC; Actor {} }
    function actor(w) {
        const o = actorC.createObject(root, {win: w, source: handle(w.a), minY: topLimit(w, w.x + w.w / 2, w.y)});
        actors = [...actors, o];
        return o;
    }
    function topLimit(w, x, y) { return (Geometry.screenAt(screens, x, Math.max(0, y))?.y ?? 0) + Geometry.BAR + (w.bar ? Geometry.TITLE : 0) + 2; }
    function dropActor(o) { actors = actors.filter(q => q !== o); o.destroy(30); }
    // A ordem importa: 1) a cópia aparece por cima; 2) a janela real some; 3) só então algo se move.
    function takeOver(o, then) { o.shown = true; stepC.createObject(root, {steps: [[36, () => { hidden = put(hidden, o.win.a, true); veil(o.win.a); }], [20, then]]}); }
    // Na volta: a real vai para o lugar ainda invisível, aparece, e só então a cópia sai.
    function handBack(o, g) {
        const a = o.win.a;
        place(a, g);
        stepC.createObject(root, {steps: [[60, () => unveil(a)], [60, () => { hidden = put(hidden, a, undefined); dropActor(o); }]]});
    }
    Component {
        id: stepC
        Timer {
            id: step
            property var steps
            property int at: 0
            interval: steps[at]?.[0] ?? 1
            running: true
            repeat: true
            onTriggered: { const f = steps[at][1]; if (at + 1 >= steps.length) { stop(); f(); destroy(); } else { at++; f(); } }
        }
    }
    function place(a, g) {
        const w = find(a), from = w ? screens.find(s => s.id === w.m) : null, to = Geometry.screenAt(screens, g.x + g.w / 2, g.y + 10) ?? from;
        const move = to && from && to.name !== from.name ? "hl.dispatch(hl.dsp.window.move({ workspace = '" + to.ws + "', follow = false, window = 'address:" + a + "' })); " : "";
        lua("Mac.quiet(function() " + move + "Mac.place('" + a + "', " + [g.x, g.y, g.w, g.h].map(Math.round).join(", ") + ") end)" + (move ? "; Mac.raise('" + a + "')" : ""));
    }
    function raise(a) { lua("Mac.raise('" + a + "')"); }
    function glide(w, g, ms) {
        const o = actor(w);
        o.prepared.connect(() => { if (!o.ready) { dropActor(o); place(w.a, g); } else takeOver(o, () => send(o, g, ms)); });
    }
    function send(o, g, ms) {
        if (g.w >= o.gw && g.h >= o.gh) place(o.win.a, g);   // crescendo: o conteúdo novo é revelado
        o.arrived.connect(() => handBack(o, g));
        o.to(g, ms);
    }
    function born(w) {
        if (!onScreen(w) || !normal(w) || w.fs) { lua("Mac.show('" + w.a + "')"); return; }
        w = decorated(w);
        const top = topLimit(w, w.x + w.w / 2, w.y), g = w.y < top ? Object.assign({}, w, {y: top}) : w;
        const o = actor(g);
        hidden = put(hidden, w.a, true);
        veiled = put(veiled, w.a, true);
        o.prepared.connect(() => {
            if (!o.ready) { dropActor(o); hidden = put(hidden, w.a, undefined); unveil(w.a); return; }
            raise(w.a);
            o.arrived.connect(() => handBack(o, g));
            o.open();
        });
    }

    // --- maximizar e encaixar
    function restoreGeometry(w) {
        const s = saved[w.a];
        return s && Math.abs(s.at.x - w.x) < 5 && Math.abs(s.at.y - w.y) < 5 ? s.g : null;
    }
    function remember(a, g, at) { saved = put(saved, a, {g: {x: g.x, y: g.y, w: g.w, h: g.h}, at: at}); }
    function targetFor(w, zone, s) { return Geometry.target(zone, s, w.bar ? Geometry.TITLE : 0); }
    function snap(w, zone) {
        w = decorated(w);
        const s = screens.find(s => s.id === w.m);
        if (!s || hidden[w.a]) return;
        raise(w.a);
        const old = restoreGeometry(w), g = targetFor(w, zone, s);
        if (old && zone === "max") { saved = put(saved, w.a, undefined); glide(w, old, 300); }
        else { remember(w.a, old ?? w, g); glide(w, g, 300); }
    }

    // --- mouse: mover e redimensionar (coordenadas globais)
    function press(w, x, y, edge) {
        if (drag || hidden[w.a]) return;
        raise(w.a);
        const o = actor(w), g = {win: w, px: x, py: y, edge: edge, moved: false, taken: false, live: false, held: false, o: o};
        o.roams = !edge; o.cx = x; o.cy = y; o.frac = (x - w.x) / w.w; o.dy = y - w.y;
        drag = g;
        o.prepared.connect(() => {
            if (drag !== g || !o.ready) return;
            g.taken = true;
            takeOver(o, () => { g.live = true; if (drag === g) { if (g.moved) grab(g); } else finish(g); });
        });
    }
    function grab(g) {
        if (g.held || !g.live) return;
        g.held = true;
        if (g.edge) { stretch(g); return; }
        g.o.follow = true;
        const old = restoreGeometry(g.win);
        if (!old) return;
        g.old = old;       // estava encaixada: encolhe sob o cursor
        saved = put(saved, g.win.a, undefined);
        g.o.shrink(old.w, old.h, 220);
        g.later = stepC.createObject(root, {steps: [[230, () => { g.later = null; lua("hl.dispatch(hl.dsp.window.resize({ x = " + old.w + ", y = " + old.h + ", window = 'address:" + g.win.a + "' }))"); }]]});
    }
    function stretch(g) {
        const n = Geometry.resized(g.win, g.edge, g.o.cx - g.px, g.o.cy - g.py, g.o.minY);
        g.o.gx = n.x; g.o.gy = n.y; g.o.gw = n.w; g.o.gh = n.h;
        g.size = n;
        if (!pace.running) pace.start();
    }
    Timer { id: pace; interval: 16; onTriggered: { const g = root.drag; if (g?.size) root.lua("Mac.place('" + g.win.a + "', " + [g.size.x, g.size.y, g.size.w, g.size.h].map(Math.round).join(", ") + ")"); } }
    function motion(x, y) {
        const g = drag;
        if (!g) return;
        if (!g.moved) { if (Math.hypot(x - g.px, y - g.py) < (g.edge ? 2 : 6)) return; g.moved = true; }
        g.o.cx = x; g.o.cy = y;
        if (g.edge) { if (g.held) stretch(g); else grab(g); return; }
        const s = Geometry.screenAt(screens, x, y);
        if (s) g.o.minY = s.y + Geometry.BAR + g.o.title + 2;
        if (g.o.failed) place(g.win.a, {x: x - g.o.frac * g.win.w, y: Math.max(g.o.minY, y - g.o.dy), w: g.win.w, h: g.win.h});
        else grab(g);
        zoneScreen = s?.name ?? "";
        zone = s ? Geometry.zone(s, x, y) : "";
    }
    function drop() {
        const g = drag;
        if (!g) return;
        g.zone = zone; g.screen = screenOf(zoneScreen);
        drag = null; zone = "";
        if (!g.taken) dropActor(g.o);
        else if (g.live) finish(g);   // senão, takeOver termina quando a troca acabar
    }
    function finish(g) {
        if (g.moved && !g.held) grab(g);
        if (!g.held) { handBack(g.o, g.win); return; }
        const o = g.o;
        if (g.edge) { saved = put(saved, g.win.a, undefined); handBack(o, g.size); return; }
        g.later?.destroy();
        const size = g.old ?? g.win;
        const free = {x: o.x - (size.w - o.w) * o.frac, y: o.y, w: size.w, h: size.h};
        o.freeze();
        if (g.zone && g.screen) { const t = targetFor(g.win, g.zone, g.screen); remember(g.win.a, free, t); send(o, t, 260); }
        else if (g.old && Math.abs(o.gw - size.w) > 1) send(o, free, 120);
        else handBack(o, free);
    }

    // --- apps com barra própria: quem arrasta é o Hyprland; o mac.lua avisa quando começa (carry) e quando solta (dropped)
    property string carried: ""
    property int lastDrop: 0        // os avisos são processos separados: um carry atrasado não pode reabrir a prévia
    function follow(c) {
        if (!carried || drag) return;
        const s = Geometry.screenAt(screens, c[0], c[1]);
        zoneScreen = s?.name ?? "";
        zone = s ? Geometry.zone(s, c[0], c[1]) : "";
    }
    // c: cursor; from: onde a janela estava antes do arraste; at: onde foi solta
    function dropped(a, c, from, at) {
        carried = "";
        if (!drag) zone = "";
        const found = find(a), s = Geometry.screenAt(screens, c.x, c.y);
        if (!found || !s || hasBar(found) || !normal(found) || found.fs || hidden[a] || (from.x === at.x && from.y === at.y)) return;
        const w = decorated(Object.assign({}, found, at)), old = restoreGeometry(Object.assign({}, w, from)), size = old ?? w;
        const free = {x: c.x - (c.x - w.x) / w.w * size.w, y: Math.max(topLimit(w, c.x, c.y), w.y), w: size.w, h: size.h};
        const z = Geometry.zone(s, c.x, c.y);
        if (z) { const t = targetFor(w, z, s); remember(a, free, t); glide(w, t, 260); }
        else if (old) { saved = put(saved, a, undefined); glide(w, free, 160); }   // estava encaixada: volta ao tamanho de antes
    }

    // --- fechar e minimizar
    function layerFor(w) { return layers[screens.find(s => s.id === w.m)?.name] ?? null; }
    function dropGhost(a) { ghosts[a]?.destroy(); ghosts = put(ghosts, a, undefined); hidden = put(hidden, a, undefined); }
    function photograph(w, layer, then) {
        ghosts[w.a]?.destroy();
        const o = layer.photograph(w, handle(w.a));
        ghosts = put(ghosts, w.a, o);
        o.ready.connect(ok => then(o, ok));
    }
    function close(w) {
        w = decorated(w);
        const layer = layerFor(w), end = () => lua("hl.dispatch(hl.dsp.window.close({ window = 'address:" + w.a + "' }))");
        if (!layer || !onScreen(w) || hidden[w.a]) { end(); return; }
        photograph(w, layer, (o, ok) => {
            if (!ok) { end(); dropGhost(w.a); return; }
            closing = put(closing, w.a, true);   // antes de fechar: para as capturas desta janela
            end();
            // o app pode pedir confirmação e continuar aberto
            stepC.createObject(root, {steps: [[4000, () => { if (closing[w.a]) { closing = put(closing, w.a, undefined); dropGhost(w.a); } }]]});
        });
    }
    function minimize(w) {
        if (w.ws === "special:mac" || hidden[w.a] || w.fs) return;
        w = decorated(w);
        const layer = layerFor(w);
        const go = () => {
            origins = put(origins, w.a, w.ws);
            saveOrigins.restart();
            parked = put(parked, w.a, {x: w.x, y: w.y, w: w.w, h: w.h});
            lua("Mac.quiet(function() hl.dispatch(hl.dsp.window.move({ workspace = 'special:mac', follow = false, window = 'address:" + w.a + "' })) end)");
        };
        if (!layer || !onScreen(w)) { go(); return; }
        photograph(w, layer, (o, ok) => {
            if (!ok) { dropGhost(w.a); go(); return; }
            hidden = put(hidden, w.a, true);
            o.goal = layer.nextGoal();
            o.minimize();
            stepC.createObject(root, {steps: [[34, go]]});   // só tira a janela depois que a foto está na tela
        });
    }
    function restore(w, output) {
        const s = screenOf(output) ?? screens[0], o = ghosts[w.a], layer = layers[s.name], g = parked[w.a];
        if (o?.busy) return;
        const show = () => {
            origins = put(origins, w.a, undefined);
            saveOrigins.restart();
            lua("Mac.quiet(function() hl.dispatch(hl.dsp.window.move({ workspace = '" + s.ws + "', follow = false, window = 'address:" + w.a + "' }))"
                + (g ? "; Mac.place('" + w.a + "', " + [g.x, g.y, g.w, g.h].map(Math.round).join(", ") + ")" : "; hl.dispatch(hl.dsp.window.center({ window = 'address:" + w.a + "' }))") + " end); Mac.raise('" + w.a + "')");
        };
        if (!o || !g || !layer) { dropGhost(w.a); show(); return; }
        hidden = put(hidden, w.a, true);
        o.goal = layer.goalOf(w.a);
        o.done.connect(() => { show(); stepC.createObject(root, {steps: [[90, () => dropGhost(w.a)]]}); });
        o.restore();
    }

    // --- mostrar a mesa: minimiza o que está à vista nos dois monitores; de novo, traz de volta só o que isto minimizou
    property var swept: ({})        // endereço -> estava em foco
    function toggleDesktop() {
        if (!enabled || mission || travel || drag || actors.length || Object.values(ghosts).some(o => o?.busy)) return;
        const seen = all.filter(w => onScreen(w) && normal(w) && !w.fs);
        if (seen.length) {
            for (const w of seen) { swept = put(swept, w.a, w.f === 0); minimize(w); }
            return;
        }
        // de baixo para cima, para o empilhamento voltar igual
        const back = all.filter(w => swept[w.a] !== undefined && w.ws === "special:mac" && screens.some(s => s.ws === origins[w.a]));
        const front = back.find(w => swept[w.a]);
        for (const w of back) { swept = put(swept, w.a, undefined); restore(w, originScreen(w.a)); }
        if (front) stepC.createObject(root, {steps: [[720, () => raise(front.a)]]});   // o gênio leva 520 ms
    }

    // --- Mission Control
    function missionWindows(ws) { return all.filter(w => w.ws === ws && normal(w)).map(w => w.fs ? Object.assign({}, w, {bar: false}) : decorated(w)); }
    property bool missionKeys: false   // o Mission está com o teclado
    onMissionChanged: missionKeys = mission
    function toggleMission() { if (mission) openSpace(0); else if (!drag && !actors.length) mission = true; }
    // Ao receber o teclado de volta, o Hyprland foca a última janela e pula para o workspace dela.
    // Por isso: 1) devolve o teclado; 2) só então foca o destino; 3) fecha.
    function leaveMission(then) {
        if (!mission || !missionKeys) return;
        missionKeys = false;
        stepC.createObject(root, {steps: [[70, then], [50, () => { then(); mission = false; }]]});
    }
    function choose(a) { leaveMission(() => raise(a)); }
    // id 0: fica no workspace atual
    function openSpace(id) {
        if (id) { goSpace(id); return; }
        const to = Number(screenOf(Hyprland.focusedMonitor?.name)?.ws ?? 0);
        const go = () => { if (to > 0) lua("Mac.quiet(function() hl.dispatch(hl.dsp.focus({ workspace = " + to + " })) end)"); };
        leaveMission(go);
    }
    // Troca de workspace: cópias das duas áreas deslizam lado a lado, cada janela com a sua barrinha, e a troca real
    // acontece por baixo. then roda na chegada.
    function goSpace(id, then) {
        if (travel) { nextStop = {id: id, then: then}; return; }
        const s = screens.find(s => DesktopBar.BarState.workspaceIds(s.name).includes(id)), to = String(id);
        const go = () => lua("Mac.quiet(function() hl.dispatch(hl.dsp.focus({ workspace = " + id + " })) end)");
        if (!s || s.ws === to || !layers[s.name] || drag || actors.length) {
            if (mission) leaveMission(go); else go();
            if (then) then();
            return;
        }
        const wasMission = mission;
        missionKeys = false;
        travel = {name: s.name, from: s.ws, to: to, fs: all.some(w => w.fs && (w.ws === s.ws || w.ws === to)), moving: false, then: then, go: () => { go(); mission = false; if (wasMission) stepC.createObject(root, {steps: [[50, go]]}); }};
        noShow.restart();
    }
    // A troca real só acontece com a cena de cópias já na tela (o Mission conta os quadros); antes disso o destino piscaria.
    function depart() {
        const t = travel;
        if (!t || t.moving) return;
        noShow.stop();
        travel = Object.assign({}, t, {moving: true});
        t.go();
    }
    Timer { id: noShow; interval: 500; onTriggered: root.depart() }   // monitor apagado não desenha quadros
    function arrived() {
        const t = travel, n = nextStop;
        travel = null; nextStop = null;
        if (t?.then) t.then();
        if (n) goSpace(n.id, n.then);
    }
    function goBeside(step) {
        const name = Hyprland.focusedMonitor?.name, ids = DesktopBar.BarState.visibleWorkspaces(name), i = ids.indexOf(Number(screenOf(name)?.ws));
        if (ids.length > 1) goSpace(ids[(i + step + ids.length) % ids.length]);
    }
    function sendTo(a, id) { lua("Mac.quiet(function() hl.dispatch(hl.dsp.window.move({ workspace = '" + id + "', follow = false, window = 'address:" + a + "' })) end)"); }

    // --- tela cheia em espaço próprio: vai para um workspace vazio e volta ao sair
    // ponytail: a origem fica só na memória; se o Quickshell reiniciar no meio, a janela sai da tela cheia onde está
    function ownSpace(w) {
        const full = "hl.dispatch(hl.dsp.window.fullscreen({ mode = 'fullscreen', action = 'toggle', window = 'address:" + w.a + "' }))";
        if (w.fs) { lua(full); return; }
        const s = screens.find(s => s.id === w.m);
        if (!s || hidden[w.a]) return;
        const id = DesktopBar.BarState.workspaceIds(s.name).find(i => String(i) !== s.ws && !all.some(v => v.ws === String(i)));
        if (id !== undefined) spaces = put(spaces, w.a, {ws: w.ws, g: {x: w.x, y: w.y, w: w.w, h: w.h}, on: false});
        lua("Mac.quiet(function() " + (id === undefined ? "" : "hl.dispatch(hl.dsp.window.move({ workspace = '" + id + "', follow = false, window = 'address:" + w.a + "' }))") + " end)");
        const enter = () => lua("Mac.quiet(function() hl.dispatch(hl.dsp.focus({ window = 'address:" + w.a + "' })); " + full + " end)");
        if (id === undefined) enter(); else goSpace(id, enter);
    }
    function leaveSpace(a, w) {
        const s = spaces[a];
        spaces = put(spaces, a, undefined);
        if (!w) { goSpace(Number(s.ws)); return; }   // fechou em tela cheia
        lua("Mac.quiet(function() hl.dispatch(hl.dsp.window.move({ workspace = '" + s.ws + "', follow = false, window = 'address:" + a + "' })); Mac.place('" + a + "', " + [s.g.x, s.g.y, s.g.w, s.g.h].join(", ") + ") end)");
        goSpace(Number(s.ws), () => raise(a));
    }

    // --- dock
    function dockItems(output) {
        const key = c => c.toLowerCase(), minis = minimizedOn(output), open = [...new Set(all.filter(w => normal(w)).map(w => key(w.c)))];
        const apps = pins.map(p => ({key: key(p), id: p, name: appName(p), icon: iconOf(p), open: open.includes(key(p)), pinned: true}));
        for (const c of open) if (!apps.some(p => p.key === c)) { const w = all.find(w => key(w.c) === c); apps.push({key: c, id: w.c, name: appName(w.c), icon: iconOf(w.c), open: true, pinned: false}); }
        const launcher = {key: "launcher", name: Shell.Theme.tr("Aplicativos", "Applications"), icon: Qt.resolvedUrl("arch.svg"), launcher: true};   // sempre o primeiro
        return [launcher, ...apps, ...minis.map(w => ({key: w.a, name: w.t, icon: iconOf(w.c), w: w}))];
    }
    function launch(item) { if (item.launcher) { Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/launcher.sh"]); return; } const e = DesktopEntries.heuristicLookup(item.id); if (e) e.execute(); }
    function pick(item, output) {
        if (mission) { leaveMission(() => {}); stepC.createObject(root, {steps: [[140, () => pick(item, output)]]}); return; }
        if (item.w) { restore(item.w, output); return; }
        const mine = all.filter(w => w.c.toLowerCase() === item.key).sort((a, b) => a.f - b.f), shown = mine.filter(w => w.ws !== "special:mac");
        if (shown.length) raise(shown[0].f === 0 && shown.length > 1 ? shown[shown.length - 1].a : shown[0].a);
        else if (mine.length) restore(mine[0], output);
        else launch(item);
    }
    function togglePin(item) {
        if (item.w) return;
        pins = item.pinned ? pins.filter(p => p.toLowerCase() !== item.key) : [...pins, item.id];
        store("pins", pins);
    }
    function key(action) {
        if (enabled && action === "mission") { toggleMission(); return "ok"; }
        const w = focused;
        if (!enabled || !w) return "sem janela";
        if (action === "close") close(w);
        else if (action === "minimize") minimize(w);
        else if (action === "zoom") { if (w.fs) ownSpace(w); else snap(w, "max"); }
        else return "ação desconhecida";
        return "ok";
    }
    function go(where) {
        if (!enabled) return "desligado";
        if (where === "next") goBeside(1); else if (where === "prev") goBeside(-1); else if (/^([1-9]|10)$/.test(where)) goSpace(Number(where)); else return "área inválida";
        return "ok";
    }
    // teclas de trocar de área: "mac <número> <destino>", do mac.lua
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "custom") return;
            if (event.data === "mac desktop") { root.toggleDesktop(); return; }
            const max = /^mac max (0x[0-9a-f]+)$/.exec(event.data), w = max ? root.find(max[1]) : null;
            if (w) { root.snap(w, "max"); return; }
            const m = /^mac (\d+) (\w+)$/.exec(event.data);
            if (m && root.go(m[2]) === "ok") root.lua("Mac.ack = " + m[1]);
        }
    }
    IpcHandler {
        target: "mac"
        function toggle(): string { root.toggle(); return "ok"; }
        function go(where: string): string { return root.go(where); }
        function key(action: string): string { return root.key(action); }
        function carry(address: string, serial: int): void { if (serial > root.lastDrop) root.carried = address; }
        function dropped(address: string, serial: int, cx: int, cy: int, fx: int, fy: int, x: int, y: int): void { root.lastDrop = serial; root.dropped(address, {x: cx, y: cy}, {x: fx, y: fy}, {x: x, y: y}); }
        function minimize(address: string): void { const w = root.find(address); if (w) root.minimize(w); }
        function status(): string {
            return JSON.stringify({enabled: root.enabled, screens: root.screens, windows: root.all.length, hidden: Object.keys(root.hidden), veiled: Object.keys(root.veiled),
                actors: root.actors.length, ghosts: Object.keys(root.ghosts), saved: root.saved, origins: root.origins, focus: root.focusName, dragging: !!root.drag, mission: root.mission, travel: !!root.travel, spaces: root.spaces, dock: Object.keys(root.layers).reduce((m, n) => root.put(m, n, root.layers[n].dockDrop), {}), zone: root.zone});
        }
        // roteiro de testes: mesmo caminho do mouse
        function press(address: string, x: int, y: int, edge: string): void { const w = root.find(address); if (w) root.press(root.decorated(w), x, y, edge === "-" ? "" : edge); }
        function motion(x: int, y: int): void { root.motion(x, y); }
        function drop(): void { root.drop(); }
        function act(address: string, action: string): void { const w = root.find(address); if (!w) return; if (action === "restore") root.restore(w, root.originScreen(address)); else if (action === "close") root.close(w); else if (action === "minimize") root.minimize(w); else if (action === "space") root.ownSpace(w); else if (action === "choose") root.choose(address); else root.snap(w, action); }
        function open(workspace: int): void { if (workspace >= 0 && workspace <= 10) root.openSpace(workspace); }
        function send(address: string, workspace: int): void { root.sendTo(address, workspace); }
    }
}
