import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import QtCore

// Осциллограф: волна звука, который сейчас играет (служба wired-feed, 127.0.0.1:47811/scope).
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
    property var wave: []
    property var trail: []      // прошлые кадры — «послесвечение люминофора»
    property real rms: 0
    property bool online: false
    property bool busy: false

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Timer {
        interval: 40; running: true; repeat: true
        onTriggered: {
            if (root.busy) return;   // не копим запросы, если служба тормозит
            root.busy = true;
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                root.busy = false;
                root.online = x.status === 200;
                if (!root.online) return;
                try {
                    const d = JSON.parse(x.responseText);
                    root.trail = [root.wave];
                    root.wave = d.w; root.rms = d.rms;
                } catch (e) {}
            };
            x.open("GET", "http://127.0.0.1:47811/scope"); x.send();
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: 580
        Layout.preferredHeight: 210
        Layout.minimumWidth: 300
        Layout.minimumHeight: 120

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Qt.alpha(root.cBg, 0.72)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, 0.35)
            clip: true

            Canvas { // неподвижное: сетка 10×4 с рисками
                anchors.fill: parent
                anchors.margins: 1
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d"), W = width, H = height, top = 34, h = H - top - 26;
                    g.reset();
                    g.strokeStyle = Qt.rgba(0.4, 0.6, 0.97, 0.10); g.lineWidth = 1;
                    for (let i = 0; i <= 10; i++) { const x = 14 + (W - 28) * i / 10; g.beginPath(); g.moveTo(x, top); g.lineTo(x, top + h); g.stroke(); }
                    for (let j = 0; j <= 4; j++) { const y = top + h * j / 4; g.beginPath(); g.moveTo(14, y); g.lineTo(W - 14, y); g.stroke(); }
                    g.strokeStyle = Qt.rgba(0.4, 0.6, 0.97, 0.22);
                    for (let i = 0; i <= 50; i++) { const x = 14 + (W - 28) * i / 50; g.beginPath(); g.moveTo(x, top + h / 2 - 3); g.lineTo(x, top + h / 2 + 3); g.stroke(); }
                }
            }

            Canvas {
                id: cv
                anchors.fill: parent
                anchors.margins: 1
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Cooperative
                Connections { target: root; function onWaveChanged() { cv.requestPaint(); } }
                Timer { interval: 100; running: !root.online; repeat: true; onTriggered: cv.requestPaint() }

                function line(g, w, alpha, width, gain) {
                    const H = height, top = 34, h = H - top - 26, mid = top + h / 2, n = w.length;
                    g.lineWidth = width;
                    g.strokeStyle = Qt.rgba(0.56, 0.71, 0.98, alpha);
                    g.beginPath();
                    for (let i = 0; i < n; i++) {
                        const noise = (Math.random() - 0.5) * 0.012;   // лёгкий шум даже в тишине
                        const v = Math.max(-1, Math.min(1, w[i] * gain + noise));
                        const x = 14 + (width_ - 28) * i / (n - 1), y = mid - v * h / 2;
                        i ? g.lineTo(x, y) : g.moveTo(x, y);
                    }
                    g.stroke();
                }
                property real width_: width

                onPaint: {
                    const g = getContext("2d"), W = width, H = height, top = 34, h = H - top - 26;
                    g.reset();

                    const w = root.wave.length ? root.wave : new Array(64).fill(0);
                    const gain = 2.2;
                    root.trail.forEach((t, k) => { if (t && t.length) line(g, t, 0.10 - k * 0.03, 1.2, gain); });
                    line(g, w, 0.2, 5, gain);      // свечение
                    line(g, w, 0.95, 1.4, gain);   // сам луч

                    g.font = "bold 12px '" + root.mono + "'"; g.fillStyle = wc("#6898f7");
                    g.fillText("CH1", 14, 22);
                    g.font = "12px '" + root.mono + "'"; g.fillStyle = wc("#5f78b8");
                    g.fillText("· audio monitor · 22.05 kHz", 46, 22);
                    const db = root.rms > 0 ? 20 * Math.log10(root.rms) : -99;
                    const lvl = root.online ? (db < -60 ? "-∞ dB  no signal_" : db.toFixed(1) + " dB") : "wired-feed offline_";
                    g.textAlign = "right";
                    g.fillStyle = db > -6 ? wc("#e8607e") : wc("#5f78b8");
                    g.fillText(lvl, W - 14, 22);
                    g.textAlign = "left"; g.fillStyle = wc("#3a4f8c");
                    g.fillText("› signal of the wired", 14, H - 8);
                }
            }
        }
    }
}
