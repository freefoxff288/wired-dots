// Шлейф курсора: прозрачный оверлей, сквозь который проходят клики. Координаты — от wired-feed (/cursor).
// При быстром движении за курсором остаётся брайлевский хвост, гаснущий за ~0.35 с.
// qml trail.qml -- --test — тестовый режим: закрывается сам через 20 с.
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    width: Screen.width; height: Screen.height

    LS.Window.scope: "wired-trail"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorTop | LS.Window.AnchorBottom | LS.Window.AnchorLeft | LS.Window.AnchorRight
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityNone

    readonly property int life: 350          // мс жизни точки шлейфа
    property var dots: []                     // {x, y, t, ch}
    property real lastT: 0
    property point last: Qt.point(-1, -1)

    Timer { running: Qt.application.arguments.indexOf("--test") >= 0; interval: 20000; onTriggered: Qt.quit() }

    Timer {
        interval: 33; running: true; repeat: true
        onTriggered: {
            const now = Date.now();
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200) return;
                try {
                    const c = JSON.parse(x.responseText);
                    if (c.t === win.lastT) return;
                    win.lastT = c.t;
                    if (win.last.x >= 0) {
                        const dx = c.x - win.last.x, dy = c.y - win.last.y, d = Math.hypot(dx, dy);
                        if (d > 40) {   // только быстрое движение
                            const n = Math.min(8, Math.floor(d / 18));
                            for (let i = 1; i <= n; i++)
                                win.dots.push({ x: win.last.x + dx * i / n, y: win.last.y + dy * i / n, t: Date.now(),
                                                ch: String.fromCharCode(0x2801 + Math.floor(Math.random() * 254)) });
                        }
                    }
                    win.last = Qt.point(c.x, c.y);
                } catch (e) {}
            };
            x.open("GET", "http://127.0.0.1:47811/cursor"); x.send();
            const before = win.dots.length;
            win.dots = win.dots.filter(p => now - p.t < win.life).slice(-60);
            if (win.dots.length || before) cv.requestPaint();   // в покое не рисуем
        }
    }

    Canvas {
        id: cv
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const g = getContext("2d"), now = Date.now();
            g.clearRect(0, 0, width, height);
            g.font = "16px 'FiraCode Nerd Font Mono'";
            for (const p of win.dots) {
                const a = 1 - (now - p.t) / win.life;
                g.fillStyle = Qt.rgba(0.56, 0.71, 0.98, 0.85 * a);
                g.fillText(p.ch, p.x + 6, p.y + 18);
            }
        }
    }
}
