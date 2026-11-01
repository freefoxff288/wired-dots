#!/usr/bin/env python3
"""Звуковая тема «wired» для KDE: синтезирует звуки и кладёт в ~/.local/share/sounds/wired (нужен ffmpeg для .oga)."""
import math, os, random, struct, subprocess, tempfile, wave

SR = 44100
OUT = os.path.expanduser("~/.local/share/sounds/wired")
HERE = os.path.dirname(os.path.abspath(__file__))
random.seed(42)

def env(t, a, d):                         # атака/затухание
    return min(1, t / a) * math.exp(-t * d) if a else math.exp(-t * d)

def tone(f, dur, a=0.004, d=6, wave_="sine", amp=1.0, f2=None):
    """Тон; f2 — конечная частота (глиссандо). wave_: sine | square | tri."""
    n, ph, out = int(SR * dur), 0.0, []
    for i in range(n):
        t = i / SR
        fr = f if f2 is None else f * (f2 / f) ** (t / dur)
        ph += 2 * math.pi * fr / SR
        s = math.sin(ph)
        if wave_ == "square": s = 0.6 * (1 if s >= 0 else -1) + 0.4 * s
        if wave_ == "tri": s = 2 / math.pi * math.asin(s)
        out.append(s * env(t, a, d) * amp * min(1, (dur - t) * 200))
    return out

def noise(dur, d=20, amp=0.3, sparse=0.0):
    return [random.uniform(-1, 1) * amp * math.exp(-i / SR * d) * (1 if random.random() > sparse else 0)
            for i in range(int(SR * dur))]

def crush(x, bits=6):                     # «цифровой» хруст
    q = 2 ** bits
    return [round(v * q) / q for v in x]

def mix(*parts):
    """parts: (offset_sec, samples)"""
    n = max(int(o * SR) + len(s) for o, s in parts)
    out = [0.0] * n
    for o, s in parts:
        b = int(o * SR)
        for i, v in enumerate(s): out[b + i] += v
    return out

def echo(x, delay=0.11, fb=0.35, times=3):
    parts = [(0, x)] + [(delay * k, [v * fb ** k for v in x]) for k in range(1, times + 1)]
    return mix(*parts)

def save(name, x, gain=0.32):
    peak = max(1e-9, max(abs(v) for v in x))
    x = [v / peak * gain for v in x]
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp: path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in x))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", "5",
                    os.path.join(OUT, "stereo", name + ".oga")], check=True)
    os.unlink(path)

# ── звуки ──
def incoming():   # «входящая передача»: пип-пип вверх + шорох
    return mix((0, crush(tone(1320, 0.09, d=18, wave_="square", amp=0.7))),
               (0.09, crush(tone(1760, 0.16, d=12, wave_="square", amp=0.8))),
               (0, noise(0.05, d=60, amp=0.15)))
def sent():       return crush(tone(1500, 0.09, f2=900, d=20, wave_="square"))
def email():      return mix(*[(i * 0.07, crush(tone(f, 0.12, d=16, wave_="square", amp=0.7))) for i, f in enumerate((880, 1175, 1568))])
def info():       return echo(tone(1046, 0.25, d=10, amp=0.8), delay=0.12, fb=0.3)
def question():   return mix((0, tone(784, 0.12, d=14)), (0.11, tone(1175, 0.2, d=10)))
def warning():    return mix((0, crush(tone(392, 0.13, d=10, wave_="square"), 5)), (0.17, crush(tone(392, 0.16, d=9, wave_="square"), 5)))
def error():      # глитч-гудение вниз + обрывки статики
    return mix((0, crush(tone(330, 0.32, f2=110, d=6, wave_="square"), 4)), (0, noise(0.3, d=10, amp=0.35, sparse=0.6)))
def device_in():  return mix((0, crush(tone(300, 0.18, f2=2400, d=4, wave_="tri"))), (0.18, crush(tone(2400, 0.08, d=25, wave_="square", amp=0.6))))
def device_out(): return crush(tone(2400, 0.22, f2=260, d=6, wave_="tri"))
def success():    return mix(*[(i * 0.075, tone(f, 0.22 if i == 2 else 0.12, d=9, amp=0.8)) for i, f in enumerate((1046, 1318, 1568))])
def shutter():    # щелчок + рваная статика
    return mix((0, crush(noise(0.05, d=60, amp=1.0), 3)), (0.04, crush(tone(3200, 0.06, f2=600, d=30, wave_="square", amp=0.7), 4)), (0.09, crush(noise(0.12, d=25, amp=0.5, sparse=0.5), 3)))
