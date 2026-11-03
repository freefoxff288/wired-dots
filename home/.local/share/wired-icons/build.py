#!/usr/bin/env python3
"""Собирает тему иконок «Wired Icons» из char-white: глифы приложений/папок/устройств/файлов
получают градиент #dce6ff → #6898f7. Системные значки (actions, status, panel) берутся из char-white как есть.
build.py [тема] — набор под тему Wired (wired-theme): градиент и свои рисунки перекрашиваются её цветами,
для темы не-wired набор называется Wired-Icons-<Scheme>. Запускает ~/.local/share/wired-themes/apply.py, когда набора ещё нет."""
import importlib.util, os, re, shutil, subprocess, sys

_spec = importlib.util.spec_from_file_location("wired_apply", os.path.expanduser("~/.local/share/wired-themes/apply.py"))
W = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(W)

SRC = "/usr/share/icons/char-white"
THEME = next((t for t in W.THEMES if t["id"] == (sys.argv[1] if len(sys.argv) > 1 else "wired")), W.WIRED)
DST = os.path.expanduser("~/.local/share/icons/Wired-Icons" + ("" if THEME is W.WIRED else "-" + THEME["scheme"]))
DIRS = ["apps", "places", "devices", "mimetypes", "categories"]
TOP, BOTTOM = (W.hx(W.recolor(W.rgb(c), THEME)) for c in ("#e6eeff", "#4f7ff2"))

ALIASES = {
    "org.kde.dolphin": "system-file-manager", "Alacritty": "utilities-terminal",
    "btop": "utilities-system-monitor", "hwloc": "utilities-system-monitor", "org.cachyos.scx-manager": "utilities-system-monitor",
    "btrfs-assistant": "timeshift", "LimineSnapperSync": "timeshift",
    "org.cachyos.hello": "distributor-logo-archlinux", "org.cachyos.KernelManager": "preferences-system",
    "cachy-update-blue": "system-software-update", "cachyos-pi": "octopi", "shelly": "system-software-install",
    "micro": "accessories-text-editor", "d3rtxteditor": "accessories-text-editor", "zed": "code",
    "horizon": "applications-games", "org.gnome.Meld": "meld", "haruna": "mpv",
    "org.pulseaudio.pavucontrol": "pavucontrol",
}

TAG = re.compile(r"<[a-zA-Z]+\b[^>]*ColorScheme-Text[^>]*>")
SIZE = re.compile(r'<svg\b[^>]*>', re.S)

def height(svg):
    head = SIZE.search(svg)
    head = head.group(0) if head else ""
    m = re.search(r'viewBox="\s*[-\d.]+[\s,]+([-\d.]+)[\s,]+[-\d.]+[\s,]+([-\d.]+)', head)
    if m: return float(m.group(1)), float(m.group(1)) + float(m.group(2))
    m = re.search(r'height="([\d.]+)', head)
    return 0.0, float(m.group(1)) if m else 16.0

def recolor(svg):
    if "ColorScheme-Text" not in svg or "wired-grad" in svg: return None
    new = TAG.sub(lambda m: m.group(0).replace("currentColor", "url(#wired-grad)"), svg)
    if new == svg: return None
    y1, y2 = height(svg)
    # userSpaceOnUse: у горизонтальных линий нулевая высота, градиент по их рамке не отрисовался бы
    grad = (f'<linearGradient id="wired-grad" gradientUnits="userSpaceOnUse" x1="0" y1="{y1:g}" x2="0" y2="{y2:g}">'
            f'<stop offset="0" stop-color="{TOP}"/><stop offset="1" stop-color="{BOTTOM}"/></linearGradient>')
    if "<defs>" in new: return new.replace("<defs>", "<defs>" + grad, 1)
    return SIZE.sub(lambda m: m.group(0) + "<defs>" + grad + "</defs>", new, count=1)

def main():
    if os.path.exists(DST): shutil.rmtree(DST)
    os.makedirs(DST)
    done = 0
    for d in DIRS:
        src = os.path.join(SRC, d)
        if os.path.islink(src): os.symlink(os.readlink(src), os.path.join(DST, d)); continue
        shutil.copytree(src, os.path.join(DST, d), symlinks=True)
        for root, _, files in os.walk(os.path.join(DST, d)):
            for f in files:
                p = os.path.join(root, f)
                if os.path.islink(p) or not f.endswith(".svg"): continue
                with open(p, encoding="utf-8", errors="surrogateescape") as fh: svg = fh.read()
                out = recolor(svg)
                if out:
                    with open(p, "w", encoding="utf-8", errors="surrogateescape") as fh: fh.write(out)
                    done += 1
    # свои рисунки + синонимы для приложений, которых нет в char-white
    here = os.path.dirname(os.path.abspath(__file__))
    for f in os.listdir(os.path.join(here, "custom")):
        with open(os.path.join(here, "custom", f)) as fh: svg = W.sub_hex(fh.read(), THEME)
        with open(os.path.join(DST, "apps", "scalable", f), "w") as fh: fh.write(svg)
    for name, target in ALIASES.items():
        for size in os.listdir(os.path.join(DST, "apps")):
            d = os.path.join(DST, "apps", size)
            if os.path.exists(os.path.join(d, target + ".svg")) and not os.path.lexists(os.path.join(d, name + ".svg")):
                os.symlink(target + ".svg", os.path.join(d, name + ".svg"))
    with open(os.path.join(SRC, "index.theme")) as fh: idx = fh.read()
    idx = re.sub(r"(?m)^Name=.*$", "Name=Wired Icons" + ("" if THEME is W.WIRED else " " + THEME["name"]), idx, count=1)
    idx = re.sub(r"(?m)^Comment=.*$", "Comment=char-white в палитре Wired", idx, count=1)
    idx = re.sub(r"(?m)^Inherits=.*\n", "", idx)
    idx = re.sub(r"(?m)^(Name=.*)$", r"\1\nInherits=char-white,breeze-dark,hicolor", idx, count=1)
    with open(os.path.join(DST, "index.theme"), "w") as fh: fh.write(idx)
    subprocess.run(["gtk-update-icon-cache", "-qf", DST])
    print(f"перекрашено {done} иконок → {DST}")

# самопроверка на мини-примере (для синей темы — исходный градиент)
assert THEME is not W.WIRED or (TOP, BOTTOM) == ("#e6eeff", "#4f7ff2")
_t = recolor('<svg height="16"><defs></defs><path fill="currentColor" class="ColorScheme-Text" d="M0 0"/></svg>')
assert _t and 'fill="url(#wired-grad)"' in _t and 'y2="16"' in _t, _t
assert recolor('<svg><path fill="red"/></svg>') is None

if __name__ == "__main__": main()
