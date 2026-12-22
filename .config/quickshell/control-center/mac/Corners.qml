import QtQuick
import QtQuick.Effects
import Quickshell.Wayland

// O Hyprland arredonda os quatro cantos da janela. Aqui as duas pontas de cima são preenchidas com a imagem
// dela mesma, para a barrinha encostar reta. Só a parte fora da curva: numa janela translúcida, repetir o miolo escurece.
Item {
    id: c
    property var source
    property int r: 10
    ScreencopyView { id: cap; anchors.fill: parent; captureSource: c.source; live: false }
    Timer { interval: 400; running: c.visible; repeat: true; onTriggered: cap.captureFrame() }
    Repeater {
        model: 2
        Item {
            id: tip
            required property int index
            visible: cap.hasContent
            width: c.r; height: c.r
            x: index ? c.width - c.r : 0
            ShaderEffectSource {
                id: picture
                anchors.fill: parent
                visible: false
                sourceItem: cap; hideSource: true; live: true
                sourceRect: Qt.rect(tip.x, 0, c.r, c.r)
            }
            Item {
                id: curve
                anchors.fill: parent
                clip: true
                visible: false
                layer.enabled: true
                Rectangle { x: tip.index ? -c.r * 2 - 0.7 : 0.7; y: 0.7; width: c.r * 3; height: c.r * 3; radius: c.r }
            }
            MultiEffect {
                anchors.fill: parent
                source: picture
                maskEnabled: true
                maskInverted: true
                maskSource: curve
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
    }
}
