// Dock com ampliação, bolinha nos abertos, miniaturas; itens entram e saem crescendo
import QtQuick
import Quickshell
import ".." as Shell
Item {
  id: k
  property var items: []; property var ghosts: ({}); property color tone: Shell.Theme.titleBar
  signal picked(var item)
  signal pinned(var item)
  signal launched(var item)
  readonly property int base: 50; readonly property int pitch: 58; readonly property int pad: 8
  property var entries: []
  Component { id: entryC; QtObject { id: e
      property var o; property real grow: 0; property bool leaving: false
      property var anim: NumberAnimation { target: e; property: "grow"; duration: 340; easing.type: Easing.InOutCubic
        onFinished: if (e.leaving) { k.entries = k.entries.filter(q => q !== e); e.destroy(400); } }
      function go(v) { anim.stop(); anim.to = v; anim.start(); } } }
  property string seen: ""
  onItemsChanged: {
    const text = JSON.stringify(items);
    if (text === seen) return;   // a lista é refeita a cada movimento de janela
    seen = text;
    const first = entries.length === 0, now = entries.slice(); let changed = false;
    now.forEach(e => { const it = items.find(i => i.key === e.o.key); if (it) { e.o = it; if (e.leaving) { e.leaving = false; e.go(1); } } else if (!e.leaving) { e.leaving = true; e.go(0); } });
    items.forEach((it, i) => { if (!now.some(e => e.o.key === it.key)) { const e = entryC.createObject(k, {o: it}); { const at = it.w ? now.length : now.findIndex(q => q.o.w); now.splice(at < 0 ? now.length : at, 0, e); } if (first) e.grow = 1; else e.go(1); changed = true; } });
    if (changed) entries = now;
  }
  // recolhido, sobra uma faixa de 3 px na base da tela que o traz de volta
  property bool tucked: false
  property real drop: tucked && !over ? 90 : 0
  Behavior on drop { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
  property real mx: -1
  property string menuKey: ""   // item com o menu aberto; o dock fica parado enquanto isso
  readonly property var menuItem: entries.find(e => e.o.key === menuKey && !e.leaving)?.o ?? null
  readonly property alias menu: menu
  readonly property bool over: ma.containsMouse || menuItem !== null
  property real mag: over ? 1 : 0
  Behavior on mag { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
  readonly property var units: { let x = 0; return entries.map(e => { const r = {x: x, w: pitch * e.grow}; x += r.w; return r; }); }
  readonly property real baseW: units.length ? units[units.length - 1].x + units[units.length - 1].w : 0
  function sizeAt(i) { const d = Math.abs(mx - (units[i].x + units[i].w / 2)); return base * entries[i].grow * (1 + .6 * mag * (d < 150 ? (1 + Math.cos(Math.PI * d / 150)) / 2 : 0)); }
  readonly property var slots: {
    const s = entries.map((_, i) => sizeAt(i)), gaps = entries.map(e => (pitch - base) * e.grow), total = s.reduce((a, v, i) => a + v + gaps[i], 0);
    let x = (width - baseW) / 2 - (total - baseW) * (baseW ? Math.max(0, Math.min(1, mx / baseW)) : 0);
    return s.map((v, i) => { const r = {x: x + gaps[i] / 2, s: v, g: gaps[i]}; x += v + gaps[i]; return r; });
  }
  readonly property real pl: slots.length ? slots[0].x - pad - 4 : width / 2
  readonly property real pr: slots.length ? slots[slots.length - 1].x + slots[slots.length - 1].s + pad + 4 : width / 2
  readonly property int hot: over ? slots.findIndex(s => ma.mouseX + area.x >= s.x - 4 && ma.mouseX + area.x < s.x + s.s + 4) : -1
  function centerOf(key) { const i = entries.findIndex(e => e.o.key === key); return i < 0 ? width / 2 : slots[i].x + slots[i].s / 2; }
  function nextCenter() { return width / 2 + items.length * pitch / 2; }
  readonly property alias hitArea: area
  Rectangle { x: k.pl; width: k.pr - k.pl; y: k.height - 70 + k.drop; height: 64; radius: 18; color: k.tone }
  Repeater { model: ScriptModel { values: k.entries }
    Item { id: it
      required property var modelData; required property int index
      readonly property var o: modelData?.o ?? ({})
      readonly property var slot: k.slots[index] ?? ({x: 0, s: 0})
      readonly property var g: o.w ? k.ghosts[o.w.a] ?? null : null
      x: slot.x; width: slot.s; height: slot.s; y: k.height + k.drop - 18 - slot.s - hop - (50 - Math.min(50, slot.s)) / 2
      property real hop: 0
      SequentialAnimation { id: hopA; loops: 2
        NumberAnimation { target: it; property: "hop"; to: 22; duration: 190; easing.type: Easing.OutQuad }
        NumberAnimation { target: it; property: "hop"; to: 0; duration: 190; easing.type: Easing.InQuad } }
      Connections { target: k; function onPicked(p) { if (p.key === it.o.key && !p.w) hopA.restart(); } }
      Image { anchors.fill: parent; visible: !it.o.w || (!it.g && !it.modelData?.leaving); source: it.o.icon ?? ""; sourceSize: Qt.size(160, 160); smooth: true; asynchronous: true }
      ShaderEffectSource { visible: !!it.g; opacity: it.g && !it.g.busy ? 1 : 0; anchors.centerIn: parent
        sourceItem: it.g?.picture ?? null; live: false; smooth: true; mipmap: true
        width: parent.width; height: it.g ? parent.width * it.g.fullH / it.g.w.w : 0
        Behavior on opacity { NumberAnimation { duration: 100 } }
        Image { anchors { right: parent.right; bottom: parent.bottom; margins: -3 } width: parent.width * .42; height: width; source: it.o.icon ?? ""; sourceSize: Qt.size(64, 64) } }
      Rectangle { width: 4; height: 4; radius: 2; color: "#ccffffff"; x: (parent.width - 4) / 2; y: parent.height + it.hop + 4
        opacity: it.o.open ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
      Rectangle { visible: k.hot === it.index && !k.menuItem; anchors.horizontalCenter: parent.horizontalCenter; y: -34; width: lb.width + 20; height: 25; radius: 8; color: k.tone
        Text { id: lb; anchors.centerIn: parent; text: it.o.name ?? ""; textFormat: Text.PlainText; elide: Text.ElideRight; width: Math.min(implicitWidth, 260); color: "#f5f5f5"; font.family: Shell.Theme.font; font.pixelSize: 12 } }
    } }
  Item { id: area; x: k.pl; width: k.pr - k.pl; height: k.over ? 104 : k.tucked ? 3 : 70; y: k.height - height
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      function track() { const g = mouseX + area.x, i = k.slots.findIndex(s => g < s.x + s.s + s.g / 2); const n = i < 0 ? k.slots.length - 1 : i, s = k.slots[n], u = k.units[n]; if (s && s.s > 0) k.mx = u.x + u.w * Math.max(0, Math.min(1, (g - s.x + s.g / 2) / (s.s + s.g))); }
      onEntered: if (!k.menuItem) track()
      onPositionChanged: if (!k.menuItem) track()
      onClicked: e => {
        if (k.menuItem) { k.menuKey = ""; track(); return; }
        if (k.hot < 0 || k.entries[k.hot].leaving) return;
        const o = k.entries[k.hot].o;
        if (e.button === Qt.RightButton) k.menuKey = o.w || o.launcher ? "" : o.key; else if (e.button === Qt.MiddleButton) k.launched(o); else k.picked(o);
      } } }
  Rectangle { id: menu
    readonly property bool open: k.menuItem !== null
    property bool pinned: false; property real at: 0
    onOpenChanged: if (open) { pinned = k.menuItem.pinned; at = k.centerOf(k.menuKey); }
    enabled: open; opacity: open ? 1 : 0; visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 120 } }
    width: entry.width + 34; height: 38; radius: 11; color: k.tone
    x: Math.max(k.pl, Math.min(k.pr - width, at - width / 2)); y: k.height - 104 - height   // encosta na área do mouse do dock
    Rectangle { anchors.fill: parent; anchors.margins: 5; radius: 7; color: Shell.Theme.accent; opacity: pickMenu.containsMouse ? .28 : 0 }
    Text { id: entry; anchors.centerIn: parent; color: Shell.Theme.text; font.family: Shell.Theme.font; font.pixelSize: 13
      text: menu.pinned ? Shell.Theme.tr("Desafixar do dock", "Remove from Dock") : Shell.Theme.tr("Fixar no dock", "Keep in Dock") }
    MouseArea { id: pickMenu; anchors.fill: parent; hoverEnabled: true; onClicked: { const o = k.menuItem; k.menuKey = ""; if (o) k.pinned(o); } }
    Timer { interval: 700; running: menu.open && !ma.containsMouse && !pickMenu.containsMouse; onTriggered: k.menuKey = "" } }
}
