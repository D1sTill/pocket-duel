# -*- coding: utf-8 -*-
"""合成 8-bit 风格音效（方波/噪声），输出到 audio/sfx/*.wav 与 audio/bgm.wav"""
import os, wave, struct, math, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 22050

def write(name, samples):
    path = os.path.join(ROOT, "audio", "sfx", name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in samples))

def square(freq, dur, vol=0.35, duty=0.5, slide=0.0):
    n = int(SR * dur); out = []
    ph = 0.0
    for i in range(n):
        f = freq * (1 + slide * i / n)
        ph += f / SR
        out.append(vol * (1 if (ph % 1.0) < duty else -1))
    return out

def noise(dur, vol=0.35, decay=True):
    n = int(SR * dur); out = []
    for i in range(n):
        v = random.uniform(-1, 1) * vol
        if decay:
            v *= (1 - i / n) ** 2
        out.append(v)
    return out

def mix(*parts):
    n = max(len(p) for p in parts)
    out = [0.0] * n
    for p in parts:
        for i, v in enumerate(p):
            out[i] += v
    return out

def env(samples, attack=0.005, release=0.03):
    n = len(samples); a = int(SR * attack); r = int(SR * release)
    for i in range(min(a, n)):
        samples[i] *= i / a
    for i in range(min(r, n)):
        samples[n - 1 - i] *= i / r
    return samples

random.seed(7)
write("swing.wav", env(square(520, 0.07, 0.16, 0.25, slide=-0.5)))
write("hit.wav", env(mix(square(180, 0.12, 0.3, 0.5, slide=-0.6), noise(0.12, 0.4))))
write("heavy_hit.wav", env(mix(square(110, 0.22, 0.35, 0.5, slide=-0.5), noise(0.22, 0.5))))
write("block.wav", env(mix(square(900, 0.06, 0.2, 0.125), noise(0.05, 0.2))))
write("jump.wav", env(square(300, 0.12, 0.18, 0.5, slide=1.2)))
write("land.wav", env(noise(0.06, 0.25)))
write("wave.wav", env(mix(square(700, 0.3, 0.2, 0.25, slide=-0.4), square(1050, 0.3, 0.12, 0.5, slide=-0.4))))
write("ko.wav", env(mix(square(220, 0.6, 0.3, 0.5, slide=-0.8), noise(0.6, 0.45))))
write("round.wav", env(mix(square(440, 0.12, 0.25), square(660, 0.12, 0.2)), 0.005, 0.02))
write("fight.wav", env(mix(square(660, 0.25, 0.28), square(990, 0.25, 0.15)), 0.005, 0.05))
write("win.wav", env(mix(square(523, 0.15, 0.25), square(659, 0.15, 0.2), square(784, 0.35, 0.25)), 0.005, 0.08))
write("select.wav", env(square(880, 0.06, 0.2, 0.25)))

# 背景循环：简单五声音阶旋律 + 低音，4 秒循环
def note(freq, dur, vol=0.12, duty=0.25):
    return square(freq, dur, vol, duty)

melody = [(392, .2), (440, .2), (523, .2), (587, .2), (659, .4), (587, .2), (523, .2),
          (440, .2), (392, .2), (330, .2), (392, .4), (440, .2), (523, .2), (392, .4)]
bass = [(131, .4), (131, .4), (175, .4), (175, .4), (196, .4), (196, .4), (147, .4), (147, .4)]
m = []
for f, d in melody:
    m += note(f, d)
b = []
for f, d in bass:
    b += note(f, d, 0.10, 0.5)
n = min(len(m), len(b))
bgm = [m[i] + b[i] for i in range(n)]
path = os.path.join(ROOT, "audio", "bgm.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in bgm))
print("sfx ok, bgm %.2fs" % (n / SR))
