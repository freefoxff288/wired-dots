// Заставка загрузки Wired: лог загрузки NAVI, крест, «Present day. Present time.»
import QtQuick

Rectangle {
    id: root
    color: "#050b24"
    property int stage
    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property var boot: [
        ["COPLAND OS ENTERPRISE", "v7.0 · navi"],
        ["ok", "mounting /dev/wired"],
        ["ok", "protocol 7 ............. loaded"],
        ["ok", "psyche processor ....... online"],
        ["ok", "schumann resonance ..... locked"],
        ["ok", "memory layer 13 ........ restored"],
        ["ok", "knights filter ......... active"],
        ["ok", "user session ........... online"],
        ["..", "connecting to the Wired"]
    ]
    property int shown: 0
    property real progress: 0
    property bool done: stage >= 5
    property string glitch: ""

    onStageChanged: progress = Math.max(progress, Math.min(1, stage / 6))

    Timer { // строки лога печатаются по одной
        interval: 140; running: root.shown < root.boot.length; repeat: true
        onTriggered: root.shown++
    }
    Timer { interval: 60; running: true; repeat: true; onTriggered: root.progress = Math.min(root.done ? 1 : 0.92, root.progress + 0.012) }
    Timer {
        interval: 900; running: true; repeat: true
        onTriggered: {
            interval = 600 + Math.random() * 1400;
            const j = "ｦｱｳｴｵｶｷｸｹｺｻｼｽ01#$%&▓▒";
            let s = ""; for (let i = 0; i < 26; i++) s += j[Math.floor(Math.random() * j.length)];
            root.glitch = s; restore.restart();
        }
    }
    Timer { id: restore; interval: 90; onTriggered: root.glitch = "" }

    Canvas { // сканлинии
        anchors.fill: parent
        onPaint: {
            const g = getContext("2d"); g.reset();
            g.fillStyle = Qt.rgba(0.25, 0.4, 0.95, 0.035);
            for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1);
        }
    }

    // лог загрузки
    Column {
        x: 64; y: 56
        spacing: 8
        Repeater {
            model: root.shown
            Row {
                spacing: 14
                readonly property var l: root.boot[index]
                Text {
                    text: index === 0 ? l[0] : "[ " + (l[0] === ".." && root.done ? "ok" : l[0]) + " ]"
                    font.family: root.mono; font.pixelSize: 20; font.bold: index === 0
                    color: index === 0 ? "#6898f7" : (l[0] === "ok" || root.done ? "#6fcfa8" : "#e8c27a")
                }
                Text {
                    text: l[1] + (index === root.shown - 1 && !root.done ? "_" : "")
                    font.family: root.mono; font.pixelSize: 20
                    color: index === 0 ? "#5f78b8" : "#c5dafd"
                }
            }
        }
    }

    // крест по центру
    Text {
        id: cross
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -40
        text: "⠀⠀⠀⠀⠀⢀⣀⣤⣠⣶⡴⣿⠶⣿⢾⡷⢾⡷⣶⣦⣴⣠⣤⣀⡀\n⠀⣰⣦⢼⣷⠻⠿⠛⠁⠉⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠉⠘⠛⠻⢿⣴⡄\n⢶⣿⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣭⡅\n⠲⢶⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣿⡇\n⠀⠻⢿⣶⣄⣤⣀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣶⡇\n⠀⠀⠈⠉⠉⠛⠙⠛⣿⡷⣾⡷⠀⠀⠀⣤⣄⣴⣦⣴⣦⣤⣀⣀⢾⡿\n⠀⠀⠀⠀⠀⠀⢀⡀⢀⡀⢰⣿⣗⣼⠿⠟⠋⠉⠉⠉⠉⠛⠙⠛⠁\n⠀⠀⠀⠀⠀⣤⣼⠟⠿⠟⢧⣠⡗⠉\n⠀⠀⠀⢀⡴⠿⢏\n⠀⢀⡀⠈⡇⢼⠉⢀⡀\n⠐⣿⢾⠶⡧⢺⠶⣇⡷⠂\n⠀⠈⠁⠀⡗⢸⠀⠈⠁\n⠀⠀⠀⠀⣧⢹\n⠀⠀⠀⠰⢯⣽⠷"
        font.family: root.mono; font.pixelSize: 26; lineHeight: 0.95
        color: "#8eb4fb"
        opacity: 0
        NumberAnimation on opacity { from: 0; to: 0.9; duration: 1200; easing.type: Easing.OutCubic }
        transform: Translate { x: root.glitch ? 6 : 0 }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: cross.bottom
        anchors.topMargin: 48
        spacing: 18
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.glitch || (root.done ? "Present day. Present time." : "connecting to the Wired")
            font.family: root.mono; font.pixelSize: 30; font.letterSpacing: 2
            color: root.glitch ? "#e8607e" : "#dce6ff"
        }
        Text { // полоса загрузки из символов
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property int n: 40
            readonly property int f: Math.round(root.progress * n)
            text: "[" + "█".repeat(f) + "░".repeat(n - f) + "] " + String(Math.round(root.progress * 100)).padStart(3) + "%"
            font.family: root.mono; font.pixelSize: 18
            color: "#6898f7"
        }
    }

    Text {
        anchors { right: parent.right; bottom: parent.bottom; margins: 48 }
        text: "NAVI · Copland OS Enterprise"
        font.family: root.mono; font.pixelSize: 18
        color: "#3a4f8c"
    }
}
