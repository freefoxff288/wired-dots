# Меняет только глобальные параметры оформления в limine.conf (до первой записи «/…»); записи ядер не трогает.
import sys
path = sys.argv[1]
OPTS = {
    "interface_branding": "NAVI - Copland OS Enterprise",
    "interface_branding_color": "6898f7",
    "wallpaper": "boot():/d3r-boot.png",
    "wallpaper_style": "stretched",
    "backdrop": "050b24",
    "term_background": "ff050b24",      # текст без подложки — контраст даёт стеклянная панель на фоне
    "term_margin": "64",
    "term_margin_gradient": "0",
    "term_font_scale": "2x2",
    "interface_resolution": "3440x1440",
    "interface_help_color": "5f78b8",
    "interface_help_color_bright": "8eb4fb",
    "term_foreground": "c5dafd",
    "term_background_bright": "0c1438",
    "term_foreground_bright": "e8f0ff",
    "term_palette": "0c1438;e8607e;6fcfa8;e8c27a;4a73ef;9a7bf0;5fb8e8;c5dafd",
    "term_palette_bright": "2a3870;f08aa2;9ae3c4;f0d69e;6898f7;b9a2fa;8ed2f5;e8f0ff",
}
lines = open(path, encoding="utf-8").read().split("\n")
first_entry = next((i for i, l in enumerate(lines) if l.lstrip().startswith("/")), len(lines))
head, rest = lines[:first_entry], lines[first_entry:]
def key(l):
    s = l.strip().lstrip("#").strip()
    return s.split(":", 1)[0].strip().lower() if ":" in s else None
# старый маркер — от времён, когда всё называлось Wired
head = [l for l in head if key(l) not in OPTS and l.strip() not in ("# --- D3R theme ---", "# --- Wired theme ---")]
while head and head[-1].strip() == "":
    head.pop()
block = ["", "# --- D3R theme ---"] + [f"{k}: {v}" for k, v in OPTS.items()] + [""]
assert rest, "в limine.conf не найдено ни одной записи загрузки — ничего не меняю"
open(path, "w", encoding="utf-8").write("\n".join(head + block + rest))
print(f"{path}: заменено/добавлено {len(OPTS)} параметров, записей загрузки не тронуто: {sum(1 for l in rest if l.lstrip().startswith('/'))}")
