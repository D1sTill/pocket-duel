# -*- coding: utf-8 -*-
"""
把「奶蛙」的单帧素材装进游戏图集。

用法:
  python tools\\install_frog_frames.py                # 默认读 E:\\像素素材\\奶蛙\\单帧
  python tools\\install_frog_frames.py --src D:\\某目录\\单帧
  python tools\\install_frog_frames.py --from-atlas   # 直接改了素材目录的图集时：先把图集里变了的帧回写进单帧，再重拼
  python tools\\install_frog_frames.py --force        # 图集被改过也照样按单帧重拼（会丢掉图集里的改动）

做的事:
  1. 读 单帧/frame_XX.png（按编号排序，64x64 透明底）
  2. 缺 frame_33.png（跑步换脚帧）时自动补一张: 把 frame_02 的腿部区域左右镜像，
     得到"另一只脚迈到前面"的姿势，像素完全来自你改过的素材，风格一致
  3. 脚底对齐: 每帧最下面一行像素对齐到基线（默认第 60 行；30/31 两帧本来就故意低 1 像素），
     只往上挪、不会往下拉，也不会改任何像素颜色
  4. 拼成 6 列图集，写到 art/chars/p1/sheet.png（游戏用）和素材目录的
     奶蛙_图集_6列x6行_36帧.png / 奶蛙_config.json / 奶蛙_图集_放大预览x4.png
  5. 更新 art/chars/p1/config.json 里 run 动画的帧序列

保护图集里的改动:
  每次同步都把素材目录图集的文件指纹记进 config.json（atlas_sha1）。下次运行时指纹对不上，
  说明你直接改过图集（单帧里没有这些改动），脚本会停下来，不会把图集覆盖掉：
  加 --from-atlas 保留改动（会改写单帧里对不上的帧），或加 --force 放弃改动。

改完素材后重新跑一遍即可；想换跑步帧序列，改下面的 RUN_FRAMES / RUN_FPS。
"""
import argparse
import hashlib
import json
import math
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "art", "chars", "p1")
DEFAULT_SRC = r"E:\像素素材\奶蛙\单帧"
ATLAS_NAME = "奶蛙_图集_6列x6行_36帧.png"
CONFIG_NAME = "奶蛙_config.json"
PREVIEW_NAME = "奶蛙_图集_放大预览x4.png"

FW, FH = 64, 64
COLS = 6
## 脚底基线: 帧内容最下面一行的"下边缘"（不含）落在这一行上
BASE_Y = 60
## 本来就故意比基线低 1 像素的帧（待机呼吸 / 大笑抖动）
EXTRA_DROP = {30: 1, 31: 1}
## 补出来的换脚帧: 源帧 + 镜像中心 x + 从哪一行开始镜像
LEFT_FOOT = {"index": 33, "from": 2, "cx": 31, "yc": 46}
## 跑步动画: 右脚迈出(2) → 并腿(3) → 左脚迈出(33) → 并腿(3)，两脚交替
RUN_FRAMES = [2, 3, 33, 3]
RUN_FPS = 12


def is_frame_name(name):
    n = name.lower()
    return n.startswith("frame_") and n.endswith(".png")


def sha1_of(path):
    with open(path, "rb") as f:
        return hashlib.sha1(f.read()).hexdigest()


def load_frames(src):
    names = sorted(n for n in os.listdir(src) if is_frame_name(n))
    frames = []
    for n in names:
        idx = int(n[6:-4])
        im = Image.open(os.path.join(src, n)).convert("RGBA")
        if im.size != (FW, FH):
            raise SystemExit("%s 尺寸是 %s，应该为 %dx%d" % (n, im.size, FW, FH))
        frames.append((idx, im))
    return frames


