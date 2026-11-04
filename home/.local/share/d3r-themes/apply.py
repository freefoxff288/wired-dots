#!/usr/bin/env python3
# Применяет тему D3R ко всему рабочему столу. Тема — id в ~/.config/d3r-theme (его пишут d3r-theme, терминал, браузер;
# служба d3r-theme.path видит изменение и запускает этот скрипт).
# Синие цвета D3R перекрашиваются: точные цвета палитры → цвета палитры темы, остальные синие оттенки → тот же
# оттенок в цвете темы (hue/sat). Источники — шаблоны в templates/ (снимок синей темы); живые файлы перезаписываются.
import colorsys, json, os, re, subprocess, time

H = os.path.expanduser("~")
D = os.path.dirname(os.path.abspath(__file__))
THEMES = json.loads(re.search(r"\[.*\]", open(f"{D}/themes.js").read(), re.S).group(0))
D3R = THEMES[0]
KEYS = ["bg", "panel", "head", "btn", "text", "dim", "acc", "light", "sel"]


def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def hx(c): return "#%02x%02x%02x" % c


def recolor(c, t):
    """Цвет D3R → цвет темы t. Не синие (красный, жёлтый, зелёный статусов) не трогаем."""
    if t is D3R: return c
    for k in KEYS:
        if rgb(D3R[k]) == c: return rgb(t[k])
    h, l, s = colorsys.rgb_to_hls(*(v / 255 for v in c))
    if not (0.55 <= h <= 0.70 and s > 0.2): return c
    r, g, b = colorsys.hls_to_rgb(t["hue"] / 360, l, s * t["sat"])
    return tuple(round(v * 255) for v in (r, g, b))


def sub_hex(text, t): return re.sub(r"#[0-9a-fA-F]{6}\b", lambda m: hx(recolor(rgb(m.group(0).lower()), t)), text)
def sub_triplets(text, t):   # 12,20,56 — так цвета пишут Plasma и Konsole
    return re.sub(r"(?<![\d.])(\d{1,3}),(\d{1,3}),(\d{1,3})(?![\d.])",
                  lambda m: ",".join(map(str, recolor(tuple(map(int, m.groups())), t))), text)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    old = open(path).read() if os.path.exists(path) else None
    if old != text: open(path, "w").write(text)


def hsl(h, s, l): return hx(tuple(round(v * 255) for v in colorsys.hls_to_rgb((h % 360) / 360, l, max(0, min(1, s)))))


def syntax_theme(t):
    """Тема подсветки кода (KSyntaxHighlighting) для D3R Code: оттенки — повороты от цвета темы, чтобы
    ключевые слова, функции, строки и числа различались, но оставались в палитре."""
    # палитра как в Visual Studio (тёмная): у каждой роли свой цвет; фон, выделение и поля — от темы рабочего стола
    kw, flow, fn, var, typ, sg, nm, mac, pp, com, op, esc = ("#569cd6", "#d8a0df", "#dcdcaa", "#9cdcfe", "#4ec9b0", "#d69d85",
                                                          "#b5cea8", "#beb7ff", "#9b9b9b", "#57a64a", "#b4b4b4", "#ffd68f")
    st = lambda col, **f: {"text-color": col, "selected-text-color": col, **f}
    styles = {
        "Normal": st("#dcdcdc"), "Keyword": st(kw), "ControlFlow": st(flow),
        "Function": st(fn), "BuiltIn": st(typ), "Variable": st(var), "Operator": st(op),
        "DataType": st(kw), "Extension": st(typ), "Preprocessor": st(pp), "Import": st(sg),
        "Attribute": st(typ), "String": st(sg), "VerbatimString": st(sg), "SpecialString": st(esc),
        "Char": st(sg), "SpecialChar": st(esc), "DecVal": st(nm), "BaseN": st(nm), "Float": st(nm), "Constant": st(mac),
        "Comment": st(com, italic=True), "Documentation": st("#608b4e", italic=True), "Annotation": st("#608b4e"),
        "CommentVar": st("#9cdcfe", italic=True), "RegionMarker": st(pp), "Information": st(var),
        "Warning": st("#e8b85e"), "Alert": st("#e8607e", bold=True), "Error": st("#e8607e", underline=True), "Others": st(typ),
    }
    ed = {"BackgroundColor": t["bg"], "TextSelection": t["sel"], "CurrentLine": t["panel"], "SearchHighlight": t["btn"],
          "ReplaceHighlight": t["btn"], "BracketMatching": t["btn"], "TabMarker": t["head"], "IndentationLine": t["head"],
          "IconBorder": t["bg"], "LineNumbers": t["dim"], "CurrentLineNumber": t["light"], "Separator": t["head"],
          "CodeFolding": t["panel"], "SpellChecking": "#e8607e", "WordWrapMarker": t["head"], "MarkBookmark": t["acc"],
          "MarkBreakpointActive": "#e8607e", "MarkBreakpointReached": "#e8b85e", "MarkBreakpointDisabled": t["dim"],
          "MarkExecution": t["light"], "MarkWarning": "#e8b85e", "MarkError": "#e8607e",
          "ModifiedLines": t["acc"], "SavedLines": t["light"], "TemplateBackground": t["panel"],
          "TemplatePlaceholder": t["head"], "TemplateFocusedPlaceholder": t["btn"], "TemplateReadOnlyPlaceholder": t["panel"]}
    return {"metadata": {"name": "D3R " + t["scheme"], "revision": 1}, "text-styles": styles, "editor-colors": ed}


