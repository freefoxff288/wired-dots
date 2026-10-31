// Хоткей для Wired Player: KWin сам не запускает программы, поэтому дёргает user-службу через systemd по D-Bus.
registerShortcut("WiredPlayerToggle", "Wired Player: открыть/закрыть", "Meta+M", () =>
    callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1", "org.freedesktop.systemd1.Manager",
             "StartUnit", "wired-player-toggle.service", "replace"));
