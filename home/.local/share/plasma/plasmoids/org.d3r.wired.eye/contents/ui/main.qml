import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5
import QtCore

// Глаз на панели. Координаты курсора берёт у wired-feed (/cursor), их туда шлёт KWin-скрипт.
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
    preferredRepresentation: fullRepresentation
    property real lookX: 0     // -1..1
    property real lookY: 0
    property real seenT: 0
    property real lid: 1       // 1 — открыт, 0 — закрыт

    // где мы на экране: панель снизу по центру (на Wayland окно не знает своих координат)
    function center() {
        const w = root.Window.window;
        if (!w) return Qt.point(0, 0);
        const p = root.mapToItem(null, root.width / 2, root.height / 2);
        return Qt.point((Screen.width - w.width) / 2 + p.x, Screen.height - w.height + p.y);
    }

    Timer {
        interval: 80; running: true; repeat: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE || x.status !== 200) return;
                try {
                    const c = JSON.parse(x.responseText);
                    if (c.t === root.seenT) return;
                    root.seenT = c.t;
                    const o = root.center(), dx = c.x - o.x, dy = c.y - o.y, d = Math.hypot(dx, dy) || 1;
                    const k = Math.min(1, d / 250);   // далеко — смотрит до упора, рядом — почти в центр
                    root.lookX = dx / d * k; root.lookY = dy / d * k;
                } catch (e) {}
            };
            x.open("GET", "http://127.0.0.1:47811/cursor"); x.send();
        }
    }

    Behavior on lookX { NumberAnimation { duration: 90 } }
    Behavior on lookY { NumberAnimation { duration: 90 } }

    // моргание
    Timer {
        interval: 3000 + Math.random() * 4000; running: true; repeat: true
        onTriggered: { interval = 3000 + Math.random() * 4000; blink.restart(); }
    }
    SequentialAnimation {
        id: blink
        NumberAnimation { target: root; property: "lid"; to: 0.05; duration: 70 }
        NumberAnimation { target: root; property: "lid"; to: 1; duration: 110 }
    }

    P5.DataSource { id: exec; engine: "executable"; onNewData: (src) => disconnectSource(src) }

    fullRepresentation: Item {
        Layout.preferredWidth: root.height * 1.5
        Layout.minimumWidth: root.height * 1.5

        Canvas {
            id: cv
            anchors.fill: parent
            anchors.margins: 3
            Connections { target: root; function onLookXChanged() { cv.requestPaint(); } function onLookYChanged() { cv.requestPaint(); } function onLidChanged() { cv.requestPaint(); } }
            onPaint: {
                const g = getContext("2d"), W = width, H = height, cx = W / 2, cy = H / 2;
                const rx = W / 2 - 1, ry = (H / 2 - 1) * root.lid;
                g.reset();
                // контур века — две дуги
                g.beginPath();
                g.moveTo(cx - rx, cy);
                g.quadraticCurveTo(cx, cy - ry * 2, cx + rx, cy);
                g.quadraticCurveTo(cx, cy + ry * 2, cx - rx, cy);
                g.closePath();
                g.fillStyle = Qt.rgba(0.02, 0.04, 0.14, 0.9); g.fill();
                g.save(); g.clip();
                // радужка и зрачок
                const r = H * 0.3, px = cx + root.lookX * (rx - r - 1), py = cy + root.lookY * (H / 2 - r) * 0.6;
                g.fillStyle = wc("#3056e0"); g.beginPath(); g.arc(px, py, r, 0, Math.PI * 2); g.fill();
                g.strokeStyle = wc("#8eb4fb"); g.lineWidth = 1; g.beginPath(); g.arc(px, py, r, 0, Math.PI * 2); g.stroke();
                g.fillStyle = wc("#050b24"); g.beginPath(); g.arc(px, py, r * 0.45, 0, Math.PI * 2); g.fill();
                g.fillStyle = wc("#dce6ff"); g.beginPath(); g.arc(px - r * 0.3, py - r * 0.3, r * 0.15, 0, Math.PI * 2); g.fill();
                g.restore();
                g.strokeStyle = wc("#6898f7"); g.lineWidth = 1.5;
                g.beginPath(); g.moveTo(cx - rx, cy); g.quadraticCurveTo(cx, cy - ry * 2, cx + rx, cy);
                g.quadraticCurveTo(cx, cy + ry * 2, cx - rx, cy); g.stroke();
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: exec.connectSource("systemctl --user start wired-navi-toggle.service")
        }
    }
}
