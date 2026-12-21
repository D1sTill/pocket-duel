# -*- coding: utf-8 -*-
"""
把 pixelfx（tools/pixelfx，MIT）的特效导出成游戏用的图集。

用法:
  python tools\\pixelfx_export.py            # 导出下面 EFFECTS 里的全部
  python tools\\pixelfx_export.py hit-spark  # 只导出指定的一个或几个

输出: art/fx/pixelfx/<名字>.png（透明底图集）+ <名字>.json（Aseprite 风格：每帧矩形 / 时长 / meta.pixelfx）
游戏里由 scripts/fight/fight_world.gd 的 PIXFX 表按名字读取。

换颜色 / 改大小: 改下面 EFFECTS 里的 opts（palette 是 8 色、由暗到亮的色阶）。
新增特效: 在 EFFECTS 里加一行，id 见 tools/pixelfx/docs/CATALOG.md。
"""
import json
import os
import shutil
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PIXFX = os.path.join(ROOT, "tools", "pixelfx")
OUT = os.path.join(ROOT, "art", "fx", "pixelfx")

# 8 色色阶（由暗到亮），对应角色主色
BLUE = ["#07122a", "#0c2550", "#15408c", "#2a66d0", "#4f95f0", "#8cc4ff", "#d0ecff", "#ffffff"]
RED = ["#2a0a08", "#55140e", "#8c2318", "#c93a26", "#ee5a3c", "#ff9a6a", "#ffd6b8", "#ffffff"]

# 游戏里的名字 -> (pixelfx 特效 id, 导出参数)
EFFECTS = {
    "hit-spark": ("impacts/hit-spark", {}),                       # 轻击火花
    "crit-hit": ("impacts/crit-hit", {}),                         # 重击 / COUNTER
    "shield-block": ("impacts/shield-block", {}),                 # 防御
    "plasma-blue": ("projectiles/plasma-shot", {"palette": BLUE, "size": 9}),    # 气弹（苍雷）
    "plasma-red": ("projectiles/plasma-shot", {"palette": RED, "size": 9}),      # 气弹（赤焰）
}


def to_straight_alpha(path):
    """pixelfx 导出的 PNG 是预乘 alpha（RGB 已经乘过透明度），直接按普通透明图用会变成一圈黑晕。
    这里还原成直通 alpha，光晕才是亮的。"""
    im = Image.open(path).convert("RGBA")
    try:
        import numpy as np
        a = np.array(im).astype(np.float32)
        al = a[..., 3:4]
        rgb = np.where(al > 0, a[..., :3] * 255.0 / np.maximum(al, 1.0), 0.0)
        a[..., :3] = np.clip(np.rint(rgb), 0, 255)
        im = Image.fromarray(a.astype(np.uint8), "RGBA")
    except ImportError:
        px = im.load()
        w, h = im.size
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    px[x, y] = (0, 0, 0, 0)
                elif a < 255:
                    px[x, y] = (min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), a)
    im.save(path)


def main():
    names = sys.argv[1:] or list(EFFECTS)
    unknown = [n for n in names if n not in EFFECTS]
    if unknown:
        raise SystemExit("EFFECTS 里没有: %s（可选: %s）" % (", ".join(unknown), ", ".join(EFFECTS)))
    if not os.path.isdir(PIXFX):
        raise SystemExit("找不到 tools/pixelfx，先执行: git clone --depth 1 https://github.com/patch-gg/pixelfx.git tools/pixelfx")
    os.makedirs(OUT, exist_ok=True)
    for name in names:
        fx_id, opts = EFFECTS[name]
        cmd = ["node", "tools/render.mjs", fx_id, "--sheet"]
        if opts:
            cmd += ["--opts", json.dumps(opts, separators=(",", ":"))]
        r = subprocess.run(cmd, cwd=PIXFX, capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            raise SystemExit("导出 %s 失败:\n%s\n%s" % (fx_id, r.stdout[-800:], r.stderr[-800:]))
        base = os.path.join(PIXFX, "records", *fx_id.split("/"))
        stem = fx_id.split("/")[-1]
        png = os.path.join(base, stem + ".png")
        js = os.path.join(base, stem + ".json")
        if not (os.path.exists(png) and os.path.exists(js)):
            raise SystemExit("没找到导出结果: %s" % base)
        shutil.copyfile(png, os.path.join(OUT, name + ".png"))
        shutil.copyfile(js, os.path.join(OUT, name + ".json"))
        to_straight_alpha(os.path.join(OUT, name + ".png"))
        with open(js, encoding="utf-8") as f:
            meta = json.load(f)["meta"]["pixelfx"]
        print("%-14s <- %-26s %3d 帧 %4dx%-4d pivot=%s loop=%s" % (
            name, fx_id, meta["frames"], meta["frameSize"][0], meta["frameSize"][1], meta["pivot"], meta["loop"]))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
