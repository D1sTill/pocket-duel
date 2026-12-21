# -*- coding: utf-8 -*-
"""
把 AI 生成的"奶蛙"像素姿势图集切成游戏用的 64x64 帧图集（33 帧）。

输入:
  art/src/frog_sheet_src2.png   6列x4行 = 24 个姿势（主图集）
  art/src/frog_sheet_src3.png   3列x2行 = 6 个姿势（补充：下落 / 气弹 / 受击2 / 胜利2 / 呼吸 / 蓄力）
输出:
  art/chars/p1/sheet.png        6列x6行
  art/chars/p1/config.json      动画映射（含 sweep / air / upper / spin / dashkick / fall / crouchblock 等专用帧）
  %TEMP%/_preview_frog.png      放大预览（调试用）

主图集姿势顺序（从左到右、从上到下）:
   0 站立待机   1 深蹲       2 跑步1      3 跑步2      4 跑步前倾   5 起跳
   6 翻滚(倒立) 7 下蹲       8 站立防御   9 下蹲防御  10 受击后仰  11 仰面浮空
  12 倒地KO    13 胜利举手  14 轻拳      15 连拳      16 侧踢      17 重踢
  18 扫堂腿    19 空中飞踢  20 升龙拳    21 旋风腿    22 突进踢    23 捧腹大笑
补充图集:
  24 下落      25 气弹      26 受击2     27 胜利2     28 呼吸      29 蓄力
派生帧:
  30 待机呼吸  31 大笑抖动  32 轻拳前摇
"""
import os, json, tempfile
from collections import deque
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_A = os.path.join(ROOT, "art", "src", "frog_sheet_src2.png")
SRC_B = os.path.join(ROOT, "art", "src", "frog_sheet_src3.png")
OUT_DIR = os.path.join(ROOT, "art", "chars", "p1")
# 放大预览写到系统临时目录，不留在工程里
PREVIEW = os.path.join(tempfile.gettempdir(), "_preview_frog.png")

FW, FH = 64, 64
BASE_Y = 60          # 脚底基线
STAND_H = 46         # 站立姿势缩放后的像素高度（两张图集按各自的站立姿势对齐，保证角色大小一致）
MAX_W = 60           # 最宽姿势缩放后的像素宽度（躺倒 / 飞踢）
SHEET_COLS = 6

A_COLS, A_ROWS = 6, 4
B_COLS, B_ROWS = 3, 2

A_NAMES = ["idle", "squat", "run1", "run2", "run3", "jump",
           "tumble", "crouch", "block", "crouchblock", "hit", "bellyup",
           "ko", "win", "jab", "cross", "sidekick", "highkick",
           "sweep", "airkick", "upper", "spin", "dashkick", "laugh"]
B_NAMES = ["fall", "cast", "hit2", "win2", "breath", "charge"]


