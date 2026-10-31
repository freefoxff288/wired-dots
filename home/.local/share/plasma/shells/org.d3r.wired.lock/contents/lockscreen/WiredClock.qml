// Часы в стиле Wired: PRESENT DAY / PRESENT TIME, изредка глитч.
import QtQuick

Item {
    id: clock
    property Item shadow            // назначается в LockScreenUi (свечение)
    readonly property string mono: "FiraCode Nerd Font Mono"
    property date now: new Date()
    property string glitch: ""
    implicitWidth: col.implicitWidth
    implicitHeight: col.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.now = new Date() }
    Timer {
        interval: 7000; running: true; repeat: true
        onTriggered: {
            interval = 5000 + Math.random() * 9000;
            const j = "ｦｱｳｴｵｶｷｸｹｺｻｼｽ01#$%&▓▒";
            let s = "";
            for (let i = 0; i < 8; i++) s += j[Math.floor(Math.random() * j.length)];
            clock.glitch = s; restore.restart();
        }
    }
    Timer { id: restore; interval: 110; onTriggered: clock.glitch = "" }

    Column {
        id: col
        spacing: 2
        Row {
            spacing: 18
            Text { text: "PRESENT DAY"; font.family: clock.mono; font.pixelSize: 24; color: "#6f88c8"; anchors.baseline: date.baseline }
            Text { id: date; text: Qt.formatDate(clock.now, "dd.MM.yyyy"); font.family: clock.mono; font.pixelSize: 26; color: "#c5dafd" }
        }
        Row {
            spacing: 18
            Text { text: "PRESENT TIME"; font.family: clock.mono; font.pixelSize: 24; color: "#6f88c8"; anchors.baseline: time.baseline }
            Text {
                id: time
                text: clock.glitch || Qt.formatTime(clock.now, "HH:mm:ss")
                font.family: clock.mono; font.pixelSize: 110; font.weight: Font.Light
                color: clock.glitch ? "#e8607e" : "#dce6ff"
                transform: Translate { x: clock.glitch ? 4 : 0 }
            }
        }
    }
}
