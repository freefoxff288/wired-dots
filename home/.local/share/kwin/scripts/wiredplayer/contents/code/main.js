// Хоткеи Wired: KWin сам не запускает программы, поэтому дёргает user-службы через systemd по D-Bus.
function unit(name) {
    return () => callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1", "org.freedesktop.systemd1.Manager",
                          "StartUnit", name, "replace");
}
registerShortcut("WiredPlayerToggle", "Wired Player: открыть/закрыть", "Meta+M", unit("wired-player-toggle.service"));
registerShortcut("WiredNaviToggle", "navi: открыть/закрыть", "Alt+Space", unit("wired-navi-toggle.service"));
registerShortcut("WiredMixerToggle", "Wired Mixer: звук и устройства", "Meta+S", unit("wired-mixer-toggle.service"));
registerShortcut("WiredTermDrop", "Wired Term: выпадающий терминал", "F12", unit("wired-term-drop-toggle.service"));

// Курсор → wired-feed (глаз на панели и шлейф курсора): клиенты Wayland не знают, где курсор, а KWin знает.
// Шлём не чаще ~30 раз в секунду и только если курсор сдвинулся.
let cursorDirty = true;
workspace.cursorPosChanged.connect(() => { cursorDirty = true; });
const cursorTick = new QTimer();
cursorTick.interval = 33;
cursorTick.timeout.connect(() => {
    if (!cursorDirty) return;
    cursorDirty = false;
    const p = workspace.cursorPos;
    callDBus("org.d3r.Wired", "/cursor", "org.d3r.Wired", "Set", Math.round(p.x), Math.round(p.y));
});
cursorTick.start();
