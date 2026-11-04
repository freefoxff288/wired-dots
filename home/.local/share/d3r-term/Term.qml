// D3R Term — терминал в стиле D3R (движок qmltermwidget, как в cool-retro-term). drop.qml — он же, выпадающий по F12.
// Клавиши: Ctrl+Shift+T/W — вкладка, Ctrl+Tab / Ctrl+Shift+Tab — следующая/предыдущая, Alt+1..9 — вкладка по номеру,
//          Ctrl+Shift+C/V — копировать/вставить, Ctrl+Shift+=/-/0 — размер шрифта, F11 — полный экран,
//          Ctrl+Shift+E — файлы, Ctrl+Shift+K — избранные команды, Ctrl+клик — открыть ссылку / файл / папку.
// Файлы: клик по папке — войти, двойной клик по файлу или перетаскивание в терминал — вставить путь.
import QtQuick
import QtQuick.Window
import QtCore
import Qt.labs.folderlistmodel
import QMLTermWidget
import "../d3r-themes/themes.js" as T

Window {
    id: win
    width: 980; height: 620; minimumWidth: 520; minimumHeight: 300
    visible: true
    color: "transparent"
    flags: drop ? Qt.FramelessWindowHint : Qt.Window | Qt.FramelessWindowHint
    title: (cur ? cur.title + " — " : "") + "D3R Term"

    property bool drop: false                 // выпадающий режим (drop.qml)
    readonly property string mono: "FiraCode Nerd Font Mono"
    // d3r-term --dir ПАПКА — где открыть первую вкладку (так зовёт D3R Files)
    readonly property string startDir: { const a = Qt.application.arguments, i = a.indexOf("--dir"); return i >= 0 && a[i + 1] ? a[i + 1] : home; }
    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", "")
    property int curIndex: 0
    property var cur: pages.count ? pages.itemAt(curIndex) : null
    readonly property bool maxed: visibility === Window.Maximized || visibility === Window.FullScreen
    function short(p) { return p && p.startsWith(home) ? "~" + p.slice(home.length) : (p || "~"); }
    function pad(n) { return n < 10 ? "0" + n : "" + n; }
    function quote(p) { return /^[\w@%+=:,.\/~-]+$/.test(p) ? p : "'" + p.replace(/'/g, "'\\''") + "'"; }   // для shell
    function size(b) { return b < 1024 ? b + " B" : b < 1048576 ? (b / 1024).toFixed(0) + " K" : b < 1073741824 ? (b / 1048576).toFixed(1) + " M" : (b / 1073741824).toFixed(1) + " G"; }
    function baseName(p) { return p.replace(/\/+$/, "").split("/").pop() || "/"; }

    // ── настройки: ~/.config/d3r-term.conf ──
    Settings {
        id: cfg
        location: "file://" + win.home + "/.config/d3r-term.conf"
        property int fontSize: 15
        property real opacity: 0.94           // непрозрачность фона
        property bool glow: true
        property real glowStrength: 0.35
        property bool scanlines: true
        property bool follow: true            // панель файлов идёт за папкой терминала
        property string fileView: "list"      // list | tiles
        property string favs: JSON.stringify([["claude", "claude"], ["btop", "btop"], ["обновить систему", "sudo pacman -Syu"]])
        property string marks: JSON.stringify([win.home + "/wired-dots", win.home + "/.config", win.home + "/.local/share"])
    }
    property var favs: JSON.parse(cfg.favs)
    function saveFavs(l) { favs = l; cfg.favs = JSON.stringify(l); }
    property var marks: JSON.parse(cfg.marks)
    function saveMarks(l) { marks = l; cfg.marks = JSON.stringify(l); }

    // ── тема общая на весь рабочий стол (~/.local/share/d3r-themes): id в ~/.config/d3r-theme, ──
    // выбор здесь пишет туда же, а служба d3r-theme перекрашивает остальное (обои, Plasma, виджеты, starship…)
    property string themeId: "wired"
    readonly property var th: T.list.find(t => t.id === themeId) || T.list[0]
    function setTheme(id) {
        themeMenu.open = false;
        if (id === themeId) return;
        themeId = id;
        themeFx.restart();
        const x = new XMLHttpRequest();
        x.open("PUT", "file://" + home + "/.config/d3r-theme"); x.send(id + "\n");
    }
    Timer {   // тему могли сменить снаружи (d3r-theme, браузер)
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                const id = (x.responseText || "").trim();
                if (id && id !== win.themeId && T.list.some(t => t.id === id)) { win.themeId = id; themeFx.restart(); }
            };
            x.open("GET", "file://" + home + "/.config/d3r-theme"); x.send();
        }
    }
    Item {   // текущая палитра; цвета перетекают при смене темы
        id: pal
        property color bg: win.th.bg;       Behavior on bg { ColorAnimation { duration: 600 } }
        property color panel: win.th.panel; Behavior on panel { ColorAnimation { duration: 600 } }
        property color head: win.th.head;   Behavior on head { ColorAnimation { duration: 600 } }
        property color text: win.th.text;   Behavior on text { ColorAnimation { duration: 600 } }
        property color dim: win.th.dim;     Behavior on dim { ColorAnimation { duration: 600 } }
        property color acc: win.th.acc;     Behavior on acc { ColorAnimation { duration: 600 } }
        property color light: win.th.light; Behavior on light { ColorAnimation { duration: 600 } }
        property color sel: win.th.sel;     Behavior on sel { ColorAnimation { duration: 600 } }
        readonly property color faint: Qt.alpha(dim, 0.6)
    }

    // ── вкладки ──
    ListModel { id: tabs }   // {dir, cmd}
    function newTab(cmd) {
        tabs.append({ dir: cur ? cur.cwd : startDir, cmd: cmd || "" });
        curIndex = tabs.count - 1;
    }
    function closeTab(i) {
        if (tabs.count === 1) {
            if (!drop) { Qt.quit(); return; }
            tabs.append({ dir: home, cmd: "" }); hideDrop();   // выпадающий живёт всегда: свежая вкладка и спрятаться
        }
        tabs.remove(i);
        if (curIndex >= tabs.count || i < curIndex) curIndex = Math.max(0, curIndex - 1);
        switchFx.restart();
    }
    function go(i) { if (i >= 0 && i < tabs.count) curIndex = i; }
    function focusTerm() { if (cur) cur.term.forceActiveFocus(); }
    function insertPath(p) { cur.send(quote(p) + " "); filesDrawer.open = false; focusTerm(); }
    onCurIndexChanged: switchFx.restart()
    onCurChanged: Qt.callLater(focusTerm)

    // ── выпадающий режим: «звонок» от хоткея (F12) — файл, в который служба пишет время ──
    property string lastRing: ""
    Timer {
        interval: 120; running: win.drop; repeat: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                const v = (x.responseText || "").trim();
                if (v && v !== win.lastRing) { const first = win.lastRing === ""; win.lastRing = v; if (!first) win.toggleDrop(); }
            };
            x.open("GET", "file://" + Qt.application.arguments[Qt.application.arguments.length - 1]); x.send();
        }
    }
    function toggleDrop() { visible && !slideUp.running ? hideDrop() : showDrop(); }
    function showDrop() { slideUp.stop(); visible = true; requestActivate(); slideDown.restart(); focusTerm(); }
    function hideDrop() { if (visible) slideUp.restart(); }

    Component.onCompleted: {
        newTab();
        if (!drop) appear.start();
        const a = Qt.application.arguments, i = a.indexOf("--shot");   // самопроверка: снимок окна в файл и выход
        if (i >= 0) {
            shot.file = a[i + 1];
            const o = a.indexOf("--open"); if (o >= 0) for (const w of a[o + 1].split(",")) shotOpen[w]();
            const t = a.indexOf("--theme"); if (t >= 0) themeId = a[t + 1];
            const c = a.indexOf("--cmd"); if (c >= 0) tabs.setProperty(0, "cmd", a[c + 1]);
            const k = a.indexOf("--click"); if (k >= 0) shot.click = a[k + 1];
        }
    }
    readonly property var shotOpen: ({ files: () => filesDrawer.open = true, favs: () => favsDrawer.open = true,
                                       themes: () => themeMenu.open = true, settings: () => setMenu.open = true,
                                       tiles: () => cfg.fileView = "tiles", list: () => cfg.fileView = "list" })
    Timer {
        id: shot; property string file: ""; property string click: ""; interval: click ? 5000 : 2500; running: file !== ""
        onTriggered: {
            if (click) { const [x, y] = click.split(":").map(Number); click = ""; win.cur.openAt(Qt.point(x, y)); interval = 1000; restart(); return; }
            console.warn("SHOT", win.cur.proc, win.cur.cwd, win.cur.term.columns + "x" + win.cur.term.lines, win.cur.term.colorScheme, files.count);
            body.grabToImage(r => { r.saveToFile(file); Qt.callLater(Qt.quit); });
        }
    }

    Shortcut { sequence: "Ctrl+Shift+T"; onActivated: win.newTab() }
    Shortcut { sequence: "Ctrl+Shift+W"; onActivated: win.closeTab(win.curIndex) }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: win.go((win.curIndex + 1) % tabs.count) }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: win.go((win.curIndex + tabs.count - 1) % tabs.count) }
    Repeater { model: 9; Item { required property int index; Shortcut { sequence: "Alt+" + (index + 1); onActivated: win.go(index) } } }
    Shortcut { sequence: "Ctrl+Shift+C"; onActivated: win.cur.term.copyClipboard() }
    Shortcut { sequences: ["Ctrl+Shift+V", "Ctrl+V"]; onActivated: win.cur.term.pasteClipboard() }
    Shortcut { sequences: ["Ctrl+Shift+=", "Ctrl+Shift++"]; onActivated: cfg.fontSize = Math.min(32, cfg.fontSize + 1) }
    Shortcut { sequence: "Ctrl+Shift+-"; onActivated: cfg.fontSize = Math.max(8, cfg.fontSize - 1) }
    Shortcut { sequence: "Ctrl+Shift+0"; onActivated: cfg.fontSize = 15 }
    Shortcut { sequence: "F11"; enabled: !win.drop; onActivated: win.visibility === Window.FullScreen ? win.showNormal() : win.showFullScreen() }
    Shortcut { sequence: "Ctrl+Shift+E"; onActivated: filesDrawer.toggle() }
    Shortcut { sequence: "Ctrl+Shift+K"; onActivated: favsDrawer.toggle() }

    // ── Ctrl+клик: строка под курсором → ссылка / путь ──
    TextEdit { id: clipBridge; visible: false }   // мостик к буферу обмена (QML сам читать его не умеет)
    FolderListModel {   // проверка, что путь существует (асинхронно)
        id: probe
        property string target: ""
        showHidden: true; showDirs: true; showDotAndDotDot: false
        onStatusChanged: if (probe.status === FolderListModel.Ready && target) {
            const t = target, name = t.slice(t.lastIndexOf("/") + 1);
            let k = -1;
            for (let n = 0; n < probe.count; n++) if (probe.get(n, "fileName") === name) { k = n; break; }
            if (k < 0) return;              // список ещё старый или такого нет — ждём следующей загрузки
            target = "";
            const isDir = probe.isFolder(k);
            console.warn("OPEN", isDir ? "dir" : "file", t);
            if (isDir) { filesDrawer.enter(t); filesDrawer.open = true; }
            else Qt.openUrlExternally("file://" + t);
        }
    }
    function openToken(line, col, cwd) {
        if (!line || col >= line.length) return;
        const stop = /[\s'"`<>()\[\]{}|]/;
        let a = col, b = col;
        if (stop.test(line[col])) return;
        while (a > 0 && !stop.test(line[a - 1])) a--;
        while (b < line.length && !stop.test(line[b])) b++;
        let tok = line.slice(a, b).replace(/[.,;:!?]+$/, "");
        if (/^(https?|ftp):\/\/|^www\./.test(tok)) {
            console.warn("OPEN url", tok);
            Qt.openUrlExternally(tok.startsWith("www.") ? "https://" + tok : tok);
            return;
        }
        tok = tok.replace(/:\d+(:\d+)?$/, "");   // file.qml:120 → file.qml
        let p = tok.startsWith("~") ? home + tok.slice(1) : tok.startsWith("/") ? tok : cwd + "/" + tok;
        p = p.replace(/\/\.\//g, "/").replace(/\/+$/, "") || "/";
        const dir = p.slice(0, p.lastIndexOf("/")) || "/", name = p.slice(p.lastIndexOf("/") + 1);
        if (!name) return;
        probe.target = p;
        probe.folder = "file://" + dir;
    }

    component Glyph: Text { font.family: win.mono; color: pal.text; verticalAlignment: Text.AlignVCenter }
    component HeadBtn: Rectangle {   // кнопка в заголовке/панелях
        id: hb
        property string glyph
        property bool on: false
        property color tint: pal.light
        signal clicked()
        width: 26; height: 22; radius: 5
        color: on ? Qt.alpha(pal.sel, 0.35) : hbm.containsMouse ? Qt.alpha(pal.head, 0.95) : "transparent"
        Glyph { anchors.centerIn: parent; font.pixelSize: 13; text: hb.glyph; color: hb.on || hbm.containsMouse ? hb.tint : pal.dim }
        MouseArea { id: hbm; anchors.fill: parent; hoverEnabled: true; onClicked: hb.clicked() }
    }
    component Field: Rectangle {   // поле ввода
        id: fd
        property alias input: ti
        property string hint
        signal accepted()
        height: 30; radius: 6
        color: Qt.alpha(pal.head, 0.9)
        border.width: 1; border.color: Qt.alpha(pal.acc, ti.activeFocus ? 0.7 : 0.25)
        TextInput {
            id: ti
            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter; clip: true
            font.family: win.mono; font.pixelSize: 13; color: pal.text
            selectionColor: pal.sel; selectedTextColor: pal.text
            onAccepted: fd.accepted()
            Keys.onEscapePressed: win.focusTerm()
            Text { visible: !ti.text; anchors.verticalCenter: parent.verticalCenter; font: ti.font; color: pal.faint; text: fd.hint }
        }
    }
    component Row2: Item {   // строка настроек: подпись слева, управление справа
        property string label
        width: parent.width; height: 30
        Text { anchors.verticalCenter: parent.verticalCenter; font.family: win.mono; font.pixelSize: 12; color: pal.dim; text: "› " + parent.label }
    }
    component Toggle: Rectangle {
        id: tg
        property bool checked
        signal toggled(bool v)
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 34; height: 16; radius: 8
        color: checked ? Qt.alpha(pal.sel, 0.8) : Qt.alpha(pal.head, 0.95)
        border.width: 1; border.color: Qt.alpha(pal.acc, 0.4)
        Rectangle { width: 10; height: 10; radius: 5; y: 3; x: tg.checked ? 21 : 3; color: tg.checked ? pal.text : pal.dim
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
        MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: tg.toggled(!tg.checked) }
    }
    component Slide: Item {   // точечный ползунок, как шкалы в виджете мониторинга
        id: sl
        property real value; property real from: 0; property real to: 1
        signal moved(real v)
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
        width: 130; height: 16
        readonly property real k: (value - from) / (to - from)
        Row {
            anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Repeater { model: 20
                Rectangle { required property int index; width: 4.5; height: 9; radius: 1
                            color: (index + 0.5) / 20 <= sl.k ? pal.acc : Qt.alpha(pal.acc, 0.15) } }
        }
        MouseArea {
            anchors.fill: parent
            function set(x) { sl.moved(sl.from + Math.max(0, Math.min(1, x / width)) * (sl.to - sl.from)); }
            onPressed: m => set(m.x); onPositionChanged: m => set(m.x)
        }
    }
    component FileItem: Item {   // строка или плитка в панели файлов
        id: fr
        required property string fileName
        required property string filePath
        required property bool fileIsDir
        required property var fileSize
        property bool tile: false
        readonly property bool hidden: fileName.startsWith(".")
        Rectangle { anchors.fill: parent; anchors.margins: fr.tile ? 2 : 0; radius: 5; color: fm.containsMouse ? Qt.alpha(pal.head, 0.95) : "transparent"
                    border.width: fm.containsMouse ? 1 : 0; border.color: Qt.alpha(pal.acc, 0.3) }
        Glyph {
            x: fr.tile ? 0 : 8; y: fr.tile ? 8 : 0; width: fr.tile ? parent.width : implicitWidth; height: fr.tile ? 32 : parent.height
            horizontalAlignment: fr.tile ? Text.AlignHCenter : Text.AlignLeft
            font.pixelSize: fr.tile ? 28 : 14; text: fr.fileIsDir ? "󰉋" : "󰈔"
            color: fr.fileIsDir ? (fr.hidden ? pal.dim : pal.acc) : pal.faint
        }
        Text {
            x: fr.tile ? 4 : 30; y: fr.tile ? 42 : 0
            width: fr.tile ? parent.width - 8 : parent.width - 30 - sz.width - 16; height: fr.tile ? 30 : parent.height
            verticalAlignment: fr.tile ? Text.AlignTop : Text.AlignVCenter; horizontalAlignment: fr.tile ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: fr.tile ? Text.WrapAnywhere : Text.NoWrap; maximumLineCount: fr.tile ? 2 : 1
            elide: Text.ElideRight; textFormat: Text.PlainText
            font.family: win.mono; font.pixelSize: fr.tile ? 11 : 13
            color: fr.hidden ? pal.dim : fr.fileIsDir ? pal.light : pal.text
            text: fr.fileName
        }
        Text { id: sz; visible: !fr.tile; anchors.right: parent.right; anchors.rightMargin: 8; height: parent.height; verticalAlignment: Text.AlignVCenter
               font.family: win.mono; font.pixelSize: 11; color: pal.faint; text: fr.fileIsDir ? "" : win.size(fr.fileSize) }

        Item {   // то, что тащим: настоящий drag-n-drop, работает и в другие программы
            id: ghost
            width: parent.width; height: parent.height
            Drag.active: fm.drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: { "text/uri-list": "file://" + encodeURI(fr.filePath) + "\r\n", "text/plain": fr.filePath }
        }
        MouseArea {
            id: fm
            anchors.fill: parent; hoverEnabled: true
            drag.target: ghost
            onClicked: if (fr.fileIsDir) filesDrawer.enter(fr.filePath)
            onDoubleClicked: if (!fr.fileIsDir) win.insertPath(fr.filePath)
            onReleased: { ghost.x = 0; ghost.y = 0; }
        }
    }

    // ══════════ корпус ══════════
    Rectangle {
        id: body
        anchors.fill: parent
        radius: win.maxed ? 0 : 10
        topLeftRadius: win.drop ? 0 : radius; topRightRadius: win.drop ? 0 : radius
        color: Qt.alpha(pal.bg, cfg.opacity)
        border.width: win.maxed ? 0 : 1
        border.color: Qt.alpha(pal.acc, 0.4)
        clip: true
        SequentialAnimation {   // звонок терминала: рамка вспыхивает
            id: bellFx
            ColorAnimation { target: body; property: "border.color"; to: pal.light; duration: 90 }
            ColorAnimation { target: body; property: "border.color"; to: Qt.alpha(pal.acc, 0.4); duration: 600 }
        }
        transform: [Scale { id: sc; origin.y: 20; yScale: 1 }, Translate { id: slide; y: 0 }]
        ParallelAnimation {   // появление, как у navi
            id: appear
            NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 140 }
            NumberAnimation { target: sc; property: "yScale"; from: 0.03; to: 1; duration: 260; easing.type: Easing.OutBack }
        }
        NumberAnimation { id: slideDown; target: slide; property: "y"; from: -win.height; to: 0; duration: 260; easing.type: Easing.OutCubic }
        SequentialAnimation {
            id: slideUp
            NumberAnimation { target: slide; property: "y"; to: -win.height; duration: 200; easing.type: Easing.InCubic }
            ScriptAction { script: win.visible = false }
        }

        // ── заголовок: D3R // term · вкладки · кнопки · время · окно ──
        Item {
            id: bar
            width: parent.width; height: 36
            MouseArea {
                anchors.fill: parent; enabled: !win.drop
                onPressed: win.startSystemMove()
                onDoubleClicked: win.maxed ? win.showNormal() : win.showMaximized()
            }
            Text {
                id: brand
                x: 16; anchors.verticalCenter: parent.verticalCenter
                font.family: win.mono; font.pixelSize: 13; textFormat: Text.StyledText; color: pal.dim
                text: "<b><font color='" + pal.acc + "'>D3R</font></b> // " + (win.drop ? "drop" : "term")
            }
            Row {
                id: tabRow
                x: brand.x + brand.width + 18; height: parent.height; spacing: 2
                Repeater {
                    model: tabs
                    Item {
                        id: tab
                        required property int index
                        readonly property bool on: index === win.curIndex
                        readonly property var page: pages.itemAt(index)
                        width: Math.min(190, (bar.width - tabRow.x - winBtns.width - 60) / Math.max(1, tabs.count) - 2)
                        height: parent.height
                        Rectangle {   // подсветка активной
                            anchors.fill: parent; anchors.topMargin: 6; anchors.bottomMargin: 4; radius: 6
                            color: tab.on ? Qt.alpha(pal.head, 0.95) : hov.containsMouse ? Qt.alpha(pal.head, 0.5) : "transparent"
                            border.width: tab.on ? 1 : 0; border.color: Qt.alpha(pal.acc, 0.4)
                        }
                        Rectangle {   // полоска снизу у активной
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 4; anchors.horizontalCenter: parent.horizontalCenter
                            height: 2; radius: 1; color: pal.acc
                            width: tab.on ? parent.width - 20 : 0
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                        Rectangle {   // в фоновой вкладке что-то вывелось
                            x: 6; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1
                            width: 5; height: 5; radius: 2.5; color: pal.light
                            visible: !!tab.page && tab.page.unread
                            SequentialAnimation on opacity { running: parent.visible; loops: Animation.Infinite
                                NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } }
                        }
                        Text {
                            x: 14; width: parent.width - 38; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1
                            elide: Text.ElideRight; textFormat: Text.StyledText
                            font.family: win.mono; font.pixelSize: 12
                            color: tab.on ? pal.text : pal.dim
                            text: "<font color='" + (tab.on ? pal.acc : pal.faint) + "'>" + win.pad(tab.index + 1) + "</font> "
                                  + (tab.page ? tab.page.proc : "")
                        }
                        MouseArea {
                            id: hov
                            anchors.fill: parent; hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: e => e.button === Qt.MiddleButton ? win.closeTab(tab.index) : win.go(tab.index)
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1
                            visible: hov.containsMouse || tab.on
                            font.family: win.mono; font.pixelSize: 12
                            color: xa.containsMouse ? "#e8607e" : pal.faint
                            text: "✕"
                            MouseArea { id: xa; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; onClicked: win.closeTab(tab.index) }
                        }
                    }
                }
                Text {
                    height: parent.height; verticalAlignment: Text.AlignVCenter; leftPadding: 6; rightPadding: 6
                    font.family: win.mono; font.pixelSize: 16
                    color: plus.containsMouse ? pal.light : pal.faint
                    text: "+"
                    MouseArea { id: plus; anchors.fill: parent; hoverEnabled: true; onClicked: win.newTab() }
                }
            }
            Row {
                id: winBtns
                anchors.right: parent.right; anchors.rightMargin: 10; height: parent.height; spacing: 4
                HeadBtn { anchors.verticalCenter: parent.verticalCenter; glyph: "󰉋"; on: filesDrawer.open; onClicked: filesDrawer.toggle() }
                HeadBtn { anchors.verticalCenter: parent.verticalCenter; glyph: "󰓎"; on: favsDrawer.open; onClicked: favsDrawer.toggle() }
                HeadBtn { id: themeBtn; anchors.verticalCenter: parent.verticalCenter; glyph: "󰏘"; on: themeMenu.open; onClicked: { setMenu.open = false; themeMenu.open = !themeMenu.open; } }
                HeadBtn { id: setBtn; anchors.verticalCenter: parent.verticalCenter; glyph: "󰒓"; on: setMenu.open; onClicked: { themeMenu.open = false; setMenu.open = !setMenu.open; } }
                Text {
                    id: clock
                    height: parent.height; verticalAlignment: Text.AlignVCenter; leftPadding: 10; rightPadding: 10
                    font.family: win.mono; font.pixelSize: 12; color: pal.dim; textFormat: Text.StyledText
                    property string t: ""
                    text: "PRESENT TIME <font color='" + pal.light + "'>" + t + "</font>"
                    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
                        onTriggered: { const d = new Date(); clock.t = win.pad(d.getHours()) + ":" + win.pad(d.getMinutes()) + ":" + win.pad(d.getSeconds()); } }
                }
                HeadBtn { visible: !win.drop; anchors.verticalCenter: parent.verticalCenter; glyph: "─"; onClicked: win.showMinimized() }
                HeadBtn { visible: !win.drop; anchors.verticalCenter: parent.verticalCenter; glyph: "▢"; onClicked: win.maxed ? win.showNormal() : win.showMaximized() }
                HeadBtn { anchors.verticalCenter: parent.verticalCenter; glyph: win.drop ? "󰁝" : "✕"; tint: win.drop ? pal.light : "#e8607e"
                          onClicked: win.drop ? win.hideDrop() : win.close() }
            }
        }
        Rectangle { y: bar.height; x: 12; width: parent.width - 24; height: 1; color: Qt.alpha(pal.acc, 0.3) }

        // ── терминалы ──
        Item {
            id: area
            x: 12; y: bar.height + 8; width: parent.width - 24; height: parent.height - y - status.height - 4
            Repeater {
                id: pages
                model: tabs
                Item {
                    id: page
                    required property int index
                    required property string dir
                    required property string cmd
                    anchors.fill: parent
                    visible: index === win.curIndex
                    onVisibleChanged: if (visible) unread = false
                    property alias term: term
                    property string proc: "zsh"
                    property string title: "zsh"
                    property string cwd: dir
                    property bool unread: false
                    property real signal: 0          // «уровень сигнала»: растёт от ввода/вывода, затухает
                    function send(text) { ses.sendText(text); }
                    Timer {   // свойства KSession не сообщают об изменениях — опрашиваем
                        interval: 700; running: true; repeat: true
                        onTriggered: { page.proc = ses.foregroundProcessName || "zsh"; page.title = ses.title || page.proc; page.cwd = ses.currentDir || page.dir; }
                    }
                    // строка под точкой: тройной клик выделяет строку, копируем её через буфер (и возвращаем буфер как был)
                    function openAt(p) {
                        const cw = term.width / term.columns, ch = term.height / term.lines;
                        const x = Math.floor(p.x / cw) * cw + cw / 2, y = Math.floor(p.y / ch) * ch + ch / 2;
                        clipBridge.text = ""; clipBridge.paste(); const saved = clipBridge.text;
                        term.simulateMouseDoubleClick(x, y, Qt.LeftButton, Qt.LeftButton, Qt.NoModifier);
                        term.simulateMousePress(x, y, Qt.LeftButton, Qt.LeftButton, Qt.NoModifier);
                        term.simulateMouseRelease(x, y, Qt.LeftButton, Qt.NoButton, Qt.NoModifier);
                        term.copyClipboard();
                        clipBridge.text = ""; clipBridge.paste(); const line = clipBridge.text.split("\n")[0];
                        if (saved) { clipBridge.text = saved; clipBridge.selectAll(); clipBridge.copy(); }
                        unselect.at = Qt.point(x, y); unselect.restart();
                        win.openToken(line, Math.floor(p.x / cw), page.cwd);
                    }

                    Timer {   // снять выделение строки; раньше нельзя — клик засчитается как четвёртый в серии
                        id: unselect; property point at; interval: 500
                        onTriggered: { term.simulateMousePress(at.x, at.y, Qt.LeftButton, Qt.LeftButton, Qt.NoModifier);
                                       term.simulateMouseRelease(at.x, at.y, Qt.LeftButton, Qt.NoButton, Qt.NoModifier); }
                    }
                    QMLTermWidget {
                        id: term
                        anchors.fill: parent; anchors.rightMargin: 8
                        font.family: win.mono; font.pixelSize: cfg.fontSize
                        colorScheme: win.th.scheme
                        antialiasText: true
                        blinkingCursor: true
                        session: QMLTermSession {
                            id: ses
                            initialWorkingDirectory: page.dir
                            onFinished: win.closeTab(page.index)
                            onTermKeyPressed: page.signal = Math.min(1, page.signal + 0.15)
                        }
                        onScrollbarParamsChanged: { page.signal = Math.min(1, page.signal + 0.3); if (!page.visible) page.unread = true; }
                        onNotifyBell: bellFx.restart()
                        Component.onCompleted: ses.startShellProgram()
                        TapHandler { acceptedModifiers: Qt.ControlModifier; onTapped: (ev, b) => page.openAt(ev.position) }
                        // фон прозрачный (его рисует корпус), вокруг текста — мягкое свечение
                        layer.enabled: true
                        layer.smooth: true   // нужна линейная фильтрация для дешёвого свечения
                        layer.effect: ShaderEffect {
                            property color bgc: win.th.bg
                            property real bgAlpha: 0
                            property real glow: cfg.glow ? cfg.glowStrength : 0
                            property size px: Qt.size(1 / Math.max(1, term.width), 1 / Math.max(1, term.height))
                            fragmentShader: "glow.frag.qsb"
                        }
                    }
                    Timer {   // команда для новой вкладки: ждём, пока шелл загрузится и отработает d3rfetch, иначе ввод теряется
                        property string shell: ""; property bool busy: false; property int waited: 0
                        interval: 150; repeat: true; running: page.cmd !== ""
                        onTriggered: {
                            waited += interval;
                            const fg = ses.foregroundProcessName;
                            if (!shell) shell = (ses.shellProgram || "zsh").split("/").pop();
                            if (fg && fg !== shell) busy = true;
                            else if (fg === shell && (busy || waited >= 1200) || waited > 8000) { ses.sendText(page.cmd + "\r"); stop(); }
                        }
                    }
                    Timer { interval: 80; running: page.signal > 0; repeat: true; onTriggered: page.signal = Math.max(0, page.signal - 0.06) }

                    Rectangle {   // тонкий скроллбар, виден только когда есть история
                        readonly property int total: term.lines + term.scrollbarMaximum - term.scrollbarMinimum
                        visible: term.scrollbarMaximum > 0
                        anchors.right: parent.right; width: 3; radius: 1.5
                        height: Math.max(20, parent.height * term.lines / Math.max(1, total))
                        y: (parent.height - height) * (term.scrollbarCurrentValue - term.scrollbarMinimum) / Math.max(1, term.scrollbarMaximum - term.scrollbarMinimum)
                        color: Qt.alpha(pal.acc, term.scrollbarCurrentValue < term.scrollbarMaximum ? 0.8 : 0.3)
                    }
                }
            }
            DropArea {   // файлы из панели или из Dolphin → пути в командную строку
                id: drop
                anchors.fill: parent
                onEntered: d => d.accept(Qt.CopyAction)
                onDropped: d => {
                    const paths = (d.hasUrls ? d.urls.map(u => decodeURIComponent(u.toString().replace(/^file:\/\//, ""))) : [d.text]).filter(p => p);
                    if (!paths.length) return;
                    win.cur.send(paths.map(win.quote).join(" ") + " ");
                    d.accept(Qt.CopyAction);
                    filesDrawer.open = false;
                    win.focusTerm();
                }
                Rectangle {   // подсказка, пока несут файл
                    anchors.fill: parent; radius: 8
                    visible: drop.containsDrag
                    color: Qt.alpha(pal.sel, 0.12)
                    border.width: 1; border.color: Qt.alpha(pal.acc, 0.7)
                    Text { anchors.centerIn: parent; font.family: win.mono; font.pixelSize: 14; color: pal.light; text: "› drop to paste path_" }
                }
            }
        }

        Canvas {   // строки развёртки поверх всего, еле заметные
            anchors.fill: parent
            visible: cfg.scanlines
            onPaint: { const g = getContext("2d"); g.reset(); g.fillStyle = Qt.rgba(0, 0, 0, 0.13); for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1); }
            onHeightChanged: requestPaint()
        }
        Rectangle {   // мягкое свечение сверху, как от ЭЛТ
            y: bar.height + 1; width: parent.width; height: 70
            gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(pal.acc, 0.07) } GradientStop { position: 1; color: "transparent" } }
        }

        // смена вкладки: короткая вспышка-развёртка
        Rectangle {
            id: sweep
            width: parent.width; height: 2; opacity: 0
            color: pal.light
            SequentialAnimation {
                id: switchFx
                PropertyAction { target: sweep; property: "opacity"; value: 0.5 }
                ParallelAnimation {
                    NumberAnimation { target: sweep; property: "y"; from: area.y; to: area.y + area.height; duration: 260; easing.type: Easing.InQuad }
                    NumberAnimation { target: sweep; property: "opacity"; to: 0; duration: 260 }
                }
            }
        }

        // ══════════ панель файлов (слева) ══════════
        Rectangle {
            id: filesDrawer
            property bool open: false
            property string manual: win.home
            readonly property string dir: cfg.follow && win.cur ? win.cur.cwd : manual
            readonly property bool marked: win.marks.indexOf(dir) >= 0
            function toggle() { open = !open; if (!open) win.focusTerm(); }
            function enter(p) { manual = p; cfg.follow = false; }
            y: bar.height + 1; height: status.y - y; width: Math.min(380, parent.width * 0.45)
            x: open ? 0 : -width - 2
            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            visible: x > -width - 1
            color: Qt.alpha(pal.panel, Math.max(0.92, cfg.opacity))
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.alpha(pal.acc, 0.4) }
            MouseArea { anchors.fill: parent }   // клики не проваливаются в терминал

            Text {
                x: 14; y: 10; width: parent.width - 28; elide: Text.ElideMiddle
                font.family: win.mono; font.pixelSize: 12; color: pal.dim; textFormat: Text.StyledText
                text: "<b><font color='" + pal.acc + "'>FILES</font></b> // " + win.short(filesDrawer.dir)
            }
            Row {
                x: 10; y: 32; spacing: 4
                HeadBtn { glyph: "󰁝"; onClicked: filesDrawer.enter(filesDrawer.dir.replace(/\/[^\/]+\/?$/, "") || "/") }
                HeadBtn { glyph: "~"; onClicked: filesDrawer.enter(win.home) }
                HeadBtn { glyph: "󰁪"; on: cfg.follow; onClicked: cfg.follow = !cfg.follow }
                HeadBtn { glyph: filesDrawer.marked ? "󰃀" : "󰃃"; on: filesDrawer.marked   // закладка на эту папку
                          onClicked: win.saveMarks(filesDrawer.marked ? win.marks.filter(m => m !== filesDrawer.dir) : win.marks.concat([filesDrawer.dir])) }
                HeadBtn { glyph: cfg.fileView === "tiles" ? "󰕰" : "󰉹"; onClicked: cfg.fileView = cfg.fileView === "tiles" ? "list" : "tiles" }
            }
            HeadBtn {
                anchors.right: parent.right; anchors.rightMargin: 10; y: 32; width: 48
                glyph: "cd ›"
                onClicked: { win.cur.send("cd " + win.quote(filesDrawer.dir) + "\r"); win.focusTerm(); }
            }
            Flow {   // закладки: клик — перейти, средняя кнопка — убрать
                id: markFlow
                x: 10; y: 62; width: parent.width - 20; spacing: 4
                Repeater {
                    model: win.marks
                    Rectangle {
                        id: mk
                        required property string modelData
                        readonly property bool on: modelData === filesDrawer.dir
                        width: mkT.implicitWidth + 16; height: 22; radius: 11
                        color: on ? Qt.alpha(pal.sel, 0.45) : mkM.containsMouse ? Qt.alpha(pal.head, 0.95) : Qt.alpha(pal.head, 0.5)
                        border.width: 1; border.color: Qt.alpha(pal.acc, on ? 0.6 : 0.2)
                        Text { id: mkT; anchors.centerIn: parent; font.family: win.mono; font.pixelSize: 11; color: mk.on ? pal.text : pal.light; text: "󰃀 " + win.baseName(mk.modelData) }
                        MouseArea { id: mkM; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    onClicked: e => e.button === Qt.MiddleButton ? win.saveMarks(win.marks.filter(m => m !== mk.modelData)) : filesDrawer.enter(mk.modelData) }
                    }
                }
            }
            Rectangle { id: fsep; x: 10; y: markFlow.y + (win.marks.length ? markFlow.height + 6 : 0); width: parent.width - 20; height: 1; color: Qt.alpha(pal.acc, 0.2) }

            FolderListModel {
                id: files
                folder: "file://" + filesDrawer.dir
                showHidden: true; showDotAndDotDot: false; showDirsFirst: true; sortCaseSensitive: false
            }
            ListView {
                id: fileList
                visible: cfg.fileView !== "tiles"
                x: 6; y: fsep.y + 4; width: parent.width - 12; height: parent.height - y - 26
                clip: true; boundsBehavior: Flickable.StopAtBounds
                model: files
                delegate: FileItem { width: fileList.width; height: 26 }
            }
            GridView {
                id: fileGrid
                visible: cfg.fileView === "tiles"
                x: 6; y: fsep.y + 4; width: parent.width - 12; height: parent.height - y - 26
                clip: true; boundsBehavior: Flickable.StopAtBounds
                cellWidth: width / Math.max(1, Math.floor(width / 84)); cellHeight: 80
                model: files
                delegate: FileItem { tile: true; width: fileGrid.cellWidth; height: fileGrid.cellHeight }
            }
            Text { anchors.centerIn: fileList; visible: files.count === 0 && files.status === FolderListModel.Ready
                   font.family: win.mono; font.pixelSize: 12; color: pal.faint; text: "empty layer_" }
            Text {
                x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                font.family: win.mono; font.pixelSize: 11; color: pal.faint
                text: files.count + " entries · drag into terminal to paste path"
            }
        }

        // ══════════ избранные команды (справа) ══════════
        Rectangle {
            id: favsDrawer
            property bool open: false
            function toggle() { open = !open; if (!open) win.focusTerm(); }
            function run(cmd, inNewTab) {
                if (inNewTab) win.newTab(cmd); else win.cur.send(cmd + "\r");
                open = false; win.focusTerm();
            }
            function add() {
                const c = newCmd.input.text.trim(); if (!c) return;
                win.saveFavs(win.favs.concat([[newName.input.text.trim() || c, c]]));
                newName.input.text = ""; newCmd.input.text = "";
            }
            y: bar.height + 1; height: status.y - y; width: Math.min(340, parent.width * 0.45)
            x: open ? parent.width - width : parent.width + 2
            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            visible: x < parent.width + 1
            color: Qt.alpha(pal.panel, Math.max(0.92, cfg.opacity))
            Rectangle { width: 1; height: parent.height; color: Qt.alpha(pal.acc, 0.4) }
            MouseArea { anchors.fill: parent }

            Text {
                x: 16; y: 10
                font.family: win.mono; font.pixelSize: 12; color: pal.dim; textFormat: Text.StyledText
                text: "<b><font color='" + pal.acc + "'>FAVS</font></b> // commands"
            }
            Rectangle { x: 12; y: 34; width: parent.width - 24; height: 1; color: Qt.alpha(pal.acc, 0.2) }
            ListView {
                id: favList
                x: 8; y: 40; width: parent.width - 16; height: addBox.y - y - 8
                clip: true; boundsBehavior: Flickable.StopAtBounds; spacing: 2
                model: win.favs
                delegate: Item {
                    id: fv
                    required property var modelData
                    required property int index
                    width: favList.width; height: 44
                    Rectangle { anchors.fill: parent; radius: 6; color: fvm.containsMouse ? Qt.alpha(pal.head, 0.95) : "transparent"
                                border.width: fvm.containsMouse ? 1 : 0; border.color: Qt.alpha(pal.acc, 0.35)
                        Rectangle { x: 0; y: 8; width: 3; height: parent.height - 16; radius: 1.5; color: pal.acc; visible: fvm.containsMouse } }
                    MouseArea { id: fvm; anchors.fill: parent; hoverEnabled: true; onClicked: favsDrawer.run(fv.modelData[1], false) }
                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                               font.family: win.mono; font.pixelSize: 13; font.bold: true; color: pal.text; text: "› " + fv.modelData[0] }
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                               font.family: win.mono; font.pixelSize: 11; color: pal.dim; text: "  " + fv.modelData[1] }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        HeadBtn { glyph: "󰐕"; onClicked: favsDrawer.run(fv.modelData[1], true) }   // в новой вкладке
                        HeadBtn { glyph: "✕"; tint: "#e8607e"; onClicked: win.saveFavs(win.favs.filter((_, k) => k !== fv.index)) }
                    }
                }
                Text { anchors.centerIn: parent; visible: win.favs.length === 0; font.family: win.mono; font.pixelSize: 12; color: pal.faint; text: "no saved commands_" }
            }
            Column {
                id: addBox
                x: 12; width: parent.width - 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; spacing: 6
                Text { font.family: win.mono; font.pixelSize: 11; color: pal.faint; text: "› click — run here · 󰐕 — new tab" }
                Field { id: newName; width: parent.width; hint: "name (my server)"; onAccepted: newCmd.input.forceActiveFocus() }
                Field { id: newCmd; width: parent.width; hint: "command (ssh user@host)"; onAccepted: favsDrawer.add() }
                Rectangle {
                    width: parent.width; height: 28; radius: 6
                    color: addM.containsMouse ? pal.sel : Qt.alpha(pal.sel, 0.4)
                    Text { anchors.centerIn: parent; font.family: win.mono; font.pixelSize: 12; color: pal.text; text: "+ save to the wired" }
                    MouseArea { id: addM; anchors.fill: parent; hoverEnabled: true; onClicked: favsDrawer.add() }
                }
            }
        }

        // ── строка состояния ──
        Item {
            id: status
            anchors.bottom: parent.bottom; width: parent.width; height: 28
            Rectangle { x: 12; width: parent.width - 24; height: 1; color: Qt.alpha(pal.acc, 0.18) }
            Text {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 32 - meter.width - 20; elide: Text.ElideMiddle
                font.family: win.mono; font.pixelSize: 12; color: pal.dim; textFormat: Text.StyledText
                text: !win.cur ? "" : "› node <font color='" + pal.light + "'>" + win.cur.proc + "</font>"
                      + "  › <font color='" + pal.light + "'>" + win.short(win.cur.cwd) + "</font>"
                      + "  › " + win.cur.term.columns + "×" + win.cur.term.lines
            }
            Row {
                id: meter
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Text { font.family: win.mono; font.pixelSize: 12; color: pal.faint; text: "signal" }
                Row {   // точечная шкала, как в виджете мониторинга
                    spacing: 2; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: 14
                        Rectangle {
                            required property int index
                            readonly property bool lit: win.cur && (index + 1) / 14 <= 0.15 + win.cur.signal * 0.85
                            width: 4; height: 9; radius: 1
                            color: lit ? pal.acc : Qt.alpha(pal.acc, 0.15)
                        }
                    }
                }
                Text {
                    font.family: win.mono; font.pixelSize: 12; color: pal.light
                    text: "connected to the Wired"
                    SequentialAnimation on opacity { loops: Animation.Infinite
                        NumberAnimation { to: 0.45; duration: 2200; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 2200; easing.type: Easing.InOutSine } }
                }
            }
        }

        // ── всплывающие меню: темы и настройки ──
        MouseArea { anchors.fill: parent; visible: themeMenu.open || setMenu.open; onClicked: { themeMenu.open = false; setMenu.open = false; } }
        Rectangle {
            id: themeMenu
            property bool open: false
            x: Math.min(parent.width - width - 8, winBtns.x + themeBtn.x - 80); y: bar.height + 4
            width: 190; height: themeCol.height + 16; radius: 8
            color: Qt.alpha(pal.panel, 0.98)
            border.width: 1; border.color: Qt.alpha(pal.acc, 0.5)
            visible: opacity > 0; opacity: open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            Column {
                id: themeCol
                x: 8; y: 8; width: parent.width - 16
                Repeater {
                    model: T.list
                    Rectangle {
                        id: tr
                        required property var modelData
                        readonly property bool on: modelData.id === win.themeId
                        width: themeCol.width; height: 30; radius: 6
                        color: trm.containsMouse ? Qt.alpha(pal.head, 0.95) : "transparent"
                        Row {
                            x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                            Repeater { model: [tr.modelData.bg, tr.modelData.acc, tr.modelData.light]
                                Rectangle { required property var modelData; width: 10; height: 10; radius: 2; color: modelData; border.width: 1; border.color: Qt.alpha("#ffffff", 0.15) } }
                            Text { leftPadding: 6; font.family: win.mono; font.pixelSize: 12; font.bold: tr.on; color: tr.on ? tr.modelData.light : pal.text; text: tr.modelData.name }
                        }
                        Text { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                               visible: tr.on; font.family: win.mono; font.pixelSize: 11; color: tr.modelData.acc; text: "◉" }
                        MouseArea { id: trm; anchors.fill: parent; hoverEnabled: true; onClicked: win.setTheme(tr.modelData.id) }
                    }
                }
            }
        }
        Rectangle {
            id: setMenu
            property bool open: false
            x: Math.min(parent.width - width - 8, winBtns.x + setBtn.x - 120); y: bar.height + 4
            width: 300; height: setCol.height + 20; radius: 8
            color: Qt.alpha(pal.panel, 0.98)
            border.width: 1; border.color: Qt.alpha(pal.acc, 0.5)
            visible: opacity > 0; opacity: open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            MouseArea { anchors.fill: parent }
            Column {
                id: setCol
                x: 14; y: 10; width: parent.width - 28
                Text { height: 26; font.family: win.mono; font.pixelSize: 12; color: pal.dim; textFormat: Text.StyledText
                       text: "<b><font color='" + pal.acc + "'>SETTINGS</font></b> // term" }
                Row2 {
                    label: "font size"
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        HeadBtn { glyph: "−"; onClicked: cfg.fontSize = Math.max(8, cfg.fontSize - 1) }
                        Text { width: 28; height: 22; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
                               font.family: win.mono; font.pixelSize: 12; color: pal.light; text: cfg.fontSize }
                        HeadBtn { glyph: "+"; onClicked: cfg.fontSize = Math.min(32, cfg.fontSize + 1) }
                    }
                }
                Row2 { label: "background " + Math.round(cfg.opacity * 100) + "%"; Slide { from: 0.5; to: 1; value: cfg.opacity; onMoved: v => cfg.opacity = Math.round(v * 100) / 100 } }
                Row2 { label: "glow"; Toggle { checked: cfg.glow; onToggled: v => cfg.glow = v } }
                Row2 { label: "glow strength"; opacity: cfg.glow ? 1 : 0.4; Slide { from: 0.1; to: 0.9; value: cfg.glowStrength; onMoved: v => cfg.glowStrength = v } }
                Row2 { label: "scanlines"; Toggle { checked: cfg.scanlines; onToggled: v => cfg.scanlines = v } }
                Text { topPadding: 8; width: parent.width; wrapMode: Text.WordWrap; font.family: win.mono; font.pixelSize: 11; color: pal.faint
                       text: "F12 — drop-down terminal · Ctrl+click — open link / file" }
            }
        }

        // ── смена темы: мягкая развёртка сверху вниз ──
        Item {
            id: themeFx
            anchors.fill: parent; visible: false
            property real p: 0
            function restart() { tfx.restart(); }
            Rectangle { width: parent.width; y: themeFx.p * parent.height - 2; height: 2; color: pal.light; opacity: 0.8 }
            Rectangle { width: parent.width; y: themeFx.p * parent.height - 80; height: 78
                        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.alpha(pal.acc, 0.18) } } }
            SequentialAnimation {
                id: tfx
                PropertyAction { target: themeFx; property: "visible"; value: true }
                NumberAnimation { target: themeFx; property: "p"; from: 0; to: 1.05; duration: 650; easing.type: Easing.InOutQuad }
                PropertyAction { target: themeFx; property: "visible"; value: false }
            }
        }
    }

    // ── растягивание за края ──
    Repeater {
        model: win.drop ? [] : [
            { e: Qt.LeftEdge, x: 0, y: 8, w: 5, h: -16, c: Qt.SizeHorCursor }, { e: Qt.RightEdge, x: -5, y: 8, w: 5, h: -16, c: Qt.SizeHorCursor },
            { e: Qt.BottomEdge, x: 8, y: -5, w: -16, h: 5, c: Qt.SizeVerCursor }, { e: Qt.TopEdge, x: 8, y: 0, w: -16, h: 3, c: Qt.SizeVerCursor },
            { e: Qt.LeftEdge | Qt.BottomEdge, x: 0, y: -8, w: 8, h: 8, c: Qt.SizeBDiagCursor }, { e: Qt.RightEdge | Qt.BottomEdge, x: -8, y: -8, w: 8, h: 8, c: Qt.SizeFDiagCursor }
        ]
        MouseArea {
            required property var modelData
            enabled: !win.maxed
            x: modelData.x < 0 ? win.width + modelData.x : modelData.x; y: modelData.y < 0 ? win.height + modelData.y : modelData.y
            width: modelData.w < 0 ? win.width + modelData.w : modelData.w; height: modelData.h < 0 ? win.height + modelData.h : modelData.h
            cursorShape: modelData.c
            onPressed: win.startSystemResize(modelData.e)
        }
    }
}