def remove_bg(img, tol=26):
    """从四边向内洪泛填充，去掉连通的白色背景，保留角色内部的浅色。"""
    w, h = img.size
    px = img.load()
    seen = bytearray(w * h)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            q.append((x, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h:
            continue
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        r, g, b, a = px[x, y]
        if a == 0 or (r > 255 - tol and g > 255 - tol and b > 255 - tol):
            px[x, y] = (0, 0, 0, 0)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q.append((x + dx, y + dy))
    return img


def largest_blob(img):
    """只保留最大的连通色块：去掉 AI 图里附带的速度线、汗滴、火球等装饰。"""
    w, h = img.size
    px = img.load()
    seen = bytearray(w * h)
    best, best_n = [], 0
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i] or px[x, y][3] == 0:
                continue
            q = deque([(x, y)])
            seen[i] = 1
            blob = []
            while q:
                cx, cy = q.popleft()
                blob.append((cx, cy))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny * w + nx
                        if not seen[j] and px[nx, ny][3] > 0:
                            seen[j] = 1
                            q.append((nx, ny))
            if len(blob) > best_n:
                best, best_n = blob, len(blob)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for cx, cy in best:
        opx[cx, cy] = px[cx, cy]
    return out, best_n


def median_rgb(img):
    px = img.load()
    w, h = img.size
    ch = [[], [], []]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                ch[0].append(r)
                ch[1].append(g)
                ch[2].append(b)
    out = []
    for c in ch:
        c.sort()
        out.append(c[len(c) // 2] if c else 0)
    return out


def apply_gain(img, gains):
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (min(255, int(r * gains[0])), min(255, int(g * gains[1])),
                            min(255, int(b * gains[2])), a)
    return img


def pixelize(img, scale):
    """按统一比例缩小并量化成有限色，保留硬边像素风。"""
    w, h = img.size
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    small = img.resize((nw, nh), Image.LANCZOS)
    px = small.load()
    alpha = Image.new("L", (nw, nh), 0)
    apx = alpha.load()
    rgb = Image.new("RGB", (nw, nh), (240, 200, 120))
    rpx = rgb.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = px[x, y]
            if a >= 110:
                apx[x, y] = 255
                rpx[x, y] = (r, g, b)
            else:
                apx[x, y] = 0
    q = rgb.quantize(colors=28, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out = q.convert("RGBA")
    out.putalpha(alpha)
    return out


def slice_sheet(path, cols, rows, names):
    src = Image.open(path).convert("RGBA")
    sw, sh = src.size
    cw, ch = sw / float(cols), sh / float(rows)
    poses = []
    for r in range(rows):
        for c in range(cols):
            idx = r * cols + c
            cell = src.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch)))
            cell = remove_bg(cell)
            cell, blob = largest_blob(cell)
            bb = cell.getbbox()
            if bb is None:
                raise SystemExit("%s 第 %d 格没有内容" % (os.path.basename(path), idx))
            name = names[idx] if idx < len(names) else "pose%d" % idx
            touched = bb[0] <= 1 or bb[1] <= 1 or bb[2] >= cell.size[0] - 1 or bb[3] >= cell.size[1] - 1
            print("  %-11s blob=%-7d bbox=%s%s" % (name, blob, bb, "  <-- 贴边，可能被切" if touched else ""))
            poses.append(cell.crop(bb))
    return poses


def shifted(frame, dx=0, dy=1):
    f = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    f.alpha_composite(frame, (dx, dy))
    return f


def build_frames(poses, stand_index, tag):
    """按本图集的站立姿势定缩放比例（保证两张图集里角色一样大），再逐个像素化。"""
    max_h = max(p.size[1] for p in poses)
    max_w = max(p.size[0] for p in poses)
    stand_h = poses[stand_index].size[1]
    scale = min(STAND_H / float(stand_h), MAX_W / float(max_w))
    print("%s: stand_h=%d max_h=%d max_w=%d scale=%.4f" % (tag, stand_h, max_h, max_w, scale))
    out = []
    for p in poses:
        small = pixelize(p, scale)
        f = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        x = (FW - small.size[0]) // 2
        y = BASE_Y - small.size[1]
        f.alpha_composite(small, (max(0, x), max(0, y)))
        out.append(f)
    return out


def main():
    print("主图集:", os.path.basename(SRC_A))
    poses_a = slice_sheet(SRC_A, A_COLS, A_ROWS, A_NAMES)
    print("补充图集:", os.path.basename(SRC_B))
    poses_b = slice_sheet(SRC_B, B_COLS, B_ROWS, B_NAMES)

    # 补充图集偏橙，按主图集待机姿势的中位色做一次整体校色
    ref_a = median_rgb(poses_a[0])
    ref_b = median_rgb(poses_b[4])
    gains = [ref_a[i] / float(max(1, ref_b[i])) for i in range(3)]
    print("校色: A=%s B=%s gain=%s" % (ref_a, ref_b, [round(g, 3) for g in gains]))
    poses_b = [apply_gain(p, gains) for p in poses_b]

    names = A_NAMES + B_NAMES
    frames = build_frames(poses_a, 0, "A") + build_frames(poses_b, 4, "B")

    idx = {n: i for i, n in enumerate(names)}
    # 派生帧
    frames.append(shifted(frames[idx["idle"]], 0, 1))      # 待机呼吸
    idx["idle_b"] = len(frames) - 1
    frames.append(shifted(frames[idx["laugh"]], 0, 1))     # 大笑抖动
    idx["laugh_b"] = len(frames) - 1
    frames.append(shifted(frames[idx["idle"]], -2, 0))     # 轻拳前摇
    idx["idle_back"] = len(frames) - 1

    rows = (len(frames) + SHEET_COLS - 1) // SHEET_COLS
    sheet = Image.new("RGBA", (SHEET_COLS * FW, rows * FH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, ((i % SHEET_COLS) * FW, (i // SHEET_COLS) * FH))
    os.makedirs(OUT_DIR, exist_ok=True)
    sheet.save(os.path.join(OUT_DIR, "sheet.png"))

    def F(*ns):
        return [idx[n] for n in ns]

    anims = {
        "idle":        {"frames": F("idle", "idle_b"), "fps": 3, "loop": True},
        "run":         {"frames": F("run1", "run2", "run3"), "fps": 12, "loop": True},
        "jump":        {"frames": F("jump"), "fps": 1, "loop": True},
        "fall":        {"frames": F("fall"), "fps": 1, "loop": True},
        "crouch":      {"frames": F("crouch"), "fps": 1, "loop": True},
        "block":       {"frames": F("block"), "fps": 1, "loop": True},
        "crouchblock": {"frames": F("crouchblock"), "fps": 1, "loop": True},
        "hit":         {"frames": F("hit", "hit2"), "fps": 8, "loop": True},
        "launch":      {"frames": F("bellyup", "tumble"), "fps": 8, "loop": True},
        "ko":          {"frames": F("ko"), "fps": 1, "loop": True},
        "win":         {"frames": F("win", "win2"), "fps": 4, "loop": True},
        "light1":      {"frames": F("idle_back", "jab"), "fps": 16, "loop": False},
        "light2":      {"frames": F("jab", "cross"), "fps": 16, "loop": False},
        "light3":      {"frames": F("charge", "sidekick"), "fps": 16, "loop": False},
        "heavy":       {"frames": F("charge", "highkick"), "fps": 10, "loop": False},
        "sweep":       {"frames": F("crouch", "sweep"), "fps": 14, "loop": False},
        "air":         {"frames": F("jump", "airkick"), "fps": 14, "loop": False},
        "upper":       {"frames": F("squat", "upper"), "fps": 14, "loop": False},
        "spin":        {"frames": F("charge", "spin", "airkick", "spin"), "fps": 16, "loop": True},
        "dashkick":    {"frames": F("run3", "dashkick"), "fps": 14, "loop": False},
        "special":     {"frames": F("laugh", "laugh_b"), "fps": 12, "loop": True},
    }
    # 气弹：补充图集里的"双手前推"姿势（最大的连通块里如果混进了火球，宽度会超过 480 像素，就不用）
    cast_ok = poses_b[1].size[0] < 480
    if cast_ok:
        anims["cast"] = {"frames": F("cast"), "fps": 12, "loop": False}
    print("气弹专用帧:", "有（宽 %d）" % poses_b[1].size[0] if cast_ok else "无（沿用大笑）")

    config = {
        "name": "奶蛙",
        "cols": SHEET_COLS,
        "frame": [FW, FH],
        "feet_offset": [0, -(BASE_Y - FH // 2)],
        "scale": 3.0,
        "body_w": 28,
        "body_h": 140,
        "crouch_h": 105,
        "special_fx": "sound",
        "special_sfx": "laugh",
        "special_dur": 1.2,
        "special_a0": 0.35,
        "proj_y": -100,
        "proj_scale": 4.0,
        "anims": anims,
        "accent": "8fd06a",
    }
    with open(os.path.join(OUT_DIR, "config.json"), "w", encoding="utf-8") as f:
        json.dump(config, f, ensure_ascii=False, indent=2)

    prev = Image.new("RGBA", (sheet.size[0] * 3, sheet.size[1] * 3), (70, 74, 92, 255))
    prev.alpha_composite(sheet.resize((sheet.size[0] * 3, sheet.size[1] * 3), Image.NEAREST))
    prev.save(PREVIEW)
    print("frames:", len(frames), "sheet:", sheet.size, "preview:", PREVIEW)


if __name__ == "__main__":
    main()
