pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "Geometry.js" as Geometry

// Tudo que o modo Mac desenha num monitor. A camada cobre a tela, mas só recebe cliques nas barrinhas, bordas e dock.
PanelWindow {
    id: deck   // não chamar de "layer": todo Item tem uma propriedade com esse nome
    required property string outputName
    readonly property var area: MacState.screenOf(outputName) ?? ({x: 0, y: 0, w: width, h: height, ws: ""})
    readonly property var windows: MacState.windowsOn(outputName)
    readonly property bool covered: MacState.all.some(w => w.fs === 2 && w.ws === area.ws)
    readonly property bool tucked: windows.some(w => w.ws === area.ws && Geometry.fills(area, w))
    readonly property real dockDrop: dock.drop
    readonly property var frags: Geometry.fragments(windows, MacState.hidden)
    readonly property var edges: Geometry.borders(windows, MacState.hidden)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "qs-mac"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Component.onCompleted: MacState.layers = MacState.put(MacState.layers, outputName, deck)
    Component.onDestruction: if (MacState.layers[outputName] === deck) MacState.layers = MacState.put(MacState.layers, outputName, undefined)

    Component { id: genieC; Genie {} }
    function photograph(w, source) {
        return genieC.createObject(stage, {w: Object.assign({}, w, {x: w.x - area.x, y: w.y - area.y}), source: source, bh: w.bar ? Geometry.TITLE : 0, slow: MacState.slow, goal: nextGoal()});
    }
    function nextGoal() { return Qt.point(dock.nextCenter(), height - 60); }
    function goalOf(key) { return Qt.point(dock.centerOf(key), height - 60); }

    mask: Region { regions: [...edgeMasks.instances, ...barMasks.instances, dockHit] }
    BackgroundEffect.blurRegion: Region { regions: [...barGlass.instances, ...actorGlass.instances, dockGlass] }
    Region { id: dockHit; x: dock.visible ? dock.pl : 0; y: deck.height - dock.hitArea.height; width: dock.visible ? dock.pr - dock.pl : 0; height: dock.hitArea.height }
    Region { id: dockGlass; x: dock.visible ? dock.pl : 0; y: deck.height - 70 + dock.drop; width: dock.visible ? dock.pr - dock.pl : 0; height: 64; radius: 18 }
    Variants {
        id: barMasks
        model: deck.frags.map(f => ({x: f.r.x - deck.area.x, y: f.r.y - deck.area.y, w: f.r.w, h: Math.min(f.r.h, f.win.y - f.r.y)})).filter(r => r.h > 0)
        Region { required property var modelData; x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h }
    }
    // o vidro acompanha a curva de cima da barrinha e entra só nas pontas que os Corners preenchem
    Variants {
        id: barGlass
        model: deck.frags.map(f => ({x: f.r.x - deck.area.x, y: f.r.y - deck.area.y, w: f.r.w, h: f.r.h, l: f.r.x === f.win.x && f.r.y < f.win.y - 20, r: f.r.x + f.r.w === f.win.x + f.win.w && f.r.y < f.win.y - 20, body: f.win.y - f.r.y}))
        Region {
            id: glass
            required property var modelData
            readonly property int c: Geometry.CORNER
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            topLeftRadius: modelData.l ? c : 0; topRightRadius: modelData.r ? c : 0
            Region { intersection: Intersection.Subtract; x: glass.x; y: glass.y + glass.modelData.body; width: glass.width; height: Math.max(0, glass.height - glass.modelData.body); topLeftRadius: glass.modelData.l ? glass.c : 0; topRightRadius: glass.modelData.r ? glass.c : 0 }
        }
    }
    Variants {
        id: edgeMasks
        model: deck.edges.map(f => ({x: f.r.x - deck.area.x, y: f.r.y - deck.area.y, w: f.r.w, h: f.r.h})).filter(r => r.y >= Geometry.BAR)
        Region { required property var modelData; x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h }
    }
    Variants {
        id: actorGlass
        model: MacState.actors
        Region {
            required property var modelData
            readonly property bool on: !!modelData && modelData.shown && modelData.fade === 1 && modelData.zoom === 1
            x: on ? modelData.x - deck.area.x : 0; y: on ? modelData.y - modelData.title - deck.area.y : 0
            width: on ? modelData.w : 0; height: on ? modelData.h + modelData.title : 0; radius: 10
        }
    }

    // prévia do encaixe, atrás da janela que está sendo arrastada
    Rectangle {
        readonly property bool on: MacState.zone !== "" && MacState.zoneScreen === deck.outputName
        property var t: ({x: 0, y: 0, w: 0, h: 0})
        readonly property string zone: on ? MacState.zone : ""
        onZoneChanged: if (zone) { const g = Geometry.target(zone, deck.area); t = {x: g.x - deck.area.x, y: g.y - deck.area.y, w: g.w, h: g.h}; }
        x: t.x; y: t.y - Geometry.TITLE; width: t.w; height: t.h + Geometry.TITLE
        radius: 12; color: "#40ffffff"; border.color: "#80ffffff"
        opacity: on ? 1 : 0; scale: on ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
    // um recorte por pedaço visível de barrinha
    Repeater {
        model: deck.frags.length
        Item {
            id: piece
            required property int index
            readonly property var f: deck.frags[index] ?? null
            readonly property var w: f?.win ?? null
            readonly property string address: w?.a ?? ""
            visible: !!f
            clip: true
            x: (f?.r.x ?? 0) - deck.area.x; y: (f?.r.y ?? 0) - deck.area.y; width: f?.r.w ?? 0; height: f?.r.h ?? 0
            Corners { x: (piece.w?.x ?? 0) - deck.area.x - piece.x; y: (piece.w?.y ?? 0) - deck.area.y - piece.y; width: piece.w?.w ?? 0; height: piece.w?.h ?? 0
                source: MacState.handle(piece.address); opacity: piece.w?.f === 0 ? 1 : 0.95 }
            TitleBar {
                x: (piece.w?.x ?? 0) - deck.area.x - piece.x; y: (piece.w?.y ?? 0) - deck.area.y - Geometry.TITLE - piece.y; width: piece.w?.w ?? 0
                text: piece.w?.t ?? ""; focused: piece.w?.f === 0
                hot: MacState.hovered.startsWith(piece.address + ":") ? Number(MacState.hovered.split(":")[1]) : -1
            }
        }
    }
    Repeater {
        model: ScriptModel { values: MacState.actors }
        Loader {
            id: slot
            required property var modelData
            // existe nos dois monitores desde o começo, para a imagem já estar pronta ao cruzar a divisa; só o que a peça toca captura ao vivo
            active: !!modelData
            sourceComponent: Component { ActorView { actor: slot.modelData; originX: deck.area.x; originY: deck.area.y
                near: x < deck.area.w + 80 && x + width > -80 && y < deck.area.h + 80 && y + height > -80 } }
        }
    }
    // uma área só: o arraste sobrevive à troca dos recortes
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        function gx(e) { return e.x + deck.area.x; }
        function gy(e) { return e.y + deck.area.y; }
        property string edge: ""
        cursorShape: edge === "" ? Qt.ArrowCursor : ["l", "r"].includes(edge) ? Qt.SizeHorCursor : ["t", "b"].includes(edge) ? Qt.SizeVerCursor : ["tl", "br"].includes(edge) ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onExited: { MacState.hovered = ""; if (!MacState.drag) edge = ""; }
        onPressed: e => {
            const x = gx(e), y = gy(e), w = Geometry.hit(deck.frags, x, y);
            if (w) {
                const k = Geometry.light(w, x);
                if (k === 0) MacState.close(w);
                else if (k === 1) MacState.minimize(w);
                else if (k === 2) MacState.snap(w, "max");
                else MacState.press(w, x, y, "");
                return;
            }
            const b = Geometry.borderAt(deck.edges, x, y);
            if (b) MacState.press(b.win, x, y, b.edge);
        }
        onPositionChanged: e => {
            const x = gx(e), y = gy(e);
            if (MacState.drag) { if (e.buttons & Qt.LeftButton) MacState.motion(x, y); return; }
            const w = Geometry.hit(deck.frags, x, y), k = w ? Geometry.light(w, x) : -1;
            MacState.hovered = k >= 0 ? w.a + ":" + k : "";
            edge = w ? "" : Geometry.borderAt(deck.edges, x, y)?.edge ?? "";
        }
        onReleased: MacState.drop()
        onCanceled: { MacState.zone = ""; MacState.drop(); }
        onDoubleClicked: e => { const w = Geometry.hit(deck.frags, gx(e), gy(e)); if (w && Geometry.light(w, gx(e)) < 0) MacState.snap(w, "max"); }
    }
    Dock {
        id: dock
        visible: !deck.covered
        tucked: deck.tucked
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 160
        ghosts: MacState.ghosts
        items: MacState.dockItems(deck.outputName)
        onPicked: item => MacState.pick(item, deck.outputName)
        onPinned: item => MacState.togglePin(item)
        onLaunched: item => MacState.launch(item)
    }
    Item { id: stage; anchors.fill: parent }
}