def tick():       return tone(1800, 0.025, d=120, amp=0.6)
def bell():       return echo(tone(1568, 0.12, d=25, wave_="tri"), delay=0.07, fb=0.3, times=2)
def trash():      return crush(noise(0.35, d=9, amp=1.0, sparse=0.3), 3)
def low_batt():   return mix((0, tone(220, 0.18, d=8, wave_="tri")), (0.25, tone(196, 0.25, d=7, wave_="tri")))
def ring():       # повторяющийся звонок ~2 с
    one = mix((0, crush(tone(1320, 0.08, d=10, wave_="square", amp=0.7))), (0.1, crush(tone(1760, 0.08, d=10, wave_="square", amp=0.7))))
    return mix(*[(k * 0.45, one) for k in range(4)])
def login():      # хендшейк dial-up модема, коротко и тихо
    parts = [(0, tone(1650, 0.25, d=2, amp=0.5)), (0.27, tone(1850, 0.2, d=2, amp=0.5))]
    for k in range(10):
        f = random.choice((980, 1180, 1650, 1850, 2100, 2400))
        parts.append((0.5 + k * 0.06, crush(tone(f, 0.07, d=8, wave_="square", amp=0.45), 5)))
    parts.append((0.5, noise(0.7, d=3, amp=0.25, sparse=0.4)))
    parts.append((1.15, tone(1046, 0.4, d=5, amp=0.7)))
    return mix(*parts)
def logout():     # тот же «гаснущий кинескоп», что при выключении ПК
    with wave.open(os.path.expanduser("~/.local/share/wired-shutdown/poweroff.wav")) as w:
        raw = w.readframes(w.getnframes())
    return [v / 32768 for (v,) in struct.iter_unpack("<h", raw)]

SOUNDS = {
    incoming: ["message-new-instant", "message-highlight", "message-attention", "message-contact-in"],
    sent: ["message-sent-instant", "message-contact-out", "button-pressed"],
    email: ["message-new-email"],
    info: ["dialog-information", "service-login"],
    question: ["dialog-question"],
    warning: ["dialog-warning", "dialog-warning-auth", "battery-caution", "media-insert-request"],
    error: ["dialog-error", "dialog-error-serious", "dialog-error-critical", "completion-fail", "outcome-failure", "complete-media-error"],
    device_in: ["device-added", "power-plug"],
    device_out: ["device-removed", "power-unplug", "service-logout"],
    success: ["completion-success", "outcome-success", "complete-media-burn", "battery-full", "completion-partial"],
    tick: ["audio-volume-change", "button-pressed-modifier", "completion-rotation"],
    bell: ["bell", "bell-window-system"],
    trash: ["trash-empty"],
    shutter: ["screen-capture", "camera-shutter"],
    low_batt: ["battery-low"],
    ring: ["phone-incoming-call", "alarm-clock-elapsed"],
    login: ["desktop-login", "theme-demo"],
    logout: ["desktop-logout"],
}

def main():
    os.makedirs(os.path.join(OUT, "stereo"), exist_ok=True)
    for fn, names in SOUNDS.items():
        x = fn()
        save(names[0], x, gain=0.22 if fn is tick else 0.32)
        for alias in names[1:]:
            link = os.path.join(OUT, "stereo", alias + ".oga")
            if os.path.lexists(link): os.unlink(link)
            os.symlink(names[0] + ".oga", link)
    with open(os.path.join(OUT, "index.theme"), "w") as f:
        f.write("[Sound Theme]\nName=Wired\nComment=Present day, present time\nInherits=ocean,freedesktop\nDirectories=stereo\n\n[stereo]\nOutputProfile=stereo\n")
    print("звуков:", sum(len(v) for v in SOUNDS.values()), "→", OUT)

# самопроверка: тон нужной длины и в пределах [-1, 1]
_t = tone(440, 0.1); assert len(_t) == 4410 and max(map(abs, _t)) <= 1
assert len(mix((0, [1.0]), (0.001, [1.0]))) == 45

if __name__ == "__main__": main()
