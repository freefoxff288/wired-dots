// Wired Mixer — громкость и выбор устройств вывода/ввода (PipeWire через тот же модуль, что у апплета Plasma).
// Клавиши: ↑/↓ — громкость вывода, Shift+↑/↓ — микрофон, M — тишина, Esc или клик мимо — закрыть.
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS
import org.kde.plasma.private.volume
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
    width: 620; height: col.implicitHeight + 36
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint

    LS.Window.scope: "wired-mixer"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorBottom
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityOnDemand
    LS.Window.margins: ({ bottom: 60 })   // как у Wired Player — над панелью

    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property color bg: wc("#050b24")
    readonly property color accent: wc("#6898f7")
    readonly property color text: wc("#dce6ff")
    readonly property color dim: wc("#5f78b8")
    readonly property real normal: 65536          // 100% у PulseAudio

    SinkModel { id: sinks }
    SourceModel { id: sources }

    function step(dev, d) { if (dev) { dev.volume = Math.max(0, Math.min(normal, dev.volume + d * normal)); dev.muted = false; } }

    onActiveChanged: if (!active && shown) Qt.quit()
    property bool shown: false
    Timer { interval: 400; running: true; onTriggered: win.shown = true }

    // ── общие кусочки ──
    component Title: Text { font.family: win.mono; font.pixelSize: 11; font.letterSpacing: 2; color: win.dim }
    component Fader: Item {   // «сигнальная» полоса громкости, как прогресс в плеере
        id: f
        property var dev
        property bool mic: false
        readonly property real frac: dev ? Math.min(1, dev.volume / win.normal) : 0
        width: parent.width; height: 34
        Rectangle {   // тишина
            id: mute; width: 42; height: 30; radius: 8
            color: mma.containsMouse ? wc("#16215a") : Qt.alpha(wc("#0e1640"), 0.9)
            border.width: 1; border.color: f.dev && f.dev.muted ? wc("#e8607e") : Qt.alpha(win.accent, 0.35)
            Text { anchors.centerIn: parent; font.family: win.mono; font.pixelSize: 15
                   color: f.dev && f.dev.muted ? wc("#e8607e") : win.text
                   text: f.mic ? (f.dev && f.dev.muted ? "󰍭" : "󰍬")
                              : f.dev && f.dev.muted ? "󰝟" : (f.frac > 0.5 ? "󰕾" : f.frac > 0 ? "󰖀" : "󰕿") }
            MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (f.dev) f.dev.muted = !f.dev.muted }
        }
        Item {
            id: bar
            x: 56; y: 6; width: parent.width - 56 - 60; height: 18
            opacity: f.dev && f.dev.muted ? 0.35 : 1
            Rectangle { y: 8; width: parent.width; height: 2; color: Qt.alpha(win.accent, 0.2) }
            Repeater { model: 21
                Rectangle { x: index * (bar.width - 1) / 20; y: 5; width: 1; height: 8; color: Qt.alpha(win.accent, 0.25) } }
            Rectangle { y: 7; width: parent.width * f.frac; height: 4; radius: 2; color: win.accent }
            Rectangle { x: parent.width * f.frac - 6; y: 3; width: 12; height: 12; radius: 6
                        color: win.text; border.width: 3; border.color: Qt.alpha(win.accent, 0.5) }
            MouseArea {
                anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; enabled: !!f.dev
                function set(x) { f.dev.volume = Math.round(Math.max(0, Math.min(1, x / bar.width)) * win.normal); f.dev.muted = false; }
                onPressed: m => set(m.x - 6)
                onPositionChanged: m => { if (pressed) set(m.x - 6) }
                onWheel: w => win.step(f.dev, w.angleDelta.y > 0 ? 0.05 : -0.05)
            }
        }
        Text { anchors.right: parent.right; y: 6; width: 52; horizontalAlignment: Text.AlignRight
               font.family: win.mono; font.pixelSize: 14; color: win.text; text: Math.round(f.frac * 100) + "%" }
    }
    component DevList: Column {   // список устройств: клик — сделать устройством по умолчанию
        property alias model: rep.model
        width: parent.width; spacing: 2
        Repeater {
            id: rep
            Rectangle {
                readonly property var dev: model.PulseObject
                readonly property bool monitor: dev.name.endsWith(".monitor")
                visible: !monitor; width: parent.width; height: monitor ? 0 : 30; radius: 6
                color: dev.default ? Qt.alpha(wc("#3056e0"), 0.35) : dma.containsMouse ? wc("#16215a") : "transparent"
                border.width: dev.default ? 1 : 0; border.color: Qt.alpha(win.accent, 0.6)
                Text { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24; elide: Text.ElideRight
                       font.family: win.mono; font.pixelSize: 13; color: dev.default ? win.text : win.dim
                       text: (dev.default ? "◉  " : "○  ") + dev.description }
                MouseArea { id: dma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: dev.default = true }
            }
        }
    }

    Item {
        id: panel
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            const mic = e.modifiers & Qt.ShiftModifier;
            switch (e.key) {
            case Qt.Key_Escape: Qt.quit(); break;
            case Qt.Key_Up: win.step(mic ? PreferredDevice.source : PreferredDevice.sink, 0.05); break;
            case Qt.Key_Down: win.step(mic ? PreferredDevice.source : PreferredDevice.sink, -0.05); break;
            case Qt.Key_M: if (PreferredDevice.sink) PreferredDevice.sink.muted = !PreferredDevice.sink.muted; break;
            default: return;
            }
            e.accepted = true;
        }

        // появление как у плеера: схлопнутая полоска раскрывается
        opacity: 0; transform: Scale { id: sc; origin.y: panel.height / 2; yScale: 0.02 }
        Component.onCompleted: { openAnim.start(); forceActiveFocus(); }
        ParallelAnimation {
            id: openAnim
            NumberAnimation { target: panel; property: "opacity"; to: 1; duration: 120 }
            NumberAnimation { target: sc; property: "yScale"; to: 1; duration: 220; easing.type: Easing.OutBack }
        }

        Rectangle {
            anchors.fill: parent; radius: 12
            color: Qt.alpha(win.bg, 0.94)
            border.width: 1; border.color: Qt.alpha(win.accent, 0.5)

            Column {
                id: col
                x: 18; y: 16; width: parent.width - 36; spacing: 8
                Text { font.family: win.mono; font.pixelSize: 15; color: win.text; text: "// AUDIO PROTOCOL" }
                Title { text: "OUTPUT"; topPadding: 4 }
                Fader { dev: PreferredDevice.sink }
                DevList { model: sinks }
                Title { text: "INPUT"; topPadding: 10 }
                Fader { dev: PreferredDevice.source; mic: true }
                DevList { model: sources }
                Text { topPadding: 6; font.family: win.mono; font.pixelSize: 11; color: wc("#3a4f8c")
                       text: "› ↑ ↓ vol   shift+↑ ↓ mic   m mute   esc close" }
            }
        }
    }
}
