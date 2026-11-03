import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.ksysguard.sensors as Sensors
import QtCore

// Столбы и провода из Lain. Импульсы бегут чаще, когда по сети идёт трафик.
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

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Sensors.Sensor { id: down; sensorId: "network/all/download"; updateRateLimit: 1000 }
    Sensors.Sensor { id: up;   sensorId: "network/all/upload";   updateRateLimit: 1000 }
    readonly property real traffic: (Number(down.value) || 0) + (Number(up.value) || 0)

    fullRepresentation: Item {
        Layout.preferredWidth: 540
        Layout.preferredHeight: 290
        Layout.minimumWidth: 300
        Layout.minimumHeight: 180

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Qt.alpha(root.cBg, 0.72)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, 0.35)
            clip: true

            Canvas { // неподвижное: столбы и провода, перерисовка только при смене размера
                anchors.fill: parent
                anchors.margins: 1
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: cv.paintStatic(getContext("2d"))
            }

            Canvas {
                id: cv
                anchors.fill: parent
                anchors.margins: 1
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Cooperative
                property var pulses: []
                property real spark: 0      // яркость вспышки на изоляторе
                property var sparkAt: null
                property int glitch: 0      // кадры глитча
                property real hum: 0        // мерцание надписи ブーン

                // провод = три провисающих пролёта: край → столб 1 → столб 2 → край
                function poles() { return [width * 0.24, width * 0.74]; }
                function wireY(i) { return height * 0.22 + i * 11 + (i > 1 ? 9 : 0); }
                function seg(i, k) {
                    const p = poles(), y = wireY(i), sag = [height * 0.10, height * 0.22, height * 0.12][k] + i * 2;
                    const xs = [[-10, p[0]], [p[0], p[1]], [p[1], width + 10]][k];
                    return { x0: xs[0], y0: k === 0 ? y + height * 0.06 : y, x1: xs[1], y1: k === 2 ? y + height * 0.04 : y,
                             cx: (xs[0] + xs[1]) / 2, cy: y + sag };
                }
                function at(i, t) {
                    const k = Math.min(2, Math.floor(t * 3)), u = t * 3 - k, s = seg(i, k), v = 1 - u;
                    return { x: v * v * s.x0 + 2 * v * u * s.cx + u * u * s.x1, y: v * v * s.y0 + 2 * v * u * s.cy + u * u * s.y1 };
                }

                Timer {
                    interval: 50; running: true; repeat: true
                    onTriggered: {
                        const c = cv;
                        // частота импульсов: фон + логарифм трафика
                        const chance = 0.025 + Math.min(0.35, Math.log10(1 + root.traffic) / 22);
                        if (Math.random() < chance && c.pulses.length < 40)
                            c.pulses.push({ w: Math.floor(Math.random() * 5), t: 0, v: 0.004 + Math.random() * 0.006,
                                            dir: Math.random() < 0.5 ? 1 : -1 });
                        for (const p of c.pulses) p.t += p.v * 1.25;
                        c.pulses = c.pulses.filter(p => p.t < 1);
                        if (Math.random() < 0.004) { c.spark = 1; c.sparkAt = Math.floor(Math.random() * 2); }
                        c.spark *= 0.82;
                        if (Math.random() < 0.003) c.glitch = 3 + Math.floor(Math.random() * 4);
                        else if (c.glitch > 0) c.glitch--;
                        c.hum = 0.25 + 0.2 * Math.sin(Date.now() / 900) + (Math.random() < 0.05 ? 0.3 : 0);
                        c.requestPaint();
                    }
                }

                function paintStatic(g) {
                    const W = width, H = height, p = poles();
                    g.reset();
                    // столбы с перекладинами и изоляторами
                    g.strokeStyle = wc("#1b2a66"); g.fillStyle = wc("#1b2a66");
                    for (let j = 0; j < 2; j++) {
                        const x = p[j], top = H * 0.12;
                        g.fillRect(x - 3, top, 6, H - top);
                        g.fillRect(x - 34, wireY(0) - 4, 68, 4);
                        g.fillRect(x - 26, wireY(2) - 4, 52, 4);
                        g.fillRect(x - 14, top + H * 0.42, 28, 3);
                        g.fillRect(x + 6, top + H * 0.36, 18, 22);           // трансформатор
                    }
                    // провода
                    g.lineWidth = 1.3;
                    for (let i = 0; i < 5; i++) {
                        g.strokeStyle = Qt.rgba(0.25, 0.36, 0.75, 0.55 - i * 0.05);
                        g.beginPath();
                        for (let k = 0; k < 3; k++) {
                            const s = seg(i, k);
                            g.moveTo(s.x0, s.y0); g.quadraticCurveTo(s.cx, s.cy, s.x1, s.y1);
                        }
                        g.stroke();
                    }
                }

                onPaint: {
                    const g = getContext("2d"), W = width, H = height, p = poles();
                    g.reset();
                    // импульсы со шлейфом
                    for (const q of pulses) {
                        for (let tr = 0; tr < 4; tr++) {
                            const t = q.dir > 0 ? q.t - tr * 0.01 : 1 - q.t + tr * 0.01;
                            if (t < 0 || t > 1) continue;
                            const pt = at(q.w, t), a = (1 - tr / 4) * Math.min(1, (1 - q.t) * 4);
                            g.fillStyle = Qt.rgba(0.56, 0.71, 0.98, a * 0.9);
                            g.beginPath(); g.arc(pt.x, pt.y, tr === 0 ? 2.4 : 1.6, 0, Math.PI * 2); g.fill();
                        }
                        const h = at(q.w, q.dir > 0 ? q.t : 1 - q.t);
                        g.fillStyle = Qt.rgba(0.6, 0.75, 1, 0.18); g.beginPath(); g.arc(h.x, h.y, 7, 0, Math.PI * 2); g.fill();
                    }
                    // искра на изоляторе
                    if (spark > 0.05 && sparkAt !== null) {
                        const x = p[sparkAt] - 30 + Math.random() * 60, y = wireY(0) - 2;
                        const gr = g.createRadialGradient(x, y, 0, x, y, 40 * spark);
                        gr.addColorStop(0, Qt.rgba(0.95, 0.97, 1, spark)); gr.addColorStop(1, Qt.rgba(0.4, 0.6, 1, 0));
                        g.fillStyle = gr; g.beginPath(); g.arc(x, y, 40 * spark, 0, Math.PI * 2); g.fill();
                    }
                    // глитч: горизонтальные полосы сдвига
                    if (glitch > 0) {
                        for (let k = 0; k < 4; k++) {
                            const y = Math.random() * H, h = 2 + Math.random() * 8;
                            g.fillStyle = Qt.rgba(0.4, 0.6, 0.97, 0.08 + Math.random() * 0.15);
                            g.fillRect(Math.random() * 30 - 15, y, W, h);
                        }
                    }
                    // гул проводов
                    g.font = "18px '" + root.mono + "'";
                    g.fillStyle = Qt.rgba(0.37, 0.47, 0.72, hum);
                    g.fillText("ブーン", p[1] - 100, H * 0.62);
                    g.font = "12px '" + root.mono + "'";
                    g.fillStyle = Qt.rgba(0.37, 0.47, 0.72, 0.8);
                    g.fillText("› wires · " + (root.traffic / 1024).toFixed(1) + " KiB/s", 14, H - 14);
                }
            }
        }
    }
}
