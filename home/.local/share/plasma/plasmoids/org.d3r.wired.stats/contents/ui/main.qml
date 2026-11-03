import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.ksysguard.sensors as Sensors
import QtCore

PlasmoidItem {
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

    id: root

    // палитра схемы Wired (как в Plasma/kitty)
    readonly property color cBg: wc("#070c26")
    readonly property color cAccent: wc("#6898f7")
    readonly property color cLight: wc("#8eb4fb")
    readonly property color cText: wc("#c5dafd")
    readonly property color cDim: wc("#5f78b8")
    readonly property color cHot: wc("#e8607e")
    readonly property string mono: "FiraCode Nerd Font Mono" // строго моноширинный: иначе nbsp уже символа и колонки едут

    property date now: new Date()
    property bool cursorOn: true
    property string wiredLine: "connected to the Wired"
    property real jitter: 0

    // один main.qml на три виджета (org.d3r.wired, .clock, .stats) — режим по имени виджета
    readonly property bool showClock: !Plasmoid.pluginName.endsWith(".stats")
    readonly property bool showStats: !Plasmoid.pluginName.endsWith(".clock")

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    function bar(percent) {
        const n = 14, filled = Math.round(Math.max(0, Math.min(100, percent)) / 100 * n);
        return "█".repeat(filled) + "░".repeat(n - filled);
    }
    function gib(bytes) { return (bytes / 1073741824).toFixed(1); }
    function speed(bps) {
        const u = ["B", "KiB", "MiB", "GiB"];
        let i = 0;
        while (bps >= 1024 && i < u.length - 1) { bps /= 1024; i++; }
        return (i === 0 ? Math.round(bps) : bps.toFixed(1)) + " " + u[i] + "/s";
    }
    function uptime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return (d > 0 ? d + "d " : "") + h + "h " + m + "m";
    }
    function num(sensor) { return Number(sensor.value) || 0; }
    function color(c, s) { return "<font color='" + c + "'>" + s + "</font>"; }
    function meter(label, percent, tail) {
        return "› " + label.padEnd(5) + root.color(root.cAccent, root.bar(percent)) + " " + tail;
    }

    Sensors.Sensor { enabled: root.showStats; id: cpu;     sensorId: "cpu/all/usage";               updateRateLimit: 1000 }
    Sensors.Sensor { enabled: root.showStats; id: cpuTemp; sensorId: "cpu/all/maximumTemperature";  updateRateLimit: 1000 }
    Sensors.Sensor { enabled: root.showStats; id: ramUsed; sensorId: "memory/physical/used";        updateRateLimit: 2000 }
    Sensors.Sensor { enabled: root.showStats; id: ramTot;  sensorId: "memory/physical/total" }
    Sensors.Sensor { enabled: root.showStats; id: gpu;     sensorId: "gpu/gpu0/usage";              updateRateLimit: 1000 }
    Sensors.Sensor { enabled: root.showStats; id: gpuTemp; sensorId: "gpu/gpu0/temperature";        updateRateLimit: 1000 }
    Sensors.Sensor { enabled: root.showStats; id: vramUsed; sensorId: "gpu/gpu0/usedVram";          updateRateLimit: 2000 }
    Sensors.Sensor { enabled: root.showStats; id: vramTot; sensorId: "gpu/gpu0/totalVram" }
    Sensors.Sensor { enabled: root.showStats; id: netDown; sensorId: "network/all/download";        updateRateLimit: 1000 }
    Sensors.Sensor { enabled: root.showStats; id: netUp;   sensorId: "network/all/upload";          updateRateLimit: 1000 }
    Sensors.Sensor { enabled: root.showStats; id: upt;     sensorId: "os/system/uptime";            updateRateLimit: 60000 }
    Sensors.Sensor { enabled: root.showStats; id: host;    sensorId: "os/system/hostname" }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Timer { interval: 530;  running: true; repeat: true; onTriggered: root.cursorOn = !root.cursorOn }

    // глитч: изредка последняя строка на мгновение превращается в мусор, как лог на обоях
    Timer {
        id: glitchTimer
        interval: 6000; running: true; repeat: true
        onTriggered: {
            interval = 4000 + Math.random() * 8000;
            const junk = "ｦｱｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃ01#$%&▓▒";
            let s = "";
            for (let i = 0; i < 22; i++) s += junk[Math.floor(Math.random() * junk.length)];
            root.wiredLine = s;
            root.jitter = (Math.random() - 0.5) * 6;
            restore.restart();
        }
    }
    Timer { id: restore; interval: 140; onTriggered: { root.wiredLine = "connected to the Wired"; root.jitter = 0; } }

    fullRepresentation: Item {
        Layout.preferredWidth: frame.implicitWidth
        Layout.preferredHeight: frame.implicitHeight
        Layout.minimumWidth: frame.implicitWidth
        Layout.minimumHeight: frame.implicitHeight

        Rectangle {
            id: frame
            anchors.fill: parent
            implicitWidth: content.implicitWidth + 44
            implicitHeight: content.implicitHeight + 36
            radius: 10
            color: Qt.alpha(root.cBg, 0.72)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, 0.35)

            ColumnLayout {
                id: content
                x: 22
                y: 18
                spacing: 2
                transform: Translate { x: root.jitter }

                component Line: Text {
                    property string line
                    // пробелы сохраняем через white-space:pre: в моноширинном шрифте нет nbsp, а запасной глиф уже символа
                    text: "<span style='white-space:pre'>" + line + "</span>"
                    font.family: root.mono
                    font.pixelSize: 15
                    color: root.cText
                    textFormat: Text.RichText
                }

                ColumnLayout {
                    visible: root.showClock
                    spacing: 2
                    Line { line: root.color(root.cDim, "PRESENT DAY ") + ("  " + Qt.formatDate(root.now, "dd.MM.yyyy")) }
                    Line {
                        line: root.color(root.cDim, "PRESENT TIME") + ("  " + Qt.formatTime(root.now, "HH:mm:ss"))
                        font.pixelSize: 22
                        color: root.cLight
                    }
                }
                Line { visible: root.showClock && root.showStats; line: "─".repeat(36); color: Qt.alpha(root.cAccent, 0.5) }

                ColumnLayout {
                    visible: root.showStats
                    spacing: 2

                    Line {
                        line: root.meter("CPU", root.num(cpu), String(Math.round(root.num(cpu))).padStart(3) + "%  ")
                              + root.color(root.num(cpuTemp) >= 85 ? root.cHot : root.cDim, Math.round(root.num(cpuTemp)) + "°C")
                    }
                    Line {
                        line: root.meter("GPU", root.num(gpu), String(Math.round(root.num(gpu))).padStart(3) + "%  ")
                              + root.color(root.num(gpuTemp) >= 85 ? root.cHot : root.cDim, Math.round(root.num(gpuTemp)) + "°C")
                    }
                    Line {
                        readonly property real pct: root.num(ramTot) > 0 ? root.num(ramUsed) / root.num(ramTot) * 100 : 0
                        line: root.meter("RAM", pct, root.gib(root.num(ramUsed)) + "/" + root.gib(root.num(ramTot)) + " GiB")
                    }
                    Line {
                        readonly property real pct: root.num(vramTot) > 0 ? root.num(vramUsed) / root.num(vramTot) * 100 : 0
                        line: root.meter("VRAM", pct, root.gib(root.num(vramUsed)) + "/" + root.gib(root.num(vramTot)) + " GiB")
                    }
                    Line { line: ("› NET  ↓ " + root.speed(root.num(netDown)).padEnd(12) + " ↑ " + root.speed(root.num(netUp))) }
                    Line { line: ("› node " + (host.value || "…") + "   up " + root.uptime(root.num(upt))) }
                }
                Line {
                    visible: root.showClock
                    line: ("› " + root.wiredLine + (root.cursorOn ? "_" : " "))
                    color: root.cAccent
                }
            }
        }
    }
}
