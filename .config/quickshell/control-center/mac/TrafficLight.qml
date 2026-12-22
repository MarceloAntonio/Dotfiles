// Um botão do semáforo; símbolos são formas, não texto, para centralizar no pixel
import QtQuick
Rectangle {
  id: b
  property int kind; property color tone; property bool lit: true; property bool hov: false
  readonly property color ink: Qt.darker(tone, 3)
  width: 14; height: 14; radius: 7; antialiasing: true
  color: hov ? Qt.lighter(tone, 1.12) : lit ? tone : "#50ffffff"
  Behavior on color { ColorAnimation { duration: 90 } }
  Rectangle { visible: b.hov; x: 3; y: 6; width: 8; height: 2; radius: 1; color: b.ink; antialiasing: true; rotation: b.kind === 0 ? 45 : 0 }
  Rectangle { visible: b.hov && b.kind !== 1; x: 3; y: 6; width: 8; height: 2; radius: 1; color: b.ink; antialiasing: true; rotation: b.kind === 0 ? -45 : 90 }
}
