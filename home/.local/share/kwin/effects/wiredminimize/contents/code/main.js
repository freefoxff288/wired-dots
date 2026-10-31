"use strict";
// Wired: сворачивание — «выключение ЭЛТ» (вспышка, обесцвечивание, схлопывание в полоску, улёт в значок на панели),
// разворачивание — обратный «приём сигнала» с рывками помехи. Каркас — как у встроенного эффекта Squash.
// Все анимации длятся весь отрезок (иначе по окончании короткой KWin вернёт окну исходный вид), этапы задаются кривыми.

const D = () => animationTime(320);

function geo(w) {
    const icon = w.iconGeometry, win = w.geometry;
    if (icon.width == 0 || icon.height == 0) return null;   // нет значка на панели — не анимируем
    return {
        win: win,
        icon: icon,
        dx: icon.x - win.x - (win.width - icon.width) / 2,
        dy: icon.y - win.y - (win.height - icon.height) / 2
    };
}

function jitter(d, delay, sign) {
    return [
        { type: Effect.Translation, from: { value1: 0, value2: 0 },          to: { value1: 16 * sign, value2: 0 },  duration: d * 0.12, delay: delay },
        { type: Effect.Translation, from: { value1: 16 * sign, value2: 0 },  to: { value1: -9 * sign, value2: 0 }, duration: d * 0.12, delay: delay + d * 0.12 },
        { type: Effect.Translation, from: { value1: -9 * sign, value2: 0 },  to: { value1: 0, value2: 0 },         duration: d * 0.14, delay: delay + d * 0.24, curve: QEasingCurve.OutQuad }
    ];
}

function minimized(w) {
    if (effects.hasActiveFullScreenEffect) return;
    const g = geo(w); if (!g) return;
    if (w.wiredRestore) { if (redirect(w.wiredRestore, Effect.Backward)) return; cancel(w.wiredRestore); delete w.wiredRestore; }
    if (w.wiredMin) { if (redirect(w.wiredMin, Effect.Forward)) return; cancel(w.wiredMin); }
    const d = D();
    w.setData(Effect.WindowForceBlurRole, true);
    w.wiredMin = animate({
        window: w, duration: d, keepAlive: false,
        animations: [
            // сначала окно схлопывается по высоте в полоску…
            { type: Effect.Scale, from: { value1: 1, value2: 1 }, to: { value1: 1, value2: 0.012 }, curve: QEasingCurve.OutExpo },
            // …потом полоска сжимается до значка и улетает в панель
            { type: Effect.Size, from: { value1: g.win.width, value2: g.win.height }, to: { value1: g.icon.width, value2: g.win.height }, curve: QEasingCurve.InCubic },
            { type: Effect.Translation, from: { value1: 0, value2: 0 }, to: { value1: g.dx, value2: g.dy }, curve: QEasingCurve.InCubic },
            { type: Effect.Brightness, from: 1, to: 3.0, curve: QEasingCurve.OutQuad },
            { type: Effect.Saturation, from: 1, to: 0.1, curve: QEasingCurve.OutQuad },
            { type: Effect.Opacity, from: 1, to: 0, curve: QEasingCurve.InExpo }
        ].concat(jitter(d, 0, 1))
    });
}

function unminimized(w) {
    if (effects.hasActiveFullScreenEffect) return;
    const g = geo(w); if (!g) return;
    if (w.wiredMin) { if (redirect(w.wiredMin, Effect.Backward)) return; cancel(w.wiredMin); delete w.wiredMin; }
    if (w.wiredRestore) { if (redirect(w.wiredRestore, Effect.Forward)) return; cancel(w.wiredRestore); }
    const d = D();
    w.setData(Effect.WindowForceBlurRole, true);
    w.wiredRestore = animate({
        window: w, duration: d, keepAlive: false,
        animations: [
            // полоска вылетает из значка и растягивается в ширину…
            { type: Effect.Translation, from: { value1: g.dx, value2: g.dy }, to: { value1: 0, value2: 0 }, curve: QEasingCurve.OutCubic },
            { type: Effect.Size, from: { value1: g.icon.width, value2: g.win.height }, to: { value1: g.win.width, value2: g.win.height }, curve: QEasingCurve.OutCubic },
            // …и в конце раскрывается в окно
            { type: Effect.Scale, from: { value1: 1, value2: 0.012 }, to: { value1: 1, value2: 1 }, curve: QEasingCurve.InExpo },
            { type: Effect.Brightness, from: 3.0, to: 1, curve: QEasingCurve.InQuad },
            { type: Effect.Saturation, from: 0.1, to: 1, curve: QEasingCurve.InQuad },
            { type: Effect.Opacity, from: 0, to: 1, curve: QEasingCurve.OutExpo }
        ].concat(jitter(d, d * 0.62, -1))
    });
}

function track(w) {
    w.minimizedChanged.connect(() => w.minimized ? minimized(w) : unminimized(w));
}

effect.animationEnded.connect(w => w.setData(Effect.WindowForceBlurRole, null));
effects.windowAdded.connect(track);
for (const w of effects.stackingOrder) track(w);
