// D3R UI — общая тема и мелочи для всех приложений: палитра из ~/.config/d3r-theme.json (меняется на лету),
// пути, кавычки, чтение/запись файлов и команды в фоне. Подключение: import "../d3r-ui"  (нужен QML_XHR_ALLOW_FILE_READ/WRITE)
pragma Singleton
import QtQuick
import QtCore
import QMLTermWidget

QtObject {
    id: t
    property var p: ({})
    readonly property color bg: p.bg || "#050b24"
    readonly property color panel: p.panel || "#0b1233"
    readonly property color head: p.head || "#0e1640"
    readonly property color btn: p.btn || "#16215a"
    readonly property color text: p.text || "#dce6ff"
    readonly property color dim: p.dim || "#5f78b8"
    readonly property color acc: p.acc || "#6898f7"
    readonly property color light: p.light || "#8eb4fb"
    readonly property color sel: p.sel || "#3056e0"
    readonly property color faint: Qt.alpha(dim, 0.6)
    readonly property color red: "#e8607e"
    readonly property color green: "#6fd6a0"
    readonly property color yellow: "#e8c46a"
    readonly property string id_: p.id || "wired"
    readonly property string mono: "FiraCode Nerd Font Mono"
    property int size: 13
    function wc(h) { return (p.map || {})[h] || h; }   // старые жёстко заданные синие → цвета текущей темы

    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", "")
    readonly property string run: (StandardPaths.writableLocation(StandardPaths.RuntimeLocation).toString().replace("file://", "") || "/tmp") + "/d3r-ui"
    function short(s) { return s && s.startsWith(home) ? "~" + s.slice(home.length) : (s || ""); }
    function quote(s) { return /^[\w@%+=:,.\/~-]+$/.test(s) ? s : "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    function base(s) { return s.replace(/\/+$/, "").split("/").pop() || "/"; }
    function dir(s) { return s.replace(/\/[^\/]*$/, "") || "/"; }

    function read(path, cb) {   // cb(text) — "" если файла нет
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => { if (x.readyState === XMLHttpRequest.DONE) cb(x.responseText || ""); };
        x.open("GET", "file://" + path); x.send();
    }
    function write(path, text) { const x = new XMLHttpRequest(); x.open("PUT", "file://" + path); x.send(text); }

    // команды: невидимая сессия терминала с sh -c (у QML нет своего запуска процессов)
    property Component _sess: Component { QMLTermSession { property var done: null; onFinished: { if (done) done(); destroy(); } } }
    property int _n: 0
    function exec(cmd, done) {
        // в окружении сессии Plasma нет ~/.local/bin, а там все d3r-*
        const s = _sess.createObject(t, { shellProgram: "/bin/sh", shellProgramArgs: ["-c", 'PATH="$HOME/.local/bin:$PATH"; ' + cmd], done: done || null });
        s.startShellProgram();
    }
    function out(cmd, cb) {   // cb(вывод) — stdout+stderr через файл в $XDG_RUNTIME_DIR
        const f = run + "/out-" + Date.now() + "-" + (++_n);
        exec("mkdir -p " + quote(run) + "; (" + cmd + ") > " + quote(f) + " 2>&1", () => read(f, s => { cb(s); exec("rm -f " + quote(f)); }));
    }

    property Timer _poll: Timer {
        interval: 1500; running: true; repeat: true; triggeredOnStart: true
        onTriggered: t.read(t.home + "/.config/d3r-theme.json", s => {
            if (!s) return;
            try { const j = JSON.parse(s); if (JSON.stringify(j) !== JSON.stringify(t.p)) t.p = j; } catch (e) {}
        })
    }
}
