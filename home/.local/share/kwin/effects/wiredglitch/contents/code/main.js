"use strict";
// Wired: открытие окна — «подключение сигнала» (вспышка, из ч/б в цвет, рывки помехи),
// закрытие — «послесвечение» (бледный призрак окна), затем «выключение ЭЛТ» (схлопывание в полоску).
// Какие окна анимировать — та же логика, что у встроенного эффекта Scale.

const blacklist = {
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],
    "ksplashqml ksplashqml": [],
    "spectacle org.kde.spectacle": ["region-editor"],
};

function animated(w) {
    if (w.windowClass == "plasmashell plasmashell" || w.windowClass == "plasmashell org.kde.plasmashell")
        return w.hasDecoration;
    const tags = blacklist[w.windowClass];
    if (tags && (tags.length === 0 || tags.includes(w.tag))) return false;
    if (w.hasDecoration) return true;
    if (w.popupWindow || w.lockScreen || w.outline || !w.managed) return false;
    return w.normalWindow || w.dialog;
}

function forceRoles(w, on) {
    w.setData(Effect.WindowForceBackgroundContrastRole, on ? true : null);
    w.setData(Effect.WindowForceBlurRole, on ? true : null);
}

effect.animationEnded.connect(w => forceRoles(w, false));

effects.windowAdded.connect(w => {
    if (effects.hasActiveFullScreenEffect || !animated(w) || !w.visible) return;
    if (effect.isGrabbed(w, Effect.WindowAddedGrabRole)) return;
    forceRoles(w, true);
    const t = animationTime(1);   // учитываем ползунок «скорость анимации»
    w.wiredIn = animate({
        window: w,
        animations: [
            { type: Effect.Opacity,    from: 0,   to: 1, duration: 170 * t, curve: QEasingCurve.OutCubic },
            { type: Effect.Brightness, from: 2.4, to: 1, duration: 260 * t, curve: QEasingCurve.OutQuad },
            { type: Effect.Saturation, from: 0,   to: 1, duration: 320 * t, curve: QEasingCurve.InQuad },
            { type: Effect.Scale, from: { value1: 1.0, value2: 0.92 }, to: { value1: 1, value2: 1 }, duration: 160 * t, curve: QEasingCurve.OutBack },
            // рывки помехи
            { type: Effect.Translation, from: { value1: 18, value2: 0 },  to: { value1: -11, value2: 0 }, duration: 45 * t },
            { type: Effect.Translation, from: { value1: -11, value2: 0 }, to: { value1: 6, value2: 0 },   duration: 45 * t, delay: 45 * t },
            { type: Effect.Translation, from: { value1: 6, value2: 0 },   to: { value1: 0, value2: 0 },   duration: 60 * t, delay: 90 * t, curve: QEasingCurve.OutQuad }
        ]
    });
});

effects.windowClosed.connect(w => {
    if (effects.hasActiveFullScreenEffect || !animated(w)) return;
    if (!w.visible || w.skipsCloseAnimation) return;
    if (effect.isGrabbed(w, Effect.WindowClosedGrabRole)) return;
    if (w.wiredIn) { cancel(w.wiredIn); delete w.wiredIn; }
    forceRoles(w, true);
    const t = animationTime(1);
    // сначала «послесвечение люминофора»: бледный полупрозрачный призрак окна, потом схлопывание как у ЭЛТ
    w.wiredOut = animate({
        window: w,
        animations: [
            { type: Effect.Saturation, to: 0.0, duration: 380 * t, curve: QEasingCurve.OutExpo },
            { type: Effect.Opacity,    to: 0.5, duration: 380 * t, curve: QEasingCurve.OutExpo },
            { type: Effect.Brightness, to: 3.0, duration: 380 * t, curve: QEasingCurve.InQuad },
            { type: Effect.Scale,      to: { value1: 1.04, value2: 0.0 }, duration: 230 * t, delay: 150 * t, curve: QEasingCurve.InCubic },
            { type: Effect.Opacity,    to: 0,   duration: 380 * t, curve: QEasingCurve.InExpo }
        ]
    });
});

effects.windowDataChanged.connect((w, role) => {
    const anim = role == Effect.WindowAddedGrabRole ? "wiredIn" : role == Effect.WindowClosedGrabRole ? "wiredOut" : null;
    if (anim && w[anim] && effect.isGrabbed(w, role)) { cancel(w[anim]); delete w[anim]; forceRoles(w, false); }
});
