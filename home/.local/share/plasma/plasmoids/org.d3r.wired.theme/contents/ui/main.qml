// Переключатель темы Wired на панели. На панели — кольцо из цветов тем (текущая сверху), колесо листает темы,
// клик — список с превью обоев. Саму тему применяет wired-theme (→ ~/.config/wired-theme → служба wired-theme.path).
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5
import "../../../../../wired-themes/themes.js" as T

PlasmoidItem {
    id: root
    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString()
    readonly property string wallDir: home + "/.local/share/wired-themes/wallpapers/"
    property string current: "wired"
    readonly property int curIndex: Math.max(0, T.list.findIndex(t => t.id === current))
    readonly property var th: T.list[curIndex]
    property int spin: 0                     // счётчик переключений — кольцо делает оборот
    toolTipMainText: "Тема: " + th.name
    toolTipSubText: "клик — выбрать · колесо — листать"

    P5.DataSource { id: exec; engine: "executable"; onNewData: (src) => disconnectSource(src) }
    function apply(id) {
        if (id === current) return;
        current = id; spin++;                               // показываем сразу, не ждём службу
        // у Plasma в PATH нет ~/.local/bin — зовём по полному пути
        exec.connectSource(root.home.replace("file://", "") + "/.local/bin/wired-theme " + id);
    }
    function step(d) { apply(T.list[(curIndex + d + T.list.length) % T.list.length].id); }

    Timer {   // тему могли сменить снаружи (терминал, браузер, wired-theme)
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                const id = (x.responseText || "").trim();
                if (id && id !== root.current && T.list.some(t => t.id === id)) { root.current = id; root.spin++; }
            };
            x.open("GET", root.home + "/.config/wired-theme"); x.send();
        }
    }

    // ══════ на панели: кольцо из пяти дуг ══════
    compactRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2
        Layout.minimumWidth: Layout.preferredWidth
        Item {
            id: ring
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium; height: width
            scale: ma.containsMouse ? 1.15 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            // текущая тема поворачивается наверх; при каждой смене — плюс полный оборот
            rotation: -root.curIndex * 72 + root.spin * 360
            Behavior on rotation { NumberAnimation { duration: 700; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Repeater {
                model: T.list
                Canvas {
                    id: arc
                    required property var modelData
                    required property int index
                    readonly property bool on: index === root.curIndex
                    anchors.fill: parent
                    rotation: index * 72
                    property real w: on ? 3.2 : 2
                    Behavior on w { NumberAnimation { duration: 250 } }
                    onWChanged: requestPaint()
                    opacity: on ? 1 : (ma.containsMouse ? 0.85 : 0.55)
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                    onPaint: {
                        const g = getContext("2d"); g.reset();
                        const r = width / 2 - 2.5, gap = ma.containsMouse ? 0.22 : 0.14;
                        g.strokeStyle = modelData.acc; g.lineWidth = w; g.lineCap = "round";
                        g.beginPath(); g.arc(width / 2, height / 2, r, -Math.PI / 2 - 0.63 + gap, -Math.PI / 2 + 0.63 - gap); g.stroke();
                    }
                    Connections { target: ma; function onContainsMouseChanged() { arc.requestPaint(); } }
                }
            }
            Rectangle {   // ядро — цвет текущей темы, пульсирует
                anchors.centerIn: parent; width: parent.width * 0.26; height: width; radius: width / 2
                color: root.th.light
                Behavior on color { ColorAnimation { duration: 500 } }
                SequentialAnimation on scale { loops: Animation.Infinite
                    NumberAnimation { to: 0.7; duration: 1600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine } }
            }
        }
        MouseArea {
            id: ma
            anchors.fill: parent; hoverEnabled: true
            onClicked: root.expanded = !root.expanded
            onWheel: w => root.step(w.angleDelta.y > 0 ? -1 : 1)
        }
    }

    // ══════ всплывающее окно: темы с превью обоев ══════
    fullRepresentation: Rectangle {
        id: pop
        Layout.preferredWidth: 440; Layout.preferredHeight: 60 + T.list.length * 74
        Layout.minimumWidth: Layout.preferredWidth; Layout.minimumHeight: Layout.preferredHeight
        color: root.th.bg; radius: 8
        Behavior on color { ColorAnimation { duration: 500 } }
        clip: true
        property int shown: 0                       // строки въезжают по очереди при открытии
        Connections { target: root; function onExpandedChanged() { if (root.expanded) { pop.shown = 0; stagger.restart(); } } }
        Timer { id: stagger; interval: 45; repeat: true; onTriggered: { pop.shown++; if (pop.shown >= T.list.length) stop(); } }
        Component.onCompleted: stagger.restart()

        Canvas {   // строки развёртки, как в остальных Wired-окнах
            anchors.fill: parent; z: 5
            onPaint: { const g = getContext("2d"); g.reset(); g.fillStyle = Qt.rgba(0, 0, 0, 0.14); for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1); }
        }
        Text {
            x: 16; y: 14
            font.family: root.mono; font.pixelSize: 13; textFormat: Text.StyledText; color: root.th.dim
            text: "<b><font color='" + root.th.acc + "'>THEME</font></b> // " + root.th.name.toLowerCase() + " · present day, present time"
        }
        Rectangle { x: 14; y: 40; width: parent.width - 28; height: 1; color: Qt.alpha(root.th.acc, 0.35) }

        Column {
            x: 10; y: 50; width: parent.width - 20; spacing: 4
            Repeater {
                model: T.list
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool on: modelData.id === root.current
                    width: parent.width; height: 70
                    // въезд справа
                    opacity: index < pop.shown ? 1 : 0
                    transform: Translate { x: row.index < pop.shown ? 0 : 40; Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
                    Behavior on opacity { NumberAnimation { duration: 260 } }

                    Rectangle {
                        anchors.fill: parent; radius: 8
                        color: row.on ? Qt.alpha(row.modelData.head, 0.95) : rm.containsMouse ? Qt.alpha(row.modelData.panel, 0.9) : "transparent"
                        border.width: row.on || rm.containsMouse ? 1 : 0
                        border.color: Qt.alpha(row.modelData.acc, row.on ? 0.7 : 0.35)
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                    Rectangle {   // полоска акцента слева растёт при наведении
                        x: 0; anchors.verticalCenter: parent.verticalCenter; width: 3; radius: 1.5
                        height: row.on ? parent.height - 16 : rm.containsMouse ? parent.height - 28 : 0
                        color: row.modelData.acc
                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    Item {   // превью обоев; при наведении — медленный наезд
                        id: thumb
                        x: 12; anchors.verticalCenter: parent.verticalCenter; width: 136; height: 56
                        clip: true
                        Image {
                            anchors.centerIn: parent; width: parent.width; height: parent.height
                            source: root.wallDir + row.modelData.wall
                            sourceSize: Qt.size(272, 114); fillMode: Image.PreserveAspectCrop
                            asynchronous: true; cache: true
                            scale: rm.containsMouse ? 1.12 : 1
                            Behavior on scale { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                        }
                        Rectangle { anchors.fill: parent; color: "transparent"; radius: 4; border.width: 1; border.color: Qt.alpha(row.modelData.acc, 0.5) }
                        Rectangle {   // световая полоса проходит по превью при выборе
                            id: sweep; width: 26; height: parent.height; x: -40; opacity: 0.6
                            gradient: Gradient { orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 0.5; color: Qt.alpha(row.modelData.light, 0.9) }
                                GradientStop { position: 1; color: "transparent" } }
                        }
                        NumberAnimation { id: sweepAnim; target: sweep; property: "x"; from: -40; to: thumb.width + 20; duration: 550; easing.type: Easing.InOutQuad }
                    }
                    Column {
                        x: thumb.x + thumb.width + 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Text {
                            font.family: root.mono; font.pixelSize: 15; font.bold: true
                            color: row.on ? row.modelData.light : row.modelData.text
                            text: "› " + row.modelData.name
                        }
                        Row {   // палитра темы
                            spacing: 3
                            Repeater {
                                model: [row.modelData.bg, row.modelData.btn, row.modelData.sel, row.modelData.acc, row.modelData.light, row.modelData.text]
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: rm.containsMouse || row.on ? 16 : 11; height: 9; radius: 2; color: modelData
                                    border.width: 1; border.color: Qt.alpha("#ffffff", 0.12)
                                    Behavior on width { NumberAnimation { duration: 160 + index * 40; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                    Text {   // метка активной
                        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        font.family: root.mono; font.pixelSize: 12; color: row.modelData.acc
                        text: "◉ online"
                        scale: row.on ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        id: rm
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { sweepAnim.restart(); root.apply(row.modelData.id); }
                    }
                }
            }
        }
    }
}
