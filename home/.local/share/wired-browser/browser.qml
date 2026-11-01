// Wired Browser — браузер на Chromium (QtWebEngine) в стиле Wired.
// Без паролей, закладок и истории: вкладки, адресная строка, поиск по странице, загрузки, темы.
// Клавиши: Ctrl+T/W — вкладка, Ctrl+Tab — следующая, Ctrl+L — адрес, Ctrl+F — поиск, Ctrl+±/0 — масштаб,
//          F5/Ctrl+R — обновить, Alt+←/→ — назад/вперёд, F11 — полный экран.
import QtQuick
import QtQuick.Window
import QtCore
import QtWebEngine

Window {
    id: win
    width: 1480; height: 920; minimumWidth: 640; minimumHeight: 420
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: pal.bg
    title: (view && view.title ? view.title + " — " : "") + "Wired"

    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", "")
    readonly property string searchUrl: "https://www.google.com/search?q="
    property var view: null                // активный WebEngineView
    property int cur: 0
    property bool fs: false
    readonly property bool maxed: visibility === Window.Maximized || fs

    // ── темы ──
    readonly property var themes: [
        { id: "wired",   name: "WIRED",   bg: "#050b24", panel: "#0b1233", head: "#0e1640", btn: "#16215a", text: "#dce6ff", dim: "#5f78b8", acc: "#6898f7", light: "#8eb4fb", sel: "#3056e0" },
        { id: "psyche",  name: "PSYCHE",  bg: "#120306", panel: "#1d070b", head: "#280a10", btn: "#3d1018", text: "#ffe1e5", dim: "#b0606c", acc: "#e8607e", light: "#ff9aae", sel: "#b3263f" },
        { id: "navi",    name: "NAVI",    bg: "#020a05", panel: "#06140b", head: "#0a1d10", btn: "#0f2c18", text: "#d4ffe2", dim: "#4f9a68", acc: "#6fcfa8", light: "#a6f0c8", sel: "#1f8a55" },
        { id: "copland", name: "COPLAND", bg: "#0d0904", panel: "#170f06", head: "#21160a", btn: "#33220e", text: "#ffecd0", dim: "#a7834f", acc: "#e8a14a", light: "#ffc77d", sel: "#b56d16" },
        { id: "knights", name: "KNIGHTS", bg: "#0a0614", panel: "#130b24", head: "#1a1033", btn: "#2a1a52", text: "#ece2ff", dim: "#8a74c4", acc: "#a98bff", light: "#cbb8ff", sel: "#6a44e0" }
    ]
    Settings { id: cfg; location: "file://" + win.home + "/.config/wired-browser.conf"; property string theme: "wired" }
    function setTheme(id) { if (id === cfg.theme) return; cfg.theme = id; themeFx.restart(); }
    Item {   // текущая палитра; цвета перетекают при смене темы
        id: pal
        readonly property var p: win.themes.find(t => t.id === cfg.theme) || win.themes[0]
        property color bg: p.bg;       Behavior on bg { ColorAnimation { duration: 700 } }
        property color panel: p.panel; Behavior on panel { ColorAnimation { duration: 700 } }
        property color head: p.head;   Behavior on head { ColorAnimation { duration: 700 } }
        property color btn: p.btn;     Behavior on btn { ColorAnimation { duration: 700 } }
        property color text: p.text;   Behavior on text { ColorAnimation { duration: 700 } }
        property color dim: p.dim;     Behavior on dim { ColorAnimation { duration: 700 } }
        property color acc: p.acc;     Behavior on acc { ColorAnimation { duration: 700 } }
        property color light: p.light; Behavior on light { ColorAnimation { duration: 700 } }
        property color sel: p.sel;     Behavior on sel { ColorAnimation { duration: 700 } }
    }

    // ── профиль: куки и кэш живут между запусками, паролей нет ──
    WebEngineProfilePrototype {
        id: proto
        storageName: "wired"
        persistentCookiesPolicy: WebEngineProfile.AllowPersistentCookies
        httpCacheType: WebEngineProfile.DiskHttpCache
    }
    readonly property var prof: proto.instance()
    Connections {
        target: win.prof
        function onDownloadRequested(d) {
            d.downloadDirectory = StandardPaths.writableLocation(StandardPaths.DownloadLocation).toString().replace("file://", "");
            d.accept();
            win.dls = win.dls.concat([d]);
        }
    }
    property var dls: []

    // ── вкладки ──
    ListModel { id: tabs }      // {title, icon, loading}
    function newTab(url, background) {
        tabs.append({ title: "NEW LAYER", icon: "", loading: false });
        const v = views.itemAt(tabs.count - 1);
        if (url) v.url = url;
        if (!background) { cur = tabs.count - 1; if (!url) Qt.callLater(() => ntpSearch.forceActiveFocus()); }
        return v;
    }
    function closeTab(i) {
        if (tabs.count === 1) { Qt.quit(); return; }
        tabs.remove(i);
        if (i < cur || cur >= tabs.count) cur = Math.max(0, cur - 1);
        switchFx.restart();
    }
    function go(text) {
        let t = text.trim(); if (!t) return;
        const isUrl = /^[a-z]+:\/\//i.test(t) || /^[^\s]+\.[a-z]{2,}(\/|:|$)/i.test(t) || /^localhost(:\d+)?/.test(t);
        view.url = isUrl ? (/^[a-z]+:\/\//i.test(t) ? t : "https://" + t) : searchUrl + encodeURIComponent(t);
        view.forceActiveFocus();
    }
    onCurChanged: switchFx.restart()

    Component.onCompleted: {
        const a = Qt.application.arguments, i = a.indexOf("--");
        const url = i >= 0 ? a.slice(i + 1).find(s => s && !s.startsWith("-")) : "";
        newTab(url || "", false);
    }

    // ── горячие клавиши ──
    Shortcut { sequence: "Ctrl+T"; onActivated: win.newTab("", false) }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.closeTab(win.cur) }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: win.cur = (win.cur + 1) % tabs.count }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: win.cur = (win.cur - 1 + tabs.count) % tabs.count }
    Shortcut { sequence: "Ctrl+L"; onActivated: { addr.forceActiveFocus(); addr.selectAll(); } }
    Shortcut { sequence: "Ctrl+F"; onActivated: finder.show() }
    Shortcut { sequences: ["F5", "Ctrl+R"]; onActivated: win.view.reload() }
    Shortcut { sequence: "Alt+Left"; onActivated: win.view.goBack() }
    Shortcut { sequence: "Alt+Right"; onActivated: win.view.goForward() }
    Shortcut { sequences: ["Ctrl+=", "Ctrl++"]; onActivated: win.view.zoomFactor = Math.min(3, win.view.zoomFactor + 0.1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: win.view.zoomFactor = Math.max(0.3, win.view.zoomFactor - 0.1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: win.view.zoomFactor = 1 }
    Shortcut { sequence: "F11"; onActivated: { win.fs = !win.fs; win.fs ? win.showFullScreen() : win.showNormal(); } }
    Shortcut { sequence: "Escape"; enabled: finder.visible || menu.visible; onActivated: { finder.hide(); menu.visible = false; } }

    component Glyph: Text { font.family: win.mono; color: pal.text; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter }
    component Btn: Rectangle {   // квадратная кнопка панели
        id: b
        property string glyph; property bool on: true; property color tint: pal.text; signal hit()
        width: 34; height: 30; radius: 7
        color: bma.pressed ? pal.sel : bma.containsMouse ? pal.btn : "transparent"
        opacity: on ? 1 : 0.35
        Behavior on color { ColorAnimation { duration: 120 } }
        Glyph { anchors.centerIn: parent; text: b.glyph; font.pixelSize: 16; color: b.tint }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; enabled: b.on; cursorShape: Qt.PointingHandCursor; onClicked: b.hit() }
    }

    // ══════════ ВЕРХНЯЯ ПАНЕЛЬ: вкладки + окно ══════════
    Rectangle {
        id: topBar
        width: parent.width; height: win.fs ? 0 : 42; clip: true
        color: pal.bg
        MouseArea {   // перетаскивание окна за пустое место
            anchors.fill: parent
            onPressed: win.startSystemMove()
            onDoubleClicked: win.maxed ? win.showNormal() : win.showMaximized()
        }
        Glyph { id: logo; x: 14; height: parent.height; text: "✦"; font.pixelSize: 18; color: pal.acc
            SequentialAnimation on opacity { loops: Animation.Infinite
                NumberAnimation { to: 0.4; duration: 1800; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 1800; easing.type: Easing.InOutSine } } }

        ListView {
            id: tabBar
            x: 40; y: 6; height: 36; width: parent.width - x - right.width - 70
            orientation: ListView.Horizontal; spacing: 4; interactive: false
            model: tabs
            currentIndex: win.cur
            delegate: Item {
                id: tab
                required property int index
                required property string title
                required property string icon
                required property bool loading
                readonly property bool active: index === win.cur
                width: Math.max(120, Math.min(230, tabBar.width / Math.max(1, tabs.count) - 4)); height: 36
                Rectangle {
                    anchors.fill: parent; anchors.bottomMargin: -8; radius: 9
                    color: tab.active ? pal.panel : tma.containsMouse ? Qt.alpha(pal.btn, 0.6) : "transparent"
                    border.width: tab.active ? 1 : 0; border.color: Qt.alpha(pal.acc, 0.45)
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
                Rectangle {   // светящаяся полоска активной вкладки
                    x: 10; y: 0; height: 2; radius: 1; width: tab.active ? parent.width - 20 : 0; color: pal.acc
                    Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                }
                Image { id: fav; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16
                        source: tab.icon; visible: !tab.loading && tab.icon !== ""; sourceSize: Qt.size(32, 32) }
                Glyph { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 20; font.pixelSize: 13; color: pal.acc
                        visible: tab.loading || tab.icon === ""
                        text: tab.loading ? "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"[spin.f % 10] : "◇"
                        Timer { id: spin; property int f: 0; interval: 80; repeat: true; running: tab.loading; onTriggered: f++ } }
                Text {
                    x: 36; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter
                    text: tab.title; elide: Text.ElideRight; font.pixelSize: 13; font.family: win.mono
                    color: tab.active ? pal.text : pal.dim
                }
                Glyph { id: xBtn; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                        width: 20; height: 20; text: "✕"; font.pixelSize: 11; color: xma.containsMouse ? "#e8607e" : pal.dim
                        opacity: tab.active || tma.containsMouse ? 1 : 0 }
                MouseArea {
                    id: tma; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: m => m.button === Qt.MiddleButton ? win.closeTab(tab.index) : win.cur = tab.index
                }
                MouseArea { id: xma; anchors.fill: xBtn; hoverEnabled: true; onClicked: win.closeTab(tab.index) }
            }
            // появление и закрытие вкладок — глитч
            add: Transition {
                NumberAnimation { property: "scale"; from: 0.2; to: 1; duration: 260; easing.type: Easing.OutBack }
                SequentialAnimation { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 60 }
                    NumberAnimation { property: "opacity"; to: 0.3; duration: 40 } NumberAnimation { property: "opacity"; to: 1; duration: 60 } }
            }
            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: 160 }
                NumberAnimation { property: "scale"; to: 0.6; duration: 160 }
            }
            displaced: Transition { NumberAnimation { properties: "x"; duration: 220; easing.type: Easing.OutCubic } }
        }
        Btn { x: tabBar.x + Math.min(tabBar.contentWidth, tabBar.width) + 6; y: 6; glyph: "+"; onHit: win.newTab("", false) }

        Row {
            id: right
            anchors.right: parent.right; anchors.rightMargin: 8; y: 6; spacing: 2
            Rectangle {   // переключатель тем
                width: themeLbl.implicitWidth + 30; height: 30; radius: 7
                color: thma.containsMouse || themes_.visible ? pal.btn : "transparent"
                Row { anchors.centerIn: parent; spacing: 7
                    Rectangle { width: 9; height: 9; radius: 5; color: pal.acc; anchors.verticalCenter: parent.verticalCenter }
                    Text { id: themeLbl; text: pal.p.name; color: pal.dim; font.family: win.mono; font.pixelSize: 12; font.letterSpacing: 2 } }
                MouseArea { id: thma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: themes_.visible = !themes_.visible }
            }
            Item { width: 10; height: 1 }
            Btn { glyph: "─"; onHit: win.showMinimized() }
            Btn { glyph: win.maxed ? "❐" : "□"; onHit: win.maxed ? (win.fs ? (win.fs = false, win.showNormal()) : win.showNormal()) : win.showMaximized() }
            Btn { glyph: "✕"; tint: "#e8607e"; onHit: Qt.quit() }
        }
    }

    // ══════════ НАВИГАЦИЯ ══════════
    Rectangle {
        id: nav
        y: topBar.height; width: parent.width; height: win.fs ? 0 : 46; clip: true
        color: pal.panel
        Row {
            x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Btn { glyph: "󰁍"; on: !!win.view && win.view.canGoBack; onHit: win.view.goBack() }
            Btn { glyph: "󰁔"; on: !!win.view && win.view.canGoForward; onHit: win.view.goForward() }
            Btn { glyph: win.view && win.view.loading ? "✕" : "󰑐"; onHit: win.view.loading ? win.view.stop() : win.view.reload() }
        }
        Rectangle {
            id: addrBox
            x: 130; width: parent.width - 130 - 70; height: 32; anchors.verticalCenter: parent.verticalCenter; radius: 9
            color: pal.bg
            border.width: 1; border.color: addr.activeFocus ? pal.acc : Qt.alpha(pal.acc, 0.25)
            Behavior on border.color { ColorAnimation { duration: 200 } }
            Rectangle {   // свечение при фокусе
                anchors.fill: parent; anchors.margins: -4; radius: 12; color: "transparent"
                border.width: 3; border.color: Qt.alpha(pal.acc, addr.activeFocus ? 0.18 : 0)
                Behavior on border.color { ColorAnimation { duration: 200 } }
            }
            readonly property string url: win.view && !win.view.blank ? win.view.url.toString() : ""
            Glyph { id: lock; x: 10; height: parent.height; font.pixelSize: 13
                    text: addrBox.url.startsWith("https") ? "󰌾" : addrBox.url ? "󰌿" : "›"
                    color: addrBox.url.startsWith("https") ? "#6fcfa8" : pal.dim }
            TextInput {
                id: addr
                x: 32; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter
                font.family: win.mono; font.pixelSize: 14; color: pal.text; selectionColor: pal.sel; selectedTextColor: "#fff"
                clip: true; selectByMouse: true
                visible: activeFocus
                onActiveFocusChanged: if (activeFocus) { text = addrBox.url; selectAll(); }
                onAccepted: win.go(text)
                Keys.onEscapePressed: win.view.forceActiveFocus()
            }
            Text {   // красивый адрес: хост ярко, остальное приглушённо
                x: 32; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter
                visible: !addr.activeFocus; elide: Text.ElideRight; textFormat: Text.StyledText
                font.family: win.mono; font.pixelSize: 14
                readonly property var m: addrBox.url.match(/^([a-z]+:\/\/)([^\/]*)(.*)$/i)
                text: !addrBox.url ? `<font color="${pal.dim}">поиск или адрес</font>`
                    : m ? `<font color="${pal.dim}">${m[1]}</font><font color="${pal.text}">${m[2]}</font><font color="${pal.dim}">${m[3].replace(/&/g, "&amp;").replace(/</g, "&lt;")}</font>`
                        : addrBox.url
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: addr.forceActiveFocus() }
            }
        }
        Text {   // масштаб, если не 100%
            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
            visible: !!win.view && Math.abs(win.view.zoomFactor - 1) > 0.01
            text: win.view ? Math.round(win.view.zoomFactor * 100) + "%" : ""; color: pal.dim; font.family: win.mono; font.pixelSize: 12
        }
        // загрузка: осциллограмма по нижнему краю
        Canvas {
            id: wave
            anchors.bottom: parent.bottom; width: parent.width; height: 8
            property real ph: 0
            property real prog: win.view && win.view.loading ? win.view.loadProgress / 100 : 0
            Behavior on prog { NumberAnimation { duration: 300 } }
            opacity: win.view && win.view.loading ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
            Timer { interval: 33; repeat: true; running: wave.opacity > 0; onTriggered: { wave.ph += 0.35; wave.requestPaint(); } }
            onPaint: {
                const g = getContext("2d"), W = width * prog, H = height;
                g.reset(); g.strokeStyle = pal.acc; g.lineWidth = 1.6; g.beginPath();
                for (let x = 0; x <= W; x += 3) {
                    const y = H / 2 + Math.sin(x / 14 + ph) * 2.2 + (Math.random() - 0.5) * 1.6;
                    x ? g.lineTo(x, y) : g.moveTo(x, y);
                }
                g.stroke();
                g.fillStyle = pal.light; g.fillRect(W - 2, 0, 3, H);
            }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.alpha(pal.acc, 0.15) }
    }

    // ══════════ СОДЕРЖИМОЕ ══════════
    Item {
        id: content
        anchors { top: nav.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true

        Repeater {
            id: views
            model: tabs
            delegate: WebEngineView {
                id: v
                required property int index
                anchors.fill: parent
                readonly property bool active: index === win.cur
                readonly property bool blank: url.toString() === "" || url.toString() === "about:blank"
                visible: active && !blank
                profile: proto.instance()
                backgroundColor: pal.bg
                settings.fullScreenSupportEnabled: true
                settings.scrollAnimatorEnabled: true
                onActiveChanged: if (active) win.view = v
                Component.onCompleted: if (active) win.view = v
                Component.onDestruction: if (win.view === v) win.view = null
                onTitleChanged: tabs.setProperty(index, "title", title || url.toString())
                onIconChanged: tabs.setProperty(index, "icon", icon.toString())
                onLoadingChanged: tabs.setProperty(index, "loading", loading)
                onNewWindowRequested: r => r.openIn(win.newTab("", r.destination === WebEngineNewWindowRequest.InNewBackgroundTab))
                onFullScreenRequested: r => { r.accept(); win.fs = r.toggleOn; r.toggleOn ? win.showFullScreen() : win.showNormal(); }
                onContextMenuRequested: r => { r.accepted = true; menu.show(v, r); }
                onFindTextFinished: r => { finder.matches = r.numberOfMatches; finder.at = r.activeMatch; }
                onPermissionRequested: p => perm.ask(p)
            }
        }

        // ── новая вкладка: как виджеты на рабочем столе ──
        Item {
            id: ntp
            anchors.fill: parent
            visible: !!win.view && win.view.blank
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }

            Canvas {   // фон: медленные «провода»
                id: wires
                anchors.fill: parent
                property real t: 0
                Timer { interval: 50; repeat: true; running: ntp.visible; onTriggered: { wires.t += 0.02; wires.requestPaint(); } }
                onPaint: {
                    const g = getContext("2d"); g.reset();
                    for (let k = 0; k < 7; k++) {
                        g.strokeStyle = Qt.alpha(pal.acc, 0.05 + k * 0.012); g.lineWidth = 1; g.beginPath();
                        for (let x = 0; x <= width; x += 12) {
                            const y = height * (0.18 + k * 0.11) + Math.sin(x / (160 + k * 30) + t * (1 + k * 0.2)) * (30 + k * 6)
                                    + Math.sin(x / 47 + t * 2 + k) * 6;
                            x ? g.lineTo(x, y) : g.moveTo(x, y);
                        }
                        g.stroke();
                    }
                }
            }

            Column {
                anchors.centerIn: parent; anchors.verticalCenterOffset: -60
                spacing: 6
                Text {   // часы
                    id: clock
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.family: win.mono; font.pixelSize: 92; font.weight: Font.Light; color: pal.text
                    property date now: new Date()
                    Timer { interval: 1000; repeat: true; running: ntp.visible; triggeredOnStart: true; onTriggered: clock.now = new Date() }
                    text: Qt.formatTime(now, "hh:mm") + `<font color="${pal.dim}">:${Qt.formatTime(now, "ss")}</font>`
                    textFormat: Text.StyledText
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.family: win.mono; font.pixelSize: 13; font.letterSpacing: 4; color: pal.dim
                    text: Qt.formatDate(clock.now, "yyyy.MM.dd") + "  //  " + Qt.formatDate(clock.now, "dddd").toUpperCase()
                }
                Item { width: 1; height: 26 }
                Rectangle {   // поиск
                    width: Math.min(640, ntp.width - 80); height: 52; radius: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Qt.alpha(pal.panel, 0.9); border.width: 1; border.color: ntpSearch.activeFocus ? pal.acc : Qt.alpha(pal.acc, 0.3)
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                    Glyph { x: 18; height: parent.height; text: "›"; font.pixelSize: 22; color: pal.acc }
                    TextInput {
                        id: ntpSearch
                        x: 44; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                        font.family: win.mono; font.pixelSize: 17; color: pal.text; selectionColor: pal.sel; clip: true
                        onAccepted: { win.go(text); text = ""; }
                        Text { visible: !parent.text; text: "connect to the wired..."; color: Qt.alpha(pal.dim, 0.7); font: parent.font }
                    }
                }
                Item { width: 1; height: 22 }
                Row {   // быстрые ссылки
                    anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
                    Repeater {
                        model: [["YouTube", "youtube.com"], ["GitHub", "github.com"], ["Wikipedia", "ru.wikipedia.org"], ["Reddit", "reddit.com"], ["Twitch", "twitch.tv"]]
                        Rectangle {
                            width: ql.implicitWidth + 28; height: 32; radius: 8
                            color: qma.containsMouse ? pal.btn : Qt.alpha(pal.panel, 0.7)
                            border.width: 1; border.color: Qt.alpha(pal.acc, qma.containsMouse ? 0.7 : 0.2)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            Text { id: ql; anchors.centerIn: parent; text: modelData[0]; color: pal.text; font.family: win.mono; font.pixelSize: 13 }
                            MouseArea { id: qma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.go(modelData[1]) }
                        }
                    }
                }
            }

            // нижние виджеты: осциллограф звука и карта узлов (данные от wired-feed)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 30
                spacing: 18
                component Card: Rectangle {
                    property string label
                    width: 380; height: 130; radius: 12
                    color: Qt.alpha(pal.panel, 0.85); border.width: 1; border.color: Qt.alpha(pal.acc, 0.25)
                    Text { x: 14; y: 10; text: "// " + parent.label; color: pal.dim; font.family: win.mono; font.pixelSize: 11; font.letterSpacing: 2 }
                }
                Card {
                    label: "SCOPE"
                    Canvas {
                        id: scope
                        x: 14; y: 30; width: parent.width - 28; height: parent.height - 42
                        property var w: []
                        Timer {
                            interval: 50; repeat: true; running: ntp.visible
                            onTriggered: {
                                const x = new XMLHttpRequest();
                                x.onreadystatechange = () => { if (x.readyState === XMLHttpRequest.DONE) {
                                    try { scope.w = JSON.parse(x.responseText).w || []; } catch (e) { scope.w = []; } scope.requestPaint(); } };
                                x.open("GET", "http://127.0.0.1:47811/scope"); x.send();
                            }
                        }
                        onPaint: {
                            const g = getContext("2d"), n = w.length, H = height; g.reset();
                            g.strokeStyle = Qt.alpha(pal.acc, 0.15); g.beginPath(); g.moveTo(0, H / 2); g.lineTo(width, H / 2); g.stroke();
                            g.strokeStyle = pal.acc; g.lineWidth = 1.6; g.beginPath();
                            for (let i = 0; i < Math.max(n, 2); i++) {
                                const x = i / Math.max(n - 1, 1) * width, y = H / 2 - (n ? w[i] : 0) * H * 1.6;
                                i ? g.lineTo(x, y) : g.moveTo(x, y);
                            }
                            g.stroke();
                        }
                    }
                }
                Card {
                    label: "NODES"
                    Canvas {
                        id: map
                        x: 14; y: 30; width: parent.width - 28; height: parent.height - 42
                        property var net: ({ nodes: {}, links: [] })
                        Timer {
                            interval: 2000; repeat: true; running: ntp.visible; triggeredOnStart: true
                            onTriggered: {
                                const x = new XMLHttpRequest();
                                x.onreadystatechange = () => { if (x.readyState === XMLHttpRequest.DONE) {
                                    try { map.net = JSON.parse(x.responseText); } catch (e) {} map.requestPaint(); } };
                                x.open("GET", "http://127.0.0.1:47811/net"); x.send();
                            }
                        }
                        onPaint: {
                            const g = getContext("2d"), ids = Object.keys(net.nodes || {}), pos = {};
                            g.reset();
                            ids.forEach((id, i) => pos[id] = { x: (i + 0.5) / ids.length * width, y: height / 2 + (i % 2 ? 12 : -12) });
                            for (const l of net.links || []) {
                                const a = pos[l.a], b = pos[l.b]; if (!a || !b) continue;
                                g.strokeStyle = l.up ? Qt.alpha(pal.acc, 0.7) : Qt.alpha(pal.dim, 0.3);
                                g.setLineDash(l.up ? [] : [3, 4]); g.beginPath(); g.moveTo(a.x, a.y); g.lineTo(b.x, b.y); g.stroke();
                            }
                            g.setLineDash([]);
                            g.font = "11px '" + win.mono + "'"; g.textAlign = "center";
                            ids.forEach(id => {
                                const n = net.nodes[id], p = pos[id];
                                g.fillStyle = n.up ? pal.acc : pal.dim; g.beginPath(); g.arc(p.x, p.y, 5, 0, 2 * Math.PI); g.fill();
                                g.fillStyle = n.up ? pal.text : pal.dim; g.fillText(n.name || id.slice(0, 7), p.x, p.y + 22);
                            });
                            if (!ids.length) { g.fillStyle = pal.dim; g.fillText("no signal", width / 2, height / 2); }
                        }
                    }
                }
            }
        }

        // ── смена вкладки: короткий глитч ──
        Item {
            id: switchFx
            anchors.fill: parent; visible: false
            function restart() { anim.restart(); }
            Repeater {
                model: 7
                Rectangle {
                    width: parent.width; x: (Math.random() - 0.5) * 40
                    y: Math.random() * parent.height; height: 3 + Math.random() * 26
                    color: index % 3 ? pal.acc : "#e8607e"; opacity: 0.18
                }
            }
            SequentialAnimation {
                id: anim
                PropertyAction { target: switchFx; property: "visible"; value: true }
                PauseAnimation { duration: 90 }
                PropertyAction { target: switchFx; property: "visible"; value: false }
            }
        }

        // ── запрос разрешения от сайта ──
        Rectangle {
            id: perm
            property var p: null
            function ask(x) { if (p) p.deny(); p = x; }
            readonly property var names: ({ 1: "микрофон", 2: "камеру", 3: "камеру и микрофон", 4: "запись экрана", 5: "запись экрана и звука",
                                            6: "захват мыши", 7: "уведомления", 8: "местоположение", 9: "буфер обмена", 10: "шрифты" })
            visible: !!p
            anchors.horizontalCenter: parent.horizontalCenter; y: 12
            width: permRow.implicitWidth + 32; height: 44; radius: 10
            color: pal.panel; border.width: 1; border.color: pal.acc
            Row {
                id: permRow; anchors.centerIn: parent; spacing: 12
                Text { anchors.verticalCenter: parent.verticalCenter; color: pal.text; font.family: win.mono; font.pixelSize: 13
                       text: perm.p ? (perm.p.origin.toString().replace(/^https?:\/\//, "").replace(/\/$/, "") + " просит " + (perm.names[perm.p.permissionType] || "доступ")) : "" }
                Rectangle { width: 92; height: 28; radius: 7; color: am.containsMouse ? pal.sel : pal.btn
                    Text { anchors.centerIn: parent; text: "разрешить"; color: pal.text; font.family: win.mono; font.pixelSize: 12 }
                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: { perm.p.grant(); perm.p = null; } } }
                Rectangle { width: 92; height: 28; radius: 7; color: dm.containsMouse ? "#5a1a2a" : "transparent"; border.width: 1; border.color: pal.btn
                    Text { anchors.centerIn: parent; text: "отказать"; color: pal.dim; font.family: win.mono; font.pixelSize: 12 }
                    MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; onClicked: { perm.p.deny(); perm.p = null; } } }
            }
        }

        // ── поиск по странице ──
        Rectangle {
            id: finder
            property int matches: 0; property int at: 0
            function show() { visible = true; fInput.forceActiveFocus(); fInput.selectAll(); }
            function hide() { if (!visible) return; visible = false; if (win.view) { win.view.findText(""); win.view.forceActiveFocus(); } }
            visible: false
            anchors.right: parent.right; anchors.rightMargin: 16; y: 12
            width: 340; height: 40; radius: 10
            color: pal.panel; border.width: 1; border.color: pal.acc
            Glyph { x: 12; height: parent.height; text: "󰍉"; font.pixelSize: 14; color: pal.acc }
            TextInput {
                id: fInput
                x: 34; width: 210; anchors.verticalCenter: parent.verticalCenter; clip: true
                font.family: win.mono; font.pixelSize: 13; color: pal.text; selectionColor: pal.sel
                onTextChanged: win.view.findText(text)
                Keys.onReturnPressed: e => win.view.findText(text, e.modifiers & Qt.ShiftModifier ? WebEngineView.FindBackward : 0)
                Keys.onEscapePressed: finder.hide()
            }
            Text { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                   font.family: win.mono; font.pixelSize: 12; color: finder.matches ? pal.dim : "#e8607e"
                   text: fInput.text ? finder.at + "/" + finder.matches : "" }
        }

        // ── загрузки ──
        Column {
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 16; spacing: 8
            Repeater {
                model: win.dls
                Rectangle {
                    id: dl
                    required property var modelData
                    readonly property var d: modelData
                    readonly property bool done: d.state === WebEngineDownloadRequest.DownloadCompleted
                    readonly property bool bad: d.state === WebEngineDownloadRequest.DownloadCancelled || d.state === WebEngineDownloadRequest.DownloadInterrupted
                    width: 340; height: 58; radius: 10
                    color: pal.panel; border.width: 1; border.color: dl.bad ? "#e8607e" : dl.done ? "#6fcfa8" : Qt.alpha(pal.acc, 0.5)
                    Text { x: 14; y: 9; width: parent.width - 60; elide: Text.ElideMiddle; font.family: win.mono; font.pixelSize: 13; color: pal.text; text: dl.d.downloadFileName }
                    Text { x: 14; y: 30; font.family: win.mono; font.pixelSize: 11; color: pal.dim
                           text: dl.done ? "DONE · клик — открыть папку" : dl.bad ? "FAILED"
                               : (dl.d.receivedBytes / 1048576).toFixed(1) + " / " + (dl.d.totalBytes > 0 ? (dl.d.totalBytes / 1048576).toFixed(1) : "?") + " MB" }
                    Rectangle { x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 7; height: 2; radius: 1; color: dl.done ? "#6fcfa8" : pal.acc
                                width: (parent.width - 28) * (dl.d.totalBytes > 0 ? dl.d.receivedBytes / dl.d.totalBytes : 0) }
                    Glyph { anchors.right: parent.right; anchors.rightMargin: 12; y: 8; text: dl.done || dl.bad ? "✕" : "■"; font.pixelSize: 11; color: pal.dim
                            MouseArea { anchors.fill: parent; anchors.margins: -6
                                        onClicked: dl.done || dl.bad ? win.dls = win.dls.filter(x => x !== dl.d) : dl.d.cancel() } }
                    MouseArea { anchors.fill: parent; z: -1; enabled: dl.done; cursorShape: Qt.PointingHandCursor
                                onClicked: Qt.openUrlExternally("file://" + dl.d.downloadDirectory) }
                    Timer { running: dl.done; interval: 8000; onTriggered: win.dls = win.dls.filter(x => x !== dl.d) }
                    NumberAnimation on x { from: 360; to: 0; duration: 300; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    // ══════════ КОНТЕКСТНОЕ МЕНЮ ══════════
    MouseArea { anchors.fill: parent; visible: menu.visible; acceptedButtons: Qt.AllButtons; onPressed: menu.visible = false }
    Rectangle {
        id: menu
        property var items: []
        function show(v, r) {
            const W = WebEngineView, it = [], sel = r.selectedText, link = r.linkUrl.toString();
            if (link) it.push(["󰏌  Открыть в новой вкладке", () => win.newTab(link, true)], ["󰆏  Копировать ссылку", () => v.triggerWebAction(W.CopyLinkToClipboard)]);
            if (r.mediaType === ContextMenuRequest.MediaTypeImage)
                it.push(["󰋩  Копировать картинку", () => v.triggerWebAction(W.CopyImageToClipboard)], ["󰏌  Картинку в новой вкладке", () => win.newTab(r.mediaUrl.toString(), true)]);
            if (r.isContentEditable) it.push(["󰆐  Вырезать", () => v.triggerWebAction(W.Cut)], ["󰆏  Копировать", () => v.triggerWebAction(W.Copy)], ["󰆒  Вставить", () => v.triggerWebAction(W.Paste)]);
            else if (sel) it.push(["󰆏  Копировать", () => v.triggerWebAction(W.Copy)],
                                  ["󰍉  Искать «" + (sel.length > 18 ? sel.slice(0, 18) + "…" : sel) + "»", () => win.newTab(win.searchUrl + encodeURIComponent(sel), false)]);
            if (it.length) it.push(null);
            it.push(["󰁍  Назад", () => v.goBack(), v.canGoBack], ["󰁔  Вперёд", () => v.goForward(), v.canGoForward], ["󰑐  Обновить", () => v.reload()]);
            items = it;
            const p = v.mapToItem(win.contentItem, r.position.x, r.position.y);
            x = Math.min(p.x, win.width - width - 8); y = Math.min(p.y, win.height - col.implicitHeight - 20);
            visible = true; menuIn.restart();
        }
        visible: false
        width: 260; height: col.implicitHeight + 12; radius: 10
        color: Qt.alpha(pal.panel, 0.97); border.width: 1; border.color: Qt.alpha(pal.acc, 0.55)
        transform: Scale { id: msc; origin.y: 0 }
        ParallelAnimation { id: menuIn
            NumberAnimation { target: msc; property: "yScale"; from: 0.05; to: 1; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { target: menu; property: "opacity"; from: 0; to: 1; duration: 100 } }
        Column {
            id: col; x: 6; y: 6; width: parent.width - 12
            Repeater {
                model: menu.items
                Item {
                    required property var modelData
                    width: col.width; height: modelData ? 30 : 9
                    readonly property bool ok: !!modelData && modelData[2] !== false
                    Rectangle { visible: !modelData; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Qt.alpha(pal.acc, 0.2) }
                    Rectangle { visible: !!modelData; anchors.fill: parent; radius: 6; color: mia.containsMouse && parent.ok ? pal.sel : "transparent" }
                    Text { visible: !!modelData; x: 10; anchors.verticalCenter: parent.verticalCenter; text: modelData ? modelData[0] : ""
                           font.family: win.mono; font.pixelSize: 13; color: parent.ok ? pal.text : Qt.alpha(pal.dim, 0.5) }
                    MouseArea { id: mia; anchors.fill: parent; hoverEnabled: true; enabled: parent.ok
                                onClicked: { menu.visible = false; modelData[1](); } }
                }
            }
        }
    }

    // ══════════ ВЫБОР ТЕМЫ ══════════
    MouseArea { anchors.fill: parent; visible: themes_.visible; onPressed: themes_.visible = false }
    Rectangle {
        id: themes_
        visible: false
        anchors.right: parent.right; anchors.rightMargin: 120; y: 44
        width: 250; height: tcol.implicitHeight + 16; radius: 12
        color: Qt.alpha(pal.panel, 0.97); border.width: 1; border.color: Qt.alpha(pal.acc, 0.55)
        onVisibleChanged: if (visible) tIn.restart()
        NumberAnimation { id: tIn; target: themes_; property: "opacity"; from: 0; to: 1; duration: 140 }
        Column {
            id: tcol; x: 8; y: 8; width: parent.width - 16; spacing: 2
            Repeater {
                model: win.themes
                Rectangle {
                    id: trow
                    required property var modelData
                    width: tcol.width; height: 40; radius: 8
                    color: tma2.containsMouse ? Qt.alpha(pal.btn, 0.9) : modelData.id === cfg.theme ? Qt.alpha(pal.sel, 0.25) : "transparent"
                    Row { x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Repeater { model: ["bg", "panel", "sel", "acc", "light"]
                            Rectangle { width: 14; height: 22; radius: 3; color: trow.modelData[modelData]; border.width: 1; border.color: Qt.alpha("#ffffff", 0.08) } } }
                    Text { x: 108; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; font.family: win.mono; font.pixelSize: 13; font.letterSpacing: 2
                           color: modelData.id === cfg.theme ? pal.text : pal.dim }
                    MouseArea { id: tma2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { win.setTheme(modelData.id); themes_.visible = false; } }
                }
            }
        }
    }

    // ── смена темы: развёртка сверху вниз + рваные полосы ──
    Item {
        id: themeFx
        anchors.fill: parent; visible: false
        function restart() { tfx.restart(); }
        property real p: 0
        Rectangle { width: parent.width; y: themeFx.p * parent.height - 2; height: 3; color: pal.light; opacity: 0.9 }
        Rectangle { width: parent.width; y: themeFx.p * parent.height - 80; height: 78
                    gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.alpha(pal.acc, 0.22) } } }
        Repeater { model: 10
            Rectangle { width: parent.width * (0.3 + Math.random() * 0.7); x: Math.random() * parent.width * 0.4
                        y: Math.random() * parent.height; height: 2 + Math.random() * 14; color: index % 2 ? pal.acc : pal.light
                        opacity: themeFx.p < 0.35 ? 0.25 : 0 } }
        SequentialAnimation {
            id: tfx
            PropertyAction { target: themeFx; property: "visible"; value: true }
            NumberAnimation { target: themeFx; property: "p"; from: 0; to: 1.05; duration: 700; easing.type: Easing.InOutQuad }
            PropertyAction { target: themeFx; property: "visible"; value: false }
        }
    }

    // ── рамка окна и растягивание за края ──
    Rectangle { anchors.fill: parent; color: "transparent"; border.width: win.maxed ? 0 : 1; border.color: Qt.alpha(pal.acc, 0.35) }
    Repeater {
        model: [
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
