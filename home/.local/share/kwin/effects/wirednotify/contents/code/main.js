"use strict";
// Wired: уведомления (и экранные индикаторы громкости/яркости) — «входящая передача»: вспышка, раскрытие из полоски, рывки помехи;
// закрытие — схлопывание как у ЭЛТ. Вместо встроенного Sliding Notifications.

function isNotify(w) { return w.notification || w.criticalNotification || w.onScreenDisplay; }

effects.windowAdded.connect(w => {
    if (effects.hasActiveFullScreenEffect || !isNotify(w)) return;
    const t = animationTime(1);
    w.wiredIn = animate({
        window: w,
        animations: [
            { type: Effect.Opacity,    from: 0,   to: 1, duration: 120 * t, curve: QEasingCurve.OutCubic },
            { type: Effect.Brightness, from: 2.6, to: 1, duration: 320 * t, curve: QEasingCurve.OutQuad },
            { type: Effect.Saturation, from: 0,   to: 1, duration: 340 * t, curve: QEasingCurve.InQuad },
            { type: Effect.Scale, from: { value1: 1.0, value2: 0.04 }, to: { value1: 1, value2: 1 }, duration: 220 * t, curve: QEasingCurve.OutBack },
            { type: Effect.Translation, from: { value1: 14, value2: 0 }, to: { value1: -8, value2: 0 }, duration: 45 * t, delay: 60 * t },
            { type: Effect.Translation, from: { value1: -8, value2: 0 }, to: { value1: 4, value2: 0 },  duration: 45 * t, delay: 105 * t },
            { type: Effect.Translation, from: { value1: 4, value2: 0 },  to: { value1: 0, value2: 0 },  duration: 60 * t, delay: 150 * t, curve: QEasingCurve.OutQuad }
        ]
    });
});

effects.windowClosed.connect(w => {
    if (effects.hasActiveFullScreenEffect || !isNotify(w) || !w.visible) return;
    if (w.wiredIn) { cancel(w.wiredIn); delete w.wiredIn; }
    const t = animationTime(1);
    animate({
        window: w,
        animations: [
            { type: Effect.Scale,      to: { value1: 1.05, value2: 0.0 }, duration: 200 * t, curve: QEasingCurve.InCubic },
            { type: Effect.Brightness, to: 3.0, duration: 190 * t, curve: QEasingCurve.InQuad },
            { type: Effect.Saturation, to: 0.2, duration: 190 * t },
            { type: Effect.Opacity,    to: 0,   duration: 220 * t, curve: QEasingCurve.InExpo }
        ]
    });
});
