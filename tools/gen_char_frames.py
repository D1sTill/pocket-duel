# -*- coding: utf-8 -*-
"""
生成两名像素角色（p1 赤焰 / p2 苍雷）的帧序列图集与动画映射。
画布 64x64，脚底基线 y=60，脚心 x=32。角色默认朝右（+x）。
输出:
  art/chars/<name>/sheet.png   5列x5行 = 25 帧
  scripts/fight/char_frames.gd 动画映射常量
  art/fx/fx_sheet.png          特效图集(命中火花/气功波/尘土)
"""
import os, math, json
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FW, FH = 64, 64
BASE_X, BASE_Y = 32, 60

PALETTES = {
    "p1": dict(  # 赤焰：红衣金带
        skin=(244, 196, 156), skin_d=(204, 148, 110),
        gi=(220, 62, 52), gi_d=(150, 32, 44),
        belt=(246, 204, 72), hair=(48, 34, 44), band=(250, 240, 220),
        outline=(34, 18, 28), glow=(255, 190, 80),
    ),
    "p2": dict(  # 苍雷：蓝衣银带
        skin=(238, 186, 146), skin_d=(196, 140, 104),
        gi=(52, 116, 222), gi_d=(28, 62, 156),
        belt=(226, 236, 250), hair=(232, 240, 252), band=(90, 230, 240),
        outline=(18, 22, 44), glow=(110, 220, 255),
    ),
}

# ---------------------------------------------------------------- 姿势表
def P(**kw):
    d = dict(lean=0, crouch=0, head=(0, 0), arm_f=(7, 9), arm_b=(-6, 9),
             leg_f=(5, 26), leg_b=(-5, 26), shift=(0, 0), rot=0.0,
             fx=None, body=0)
    d.update(kw)
    return d

