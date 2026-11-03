import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import QtCore

// Домашняя сеть как созвездие: узлы Syncthing и пакеты между ними. Данные — от службы wired-feed (127.0.0.1:47811/net).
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
    property var net: ({ nodes: {}, links: [] })
    property bool online: false

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                root.online = x.status === 200;
                if (root.online) try { root.net = JSON.parse(x.responseText); } catch (e) {}
            };
            x.open("GET", "http://127.0.0.1:47811/net"); x.send();
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: 460
        Layout.preferredHeight: 310
        Layout.minimumWidth: 300
        Layout.minimumHeight: 220

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Qt.alpha(root.cBg, 0.72)
            border.width: 1
            border.color: Qt.alpha(root.cAccent, 0.35)
            clip: true

            Canvas { // неподвижное: звёзды и кольца радара
                id: still
                anchors.fill: parent
                anchors.margins: 1
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Connections { target: cv; function onStarsChanged() { still.requestPaint(); } }
                onPaint: {
                    const g = getContext("2d"), W = width, H = height;
                    g.reset();
                    for (const s of cv.stars) { g.fillStyle = Qt.rgba(0.55, 0.65, 0.95, 0.1 + 0.2 * s.p / 6.28); g.fillRect(s.x * W, s.y * H, 1.5, 1.5); }
                    g.strokeStyle = Qt.rgba(0.4, 0.6, 0.97, 0.10); g.lineWidth = 1;
                    for (let r = 40; r < W; r += 46) { g.beginPath(); g.arc(W * 0.5, H * 0.36, r, 0, Math.PI * 2); g.stroke(); }
                }
            }

            Canvas {
                id: cv
                anchors.fill: parent
                anchors.margins: 1
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Cooperative
                property var packets: []
                property var stars: []
                property real tick: 0

                // ПК слева, приставка сверху по центру, телефон справа, прочие — по нижнему краю
                function layout() {
                    const pos = {}, ids = Object.keys(root.net.nodes || {});
                    let extra = 0;
                    for (const id of ids) {
                        const n = root.net.nodes[id], nm = (n.name || "").toLowerCase();
                        if (n.self === "box") pos[id] = { x: width * 0.5, y: height * 0.36, label: "tv-box", role: "hub" };
                        else if (n.self === "pc") pos[id] = { x: width * 0.17, y: height * 0.66, label: n.name, role: "this node" };
                        else if (nm.indexOf("phone") >= 0 || nm.indexOf("sm-") >= 0)
                            pos[id] = { x: width * 0.83, y: height * 0.66, label: n.name, role: "mobile" };
                        else pos[id] = { x: width * (0.35 + 0.15 * extra++), y: height * 0.82, label: n.name, role: "node" };
                        pos[id].up = n.up;
                    }
                    return pos;
                }

                Component.onCompleted: {
                    const s = [];
                    for (let i = 0; i < 70; i++) s.push({ x: Math.random(), y: Math.random(), p: Math.random() * 6.28 });
                    stars = s;
                }

                Timer {
                    interval: 50; running: true; repeat: true
                    onTriggered: {
                        const c = cv;
                        c.tick += 0.05;
                        for (const l of root.net.links || []) {
                            if (!l.up) continue;
                            // при передаче — поток пакетов, без неё — редкое «сердцебиение»
                            const active = l.rate > 3000;
                            const chance = active ? Math.min(0.6, 0.08 + Math.log10(l.rate) / 15) : 0.012;
                            if (Math.random() < chance)
                                c.packets.push({ a: Math.random() < 0.5 ? l.a : l.b, l: l, t: 0, v: active ? 0.02 + Math.random() * 0.02 : 0.012 });
                        }
                        for (const p of c.packets) p.t += p.v * 1.25;
                        c.packets = c.packets.filter(p => p.t < 1).slice(-80);
                        c.requestPaint();
                    }
                }

                onPaint: {
                    const g = getContext("2d"), W = width, H = height, pos = layout();
                    g.reset();
                    // радар вокруг хаба
                    const hub = Object.values(pos).find(n => n.role === "hub");
                    if (hub) {
                        // луч радара с затухающим хвостом
                        g.lineWidth = 1.2;
                        for (let k = 0; k < 6; k++) {
                            const a = tick * 0.9 - k * 0.06;
                            g.strokeStyle = Qt.rgba(0.4, 0.6, 0.97, 0.22 * (1 - k / 6));
                            g.beginPath(); g.moveTo(hub.x, hub.y); g.lineTo(hub.x + Math.cos(a) * W, hub.y + Math.sin(a) * W); g.stroke();
                        }
                    }
                    // связи
                    for (const l of root.net.links || []) {
                        const A = pos[l.a], B = pos[l.b];
                        if (!A || !B) continue;
                        g.lineWidth = l.up ? 1.4 : 1;
                        g.strokeStyle = l.up ? Qt.rgba(0.4, 0.6, 0.97, 0.55) : Qt.rgba(0.37, 0.47, 0.72, 0.25);
                        g.beginPath(); g.moveTo(A.x, A.y); g.lineTo(B.x, B.y); g.stroke();
                    }
                    // пакеты
                    for (const p of packets) {
                        const s = pos[p.a], e = pos[p.a === p.l.a ? p.l.b : p.l.a];
                        if (!s || !e) continue;
                        const x = s.x + (e.x - s.x) * p.t, y = s.y + (e.y - s.y) * p.t;
                        g.fillStyle = Qt.rgba(0.6, 0.75, 1, 0.2); g.beginPath(); g.arc(x, y, 6, 0, Math.PI * 2); g.fill();
                        g.fillStyle = Qt.rgba(0.85, 0.92, 1, 0.95); g.beginPath(); g.arc(x, y, 2.2, 0, Math.PI * 2); g.fill();
                    }
                    // узлы
                    g.textAlign = "center";
                    for (const id in pos) {
                        const n = pos[id], pulse = 0.5 + 0.5 * Math.sin(tick * 2 + n.x);
                        const r = n.role === "hub" ? 9 : 7;
                        if (n.up) {
                            g.strokeStyle = Qt.rgba(0.56, 0.71, 0.98, 0.35 * (1 - pulse));
                            g.beginPath(); g.arc(n.x, n.y, r + 4 + pulse * 10, 0, Math.PI * 2); g.stroke();
                        }
                        g.fillStyle = n.up ? wc("#8eb4fb") : wc("#2a3870");
                        g.beginPath(); g.arc(n.x, n.y, r, 0, Math.PI * 2); g.fill();
                        g.fillStyle = root.cBg; g.beginPath(); g.arc(n.x, n.y, r - 3.5, 0, Math.PI * 2); g.fill();
                        g.font = "bold 13px '" + root.mono + "'";
                        g.fillStyle = n.up ? wc("#c5dafd") : wc("#5f78b8");
                        g.fillText(n.label, n.x, n.y + r + 18);
                        g.font = "11px '" + root.mono + "'";
                        g.fillStyle = wc("#5f78b8");
                        g.fillText(n.up ? n.role : "offline", n.x, n.y + r + 32);
                    }
                    // подписи
                    g.textAlign = "left";
                    g.font = "bold 13px '" + root.mono + "'"; g.fillStyle = wc("#6898f7");
                    g.fillText("WIRED", 14, 22);
                    g.font = "13px '" + root.mono + "'"; g.fillStyle = wc("#5f78b8");
                    g.fillText("· local layer", 64, 22);
                    const nodes = Object.keys(pos).length, links = (root.net.links || []).filter(l => l.up).length;
                    const rate = (root.net.links || []).reduce((s, l) => s + (l.rate || 0), 0);
                    g.font = "12px '" + root.mono + "'";
                    g.fillText(root.online ? "› " + nodes + " nodes · " + links + " links · " + (rate / 1024).toFixed(1) + " KiB/s"
                                           : "› wired-feed offline_", 14, H - 14);
                }
            }
        }
    }
}