def main():
    cur = open(f"{H}/.config/d3r-theme").read().strip() if os.path.exists(f"{H}/.config/d3r-theme") else "wired"
    t = next((x for x in THEMES if x["id"] == cur), D3R)
    tpl = lambda n: open(f"{D}/templates/{n}").read()

    # переход: слой над столом (под окнами) показывает развёртку старые обои → новые; всё ниже делается под ним
    try: prev = json.load(open(f"{H}/.config/d3r-theme.json"))
    except (OSError, ValueError): prev = D3R
    bell = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "d3r-theme-fx.bell")
    write(bell, "wait\n")
    fx = None
    if prev.get("id") != t["id"]:
        fx = subprocess.Popen(["/usr/lib/qt6/bin/qml", f"{D}/fx.qml", "--", f"{D}/wallpapers/{prev.get('wall', 'wired.png')}",
                               f"{D}/wallpapers/{t['wall']}", t["acc"], bell],
                              env={**os.environ, "QML_XHR_ALLOW_FILE_READ": "1"}, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(1.1)   # развёртка дошла до низа — дальше перемены не видны

    # схемы встроенного терминала D3R Term — все сразу, он переключает их сам
    for x in THEMES:
        write(f"{H}/.local/share/d3r-term/qml/QMLTermWidget/color-schemes/{x['scheme']}.colorscheme",
              sub_triplets(tpl("term.colorscheme"), x).replace("Description=D3R Term", f"Description=D3R Term {x['scheme']}"))

    # D3R Code: темы подсветки кода — все сразу, редактор выбирает сам
    for x in THEMES:
        write(f"{H}/.local/share/org.kde.syntax-highlighting/themes/d3r-{x['id']}.theme", json.dumps(syntax_theme(x), indent=1))

    # Plasma: своя схема на тему (D3R, D3RPsyche…)
    name = "D3R" if t is D3R else "D3R" + t["scheme"]
    write(f"{H}/.local/share/color-schemes/{name}.colors", re.sub(r"(?m)^Name=.*", f"Name={name}", sub_triplets(tpl("plasma.colors"), t)))
    # свой акцентный цвет Plasma перекрывает схему (подсветка задач, кнопок) — убираем, пусть берётся из схемы темы
    for k in ("AccentColor", "LastUsedCustomAccentColor"):
        subprocess.run(["kwriteconfig6", "--file", "kdeglobals", "--group", "General", "--key", k, "--delete"], capture_output=True)
    subprocess.run(["plasma-apply-colorscheme", name], capture_output=True)

    # kitty (перечитывает конфиг по SIGUSR1) и Konsole (новые окна)
    write(f"{H}/.config/kitty/d3r.conf", sub_hex(tpl("kitty.conf"), t))
    subprocess.run(["pkill", "-USR1", "-x", "kitty"], capture_output=True)
    write(f"{H}/.local/share/konsole/D3R.colorscheme", sub_triplets(tpl("konsole.colorscheme"), t))

    # starship: палитра на каждую тему рядом с [palettes.wired], активная — строкой palette
    sp = f"{H}/.config/starship.toml"
    if os.path.exists(sp):
        s = re.sub(r"\n# >>> d3r-themes.*?# <<< d3r-themes\n", "\n", open(sp).read(), flags=re.S)
        base = re.search(r"\[palettes\.d3r\]\n(.*?)(?=\n\[|\Z)", s, re.S)
        if base:
            block = ["# >>> d3r-themes (генерирует ~/.local/share/d3r-themes/apply.py)"]
            for x in THEMES[1:]:
                block.append(f"[palettes.{x['id']}]")
                block += [sub_hex(line, x) for line in base.group(1).strip().splitlines()]
            block.append("# <<< d3r-themes")
            s = s.rstrip("\n") + "\n\n" + "\n".join(block) + "\n"
        write(sp, re.sub(r"(?m)^palette = .*", f"palette = '{t['id']}'", s, count=1))

    # d3rfetch: замены truecolor-кодов (38;2;r;g;b) для текущей темы
    codes = set()
    for f in (f"{H}/.local/bin/d3rfetch", f"{H}/.config/fastfetch/d3r.jsonc"):
        if os.path.exists(f): codes |= set(re.findall(r"38;2;(\d+;\d+;\d+)", open(f).read()))
    pairs = []
    for c in sorted(codes):
        n = recolor(tuple(map(int, c.split(";"))), t)
        if n != tuple(map(int, c.split(";"))): pairs.append(f"['38;2;{c}']='38;2;{';'.join(map(str, n))}'")
    write(f"{D}/fetch.sh", "# сгенерировано apply.py: цвета d3rfetch для темы " + t["id"] + "\nRC=(" + " ".join(pairs) + ")\n")

    # отдельные SVG со своими цветами: значок браузера, значки звука на панели
    for src, dst in [("browser-icon.svg", f"{H}/.local/share/d3r-browser/icon.svg"), ("term-icon.svg", f"{H}/.local/share/d3r-term/icon.svg"),
                     ("code-icon.svg", f"{H}/.local/share/d3r-code/icon.svg")] + \
            [(f"{a}-icon.svg", f"{H}/.local/share/d3r-{a}/icon.svg") for a in ("files", "control", "study", "tasks")] + \
            [(f"sound/{n}", f"{H}/.local/share/plasma/plasmoids/org.d3r.sound/contents/icons/{n}") for n in os.listdir(f"{D}/templates/svg/sound")]:
        write(dst, sub_hex(tpl("svg/" + src), t))

    # иконки: свой набор на тему (D3R-Icons, D3R-Icons-Psyche…), собирается при первом выборе или после правок сборщика
    icons = "D3R-Icons" if t is D3R else "D3R-Icons-" + t["scheme"]
    idx, build = f"{H}/.local/share/icons/{icons}/index.theme", f"{H}/.local/share/d3r-icons/build.py"
    if os.path.exists(build) and (not os.path.exists(idx) or max(os.path.getmtime(build), os.path.getmtime(f"{D}/themes.js")) > os.path.getmtime(idx)):
        subprocess.run(["python3", build, t["id"]], capture_output=True)
    if os.path.exists(idx):
        for c in ("icon-cache.kcache", "ksvg-elements", "plasma_theme_default.kcache"):   # иначе Plasma показывает старые картинки
            try: os.remove(f"{H}/.cache/{c}")
            except FileNotFoundError: pass
        was = subprocess.run(["kreadconfig6", "--file", "kdeglobals", "--group", "Icons", "--key", "Theme"], capture_output=True, text=True).stdout.strip()
        subprocess.run(["/usr/lib/plasma-changeicons", icons], capture_output=True)
        # панель задач иконки на лету не перечитывает — перезапуск оболочки, когда набор правда сменился
        restart_shell = was != icons

    # обои (плагин D3R Live)
    wall = f"file://{D}/wallpapers/{t['wall']}"
    js = ("desktops().forEach(d => { d.wallpaperPlugin = 'org.d3r.live'; "
          "d.currentConfigGroup = ['Wallpaper', 'org.d3r.live', 'General']; "
          f"d.writeConfig('Image', '{wall}'); d.reloadConfig(); }});")
    for q in ("qdbus6", "qdbus"):
        try:
            subprocess.run([q, "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.evaluateScript", js], capture_output=True)
            break
        except FileNotFoundError: pass

    # палитра для живых программ (виджеты, navi, плеер, микшер, терминал, браузер): они опрашивают этот файл
    srcs = [f"{H}/.local/share/d3r-navi/navi.qml", f"{H}/.local/share/d3r-player/player.qml", f"{H}/.local/share/d3r-mixer/mixer.qml"]
    pl = f"{H}/.local/share/plasma/plasmoids"
    srcs += [f"{pl}/{p}/contents/ui/{f}" for p in os.listdir(pl) if p.startswith("org.d3r.desktop") for f in os.listdir(f"{pl}/{p}/contents/ui") if f.endswith(".qml")]
    used = {h.lower() for f in srcs if os.path.exists(f) for h in re.findall(r"#[0-9a-fA-F]{6}\b", open(f).read())}
    used |= {D3R[k] for k in KEYS}
    cmap = {h: hx(recolor(rgb(h), t)) for h in sorted(used) if hx(recolor(rgb(h), t)) != h}
    write(f"{H}/.config/d3r-theme.json", json.dumps({**t, "map": cmap}, ensure_ascii=False, indent=1))
    if locals().get("restart_shell"):
        if fx: write(bell, "panel\n"); time.sleep(0.4)   # полоска успевает плавно закрыть панель
        subprocess.run(["systemctl", "--user", "restart", "plasma-plasmashell"], capture_output=True)
        # ждём, пока новая Plasma ответит по D-Bus, и даём ей нарисовать стол и виджеты
        for _ in range(60):
            if subprocess.run(["qdbus6", "org.kde.plasmashell", "/PlasmaShell"], capture_output=True).returncode == 0: break
            time.sleep(0.2)
        time.sleep(1.5)
    elif fx: time.sleep(0.6)   # обоям нужно мгновение, чтобы перечитать картинку
    write(bell, "done\n")      # слой перехода плавно тает
    if fx:   # служба одноразовая: если выйти раньше, systemd оборвёт затухание
        try: fx.wait(timeout=4)
        except subprocess.TimeoutExpired: fx.kill()
    print("theme:", t["id"])


if __name__ == "__main__":
    # самопроверка перекраски: палитра точно, не синие не трогаем, синие уходят в оттенок темы
    psy = THEMES[1]
    assert recolor(rgb("#6898f7"), psy) == rgb(psy["acc"])
    assert recolor(rgb("#e8607e"), psy) == rgb("#e8607e")
    assert recolor(rgb("#6fcfa8"), psy) == rgb("#6fcfa8")
    assert recolor(rgb("#1b2a66"), D3R) == rgb("#1b2a66")
    assert recolor(rgb("#1b2a66"), psy)[0] > recolor(rgb("#1b2a66"), psy)[2]
    assert len(set(recolor(rgb("#1b2a66"), next(x for x in THEMES if x["id"] == "ink")))) == 1
    assert syntax_theme(psy)["editor-colors"]["BackgroundColor"] == psy["bg"] and hsl(0, 1, .5) == "#ff0000"
    ink_st = syntax_theme(next(x for x in THEMES if x["id"] == "ink"))["text-styles"]   # у INK подсветка не монохромная
    assert len({ink_st[k]["text-color"] for k in ("Keyword", "ControlFlow", "Function", "Variable", "BuiltIn", "String", "DecVal", "Constant", "Comment")}) == 9
    assert all(max(rgb(ink_st[k]["text-color"])) - min(rgb(ink_st[k]["text-color"])) > 25 for k in ("Function", "String", "DecVal"))
    main()
