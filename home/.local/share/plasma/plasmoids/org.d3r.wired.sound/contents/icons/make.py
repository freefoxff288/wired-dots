# Иконки звука Wired: динамик + осциллограмма, амплитуда = громкость. Запуск: python3 make.py
import math, os
OUT = os.path.dirname(os.path.abspath(__file__))
HEAD = ('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><defs>'
        '<linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="4" x2="0" y2="28">'
        '<stop offset="0" stop-color="#e6eeff"/><stop offset="1" stop-color="#4f7ff2"/></linearGradient></defs>')
SPK = '<path fill="url(#g)" d="M2,11.5 H8 L15,5.5 V26.5 L8,20.5 H2 Z"/>'

def wave(amp):
    pts = [(17 + i * 0.25, 16 - amp * math.sin(i * 0.25 / 13 * 3 * math.pi) * math.exp(-((i * 0.25 - 6.5) / 7) ** 2 * 0.6)) for i in range(53)]
    return "M" + " L".join(f"{x:.2f},{y:.2f}" for x, y in pts)

def icon(name, amp, muted=False):
    s = HEAD + SPK
    if muted:   # ровная линия + красная засечка «нет сигнала»
        s += '<path d="M17,16 H30" stroke="url(#g)" stroke-width="1.8" stroke-linecap="round" stroke-dasharray="2.2 1.6" fill="none"/>'
        s += '<path d="M20.5,10.5 L26.5,21.5 M26.5,10.5 L20.5,21.5" stroke="#e8607e" stroke-width="2" stroke-linecap="round"/>'
    else:
        s += f'<path d="{wave(amp)}" stroke="url(#g)" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'
        s += '<circle cx="17" cy="16" r="1.8" fill="#8eb4fb"/><circle cx="30" cy="16" r="1.8" fill="#8eb4fb"/>'
    open(os.path.join(OUT, name + ".svg"), "w").write(s + "</svg>")

icon("muted", 0, True); icon("low", 2.5); icon("medium", 5.5); icon("high", 9)
assert all(os.path.getsize(os.path.join(OUT, n + ".svg")) > 300 for n in ("muted", "low", "medium", "high"))
