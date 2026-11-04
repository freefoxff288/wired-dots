// d3r-shell — один фоновый процесс для всплывающих окон D3R: navi (Alt+Space), mixer (Meta+S), player (Meta+M), net (Meta+N).
// Хоткей (KWin-скрипт d3rplayer → d3r-<имя>-toggle.service) пишет время в $XDG_RUNTIME_DIR/d3r-<имя>.bell;
// здесь эти «звонки» замечаются и окно показывается или прячется. Mixer, Player и Net создаются только на время показа.
import QtQuick
import QtQml.Models
import "../d3r-ui"

QtObject {
    id: shell
    readonly property string rt: Qt.application.arguments[Qt.application.arguments.length - 1]
    property bool mixer: false
    property bool player: false
    property bool net: false
    property var last: ({})

    property var navi: Navi {}
    property list<QtObject> parts: [
        Instantiator { active: shell.mixer; model: 1; delegate: Mixer { onDone: shell.mixer = false } },
        Instantiator { active: shell.player; model: 1; delegate: Player { onDone: shell.player = false } },
        Instantiator { active: shell.net; model: 1; delegate: Net { onDone: shell.net = false } }
    ]
    function ring(name) {
        if (name === "navi") navi.toggle();
        else if (name === "mixer") { const v = !mixer; player = net = false; mixer = v; }
        else if (name === "player") { const v = !player; mixer = net = false; player = v; }
        else if (name === "net") { const v = !net; mixer = player = false; net = v; }
    }
    property Timer bells: Timer {
        interval: 120; running: true; repeat: true
        onTriggered: { for (const n of ["navi", "mixer", "player", "net"]) Theme.read(shell.rt + "/d3r-" + n + ".bell", s => {
            const v = s.trim();
            if (!v || v === shell.last[n]) return;
            const first = shell.last[n] === undefined;
            shell.last[n] = v;
            if (!first) shell.ring(n);
        }) }
    }
}
