// Wired-скринсейвер: дождь из брайля, силуэт Лэйн, цитаты. Запускает wired-saver (по swayidle после бездействия),
// убирает — любое движение мыши или клавиша (swayidle resume + страховка здесь же).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS

Window {
    id: win
    visible: true
    color: "black"
    flags: Qt.FramelessWindowHint
    width: Screen.width; height: Screen.height

    LS.Window.scope: "wired-saver"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorTop | LS.Window.AnchorBottom | LS.Window.AnchorLeft | LS.Window.AnchorRight
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityExclusive   // нажатие «будит», а не печатает в окно под нами

    readonly property string mono: "FiraCode Nerd Font Mono"
    readonly property string art: "\u2800\u2800\u2800\u2800\u2800\u2880\u28e0\u28e4\u28f6\u28f6\u28ff\u28ff\u28ff\u28f6\u28f6\u28e4\u2840\u2800\u2800\u2800\u2800\n\u2800\u2800\u2800\u2800\u28f4\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28e6\u2840\u2800\u2800\n\u2800\u2800\u2800\u28fc\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28e7\u2800\u2800\n\u2800\u2800\u28a0\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u2844\u2800\n\u2800\u2800\u28b8\u28ff\u28ff\u28ff\u28ff\u28ff\u284f\u28b8\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u28ff\u2847\u2800\n\u2800\u2800\u2818\u28ff\u28ff\u28df\u287f\u28bf\u28f7\u28b8\u281e\u281b\u28bd\u28fe\u28db\u285f\u28ff\u28ff\u28ff\u2801\u2800\n\u2800\u2800\u2800\u283b\u28ff\u285f\u28b6\u287f\u287f\u2800\u2800\u2800\u2800\u2839\u282f\u280f\u28b8\u28ff\u28ff\u2800\u2800\n\u2800\u2800\u2800\u2800\u281b\u28fe\u2840\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u28fc\u28ff\u284f\u2800\u2800\n\u2800\u2800\u2800\u2800\u2800\u28ff\u28ff\u28c4\u2800\u2800\u2808\u280d\u2800\u2800\u2880\u28fc\u28ff\u28ff\u2847\u2800\u2800\n\u2800\u2800\u2800\u2800\u2800\u2808\u2800\u2818\u2889\u2816\u2820\u2824\u2824\u2800\u2808\u284c\u28ff\u284f\u2800\u2800\u2800\n\u2800\u2800\u2800\u2800\u2800\u2880\u2860\u2814\u280a\u2800\u2800\u2800\u2800\u2800\u2800\u2808\u28ff\u2840\u2800\u2800\u2800\n\u2800\u2860\u2802\u2809\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u28ff\u2808\u2801\u2802\u2884\n\u28b0\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2800\u2818\u28c6\u2800\u2800\u2808"
    readonly property var quotes: [
        "No matter where you go, everyone's connected.",
        "Present day. Present time.",
        "Close the world, Open the nExt.",
        "If you're not remembered, then you never existed.",
        "Let's all love Lain.",
        "The Wired might actually be thought of as a highly advanced upper layer of the real world."
    ]
    property int qi: Math.floor(Math.random() * quotes.length)
    property int typed: 0
    property bool armed: false            // первые мгновения игнорируем ввод (курсор стоит на месте)

    Timer { interval: 900; running: true; onTriggered: win.armed = true }
    function wake() { if (armed) Qt.quit(); }

    Item {
        id: scene
        anchors.fill: parent
        opacity: 0
        focus: true
        Keys.onPressed: e => { e.accepted = true; win.wake(); }
        NumberAnimation on opacity { to: 1; duration: 1800; easing.type: Easing.InOutQuad }

        // дождь из брайля — канва сама себя гасит полупрозрачной заливкой, получаются хвосты
        Canvas {
            id: rain
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Cooperative
            readonly property int cell: 24
            property var cols: []
            onWidthChanged: {
                const n = Math.ceil(width / cell), c = [];
                for (let i = 0; i < n; i++) c.push({ y: -Math.random() * height, v: 0.4 + Math.random() * 0.9 });
                cols = c;
            }
            Timer {
                interval: 66; running: true; repeat: true
                onTriggered: {
                    for (const c of rain.cols) { c.y += c.v * rain.cell * 0.5; if (c.y > rain.height + 200 && Math.random() < 0.05) c.y = -Math.random() * 300; }
                    rain.requestPaint();
                }
            }
            onPaint: {
                const g = getContext("2d");
                g.fillStyle = Qt.rgba(0.0, 0.01, 0.06, 0.16);
                g.fillRect(0, 0, width, height);
                g.font = "18px '" + win.mono + "'";
                for (let i = 0; i < cols.length; i++) {
                    const c = cols[i];
                    if (c.y < 0) continue;
                    const ch = String.fromCharCode(0x2801 + Math.floor(Math.random() * 254));
                    g.fillStyle = Math.random() < 0.08 ? "#dce6ff" : Qt.rgba(0.41, 0.6, 0.97, 0.55 * c.v);
                    g.fillText(ch, i * cell, c.y);
                }
            }
        }

        // затемнение под центром, чтобы силуэт читался поверх дождя
        Rectangle {
            anchors.centerIn: parent
            width: 900; height: 900; radius: 450
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(0, 0.01, 0.06, 0.55) }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        Text {
            id: lain
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: glitch.running ? 9 : 0
            y: parent.height * 0.5 - height * 0.62
            text: win.art
            font.family: win.mono; font.pixelSize: 36; lineHeight: 0.92
            color: "#8eb4fb"
            SequentialAnimation on opacity { loops: Animation.Infinite
                NumberAnimation { to: 0.55; duration: 2600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.95; duration: 2600; easing.type: Easing.InOutSine } }
        }
        Timer { id: glitch; interval: 90 }
        Timer { interval: 2500; running: true; repeat: true; onTriggered: if (Math.random() < 0.35) glitch.restart() }

        // цитата печатается по букве
        Text {
            id: quote
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: lain.bottom; anchors.topMargin: 44
            font.family: win.mono; font.pixelSize: 24
            color: "#c5dafd"
            text: win.quotes[win.qi].slice(0, win.typed) + (cursorOn.on ? "█" : " ")
        }
        Timer { id: cursorOn; property bool on: true; interval: 500; running: true; repeat: true; onTriggered: on = !on }
        Timer {
            interval: 70; running: true; repeat: true
            property int hold: 0
            onTriggered: {
                if (win.typed < win.quotes[win.qi].length) { win.typed++; return; }
                if (++hold > 110) { hold = 0; win.typed = 0; win.qi = (win.qi + 1) % win.quotes.length; }
            }
        }

        // PRESENT DAY / PRESENT TIME
        Column {
            x: 48; anchors.bottom: parent.bottom; anchors.bottomMargin: 44; spacing: 4
            Text { id: dayT; font.family: win.mono; font.pixelSize: 16; color: "#5f78b8" }
            Text { id: timeT; font.family: win.mono; font.pixelSize: 26; font.bold: true; color: "#8eb4fb" }
            Timer {
                interval: 1000; running: true; repeat: true; triggeredOnStart: true
                onTriggered: {
                    const d = new Date();
                    dayT.text = "PRESENT DAY   " + Qt.formatDate(d, "dd.MM.yyyy");
                    timeT.text = "PRESENT TIME  " + Qt.formatTime(d, "HH:mm:ss");
                }
            }
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 48; anchors.bottom: parent.bottom; anchors.bottomMargin: 46
            font.family: win.mono; font.pixelSize: 14; color: "#3a4f8c"
            text: "› wired screensaver · move to reconnect_"
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            property point p0: Qt.point(-1, -1)
            onPositionChanged: m => {
                if (p0.x < 0) { p0 = Qt.point(m.x, m.y); return; }
                if (Math.abs(m.x - p0.x) + Math.abs(m.y - p0.y) > 8) win.wake();
            }
            onPressed: win.wake()
            onWheel: win.wake()
        }
    }
}