def cut_atlas(path):
    """把图集按 64x64 切回单帧（只取有内容的格子），返回 [(帧号, 图)]。"""
    sheet = Image.open(path).convert("RGBA")
    if sheet.width % FW or sheet.height % FH:
        raise SystemExit("%s 尺寸是 %s，不是 %dx%d 的整数倍" % (path, sheet.size, FW, FH))
    cols, rows = sheet.width // FW, sheet.height // FH
    cells = []
    for i in range(cols * rows):
        x, y = (i % cols) * FW, (i // cols) * FH
        cell = sheet.crop((x, y, x + FW, y + FH))
        if cell.getbbox() is not None:
            cells.append((i, cell))
    return cells


def mirror_legs(im, cx, yc):
    """把 yc 行以下（含）的内容按 cx 左右镜像：前腿换到后面、后腿换到前面。"""
    px = im.load()
    out = im.copy()
    opx = out.load()
    for y in range(yc, FH):
        for x in range(FW):
            sx = 2 * cx - x
            opx[x, y] = px[sx, y] if 0 <= sx < FW else (0, 0, 0, 0)
    return out


def align_feet(im, idx):
    """整帧往上挪，让脚底落在基线上（只往上挪）。"""
    bb = im.getbbox()
    if bb is None:
        return im, 0
    target = BASE_Y + EXTRA_DROP.get(idx, 0)
    dy = bb[3] - target
    if dy <= 0:
        return im, 0
    out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    out.alpha_composite(im, (0, -dy))
    return out, dy


def build_sheet(frames):
    """脚底对齐后拼成 6 列图集，返回 (图集, [(帧号, 上移像素)])。"""
    rows = int(math.ceil(len(frames) / float(COLS)))
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    moved = []
    for k, (idx, im) in enumerate(frames):
        aligned, dy = align_feet(im, idx)
        if dy:
            moved.append((idx, dy))
        sheet.paste(aligned, ((k % COLS) * FW, (k // COLS) * FH))
    return sheet, moved


def checker(w, h, size=8):
    bg = Image.new("RGBA", (w, h), (58, 62, 78, 255))
    px = bg.load()
    for y in range(h):
        for x in range(w):
            if (x // size + y // size) % 2 == 0:
                px[x, y] = (74, 78, 96, 255)
    return bg


def atlas_unsynced(cfg, src, atlas_path):
    """素材目录的图集在上次同步后是否被直接改过（单帧里没有这些改动）。"""
    if not os.path.isfile(atlas_path):
        return False
    rec = cfg.get("atlas_sha1", "")
    if rec:
        return sha1_of(atlas_path) != rec
    # 老配置没有指纹：退回"图集比所有单帧都新"
    mtimes = [os.path.getmtime(os.path.join(src, n)) for n in os.listdir(src) if is_frame_name(n)]
    if not mtimes:
        return False
    return os.path.getmtime(atlas_path) > max(mtimes) + 5.0


def write_back_from_atlas(src, atlas_path):
    """把图集里与单帧不一致的帧回写进单帧，返回被改写的帧号。

    图集里的格子是"脚底对齐后"的样子，所以先把单帧也对齐一遍再比，
    否则只是被脚本上移过的帧会被当成有改动而白白改写一遍。"""
    changed = []
    for idx, cell in cut_atlas(atlas_path):
        p = os.path.join(src, "frame_%02d.png" % idx)
        if os.path.isfile(p):
            old = Image.open(p).convert("RGBA")
            old, _ = align_feet(old, idx)
            if old.size == cell.size and old.tobytes() == cell.tobytes():
                continue
        cell.save(p)
        changed.append(idx)
    return changed


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.environ.get("FROG_SRC", DEFAULT_SRC))
    ap.add_argument("--from-atlas", action="store_true",
                    help="把素材目录图集里变了的帧回写进单帧，再按单帧重拼（会改写单帧）")
    ap.add_argument("--force", action="store_true",
                    help="图集被改过也照样按单帧重拼（会丢掉图集里的改动）")
    args = ap.parse_args()
    src = args.src
    if not os.path.isdir(src):
        raise SystemExit("找不到单帧目录: %s" % src)
    asset_dir = os.path.dirname(src.rstrip("\\/"))
    atlas_path = os.path.join(asset_dir, ATLAS_NAME)
    cfg_path = os.path.join(OUT_DIR, "config.json")
    with open(cfg_path, encoding="utf-8") as f:
        cfg = json.load(f)

    # ---- 图集在上次同步后被直接改过：停下来，别把图集覆盖掉
    if not (args.from_atlas or args.force) and atlas_unsynced(cfg, src, atlas_path):
        raise SystemExit(
            "素材目录的图集在上次同步后被改过（%s），单帧里没有这些改动。\n"
            "这次什么都没动：游戏图集、单帧、素材目录的图集都保持原样。\n"
            "  保留图集里的改动：python tools\\install_frog_frames.py --from-atlas（会改写单帧里对不上的帧）\n"
            "  放弃图集里的改动：python tools\\install_frog_frames.py --force"
            % ATLAS_NAME)

    # ---- 图集 → 单帧
    if args.from_atlas:
        if not os.path.isfile(atlas_path):
            raise SystemExit("找不到图集: %s" % atlas_path)
        changed = write_back_from_atlas(src, atlas_path)
        print("从图集回写单帧: %s"
              % (", ".join("frame_%02d" % i for i in changed) or "无（图集与单帧一致）"))

    frames = load_frames(src)
    have = {i for i, _ in frames}

    # ---- 补左脚跑步帧
    lf = LEFT_FOOT
    if lf["index"] not in have:
        if lf["from"] not in have:
            raise SystemExit("缺 frame_%02d.png，没法生成换脚帧" % lf["from"])
        src_im = dict(frames)[lf["from"]]
        new = mirror_legs(src_im, lf["cx"], lf["yc"])
        new.save(os.path.join(src, "frame_%02d.png" % lf["index"]))
        frames.append((lf["index"], new))
        frames.sort(key=lambda t: t[0])
        print("补帧: frame_%02d.png（由 frame_%02d 腿部镜像 cx=%d yc=%d）"
              % (lf["index"], lf["from"], lf["cx"], lf["yc"]))
    else:
        print("frame_%02d.png 已存在，直接使用" % lf["index"])

    # ---- 对齐 + 拼图集
    sheet, moved = build_sheet(frames)
    print("帧数: %d  图集: %dx%d (%d 列 x %d 行)"
          % (len(frames), sheet.size[0], sheet.size[1], COLS, sheet.size[1] // FH))
    print("脚底对齐上移的帧: %s" % (", ".join("%d→%dpx" % (i, d) for i, d in moved) or "无"))

    os.makedirs(OUT_DIR, exist_ok=True)
    sheet.save(os.path.join(OUT_DIR, "sheet.png"))

    # ---- config.json（保留原有全部字段，只改 run；记下素材目录图集的指纹）
    cfg["cols"] = COLS
    cfg["frame"] = [FW, FH]
    cfg["anims"]["run"] = {"frames": list(RUN_FRAMES), "fps": RUN_FPS, "loop": True}
    if os.path.isdir(asset_dir):
        sheet.save(atlas_path)
        cfg["atlas_sha1"] = sha1_of(atlas_path)
    with open(cfg_path, "w", encoding="utf-8") as f:
        json.dump(cfg, f, ensure_ascii=False, indent=2)
    print("run 动画: frames=%s fps=%d" % (RUN_FRAMES, RUN_FPS))

    # ---- 素材目录同步一份（配置 / 放大预览；图集已在上面写好）
    if os.path.isdir(asset_dir):
        with open(os.path.join(asset_dir, CONFIG_NAME), "w", encoding="utf-8") as f:
            json.dump(cfg, f, ensure_ascii=False, indent=2)
        prev = checker(sheet.size[0] * 4, sheet.size[1] * 4)
        prev.alpha_composite(sheet.resize((sheet.size[0] * 4, sheet.size[1] * 4), Image.NEAREST))
        prev.save(os.path.join(asset_dir, PREVIEW_NAME))
        print("已同步到素材目录:", asset_dir)
    print("wrote", os.path.join(OUT_DIR, "sheet.png"))


if __name__ == "__main__":
    main()
