// D3R Net — Wi-Fi, VPN и Bluetooth во всплывающем окне (как Mixer). NetworkManager через nmcli, Bluetooth через bluetoothctl.
// Клавиши: Esc или клик мимо — закрыть, R — обновить. Клик по сети — подключить/отключить, по устройству — так же.
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS
import "../d3r-ui"

Window {
    id: win
    signal done()   // shell.qml убирает окно
    width: 560; height: col.implicitHeight + 36
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint

    LS.Window.scope: "d3r-net"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorBottom
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityOnDemand
    LS.Window.margins: ({ bottom: 60 })

    onActiveChanged: if (!active && shown) win.done()
    property bool shown: false
    Timer { interval: 400; running: true; onTriggered: win.shown = true }

    // ── состояние ──
    property var devs: []        // [{dev, type, state, con}]
    property bool wifiOn: false
    property var nets: []        // [{use, ssid, signal, sec}]
    property var saved: []       // имена сохранённых Wi-Fi
    property var vpns: []        // [{name, active}]
    property bool btOn: false
    property var bts: []         // [{mac, paired, conn, name}]
    property string msg: ""
    property string busy: ""     // что сейчас подключается
    property string askSsid: ""  // сеть, для которой спрашиваем пароль
    readonly property string wifiDev: (devs.find(d => d.type === "wifi") || {}).dev || ""

    function terse(l) {   // поля nmcli -t: «:» — разделитель, «\:» — двоеточие внутри поля
        const f = [""];
        for (let i = 0; i < l.length; i++) {
            if (l[i] === "\\" && i + 1 < l.length) f[f.length - 1] += l[++i];
            else if (l[i] === ":") f.push("");
            else f[f.length - 1] += l[i];
        }
        return f;
    }
    function parse(o) {
        const s = {};
        let cur = "";
        for (const l of o.split("\n")) { if (l.startsWith("#")) { cur = l.slice(1); s[cur] = []; } else if (cur && l.trim()) s[cur].push(l); }
        devs = (s.dev || []).map(l => { const f = terse(l); return { dev: f[0], type: f[1], state: f[2], con: f[3] }; })
                            .filter(d => d.type === "wifi" || d.type === "ethernet");
        wifiOn = (s.radio || [])[0] === "enabled";
        const seen = {};
        nets = (s.wifi || []).map(l => { const f = terse(l); return { use: f[0] === "*", ssid: f[1], signal: +f[2], sec: f[3] && f[3] !== "--" ? f[3] : "" }; })
                             .filter(n => n.ssid && !seen[n.ssid] && (seen[n.ssid] = true));
        const cons = (s.con || []).map(terse);
        saved = cons.filter(f => f[1] === "802-11-wireless").map(f => f[0]);
        vpns = cons.filter(f => f[1] === "vpn" || f[1] === "wireguard").map(f => ({ name: f[0], active: f[2] === "yes" }));
        btOn = (s.bt || [])[0] === "on";
        bts = (s.btdev || []).map(l => { const f = l.split("|"); return { mac: f[0], paired: f[1] === "1", conn: f[2] === "1", name: f.slice(3).join("|") }; });
    }
    function refresh() {
        Theme.out("export LC_ALL=C; echo '#dev'; nmcli -t -f DEVICE,TYPE,STATE,CONNECTION dev; echo '#radio'; nmcli -t -f WIFI radio;" +
                  " echo '#wifi'; nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list; echo '#con'; nmcli -t -f NAME,TYPE,ACTIVE con show;" +
                  " echo '#bt'; bluetoothctl show | grep -q 'Powered: yes' && echo on;" +
                  " echo '#btdev'; bluetoothctl devices | while read -r _ mac name; do i=$(bluetoothctl info \"$mac\");" +
                  " echo \"$mac|$(echo \"$i\" | grep -q 'Paired: yes' && echo 1)|$(echo \"$i\" | grep -q 'Connected: yes' && echo 1)|$name\"; done", parse);
    }
    function act(cmd, what) {   // команда, потом обновить; ошибку показать внизу
        busy = what; msg = what + "…";
        Theme.out("LC_ALL=C " + cmd, o => {
            const err = o.split("\n").find(l => /error|failed|not available|ошибка/i.test(l));
            win.msg = err ? "⚠ " + err.replace(/^Error:\s*/i, "").trim() : what + " ✓";
            win.busy = ""; win.refresh();
        });
    }
    function wifi(n) {
        const q = Theme.quote;
        if (n.use) act("nmcli dev disconnect " + q(wifiDev), "отключение " + n.ssid);
        else if (saved.indexOf(n.ssid) >= 0) act("nmcli con up id " + q(n.ssid), n.ssid);
        else if (n.sec) { askSsid = n.ssid; pass.text = ""; pass.input.forceActiveFocus(); }
        else act("nmcli dev wifi connect " + q(n.ssid), n.ssid);
    }
    function sendPass() {
        if (!pass.text) return;
        // shortcut: пароль виден в списке процессов, пока nmcli подключается; если важно — nmcli --ask через терминал
        act("nmcli dev wifi connect " + Theme.quote(askSsid) + " password " + Theme.quote(pass.text), askSsid);
        askSsid = ""; panel.forceActiveFocus();
    }
    function bt(d) {
        const m = Theme.quote(d.mac);
        if (d.conn) act("bluetoothctl disconnect " + m, "отключение " + d.name);
        else if (d.paired) act("bluetoothctl connect " + m, d.name);
        else act("bluetoothctl pair " + m + " && bluetoothctl trust " + m + " && bluetoothctl connect " + m, "сопряжение " + d.name);
    }
    Component.onCompleted: { refresh(); Theme.exec("nmcli dev wifi rescan 2>/dev/null", refresh); }
    Timer { interval: 4000; running: true; repeat: true; onTriggered: if (!win.busy) win.refresh() }

    component Title: Text { font.family: Theme.mono; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim }
    component Line: Rectangle {   // строка списка: значок · имя · справа подпись
        id: ln
        property string glyph; property string label; property string side; property bool on; property bool dimmed
        signal hit()
        width: parent.width; height: 30; radius: 6
        color: on ? Qt.alpha(Theme.sel, 0.35) : lm.containsMouse ? Theme.btn : "transparent"
        border.width: on ? 1 : 0; border.color: Qt.alpha(Theme.acc, 0.6)
        Label { x: 10; width: 22; anchors.verticalCenter: parent.verticalCenter; text: ln.glyph; color: ln.on ? Theme.light : Theme.dim }
        Label { x: 36; width: parent.width - 150; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                text: ln.label; color: ln.on ? Theme.text : ln.dimmed ? Theme.faint : Theme.dim }
        Label { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 11; text: ln.side; color: ln.on ? Theme.light : Theme.faint }
        MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ln.hit() }
    }

    Item {
        id: panel
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { if (win.askSsid) win.askSsid = ""; else win.done(); }
            else if (e.key === Qt.Key_R) win.refresh();
            else return;
            e.accepted = true;
        }
        opacity: 0; transform: Scale { id: sc; origin.y: panel.height / 2; yScale: 0.02 }
        Component.onCompleted: { openAnim.start(); forceActiveFocus(); }
        ParallelAnimation {
            id: openAnim
            NumberAnimation { target: panel; property: "opacity"; to: 1; duration: 120 }
            NumberAnimation { target: sc; property: "yScale"; to: 1; duration: 220; easing.type: Easing.OutBack }
        }

        Rectangle {
            anchors.fill: parent; radius: 12
            color: Qt.alpha(Theme.bg, 0.94)
            border.width: 1; border.color: Qt.alpha(Theme.acc, 0.5)

            Column {
                id: col
                x: 18; y: 16; width: parent.width - 36; spacing: 6
                Text { font.family: Theme.mono; font.pixelSize: 15; color: Theme.text; text: "// NETWORK PROTOCOL" }

                // проводные
                Repeater {
                    model: win.devs.filter(d => d.type === "ethernet")
                    Line { required property var modelData; glyph: "󰈀"; on: modelData.state === "connected"
                           label: modelData.dev + (modelData.con ? " · " + modelData.con : ""); side: modelData.state }
                }

                // Wi-Fi
                Item {
                    width: parent.width; height: 24; visible: win.wifiDev !== ""
                    Title { anchors.verticalCenter: parent.verticalCenter; text: "WI-FI" }
                    Toggle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: win.wifiOn
                             onToggled: v => win.act("nmcli radio wifi " + (v ? "on" : "off"), v ? "wi-fi вкл" : "wi-fi выкл") }
                }
                ListView {
                    width: parent.width; height: Math.min(count, 7) * 32; clip: true; spacing: 2
                    visible: win.wifiOn; boundsBehavior: Flickable.StopAtBounds
                    model: win.nets
                    delegate: Line {
                        required property var modelData
                        width: ListView.view.width
                        glyph: modelData.signal > 66 ? "󰤨" : modelData.signal > 33 ? "󰤥" : "󰤟"
                        label: modelData.ssid + (win.busy === modelData.ssid ? "  …" : "")
                        side: (modelData.sec ? " " : "") + modelData.signal + "%" + (win.saved.indexOf(modelData.ssid) >= 0 ? " · сохранена" : "")
                        on: modelData.use
                        onHit: win.wifi(modelData)
                    }
                }
                Row {   // пароль для новой сети
                    visible: win.askSsid !== ""; spacing: 8; width: parent.width
                    Field { id: pass; width: parent.width - 100; password: true; hint: "пароль для " + win.askSsid
                            onAccepted: win.sendPass(); onEscaped: { win.askSsid = ""; panel.forceActiveFocus(); } }
                    Btn { label: "войти"; accent: true; onClicked: win.sendPass() }
                }
                Text { visible: win.wifiOn && win.nets.length === 0; font.family: Theme.mono; font.pixelSize: 12; color: Theme.faint; text: "  сетей не видно_" }

                // VPN
                Title { visible: win.vpns.length > 0; text: "VPN"; topPadding: 6 }
                Repeater {
                    model: win.vpns
                    Line { required property var modelData; glyph: ""; label: modelData.name; on: modelData.active; side: modelData.active ? "вкл" : ""
                           onHit: win.act("nmcli con " + (modelData.active ? "down" : "up") + " id " + Theme.quote(modelData.name), modelData.name) }
                }

                // Bluetooth
                Item {
                    width: parent.width; height: 30
                    Title { anchors.verticalCenter: parent.verticalCenter; text: "BLUETOOTH" }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        Btn { visible: win.btOn; implicitHeight: 24; label: win.busy === "поиск" ? "поиск…" : "поиск"
                              onClicked: win.act("bluetoothctl --timeout 10 scan on >/dev/null", "поиск") }
                        Toggle { anchors.verticalCenter: parent.verticalCenter; checked: win.btOn
                                 onToggled: v => win.act("bluetoothctl power " + (v ? "on" : "off"), v ? "bluetooth вкл" : "bluetooth выкл") }
                    }
                }
                ListView {
                    width: parent.width; height: Math.min(count, 6) * 32; clip: true; spacing: 2
                    visible: win.btOn; boundsBehavior: Flickable.StopAtBounds
                    model: win.bts.slice().sort((a, b) => (b.conn - a.conn) || (b.paired - a.paired))
                    delegate: Line {
                        required property var modelData
                        width: ListView.view.width
                        glyph: modelData.conn ? "󰂱" : "󰂯"; label: modelData.name; on: modelData.conn; dimmed: !modelData.paired
                        side: modelData.conn ? "подключено" : modelData.paired ? "сопряжено" : "новое"
                        onHit: win.bt(modelData)
                    }
                }

                Text { topPadding: 4; width: parent.width; elide: Text.ElideRight; font.family: Theme.mono; font.pixelSize: 11
                       color: win.msg.startsWith("⚠") ? Theme.red : Theme.light; text: win.msg; visible: text !== "" }
                Text { font.family: Theme.mono; font.pixelSize: 11; color: Theme.faint; text: "› клик — подключить/отключить   r обновить   esc закрыть" }
            }
        }
    }
}