ANIMS = [
    ("idle",   4,  True,  [P(), P(body=1)]),
    ("run",    10, True,  [P(lean=3, arm_f=(6, 6), arm_b=(-7, 5), leg_f=(9, 22), leg_b=(-8, 20)),
                           P(lean=3, arm_f=(8, 8), arm_b=(-8, 8), leg_f=(4, 25), leg_b=(-3, 25), crouch=1),
                           P(lean=3, arm_f=(-6, 5), arm_b=(7, 6), leg_f=(-8, 20), leg_b=(9, 22)),
                           P(lean=3, arm_f=(-8, 8), arm_b=(8, 8), leg_f=(-3, 25), leg_b=(4, 25), crouch=1)]),
    ("jump",   8,  True,  [P(arm_f=(6, -6), arm_b=(-6, -4), leg_f=(6, 16), leg_b=(-6, 22), shift=(0, -6)),
                           P(arm_f=(8, -3), arm_b=(-8, -2), leg_f=(7, 20), leg_b=(-5, 24), shift=(0, -4))]),
    ("crouch", 1,  True,  [P(crouch=11, lean=2, arm_f=(8, 5), arm_b=(-4, 6), leg_f=(9, 15), leg_b=(-6, 15), head=(1, 3))]),
    ("light1", 16, False, [P(arm_f=(2, 4), arm_b=(-5, 7), lean=-1),
                           P(arm_f=(16, 1), arm_b=(-6, 8), lean=3, fx=("punch", 20, -6)),
                           P(arm_f=(11, 4), arm_b=(-6, 8), lean=2)]),
    ("light2", 16, False, [P(arm_b=(4, 3), arm_f=(2, 8), lean=0),
                           P(arm_b=(17, 0), arm_f=(-3, 9), lean=3, fx=("punch", 21, -8))]),
    ("light3", 16, False, [P(lean=-2, arm_f=(4, 5), arm_b=(-6, 6), leg_f=(6, 24), leg_b=(-4, 24)),
                           P(lean=4, arm_f=(6, 6), arm_b=(-8, 4), leg_f=(18, 12), leg_b=(-5, 26), fx=("kick", 20, -10))]),
    ("heavy",  8,  False, [P(lean=-4, arm_f=(-4, 6), arm_b=(-8, 4), crouch=2, leg_f=(4, 24), leg_b=(-7, 24)),
                           P(lean=6, arm_f=(10, 2), arm_b=(-9, 6), leg_f=(22, 4), leg_b=(-5, 26), crouch=-1, fx=("kick", 24, -16)),
                           P(lean=3, arm_f=(8, 5), arm_b=(-8, 6), leg_f=(12, 18), leg_b=(-5, 26))]),
    ("special", 9,  False, [P(lean=-3, crouch=4, arm_f=(-5, 6), arm_b=(-9, 5), leg_f=(7, 22), leg_b=(-8, 22)),
                            P(lean=5, crouch=5, arm_f=(16, 2), arm_b=(13, 4), leg_f=(9, 21), leg_b=(-9, 21), fx=("burst", 18, -2)),
                            P(lean=3, crouch=3, arm_f=(12, 4), arm_b=(9, 6), leg_f=(8, 23), leg_b=(-8, 23))]),
    ("block",  1,  True,  [P(lean=-2, crouch=2, arm_f=(7, -2), arm_b=(5, 1), leg_f=(6, 24), leg_b=(-7, 24), head=(1, 1))]),
    ("hit",    1,  True,  [P(lean=-6, head=(-3, -1), arm_f=(2, 10), arm_b=(-9, 4), leg_f=(5, 25), leg_b=(-7, 24), crouch=1)]),
    ("launch", 1,  True,  [P(lean=-4, head=(-2, -2), arm_f=(8, -6), arm_b=(-10, -4), leg_f=(10, 14), leg_b=(6, 20), rot=-55, shift=(0, -14))]),
    ("ko",     1,  True,  [P(lean=-2, arm_f=(9, 4), arm_b=(-10, 5), leg_f=(11, 6), leg_b=(9, 10), rot=-90, shift=(10, 18))]),
    ("win",    4,  True,  [P(arm_f=(6, -11), arm_b=(-6, -11), head=(0, -1)),
                           P(arm_f=(7, -12), arm_b=(-7, -12), head=(0, -2), body=1)]),
    # ---- 新增招式帧（追加在末尾，不影响原有帧号）----
    ("sweep",  14, False, [P(crouch=12, lean=2, arm_f=(6, 6), arm_b=(-6, 4), leg_f=(8, 14), leg_b=(-6, 14), head=(1, 3)),
                           P(crouch=13, lean=4, arm_f=(4, 8), arm_b=(-8, 5), leg_f=(22, 12), leg_b=(-4, 14), head=(2, 4), fx=("kick", 22, -3)),
                           P(crouch=12, lean=3, arm_f=(5, 7), arm_b=(-7, 5), leg_f=(14, 13), leg_b=(-5, 14), head=(1, 3))]),
    ("air",    14, False, [P(lean=3, arm_f=(8, -2), arm_b=(-8, -4), leg_f=(14, 16), leg_b=(-6, 12), shift=(0, -6), rot=18),
                           P(lean=5, arm_f=(10, 0), arm_b=(-9, -3), leg_f=(20, 12), leg_b=(-7, 14), shift=(0, -6), rot=26, fx=("kick", 22, -8))]),
    ("upper",  14, False, [P(crouch=6, lean=-2, arm_f=(2, 10), arm_b=(-6, 6), leg_f=(6, 22), leg_b=(-6, 22)),
                           P(lean=2, arm_f=(6, -14), arm_b=(-7, 4), leg_f=(6, 20), leg_b=(-5, 24), shift=(0, -8), fx=("punch", 10, -30)),
                           P(lean=1, arm_f=(5, -10), arm_b=(-6, 5), leg_f=(5, 22), leg_b=(-5, 25), shift=(0, -5))]),
    ("spin",   16, True,  [P(lean=4, arm_f=(10, 2), arm_b=(-10, 2), leg_f=(20, 8), leg_b=(-4, 22), rot=10, fx=("kick", 22, -12)),
                           P(lean=0, arm_f=(4, -8), arm_b=(-4, -8), leg_f=(4, 24), leg_b=(-4, 24), crouch=2),
                           P(lean=-4, arm_f=(-10, 2), arm_b=(10, 2), leg_f=(-4, 22), leg_b=(20, 8), rot=-10, fx=("kick", -18, -12))]),
]

def rot_pt(p, c, deg):
    if deg == 0:
        return p
    a = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))

