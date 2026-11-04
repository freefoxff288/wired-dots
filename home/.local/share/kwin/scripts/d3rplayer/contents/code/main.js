// Хоткеи D3R: KWin сам не запускает программы, поэтому дёргает user-службы через systemd по D-Bus.
function unit(name) {
    return () => callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1", "org.freedesktop.systemd1.Manager",
                          "StartUnit", name, "replace");
}
registerShortcut("D3RPlayerToggle", "D3R Player: открыть/закрыть", "Meta+M", unit("d3r-player-toggle.service"));
registerShortcut("D3RNaviToggle", "navi: открыть/закрыть", "Alt+Space", unit("d3r-navi-toggle.service"));
registerShortcut("D3RMixerToggle", "D3R Mixer: звук и устройства", "Meta+S", unit("d3r-mixer-toggle.service"));
registerShortcut("D3RTermDrop", "D3R Term: выпадающий терминал", "F12", unit("d3r-term-drop-toggle.service"));
registerShortcut("D3RNetToggle", "D3R Net: Wi-Fi, VPN, Bluetooth", "Meta+N", unit("d3r-net-toggle.service"));
registerShortcut("D3RTasks", "D3R Tasks: диспетчер задач", "Ctrl+Shift+Esc", unit("d3r-tasks.service"));

// Курсор → d3r-feed (глаз на панели и шлейф курсора): клиенты Wayland не знают, где курсор, а KWin знает.
// Шлём не чаще ~30 раз в секунду и только если курсор сдвинулся.
let cursorDirty = true;
workspace.cursorPosChanged.connect(() => { cursorDirty = true; });
const cursorTick = new QTimer();
cursorTick.interval = 33;
cursorTick.timeout.connect(() => {
    if (!cursorDirty) return;
    cursorDirty = false;
    const p = workspace.cursorPos;
    callDBus("org.d3r.Feed", "/cursor", "org.d3r.Feed", "Set", Math.round(p.x), Math.round(p.y));
});
cursorTick.start();
