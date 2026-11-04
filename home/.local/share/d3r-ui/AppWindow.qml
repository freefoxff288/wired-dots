// окно приложения D3R: без рамки системы, своя шапка «D3R // name», края для изменения размера, строки развёртки,
// раскрытие при появлении. Содержимое кладётся внутрь как обычно; tools — кнопки справа в шапке.
import QtQuick
import QtQuick.Window
Window {
    id: w
    property string name
    property bool scanlines: true
    default property alias content: inner.data
    property alias tools: toolRow.data
    readonly property alias area: inner   // область содержимого (без шапки и рамки)
    signal act(string a)   // тесты: --act a,b — сценарий до снимка
    readonly property var args: Qt.application.arguments
    function arg(k) { const i = args.indexOf(k); return i >= 0 && i + 1 < args.length ? args[i + 1] : ""; }
    readonly property bool maxed: visibility === Window.Maximized || visibility === Window.FullScreen
    width: 1000; height: 680; minimumWidth: 480; minimumHeight: 320
    visible: true
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint
    title: "D3R " + name.charAt(0).toUpperCase() + name.slice(1)

    Rectangle {
        id: body
        anchors.fill: parent; anchors.margins: w.maxed ? 0 : 6
        radius: w.maxed ? 0 : 11
        color: Qt.alpha(Theme.bg, 0.97)
        border.width: 1; border.color: Qt.alpha(Theme.acc, 0.4)
        clip: true
        transform: Scale { id: sc; origin.y: 20 }
        Component.onCompleted: appear.start()
        ParallelAnimation {
            id: appear
            NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 160 }
            NumberAnimation { target: sc; property: "yScale"; from: 0.04; to: 1; duration: 280; easing.type: Easing.OutBack }
        }
        Item {
            id: bar
            width: parent.width; height: 40
            MouseArea { anchors.fill: parent; onPressed: w.startSystemMove(); onDoubleClicked: w.maxed ? w.showNormal() : w.showMaximized() }
            Label { x: 16; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.StyledText; color: Theme.dim
                    text: "<b><font color='" + Theme.acc + "'>D3R</font></b> // " + w.name }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Row { id: toolRow; spacing: 4 }
                Item { width: 10; height: 1 }
                HeadBtn { glyph: "─"; onClicked: w.showMinimized() }
                HeadBtn { glyph: w.maxed ? "❐" : "□"; onClicked: w.maxed ? w.showNormal() : w.showMaximized() }
                HeadBtn { glyph: "✕"; tint: Theme.red; onClicked: w.close() }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(Theme.acc, 0.2) }
        }
        Item { id: inner; anchors.fill: parent; anchors.topMargin: bar.height }
        Canvas {
            anchors.fill: parent; visible: w.scanlines; enabled: false; z: 90
            onPaint: { const g = getContext("2d"); g.fillStyle = Qt.rgba(0, 0, 0, 0.12); for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1); }
            onHeightChanged: requestPaint()
        }
    }
    // --shot файл.png: снимок окна через 1,8 с и выход (проверка без экрана: QT_QPA_PLATFORM=offscreen)
    Timer {
        running: w.arg("--shot") !== ""; interval: 900
        onTriggered: { for (const a of w.arg("--act").split(",")) if (a) w.act(a); shot.start(); }
    }
    Timer { id: shot; interval: +w.arg("--wait") || 900; onTriggered: body.grabToImage(r => { r.saveToFile(w.arg("--shot")); Qt.quit(); }) }
    // края: тянуть за 6-пиксельную рамку
    Repeater {
        model: w.maxed ? [] : [[Qt.LeftEdge, 0, 0, 6, 1, Qt.SizeHorCursor], [Qt.RightEdge, 1, 0, 6, 1, Qt.SizeHorCursor],
                              [Qt.TopEdge, 0, 0, 1, 6, Qt.SizeVerCursor], [Qt.BottomEdge, 0, 1, 1, 6, Qt.SizeVerCursor],
                              [Qt.BottomEdge | Qt.RightEdge, 1, 1, 14, 14, Qt.SizeFDiagCursor]]
        MouseArea {
            required property var modelData
            width: modelData[3] > 1 ? modelData[3] : w.width; height: modelData[4] > 1 ? modelData[4] : w.height
            x: modelData[1] ? w.width - width : 0; y: modelData[2] ? w.height - height : 0
            cursorShape: modelData[5]
            onPressed: w.startSystemResize(modelData[0])
        }
    }
}
