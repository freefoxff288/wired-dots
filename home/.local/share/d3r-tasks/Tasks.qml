// D3R Tasks — диспетчер задач: процессор (всего и по ядрам), память, сеть, список процессов.
// Нагрузка процессов считается по разнице /proc/*/stat между замерами (как в top), а не средняя за жизнь, как у ps.
// Клавиши: Delete — завершить (SIGTERM), Shift+Delete — убить (SIGKILL), Ctrl+F — фильтр, Esc — сбросить фильтр,
// ↑/↓ — выбор, правая кнопка — меню. Хоткей Ctrl+Shift+Esc (KWin-скрипт d3rplayer → d3r-tasks.service).
import QtQuick
import "../d3r-ui"

AppWindow {
    id: win
    name: "tasks"
    width: 1100; height: 760

    // ── история для графиков (последние 60 замеров) ──
    readonly property int histN: 60
    property var cpuHist: []
    property var memHist: []
    property var netHist: []      // [вниз, вверх] байт/с
    property real cpu: 0          // %, всего
    property var cores: []        // % по ядрам
    property var mem: ({ total: 0, avail: 0, swapTotal: 0, swapFree: 0 })
    property real rx: 0
    property var gpu: null        // {name, util, used, total, temp, power} — если есть nvidia-smi
    property var gpuHist: []
    property real tx: 0

    // ── процессы ──
    property var procs: []        // [{pid, name, user, cpu, rss, threads, cmd}]
    property int selPid: -1
    property string sortBy: "cpu" // name | pid | user | cpu | rss
    property bool sortRev: true
    property bool mine: true      // только мои
    property string status: ""
    readonly property string me: Theme.home.split("/").pop()

    // предыдущий замер: для разницы времени процессора
    property var prevProc: ({})   // pid → utime+stime
    property real prevTotal: 0
    property var prevCores: []    // [[busy, total]]
    property var prevNet: null    // {rx, tx, t}

    function parse(o) {
        const sec = {};
        let cur = "";
        for (const l of o.split("\n")) {
            if (/^#\w/.test(l)) { cur = l.slice(1); sec[cur] = []; }   // «#раздел»; у nvidia-smi pmon заголовки «# gpu …» — это данные
            else if (cur && l.trim()) sec[cur].push(l);
        }
        // процессор: строка «cpu …» и «cpuN …»
        const jiff = l => { const f = l.trim().split(/\s+/).slice(1).map(Number); const idle = f[3] + (f[4] || 0); const tot = f.reduce((a, b) => a + b, 0); return [tot - idle, tot]; };
        const st = (sec.stat || []).map(jiff);
        if (!st.length) return;
        const [busy, total] = st[0];
        const dTotal = total - prevTotal;
        if (prevTotal && dTotal > 0) cpu = Math.max(0, Math.min(100, (busy - (prevCores[0] || [0])[0]) / dTotal * 100));
        cores = st.slice(1).map((c, i) => { const p = prevCores[i + 1]; return p && c[1] > p[1] ? (c[0] - p[0]) / (c[1] - p[1]) * 100 : 0; });
        prevCores = st;

        // память
        const m = {};
        for (const l of sec.mem || []) { const x = l.match(/^(\w+):\s+(\d+)/); if (x) m[x[1]] = +x[2] * 1024; }
        mem = { total: m.MemTotal || 0, avail: m.MemAvailable || 0, swapTotal: m.SwapTotal || 0, swapFree: m.SwapFree || 0 };

        // сеть: сумма по интерфейсам, кроме lo
        let r = 0, t = 0;
        for (const l of sec.net || []) {
            const [ifc, rest] = l.split(":"); if (!rest || ifc.trim() === "lo") continue;
            const f = rest.trim().split(/\s+/).map(Number); r += f[0]; t += f[8];
        }
        const now = Date.now();
        if (prevNet && now > prevNet.t) { rx = Math.max(0, (r - prevNet.rx) / (now - prevNet.t) * 1000); tx = Math.max(0, (t - prevNet.tx) / (now - prevNet.t) * 1000); }
        prevNet = { rx: r, tx: t, t: now };

        // процессы: пользователь и команда — из ps, время процессора и память — из /proc/*/stat
        const info = {};
        // ps выравнивает user пробелами — \s* перед командой
        for (const l of sec.ps || []) { const x = l.match(/^\s*(\d+)\s+(\S+)\s*(.*)$/); if (x) info[x[1]] = { user: x[2], cmd: x[3] }; }
        // видеокарта: всего — из --query-gpu, по процессам — из pmon (колонки ищем по заголовку: у драйверов они разные)
        const g = (sec.gpu || [])[0];
        if (g) { const f = g.split(",").map(x => x.trim()); gpu = { name: f[0], util: +f[1] || 0, used: +f[2] * 1048576, total: +f[3] * 1048576, temp: +f[4], power: +f[5] }; }
        const gp = {};   // pid → {sm, fb}
        let head = [];
        for (const l of sec.pmon || []) {
            const f = l.trim().split(/\s+/);
            if (l.startsWith("#")) { if (!head.length) head = f.slice(1); continue; }
            const v = k => f[head.indexOf(k)], pid = +v("pid");
            if (!pid) continue;
            const o = gp[pid] || (gp[pid] = { sm: 0, fb: 0 });
            o.sm += +v("sm") || 0; o.fb += (+v("fb") || 0) * 1048576;   // «-» — в этом замере не считал
        }
        const list = [], seen = {};
        for (const l of sec.pst || []) {
            const a = l.indexOf("("), b = l.lastIndexOf(")");   // имя в скобках может содержать пробелы и скобки
            if (a < 0 || b < a) continue;
            const pid = +l.slice(0, a), f = l.slice(b + 2).split(" ");
            const ppid = +f[1], cpuT = +f[11] + +f[12];
            if (pid === 2 || ppid === 2) continue;            // потоки ядра
            const i = info[pid] || { user: "?", cmd: "" };
            seen[pid] = cpuT;
            const prev = prevProc[pid];
            const exe = i.cmd.split(" ")[0].split("/").pop();
            const comm = l.slice(a + 1, b);   // ядро обрезает имя до 15 символов — тогда берём полное из команды
            const app = comm === "qml" && i.cmd.match(/\/share\/(d3r-[\w-]+)\//);   // приложения D3R — это qml с файлом из ~/.local/share/d3r-*
            list.push({ pid: pid, name: app ? app[1] : comm.length === 15 && exe.startsWith(comm) ? exe : comm, user: i.user,
                        cpu: prev !== undefined && dTotal > 0 ? Math.max(0, (cpuT - prev) / dTotal * 100) : 0,
                        rss: +f[21] * 4096,   // shortcut: страница 4 КБ (getconf PAGESIZE) — поправить, если перейти на ARM с 16К/64К
                        threads: +f[17], cmd: i.cmd,
                        gpu: gp[pid] ? gp[pid].sm : -1, vram: gp[pid] ? gp[pid].fb : -1 });
        }
        prevProc = seen; prevTotal = total;
        procs = list;

        cpuHist = cpuHist.concat([cpu]).slice(-histN);
        memHist = memHist.concat([mem.total ? (mem.total - mem.avail) / mem.total * 100 : 0]).slice(-histN);
        netHist = netHist.concat([[rx, tx]]).slice(-histN);
        if (gpu) gpuHist = gpuHist.concat([gpu.util]).slice(-histN);
    }
    function poll() {
        Theme.out("echo '#stat'; grep '^cpu' /proc/stat; echo '#mem'; grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo;" +
                  " echo '#net'; tail -n +3 /proc/net/dev; echo '#ps'; ps -eo pid=,user:32=,args=; echo '#pst'; cat /proc/[0-9]*/stat 2>/dev/null;" +
                  " if command -v nvidia-smi >/dev/null; then echo '#gpu'; nvidia-smi --query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader,nounits;" +
                  " echo '#pmon'; nvidia-smi pmon -c 1 -s um; fi", parse);
    }
    Timer { interval: 1500; running: true; repeat: true; triggeredOnStart: true; onTriggered: win.poll() }

    // ── видимый список: фильтр и сортировка ──
    readonly property var shown: {
        const f = filter.text.toLowerCase();
        const r = procs.filter(p => (!mine || p.user === me) && (!f || p.name.toLowerCase().indexOf(f) >= 0 || p.cmd.toLowerCase().indexOf(f) >= 0 || String(p.pid) === f));
        const k = sortBy, s = sortRev ? -1 : 1;
        return r.sort((a, b) => (typeof a[k] === "string" ? a[k].localeCompare(b[k]) : a[k] - b[k]) * s || a.pid - b.pid);
    }
    readonly property int selIdx: shown.findIndex(p => p.pid === selPid)
    readonly property var selProc: shown[selIdx] || null
    onShownChanged: { const y = list.contentY; Qt.callLater(() => list.contentY = Math.min(y, Math.max(0, list.contentHeight - list.height))); }   // новый массив не сбрасывает прокрутку
    function sortOn(k) { if (sortBy === k) sortRev = !sortRev; else { sortBy = k; sortRev = ["cpu", "rss", "gpu", "vram"].indexOf(k) >= 0; } }
    function move(d) { if (!shown.length) return; const i = Math.max(0, Math.min(shown.length - 1, (selIdx < 0 ? 0 : selIdx + d))); selPid = shown[i].pid; list.positionViewAtIndex(i, ListView.Contain); }

    function human(b) { const u = ["B", "KB", "MB", "GB", "TB"]; let i = 0; while (b >= 1024 && i < 4) { b /= 1024; i++; } return (i ? b.toFixed(b < 10 ? 1 : 0) : b) + " " + u[i]; }
    function signal(p, sig) {
        if (!p) return;
        const label = (sig === "KILL" ? "убит " : "завершён ") + p.name + " (" + p.pid + ")";
        status = label + "…";
        Theme.out("kill -" + sig + " " + p.pid, o => { win.status = o.trim() ? "⚠ " + o.trim().split("\n").pop().replace(/^.*kill:\s*/, "") : label; win.poll(); });
    }
    property var killAsk: null

    onAct: a => {   // сценарии для снимков и самопроверки
        if (a === "menu") Qt.callLater(() => { win.selPid = win.shown[0] ? win.shown[0].pid : -1; menu.at(400, 300); });
        if (a === "all") mine = false;
        if (a.startsWith("term:")) signal({ pid: +a.slice(5), name: "test" }, "TERM");
        if (a === "kill") killAsk = { pid: 1, name: "systemd" };
        if (a === "test") {
            prevTotal = 0; prevCores = []; prevProc = {};
            parse("#stat\ncpu 100 0 100 800 0 0 0 0\ncpu0 50 0 50 400 0 0 0 0\n#mem\nMemTotal: 1000 kB\nMemAvailable: 250 kB\n#net\n eth0: 1000 0 0 0 0 0 0 0 500 0 0 0 0 0 0 0\n#ps\n  42 d3r /usr/bin/my app --x\n#pst\n42 (my (app)) S 1 1 1 0 -1 0 0 0 0 0 10 10 0 0 20 0 3 0 1 0 100\n");
            parse("#stat\ncpu 200 0 200 1600 0 0 0 0\ncpu0 150 0 50 500 0 0 0 0\n#mem\nMemTotal: 1000 kB\nMemAvailable: 250 kB\n#net\n eth0: 1000 0 0 0 0 0 0 0 500 0 0 0 0 0 0 0\n#ps\n  42 d3r                    /usr/bin/my app --x\n#pst\n42 (my (app)) S 1 1 1 0 -1 0 0 0 0 0 60 30 0 0 20 0 3 0 1 0 100\n");
            console.assert(Math.abs(cpu - 20) < 0.01, "cpu total " + cpu);                 // занято +200 из +1000
            console.assert(Math.abs(cores[0] - 50) < 0.01, "core0 " + cores[0]);            // +100 из +200
            console.assert(procs.length === 1 && procs[0].name === "my (app)" && Math.abs(procs[0].cpu - 7) < 0.01, "proc " + JSON.stringify(procs[0]));   // +70 из +1000
            console.assert(procs[0].cmd === "/usr/bin/my app --x", "cmd " + JSON.stringify(procs[0].cmd));
            console.assert(procs[0].rss === 100 * 4096 && procs[0].threads === 3 && procs[0].user === "d3r", "proc fields");
            console.assert(Math.abs(memHist[memHist.length - 1] - 75) < 0.01, "mem");
            parse("#stat\ncpu 300 0 300 2400 0 0 0 0\n#ps\n  42 d3r /usr/bin/my\n#pst\n42 (my) S 1 1 1 0 -1 0 0 0 0 0 60 30 0 0 20 0 3 0 1 0 100\n" +
                  "#gpu\nNVIDIA GeForce RTX 3060, 38, 762, 12288, 51, 34.33\n#pmon\n# gpu pid type sm mem enc dec jpg ofa fb ccpm command\n# Idx # C/G % % % % % % MB MB name\n    0 42 C+G 12 3 - - - - 187 0 my\n");
            console.assert(gpu.util === 38 && gpu.total === 12288 * 1048576 && gpu.temp === 51, "gpu total " + JSON.stringify(gpu));
            console.assert(procs[0].gpu === 12 && procs[0].vram === 187 * 1048576, "gpu proc " + JSON.stringify(procs[0]));
            console.log("TASKS TEST OK");
        }
    }

    // ══════ графики сверху ══════
    component Graph: Rectangle {   // карточка: заголовок, крупное значение, график истории
        id: g
        property string title; property string value; property string sub
        property var hist: []; property var hist2: []; property real peak: 100
        width: 240; height: 120; radius: 8
        color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
        Label { x: 12; y: 8; text: g.title; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim }
        Label { x: 12; y: 26; text: g.value; font.pixelSize: 22; font.bold: true; color: Theme.light }
        Label { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; text: g.sub; font.pixelSize: 11; color: Theme.faint }
        Canvas {
            id: cv
            x: 8; y: 58; width: parent.width - 16; height: parent.height - 64
            onPaint: {
                const c = getContext("2d"), W = width, H = height;
                c.reset();
                const line = (h, col, fill) => {
                    if (h.length < 2) return;
                    const top = Math.max(g.peak, ...h, 1e-9);
                    c.beginPath();
                    h.forEach((v, i) => { const x = W - (h.length - 1 - i) * W / (win.histN - 1), y = H - v / top * (H - 2) - 1; i ? c.lineTo(x, y) : c.moveTo(x, y); });
                    c.strokeStyle = col; c.lineWidth = 1.5; c.stroke();
                    if (fill) { c.lineTo(W, H); c.lineTo(W - (h.length - 1) * W / (win.histN - 1), H); c.closePath(); c.fillStyle = Qt.alpha(col, 0.15); c.fill(); }
                };
                c.strokeStyle = Qt.alpha(Theme.acc, 0.1); c.lineWidth = 1;
                for (let i = 1; i < 4; i++) { c.beginPath(); c.moveTo(0, H * i / 4); c.lineTo(W, H * i / 4); c.stroke(); }
                line(g.hist, Theme.acc, true);
                line(g.hist2, Theme.green, false);
            }
            Connections { target: g; function onHistChanged() { cv.requestPaint(); } }
        }
    }
    Row {
        id: cards
        x: 12; y: 12; spacing: 12
        readonly property int n: win.gpu ? 5 : 4
        readonly property real cw: (win.area.width - 24 - (n - 1) * 12) / n
        Graph { width: cards.cw; title: "ПРОЦЕССОР"; value: win.cpu.toFixed(0) + "%"; sub: win.cores.length + " ядер"; hist: win.cpuHist }
        Graph { width: cards.cw; title: "ПАМЯТЬ"; value: win.human(win.mem.total - win.mem.avail); sub: "из " + win.human(win.mem.total); hist: win.memHist }
        Graph {
            visible: !!win.gpu; width: cards.cw; title: "ВИДЕОКАРТА"; hist: win.gpuHist
            value: win.gpu ? win.gpu.util + "% · " + win.human(win.gpu.used) : ""
            sub: win.gpu ? win.gpu.temp + "°C · " + Math.round(win.gpu.power) + " W" : ""
        }
        Graph {
            width: cards.cw; title: "СЕТЬ"; value: "↓ " + win.human(win.rx) + "/s"; sub: "↑ " + win.human(win.tx) + "/s"
            hist: win.netHist.map(x => x[0]); hist2: win.netHist.map(x => x[1]); peak: 1024
        }
        Rectangle {   // ядра: столбики
            width: cards.cw; height: 120; radius: 8
            color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
            Label { x: 12; y: 8; text: "ЯДРА"; font.pixelSize: 11; font.letterSpacing: 2; color: Theme.dim }
            Label { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; font.pixelSize: 11; color: Theme.faint
                    text: win.mem.swapTotal ? "swap " + win.human(win.mem.swapTotal - win.mem.swapFree) : "" }
            Row {
                id: coreRow
                x: 12; y: 32; height: 78; spacing: 3
                readonly property real bw: Math.max(3, (cards.cw - 24 - (win.cores.length - 1) * 3) / Math.max(1, win.cores.length))
                Repeater {
                    model: win.cores
                    Rectangle {
                        required property real modelData
                        width: coreRow.bw; height: coreRow.height; radius: 2; color: Qt.alpha(Theme.acc, 0.12)
                        Rectangle {
                            anchors.bottom: parent.bottom; width: parent.width; radius: 2
                            height: Math.max(1, parent.height * parent.modelData / 100)
                            color: parent.modelData > 85 ? Theme.red : parent.modelData > 50 ? Theme.yellow : Theme.acc
                            Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }
        }
    }

    // ══════ панель над списком ══════
    Row {
        id: bar
        x: 12; y: 144; height: 30; spacing: 10
        Field { id: filter; width: 260; height: 30; hint: " имя, команда или pid"; onEscaped: { text = ""; list.forceActiveFocus(); } onAccepted: list.forceActiveFocus() }
        Chips { anchors.verticalCenter: parent.verticalCenter; options: [[true, "мои"], [false, "все"]]; value: win.mine; onPicked: v => win.mine = v }
        Label { height: 30; color: Theme.dim; font.pixelSize: 12; text: win.shown.length + " процессов" }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 12; y: 144; spacing: 8
        Btn { label: "завершить"; enabled: !!win.selProc; onClicked: win.signal(win.selProc, "TERM") }
        Btn { label: "убить"; enabled: !!win.selProc; onClicked: win.killAsk = win.selProc }
    }

    // ══════ список процессов ══════
    Rectangle {
        id: box
        x: 12; y: 184; width: win.area.width - 24; height: win.area.height - y - 36
        radius: 8; color: Qt.alpha(Theme.panel, 0.6); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.15)
        readonly property var cols: [["name", "имя", 200], ["pid", "pid", 64], ["user", "пользователь", 110], ["cpu", "цп %", 64], ["rss", "память", 84], ["gpu", "гп %", 56], ["vram", "видеопамять", 96], ["cmd", "команда", 0]]
        function colX(i) { let x = 12; for (let j = 0; j < i; j++) x += cols[j][2] + 12; return x; }
        Repeater {
            model: box.cols
            Label {
                required property var modelData
                required property int index
                x: box.colX(index); y: 8; width: modelData[2] || 200
                horizontalAlignment: index >= 3 && index <= 6 ? Text.AlignRight : Text.AlignLeft
                font.pixelSize: 11; color: win.sortBy === modelData[0] ? Theme.light : Theme.faint
                text: modelData[1] + (win.sortBy === modelData[0] ? (win.sortRev ? " ▾" : " ▴") : "")
                MouseArea { anchors.fill: parent; enabled: parent.modelData[0] !== "cmd"; cursorShape: Qt.PointingHandCursor; onClicked: win.sortOn(parent.modelData[0]) }
            }
        }
        ListView {
            id: list
            x: 4; y: 30; width: parent.width - 8; height: parent.height - 34
            clip: true; focus: true; boundsBehavior: Flickable.StopAtBounds
            model: win.shown
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Down) win.move(1);
                else if (e.key === Qt.Key_Up) win.move(-1);
                else if (e.key === Qt.Key_PageDown) win.move(10);
                else if (e.key === Qt.Key_PageUp) win.move(-10);
                else if (e.key === Qt.Key_Delete) (e.modifiers & Qt.ShiftModifier) ? win.killAsk = win.selProc : win.signal(win.selProc, "TERM");
                else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_F) filter.input.forceActiveFocus();
                else if (e.key === Qt.Key_Escape) filter.text = "";
                else if (e.key === Qt.Key_Menu) menu.at(400, 300);
                else return;
                e.accepted = true;
            }
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool on: modelData.pid === win.selPid
                width: list.width; height: 28
                HoverHandler { id: hv }
                Rectangle {
                    anchors.fill: parent; radius: 5
                    color: row.on ? Qt.alpha(Theme.sel, 0.38) : hv.hovered ? Qt.alpha(Theme.btn, 0.55) : "transparent"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Rectangle { y: 5; width: 2; height: parent.height - 10; radius: 1; color: Theme.acc
                                opacity: row.on || hv.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                }
                Rectangle {   // фон-«термометр» нагрузки за колонкой ЦП
                    x: box.colX(3) - 4; y: 4; height: parent.height - 8; radius: 3
                    width: Math.min(1, row.modelData.cpu / 100) * (box.cols[3][2] + 8); color: Qt.alpha(row.modelData.cpu > 50 ? Theme.red : Theme.acc, 0.25)
                }
                Label { x: box.colX(0) - 4; width: box.cols[0][2]; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                        text: row.modelData.name; color: row.modelData.user === win.me ? Theme.text : Theme.dim }
                Label { x: box.colX(1) - 4; width: box.cols[1][2]; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 12; color: Theme.dim; text: row.modelData.pid }
                Label { x: box.colX(2) - 4; width: box.cols[2][2]; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 12; elide: Text.ElideRight; color: Theme.dim; text: row.modelData.user }
                Label { x: box.colX(3) - 4; width: box.cols[3][2]; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; font.pixelSize: 12
                        color: row.modelData.cpu > 50 ? Theme.red : row.modelData.cpu > 5 ? Theme.light : Theme.dim; text: row.modelData.cpu.toFixed(1) }
                Label { x: box.colX(4) - 4; width: box.cols[4][2]; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; font.pixelSize: 12
                        color: row.modelData.rss > 1e9 ? Theme.light : Theme.dim; text: win.human(row.modelData.rss) }
                Label { x: box.colX(5) - 4; width: box.cols[5][2]; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; font.pixelSize: 12
                        color: row.modelData.gpu > 30 ? Theme.red : row.modelData.gpu > 0 ? Theme.light : Theme.faint
                        text: row.modelData.gpu < 0 ? "—" : row.modelData.gpu }
                Label { x: box.colX(6) - 4; width: box.cols[6][2]; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; font.pixelSize: 12
                        color: row.modelData.vram > 1e9 ? Theme.light : row.modelData.vram >= 0 ? Theme.dim : Theme.faint
                        text: row.modelData.vram < 0 ? "—" : win.human(row.modelData.vram) }
                Label { x: box.colX(7) - 4; width: list.width - x - 8; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                        font.pixelSize: 11; color: Theme.faint; text: row.modelData.cmd }
                MouseArea {
                    anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => {
                        win.selPid = row.modelData.pid; list.forceActiveFocus();
                        if (m.button === Qt.RightButton) { const p = mapToItem(win.area, m.x, m.y); menu.at(p.x, p.y); }
                    }
                }
            }
        }
    }

    // ══════ строка состояния ══════
    Label { x: 14; y: win.area.height - 28; height: 22; font.pixelSize: 12; color: win.status.startsWith("⚠") ? Theme.red : Theme.light; text: win.status
            width: win.area.width - 28; elide: Text.ElideRight }

    // ══════ меню процесса ══════
    Pop {
        id: menu
        width: 280; height: mcol.implicitHeight + 28
        function at(x, y) { if (!win.selProc) return; this.x = Math.min(x, win.area.width - width - 10); this.y = Math.max(4, Math.min(y, win.area.height - height - 10)); open = true; mcol.forceActiveFocus(); }
        MouseArea { parent: win.area; anchors.fill: parent; visible: menu.open; z: 49; acceptedButtons: Qt.AllButtons; onPressed: menu.open = false }
        Column {
            id: mcol
            width: parent.width
            Keys.onEscapePressed: menu.open = false
            Label { width: parent.width; height: 26; elide: Text.ElideRight; color: Theme.light; text: win.selProc ? win.selProc.name + " · " + win.selProc.pid + " · потоков " + win.selProc.threads : "" }
            Repeater {
                model: [["", "завершить", () => win.signal(win.selProc, "TERM"), "Del"],
                        ["", "убить", () => win.killAsk = win.selProc, "Shift+Del"],
                        ["", "приостановить", () => win.signal(win.selProc, "STOP"), ""],
                        ["", "продолжить", () => win.signal(win.selProc, "CONT"), ""],
                        ["", "папка программы", () => Theme.exec("d=$(dirname \"$(readlink /proc/" + win.selProc.pid + "/exe)\") && [ -d \"$d\" ] && setsid -f d3r-files \"$d\" >/dev/null 2>&1"), ""],
                        ["", "копировать команду", () => { clipHelper.text = win.selProc.cmd; clipHelper.selectAll(); clipHelper.copy(); win.status = "команда в буфере"; }, ""]]
                Rectangle {
                    required property var modelData
                    width: mcol.width; height: 28; radius: 5
                    color: mm.containsMouse ? Qt.alpha(Theme.btn, 0.95) : "transparent"
                    Label { x: 8; width: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.dim; text: parent.modelData[0] }
                    Label { x: 34; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData[1] }
                    Label { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 10; color: Theme.faint; text: parent.modelData[3] }
                    MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: { menu.open = false; parent.modelData[2](); } }
                }
            }
        }
    }
    TextEdit { id: clipHelper; visible: false }

    // ══════ подтверждение «убить» ══════
    Pop {
        id: killPop
        open: win.killAsk !== null
        width: 420; height: 120
        x: (win.area.width - width) / 2; y: 200
        onOpenChanged: if (open) forceActiveFocus()
        Keys.onEscapePressed: win.killAsk = null
        Keys.onReturnPressed: { win.signal(win.killAsk, "KILL"); win.killAsk = null; }
        Label { width: parent.width; elide: Text.ElideRight; color: Theme.light
                text: win.killAsk ? "убить " + win.killAsk.name + " (" + win.killAsk.pid + ")?" : "" }
        Label { y: 24; font.pixelSize: 11; color: Theme.faint; text: "SIGKILL — несохранённое пропадёт" }
        Row {
            anchors.right: parent.right; anchors.bottom: parent.bottom; spacing: 8
            Btn { label: "отмена"; onClicked: { win.killAsk = null; list.forceActiveFocus(); } }
            Btn { label: "убить"; accent: true; onClicked: { win.signal(win.killAsk, "KILL"); win.killAsk = null; list.forceActiveFocus(); } }
        }
    }
}
