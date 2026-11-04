# значки приложений D3R в стиле логотипа {d3r}: синие фигурные скобки, внутри знак приложения светлым + одна синяя деталь
import os, sys
OUT = sys.argv[1]
ACC, LIGHT, TXT, BG, EDGE = "#6898f7", "#8eb4fb", "#dce6ff", "#050b24", "#16215a"
HEAD = f'''<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
 <defs><radialGradient id="glow" cx="32" cy="32" r="30" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#3056e0" stop-opacity="0.30"/><stop offset="1" stop-color="#3056e0" stop-opacity="0"/></radialGradient></defs>
 <rect x="2" y="2" width="60" height="60" rx="14" fill="{BG}" stroke="{EDGE}" stroke-width="1.5"/>
 <rect x="2" y="2" width="60" height="60" rx="14" fill="url(#glow)"/>
 <!-- скобки логотипа -->
 <g fill="none" stroke="{ACC}" stroke-width="4" stroke-linejoin="round">
  <path d="M16,12 H13.5 Q10.5,12 10.5,15 V27.5 Q10.5,30.5 7,32 Q10.5,33.5 10.5,36.5 V49 Q10.5,52 13.5,52 H16"/>
  <path d="M48,12 H50.5 Q53.5,12 53.5,15 V27.5 Q53.5,30.5 57,32 Q53.5,33.5 53.5,36.5 V49 Q53.5,52 50.5,52 H48"/>
 </g>
'''
def L(w=3.4, j="miter", c="square"): return f'fill="none" stroke="{TXT}" stroke-width="{w}" stroke-linejoin="{j}" stroke-linecap="{c}"'
def A(w=3.4, j="miter", c="square"): return f'fill="none" stroke="{ACC}" stroke-width="{w}" stroke-linejoin="{j}" stroke-linecap="{c}"'
glyph = {
    "code": f'<path d="M26,24 L19,32 L26,40 M38,24 L45,32 L38,40" {L()}/><path d="M35,21 L29,43" {A()}/>',
    "term": f'<path d="M20,24 L28,32 L20,40" {L()}/><path d="M32,41 H44" {A()}/>',
    "browser": f'<circle cx="32" cy="32" r="12" {L()}/><ellipse cx="32" cy="32" rx="5" ry="12" {A(2.6)}/><path d="M20.5,32 H43.5" {A(2.6)}/>',
    "files": f'<path d="M20,22 H28 L31,25 H44 V42 H20 Z" {L()}/><path d="M26,34 H38" {A()}/>',
    "control": f'<path d="M22,20 V44 M32,20 V44 M42,20 V44" {L(2.4)}/>'
               f'<g fill="{ACC}"><rect x="18.5" y="34" width="7" height="5" rx="1"/><rect x="28.5" y="24" width="7" height="5" rx="1"/><rect x="38.5" y="30" width="7" height="5" rx="1"/></g>',
    "study": f'<path d="M32,25 Q26,21 19,22 V42 Q26,41 32,44 Q38,41 45,42 V22 Q38,21 32,25 Z M32,25 V44" {L(3)}/><path d="M38,22.5 V31 L40.5,29 L43,31 V22" fill="{ACC}"/>',
    "tasks": f'<path d="M19,42 H45" {L()}/><path d="M19,33 H24 L27,26 L32,39 L36,22 L39,33 H45" {A(3, "round", "round")}/>',
}
for n, g in glyph.items():
    open(os.path.join(OUT, f"{n}-icon.svg"), "w").write(HEAD + " " + g + "\n</svg>\n")
print("ok", len(glyph))
