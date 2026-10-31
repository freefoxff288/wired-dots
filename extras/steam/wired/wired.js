// Wired: перекраска палитры Steam в сине-ночную (как обои Lain). Меняет цвета в CSS-правилах, картинки не трогает.
(() => {
  if (window.__wiredSteam) return; window.__wiredSteam = true;
  const done = new WeakSet();
  const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
  function hsl(r, g, b) {
    r /= 255; g /= 255; b /= 255;
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn;
    if (!d) return [0, 0, l];
    const s = d / (1 - Math.abs(2 * l - 1));
    let h = mx === r ? ((g - b) / d) % 6 : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [(h * 60 + 360) % 360, s, l];
  }
  function rgb(h, s, l) {
    const c = (1 - Math.abs(2 * l - 1)) * s, x = c * (1 - Math.abs((h / 60) % 2 - 1)), m = l - c / 2;
    const [r, g, b] = h < 60 ? [c, x, 0] : h < 120 ? [x, c, 0] : h < 180 ? [0, c, x] : h < 240 ? [0, x, c] : h < 300 ? [x, 0, c] : [c, 0, x];
    return [r, g, b].map(v => Math.round((v + m) * 255));
  }
  function map(r, g, b) {
    const [h, s, l] = hsl(r, g, b);
    if (l < 0.015) return [r, g, b];                                   // чистый чёрный оставляем
    if (s < 0.3 || (h > 185 && h < 235 && l < 0.3)) {                  // серые и сине-серые
      if (l < 0.5) return rgb(229, 0.66, clamp(l * 0.95, 0, 1));      // фоны → ночной синий (#171d25 → #0b1233)
      if (l > 0.96) return [230, 238, 255];                             // белый → холодный белый
      return rgb(220, 0.82, clamp(l + 0.05, 0, 0.92));                 // светлый текст → #c5dafd-подобный
    }
    if (h >= 185 && h < 235) return rgb(221, 0.9, clamp(l + 0.12, 0, 0.85)); // голубой Steam → акцент #6898f7
    if (h >= 70 && h < 160) return rgb(156, clamp(s * 0.7, 0, 0.55), clamp(l + 0.05, 0, 0.8)); // зелёный → мятный Wired
    return [r, g, b];
  }
  const RE = /#([0-9a-f]{8}|[0-9a-f]{6}|[0-9a-f]{3,4})\b|rgba?\(\s*([\d.]+)[\s,]+([\d.]+)[\s,]+([\d.]+)\s*(?:[,/]\s*([\d.]+%?))?\s*\)/gi;
  function fix(v) {
    return v.replace(RE, (m, hex, R, G, B, A) => {
      let r, g, b, a = 1;
      if (hex) {
        if (hex.length <= 4) hex = [...hex].map(c => c + c).join("");
        r = parseInt(hex.slice(0, 2), 16); g = parseInt(hex.slice(2, 4), 16); b = parseInt(hex.slice(4, 6), 16);
        if (hex.length === 8) a = parseInt(hex.slice(6, 8), 16) / 255;
      } else { r = +R; g = +G; b = +B; if (A !== undefined) a = A.endsWith("%") ? parseFloat(A) / 100 : +A; }
      const [x, y, z] = map(r, g, b);
      return a === 1 ? `rgb(${x}, ${y}, ${z})` : `rgba(${x}, ${y}, ${z}, ${+a.toFixed(3)})`;
    });
  }
  function walk(rules) {
    for (const r of rules) {
      if (r.cssRules && r.cssRules.length) walk(r.cssRules);
      const st = r.style; if (!st) continue;
      for (let i = 0; i < st.length; i++) {
        const n = st[i], v = st.getPropertyValue(n);
        if (!/#|rgb/i.test(v) || n.startsWith("--wired")) continue;
        const nv = fix(v);
        if (nv !== v) st.setProperty(n, nv, st.getPropertyPriority(n));
      }
    }
  }
  function sheet(s) {
    if (done.has(s)) return;
    try { walk(s.cssRules); done.add(s); } catch (e) { /* ещё грузится или чужой источник */ }
  }
  const all = () => { for (const s of document.styleSheets) sheet(s); };
  all();
  let q = 0;
  new MutationObserver(() => { if (!q) q = requestAnimationFrame(() => { q = 0; all(); }); }).observe(document.documentElement, { childList: true, subtree: true });
  document.addEventListener("load", e => { if (e.target.sheet) sheet(e.target.sheet); }, true);
})();
