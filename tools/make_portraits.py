# -*- coding: utf-8 -*-
"""
把生图得到的角色立绘（纯灰底）抠成透明底，并裁成选人界面用的头像。

  输入：art/chars/<id>/portrait_src.png   生图原图（纯灰 #808080 背景）
  输出：art/chars/<id>/portrait.png       126x126 透明底，角色居中（选人卡片里的头像框大小）

抠图思路：背景是均匀的灰色，与背景色差小于阈值的像素全算背景（不只从四边泛洪，
否则被电弧 / 火苗围住的灰底抠不掉）；贴着背景的一圈像素（描边抗锯齿、电弧 / 火苗的光晕）
按色差估透明度并把灰底从颜色里减掉。
"""
import os
import sys
from collections import deque

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE = 126          # 头像边长（= 选人卡片里的头像框）
MARGIN = 2          # 角色四周留白
BAND = 6            # 过渡带宽度（像素）
T_BG = 18           # 与背景色差小于它 → 算背景
T_SOFT = 60         # 过渡带里色差达到它 → 完全不透明


def cutout(src):
    w, h = src.size
    px = src.load()
    border = []
    for x in range(0, w, 3):
        border += [px[x, 0], px[x, 1], px[x, h - 2], px[x, h - 1]]
    for y in range(0, h, 3):
        border += [px[0, y], px[1, y], px[w - 2, y], px[w - 1, y]]
    bg = [sorted(c[i] for c in border)[len(border) // 2] for i in range(3)]

    def dist(c):
        return max(abs(c[0] - bg[0]), abs(c[1] - bg[1]), abs(c[2] - bg[2]))

    # 全图判定：与背景色差足够小的就是背景（不用泛洪，否则被电弧 / 火苗围住的灰底抠不掉）。
    # 角色身上的灰（鞋、头发暗部）都比背景灰亮或暗得多，不会误伤。
    is_bg = bytearray(1 if dist(px[x, y]) <= T_BG else 0 for y in range(h) for x in range(w))

    # 过渡带：背景区向外扩 BAND 圈
    near = bytearray(w * h)
    q = deque((x, y) for y in range(h) for x in range(w) if is_bg[y * w + x])
    depth = [0] * (w * h)
    while q:
        x, y = q.popleft()
        d = depth[y * w + x]
        if d >= BAND:
            continue
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not is_bg[ny * w + nx] and not near[ny * w + nx]:
                near[ny * w + nx] = 1
                depth[ny * w + nx] = d + 1
                q.append((nx, ny))

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if is_bg[i]:
                continue
            c = px[x, y]
            if near[i]:
                d = dist(c)
                a = min(1.0, max(0.0, (d - T_BG * 0.5) / T_SOFT))
                if a < 0.12:
                    continue
                rgb = [min(255, max(0, int(round((c[k] - (1.0 - a) * bg[k]) / a)))) for k in range(3)]
                op[x, y] = (rgb[0], rgb[1], rgb[2], int(round(a * 255)))
            else:
                op[x, y] = (c[0], c[1], c[2], 255)
    return out, bg


def fit(img, resample):
    box = img.getbbox()
    img = img.crop(box)
    s = (SIZE - 2 * MARGIN) / max(img.width, img.height)
    nw, nh = max(1, round(img.width * s)), max(1, round(img.height * s))
    small = img.resize((nw, nh), resample)
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.paste(small, ((SIZE - nw) // 2, (SIZE - nh) // 2))
    return canvas


def frog_portrait():
    """奶蛙没有生图立绘：用图集第 0 帧（待机）整数倍放大当头像。"""
    import json
    d = os.path.join(ROOT, "art", "chars", "p1")
    with open(os.path.join(d, "config.json"), encoding="utf-8") as f:
        cfg = json.load(f)
    fw, fh = cfg["frame"]
    sheet = Image.open(os.path.join(d, "sheet.png")).convert("RGBA")
    fr = sheet.crop((0, 0, fw, fh))
    box = fr.getbbox()
    fr = fr.crop(box)
    k = max(1, min((SIZE - 2 * MARGIN) // fr.width, (SIZE - 2 * MARGIN) // fr.height))
    small = fr.resize((fr.width * k, fr.height * k), Image.NEAREST)
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.paste(small, ((SIZE - small.width) // 2, SIZE - MARGIN - small.height))
    canvas.save(os.path.join(d, "portrait.png"))
    print("wrote", os.path.join(d, "portrait.png"), "x%d" % k)


def main():
    for cid in ("p2", "p3"):
        src_path = os.path.join(ROOT, "art", "chars", cid, "portrait_src.png")
        if not os.path.exists(src_path):
            print("skip", cid)
            continue
        src = Image.open(src_path).convert("RGB")
        cut, bg = cutout(src)
        out = fit(cut, Image.LANCZOS)
        out_path = os.path.join(ROOT, "art", "chars", cid, "portrait.png")
        out.save(out_path)
        print("wrote %s (bg=%s, bbox=%s)" % (out_path, bg, cut.getbbox()))
    frog_portrait()


if __name__ == "__main__":
    main()