def draw_fighter(pose, pal):
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    body = pose["body"]
    hip = (BASE_X, BASE_Y - 26 + pose["crouch"] + body)
    neck = (hip[0] + pose["lean"], hip[1] - 15)
    head = (neck[0] + pose["head"][0], neck[1] - 6 + pose["head"][1])
    sh_f = (neck[0] + 4, neck[1] + 3)
    sh_b = (neck[0] - 4, neck[1] + 3)
    hand_f = (sh_f[0] + pose["arm_f"][0], sh_f[1] + pose["arm_f"][1])
    hand_b = (sh_b[0] + pose["arm_b"][0], sh_b[1] + pose["arm_b"][1])
    foot_f = (hip[0] + pose["leg_f"][0], hip[1] + pose["leg_f"][1])
    foot_b = (hip[0] + pose["leg_b"][0], hip[1] + pose["leg_b"][1])
    c = (BASE_X, BASE_Y - 24)

    pts = dict(hip=hip, neck=neck, head=head, sh_f=sh_f, sh_b=sh_b,
               hand_f=hand_f, hand_b=hand_b, foot_f=foot_f, foot_b=foot_b)
    for k in pts:
        p = rot_pt(pts[k], c, pose["rot"])
        pts[k] = (p[0] + pose["shift"][0], p[1] + pose["shift"][1])
    hip, neck, head = pts["hip"], pts["neck"], pts["head"]
    sh_f, sh_b = pts["sh_f"], pts["sh_b"]
    hand_f, hand_b = pts["hand_f"], pts["hand_b"]
    foot_f, foot_b = pts["foot_f"], pts["foot_b"]

    def knee(h, f, bend=3):
        mx, my = (h[0] + f[0]) / 2, (h[1] + f[1]) / 2
        return (mx + bend, my)

    def limb(a, b, w, col, col_d):
        d.line([a, b], fill=col, width=w)
        d.line([(a[0] + 1, a[1]), (b[0] + 1, b[1])], fill=col_d, width=max(1, w // 3))

    def arm(sh, hand, col, col_d):
        el = ((sh[0] + hand[0]) / 2 - 1, (sh[1] + hand[1]) / 2 + 1)
        limb(sh, el, 4, col, col_d)
        limb(el, hand, 4, col, col_d)
        d.ellipse([hand[0] - 2, hand[1] - 2, hand[0] + 2, hand[1] + 2], fill=pal["skin"])

    def leg(h, f, col, col_d):
        k = knee(h, f)
        limb(h, k, 5, col, col_d)
        limb(k, f, 5, col, col_d)
        d.rectangle([f[0] - 2, f[1] - 1, f[0] + 4, f[1] + 1], fill=pal["skin_d"])

    # 后侧肢体
    arm(sh_b, hand_b, pal["gi_d"], pal["outline"])
    leg(hip, foot_b, pal["gi_d"], pal["outline"])
    # 躯干
    d.polygon([(hip[0] - 5, hip[1]), (hip[0] + 5, hip[1]),
               (neck[0] + 6, neck[1] + 1), (neck[0] - 6, neck[1] + 1)], fill=pal["gi"])
    d.polygon([(hip[0] + 1, hip[1]), (hip[0] + 5, hip[1]),
               (neck[0] + 6, neck[1] + 1), (neck[0] + 2, neck[1] + 1)], fill=pal["gi_d"])
    d.line([(hip[0] - 5, hip[1]), (hip[0] + 5, hip[1])], fill=pal["belt"], width=2)
    d.line([(neck[0] - 3, neck[1] + 2), (hip[0] + 2, hip[1] - 1)], fill=pal["belt"], width=1)
    # 前侧腿
    leg(hip, foot_f, pal["gi"], pal["gi_d"])
    # 头
    hx, hy = head
    d.rectangle([hx - 5, hy - 5, hx + 5, hy + 5], fill=pal["skin"])
    d.rectangle([hx + 2, hy - 5, hx + 5, hy + 5], fill=pal["skin_d"])
    d.rectangle([hx - 6, hy - 7, hx + 6, hy - 3], fill=pal["hair"])          # 头发
    d.rectangle([hx - 6, hy - 3, hx - 4, hy + 1], fill=pal["hair"])
    d.line([(hx - 6, hy - 3), (hx + 6, hy - 3)], fill=pal["band"], width=1)  # 头带
    d.line([(hx - 6, hy - 3), (hx - 10, hy - 1)], fill=pal["band"], width=1)  # 飘带
    d.point([(hx + 2, hy + 1)], fill=pal["outline"])                         # 眼睛
    d.point([(hx + 4, hy + 1)], fill=pal["outline"])
    # 前侧手臂
    arm(sh_f, hand_f, pal["gi"], pal["gi_d"])

    # 描边
    px = img.load()
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    opx = out.load()
    oc = pal["outline"]
    for y in range(FH):
        for x in range(FW):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < FW and 0 <= ny < FH and px[nx, ny][3] > 0:
                        opx[x, y] = oc + (255,)
                        break
    out.alpha_composite(img)

    # 攻击特效
    if pose["fx"]:
        kind, ex, ey = pose["fx"]
        d2 = ImageDraw.Draw(out)
        gx, gy = BASE_X + ex, BASE_Y + ey
        g = pal["glow"]
        if kind == "punch":
            d2.arc([gx - 9, gy - 9, gx + 9, gy + 9], -50, 50, fill=g + (255,), width=2)
            d2.arc([gx - 5, gy - 7, gx + 5, gy + 7], -40, 40, fill=(255, 255, 255, 255), width=1)
        elif kind == "kick":
            d2.arc([gx - 12, gy - 12, gx + 12, gy + 12], -70, 40, fill=g + (255,), width=3)
            d2.arc([gx - 8, gy - 10, gx + 8, gy + 10], -60, 30, fill=(255, 255, 255, 255), width=1)
        elif kind == "burst":
            d2.ellipse([gx - 6, gy - 8, gx + 6, gy + 8], outline=g + (255,), width=2)
            d2.ellipse([gx - 3, gy - 5, gx + 3, gy + 5], fill=(255, 255, 255, 255))
    return out

def build_sheet(name):
    pal = PALETTES[name]
    frames, mapping = [], {}
    idx = 0
    for anim, fps, loop, poses in ANIMS:
        ids = []
        for p in poses:
            frames.append(draw_fighter(p, pal))
            ids.append(idx)
            idx += 1
        mapping[anim] = dict(frames=ids, fps=fps, loop=loop)
    cols = 5
    rows = math.ceil(len(frames) / cols)
    sheet = Image.new("RGBA", (cols * FW, rows * FH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, ((i % cols) * FW, (i // cols) * FH))
    outdir = os.path.join(ROOT, "art", "chars", name)
    os.makedirs(outdir, exist_ok=True)
    sheet.save(os.path.join(outdir, "sheet.png"))
    return sheet, mapping

# ---------------------------------------------------------------- 特效
def build_fx():
    W = 32
    sheet = Image.new("RGBA", (W * 11, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheet)
    # 0-2 命中火花
    for i, r in enumerate((4, 9, 13)):
        cx, cy = i * W + 16, 16
        a = 255 - i * 70
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 240, 180, a), width=2)
        for k in range(8):
            ang = k * math.pi / 4
            x1, y1 = cx + math.cos(ang) * (r - 2), cy + math.sin(ang) * (r - 2)
            x2, y2 = cx + math.cos(ang) * (r + 4), cy + math.sin(ang) * (r + 4)
            d.line([(x1, y1), (x2, y2)], fill=(255, 200, 90, a), width=1)
        if i == 0:
            d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(255, 255, 255, 255))
    # 3-5 气功波
    for i in range(3):
        cx, cy = (3 + i) * W + 16, 16
        d.ellipse([cx - 6, cy - 11, cx + 8, cy + 11], fill=(120, 220, 255, 230))
        d.ellipse([cx - 3, cy - 7, cx + 5, cy + 7], fill=(255, 255, 255, 255))
        d.arc([cx - 12, cy - 13, cx + 2, cy + 13], 120, 240, fill=(200, 245, 255, 200), width=2)
        d.arc([cx - 15 + i, cy - 9, cx - 1 + i, cy + 9], 120, 240, fill=(200, 245, 255, 140), width=1)
    # 6-7 尘土
    for i in range(2):
        cx, cy = (6 + i) * W + 16, 24
        r = 4 + i * 3
        d.ellipse([cx - r, cy - r // 2, cx + r, cy + r // 2], fill=(210, 200, 180, 180 - i * 70))
        d.ellipse([cx - r + 3, cy - r // 2 - 3, cx + r - 5, cy], fill=(230, 222, 200, 150 - i * 60))
    # 8-10 声波（笑声攻击）：从左向右扩散的同心弧
    for i in range(3):
        cx, cy = (8 + i) * W + 5, 16
        for k in range(3 + i):
            r = 6 + k * 5
            a = 255 - k * 45 - i * 15
            if r > 25:
                break
            d.arc([cx - r, cy - r, cx + r, cy + r], -46, 46, fill=(60, 40, 20, 200), width=4)
            d.arc([cx - r, cy - r, cx + r, cy + r], -46, 46, fill=(255, 226, 90, max(90, a)), width=3)
            d.arc([cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1], -36, 36,
                  fill=(255, 255, 255, max(60, a - 40)), width=1)
    outdir = os.path.join(ROOT, "art", "fx")
    os.makedirs(outdir, exist_ok=True)
    sheet.save(os.path.join(outdir, "fx_sheet.png"))


P2_DEFAULT = {
    "name": "苍雷", "cols": 5, "frame": [64, 64], "feet_offset": [0, -28], "scale": 3.0,
    "body_w": 17, "body_h": 126, "crouch_h": 84,
    "special_fx": "wave", "special_sfx": "wave", "special_dur": 0.55, "special_a0": 0.16,
    "proj_y": -84, "proj_scale": 3.0,
}
P1_DEFAULT = {
    "name": "赤焰", "cols": 5, "frame": [64, 64], "feet_offset": [0, -28], "scale": 3.0,
    "body_w": 17, "body_h": 126, "crouch_h": 84,
    "special_fx": "wave", "special_sfx": "wave", "special_dur": 0.55, "special_a0": 0.16,
    "proj_y": -84, "proj_scale": 3.0,
}


def _gd_value(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return ("%.3f" % v).rstrip("0").rstrip(".") if v != int(v) else "%.1f" % v
    if isinstance(v, list):
        return "[" + ", ".join(_gd_value(x) for x in v) + "]"
    if isinstance(v, str):
        return '"%s"' % v
    return str(v)


def _gd_anims(anims, indent="\t\t\t"):
    s = "{\n"
    for k, v in anims.items():
        s += '%s"%s": {"frames": %s, "fps": %s, "loop": %s},\n' % (
            indent, k, _gd_value(v["frames"]), _gd_value(v["fps"]), _gd_value(v["loop"]))
    return s + indent[:-1] + "}"


def _gd_char(cfg, anims):
    s = "{\n"
    s += '\t\t"cols": %s,\n' % _gd_value(cfg["cols"])
    s += '\t\t"frame": Vector2i(%d, %d),\n' % (cfg["frame"][0], cfg["frame"][1])
    s += '\t\t"feet": Vector2(%s, %s),\n' % (_gd_value(float(cfg["feet_offset"][0])), _gd_value(float(cfg["feet_offset"][1])))
    for key in ("scale", "body_w", "body_h", "crouch_h", "special_dur", "special_a0", "proj_y", "proj_scale"):
        s += '\t\t"%s": %s,\n' % (key, _gd_value(float(cfg[key])))
    for key in ("special_fx", "special_sfx"):
        s += '\t\t"%s": "%s",\n' % (key, cfg[key])
    s += '\t\t"anims": %s,\n' % _gd_anims(anims)
    return s + "\t}"


def main():
    s2, m2 = build_sheet("p2")
    build_fx()
    cfg_path = os.path.join(ROOT, "art", "chars", "p1", "config.json")
    if os.path.exists(cfg_path):
        cfg = json.load(open(cfg_path, encoding="utf-8"))
        p1_anims = cfg["anims"]
        s1 = Image.open(os.path.join(ROOT, "art", "chars", "p1", "sheet.png")).convert("RGBA")
        print("p1 使用外部角色图集:", cfg.get("name", ""))
    else:
        s1, p1_anims = build_sheet("p1")
        cfg = P1_DEFAULT
    # 名册统一由 tools/gen_roster.py 生成（scripts/fight/roster.gd），这里不再写 char_frames.gd
    print("ok")

if __name__ == "__main__":
    main()
