// D3R Study — заметки в Markdown, помидоро-таймер и часы кода за две недели.
// Заметки — обычные .md в ~/Документы/D3R Notes (сохраняются сами). Минуты кода пишет D3R Code
// (пока его окно активно), минуты фокуса — этот таймер: ~/.local/share/d3r-study/{code,focus}.json.
// Клавиши: Ctrl+N — новая заметка, Ctrl+E — текст/вид, Ctrl+Space — таймер старт/пауза.
import QtQuick
import Qt.labs.folderlistmodel
import "../d3r-ui"

AppWindow {
    id: win
    name: "study"
    width: 1180; height: 720
    readonly property string notes: Theme.home + "/Документы/D3R Notes"
    readonly property string data: Theme.home + "/.local/share/d3r-study"
    function day(d) { return Qt.formatDate(d || new Date(), "yyyy-MM-dd"); }

    // ── заметки ──
    property string note: ""          // открытый файл
    property bool view: false         // показ Markdown вместо текста
    property bool loading: false
    function openNote(p) {
        if (saveTimer.running) { saveTimer.stop(); save(); }
        note = p; loading = true;
        Theme.read(p, s => { ed.text = s; win.loading = false; });
    }
    function save() { if (note) Theme.write(note, ed.text); }
    function newNote() {
        const n = Qt.formatDateTime(new Date(), "yyyy-MM-dd hh-mm-ss") + ".md";
        Theme.exec("mkdir -p " + Theme.quote(notes), () => {
            Theme.write(notes + "/" + n, "# \n");
            win.openNote(notes + "/" + n); win.view = false; ed.forceActiveFocus(); ed.cursorPosition = 2;
        });
    }
    Timer { id: saveTimer; interval: 700; onTriggered: win.save() }

    // ── помидоро ──
    property string mode: "work"      // work | short | long
    readonly property var lengths: ({ work: 25, short: 5, long: 15 })
    property int left: lengths.work * 60
    property bool running: false
    property int doneToday: 0
    function setMode(m) { mode = m; running = false; left = lengths[m] * 60; }
    Timer {
        interval: 1000; repeat: true; running: win.running
        onTriggered: { if (--win.left <= 0) win.finish(); }
    }
    function finish() {
        running = false;
        const work = mode === "work";
        if (work) { doneToday++; bump("focus", lengths.work); }
        Theme.exec("(pw-play ~/.local/share/sounds/d3r/stereo/alarm-clock-elapsed.oga || paplay ~/.local/share/sounds/d3r/stereo/alarm-clock-elapsed.oga) >/dev/null 2>&1 &" +
                   " notify-send -a 'D3R Study' " + Theme.quote(work ? "помидор готов — отдохни" : "перерыв окончен — за работу"));
        setMode(work ? (doneToday % 4 === 0 ? "long" : "short") : "work");
    }

    // ── статистика: {день: минуты} ──
    property var code: ({})
    property var focus: ({})
    function load() {
        Theme.read(data + "/code.json", s => { try { win.code = JSON.parse(s || "{}"); } catch (e) {} });
        Theme.read(data + "/focus.json", s => { try { win.focus = JSON.parse(s || "{}"); win.doneToday = Math.round((win.focus[win.day()] || 0) / win.lengths.work); } catch (e) {} });
    }
    function bump(kind, min) {   // перечитать и дописать, чтобы не затереть чужую запись
        Theme.exec("mkdir -p " + Theme.quote(data), () => Theme.read(data + "/" + kind + ".json", s => {
            let j = {}; try { j = JSON.parse(s || "{}"); } catch (e) {}
            j[win.day()] = (j[win.day()] || 0) + min;
            Theme.write(data + "/" + kind + ".json", JSON.stringify(j));
            win[kind] = j;
        }));
    }
    readonly property var days: { const r = []; for (let i = 13; i >= 0; i--) { const d = new Date(); d.setDate(d.getDate() - i); r.push(day(d)); } return r; }
    function hm(m) { m = Math.round(m || 0); return m >= 60 ? Math.floor(m / 60) + "ч " + (m % 60) + "м" : m + "м"; }
    function sum(o, n) { return days.slice(14 - n).reduce((a, d) => a + (o[d] || 0), 0); }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: win.load() }

    Component.onCompleted: Theme.exec("mkdir -p " + Theme.quote(notes))
    onAct: a => {
        if (a === "view") view = true;
        if (a === "run") { left = 25 * 60 - 437; running = true; }
        if (a === "demo") { code = { [days[13]]: 95, [days[12]]: 40, [days[10]]: 180, [days[8]]: 64 }; focus = { [days[13]]: 50, [days[10]]: 100 }; }
        if (a === "first" && notesModel.count) openNote(notesModel.get(0, "filePath"));
    }
    Shortcut { sequence: "Ctrl+N"; onActivated: win.newNote() }
    Shortcut { sequence: "Ctrl+E"; onActivated: win.view = !win.view }
    Shortcut { sequence: "Ctrl+Space"; onActivated: win.running = !win.running }

    // ── список заметок ──
    FolderListModel {
        id: notesModel
        folder: "file://" + win.notes
        nameFilters: ["*.md"]
        showDirs: false
        sortField: FolderListModel.Time
    }
    Item {
        id: side
        x: 12; y: 12; width: 220; height: win.area.height - 24
        Label { text: "ЗАМЕТКИ"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim; height: 24 }
        HeadBtn { anchors.right: parent.right; glyph: "+"; tip: "новая заметка (Ctrl+N)"; onClicked: win.newNote() }
        ListView {
            y: 30; width: parent.width; height: parent.height - 30; clip: true; spacing: 2
            model: notesModel
            delegate: Rectangle {
                required property string fileName
                required property string filePath
                required property var fileModified
                readonly property bool on: win.note === filePath
                width: ListView.view.width; height: 42; radius: 7
                color: on ? Qt.alpha(Theme.sel, 0.35) : nm.containsMouse ? Qt.alpha(Theme.head, 0.9) : "transparent"
                border.width: on ? 1 : 0; border.color: Qt.alpha(Theme.acc, 0.4)
                Label { x: 10; y: 5; width: parent.width - 20; elide: Text.ElideRight; color: parent.on ? Theme.text : Theme.dim; text: parent.fileName.replace(/\.md$/, "") }
                Label { x: 10; y: 23; font.pixelSize: 10; color: Theme.faint; text: Qt.formatDateTime(parent.fileModified, "dd.MM hh:mm") }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: win.openNote(parent.filePath) }
            }
            Label { visible: notesModel.count === 0; y: 10; x: 6; color: Theme.faint; font.pixelSize: 12; text: "пусто — Ctrl+N" }
        }
    }

    // ── редактор / вид ──
    Rectangle {
        id: page
        x: 244; y: 12; width: win.area.width - x - right.width - 24; height: win.area.height - 24
        radius: 8; color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
        Item {
            id: head
            width: parent.width; height: 38
            Label { x: 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 200; elide: Text.ElideMiddle; color: Theme.light
                    text: win.note ? Theme.base(win.note).replace(/\.md$/, "") : "выбери или создай заметку" }
            Chips { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    options: [[false, "текст"], [true, "вид"]]; value: win.view; onPicked: v => win.view = v }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(Theme.acc, 0.12) }
        }
        Flickable {
            id: fl
            x: 16; y: 46; width: parent.width - 28; height: parent.height - 54; clip: true
            contentHeight: win.view ? md.implicitHeight : ed.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            TextEdit {
                id: ed
                visible: !win.view && win.note !== ""
                width: fl.width; wrapMode: TextEdit.Wrap
                font.family: Theme.mono; font.pixelSize: 14; color: Theme.text
                selectionColor: Theme.sel; selectedTextColor: Theme.text; selectByMouse: true
                textFormat: TextEdit.PlainText
                onTextChanged: if (!win.loading) saveTimer.restart()
                onCursorRectangleChanged: {   // курсор не уходит за край при прокрутке
                    if (cursorRectangle.y < fl.contentY) fl.contentY = cursorRectangle.y;
                    else if (cursorRectangle.y + cursorRectangle.height > fl.contentY + fl.height) fl.contentY = cursorRectangle.y + cursorRectangle.height - fl.height;
                }
            }
            Text {
                id: md
                visible: win.view
                width: fl.width; wrapMode: Text.Wrap
                font.family: Theme.mono; font.pixelSize: 14; color: Theme.text; linkColor: Theme.light
                textFormat: Text.MarkdownText; text: ed.text
                onLinkActivated: l => Qt.openUrlExternally(l)
            }
        }
    }

    // ── таймер и статистика ──
    Column {
        id: right
        x: win.area.width - width - 12; y: 12; width: 300; spacing: 12
        Rectangle {
            width: parent.width; height: 230; radius: 8; color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
            Label { x: 14; y: 12; text: "ПОМИДОРО"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim }
            Chips { x: 14; y: 38; options: [["work", "25 работа"], ["short", "5 отдых"], ["long", "15 длинный"]]; value: win.mode; onPicked: m => win.setMode(m) }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: 72
                font.family: Theme.mono; font.pixelSize: 54; font.bold: true
                color: win.running ? (win.mode === "work" ? Theme.light : Theme.green) : Theme.dim
                text: Math.floor(win.left / 60) + ":" + String(win.left % 60).padStart(2, "0")
            }
            Rectangle {   // полоска прогресса
                x: 14; y: 150; width: parent.width - 28; height: 3; radius: 1.5; color: Qt.alpha(Theme.acc, 0.15)
                Rectangle { height: parent.height; radius: 1.5; color: Theme.acc; width: parent.width * (1 - win.left / (win.lengths[win.mode] * 60)) }
            }
            Row {
                x: 14; y: 168; spacing: 8
                Btn { label: win.running ? "пауза" : "старт"; accent: !win.running; onClicked: win.running = !win.running }
                Btn { label: "сброс"; onClicked: win.setMode(win.mode) }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 14; y: 178; spacing: 4
                Repeater { model: Math.max(4, win.doneToday)
                    Rectangle { width: 10; height: 10; radius: 5; color: index < win.doneToday ? Theme.acc : Qt.alpha(Theme.acc, 0.15) } }
            }
        }
        Rectangle {
            width: parent.width; height: 260; radius: 8; color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
            Label { x: 14; y: 12; text: "14 ДНЕЙ"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 14; y: 12; spacing: 10
                Row { spacing: 4; Rectangle { width: 8; height: 8; radius: 2; color: Theme.acc; anchors.verticalCenter: parent.verticalCenter } Label { font.pixelSize: 11; color: Theme.dim; text: "код" } }
                Row { spacing: 4; Rectangle { width: 8; height: 8; radius: 2; color: Theme.green; anchors.verticalCenter: parent.verticalCenter } Label { font.pixelSize: 11; color: Theme.dim; text: "фокус" } }
            }
            Item {
                id: chart
                x: 14; y: 40; width: parent.width - 28; height: 130
                readonly property real peak: Math.max(60, ...win.days.map(d => Math.max(win.code[d] || 0, win.focus[d] || 0)))
                Repeater {
                    model: win.days
                    Item {
                        required property string modelData
                        required property int index
                        x: index * chart.width / 14; width: chart.width / 14; height: chart.height
                        Rectangle { x: 2; width: parent.width / 2 - 2; anchors.bottom: parent.bottom; radius: 2; color: Theme.acc
                                    height: Math.max(1, chart.height * (win.code[parent.modelData] || 0) / chart.peak) }
                        Rectangle { x: parent.width / 2; width: parent.width / 2 - 2; anchors.bottom: parent.bottom; radius: 2; color: Theme.green
                                    height: Math.max(1, chart.height * (win.focus[parent.modelData] || 0) / chart.peak) }
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(Theme.acc, 0.3) }
            }
            Label { x: 14; y: 174; font.pixelSize: 10; color: Theme.faint; text: win.days[0].slice(5).split("-").reverse().join(".") }
            Label { anchors.right: parent.right; anchors.rightMargin: 14; y: 174; font.pixelSize: 10; color: Theme.faint; text: "сегодня" }
            Column {
                x: 14; y: 196; spacing: 3
                Label { font.pixelSize: 12; color: Theme.text; text: "сегодня   код " + win.hm(win.code[win.day()]) + " · фокус " + win.hm(win.focus[win.day()]) }
                Label { font.pixelSize: 12; color: Theme.dim; text: "за неделю код " + win.hm(win.sum(win.code, 7)) + " · фокус " + win.hm(win.sum(win.focus, 7)) }
            }
        }
    }
}
