.pragma library
// Funções puras do modo Mac. Coordenadas globais; janela = {a, x, y, w, h}, sem contar a barrinha.
var BAR = 40, TITLE = 30, DOCK = 76, CORNER = 10, GAP = 4;

// Pedaços de r que sobram depois de tirar o.
function cut(r, o) {
    const x1 = Math.max(r.x, o.x), y1 = Math.max(r.y, o.y), x2 = Math.min(r.x + r.w, o.x + o.w), y2 = Math.min(r.y + r.h, o.y + o.h);
    if (x1 >= x2 || y1 >= y2) return [r];
    return [{x: r.x, y: r.y, w: r.w, h: y1 - r.y}, {x: r.x, y: y2, w: r.w, h: r.y + r.h - y2},
            {x: r.x, y: y1, w: x1 - r.x, h: y2 - y1}, {x: x2, y: y1, w: r.x + r.w - x2, h: y2 - y1}].filter(q => q.w > 0 && q.h > 0);
}
// Partes visíveis de cada barrinha. wins vem de baixo para cima; bar(w) diz se tem a nossa barrinha.
function fragments(wins, hidden) {
    const out = [];
    wins.forEach((w, i) => {
        if (!w.bar || hidden[w.a]) return;
        let rects = [{x: w.x, y: w.y - TITLE, w: w.w, h: TITLE + CORNER}];
        for (const o of wins.slice(i + 1)) {
            if (hidden[o.a]) continue;
            const t = o.bar ? TITLE : 0, box = {x: o.x, y: o.y - t, w: o.w, h: o.h + t};
            rects = rects.reduce((acc, r) => acc.concat(cut(r, box)), []);
        }
        rects.forEach(r => out.push({r: r, win: w}));
    });
    return out;
}
function hit(frags, x, y) {
    const f = frags.find(f => x >= f.r.x && x < f.r.x + f.r.w && y >= f.r.y && y < f.r.y + f.r.h && y < f.win.y);
    return f ? f.win : null;
}
// Botão sob o ponto: 0 fechar, 1 minimizar, 2 maximizar, -1 nenhum.
function light(w, x) { const k = Math.floor((x - w.x - 7) / 21); return x - w.x >= 7 && k < 3 ? k : -1; }
// Alvo do encaixe na tela s = {x, y, w, h}.
function target(zone, s, title) {
    const t = title === undefined ? TITLE : title;
    const y = s.y + BAR + t, h = s.h - GAP - BAR - t - DOCK, half = (s.w - 3 * GAP) / 2;
    if (zone === "max") return {x: s.x + GAP, y: y, w: s.w - 2 * GAP, h: h + DOCK};   // o dock desce
    return {x: zone === "left" ? s.x + GAP : s.x + 2 * GAP + half, y: y, w: half, h: h};
}
// A janela ocupa a tela até embaixo: o dock sai da frente.
function fills(s, w) { return w.w >= s.w - 2 * GAP - 4 && w.y + w.h >= s.y + s.h - GAP - 4; }
// Zona sob o cursor. Numa divisa entre monitores a faixa é a mesma, contada de cada lado.
function zone(s, x, y) {
    if (y < s.y + BAR) return "max";
    if (x <= s.x + 12) return "left";
    if (x >= s.x + s.w - 12) return "right";
    return "";
}
function screenAt(screens, x, y) {
    return screens.find(s => x >= s.x && x < s.x + s.w && y >= s.y && y < s.y + s.h) || null;
}
var EDGE = 6, MINW = 240, MINH = 120;
// Faixas de redimensionar em volta de cada janela (por fora, para não roubar cliques do app).
function borders(wins, hidden) {
    const out = [];
    wins.forEach((w, i) => {
        if (hidden[w.a] || w.fixed) return;
        const t = w.bar ? TITLE : 0, x = w.x, y = w.y - t, r = w.x + w.w, b = w.y + w.h, h = b - y, E = EDGE;
        const parts = [["tl", x - E, y - E, E, E], ["t", x, y - E, w.w, E], ["tr", r, y - E, E, E], ["l", x - E, y, E, h],
                       ["r", r, y, E, h], ["bl", x - E, b, E, E], ["b", x, b, w.w, E], ["br", r, b, E, E]];
        for (const [edge, px, py, pw, ph] of parts) {
            let rects = [{x: px, y: py, w: pw, h: ph}];
            for (const o of wins.slice(i + 1)) {
                if (hidden[o.a]) continue;
                const ot = o.bar ? TITLE : 0;
                rects = rects.reduce((acc, q) => acc.concat(cut(q, {x: o.x, y: o.y - ot, w: o.w, h: o.h + ot})), []);
            }
            rects.forEach(q => out.push({r: q, win: w, edge: edge}));
        }
    });
    return out;
}
function borderAt(list, x, y) {
    // a janela de cima vem por último
    for (let i = list.length - 1; i >= 0; i--) { const r = list[i].r; if (x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h) return list[i]; }
    return null;
}
// Nova geometria ao puxar a borda por (dx, dy); minY impede a barrinha de entrar sob a barra de cima.
function resized(w, edge, dx, dy, minY) {
    let {x, y, w: ww, h} = w;
    if (edge.includes("l")) { const n = Math.max(MINW, ww - dx); x += ww - n; ww = n; }
    if (edge.includes("r")) ww = Math.max(MINW, ww + dx);
    if (edge.includes("t")) { const n = Math.max(MINH, Math.min(h - dy, y + h - minY)); y += h - n; h = n; }
    if (edge.includes("b")) h = Math.max(MINH, h + dy);
    return {x: x, y: y, w: ww, h: h};
}
// Mission Control: reduz as janelas para caberem todas em area, mantendo mais ou menos a posição de cada uma.
// Testa cada número de linhas e fica com a maior escala. Devolve {endereço: {x, y, s}}.
function spread(wins, area) {
    const G = 36, boxes = wins.map(w => { const t = w.bar ? TITLE : 0; return {a: w.a, w: w.w, h: w.h + t, cx: w.x + w.w / 2, cy: w.y + w.h / 2}; });
    let best = null;
    for (let n = 1; n <= boxes.length; n++) {
        const byY = boxes.slice().sort((p, q) => p.cy - q.cy || p.cx - q.cx), rows = [];
        for (let i = 0; i < n; i++) rows.push(byY.slice(Math.round(i * byY.length / n), Math.round((i + 1) * byY.length / n)).sort((p, q) => p.cx - q.cx));
        const tall = rows.map(r => Math.max(...r.map(b => b.h)));
        const s = Math.min(0.85, (area.h - G * (n - 1)) / tall.reduce((p, q) => p + q, 0), ...rows.map(r => (area.w - G * (r.length - 1)) / r.reduce((p, b) => p + b.w, 0)));
        if (!best || s > best.s) best = {s: s, rows: rows, tall: tall};
    }
    const out = {};
    if (!best) return out;
    const s = best.s;
    let y = area.y + (area.h - best.tall.reduce((p, q) => p + q, 0) * s - G * (best.rows.length - 1)) / 2;
    best.rows.forEach((r, i) => {
        let x = area.x + (area.w - r.reduce((p, b) => p + b.w, 0) * s - G * (r.length - 1)) / 2;
        for (const b of r) { out[b.a] = {x: x, y: y + (best.tall[i] - b.h) * s / 2, s: s}; x += b.w * s + G; }
        y += best.tall[i] * s + G;
    });
    return out;
}
