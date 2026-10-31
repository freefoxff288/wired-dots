#!/usr/bin/env python3
"""Генерирует poweroff.wav — звук выключающегося ЭЛТ: щелчок реле, нисходящий «пиуу» и затухающая статика."""
import math, random, struct, wave
SR, DUR = 44100, 1.25
random.seed(7)
out = []
phase = 0.0
for i in range(int(SR * DUR)):
    t = i / SR
    # нисходящий тон 1800 → 70 Гц
    f = 70 + 1730 * math.exp(-t * 5.5)
    phase += 2 * math.pi * f / SR
    tone = math.sin(phase) * math.exp(-t * 3.2) * 0.55
    # высокий «свист» строчной развёртки, быстро гаснет
    whine = math.sin(2 * math.pi * 7800 * t) * math.exp(-t * 9) * 0.06
    # щелчок в начале
    click = (math.sin(2 * math.pi * 55 * t) * 0.9 + random.uniform(-0.5, 0.5)) * math.exp(-t * 60)
    # потрескивание статики
    crackle = random.uniform(-1, 1) * 0.18 * math.exp(-t * 4) * (1 if random.random() < 0.08 else 0.25)
    s = (tone + whine + click + crackle) * min(1, (DUR - t) * 8)   # мягкий хвост
    out.append(max(-1, min(1, s * 0.3)))                             # тихо: пик ~ -10 дБ
with wave.open("poweroff.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in out))
assert len(out) == int(SR * DUR)
print("poweroff.wav", len(out) / SR, "s, peak", round(max(map(abs, out)), 2))
