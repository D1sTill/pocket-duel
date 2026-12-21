# -*- coding: utf-8 -*-
"""
合成最终舞台背景（art/stages/<id>.png，1920x1080）：

  生图结果（art/stages/gen/<id>.png）按 ANCHOR 把画面里的地平线对齐到舞台地面线；
  SHIFT 里写了的地图再整体上移若干像素（拳馆：让木地板远端正好落在地面线上）；
  不再程序绘制任何砖块 —— 能站、能挡的全是地图本身的凹凸面（见 tools/gen_stages.py 的 RELIEF）。
  唯一的后期加工在天台：从右侧矮楼上那台大空调外机复制一台到屋顶当垫脚石。

用法：先跑 tools/gen_stages.py（生成碰撞数据），再跑本脚本。
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gen_stages as GS  # noqa: E402

W, H = 1920, 1080
# 生图里"地面线"所在的高度比例（缩放到 1080 高之后），用来把它对齐到舞台地面顶
ANCHOR = {"roof": 0.833, "club": 0.781, "bamboo": 0.816}


def align_background(pid, floor_y):
    gen = Image.open(os.path.join(ROOT, "art", "stages", "gen", "%s.png" % pid)).convert("RGB")
    anchor = ANCHOR[pid] * H
    s = max(1.0, floor_y / anchor)
    big = gen.resize((int(round(gen.width * s)), int(round(gen.height * s))), Image.LANCZOS)
    crop_top = int(round(anchor * s - floor_y)) + GS.SHIFT.get(pid, 0)
    x0 = max(0, (big.width - W) // 2)
    if crop_top < 0:
        # 需要整体下移：顶部用第一行像素补齐
        pad = -crop_top
        canvas = Image.new("RGB", (W, big.height + pad), (0, 0, 0))
        top_row = big.crop((x0, 0, x0 + W, 1)).resize((W, pad))
        canvas.paste(top_row, (0, 0))
        canvas.paste(big.crop((x0, 0, x0 + W, big.height)), (0, pad))
        return canvas.crop((0, 0, W, H))
    return big.crop((x0, crop_top, x0 + W, crop_top + H))


def paste_roof_unit(bg):
    """天台：把右侧矮楼上的大空调外机（不含顶上那个小盒子）复制一台到屋顶
    （x 1170~1357，顶面 y=795），这样才够得着右侧矮楼的屋顶边沿。
    位置与 gen_stages.py 里 roof 的第一块 solid 一致。"""
    x, y = 1170, 795
    sx0, sy0, sx1, sy1 = 1505, 612, 1692, 717
    src = bg.crop((sx0, sy0, sx1, sy1)).convert("RGBA")
    w, h = src.size
    # 外机轮廓（源图坐标减去左上角）：左侧格栅面是斜顶（y 622→612），正面是平顶
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(
        [(0, 10), (20, 8), (36, 5), (52, 0), (w, 0), (w, h), (0, h)], fill=255)
    shadow = Image.new("RGBA", bg.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse(
        [x - 16, y + h - 14, x + w + 16, y + h + 18], fill=(6, 5, 18, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(7))
    out = Image.alpha_composite(bg.convert("RGBA"), shadow)
    out.paste(src, (x, y), mask)
    return out


def build(pid):
    st = GS.build(pid)
    floor_y = st["floor_y"]
    out = align_background(pid, floor_y).convert("RGBA")
    if pid == "roof":
        out = paste_roof_unit(out)
    path = os.path.join(ROOT, "art", "stages", "%s.png" % pid)
    out.convert("RGB").save(path)
    print("wrote %s (floor_y=%.0f, solids=%d, oneways=%d)" % (
        path, floor_y, len(st["solids"]), len(st["oneways"])))


def main():
    for pid in GS.ORDER:
        build(pid)


if __name__ == "__main__":
    main()
