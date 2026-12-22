// Foto da janela que faz o efeito gênio (minimizar) ou encolhe e some (fechar)
import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
Item {
  id: g
  property var w; property var source; property int bh;
  property point goal
  property real p: 0            // gênio: 0 = janela, 1 = dock
  property real slow: 1
  property string mode: "wait"  // wait | genie | close
  readonly property int n: 110
  readonly property real fullH: w.h + bh
  readonly property real top0: w.y - bh
  readonly property alias picture: photo
  readonly property alias busy: anim.running
  signal ready(bool ok); signal done()
  property bool told: false
  function tell(ok) { if (told) return; told = true; ready(ok); }
  anchors.fill: parent
  function ss(t) { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); }
  readonly property real bend: ss(p / 0.45)
  readonly property real slide: Math.pow(Math.max(0, (p - 0.25) / 0.75), 1.6)
  function edge(y, from, to) { return from + (to - from) * bend * ss((y - top0) / Math.max(1, goal.y - top0)); }
  function minimize() { mode = "genie"; strips.opacity = 1; anim.from = 0; anim.to = 1; anim.restart(); }
  function restore() { mode = "genie"; anim.from = 1; anim.to = 0; anim.restart(); }
  function vanish() { mode = "close"; strips.opacity = 1; closing.restart(); }
  NumberAnimation { id: anim; target: g; property: "p"; duration: 520 * g.slow; easing.type: Easing.InOutSine; onFinished: g.done() }
  ParallelAnimation { id: closing; onFinished: g.done()
    NumberAnimation { target: strips; property: "scale"; to: 0.92; duration: 170 * g.slow; easing.type: Easing.OutCubic }
    NumberAnimation { target: strips; property: "opacity"; to: 0; duration: 170 * g.slow } }
  ClippingRectangle { id: photo; radius: 10; color: "transparent"; width: g.w.w; height: g.fullH; opacity: 1; z: -1; x: g.w.x; y: g.top0
    TitleBar { visible: g.bh > 0; width: parent.width; square: true; text: g.w.t; focused: true }
    ScreencopyView { id: cap; y: g.bh; width: g.w.w; height: g.w.h; captureSource: g.source; live: false
      onHasContentChanged: if (hasContent) settle.start() } }
  Timer { id: settle; interval: 40; onTriggered: g.tell(true) }
  Timer { interval: 300; running: true; onTriggered: g.tell(false) }
  Item { id: strips; opacity: 0.004; x: g.w.x + g.w.w / 2; y: g.top0 + g.fullH / 2
    Repeater { model: g.n
      ShaderEffectSource {
        required property int index
        readonly property real sh: g.fullH / g.n
        readonly property real sy: g.top0 + index * sh + g.slide * (g.goal.y - g.top0)
        readonly property real l: g.edge(sy, g.w.x, g.goal.x - 24)
        readonly property real r: g.edge(sy, g.w.x + g.w.w, g.goal.x + 24)
        sourceItem: photo; hideSource: true; live: !g.told; smooth: true
        sourceRect: Qt.rect(0, index * sh, g.w.w, sh)
        visible: g.mode !== "genie" || sy < g.goal.y
        x: l - strips.x; y: sy - strips.y; width: Math.max(1, r - l); height: sh + 0.6
      } } }
}
