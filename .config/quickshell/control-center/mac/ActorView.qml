import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import Quickshell.Widgets
import ".." as Shell

Item {
    id: v
    required property var actor
    property real originX: 0
    property real originY: 0
    property bool near: true
    // quase invisível até a troca, para a textura já estar pronta quando aparecer
    opacity: actor.shown ? actor.fade : 0.004
    scale: actor.zoom
    x: actor.x - originX
    y: actor.y - originY - actor.title
    width: actor.w
    height: actor.h + actor.title
    RectangularShadow { anchors.fill: parent; radius: 10; blur: 9; color: "#b0131313" }
    ClippingRectangle {
        anchors.fill: parent
        radius: 10
        color: "transparent"
        ScreencopyView {
            y: v.actor.title
            live: v.near
            captureSource: v.actor.source
            // tamanho natural, recortado pela moldura: o conteúdo não estica no meio da animação
            width: Math.max(v.actor.w, sourceSize.width)
            height: Math.max(v.actor.h, sourceSize.height)
            onHasContentChanged: if (hasContent) v.actor.captured()
        }
        TitleBar { visible: v.actor.title > 0; width: parent.width; square: true; text: v.actor.win.t; focused: true }
    }
}
