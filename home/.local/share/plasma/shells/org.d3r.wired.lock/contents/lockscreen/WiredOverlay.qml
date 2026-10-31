// Поверх обоев: синий тон, сканлинии, шапка NAVI и строка статуса.
import QtQuick

Item {
    id: o
    property bool uiVisible: false
    readonly property string mono: "FiraCode Nerd Font Mono"
    property bool cursorOn: true
    property int glitch: 0

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.02, 0.04, 0.14, 0.35) }
            GradientStop { position: 1.0; color: Qt.rgba(0.02, 0.04, 0.14, o.uiVisible ? 0.85 : 0.6) }
        }
        Behavior on opacity { NumberAnimation { duration: 400 } }
    }
    Canvas { // сканлинии: рисуются один раз
        anchors.fill: parent
        opacity: 0.55
        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.fillStyle = Qt.rgba(0, 0, 0.05, 0.22);
            for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1);
        }
    }
    Repeater { // глитч-полосы
        model: o.glitch > 0 ? 5 : 0
        Rectangle {
            x: Math.random() * 40 - 20
            y: Math.random() * o.height
            width: o.width
            height: 2 + Math.random() * 10
            color: Qt.rgba(0.41, 0.6, 0.97, 0.08 + Math.random() * 0.12)
        }
    }
    Timer { interval: 530; running: true; repeat: true; onTriggered: o.cursorOn = !o.cursorOn }
    Timer {
        interval: 9000; running: true; repeat: true
        onTriggered: { interval = 6000 + Math.random() * 12000; o.glitch = 3; }
    }
    Timer { interval: 60; running: o.glitch > 0; repeat: true; onTriggered: o.glitch-- }

    Column {
        x: 56; y: 48
        spacing: 6
        Row {
            spacing: 12
            Text { text: "NAVI"; font.family: o.mono; font.pixelSize: 22; font.bold: true; color: "#6898f7" }
            Text { text: "·  Copland OS Enterprise"; font.family: o.mono; font.pixelSize: 22; color: "#5f78b8" }
        }
        Rectangle { width: 540; height: 1; color: Qt.rgba(0.19, 0.34, 0.88, 0.8) }
        Text { text: "› session   locked"; font.family: o.mono; font.pixelSize: 18; color: "#8ea3d6" }
        Text { text: "› user      " + kscreenlocker_userName; font.family: o.mono; font.pixelSize: 18; color: "#8ea3d6" }
    }
    Text {
        x: 48
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 70
        text: "› " + (o.uiVisible ? "authentication required" : "connected to the Wired") + (o.cursorOn ? "_" : " ")
        font.family: o.mono; font.pixelSize: 19
        color: "#6898f7"
    }
}
