pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import ".." as Shell
import "../bar" as DesktopBar
import "Geometry.js" as Geometry

// Mission Control de um monitor. Cobre as janelas reais com o wallpaper e cópias ao vivo no mesmo lugar, e só então as espalha.
Item {
    id: m
    required property string outputName
    required property var area
    property int head: Geometry.BAR
    readonly property bool opened: MacState.mission
    property bool armed: false      // as cópias já têm imagem
    property real p: opened && armed ? 1 : 0
    property bool whole: false      // há tela cheia envolvida: cobre também a barra de cima
    readonly property bool travelling: MacState.travel?.name === outputName
    readonly property bool moving: travelling && MacState.travel.moving
    property real cover: armed && (opened || p > 0.1 || travelling) ? 1 : 0
    readonly property bool active: opened || p > 0 || travelling || cover > 0
    // surge e some enquanto as cópias estão quase paradas: esconde a troca do desfoque
    Behavior on cover { NumberAnimation { duration: m.travelling ? 1 : 90 } }
    // O deslize usa Animators, que rodam na thread de renderização: seguem a taxa de cada monitor (o relógio de animação
    // do Qt é um só, a 60 Hz) e não engasgam quando a troca real ocupa o processo.
    readonly property int slideMs: 600   // igual ao "workspaces" de animations.lua: speed 6, overshot
    readonly property var slideCurve: [0.13, 0.99, 0.29, 1.1, 1, 1]
    // Trocas seguidas reaproveitam as páginas. Parar e religar um Animator no mesmo instante não o reinicia (a área antiga
    // ficava parada), então cada troca recoloca as páginas e só dispara depois; dá tempo também de a janela nova ter imagem.
    signal lineUp()
    property bool launched: false
    onTravellingChanged: { launched = false; if (travelling) launch.restart(); else launch.stop(); }
    // Troca isolada: parte assim que todas as cópias têm imagem (pictured), sem esperar os temporizadores.
    property int waiting: 0         // cópias ainda sem imagem
    readonly property bool pictured: travelling && !armed && scenery.status === Loader.Ready && waiting === 0
    onPicturedChanged: if (pictured) Qt.callLater(() => { if (pictured) { arm.stop(); launch.stop(); armed = true; lineUp(); launched = true; } })
    Timer {
        id: launch
        property int tries: 0
        interval: m.armed ? 10 : 60
        onTriggered: { if (m.waiting > 0 && tries++ < 4) { restart(); return; } tries = 0; m.lineUp(); m.launched = true; }
    }
    readonly property bool gliding: travelling && cover === 1 && launched
    onGlidingChanged: if (gliding) { settle.restart(); glide.restart(); } else { settle.stop(); glide.stop(); }
    Timer { id: glide; interval: m.slideMs + 20; onTriggered: MacState.arrived() }
    // já chegou (falta só o balanço) e há outra troca na fila: não espera
    Timer { id: settle; interval: m.slideMs * 0.36 }
    readonly property bool rushing: gliding && settle.running
    readonly property bool hurry: gliding && moving && !settle.running && !!MacState.nextStop
    onHurryChanged: if (hurry) Qt.callLater(MacState.arrived)
    FrameAnimation { property int n: 0; running: m.gliding && !m.moving; onRunningChanged: n = 0; onTriggered: if (++n === 3) MacState.depart() }
    property int target: -1         // workspace sob a janela arrastada
    Behavior on p { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
    onActiveChanged: { target = -1; if (active) arm.restart(); else armed = false; }
    Timer { id: arm; interval: 55; onTriggered: m.armed = m.active }
    clip: true
    opacity: Math.max(0.004, cover)
    layer.enabled: cover > 0 && cover < 1   // esmaece como uma imagem só; sem isto o wallpaper nítido pisca por cima das janelas

    FileView { id: wall; path: Quickshell.env("HOME") + "/.config/hypr/.current_wallpaper"; watchChanges: true; onFileChanged: reload() }
    readonly property string wallpaper: wall.text().trim() ? "file://" + encodeURI(wall.text().trim()) : ""

    Loader {
        id: scenery
        active: m.active
        width: m.area.w; height: m.area.h; y: -m.y
        sourceComponent: Item {
            id: scene
            readonly property var room: ({x: 50, y: m.head + 170, w: m.area.w - 100, h: m.area.h - m.head - 170 - Geometry.DOCK - 40})
            readonly property var trip: m.travelling ? MacState.travel : null
            Rectangle { anchors.fill: parent; color: Shell.Theme.titleBar }
            Image { anchors.fill: parent; source: m.wallpaper; sourceSize.width: m.area.w; fillMode: Image.PreserveAspectCrop }
            MouseArea { anchors.fill: parent; onClicked: MacState.openSpace(0) }

            // workspaces
            Row {
                id: strip
                anchors.horizontalCenter: parent.horizontalCenter
                y: m.head + 14 - 170 * (1 - m.p)
                spacing: 18
                readonly property var used: DesktopBar.BarState.visibleWorkspaces(m.outputName)
                readonly property var spare: DesktopBar.BarState.workspaceIds(m.outputName).find(i => !used.includes(i))
                Repeater {
                    id: spaces
                    model: !m.opened && m.p === 0 ? [] : strip.spare === undefined ? strip.used : [...strip.used, strip.spare]
                    Item {
                        id: space
                        required property int modelData
                        readonly property real k: width / m.area.w
                        readonly property bool empty: modelData === strip.spare
                        readonly property bool here: String(modelData) === m.area.ws
                        width: 176; height: 99 + 24
                        ClippingRectangle {
                            id: mini
                            width: 176; height: 99; radius: 8
                            color: "#40000000"
                            Image { anchors.fill: parent; visible: !space.empty; source: m.wallpaper; sourceSize.width: 176; fillMode: Image.PreserveAspectCrop }
                            Repeater {
                                model: ScriptModel { values: MacState.all.filter(w => w.ws === String(space.modelData)).map(w => w.a) }
                                ScreencopyView {
                                    required property string modelData
                                    readonly property var w: MacState.find(modelData)
                                    captureSource: MacState.handle(modelData); live: false
                                    x: ((w?.x ?? 0) - m.area.x) * space.k; y: ((w?.y ?? 0) - m.area.y) * space.k
                                    width: (w?.w ?? 0) * space.k; height: (w?.h ?? 0) * space.k
                                }
                            }
                            Rectangle { visible: space.empty; anchors.centerIn: parent; width: 20; height: 2; radius: 1; color: "#ffffff" }
                            Rectangle { visible: space.empty; anchors.centerIn: parent; width: 2; height: 20; radius: 1; color: "#ffffff" }
                        }
                        Rectangle {
                            anchors.fill: mini; anchors.margins: -3; radius: 11; color: "transparent"
                            border.width: 3; border.color: Shell.Theme.accent
                            visible: space.here || m.target === space.modelData || pickSpace.containsMouse
                            opacity: space.here || m.target === space.modelData ? 1 : 0.5
                        }
                        Text {
                            anchors { top: mini.bottom; topMargin: 7; horizontalCenter: parent.horizontalCenter }
                            text: space.empty ? Shell.Theme.tr("Novo", "New") : space.modelData
                            color: "#ffffff"; font.family: Shell.Theme.font; font.pixelSize: 12
                        }
                        MouseArea { id: pickSpace; anchors.fill: parent; hoverEnabled: true; onClicked: MacState.openSpace(space.modelData) }
                    }
                }
            }
            function spaceAt(x, y) {
                for (let i = 0; i < spaces.count; i++) { const it = spaces.itemAt(i), q = it.mapFromItem(scene, x, y); if (it.contains(q)) return it.modelData; }
                return -1;
            }

            // uma página por área; durante a troca há duas, lado a lado
            Repeater {
              model: ScriptModel { values: scene.trip ? [scene.trip.from, scene.trip.to] : [m.area.ws] }
              Item {
                id: page
                required property string modelData
                readonly property var windows: MacState.missionWindows(modelData)
                readonly property var spots: Geometry.spread(windows, scene.room)
                readonly property int side: scene.trip && Number(scene.trip.to) < Number(scene.trip.from) ? -1 : 1
                width: scene.width; height: scene.height
                readonly property real start: scene.trip && modelData !== scene.trip.from ? side * width : 0
                readonly property real end: scene.trip && modelData === scene.trip.from ? -side * width : 0
                x: start
                function lineUp() { x = Qt.binding(() => start); }
                onStartChanged: lineUp()
                Connections { target: m; function onLineUp() { page.lineUp(); } }
                XAnimator { target: page; from: page.start; to: page.end; running: m.gliding; duration: m.slideMs; easing.type: Easing.BezierSpline; easing.bezierCurve: m.slideCurve }
                Repeater {
                model: ScriptModel { values: page.windows.map(w => w.a) }
                Item {
                    id: thumb
                    required property string modelData
                    property var w: ({x: 0, y: 0, w: 1, h: 1, t: "", f: 1, bar: false})
                    readonly property var now: page.windows.find(w => w.a === modelData) ?? null
                    onNowChanged: if (now) w = now
                    readonly property int title: w.bar ? Geometry.TITLE : 0
                    readonly property var spot: page.spots[modelData] ?? ({x: w.x - m.area.x, y: w.y - title - m.area.y, s: 1})
                    property real tx: spot.x
                    property real ty: spot.y
                    property real ts: spot.s
                    Behavior on tx { enabled: m.p === 1; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on ty { enabled: m.p === 1; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on ts { enabled: m.p === 1; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    readonly property real k: 1 + (ts - 1) * m.p
                    readonly property bool dragging: grip.drag.active
                    z: dragging ? 2 : 0
                    opacity: dragging ? 0.75 : 1
                    x: w.x - m.area.x + (tx - w.x + m.area.x) * m.p
                    y: w.y - title - m.area.y + (ty - w.y + title + m.area.y) * m.p
                    width: w.w * k; height: (w.h + title) * k
                    Item {
                        id: body
                        anchors.fill: parent
                        Rectangle { anchors.fill: parent; anchors.margins: -4; radius: 13; color: "transparent"; border.width: 4; border.color: Shell.Theme.accent; visible: grip.containsMouse && m.p === 1 }
                        ClippingRectangle {
                            anchors.fill: parent
                            radius: 10 * Math.max(thumb.k, 0.5)
                            color: "transparent"
                            // vidro das janelas translúcidas: o wallpaper bem reduzido e esticado
                            // na troca de área ele anda ao contrário da página, para ficar parado na tela
                            Item {
                                id: glass
                                x: -page.start
                                Connections { target: page; function onStartChanged() { glass.lineUp(); } }
                                Connections { target: m; function onLineUp() { glass.lineUp(); } }
                                function lineUp() { x = Qt.binding(() => -page.start); }
                                XAnimator { target: glass; from: -page.start; to: -page.end; running: m.gliding; duration: m.slideMs; easing.type: Easing.BezierSpline; easing.bezierCurve: m.slideCurve }
                                Image { x: -thumb.x - body.x; y: -thumb.y - body.y; width: m.area.w; height: m.area.h; source: m.wallpaper; sourceSize.width: 48; fillMode: Image.PreserveAspectCrop; smooth: true }
                            }
                            Item {
                                width: thumb.w.w; height: thumb.w.h + thumb.title
                                transformOrigin: Item.TopLeft
                                scale: thumb.k
                                ScreencopyView {
                                    y: thumb.title; width: thumb.w.w; height: thumb.w.h
                                    captureSource: MacState.handle(thumb.modelData); live: !m.travelling
                                    readonly property bool blank: m.travelling && captureSource !== null && !hasContent
                                    property bool counted: false
                                    function count() { if (blank !== counted) { counted = blank; m.waiting += blank ? 1 : -1; } }
                                    onBlankChanged: count()
                                    Component.onCompleted: count()
                                    Component.onDestruction: if (counted) m.waiting--
                                    // na troca de área basta uma imagem
                                    layer.enabled: !m.travelling; layer.smooth: true; layer.mipmap: true
                                }
                                TitleBar { visible: thumb.title > 0; width: parent.width; square: true; text: thumb.w.t; focused: thumb.w.f === 0 }
                            }
                        }
                        Rectangle {
                            visible: grip.containsMouse && m.p === 1 && !thumb.dragging
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
                            width: label.width + 22; height: 28; radius: 9; color: Shell.Theme.titleBar
                            Text { id: label; anchors.centerIn: parent; width: Math.min(implicitWidth, thumb.width - 50); elide: Text.ElideRight; textFormat: Text.PlainText
                                text: thumb.w.t; color: Shell.Theme.text; font.family: Shell.Theme.font; font.pixelSize: 13 }
                        }
                    }
                    MouseArea {
                        id: grip
                        width: parent.width; height: parent.height
                        hoverEnabled: true
                        drag.target: body; drag.threshold: 8
                        onPressed: body.anchors.fill = undefined
                        onPositionChanged: e => { if (drag.active) { const q = mapToItem(scene, e.x, e.y); m.target = scene.spaceAt(q.x, q.y); } }
                        onReleased: e => {
                            const to = m.target, moved = drag.active;
                            m.target = -1;
                            body.anchors.fill = thumb;
                            if (moved) { if (to > 0) MacState.sendTo(thumb.modelData, to); }
                            else MacState.choose(thumb.modelData);
                        }
                        onCanceled: { m.target = -1; body.anchors.fill = thumb; }
                    }
                }
                }
              }
            }
        }
    }
}
