// D3R Files — файловый менеджер: вкладки, строчки или ячейки с миниатюрами, масштаб (Ctrl+колесо), перетаскивание
// (внутри, наружу и снаружи), «открыть с помощью», создание файлов по заготовкам, закладки, диски, архивы, корзина.
// d3r-files [папка]. Настройки — ~/.config/d3r-files.conf
// Клавиши: Enter — открыть, Backspace / Alt+↑ — вверх, Alt+←/→ и боковые кнопки мыши — назад/вперёд, Delete — в корзину, Shift+Delete — удалить,
// F2 — переименовать, Ctrl+C/X/V — копировать/вырезать/вставить, Ctrl+D — дубликат, Ctrl+N — папка, Ctrl+Alt+N — файл,
// Ctrl+T/W — вкладка, Ctrl+H — скрытые, Ctrl+1/2 — строчки/ячейки, Ctrl+колесо, Ctrl+=/−/0 — масштаб, Ctrl+L — путь,
// Ctrl+Z — отменить, Ctrl+F — фильтр, Ctrl+B — в закладки, Ctrl+Shift+C — копировать путь, F3 — панель просмотра, F4 — терминал, F5 — обновить,
// буквы — переход к файлу по началу имени, средняя кнопка по папке — новая вкладка, правая кнопка — меню.
import QtQuick
import QtCore
import Qt.labs.folderlistmodel
import "../d3r-ui"

