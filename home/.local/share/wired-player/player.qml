// Wired Player — всплывающее управление музыкой (любой MPRIS-плеер: Firefox, Spotify, mpv…).
// Клавиши: Space — пауза, ←/→ — перемотка 5 с, ↑/↓ — громкость, N/P — следующий/предыдущий, Tab — другой плеер, Esc — закрыть.
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS
import org.kde.plasma.private.mpris as Mpris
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
    width: 620; height: 250
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint

    LS.Window.scope: "wired-player"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorBottom
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityOnDemand
    LS.Window.margins: ({ bottom: 60 })   // чуть выше панели задач (её верх — 44 px)

    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property color bg: wc("#050b24")
    readonly property color accent: wc("#6898f7")
    readonly property color light: wc("#8eb4fb")
    readonly property color text: wc("#dce6ff")
    readonly property color dim: wc("#5f78b8")

    Mpris.Mpris2Model { id: mpris }
    readonly property var p: mpris.currentPlayer
    readonly property bool has: !!p
    readonly property bool playing: has && p.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property real len: has ? p.length : 0          // микросекунды
    property real pos: has ? p.position : 0
    property var wave: []

    function fmt(us) {
        const s = Math.max(0, Math.floor(us / 1e6));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function seek(sec) { if (has && p.canSeek) p.position = Math.max(0, Math.min(len, pos + sec * 1e6)); }
    function vol(d) { if (has) p.changeVolume(d, false); }
    function nextPlayer() { const n = mpris.rowCount(); if (n > 1) mpris.currentIndex = (mpris.currentIndex + 1) % n; }

    // позиция у MPRIS не тикает сама — просим обновить
    Timer { interval: 500; running: win.playing; repeat: true; onTriggered: win.p.updatePosition() }
    // живая волна из wired-feed (если служба не запущена — просто ровная линия)
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState === XMLHttpRequest.DONE && x.status === 200)
                    try { win.wave = JSON.parse(x.responseText).w; } catch (e) {}
                waveCv.requestPaint();
            };
            x.open("GET", "http://127.0.0.1:47811/scope"); x.send();
        }
    }

    // закрытие: Esc или клик в другое место (окно теряет фокус)
    onActiveChanged: if (!active && shown) Qt.quit()
    property bool shown: false
    Timer { interval: 400; running: true; onTriggered: win.shown = true }

    Item {
        id: panel
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            switch (e.key) {
            case Qt.Key_Escape: Qt.quit(); break;
            case Qt.Key_Space: if (win.has) win.p.PlayPause(); break;
            case Qt.Key_Left: win.seek(-5); break;
            case Qt.Key_Right: win.seek(5); break;
            case Qt.Key_Up: win.vol(0.05); break;
            case Qt.Key_Down: win.vol(-0.05); break;
            case Qt.Key_N: if (win.has) win.p.Next(); break;
            case Qt.Key_P: if (win.has) win.p.Previous(); break;
            case Qt.Key_Tab: win.nextPlayer(); break;
            default: return;
            }
            e.accepted = true;
        }

        // появление: вспышка + схлопнутая полоска раскрывается (как окна)
        opacity: 0; transform: Scale { id: sc; origin.y: panel.height / 2; yScale: 0.02 }
        Component.onCompleted: { openAnim.start(); forceActiveFocus(); }
        ParallelAnimation {
            id: openAnim
            NumberAnimation { target: panel; property: "opacity"; to: 1; duration: 120 }
            NumberAnimation { target: sc; property: "yScale"; to: 1; duration: 220; easing.type: Easing.OutBack }
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Qt.alpha(win.bg, 0.92)
            border.width: 1
            border.color: Qt.alpha(win.accent, 0.5)
            clip: true

            // волна звука на фоне
            Canvas {
                id: waveCv
                anchors.fill: parent
                renderTarget: Canvas.FramebufferObject
                onPaint: {
                    const g = getContext("2d"), W = width, H = height, w = win.wave, n = w.length;
                    g.reset();
                    if (!n) return;
                    for (const [a, lw] of [[0.10, 6], [0.30, 1.3]]) {
                        g.strokeStyle = Qt.rgba(0.41, 0.6, 0.97, a); g.lineWidth = lw;
                        g.beginPath();
                        for (let i = 0; i < n; i++) {
                            const x = W * i / (n - 1), y = H * 0.55 - Math.max(-1, Math.min(1, w[i] * 2.2)) * H * 0.3;
                            i ? g.lineTo(x, y) : g.moveTo(x, y);
                        }
                        g.stroke();
                    }
                }
            }
            // строки развёртки
            Canvas {
                anchors.fill: parent
                onPaint: {
                    const g = getContext("2d"); g.fillStyle = Qt.rgba(0, 0, 0, 0.18);
                    for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1);
                }
            }

            // заголовок
            Text {
                x: 18; y: 12
                font.family: win.mono; font.pixelSize: 12; color: win.dim
                textFormat: Text.StyledText
                text: "<b><font color='" + wc(wc("#6898f7")) + "'>WIRED</font></b> · " + (win.has ? win.p.identity.toLowerCase() : "no signal")
                      + (mpris.rowCount() > 1 ? "  <font color='" + wc(wc("#3a4f8c")) + "'>[tab ⇄]</font>" : "")
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 12
                font.family: win.mono; font.pixelSize: 12
                color: win.playing ? win.light : win.dim
                text: win.playing ? "● receiving" : win.has ? "‖ paused" : "○ offline"
                SequentialAnimation on opacity { running: win.playing; loops: Animation.Infinite
                    NumberAnimation { to: 0.4; duration: 700 } NumberAnimation { to: 1; duration: 700 } }
            }

            // обложка в синей тонировке
            Rectangle {
                id: art
                x: 18; y: 40; width: 150; height: 150
                radius: 6; color: wc("#0b1233")
                border.width: 1; border.color: Qt.alpha(win.accent, 0.4)
                clip: true
                Image {
                    anchors.fill: parent; anchors.margins: 1
                    source: win.has ? win.p.artUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: 0.85
                }
                Rectangle { anchors.fill: parent; color: wc("#3056e0"); opacity: 0.22 }   // тонировка под палитру
                Text {
                    anchors.centerIn: parent; visible: !win.has || !win.p.artUrl
                    text: "✝"; color: win.dim; font.pixelSize: 56
                }
            }

            // трек
            Column {
                x: 186; y: 46; width: parent.width - 204; spacing: 4
                Text {
                    width: parent.width; elide: Text.ElideRight
                    font.family: win.mono; font.pixelSize: 19; font.bold: true; color: win.text
                    text: win.has && win.p.track ? win.p.track : "nothing is playing_"
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    font.family: win.mono; font.pixelSize: 14; color: win.light
                    text: win.has ? [win.p.artist, win.p.album].filter(x => x).join(" — ") : "let's all love lain"
                }
            }

            // прогресс: «сигнальная» полоса с делениями
            Item {
                id: bar
                x: 186; y: 118; width: parent.width - 204; height: 18
                readonly property real frac: win.len > 0 ? Math.min(1, win.pos / win.len) : 0
                Rectangle { y: 8; width: parent.width; height: 2; color: Qt.alpha(win.accent, 0.2) }
                Repeater {
                    model: 21
                    Rectangle { x: index * (bar.width - 1) / 20; y: 5; width: 1; height: 8; color: Qt.alpha(win.accent, 0.25) }
                }
                Rectangle { y: 7; width: parent.width * bar.frac; height: 4; radius: 2; color: win.accent }
                Rectangle {
                    x: parent.width * bar.frac - 5; y: 4; width: 10; height: 10; radius: 5
                    color: win.text; border.width: 3; border.color: Qt.alpha(win.accent, 0.5)
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: win.has && win.p.canSeek && win.len > 0
                    cursorShape: Qt.PointingHandCursor
                    onClicked: m => win.p.position = win.len * m.x / width
                }
            }
            Text { x: 186; y: 140; font.family: win.mono; font.pixelSize: 11; color: win.dim; text: win.fmt(win.pos) }
            Text { anchors.right: parent.right; anchors.rightMargin: 18; y: 140; font.family: win.mono; font.pixelSize: 11; color: win.dim; text: win.len > 0 ? win.fmt(win.len) : "--:--" }

            // кнопки
            Row {
                x: 186; y: 166; spacing: 10
                component Btn: Rectangle {
                    property string label; property bool big: false; signal hit()
                    width: big ? 56 : 42; height: 36; radius: 8
                    color: ma.pressed ? wc("#3056e0") : ma.containsMouse ? wc("#16215a") : Qt.alpha(wc("#0e1640"), 0.9)
                    border.width: 1; border.color: Qt.alpha(win.accent, ma.containsMouse ? 0.8 : 0.35)
                    Text { anchors.centerIn: parent; text: parent.label; color: win.text; font.family: win.mono; font.pixelSize: big ? 18 : 15 }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.hit() }
                }
                Btn { label: "⏮"; onHit: if (win.has) win.p.Previous() }
                Btn { label: win.playing ? "⏸" : "▶"; big: true; onHit: if (win.has) win.p.PlayPause() }
                Btn { label: "⏭"; onHit: if (win.has) win.p.Next() }
            }
            // громкость
            Row {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 176; spacing: 3
                Text { text: "vol "; color: win.dim; font.family: win.mono; font.pixelSize: 12 }
                Repeater {
                    model: 10
                    Rectangle {
                        width: 6; height: 16; radius: 1
                        color: win.has && win.p.volume > index / 10 ? win.accent : Qt.alpha(win.accent, 0.18)
                        MouseArea { anchors.fill: parent; onClicked: if (win.has) win.p.volume = (index + 1) / 10 }
                    }
                }
            }

            Text {
                x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                font.family: win.mono; font.pixelSize: 11; color: wc("#3a4f8c")
                text: "› space play   ← → seek   ↑ ↓ vol   n/p track   esc close"
            }
        }
    }
}
