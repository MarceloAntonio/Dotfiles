import QtQuick
import ".." as Shell

Rectangle {
    id: bar
    property string text
    property bool focused: false
    property int hot: -1        // botão sob o mouse
    property bool square: false // quando a moldura já arredonda
    height: 30
    topLeftRadius: square ? 0 : 10
    topRightRadius: square ? 0 : 10
    color: Shell.Theme.titleBar
    Row {
        id: lights
        x: 11; y: 8; spacing: 7
        Repeater {
            model: 3
            TrafficLight { required property int index; kind: index; tone: Shell.Theme.traffic[index]; lit: bar.focused; hov: bar.hot === index }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        // centralizado, sem passar por cima dos botões
        x: Math.max(lights.x + lights.width + 12, (parent.width - width) / 2)
        width: Math.min(implicitWidth, parent.width - 2 * (lights.x + lights.width + 12))
        visible: width > 20
        text: bar.text
        elide: Text.ElideRight
        maximumLineCount: 1
        textFormat: Text.PlainText
        color: Shell.Theme.text
        font.family: Shell.Theme.font
        font.pixelSize: 12
    }
}
