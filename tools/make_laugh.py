# -*- coding: utf-8 -*-
"""
从 奶娃大笑.mov 提取的大笑原始音频中，截取最响的一段作为技能音效。
输入:  audio/sfx/laugh_raw.wav   （ffmpeg -vn -ac 1 -ar 22050 提取）
输出:  audio/sfx/laugh.wav       （约 2.2 秒，带淡入淡出，峰值归一化）
"""
import os, wave, struct, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "audio", "sfx", "laugh_raw.wav")
DST = os.path.join(ROOT, "audio", "sfx", "laugh.wav")
CLIP = 2.2      # 截取时长（秒）
WIN = 0.05      # 能量窗口（秒）

with wave.open(SRC, "rb") as w:
    sr = w.getframerate()
    n = w.getnframes()
    raw = w.readframes(n)
samples = list(struct.unpack("<%dh" % (len(raw) // 2), raw))
total = len(samples) / sr

win = int(sr * WIN)
env = []
for i in range(0, len(samples) - win, win):
    seg = samples[i:i + win]
    env.append(sum(abs(s) for s in seg) / win)
peak = max(env) if env else 1.0
# 找到第一处明显起音（超过峰值 45%），从那里截取
start_idx = 0
for i, e in enumerate(env):
    if e > peak * 0.45:
        start_idx = i
        break
start = max(0, start_idx * win - int(sr * 0.03))
end = min(len(samples), start + int(sr * CLIP))
clip = samples[start:end]

mx = max(abs(s) for s in clip) or 1
gain = 0.9 * 32767 / mx
fade_in = int(sr * 0.02)
fade_out = int(sr * 0.18)
out = []
for i, s in enumerate(clip):
    g = gain
    if i < fade_in:
        g *= i / fade_in
    if i > len(clip) - fade_out:
        g *= (len(clip) - i) / fade_out
    out.append(max(-32767, min(32767, int(s * g))))

with wave.open(DST, "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes(b"".join(struct.pack("<h", s) for s in out))
os.remove(SRC)
print("原始 %.2fs -> 截取 %.2fs（起音 %.2fs）" % (total, len(out) / sr, start / sr))
