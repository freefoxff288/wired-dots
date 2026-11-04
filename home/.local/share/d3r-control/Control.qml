// D3R Control — настройки рабочего стола D3R в одном месте: тема и обои, фоновые службы (автозапуск),
// хоткеи, сведения о системе. Тема переключается через d3r-theme (дальше всё делает служба d3r-theme.path).
import QtQuick
import "../d3r-ui"
import "../d3r-themes/themes.js" as Themes

AppWindow {
    id: win
    name: "control"
    width: 980; height: 660
    property string page: "theme"
    onAct: a => page = a

    // ── службы D3R: [юнит, описание] ──
    readonly property var units: [
        ["d3r-shell.service", "navi, mixer, player, net — всплывающие окна"],
        ["d3r-feed.service", "данные для виджетов: курсор, звук, волна"],
        ["d3r-events.service", "звуки событий"],
        ["d3r-screensaver.service", "заставка"],
        ["d3r-shutdown.service", "эффект выключения ЭЛТ"],
        ["d3r-term-drop.service", "выпадающий терминал (F12)"],
        ["d3r-trail.service", "шлейф курсора"],
        ["d3r-theme.path", "смена темы на всём столе"]]
    property var state_: ({})     // юнит → {active, enabled}
    function refresh() {
        Theme.out("for u in " + units.map(u => u[0]).join(" ") + "; do echo \"$u $(systemctl --user is-active $u) $(systemctl --user is-enabled $u)\"; done", o => {
            const m = {};
            for (const l of o.split("\n")) { const f = l.trim().split(/\s+/); if (f.length >= 3) m[f[0]] = { active: f[1] === "active", enabled: f[2] === "enabled" }; }
            win.state_ = m;
        });
    }
    function unit(u, cmd) { Theme.exec("systemctl --user " + cmd + " " + u, refresh); }

    // ── хоткеи: KWin-скрипт d3rplayer и ярлыки .desktop ──
    property var keys: []
    function loadKeys() {
        Theme.read(Theme.home + "/.config/kglobalshortcutsrc", s => {
            const k = [];
            let sect = "";
            for (const l of s.split("\n")) {
                const h = l.match(/^\[(.*)\]$/);
                if (h) { sect = h[1]; continue; }
                let m = l.match(/^(D3R\w+)=([^,]*),[^,]*,(.*)$/);
                if (m) { k.push([m[2].replace(/\\t/g, " · "), m[3].replace(/\\+,/g, ",")]); continue; }
                m = sect.match(/^services\]\[(d3r-[\w-]+)\.desktop$/);
                if (m && (l.match(/^_launch=(.*)$/) || [])[1] && !/^none$/.test(l.slice(8))) k.push([l.slice(8).replace(/\\t/g, " · "), "запуск " + m[1]]);
            }
            win.keys = k;
        });
    }
    property string sys: ""
    function loadSys() {
        Theme.out("echo \"$(hostname) · $(uname -r)\"; uptime -p; free -h | awk '/^Mem/{print \"память \" $3 \" / \" $2}'; df -h / | awk 'NR==2{print \"диск / \" $3 \" / \" $2}';" +
                  " echo \"тема $(cat ~/.config/d3r-theme)\"", o => win.sys = o.trim());
    }
    Component.onCompleted: { refresh(); loadKeys(); loadSys(); }
    Timer { interval: 3000; running: win.active; repeat: true; onTriggered: win.refresh() }

    // ── меню разделов ──
    Column {
        id: nav
        x: 12; y: 14; width: 190; spacing: 3
        Repeater {
            model: [["theme", "", "тема"], ["services", "", "службы"], ["keys", "", "хоткеи"], ["system", "", "система"]]
            Rectangle {
                required property var modelData
                readonly property bool on: win.page === modelData[0]
                width: nav.width; height: 34; radius: 7
                color: on ? Qt.alpha(Theme.sel, 0.4) : nm.containsMouse ? Qt.alpha(Theme.head, 0.9) : "transparent"
                border.width: on ? 1 : 0; border.color: Qt.alpha(Theme.acc, 0.4)
                Label { x: 12; width: 22; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[1]; color: parent.on ? Theme.light : Theme.dim }
                Label { x: 40; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[2]; color: parent.on ? Theme.text : Theme.dim }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: win.page = parent.modelData[0] }
            }
        }
    }
    Label { x: 14; y: win.area.height - 30; font.pixelSize: 11; color: Theme.faint; text: "present day, present time." }

    Item {
        id: pageBox
        x: 220; y: 14; width: win.area.width - x - 16; height: win.area.height - 28

        // ── тема ──
        Flickable {
            visible: win.page === "theme"; anchors.fill: parent; contentHeight: grid.height; clip: true
            Flow {
                id: grid
                width: parent.width; spacing: 14
                Repeater {
                    model: Themes.list
                    Rectangle {
                        required property var modelData
                        readonly property bool on: Theme.id_ === modelData.id
                        width: (grid.width - 28) / 3; height: width * 0.62 + 50; radius: 10
                        color: modelData.bg; border.width: on ? 2 : 1; border.color: on ? modelData.acc : Qt.alpha(modelData.acc, tm.containsMouse ? 0.7 : 0.3)
                        clip: true
                        Image { x: 6; y: 6; width: parent.width - 12; height: parent.height - 50; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                sourceSize.width: 480; source: "file://" + Theme.home + "/.local/share/d3r-themes/wallpapers/" + parent.modelData.wall }
                        Text { x: 12; y: parent.height - 36; font.family: Theme.mono; font.pixelSize: 14; font.bold: true; color: parent.modelData.acc
                               text: parent.modelData.name + (parent.on ? "  ●" : "") }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 12; y: parent.height - 32; spacing: 3
                            Repeater { model: ["panel", "btn", "sel", "acc", "light", "text"]
                                Rectangle { required property string modelData; width: 12; height: 12; radius: 3; color: parent.parent.modelData[modelData] } }
                        }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Theme.exec("d3r-theme " + parent.modelData.id) }
                    }
                }
            }
        }

        // ── службы ──
        Column {
            visible: win.page === "services"; width: parent.width; spacing: 6
            Label { text: "фоновые службы D3R · переключатель — автозапуск, кнопка — запустить/остановить сейчас"; color: Theme.dim; font.pixelSize: 12; height: 26 }
            Repeater {
                model: win.units
                Rectangle {
                    required property var modelData
                    readonly property var st: win.state_[modelData[0]] || { active: false, enabled: false }
                    width: parent.width; height: 48; radius: 8
                    color: Qt.alpha(Theme.panel, 0.7); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
                    Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: parent.st.active ? Theme.green : Theme.faint }
                    Column {
                        x: 34; anchors.verticalCenter: parent.verticalCenter
                        Label { text: parent.parent.modelData[0].replace(/\.(service|path)$/, ""); color: Theme.text }
                        Label { text: parent.parent.modelData[1]; color: Theme.dim; font.pixelSize: 11 }
                    }
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                        Btn { label: parent.parent.st.active ? "перезапуск" : "запустить"; onClicked: win.unit(parent.parent.modelData[0], "restart") }
                        Btn { visible: parent.parent.st.active; label: "стоп"; onClicked: win.unit(parent.parent.modelData[0], "stop") }
                        Toggle { anchors.verticalCenter: parent.verticalCenter; checked: parent.parent.st.enabled
                                 onToggled: v => win.unit(parent.parent.modelData[0], v ? "enable" : "disable") }
                    }
                }
            }
        }

        // ── хоткеи ──
        Column {
            visible: win.page === "keys"; width: parent.width; spacing: 6
            Label { text: "хоткеи D3R (из kglobalshortcutsrc)"; color: Theme.dim; font.pixelSize: 12; height: 26 }
            Repeater {
                model: win.keys
                Rectangle {
                    required property var modelData
                    width: parent.width; height: 36; radius: 7; color: Qt.alpha(Theme.panel, 0.7)
                    Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: kl.implicitWidth + 16; height: 24; radius: 5
                                color: Qt.alpha(Theme.sel, 0.35); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.4)
                                Label { id: kl; anchors.centerIn: parent; color: Theme.light; text: parent.parent.modelData[0] } }
                    Label { x: 200; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[1]; color: Theme.text }
                }
            }
            Item { width: 1; height: 10 }
            Btn { label: "изменить в Системных настройках"; onClicked: Theme.exec("setsid -f systemsettings kcm_keys >/dev/null 2>&1") }
        }

        // ── система ──
        Column {
            visible: win.page === "system"; width: parent.width; spacing: 10
            Label { text: "система"; color: Theme.dim; font.pixelSize: 12; height: 26 }
            Rectangle {
                width: parent.width; height: sysText.implicitHeight + 28; radius: 8; color: Qt.alpha(Theme.panel, 0.7)
                Text { id: sysText; x: 16; y: 14; font.family: Theme.mono; font.pixelSize: 14; color: Theme.text; lineHeight: 1.4; text: win.sys || "…" }
            }
            Row {
                spacing: 8
                Btn { label: "обновить"; onClicked: win.loadSys() }
                Btn { label: "D3R Files"; onClicked: Theme.exec("setsid -f d3r-files >/dev/null 2>&1") }
                Btn { label: "D3R Term"; onClicked: Theme.exec("setsid -f d3r-term >/dev/null 2>&1") }
            }
        }
    }
}
