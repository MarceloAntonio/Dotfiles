import QtQuick
// Janela + barrinha em movimento como UMA peça (coordenadas globais). Cada monitor a desenha com um ActorView
// enquanto a janela real fica invisível: assim não há duas coisas para dessincronizar.
QtObject {
    id: c
    property var win                     // {a, x, y, w, h, t, bar}
    property var source
    property int title: win.bar ? 30 : 0
    property real gx: win.x
    property real gy: win.y
    property real gw: win.w
    property real gh: win.h
    // seguindo o cursor: frac é o ponto da largura em que a janela foi pega
    property bool follow: false
    property bool roams: false           // arrastada pelo mouse: pode cruzar para o outro monitor
    property real cx: 0
    property real cy: 0
    property real frac: 0
    property real dy: 0
    property real minY: 0
    property bool ready: false
    property bool failed: false
    property bool shown: false
    property real fade: 1
    property real zoom: 1
    signal prepared()
    signal arrived()
    readonly property real x: Math.round(follow ? cx - frac * gw : gx)
    readonly property real y: Math.round(follow ? Math.max(minY, cy - dy) : gy)
    readonly property real w: Math.round(gw)
    readonly property real h: Math.round(gh)
    function captured() { if (!ready && !failed) first.start(); }
    function to(g, ms) {
        for (const [a, v] of [[a1, g.x], [a2, g.y], [a3, g.w], [a4, g.h]]) { a.to = v; a.duration = ms; }
        move.restart();
    }
    function shrink(w, h, ms) { s1.to = w; s2.to = h; s1.duration = s2.duration = ms; size.restart(); }
    function open() { shown = true; pop.restart(); }
    function freeze() { size.stop(); const p = {x: x, y: y}; follow = false; gx = p.x; gy = p.y; }
    property var first: Timer { interval: 20; onTriggered: if (!c.failed && !c.ready) { c.ready = true; c.prepared(); } }
    property var giveUp: Timer { interval: 400; running: true; onTriggered: if (!c.ready) { c.failed = true; c.prepared(); } }
    property var move: ParallelAnimation {
        onFinished: c.arrived()
        NumberAnimation { id: a1; target: c; property: "gx"; easing.type: Easing.InOutCubic }
        NumberAnimation { id: a2; target: c; property: "gy"; easing.type: Easing.InOutCubic }
        NumberAnimation { id: a3; target: c; property: "gw"; easing.type: Easing.InOutCubic }
        NumberAnimation { id: a4; target: c; property: "gh"; easing.type: Easing.InOutCubic }
    }
    property var size: ParallelAnimation {
        NumberAnimation { id: s1; target: c; property: "gw"; easing.type: Easing.OutCubic }
        NumberAnimation { id: s2; target: c; property: "gh"; easing.type: Easing.OutCubic }
    }
    property var pop: ParallelAnimation {
        onFinished: c.arrived()
        NumberAnimation { target: c; property: "zoom"; from: 0.78; to: 1; duration: 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: c; property: "fade"; from: 0; to: 1; duration: 170 }
    }
}
