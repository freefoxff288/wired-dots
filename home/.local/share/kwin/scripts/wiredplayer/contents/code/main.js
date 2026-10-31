// Хоткеи Wired: KWin сам не запускает программы, поэтому дёргает user-службы через systemd по D-Bus.
function unit(name) {
    return () => callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1", "org.freedesktop.systemd1.Manager",
                          "StartUnit", name, "replace");
}
registerShortcut("WiredPlayerToggle", "Wired Player: открыть/закрыть", "Meta+M", unit("wired-player-toggle.service"));
registerShortcut("WiredNaviToggle", "navi: открыть/закрыть", "Meta+Space", unit("wired-navi-toggle.service"));
