// Clawd — экранный питомец: гуляет по верхнему краю панели задач.
// ЛКМ — поговорить, ПКМ — отправить спать до следующего включения (clawd on).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS

Window {
    id: win
    // ── настройки ──
    readonly property int px: 5                 // размер «пикселя» тела
    readonly property int panelLength: 1493     // длина панели задач (она по центру экрана)
    readonly property int standOn: 44           // высота верхнего края панели над низом экрана
    readonly property color orange: "#d97757"
    readonly property color dark: "#050b24"

    readonly property int bodyW: 10 * px
    readonly property int bodyH: 8 * px
    property bool talking: bubble.text !== ""
    width: talking ? 280 : bodyW + 10
    height: talking ? bodyH + 70 : bodyH + 22
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus

    LS.Window.scope: "clawd"
    LS.Window.layer: LS.Window.LayerTop
    LS.Window.anchors: LS.Window.AnchorBottom | LS.Window.AnchorLeft
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityNone
    LS.Window.margins: ({ left: Math.round(posX - (width - bodyW) / 2), bottom: standOn })

    // ── состояние ──
    readonly property real minX: (Screen.width - panelLength) / 2 + 12
    readonly property real maxX: (Screen.width + panelLength) / 2 - bodyW - 12
    property real posX: minX + Math.random() * (maxX - minX)
    property int dir: Math.random() < 0.5 ? -1 : 1
    property string mode: "walk"                // walk | idle | sleep | talk
    property int modeTicks: 60
    property int tick: 0
    property real hop: 0                        // высота прыжка
    property real hopV: 0
    property bool blink: false
    property int spin: 0

    readonly property var phrases: [
        "✻ Thinking…", "✻ Clauding…", "✻ Pondering…", "Present day. Present time.",
        "привет, d3r!", "let's all love Lain", "компилирую мысли…", "files synced ✓",
        "ctrl+c? не сегодня", "я просто маленький краб", "connected to the Wired_", "✻ Percolating…"
    ]

    function setMode(m, ticks) { mode = m; modeTicks = ticks; }
    function jump(v) { if (hop === 0) hopV = v; }
    function say(s, ticks) { bubble.text = s; setMode("talk", ticks); }

    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            win.tick++;
            // прыжок
            if (win.hop > 0 || win.hopV > 0) { win.hop = Math.max(0, win.hop + win.hopV); win.hopV -= 1.1; if (win.hop === 0) win.hopV = 0; }
            if (win.mode === "walk") {
                win.posX += win.dir * 1.6;
                if (win.posX <= win.minX || win.posX >= win.maxX) { win.dir = -win.dir; win.posX = Math.max(win.minX, Math.min(win.maxX, win.posX)); }
                if (Math.random() < 0.004) win.jump(6);
            }
            if (win.mode !== "sleep") win.blink = (win.tick % 70) < 3;
            if (win.mode === "talk") win.spin++;
            if (--win.modeTicks <= 0) {
                bubble.text = "";
                const r = Math.random();
                if (win.mode === "walk") {
                    if (r < 0.12) win.setMode("sleep", 200 + Math.random() * 300);
                    else if (r < 0.22) win.say(win.phrases[Math.floor(Math.random() * win.phrases.length)], 60);
                    else win.setMode("idle", 30 + Math.random() * 80);
                } else {
                    if (Math.random() < 0.5) win.dir = -win.dir;
                    win.setMode("walk", 80 + Math.random() * 220);
                }
            }
            body.requestPaint();
        }
    }

    // облачко с репликой
    Rectangle {
        visible: win.talking
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: body.top
        anchors.bottomMargin: 10
        width: bubble.implicitWidth + 24
        height: bubble.implicitHeight + 14
        radius: 8
        color: "#0b1233"
        border.color: "#6898f7"
        border.width: 1
        Text {
            id: bubble
            anchors.centerIn: parent
            text: ""
            font.family: "FiraCode Nerd Font Mono"
            font.pixelSize: 14
            color: "#dce6ff"
        }
    }

    // спящий: «z» уплывают вверх
    Text {
        visible: win.mode === "sleep"
        x: body.x + body.width - 6
        y: body.y - 14 - (win.tick % 40) / 2
        opacity: 1 - (win.tick % 40) / 40
        text: (win.tick % 80) < 40 ? "z" : "Z"
        font.family: "FiraCode Nerd Font Mono"; font.pixelSize: 14; font.bold: true
        color: "#8eb4fb"
    }

    Canvas {
        id: body
        width: win.bodyW
        height: win.bodyH
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - win.hop
        transform: Scale { origin.x: body.width / 2; xScale: win.dir }
        onPaint: {
            const g = getContext("2d"), p = win.px;
            g.reset();
            g.fillStyle = win.orange;
            const row = (r, cols) => { for (const c of cols) g.fillRect(c * p, r * p, p, p); };
            const sleeping = win.mode === "sleep", closed = sleeping || win.blink;
            const walkFrame = win.mode === "walk" && (Math.floor(win.tick / 4) % 2);
            row(0, [1,2,3,4,5,6,7,8]);
            row(1, closed ? [1,2,3,4,5,6,7,8] : [1,3,4,5,6,8]);
            row(2, [1,3,4,5,6,8]);
            if (closed) { g.fillRect(2 * p, 2 * p, p, p / 2); g.fillRect(7 * p, 2 * p, p, p / 2); }   // веки
            // руки: при разговоре машет правой
            const wave = win.mode === "talk" && (Math.floor(win.tick / 5) % 2);
            row(3, [0,1,2,3,4,5,6,7,8,9]);
            row(4, wave ? [0,1,2,3,4,5,6,7,8] : [0,1,2,3,4,5,6,7,8,9]);
            if (wave) row(2, [9]);
            row(5, [1,2,3,4,5,6,7,8]);
            // ноги: шаг — пары ног попеременно короче
            if (sleeping) { g.fillRect(1 * p, 6 * p, 8 * p, p / 2); }
            else {
                row(6, [1,3,6,8]);
                row(7, walkFrame ? [3,8] : [1,6]);
                if (!walkFrame || win.mode !== "walk") row(7, [1,3,6,8]);
            }
            // спиннер ✻ при разговоре рисуется текстом
        }
    }
    Text {
        visible: win.mode === "talk"
        anchors.left: body.right
        anchors.leftMargin: 2
        y: body.y - 4
        text: "·✢✳✶✻✽"[win.spin % 6]
        font.pixelSize: 14
        color: win.orange
    }

    MouseArea {
        anchors.fill: body
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) { win.say("пока! (clawd on — вернуть)", 30); quitTimer.start(); return; }
            win.jump(9);
            win.say(win.mode === "sleep" ? "а? я не сплю!" : win.phrases[Math.floor(Math.random() * win.phrases.length)], 60);
        }
    }
    Timer { id: quitTimer; interval: 1500; onTriggered: Qt.quit() }
}
