// navi — лаунчер в стиле компьютера Лэйн. Поиск — движок KRunner (приложения, файлы, калькулятор, единицы, команды),
// оформление своё. Живёт в фоне скрытым; хоткей (Alt+Space) пишет в файл-«звонок», окно его замечает и показывается.
// Клавиши: ↑/↓ — выбор, Enter — запуск, Esc — закрыть.
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS
import org.kde.milou as Milou
import org.kde.kirigami as Kirigami
import QtCore

Window {
    // ── тема Wired (wired-theme): синие цвета берутся через wc() из ~/.config/wired-theme.json и меняются на лету ──
    QtObject { id: wiredTheme; property var map: ({}) }
    function wc(h) { return wiredTheme.map[h] || h; }
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE || !x.responseText) return;
                try { const m = JSON.parse(x.responseText).map || {}; if (JSON.stringify(m) !== JSON.stringify(wiredTheme.map)) wiredTheme.map = m; } catch (e) {}
            };
            x.open("GET", StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.config/wired-theme.json"); x.send();
        }
    }

    id: win
    width: 780
    height: Math.min(560, 112 + (results.count > 0 ? results.contentHeight + 14 : hints.implicitHeight + 24))
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint

    LS.Window.scope: "wired-navi"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorTop
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityExclusive
    LS.Window.margins: ({ top: Math.round(Screen.height * 0.22) })

    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property color bg: wc("#050b24")
    readonly property color accent: wc("#6898f7")
    readonly property color light: wc("#8eb4fb")
    readonly property color text: wc("#dce6ff")
    readonly property color dim: wc("#5f78b8")

    // ── «звонок» от хоткея ──
    readonly property string bell: "file://" + Qt.application.arguments[Qt.application.arguments.length - 1]
    property string lastRing: ""
    Timer {
        interval: 120; running: true; repeat: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                const v = (x.responseText || "").trim();
                if (v && v !== win.lastRing) {
                    const first = win.lastRing === "";
                    win.lastRing = v;
                    if (!first) win.toggle();
                }
            };
            x.open("GET", win.bell); x.send();
        }
    }

    function toggle() { visible ? hide() : open(); }
    function open() {
        input.text = "";
        results.currentIndex = 0;
        visible = true;
        appear.restart();
        input.forceActiveFocus();
    }
    onActiveChanged: if (!active && visible && !appear.running) hide()
    function runCurrent() {
        if (results.count === 0) return;
        const i = Math.max(0, results.currentIndex);
        if (resultsModel.run(resultsModel.index(i, 0))) hide();
    }

    Item {
        id: panel
        anchors.fill: parent
        transform: Scale { id: sc; origin.y: 40; yScale: 1 }
        ParallelAnimation {
            id: appear
            NumberAnimation { target: panel; property: "opacity"; from: 0; to: 1; duration: 110 }
            NumberAnimation { target: sc; property: "yScale"; from: 0.03; to: 1; duration: 200; easing.type: Easing.OutBack }
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Qt.alpha(win.bg, 0.985)
            border.width: 1
            border.color: Qt.alpha(win.accent, 0.5)
            clip: true

            Canvas { // строки развёртки
                anchors.fill: parent
                onPaint: { const g = getContext("2d"); g.fillStyle = Qt.rgba(0, 0, 0, 0.16); for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1); }
            }

            // заголовок
            Text {
                x: 18; y: 12
                font.family: win.mono; font.pixelSize: 12; color: win.dim; textFormat: Text.StyledText
                text: "<b><font color='" + wc(wc("#6898f7")) + "'>NAVI</font></b> · copland os enterprise"
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 12
                font.family: win.mono; font.pixelSize: 12; color: win.dim
                text: resultsModel.querying ? "◌ searching the wired…" : "● connected"
            }

            // строка ввода
            Rectangle {
                id: field
                x: 14; y: 38; width: parent.width - 28; height: 52; radius: 8
                color: Qt.alpha(wc("#0e1640"), 0.9)
                border.width: 1; border.color: Qt.alpha(win.accent, input.activeFocus ? 0.7 : 0.3)
                Text {
                    id: prompt
                    x: 16; anchors.verticalCenter: parent.verticalCenter
                    font.family: win.mono; font.pixelSize: 22; font.bold: true; color: win.accent
                    text: "›"
                }
                TextInput {
                    id: input
                    anchors.left: prompt.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: win.mono; font.pixelSize: 20; color: win.text
                    selectionColor: wc("#3056e0"); selectedTextColor: win.text
                    cursorDelegate: Rectangle {
                        width: 11; color: win.light
                        SequentialAnimation on opacity { loops: Animation.Infinite; running: input.activeFocus
                            NumberAnimation { to: 0; duration: 450 } NumberAnimation { to: 1; duration: 450 } }
                    }
                    Text {
                        visible: !input.text
                        font: input.font; color: Qt.alpha(win.dim, 0.7)
                        text: "search the wired_"
                    }
                    onTextChanged: { resultsModel.queryString = text; results.currentIndex = 0; }
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) { win.hide(); e.accepted = true; }
                        else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) { results.incrementCurrentIndex(); e.accepted = true; }
                        else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) { results.decrementCurrentIndex(); e.accepted = true; }
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { win.runCurrent(); e.accepted = true; }
                    }
                }
            }

            // подсказки, пока ничего не введено
            Column {
                id: hints
                x: 22; y: 104; spacing: 6
                visible: results.count === 0
                Repeater {
                    model: input.text
                        ? [["no match in the wired_", ""]]
                        : [["firefox, telegram…", "приложения"],
                           ["2*(3+4), 10 usd to uah", "калькулятор и единицы"],
                           ["имя файла", "файлы и папки"],
                           ["~/Обмен, kitty -e btop", "пути и команды"]]
                    Row {
                        required property var modelData
                        Text { width: 300; font.family: win.mono; font.pixelSize: 13; color: win.light; text: "› " + parent.modelData[0] }
                        Text { font.family: win.mono; font.pixelSize: 13; color: win.dim; text: parent.modelData[1] }
                    }
                }
                Text {
                    visible: !input.text; topPadding: 8
                    font.family: win.mono; font.pixelSize: 12; color: wc("#3a4f8c")
                    text: "  no matter where you go, everyone's connected."
                }
            }

            // результаты
            ListView {
                id: results
                x: 10; y: 102; width: parent.width - 20; height: parent.height - 112
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 80
                model: Milou.ResultsModel { id: resultsModel; limit: 12 }
                highlight: Rectangle {
                    radius: 7; color: Qt.alpha(wc("#16215a"), 0.95)
                    border.width: 1; border.color: Qt.alpha(win.accent, 0.45)
                    Rectangle { x: 0; y: 6; width: 3; height: parent.height - 12; radius: 1.5; color: win.accent }
                }
                delegate: Item {
                    id: row
                    required property int index
                    required property var model
                    width: results.width; height: 50
                    readonly property bool cur: ListView.isCurrentItem
                    Kirigami.Icon {
                        x: 14; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30
                        source: row.model.decoration
                    }
                    Column {
                        x: 58; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 58 - catLabel.width - 24
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            font.family: win.mono; font.pixelSize: 15; font.bold: row.cur
                            color: row.cur ? win.text : wc("#c5dafd")
                            text: row.model.display || ""
                            textFormat: Text.PlainText
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight; visible: text !== ""
                            font.family: win.mono; font.pixelSize: 12; color: win.dim
                            text: row.model.subtext || ""
                            textFormat: Text.PlainText
                        }
                    }
                    Text {
                        id: catLabel
                        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        font.family: win.mono; font.pixelSize: 11; color: row.cur ? win.light : wc("#3a4f8c")
                        text: (row.model.category || "").toLowerCase()
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: results.currentIndex = row.index
                        onClicked: { results.currentIndex = row.index; win.runCurrent(); }
                    }
                }
            }
        }
    }
}
