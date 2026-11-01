// Покебол: клик — случайный покемон, шанс шайни 1/SHINY. Спрайты — из pokemon-colorscripts (как в pokefetch).
// qml pokeball.qml -- --selftest — проверка разбора спрайта.
import QtQuick
import QtQuick.Window

Window {
    id: win
    width: 460; height: 540
    visible: true
    title: "Покебол"
    color: "#0b1233"

    readonly property string base: "file:///usr/local/opt/pokemon-colorscripts/"
    readonly property int shinyOdds: 100
    property var names: []
    property string state_: "ball"        // ball → shake → out
    property string mon: ""
    property bool shiny: false
    property var px: null                 // {w, h, rows: [[цвет|null]]}
    property int rolls: 0

    function read(url) { const x = new XMLHttpRequest(); x.open("GET", url, false); x.send(); return x.responseText; }

    // ANSI-спрайт → сетка пикселей. ▀: верх=fg, низ=bg; ▄: верх=bg, низ=fg; пробел: оба=bg.
    function parse(txt) {
        const rows = [];
        for (const line of txt.split("\n")) {
            if (!line.trim().length) continue;
            const top = [], bot = []; let fg = null, bg = null;
            const re = /\x1b\[([0-9;]*)m|([\s\S])/g; let m;
            while ((m = re.exec(line))) {
                if (m[1] !== undefined) {
                    const a = m[1].split(";").map(Number);
                    if (a[0] === 0) { fg = bg = null; }
                    else if (a[0] === 38) fg = `rgb(${a[2]},${a[3]},${a[4]})`;
                    else if (a[0] === 48) bg = `rgb(${a[2]},${a[3]},${a[4]})`;
                } else if (m[2] === "▀") { top.push(fg); bot.push(bg); }
                else if (m[2] === "▄") { top.push(bg); bot.push(fg); }
                else { top.push(bg); bot.push(bg); }
            }
            rows.push(top, bot);
        }
        // обрезать пустые края
        let x0 = 1e9, x1 = -1, y0 = 1e9, y1 = -1;
        rows.forEach((r, y) => r.forEach((c, x) => { if (c) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); } }));
        if (x1 < 0) return { w: 0, h: 0, rows: [] };
        return { w: x1 - x0 + 1, h: y1 - y0 + 1, rows: rows.slice(y0, y1 + 1).map(r => r.slice(x0, x1 + 1)) };
    }

    function roll() {
        if (state_ !== "ball" || !names.length) return;
        mon = names[Math.floor(Math.random() * names.length)];
        shiny = Math.random() < 1 / shinyOdds;
        px = parse(read(base + "colorscripts/small/" + (shiny ? "shiny/" : "regular/") + mon));
        rolls++;
        state_ = "shake"; shakeAnim.restart();
    }
    function back() { if (state_ === "out") { state_ = "ball"; ball.scale = 1; ball.opacity = 1; } }

    Component.onCompleted: {
        names = JSON.parse(read(base + "pokemon.json")).map(p => p.name);
        if (Qt.application.arguments.indexOf("--selftest") >= 0) {
            const p = parse(read(base + "colorscripts/small/regular/pikachu"));
            console.assert(names.length > 800, "мало покемонов");
            console.assert(p.w > 10 && p.h > 10 && p.rows.length === p.h, "спрайт не разобран");
            console.log("selftest ok:", names.length, "покемонов, pikachu", p.w + "x" + p.h);
            Qt.quit();
        }
    }

    // фон-вспышка для шайни
    Rectangle { anchors.fill: parent; color: "#3a2f0b"; opacity: win.state_ === "out" && win.shiny ? 0.55 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } } }

    // ── покебол ──
    Item {
        id: ball
        width: 180; height: 180
        anchors.centerIn: parent; anchors.verticalCenterOffset: -20
        visible: win.state_ !== "out"
        Behavior on scale { NumberAnimation { duration: 120 } }
        scale: ma.containsMouse && win.state_ === "ball" ? 1.06 : 1
        SequentialAnimation on anchors.verticalCenterOffset {   // покачивание в покое
            running: win.state_ === "ball"; loops: Animation.Infinite
            NumberAnimation { to: -30; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: -20; duration: 900; easing.type: Easing.InOutSine }
        }
        Canvas {
            anchors.fill: parent
            onPaint: {
                const g = getContext("2d"), r = width / 2 - 4, c = width / 2;
                g.reset(); g.lineWidth = 8; g.strokeStyle = "#111";
                g.beginPath(); g.arc(c, c, r, Math.PI, 0); g.closePath(); g.fillStyle = "#e3350d"; g.fill();
                g.beginPath(); g.arc(c, c, r, 0, Math.PI); g.closePath(); g.fillStyle = "#f2f2f2"; g.fill();
                g.beginPath(); g.arc(c, c, r, 0, 2 * Math.PI); g.stroke();
                g.beginPath(); g.moveTo(c - r, c); g.lineTo(c + r, c); g.stroke();
                g.beginPath(); g.arc(c, c, 24, 0, 2 * Math.PI); g.fillStyle = "#f2f2f2"; g.fill(); g.stroke();
                g.beginPath(); g.arc(c, c, 11, 0, 2 * Math.PI); g.lineWidth = 3; g.stroke();
                g.beginPath(); g.arc(c - r * 0.45, c - r * 0.55, r * 0.14, 0, 2 * Math.PI); g.fillStyle = "rgba(255,255,255,0.45)"; g.fill();
            }
        }
        SequentialAnimation {
            id: shakeAnim
            loops: 1
            SequentialAnimation { loops: 3
                RotationAnimation { target: ball; to: -22; duration: 110; easing.type: Easing.OutQuad }
                RotationAnimation { target: ball; to: 22; duration: 180; easing.type: Easing.InOutQuad }
                RotationAnimation { target: ball; to: 0; duration: 110; easing.type: Easing.InQuad }
                PauseAnimation { duration: 180 } }
            ParallelAnimation {
                NumberAnimation { target: ball; property: "scale"; to: 1.3; duration: 140 }
                NumberAnimation { target: ball; property: "opacity"; to: 0; duration: 140 }
                NumberAnimation { target: flash; property: "opacity"; from: 0.9; to: 0; duration: 500 }
            }
            ScriptAction { script: { win.state_ = "out"; sprite.requestPaint(); popAnim.restart(); } }
        }
    }
    Rectangle { id: flash; anchors.fill: parent; color: win.shiny ? "#ffe9a8" : "white"; opacity: 0 }

    // ── покемон ──
    Canvas {
        id: sprite
        width: 320; height: 320
        anchors.centerIn: parent; anchors.verticalCenterOffset: -30
        visible: win.state_ === "out"
        onPaint: {
            const g = getContext("2d"); g.reset();
            const p = win.px; if (!p || !p.w) return;
            const s = Math.floor(Math.min(width / p.w, height / p.h)), ox = (width - p.w * s) / 2, oy = (height - p.h * s) / 2;
            p.rows.forEach((r, y) => r.forEach((c, x) => { if (c) { g.fillStyle = c; g.fillRect(ox + x * s, oy + y * s, s, s); } }));
        }
        NumberAnimation on scale { id: popAnim; from: 0.1; to: 1; duration: 420; easing.type: Easing.OutBack; running: false }
    }

    // искры шайни
    Repeater {
        model: 14
        Text {
            visible: win.state_ === "out" && win.shiny
            text: "✦"; color: index % 2 ? "#ffd84a" : "#fff3c4"; font.pixelSize: 14 + Math.random() * 18
            x: win.width / 2 + Math.cos(index * 0.45 * Math.PI) * (110 + Math.random() * 70)
            y: win.height / 2 - 40 + Math.sin(index * 0.45 * Math.PI) * (110 + Math.random() * 60)
            SequentialAnimation on opacity { running: visible; loops: Animation.Infinite
                PauseAnimation { duration: index * 90 }
                NumberAnimation { from: 0; to: 1; duration: 300 } NumberAnimation { to: 0; duration: 500 } }
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 36
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: win.state_ === "out" && win.shiny
            text: "✦ SHINY ✦"; color: "#ffd84a"; font.pixelSize: 18; font.bold: true; font.letterSpacing: 4
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#dce6ff"; font.pixelSize: 26; font.bold: true
            text: win.state_ === "out" ? win.mon.split("-").map(w => w[0].toUpperCase() + w.slice(1)).join(" ")
                                       : win.state_ === "shake" ? "..." : "Нажми на покебол"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#5f78b8"; font.pixelSize: 13
            text: win.state_ === "out" ? "клик — вернуть в покебол" : "бросков: " + win.rolls + "   ·   шанс шайни 1/" + win.shinyOdds
        }
    }

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: win.state_ === "out" ? win.back() : win.roll() }
}
