import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.ksysguard.sensors as Sensors
import QtCore

// Бесконечный лог Wired: выдуманные сообщения NAVI вперемешку с настоящими показателями системы.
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
    readonly property color cBg: wc("#070c26")
    readonly property color cAccent: wc("#6898f7")
    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property int maxLines: 20

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Sensors.Sensor { id: cpu;   sensorId: "cpu/all/usage";              updateRateLimit: 2000 }
    Sensors.Sensor { id: temp;  sensorId: "cpu/all/maximumTemperature"; updateRateLimit: 2000 }
    Sensors.Sensor { id: ram;   sensorId: "memory/physical/usedPercent"; updateRateLimit: 2000 }
    Sensors.Sensor { id: down;  sensorId: "network/all/download";       updateRateLimit: 2000 }
    Sensors.Sensor { id: gpu;   sensorId: "gpu/gpu0/usage";             updateRateLimit: 2000 }

    function n(s) { return Math.round(Number(s.value) || 0); }
    function hex(len) { let s = ""; for (let i = 0; i < len; i++) s += "0123456789abcdef"[Math.floor(Math.random() * 16)]; return s; }
    function pick(a) { return a[Math.floor(Math.random() * a.length)]; }
    function junk(len) {
        const j = "ｦｱｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉ01#$%&▓▒░"; let s = "";
        for (let i = 0; i < len; i++) s += j[Math.floor(Math.random() * j.length)];
        return s;
    }

    // tag, color, текст
    function message(fakeOnly) {
        // при старте датчики ещё отдают нули — первые строки только выдуманные
        const r = fakeOnly || n(ram) === 0 ? 0.3 + Math.random() * 0.7 : Math.random();
        if (r < 0.30) return pick([
            ["SYS", wc("#6fcfa8"), "cpu load " + n(cpu) + "%" + (n(temp) > 0 ? " · core temp " + n(temp) + "°C" : "")],
            ["SYS", wc("#6fcfa8"), "memory in use " + n(ram) + "% · stable"],
            ["SYS", wc("#6fcfa8"), "gpu0 load " + n(gpu) + "%"],
            ["NET", wc("#8eb4fb"), "inbound " + (Number(down.value || 0) / 1024).toFixed(1) + " KiB/s"]]);
        if (r < 0.88) return pick([
            ["NAVI", wc("#6898f7"), "protocol 7 handshake ... ok"],
            ["NAVI", wc("#6898f7"), "layer sync " + Math.floor(Math.random() * 13 + 1) + "/13 complete"],
            ["NAVI", wc("#6898f7"), "copland os enterprise · heartbeat 0x" + hex(4)],
            ["NAVI", wc("#6898f7"), "psyche processor ... nominal"],
            ["WIRED", wc("#8eb4fb"), "presence detected at node " + hex(2) + ":" + hex(2) + ":" + hex(2)],
            ["WIRED", wc("#8eb4fb"), "packet " + hex(8) + " routed via schumann band"],
            ["WIRED", wc("#8eb4fb"), "signal strength " + (70 + Math.floor(Math.random() * 30)) + "%"],
            ["WIRED", wc("#8eb4fb"), "memory echo " + hex(6) + " restored"],
            ["KNIGHTS", wc("#e8607e"), "intrusion attempt from 0x" + hex(8) + " · dropped"],
            ["KNIGHTS", wc("#e8607e"), "unauthorized observer ... traced"],
            ["TACHIBANA", wc("#e8c27a"), "lab feed online · project " + hex(3)],
            ["LAIN", wc("#c5dafd"), pick(["who are you?", "i am here.", "everyone is connected.",
                                      "no matter where you go, everyone's connected.", "present day. present time.",
                                      "the wired is just another layer of the real world."])]]);
        return ["????", wc("#e8607e"), junk(16 + Math.floor(Math.random() * 14))];
    }

    ListModel { id: lines }

    function push(fakeOnly) {
        const m = message(fakeOnly), d = new Date();
        const ts = Qt.formatTime(d, "HH:mm:ss") + "." + String(d.getMilliseconds()).padStart(3, "0");
        lines.append({ ts: ts, tag: m[0], tagColor: m[1], msg: m[2], shown: 0 });
        while (lines.count > maxLines) lines.remove(0);
    }

    Timer { // новая строка через случайный интервал — лог «живой», а не метроном
        interval: 900; running: true; repeat: true
        onTriggered: { root.push(); interval = 250 + Math.random() * 1700; }
    }
    Timer { // эффект печати последней строки
        interval: 45; running: true; repeat: true
        onTriggered: {
            const i = lines.count - 1;
            if (i >= 0 && lines.get(i).shown < lines.get(i).msg.length) lines.setProperty(i, "shown", lines.get(i).shown + 4);
        }
    }
    Timer { // редкий глитч: случайная строка на миг превращается в мусор
        interval: 3000; running: true; repeat: true
        onTriggered: {
            interval = 2500 + Math.random() * 6000;
            if (lines.count < 3) return;
            const i = Math.floor(Math.random() * (lines.count - 1)), orig = lines.get(i).msg;
            lines.setProperty(i, "msg", root.junk(orig.length));
            restore.idx = i; restore.orig = orig; restore.restart();
        }
    }
    Timer { id: restore; interval: 120; property int idx; property string orig
        onTriggered: if (idx < lines.count) lines.setProperty(idx, "msg", orig) }

    Component.onCompleted: { for (let i = 0; i < 8; i++) { push(true); lines.setProperty(lines.count - 1, "shown", 999); } }

    fullRepresentation: Item {
        Layout.preferredWidth: 460
        Layout.preferredHeight: 430
        Layout.minimumWidth: 260
        Layout.minimumHeight: 160

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Qt.alpha(root.cBg, 0.72)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, 0.35)
            clip: true

            Text {
                id: head
                x: 16; y: 12
                text: "WIRED // log"
                font.family: root.mono; font.pixelSize: 13; font.bold: true
                color: root.cAccent
            }
            Rectangle { x: 16; y: head.y + head.height + 6; width: parent.width - 32; height: 1; color: Qt.alpha(root.cAccent, 0.35) }

            Column {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
                spacing: 3
                Repeater {
                    model: lines
                    Row {
                        width: parent.width
                        // старые строки тускнеют
                        opacity: 0.25 + 0.75 * (index + 1) / lines.count
                        spacing: 8
                        Text { text: model.ts; font.family: root.mono; font.pixelSize: 12; color: wc("#3a4f8c") }
                        Text { text: (model.tag || "").padEnd(9); font.family: root.mono; font.pixelSize: 12; font.bold: true; color: model.tagColor }
                        Text {
                            width: parent.width - x
                            elide: Text.ElideRight
                            text: (model.msg || "").slice(0, model.shown) + (index === lines.count - 1 ? "_" : "")
                            font.family: root.mono; font.pixelSize: 12
                            color: wc("#c5dafd")
                        }
                    }
                }
            }
        }
    }
}