AppWindow {
    id: win
    name: "files"
    width: 1220; height: 760

    Settings {
        id: cfg
        location: "file://" + Theme.home + "/.config/d3r-files.conf"
        property string view: "list"      // list | grid
        property int zoom: 2              // 0…8
        property bool hidden: false
        property string sortBy: "name"    // name | size | time | type
        property bool sortRev: false
        property bool preview: true
        property string bookmarks: "[]"
    }

    // ── вкладки и история ──
    property var tabs: [{ path: win.startDir(), back: [], fwd: [] }]
    property int cur: 0
    readonly property string path: tabs[cur].path
    readonly property string trash: Theme.home + "/.local/share/Trash/files"
    readonly property bool inTrash: path === trash
    property var sel: []              // выбранные пути (пусто — действует текущий)
    property int curIdx: 0
    property var clip: ({ op: "", paths: [] })
    property string status: ""
    property var dragging: []         // что тащим из этого окна — так отличаем свой перенос от чужого
    function startDir() { const a = Qt.application.arguments, l = a[a.length - 1]; return l && l.startsWith("/") ? l.replace(/\/+$/, "") || "/" : Theme.home; }

    function setTab(t) { const ts = tabs.slice(); ts[cur] = t; tabs = ts; }
    function go(p) {
        p = p.replace(/^~/, Theme.home).replace(/\/+$/, "") || "/";
        if (p === path) return;
        const t = tabs[cur];
        keepPath = "";
        setTab({ path: p, back: t.back.concat([t.path]).slice(-50), fwd: [] });
        sel = []; filter.text = ""; curIdx = 0;
    }
    function back() { const t = tabs[cur]; if (t.back.length) { keepPath = t.path; setTab({ path: t.back[t.back.length - 1], back: t.back.slice(0, -1), fwd: t.fwd.concat([t.path]) }); sel = []; } }
    function fwd() { const t = tabs[cur]; if (t.fwd.length) { setTab({ path: t.fwd[t.fwd.length - 1], back: t.back.concat([t.path]), fwd: t.fwd.slice(0, -1) }); sel = []; } }
    function up() { if (path !== "/") { keepPath = path; go(Theme.dir(path)); keepPath = path === Theme.dir(keepPath) ? keepPath : ""; } }
    function newTab(p) { tabs = tabs.concat([{ path: p || path, back: [], fwd: [] }]); cur = tabs.length - 1; sel = []; }
    function closeTab(i) { if (tabs.length < 2) return; const ts = tabs.slice(); ts.splice(i, 1); tabs = ts; cur = Math.min(cur, ts.length - 1); }

    // ── содержимое папки: свой массив (фильтр и сортировка одинаковы для строчек и ячеек) ──
    FolderListModel {
        id: fm
        folder: "file://" + win.path
        showHidden: cfg.hidden
        showDotAndDotDot: false
        onStatusChanged: rebuildTimer.restart()
        onCountChanged: rebuildTimer.restart()
        onDataChanged: rebuildTimer.restart()
    }
    property var items: []            // [{name, path, dir, size, mod}]
    property string keepPath: ""
    property string shownFolder: ""      // после обновления — вернуть курсор на этот путь
    Timer { id: rebuildTimer; interval: 30; onTriggered: win.rebuild() }
    function rebuild() {
        const keep = keepPath || current(), f = filter.text.toLowerCase(), r = [];
        for (let i = 0; i < fm.count; i++) {
            const n = fm.get(i, "fileName");
            if (f && n.toLowerCase().indexOf(f) < 0) continue;
            r.push({ name: n, path: fm.get(i, "filePath"), dir: fm.get(i, "fileIsDir"), size: fm.get(i, "fileSize"), mod: fm.get(i, "fileModified") });
        }
        if (fm.folder.toString() !== shownFolder) { shownFolder = fm.folder.toString(); waveFrom = Date.now(); waveUntil = waveFrom + 450; }
        items = sorted(r, cfg.sortBy, cfg.sortRev);
        keepPath = "";
        const k = items.findIndex(x => x.path === keep);
        curIdx = k >= 0 ? k : Math.min(curIdx, Math.max(0, items.length - 1));
        sel = sel.filter(p => items.some(x => x.path === p));
    }
    function sorted(r, by, rev) {   // папки всегда сверху
        const name = (a, b) => natural(a.name, b.name);
        const cmp = by === "size" ? (a, b) => a.size - b.size || name(a, b)
                  : by === "time" ? (a, b) => a.mod - b.mod || name(a, b)
                  : by === "type" ? (a, b) => ext(a.name).localeCompare(ext(b.name)) || name(a, b) : name;
        return r.sort((a, b) => (b.dir - a.dir) || (rev ? -cmp(a, b) : cmp(a, b)));
    }
    function natural(a, b) {   // «file2» раньше «file10»; в QML localeCompare не знает {numeric: true}
        const x = a.toLowerCase().match(/\d+|\D+/g) || [], y = b.toLowerCase().match(/\d+|\D+/g) || [];
        for (let i = 0; i < Math.min(x.length, y.length); i++) {
            const d = /^\d/.test(x[i]) && /^\d/.test(y[i]) ? x[i] - y[i] : x[i].localeCompare(y[i]);
            if (d) return d;
        }
        return x.length - y.length;
    }
    function sortOn(by) { if (cfg.sortBy === by) cfg.sortRev = !cfg.sortRev; else { cfg.sortBy = by; cfg.sortRev = by !== "name"; } rebuild(); }

    // ── типы файлов ──
    readonly property var imgExt: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "ico"]
    readonly property var codeExt: ["cpp", "cc", "cxx", "c", "h", "hpp", "hh", "py", "txt", "md", "json", "qml", "js", "sh", "conf", "ini", "toml", "yaml", "yml", "cmake", "css", "html", "xml", "log", "desktop", "service"]
    readonly property var arcExt: ["zip", "tar", "gz", "tgz", "xz", "bz2", "zst", "7z", "rar"]
    function ext(n) { const m = n.toLowerCase().match(/\.([^.]+)$/); return m ? m[1] : ""; }
    function isImg(n) { return imgExt.indexOf(ext(n)) >= 0; }
    function isArc(n) { return arcExt.indexOf(ext(n)) >= 0; }
    function isText(n) { return codeExt.indexOf(ext(n)) >= 0 || !/\./.test(n.replace(/^\./, "")); }
    function glyph(n, dir) {
        if (dir) return "";
        const e = ext(n);
        return imgExt.indexOf(e) >= 0 ? "" : arcExt.indexOf(e) >= 0 ? "" : e === "pdf" ? ""
             : ["mp3", "flac", "ogg", "wav", "opus", "m4a"].indexOf(e) >= 0 ? ""
             : ["mp4", "mkv", "webm", "avi", "mov"].indexOf(e) >= 0 ? ""
             : codeExt.indexOf(e) >= 0 ? "" : "";
    }
    function human(b) { const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0; while (b >= 1024 && i < 4) { b /= 1024; i++; } return (i ? b.toFixed(1) : b) + " " + u[i]; }

    // ── масштаб ──
    function zoomBy(d) { cfg.zoom = Math.max(0, Math.min(8, cfg.zoom + d)); }
    property real rowH: 22 + cfg.zoom * 4
    readonly property int rowFont: Theme.size - 1 + Math.floor(cfg.zoom / 2)
    property real cell: 72 + cfg.zoom * 20
    Behavior on rowH { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on cell { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    // появление файлов «волной» — только сразу после смены папки, не при прокрутке
    property real waveUntil: 0
    property real waveFrom: 0

    // ── выбор ──
    function current() { return items[curIdx] ? items[curIdx].path : ""; }
    function targets() { return sel.length ? sel : current() ? [current()] : []; }
    function picked(i) { return sel.length ? sel.indexOf(items[i].path) >= 0 : i === curIdx; }
    function click(i, mods) {
        pane.forceActiveFocus();
        if (mods & Qt.ControlModifier) {
            const s = sel.length ? sel.slice() : [current()], j = s.indexOf(items[i].path);
            j >= 0 ? s.splice(j, 1) : s.push(items[i].path); sel = s.filter(p => p);
        } else if (mods & Qt.ShiftModifier) {
            const a = Math.min(curIdx, i), b = Math.max(curIdx, i);
            sel = items.slice(a, b + 1).map(x => x.path);
            return;
        } else sel = [];
        curIdx = i;
    }
    function moveCur(i, mods) {
        i = Math.max(0, Math.min(items.length - 1, i));
        if (mods & Qt.ShiftModifier) { const s = sel.length ? sel.slice() : [current()]; if (s.indexOf(items[i].path) < 0) s.push(items[i].path); sel = s; }
        else sel = [];
        curIdx = i;
        view().positionViewAtIndex(i, ListView.Contain);
    }
    function view() { return cfg.view === "grid" ? grid : list; }
    function setView(v) { cfg.view = v; }
    Component { id: appearAnim
        SequentialAnimation {
            id: aa
            property Item t
            property int delay
            PauseAnimation { duration: aa.delay }
            ParallelAnimation {
                NumberAnimation { target: aa.t; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
                NumberAnimation { target: aa.t; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack }
            }
            onFinished: destroy()
        }
    }
    function appear(item, i) {   // волна после смены папки: каждый следующий чуть позже
        if (Date.now() > waveUntil || i > 40) return;
        item.opacity = 0; item.scale = 0.94;
        appearAnim.createObject(item, { t: item, delay: Math.min(i, 25) * 14 }).start();
    }
    function inRect(x0, y0, x1, y1) {   // пути в прямоугольнике (координаты содержимого вида)
        const r = [];
        if (cfg.view === "grid") {
            const cw = grid.cellWidth, ch = grid.cellHeight, cols = Math.max(1, Math.floor(grid.width / cw));
            for (let i = 0; i < items.length; i++) {
                const cx = (i % cols) * cw, cy = Math.floor(i / cols) * ch;
                if (cx < x1 && cx + cw > x0 && cy < y1 && cy + ch > y0) r.push(items[i].path);
            }
        } else for (let i = Math.max(0, Math.floor(y0 / rowH)); i < Math.min(items.length, Math.ceil(y1 / rowH)); i++) r.push(items[i].path);
        return r;
    }
    function scroll(v, e, step) {
        const d = e.angleDelta.y ? e.angleDelta.y / 120 * step : e.pixelDelta.y;   // колесо — по делениям, тачпад без угла — в пикселях
        v.contentY = Math.max(0, Math.min(Math.max(0, v.contentHeight - v.height), v.contentY - d));
    }

    // ── действия ──
    function run(cmd, msg, then) {   // команда над файлами; строки «@@…» — служебные (что создано), остальное — ошибки
        status = msg + "…";
        Theme.out(cmd, o => {
            const err = o.split("\n").filter(l => l.trim() && !l.startsWith("@@"));
            win.status = err.length ? "⚠ " + err[0].trim() : msg + " ✓";
            if (then) then(o, err.length === 0);
        });
    }
    // shortcut: имена с табуляцией или переводом строки ломают разбор «@@», для отмены таких файлов нужен вывод через \0
    function made(o) { return o.split("\n").filter(l => l.startsWith("@@")).map(l => l.slice(2).split("\t")); }

    // ── отмена (Ctrl+Z): у каждой операции — обратная команда ──
    property var undoStack: []
    function pushUndo(label, cmd) { undoStack = undoStack.concat([{ label: label, cmd: cmd }]).slice(-50); }
    function undo() {
        if (!undoStack.length) { status = "отменять нечего"; return; }
        const u = undoStack[undoStack.length - 1];
        undoStack = undoStack.slice(0, -1);
        run(u.cmd, "отменено: " + u.label);
    }

    function launch(cmd) { Theme.exec("setsid -f " + cmd + " >/dev/null 2>&1"); }
    function open(p, dir) {
        if (dir) return go(p);
        if (inTrash) return;
        isText(Theme.base(p)) ? launch("d3r-code " + Theme.quote(p)) : launch("xdg-open " + Theme.quote(p));
    }
    function openTargets() {
        const t = targets(), d = items.filter(x => t.indexOf(x.path) >= 0);
        const dirs = d.filter(x => x.dir);
        d.filter(x => !x.dir).forEach(x => open(x.path, false));
        dirs.slice(1).forEach(x => newTab(x.path));
        if (dirs.length) { if (dirs.length > 1) cur = tabs.length - dirs.length; go(dirs[0].path); }
    }
    function qs(a) { return a.map(Theme.quote).join(" "); }
    // копия рядом с занятым именем: «имя (1).ext»
    readonly property string uniq: 'u() { t="$1/$2"; n=1; s="${2%.*}"; e="${2#"$s"}"; [ -z "$s" ] && { s="$2"; e=; }; ' +
                                  'while [ -e "$t" ]; do t="$1/$s ($n)$e"; n=$((n+1)); done; printf %s "$t"; }; '
    function transfer(paths, dir, op) {   // op: cp | mv. В саму себя и «переезд» на то же место — пропускаем
        paths = paths.filter(s => s !== dir && !dir.startsWith(s + "/") && (op === "cp" || Theme.dir(s) !== dir));
        if (!paths.length) return;
        const label = (op === "mv" ? "перемещено: " : "скопировано: ") + paths.length, q = Theme.quote;
        run(uniq + "for s in " + qs(paths) + "; do d=\"$(u " + q(dir) + " \"$(basename \"$s\")\")\"; " + (op === "mv" ? "mv" : "cp -a") +
            " -- \"$s\" \"$d\" && printf '@@%s\\t%s\\n' \"$s\" \"$d\"; done", label, o => {
            const m = made(o);
            if (m.length) pushUndo(label, op === "mv" ? m.map(x => "mv -n -- " + q(x[1]) + " " + q(x[0])).join("; ") : "gio trash -- " + qs(m.map(x => x[1])));
        });
    }
    // ── общий буфер (wl-clipboard, text/uri-list — как у Dolphin и браузеров); «вырезать» помним сами ──
    function fileUrl(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/"); }
    function copyFiles(op) {
        const t = targets(); if (!t.length) return;
        clip = { op: op, paths: t };
        Theme.exec("printf '%s\\r\\n' " + qs(t.map(fileUrl)) + " | setsid -f wl-copy -t text/uri-list");
        status = (op === "cut" ? "вырезано: " : "скопировано в буфер: ") + t.length;
    }
    function urlsToPaths(o) { return o.split(/\r?\n/).filter(l => l.startsWith("file://")).map(l => decodeURIComponent(l.slice(7))); }
    function paste() {
        Theme.out("wl-paste -n -t text/uri-list 2>/dev/null", o => {
            const ps = urlsToPaths(o);
            const mine = !ps.length || (ps.length === clip.paths.length && ps.every(p => clip.paths.indexOf(p) >= 0));
            const src = ps.length ? ps : clip.paths;
            if (!src.length) { win.status = "буфер пуст"; return; }
            const cut = mine && clip.op === "cut";   // чужое из буфера — всегда копия
            win.transfer(src, win.path, cut ? "mv" : "cp");
            if (cut) win.clip = { op: "", paths: [] };
        });
    }
    function trashPaths(t) {
        if (!t.length) return;
        const label = "в корзине: " + t.length;
        // какие записи корзины появились — их и восстановит отмена
        run("b=$(gio trash --list | cut -f1); gio trash -- " + qs(t) + " && gio trash --list | cut -f1 | while read -r x; do " +
            "printf '%s\\n' \"$b\" | grep -qxF \"$x\" || printf '@@%s\\n' \"$x\"; done", label, o => {
            const m = made(o);
            if (m.length) pushUndo(label, m.map(x => "gio trash --restore " + Theme.quote(x[0])).join("; "));
        });
        sel = [];
    }
    function remove() { const t = targets(); if (t.length) { run("rm -rf -- " + qs(t), "удалено навсегда: " + t.length); sel = []; } }
    function restore() { const t = targets(); if (t.length) { run(t.map(p => "gio trash --restore " + Theme.quote("trash:///" + Theme.base(p))).join("; "), "восстановлено"); sel = []; } }
    function extract(p) {
        const d = p.replace(/(\.tar)?\.[^./]+$/, "");
        run(uniq + "d=\"$(u " + Theme.quote(Theme.dir(p)) + " " + Theme.quote(Theme.base(d)) + ")\"; mkdir -p \"$d\" && bsdtar -xf " + Theme.quote(p) + " -C \"$d\" && printf '@@%s\\n' \"$d\"",
            "распаковано", o => { const m = made(o); if (m.length) pushUndo("распаковка", "gio trash -- " + Theme.quote(m[0][0])); });
    }
    function compress() {
        const t = targets(); if (!t.length) return;
        const name = (t.length === 1 ? Theme.base(t[0]) : Theme.base(path)) + ".zip";
        run(uniq + "cd " + Theme.quote(path) + " && z=\"$(u . " + Theme.quote(name) + ")\" && bsdtar -a -cf \"$z\" -- " + qs(t.map(Theme.base)) + " && printf '@@%s\\n' \"$PWD/${z#./}\"",
            "сжато", o => { const m = made(o); if (m.length) pushUndo("архив", "gio trash -- " + Theme.quote(m[0][0])); });
    }

    // ── миниатюры видео: ffmpegthumbnailer → ~/.cache/d3r-files/thumbs, по одной за раз ──
    readonly property var vidExt: ["mp4", "mkv", "webm", "avi", "mov", "m4v", "wmv", "flv"]
    function isVid(n) { return vidExt.indexOf(ext(n)) >= 0; }
    readonly property string thumbDir: Theme.home + "/.cache/d3r-files/thumbs"
    property var thumbs: ({})       // ключ → true (готово); false — в очереди
    property var thumbQueue: []
    property bool thumbBusy: false
    function thumb(p, mod) {
        const k = Qt.md5(p + "|" + mod), f = thumbDir + "/" + k + ".png";
        if (thumbs[k]) return "file://" + f;
        if (thumbs[k] === undefined) { thumbs[k] = false; thumbQueue.push([p, f, k]); Qt.callLater(nextThumb); }   // без переприсваивания: привязки не дёргаем
        return "";
    }
    function nextThumb() {
        if (thumbBusy || !thumbQueue.length) return;
        const [p, f, k] = thumbQueue.shift(), q = Theme.quote;
        thumbBusy = true;
        Theme.exec("mkdir -p " + q(thumbDir) + "; [ -s " + q(f) + " ] || timeout 20 ffmpegthumbnailer -i " + q(p) + " -o " + q(f) + " -s 320 -q 6 >/dev/null 2>&1", () => {
            const t = Object.assign({}, win.thumbs); t[k] = true; win.thumbs = t;
            win.thumbBusy = false; win.nextThumb();
        });
    }

    function terminal(p) { launch("d3r-term --dir " + Theme.quote(p || path)); }
    function copyText(t) { clipHelper.text = t; clipHelper.selectAll(); clipHelper.copy(); status = "в буфере: " + t.split("\n")[0] + (t.indexOf("\n") >= 0 ? " …" : ""); }
    TextEdit { id: clipHelper; visible: false }

    // ── перетаскивание: сюда бросают ссылки на файлы (из этого окна или из других программ) ──
    function dropOn(dir, d) {
        if (!d.hasUrls) return;
        const ps = d.urls.map(u => decodeURIComponent(u.toString().replace(/^file:\/\//, ""))).filter(p => p.startsWith("/"));
        const mine = ps.length > 0 && ps.every(p => dragging.indexOf(p) >= 0);
        const op = mine && d.proposedAction !== Qt.CopyAction ? "mv" : "cp";   // своё — переносим (Ctrl — копия), чужое — копируем
        if (dir === trash) trashPaths(ps); else transfer(ps, dir, op);
        d.accept(op === "mv" ? Qt.MoveAction : Qt.CopyAction);
    }

    // ── создание, переименование, удаление: спросить имя ──
    readonly property var templates: ({
        txt: ["новый файл.txt", ""],
        md: ["заметка.md", "# \n"],
        cpp: ["main.cpp", "#include <iostream>\n\nint main() {\n    std::cout << \"hello, wired\\n\";\n}\n"],
        py: ["main.py", "def main():\n    print(\"hello, wired\")\n\n\nif __name__ == \"__main__\":\n    main()\n"] })
    property string askMode: ""     // rename | mkdir | mkfile | delete
    property string askFor: ""      // путь (rename) или заготовка (mkfile)
    function ask(mode, p) {
        askMode = mode; askFor = p || "";
        askField.text = mode === "rename" ? Theme.base(p) : mode === "mkdir" ? "новая папка" : mode === "mkfile" ? templates[p][0] : "";
        askPop.open = true;
        if (mode === "delete") { askPop.forceActiveFocus(); return; }
        askField.input.forceActiveFocus();
        const n = askField.text, dot = n.lastIndexOf(".");
        dot > 0 && mode !== "mkdir" ? askField.input.select(0, dot) : askField.input.selectAll();   // имя без расширения
    }
    function answer() {
        const n = askField.text.trim(), q = Theme.quote;
        askPop.open = false; pane.forceActiveFocus();
        if (askMode === "delete") return remove();
        if (!n || n.indexOf("/") >= 0 || n === "." || n === "..") { status = "⚠ имя не может быть пустым или со «/»"; return; }
        const to = (askMode === "rename" ? Theme.dir(askFor) : path) + "/" + n;
        keepPath = to;
        const from = askFor, tpl = templates[askFor];
        if (askMode === "rename") { if (n !== Theme.base(from)) run("[ -e " + q(to) + " ] && echo уже есть: " + q(n) + " || mv -- " + q(from) + " " + q(to), "переименовано",
                                                                   (o, ok) => { if (ok) pushUndo("переименование", "mv -n -- " + q(to) + " " + q(from)); }); }
        else if (askMode === "mkdir") run("mkdir -- " + q(to), "папка создана", (o, ok) => { if (ok) pushUndo("новая папка", "gio trash -- " + q(to)); });
        else if (askMode === "mkfile") run("[ -e " + q(to) + " ] && echo уже есть: " + q(n) + " || : > " + q(to), "файл создан", (o, ok) => {
            if (!ok) return;
            if (tpl[1]) Theme.write(to, tpl[1]);
            pushUndo("новый файл", "gio trash -- " + q(to));
        });
    }

    // ── закладки и диски ──
    readonly property var marks: { try { return JSON.parse(cfg.bookmarks); } catch (e) { return []; } }
    function toggleMark(p) { const m = marks.slice(), i = m.indexOf(p); i >= 0 ? m.splice(i, 1) : m.push(p); cfg.bookmarks = JSON.stringify(m); }
    property var disks: []          // [{dev, label, size, mount}]
    function loadDisks() {
        Theme.out("lsblk -J -o NAME,SIZE,FSTYPE,MOUNTPOINTS,LABEL,TYPE", o => {
            let j; try { j = JSON.parse(o); } catch (e) { return; }
            const r = [], walk = a => (a || []).forEach(b => {
                const mp = (b.mountpoints || []).filter(m => m)[0] || "";
                if (b.fstype && b.fstype !== "swap" && (!mp || /^\/(run\/media|media|mnt)\//.test(mp)))
                    r.push({ dev: "/dev/" + b.name, label: b.label || b.name, size: b.size, mount: mp });
                walk(b.children);
            });
            walk(j.blockdevices);
            if (JSON.stringify(r) !== JSON.stringify(win.disks)) win.disks = r;
        });
    }
    function openDisk(d) {
        if (d.mount) return go(d.mount);
        run("LC_ALL=C udisksctl mount -b " + Theme.quote(d.dev) + " 2>&1 | grep -v '^Mounted'", "подключение " + d.label, () => {
            win.loadDisks();
            Theme.out("lsblk -no MOUNTPOINT " + Theme.quote(d.dev), m => { if (m.trim()) win.go(m.trim().split("\n")[0]); });
        });
    }
    function eject(d) { if (path.startsWith(d.mount)) go(Theme.home); run("LC_ALL=C udisksctl unmount -b " + Theme.quote(d.dev) + " 2>&1 | grep -v '^Unmounted'", "отключено " + d.label, loadDisks); }
    Timer { interval: 5000; running: win.active; repeat: true; triggeredOnStart: true; onTriggered: win.loadDisks() }

    // ── открыть с помощью: программы, которые объявили этот тип файла ──
    property var apps: []           // [{file, name}]
    property string mime: ""
    property string defApp: ""
    function openWith(p) {
        withPop.fp = p; apps = []; mime = ""; withPop.open = true; withPop.forceActiveFocus();
        Theme.out("m=$(xdg-mime query filetype " + Theme.quote(p) + "); echo \"$m\"; xdg-mime query default \"$m\"; " +
                  "for f in ~/.local/share/applications/*.desktop /usr/share/applications/*.desktop; do " +
                  "grep -qF \"$m;\" \"$f\" && grep -q '^MimeType=' \"$f\" && ! grep -q '^NoDisplay=true' \"$f\" && " +
                  "printf '%s\\t%s\\n' \"$f\" \"$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-)\"; done", o => {
            const l = o.split("\n");
            win.mime = l[0].trim(); win.defApp = (l[1] || "").trim();
            const seen = {};
            win.apps = l.slice(2).filter(x => x.indexOf("\t") > 0).map(x => ({ file: x.split("\t")[0], name: x.split("\t")[1] }))
                        .filter(a => !seen[Theme.base(a.file)] && (seen[Theme.base(a.file)] = true));   // свой .desktop важнее системного
        });
    }

    // ── свойства текущего ──
    property string info: ""
    property string free: ""
    Timer {
        id: infoTimer; interval: 150
        onTriggered: {
            const p = win.current();
            win.info = "";
            if (!p || !cfg.preview) return;
            Theme.out("stat -c '%A · %U:%G' " + Theme.quote(p) + "; xdg-mime query filetype " + Theme.quote(p) +
                      (win.items[win.curIdx] && win.items[win.curIdx].dir ? "; timeout 3 du -sh -- " + Theme.quote(p) + " 2>/dev/null | cut -f1; ls -A " + Theme.quote(p) + " | wc -l" : ""),
                      o => { if (win.current() === p) win.info = o.trim(); });
        }
    }
    onCurIdxChanged: infoTimer.restart()
    onItemsChanged: infoTimer.restart()
    onPathChanged: {
        Theme.out("df -h --output=avail " + Theme.quote(path) + " | tail -1", o => win.free = o.trim());
        for (const x of thumbQueue) delete thumbs[x[2]];   // ушли из папки — её очередь миниатюр не нужна
        thumbQueue = [];
    }
    Component.onCompleted: Theme.out("df -h --output=avail " + Theme.quote(path) + " | tail -1", o => win.free = o.trim())

    Timer { id: testUndo; interval: 1200; repeat: true; onTriggered: win.undoStack.length ? win.undo() : stop() }   // самопроверка отмены
    onAct: a => {   // сценарии для снимков и самопроверки
        if (a === "menu") { curIdx = 1; menu.at("item", 300, 160); }
        if (a === "bgmenu") menu.at("bg", 420, 260);
        if (a === "grid") cfg.view = "grid";
        if (a === "list") cfg.view = "list";
        if (a === "zoom+") zoomBy(3);
        if (a === "zoom-") zoomBy(-2);
        if (a === "tab") newTab(Theme.home + "/.config");
        if (a === "ask") ask("mkfile", "cpp");
        if (a === "with") { curIdx = items.findIndex(x => !x.dir); openWith(current()); }
        if (a.startsWith("go:")) go(a.slice(3));
        if (a === "undoall") testUndo.start();
        if (a === "term") terminal(Theme.home + "/Документы");
        if (a === "band") { cfg.view = "grid"; band.on = true; band.r = Qt.rect(10, 10, grid.cellWidth * 1.5, 40); sel = inRect(10, 10, 10 + grid.cellWidth * 1.5, 50); }
        if (a === "ops") {   // самопроверка: копия рядом, zip, распаковка, папка, файл по заготовке, перенос «перетаскиванием»
            clip = { op: "copy", paths: [path + "/a.txt"] }; paste();
            sel = [path + "/a.txt"]; compress(); extract(path + "/x.tar.gz");
            askMode = "mkdir"; askField.text = "new dir"; answer();
            askMode = "mkfile"; askFor = "cpp"; askField.text = "main.cpp"; answer();
            dragging = [path + "/b.txt"];
            dropOn(path + "/src", { hasUrls: true, proposedAction: Qt.MoveAction, urls: ["file://" + encodeURI(path + "/b.txt")], accept: () => {} });
            dropOn(path + "/src", { hasUrls: true, proposedAction: Qt.MoveAction, urls: ["file://" + encodeURI(path + "/c d.txt")], accept: () => {} });
            transfer([path + "/src"], path + "/src/x", "mv");   // в саму себя — ничего
            const s = sorted([{ name: "b10", dir: false, size: 1, mod: 1 }, { name: "b2", dir: false, size: 3, mod: 2 }, { name: "z", dir: true, size: 0, mod: 0 }], "name", false);
            console.assert(s.map(x => x.name).join() === "z,b2,b10", "sort name " + s.map(x => x.name));
            cfg.view = "grid";
            console.assert(items.length < 3 || inRect(5, 5, grid.cellWidth * 1.5, 10).length === 2, "band grid " + inRect(5, 5, grid.cellWidth * 1.5, 10).length);
            console.assert(items.length < 3 || inRect(5, grid.cellHeight + 5, 6, grid.cellHeight + 6).length === (items.length > Math.floor(grid.width / grid.cellWidth) ? 1 : 0), "band grid row 2");
            cfg.view = "list";
            console.assert(inRect(0, 0, 10, rowH * 2.5).length === Math.min(3, items.length), "band list");
            console.assert(inRect(0, rowH * 0.5, 10, rowH * 0.6).length === 1, "band list one");
            console.assert(sorted(s, "size", true).map(x => x.name).join() === "z,b2,b10", "sort size");
        }
    }

    // боковые кнопки мыши: назад / вперёд (лежит под всем, остальные области эти кнопки не берут)
    MouseArea {
        anchors.fill: parent; z: -10
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onPressed: m => m.button === Qt.BackButton ? win.back() : win.fwd()
    }

    // ══════ вкладки (на вкладку можно бросить файлы) ══════
    Row {
        id: tabRow
        x: 10; y: 6; height: 28; spacing: 4
        Repeater {
            model: win.tabs
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool on: index === win.cur
                width: Math.min(200, tl.implicitWidth + 40); height: 28; radius: 6
                color: tabDrop.containsDrag ? Qt.alpha(Theme.sel, 0.6) : on ? Theme.panel : tm.containsMouse ? Qt.alpha(Theme.head, 0.8) : "transparent"
                border.width: on ? 1 : 0; border.color: Qt.alpha(Theme.acc, 0.35)
                Label { id: tl; x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 36; elide: Text.ElideMiddle
                        color: parent.on ? Theme.light : Theme.dim; text: Theme.base(parent.modelData.path) || "/" }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: m => m.button === Qt.MiddleButton ? win.closeTab(parent.index) : (win.cur = parent.index, win.sel = []) }
                DropArea { id: tabDrop; anchors.fill: parent; onDropped: d => win.dropOn(parent.modelData.path, d) }
                HeadBtn { visible: win.tabs.length > 1; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 20; glyph: "×"; onClicked: win.closeTab(parent.index) }
            }
        }
        HeadBtn { glyph: "+"; tip: "новая вкладка (Ctrl+T)"; onClicked: win.newTab() }
    }

    // ══════ панель инструментов: навигация · путь · фильтр · вид ══════
    Row {
        id: tools
        x: 10; y: 40; spacing: 4; height: 30
        HeadBtn { glyph: ""; tip: "назад (Alt+←)"; height: 30; onClicked: win.back() }
        HeadBtn { glyph: ""; tip: "вперёд (Alt+→)"; height: 30; onClicked: win.fwd() }
        HeadBtn { glyph: ""; tip: "вверх (Backspace)"; height: 30; onClicked: win.up() }
        Rectangle {   // путь: кнопки-сегменты, клик по пустому месту или Ctrl+L — ввести вручную
            id: crumbs
            property bool editing: false
            width: win.area.width - tools.x - 3 * 32 - filter.width - 5 * 32 - 30; height: 30; radius: 6
            color: Qt.alpha(Theme.head, 0.9); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.25)
            function edit() { editing = true; pathField.text = Theme.short(win.path); pathField.input.forceActiveFocus(); pathField.input.selectAll(); }
            MouseArea { anchors.fill: parent; onClicked: crumbs.edit() }
            Flickable {
                visible: !crumbs.editing
                x: 4; width: parent.width - 8; height: parent.height; clip: true
                contentWidth: segRow.width; contentX: Math.max(0, segRow.width - width); interactive: false
                Row {
                    id: segRow
                    height: parent.height
                    readonly property bool homeBased: win.path === Theme.home || win.path.startsWith(Theme.home + "/")
                    readonly property var segs: {
                        const rest = homeBased ? win.path.slice(Theme.home.length) : win.path, r = [[homeBased ? "~" : "/", homeBased ? Theme.home : "/"]];
                        let acc = homeBased ? Theme.home : "";
                        for (const s of rest.split("/").filter(x => x)) { acc += "/" + s; r.push([s, acc]); }
                        return r;
                    }
                    Repeater {
                        model: segRow.segs
                        Row {
                            required property var modelData
                            required property int index
                            height: segRow.height
                            Label { visible: parent.index > 1 || (parent.index === 1 && segRow.homeBased); text: "›"; color: Theme.faint; height: parent.height; width: 12; horizontalAlignment: Text.AlignHCenter }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: sl.implicitWidth + 12; height: 22; radius: 4
                                color: segDrop.containsDrag ? Qt.alpha(Theme.sel, 0.6) : sm.containsMouse ? Qt.alpha(Theme.btn, 0.9) : "transparent"
                                Label { id: sl; anchors.centerIn: parent; text: parent.parent.modelData[0]
                                        color: parent.parent.index === segRow.segs.length - 1 ? Theme.light : Theme.dim }
                                MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            onClicked: m => m.button === Qt.MiddleButton ? win.newTab(parent.parent.modelData[1]) : win.go(parent.parent.modelData[1]) }
                                DropArea { id: segDrop; anchors.fill: parent; onDropped: d => win.dropOn(parent.parent.modelData[1], d) }
                            }
                        }
                    }
                }
            }
            Field {
                id: pathField
                visible: crumbs.editing; anchors.fill: parent
                onAccepted: { crumbs.editing = false; win.go(text); pane.forceActiveFocus(); }
                onEscaped: { crumbs.editing = false; pane.forceActiveFocus(); }
                input.onActiveFocusChanged: if (!input.activeFocus) crumbs.editing = false
            }
        }
        Field { id: filter; width: 170; height: 30; hint: " фильтр"; onEscaped: { text = ""; pane.forceActiveFocus(); } onAccepted: pane.forceActiveFocus()
                onTextChanged: rebuildTimer.restart() }
        HeadBtn { glyph: ""; on: cfg.view === "list"; tip: "строчки (Ctrl+1)"; height: 30; onClicked: cfg.view = "list" }
        HeadBtn { glyph: ""; on: cfg.view === "grid"; tip: "ячейки (Ctrl+2)"; height: 30; onClicked: cfg.view = "grid" }
        HeadBtn { glyph: ""; on: cfg.hidden; tip: "скрытые (Ctrl+H)"; height: 30; onClicked: cfg.hidden = !cfg.hidden }
        HeadBtn { glyph: ""; on: cfg.preview; tip: "панель просмотра (F3)"; height: 30; onClicked: cfg.preview = !cfg.preview }
        HeadBtn { glyph: ""; tip: "терминал здесь (F4)"; height: 30; onClicked: win.terminal() }
    }

    // ══════ места, закладки, диски ══════
    component Place: Rectangle {
        id: pl
        property string glyph; property string label; property string target; property string side
        signal hit(); signal extra()
        readonly property bool on: target !== "" && win.path === target
        width: places.width; height: 28; radius: 6
        color: pd.containsDrag ? Qt.alpha(Theme.sel, 0.6) : on ? Qt.alpha(Theme.sel, 0.35) : pm.containsMouse ? Qt.alpha(Theme.btn, 0.6) : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }
        Label { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 20; text: pl.glyph; color: pl.on ? Theme.light : Theme.dim }
        Label { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40 - sideL.implicitWidth; elide: Text.ElideRight; text: pl.label; color: pl.on ? Theme.text : Theme.dim }
        Label { id: sideL; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 10; color: Theme.faint; text: pl.side }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: m => m.button === Qt.RightButton ? pl.extra() : m.button === Qt.MiddleButton && pl.target ? win.newTab(pl.target) : pl.hit() }
        DropArea { id: pd; anchors.fill: parent; enabled: pl.target !== ""; onDropped: d => win.dropOn(pl.target, d) }
    }
    Flickable {
        x: 10; y: 82; width: 180; height: win.area.height - y - 36
        contentHeight: places.height; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: places
            width: 180; spacing: 2
            Label { text: "МЕСТА"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim; height: 22 }
            Repeater {
                model: [["", "дом", Theme.home], ["", "Рабочий стол", Theme.home + "/Рабочий стол"], ["", "Загрузки", Theme.home + "/Загрузки"],
                        ["", "Документы", Theme.home + "/Документы"], ["", "Изображения", Theme.home + "/Изображения"],
                        ["", "Музыка", Theme.home + "/Музыка"], ["", "Видео", Theme.home + "/Видео"],
                        ["", "корень", "/"], ["", "корзина", win.trash]]
                Place { required property var modelData; glyph: modelData[0]; label: modelData[1]; target: modelData[2]; onHit: win.go(target) }
            }
            Label { visible: win.marks.length > 0; text: "ЗАКЛАДКИ"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim; height: 28; verticalAlignment: Text.AlignBottom }
            Repeater {
                model: win.marks
                Place { required property string modelData; glyph: ""; label: Theme.base(modelData); target: modelData
                        onHit: win.go(target); onExtra: win.toggleMark(target) }   // правая кнопка — убрать
            }
            Label { visible: win.disks.length > 0; text: "ДИСКИ"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim; height: 28; verticalAlignment: Text.AlignBottom }
            Repeater {
                model: win.disks
                Place {
                    required property var modelData
                    glyph: ""; label: modelData.label; target: modelData.mount; side: modelData.mount ? "" : modelData.size
                    onHit: win.openDisk(modelData); onExtra: if (modelData.mount) win.eject(modelData)
                    HeadBtn { visible: !!parent.modelData.mount; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                              width: 24; height: 22; glyph: ""; tip: "отключить"; onClicked: win.eject(parent.modelData) }
                }
            }
            Item { width: 1; height: 10 }
            Btn { visible: win.inTrash; label: "очистить корзину"; onClicked: win.run("gio trash --empty", "корзина пуста") }
        }
    }

    // ══════ файлы: строчки или ячейки ══════
    // общее для строчки и ячейки: клик, двойной клик, меню, перетаскивание, бросок на папку
    component Hit: MouseArea {
        id: hit
        required property int idx
        readonly property var it: win.items[idx] || {}
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        drag.target: ghost; drag.threshold: 8
        onPressed: m => {
            if (m.button !== Qt.LeftButton) return;
            ghost.urls = (win.picked(idx) ? win.targets() : [it.path]);
        }
        onClicked: m => {
            if (m.button === Qt.MiddleButton) { if (it.dir) win.newTab(it.path); else win.open(it.path, false); return; }
            if (m.button === Qt.RightButton) {
                if (!win.picked(idx)) { win.sel = []; win.curIdx = idx; }
                pane.forceActiveFocus();
                const p = mapToItem(win.area, m.x, m.y);
                menu.at("item", p.x, p.y);
                return;
            }
            win.click(idx, m.modifiers);
        }
        onDoubleClicked: m => { if (m.button === Qt.LeftButton) win.open(it.path, it.dir); }
        Item {
            id: ghost
            property var urls: []
            Drag.active: hit.drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            Drag.proposedAction: Qt.MoveAction
            Drag.mimeData: ({ "text/uri-list": ghost.urls.map(win.fileUrl) })
            Drag.onDragStarted: win.dragging = ghost.urls
            Drag.onDragFinished: { win.dragging = []; ghost.x = 0; ghost.y = 0; }
        }
        DropArea {
            id: fd
            anchors.fill: parent; enabled: !!hit.it.dir
            onDropped: d => win.dropOn(hit.it.path, d)
        }
        Rectangle { anchors.fill: parent; radius: 5; visible: fd.containsDrag; color: "transparent"; border.width: 2; border.color: Theme.acc }
    }

    Rectangle {
        id: listBox
        x: 200; y: 82; width: win.area.width - x - (cfg.preview ? preview.width + 20 : 10); height: win.area.height - y - 36
        Behavior on width { enabled: win.visible; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 140 } }
        radius: 8; color: bgDrop.containsDrag ? Qt.alpha(Theme.sel, 0.15) : Qt.alpha(Theme.panel, 0.6)
        border.width: 1; border.color: Qt.alpha(Theme.acc, bgDrop.containsDrag ? 0.6 : 0.15)
        DropArea { id: bgDrop; anchors.fill: parent; enabled: !win.inTrash; onDropped: d => win.dropOn(win.path, d) }

        FocusScope {
            id: pane
            anchors.fill: parent; focus: true
            property string typed: ""
            Timer { id: typedTimer; interval: 900; onTriggered: pane.typed = "" }
            Keys.onPressed: e => {
                const c = e.modifiers & Qt.ControlModifier, alt = e.modifiers & Qt.AltModifier, sh = e.modifiers & Qt.ShiftModifier;
                const cols = cfg.view === "grid" ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1, page = Math.max(1, Math.floor(list.height / win.rowH));
                const cur = win.current(), it = win.items[win.curIdx];
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.openTargets();
                else if (e.key === Qt.Key_Down && !alt) win.moveCur(win.curIdx + cols, e.modifiers);
                else if (e.key === Qt.Key_Up && !alt) win.moveCur(win.curIdx - cols, e.modifiers);
                else if (e.key === Qt.Key_Right && !alt && cols > 1) win.moveCur(win.curIdx + 1, e.modifiers);
                else if (e.key === Qt.Key_Left && !alt && cols > 1) win.moveCur(win.curIdx - 1, e.modifiers);
                else if (e.key === Qt.Key_PageDown) win.moveCur(win.curIdx + page * cols, e.modifiers);
                else if (e.key === Qt.Key_PageUp) win.moveCur(win.curIdx - page * cols, e.modifiers);
                else if (e.key === Qt.Key_Home) win.moveCur(0, e.modifiers);
                else if (e.key === Qt.Key_End) win.moveCur(win.items.length - 1, e.modifiers);
                else if (e.key === Qt.Key_Backspace || (alt && e.key === Qt.Key_Up)) win.up();
                else if ((alt && e.key === Qt.Key_Left) || e.key === Qt.Key_Back) win.back();
                else if ((alt && e.key === Qt.Key_Right) || e.key === Qt.Key_Forward) win.fwd();
                else if (e.key === Qt.Key_Delete) sh || win.inTrash ? win.ask("delete") : win.trashPaths(win.targets());
                else if (e.key === Qt.Key_F2 && cur) win.ask("rename", cur);
                else if (e.key === Qt.Key_F3) cfg.preview = !cfg.preview;
                else if (e.key === Qt.Key_F4) win.terminal();
                else if (e.key === Qt.Key_F5) win.rebuild();
                else if (c && sh && e.key === Qt.Key_C) win.copyText(win.targets().join("\n"));
                else if (c && e.key === Qt.Key_C) win.copyFiles("copy");
                else if (c && e.key === Qt.Key_X) win.copyFiles("cut");
                else if (c && e.key === Qt.Key_Z) win.undo();
                else if (c && e.key === Qt.Key_V) win.paste();
                else if (c && e.key === Qt.Key_D) win.transfer(win.targets(), win.path, "cp");
                else if (c && e.key === Qt.Key_A) win.sel = win.items.map(x => x.path);
                else if (c && alt && e.key === Qt.Key_N) win.ask("mkfile", "txt");
                else if (c && e.key === Qt.Key_N) win.ask("mkdir");
                else if (c && e.key === Qt.Key_T) win.newTab(it && it.dir ? it.path : "");
                else if (c && e.key === Qt.Key_W) win.closeTab(win.cur);
                else if (c && e.key === Qt.Key_H) cfg.hidden = !cfg.hidden;
                else if (c && e.key === Qt.Key_B) win.toggleMark(win.path);
                else if (c && e.key === Qt.Key_1) cfg.view = "list";
                else if (c && e.key === Qt.Key_2) cfg.view = "grid";
                else if (c && (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal)) win.zoomBy(1);
                else if (c && e.key === Qt.Key_Minus) win.zoomBy(-1);
                else if (c && e.key === Qt.Key_0) cfg.zoom = 2;
                else if (c && e.key === Qt.Key_L) crumbs.edit();
                else if (c && e.key === Qt.Key_F) filter.input.forceActiveFocus();
                else if (e.key === Qt.Key_Escape) win.sel = [];
                else if (e.key === Qt.Key_Menu) menu.at("item", 300, 200);
                else if (!c && !alt && e.text && e.text.trim() && e.text.charCodeAt(0) >= 32) {   // переход по первым буквам
                    pane.typed += e.text.toLowerCase(); typedTimer.restart();
                    const i = win.items.findIndex(x => x.name.toLowerCase().startsWith(pane.typed));
                    if (i >= 0) win.moveCur(i, 0);
                }
                else return;
                e.accepted = true;
            }

            // заголовок строчек: клик — сортировка
            Row {
                visible: cfg.view === "list"
                x: 12; y: 6; height: 20
                component Head: Label {
                    property string key; property string title
                    font.pixelSize: 11; color: cfg.sortBy === key ? Theme.light : Theme.faint
                    text: title + (cfg.sortBy === key ? (cfg.sortRev ? " ▾" : " ▴") : "")
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.sortOn(parent.key) }
                }
                Head { width: list.width - 330; key: "name"; title: "имя" }
                Head { width: 70; key: "type"; title: "тип"; horizontalAlignment: Text.AlignRight }
                Head { width: 100; key: "size"; title: "размер"; horizontalAlignment: Text.AlignRight }
                Head { width: 140; key: "time"; title: "изменён"; horizontalAlignment: Text.AlignRight }
            }
            Row {   // в ячейках сортировка — фишками
                visible: cfg.view === "grid"
                x: 12; y: 4; spacing: 8
                Label { text: "сортировка"; font.pixelSize: 11; color: Theme.faint; height: 22 }
                Chips { options: [["name", "имя"], ["type", "тип"], ["size", "размер"], ["time", "дата"]]; value: cfg.sortBy; onPicked: v => win.sortOn(v) }
                Label { text: cfg.sortRev ? "▾" : "▴"; color: Theme.light; height: 22
                        MouseArea { anchors.fill: parent; onClicked: win.sortOn(cfg.sortBy) } }
            }

            // выделение рамкой: нажатие на пустом месте (в строчках — правее имени) и тянуть
            MouseArea {
                id: band
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point a                  // начало в координатах содержимого вида
                property var base: []
                property rect r
                property bool on: false
                onPressed: m => {
                    pane.forceActiveFocus();
                    if (m.button === Qt.RightButton) { win.sel = []; const q = mapToItem(win.area, m.x, m.y); menu.at("bg", q.x, q.y); return; }
                    const v = win.view();
                    on = false;
                    a = Qt.point(m.x - v.x, m.y - v.y + v.contentY);
                    base = (m.modifiers & Qt.ControlModifier) ? win.sel.slice() : [];
                    win.sel = base.slice();
                }
                onPositionChanged: m => {
                    if (!(pressedButtons & Qt.LeftButton)) return;
                    const v = win.view();
                    // shortcut: прокрутка у края — только пока мышь двигается; нужен таймер, если захочется «держать у края»
                    if (m.y > v.y + v.height) v.contentY = Math.min(Math.max(0, v.contentHeight - v.height), v.contentY + 24);
                    else if (m.y < v.y) v.contentY = Math.max(0, v.contentY - 24);
                    const bx = Math.max(0, Math.min(v.width, m.x - v.x)), by = Math.max(0, m.y - v.y + v.contentY);
                    const x0 = Math.min(a.x, bx), y0 = Math.min(a.y, by), x1 = Math.max(a.x, bx), y1 = Math.max(a.y, by);
                    if (!on && x1 - x0 < 4 && y1 - y0 < 4) return;
                    on = true;
                    r = Qt.rect(x0, y0, x1 - x0, y1 - y0);
                    win.sel = base.concat(win.inRect(x0, y0, x1, y1).filter(p => base.indexOf(p) < 0));
                }
                onReleased: on = false
                onWheel: e => {
                    if (e.modifiers & Qt.ControlModifier) { if (e.angleDelta.y) win.zoomBy(e.angleDelta.y > 0 ? 1 : -1); }
                    else win.scroll(win.view(), e, cfg.view === "grid" ? grid.cellHeight : win.rowH * 3);
                }
            }
            Item {   // сама рамка, обрезанная по виду
                x: win.view().x; y: win.view().y; width: win.view().width; height: win.view().height
                clip: true; z: 5; visible: band.on
                Rectangle {
                    x: band.r.x; y: band.r.y - win.view().contentY; width: band.r.width; height: band.r.height
                    color: Qt.alpha(Theme.sel, 0.2); border.width: 1; border.color: Theme.acc
                }
            }

            ListView {
                id: list
                opacity: cfg.view === "list" ? 1 : 0
                scale: cfg.view === "list" ? 1 : 0.97
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                interactive: false   // нажатие на пустом месте — рамке, прокрутка — колесом (ниже)
                visible: opacity > 0
                x: 4; y: 30; width: parent.width - 8; height: parent.height - 34
                clip: true; boundsBehavior: Flickable.StopAtBounds; keyNavigationEnabled: false
                model: win.items
                currentIndex: win.curIdx
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool pk: win.picked(index)
                    width: list.width; height: win.rowH
                    HoverHandler { id: rowHover }
                    Component.onCompleted: win.appear(row, index)
                    Rectangle {
                        anchors.fill: parent; radius: 5
                        color: row.pk ? Qt.alpha(Theme.sel, 0.38) : rowHover.hovered ? Qt.alpha(Theme.btn, 0.55) : "transparent"
                        border.width: row.index === win.curIdx && row.pk ? 1 : 0; border.color: Qt.alpha(Theme.acc, 0.5)
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Rectangle {   // полоска акцента слева у наведённой строки
                            x: 0; y: 5; width: 2; height: parent.height - 10; radius: 1; color: Theme.acc
                            opacity: rowHover.hovered || row.pk ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } }
                        }
                    }
                    Label { x: 10; width: win.rowFont + 10; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: win.rowFont + 1
                            text: win.glyph(row.modelData.name, row.modelData.dir); color: row.modelData.dir || rowHover.hovered ? Theme.acc : Theme.dim
                            scale: rowHover.hovered ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } } }
                    Label { id: nameL; x: 20 + win.rowFont + 6; width: list.width - 340 - win.rowFont; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle
                            font.pixelSize: win.rowFont; text: row.modelData.name; color: row.modelData.name.startsWith(".") ? Theme.dim : Theme.text }
                    Label { x: list.width - 324; width: 70; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                            font.pixelSize: win.rowFont - 1; color: Theme.faint; text: row.modelData.dir ? "папка" : win.ext(row.modelData.name) }
                    Label { x: list.width - 254; width: 100; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                            font.pixelSize: win.rowFont - 1; color: Theme.dim; text: row.modelData.dir ? "—" : win.human(row.modelData.size) }
                    Label { x: list.width - 154; width: 140; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                            font.pixelSize: win.rowFont - 1; color: Theme.dim; text: Qt.formatDateTime(row.modelData.mod, "dd.MM.yy hh:mm") }
                    Item { width: Math.min(row.width, nameL.x + nameL.contentWidth + 16); height: parent.height; Hit { idx: row.index } }   // правее имени — рамка
                }
            }

            GridView {
                id: grid
                opacity: cfg.view === "grid" ? 1 : 0
                scale: cfg.view === "grid" ? 1 : 0.97
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                interactive: false
                visible: opacity > 0
                x: 6; y: 32; width: parent.width - 12; height: parent.height - 36
                clip: true; boundsBehavior: Flickable.StopAtBounds; keyNavigationEnabled: false
                cellWidth: Math.max(win.cell, width / Math.max(1, Math.floor(width / win.cell))); cellHeight: win.cell + 30
                model: win.items
                currentIndex: win.curIdx
                delegate: Item {
                    id: cellItem
                    required property var modelData
                    required property int index
                    readonly property bool pk: win.picked(index)
                    readonly property bool img: !modelData.dir && win.isImg(modelData.name)
                    readonly property bool vid: !modelData.dir && win.isVid(modelData.name)
                    width: grid.cellWidth; height: grid.cellHeight
                    HoverHandler { id: cellHover }
                    Component.onCompleted: win.appear(cellItem, index)
                    Rectangle {
                        x: 3; y: 3; width: parent.width - 6; height: parent.height - 6; radius: 7
                        color: cellItem.pk ? Qt.alpha(Theme.sel, 0.38) : cellHover.hovered ? Qt.alpha(Theme.btn, 0.55) : "transparent"
                        border.width: cellItem.pk || cellHover.hovered ? 1 : 0
                        border.color: Qt.alpha(Theme.acc, cellItem.pk ? 0.55 : 0.25)
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }
                    Item {
                        id: icon
                        anchors.horizontalCenter: parent.horizontalCenter; y: 8
                        width: win.cell * 0.8; height: win.cell * 0.72
                        scale: cellHover.hovered ? 1.07 : 1
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Image {
                            id: pic
                            anchors.fill: parent; visible: status === Image.Ready; asynchronous: true; fillMode: Image.PreserveAspectFit
                            source: cellItem.img ? "file://" + cellItem.modelData.path : cellItem.vid ? win.thumb(cellItem.modelData.path, cellItem.modelData.mod) : ""
                            sourceSize.width: win.cell * 1.6; sourceSize.height: win.cell * 1.6
                        }
                        Rectangle {   // значок «видео» поверх кадра
                            visible: cellItem.vid && pic.visible; anchors.centerIn: parent; width: win.cell * 0.26; height: width; radius: width / 2
                            color: Qt.alpha(Theme.bg, 0.7); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.6)
                            Label { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; text: "▶"; font.pixelSize: parent.width * 0.45; color: Theme.light }
                        }
                        Label { anchors.centerIn: parent; visible: !pic.visible; font.pixelSize: win.cell * 0.42
                                text: win.glyph(cellItem.modelData.name, cellItem.modelData.dir); color: cellItem.modelData.dir ? Theme.acc : Theme.dim }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter; y: icon.y + icon.height + 4
                        width: parent.width - 12; horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideRight
                        font.family: Theme.mono; font.pixelSize: Math.max(10, win.rowFont - 1); textFormat: Text.PlainText
                        color: cellItem.modelData.name.startsWith(".") ? Theme.dim : Theme.text; text: cellItem.modelData.name
                    }
                    Hit { idx: cellItem.index }
                }
            }
        }
        Label { anchors.centerIn: parent; visible: fm.status === FolderListModel.Ready && win.items.length === 0; color: Theme.faint
                text: filter.text ? "ничего не найдено_" : win.inTrash ? "корзина пуста" : "пусто_ · сюда можно бросить файлы" }
    }

    // ══════ просмотр и свойства ══════
    Rectangle {
        id: preview
        visible: opacity > 0
        opacity: cfg.preview ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        x: win.area.width - width - 10 + (cfg.preview ? 0 : 40); y: 82; width: 300; height: listBox.height
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        radius: 8; color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
        clip: true
        readonly property var it: win.items[win.curIdx] || null
        readonly property string fp: it ? it.path : ""
        readonly property bool img: !!it && !it.dir && win.isImg(it.name)
        readonly property bool vid: !!it && !it.dir && win.isVid(it.name)
        property string txt: ""
        onFpChanged: { txt = ""; if (it && !it.dir && !img && win.isText(it.name) && it.size < 512000)
                           Theme.read(fp, s => { if (preview.fp === fp) preview.txt = s.split("\n").slice(0, 150).join("\n"); }); }
        Label { x: 14; y: 12; width: parent.width - 28; elide: Text.ElideMiddle; color: Theme.light; text: preview.it ? preview.it.name : "—" }
        Text {
            id: meta
            x: 14; y: 34; width: parent.width - 28; wrapMode: Text.WrapAnywhere
            font.family: Theme.mono; font.pixelSize: 11; color: Theme.dim; lineHeight: 1.25; textFormat: Text.PlainText
            text: {
                const it = preview.it;
                if (!it) return "";
                const l = win.info.split("\n");
                return it.dir ? "папка · " + (l[2] || "…") + " · объектов: " + (l[3] || "…") + "\n" + (l[0] || "")
                              : win.human(it.size) + " · " + (l[1] || win.ext(it.name)) + "\n" + (l[0] || "") + "\n" + Qt.formatDateTime(it.mod, "dd.MM.yyyy hh:mm");
            }
        }
        Image {
            visible: preview.img || preview.vid; x: 14; y: meta.y + meta.height + 12; width: parent.width - 28; height: parent.height - y - 14
            source: preview.img ? "file://" + preview.fp : preview.vid ? win.thumb(preview.fp, preview.it.mod) : ""
            fillMode: Image.PreserveAspectFit; asynchronous: true; verticalAlignment: Image.AlignTop
            sourceSize.width: 600
        }
        Text {
            visible: !preview.img && !preview.vid; x: 14; y: meta.y + meta.height + 12; width: parent.width - 28; height: parent.height - y - 14
            font.family: Theme.mono; font.pixelSize: 11; color: Theme.dim; textFormat: Text.PlainText; clip: true
            wrapMode: Text.NoWrap; text: preview.txt || (preview.it && preview.it.dir ? "Enter — открыть\nсредняя кнопка — во вкладке\nF4 — терминал здесь" : "")
        }
    }

    // ══════ строка состояния ══════
    Row {
        x: 200; y: win.area.height - 28; height: 22; spacing: 18
        Label { color: Theme.dim; font.pixelSize: 12; text: win.items.length + " объектов" +
                (win.sel.length ? " · выбрано " + win.sel.length + " · " + win.human(win.items.filter(x => win.sel.indexOf(x.path) >= 0 && !x.dir).reduce((a, x) => a + x.size, 0)) : "") }
        Label { color: Theme.dim; font.pixelSize: 12; visible: win.clip.paths.length > 0; text: (win.clip.op === "cut" ? " " : " ") + win.clip.paths.length + " в буфере" }
        Label { color: Theme.dim; font.pixelSize: 12; visible: win.free !== ""; text: "свободно " + win.free }
        Label { color: Theme.faint; font.pixelSize: 12; text: "масштаб " + (cfg.zoom + 1) + "/9" }
        Label { color: win.status.startsWith("⚠") ? Theme.red : Theme.light; font.pixelSize: 12; text: win.status; width: 460; elide: Text.ElideRight }
    }

    // ══════ меню: по файлу или по пустому месту ══════
    Pop {
        id: menu
        property string kind: "item"
        readonly property var it: win.items[win.curIdx] || null
        width: 320; height: mcol.implicitHeight + 28
        function at(k, x, y) { kind = k; this.x = Math.min(x, win.area.width - width - 10); this.y = Math.max(4, Math.min(y, win.area.height - height - 10)); open = true; mcol.forceActiveFocus(); }
        MouseArea { parent: win.area; anchors.fill: parent; visible: menu.open; z: 49; acceptedButtons: Qt.AllButtons; onPressed: menu.open = false }
        Column {
            id: mcol
            width: parent.width
            Keys.onEscapePressed: menu.open = false
            readonly property var sep: ["", "", null]
            Repeater {
                model: {
                    const it = menu.it, n = win.targets().length, q = Theme.quote;
                    if (menu.kind === "bg") return (win.undoStack.length ? [["\uf0e2", "отменить: " + win.undoStack[win.undoStack.length - 1].label, () => win.undo(), "Ctrl+Z"], mcol.sep] : []).concat([
                        ["", "создать папку", () => win.ask("mkdir"), "Ctrl+N"],
                        ["", "создать текстовый файл", () => win.ask("mkfile", "txt"), "Ctrl+Alt+N"],
                        ["", "создать заметку .md", () => win.ask("mkfile", "md")],
                        ["", "создать main.cpp", () => win.ask("mkfile", "cpp")],
                        ["", "создать main.py", () => win.ask("mkfile", "py")], mcol.sep,
                        ["", "вставить" + (win.clip.paths.length ? " (" + win.clip.paths.length + ")" : ""), () => win.paste(), "Ctrl+V"],
                        ["", "терминал здесь", () => win.terminal(), "F4"],
                        ["", "открыть папку в D3R Code", () => win.launch("d3r-code " + q(win.path))],
                        ["", win.marks.indexOf(win.path) >= 0 ? "убрать из закладок" : "в закладки", () => win.toggleMark(win.path), "Ctrl+B"], mcol.sep,
                        [cfg.view === "list" ? "" : "", cfg.view === "list" ? "вид: ячейки" : "вид: строчки", () => cfg.view = cfg.view === "list" ? "grid" : "list", cfg.view === "list" ? "Ctrl+2" : "Ctrl+1"],
                        ["", cfg.hidden ? "спрятать скрытые" : "показать скрытые", () => cfg.hidden = !cfg.hidden, "Ctrl+H"],
                        ["", "копировать путь папки", () => win.copyText(win.path)]]);
                    if (!it) return [];
                    if (win.inTrash) return [["", "восстановить", () => win.restore()], ["", "удалить навсегда", () => win.ask("delete"), "Shift+Del"]];
                    return [["", n > 1 ? "открыть все (" + n + ")" : "открыть", () => win.openTargets(), "Enter"]]
                        .concat(it.dir ? [["", "открыть во вкладке", () => win.newTab(it.path), "ср. кнопка"],
                                          ["", "терминал в этой папке", () => win.terminal(it.path)],
                                          ["", win.marks.indexOf(it.path) >= 0 ? "убрать из закладок" : "в закладки", () => win.toggleMark(it.path)]]
                                       : [["", "открыть с помощью…", () => win.openWith(it.path)]])
                        .concat([["", "в D3R Code", () => win.launch("d3r-code " + q(it.path))], mcol.sep,
                                 ["", "копировать", () => win.copyFiles("copy"), "Ctrl+C"],
                                 ["", "вырезать", () => win.copyFiles("cut"), "Ctrl+X"],
                                 ["", "вставить", () => win.paste(), "Ctrl+V"],
                                 ["", "дубликат", () => win.transfer(win.targets(), win.path, "cp"), "Ctrl+D"],
                                 ["", "переименовать", () => win.ask("rename", it.path), "F2"],
                                 ["", "копировать путь", () => win.copyText(win.targets().join("\n")), "Ctrl+Shift+C"], mcol.sep])
                        .concat(win.isArc(it.name) && !it.dir ? [["", "распаковать сюда", () => win.extract(it.path)]] : [])
                        .concat([["", "сжать в .zip", () => win.compress()],
                                 ["", "в корзину", () => win.trashPaths(win.targets()), "Del"],
                                 ["", "удалить навсегда", () => win.ask("delete"), "Shift+Del"]]);
                }
                Item {
                    required property var modelData
                    width: mcol.width; height: modelData[2] ? 26 : 9
                    Rectangle { visible: !parent.modelData[2]; y: 4; width: parent.width; height: 1; color: Qt.alpha(Theme.acc, 0.15) }
                    Rectangle {
                        visible: !!parent.modelData[2]; anchors.fill: parent; radius: 5
                        color: mm.containsMouse ? Qt.alpha(Theme.btn, 0.95) : "transparent"
                        Label { x: 8; width: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.dim; text: parent.parent.modelData[0] }
                        Label { x: 34; anchors.verticalCenter: parent.verticalCenter; text: parent.parent.modelData[1] }
                        Label { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 10; color: Theme.faint; text: parent.parent.modelData[3] || "" }
                        MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: { menu.open = false; parent.parent.modelData[2](); } }
                    }
                }
            }
        }
    }

    // ══════ открыть с помощью ══════
    Pop {
        id: withPop
        property string fp
        width: 440; height: Math.min(win.area.height - 60, 92 + Math.max(1, win.apps.length) * 30)
        x: (win.area.width - width) / 2; y: 40
        Keys.onEscapePressed: { open = false; pane.forceActiveFocus(); }
        Label { width: parent.width; elide: Text.ElideMiddle; color: Theme.light; text: "открыть «" + Theme.base(withPop.fp) + "»" }
        Label { y: 20; font.pixelSize: 11; color: Theme.faint; text: win.mime ? win.mime + " · ★ — по умолчанию" : "ищу программы…" }
        ListView {
            y: 46; width: parent.width; height: parent.height - 46; clip: true; boundsBehavior: Flickable.StopAtBounds
            model: win.apps
            delegate: Rectangle {
                required property var modelData
                readonly property bool def: Theme.base(modelData.file) === win.defApp
                width: ListView.view.width; height: 30; radius: 5
                color: am.containsMouse ? Qt.alpha(Theme.btn, 0.95) : "transparent"
                Label { x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; elide: Text.ElideRight
                        text: parent.modelData.name; color: parent.def ? Theme.light : Theme.text }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true
                            onClicked: { withPop.open = false; pane.forceActiveFocus(); win.launch("gio launch " + Theme.quote(parent.modelData.file) + " " + Theme.quote(withPop.fp)); } }
                HeadBtn { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; glyph: parent.def ? "★" : "☆"; on: parent.def; tip: "по умолчанию для " + win.mime
                          onClicked: Theme.exec("xdg-mime default " + Theme.quote(Theme.base(parent.modelData.file)) + " " + Theme.quote(win.mime), () => win.defApp = Theme.base(parent.modelData.file)) }
            }
        }
    }

    // ══════ спросить имя / подтвердить удаление ══════
    Pop {
        id: askPop
        width: 420; height: 128
        x: (win.area.width - width) / 2; y: 100
        Keys.onEscapePressed: { open = false; pane.forceActiveFocus(); }
        Keys.onReturnPressed: win.answer()
        Label { text: win.askMode === "rename" ? "новое имя" : win.askMode === "mkdir" ? "имя папки" : win.askMode === "mkfile" ? "имя файла" : "удалить навсегда: " + win.targets().length + " шт.?"; color: Theme.light }
        Field { id: askField; visible: win.askMode !== "delete"; y: 30; width: parent.width; onAccepted: win.answer(); onEscaped: { askPop.open = false; pane.forceActiveFocus(); } }
        Row {
            anchors.right: parent.right; anchors.bottom: parent.bottom; spacing: 8
            Btn { label: "отмена"; onClicked: { askPop.open = false; pane.forceActiveFocus(); } }
            Btn { label: win.askMode === "delete" ? "удалить" : "ок"; accent: true; onClicked: win.answer() }
        }
    }
}
