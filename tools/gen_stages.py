# -*- coding: utf-8 -*-
"""
生成 Godot 用的舞台数据 scripts/fight/stage_data.gd。

平台不再程序绘制，而是直接用地图背景（art/stages/gen/<id>.png）里本身就有的凹凸面：
岩石、木箱、铁桶、空调外机、屋顶边沿……坐标都是在对齐后的 1920x1080 背景上量的，
换算成舞台坐标：x 不变，y = 背景像素 y - 地面顶线（900，向上为负）。

  solids  = 落在大地上的实体（岩石 / 木箱 / 铁桶 / 管道柱），四面挡人
  oneways = 薄沿或靠后的结构（屋檐 / 外机顶 / 墙裙 / 远处的石头），只能从上方落脚

改了 RELIEF 之后：先跑本脚本（生成碰撞数据），再跑 tools/gen_stage_art.py（合成背景）。
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 1920.0, 1080.0
FLOOR_Y = 900.0

META = {
    "roof":   dict(name="天台",   accent="f2b632", blurb="夜色天台 · 外机平台"),
    "club":   dict(name="地下拳馆", accent="e2703a", blurb="地下拳馆 · 箱桶铁管"),
    "bamboo": dict(name="竹林",   accent="6fbf73", blurb="晨雾竹林 · 岩石错落"),
}
ORDER = ["roof", "club", "bamboo"]

# 背景整体上移的像素数（让地面线落在更合适的位置）。只影响背景图，RELIEF 里已经是换算后的值。
SHIFT = {"club": 85}

# 地图自身的凹凸面：(x, 顶面 y, 宽, 高, 说明)，舞台坐标
RELIEF = {
    "roof": dict(
        solids=[
            (1170, -105, 187, 105, "屋顶上的空调外机（从右侧矮楼那台复制过来，当垫脚石）"),
        ],
        oneways=[
            (1335, -184, 585, 20, "右侧矮楼屋顶边沿"),
            (1397, -224, 83, 20, "矮楼上的小外机"),
            (1510, -288, 180, 20, "大外机顶"),
            (1725, -406, 80, 20, "墙上外机（左）"),
            (1870, -395, 50, 20, "墙上外机（右）"),
        ],
    ),
    "club": dict(
        solids=[
            (1172, -66, 128, 66, "木箱"),
            (1387, -126, 91, 126, "铁桶（两只并排）"),
            (1588, -900, 44, 900, "粗铁管柱（右侧墙）"),
        ],
        oneways=[
            (297, -141, 104, 20, "木台阶（左）"),
            (403, -173, 100, 20, "水泥墩（左）"),
            (509, -94, 125, 20, "木箱（左）"),
            (660, -128, 727, 20, "砖墙腰线"),
        ],
    ),
    "bamboo": dict(
        solids=[
            (288, -122, 144, 122, "左侧岩石"),
            (1235, -92, 80, 92, "右侧矮石"),
            (1435, -120, 140, 120, "右侧前石"),
            (1800, -228, 120, 228, "最右大石"),
        ],
        oneways=[
            (740, -96, 80, 20, "石灯笼旁的小石"),
            (1385, -194, 130, 20, "右侧主石（靠后）"),
        ],
    ),
}


def gd_rect(r):
    return "Rect2(%s, %s, %s, %s)" % tuple(
        ("%.1f" % v).rstrip("0").rstrip(".") for v in r[:4])


def build(pid):
    rel = RELIEF[pid]
    solids = [tuple(r[:4]) for r in rel["solids"]]
    oneways = [tuple(r[:4]) for r in rel["oneways"]]
    # top 只看能站上去的面；通顶的墙（高 >= 600）不算
    top = min([r[1] for r in solids + oneways if r[3] < 600] + [0.0])
    report = []
    for kind, rows in (("solid", rel["solids"]), ("oneway", rel["oneways"])):
        for r in rows:
            report.append("  %-7s x=%7.1f y=%8.1f w=%7.1f h=%6.1f  %s" % (
                kind, r[0], r[1], r[2], r[3], r[4]))
    return dict(floor_y=FLOOR_Y, solids=solids, oneways=oneways,
                top=top, report=report)


def main():
    lines = ["# 本文件由 tools/gen_stages.py 自动生成，请勿手改",
             "class_name StageData", "",
             "## 舞台数据：背景图 + 平台碰撞（坐标原点在地面顶线，x 向右，y 向上为负）",
             "## 平台全部是地图背景里自带的凹凸面，矩形见 tools/gen_stages.py 的 RELIEF",
             "",
             "const ORDER := [\"roof\", \"club\", \"bamboo\"]", "",
             "const STAGES := {"]
    for pid in ORDER:
        st = build(pid)
        m = META[pid]
        print("== %s (floor_y=%.1f, top=%.1f)" % (pid, st["floor_y"], st["top"]))
        print("\n".join(st["report"]))
        lines.append('\t"%s": {' % pid)
        lines.append('\t\t"id": "%s",' % pid)
        lines.append('\t\t"name": "%s",' % m["name"])
        lines.append('\t\t"blurb": "%s",' % m["blurb"])
        lines.append('\t\t"accent": Color("%s"),' % m["accent"])
        lines.append('\t\t"bg": "res://art/stages/%s.png",' % pid)
        lines.append('\t\t"width": %.1f,' % W)
        lines.append('\t\t"height": %.1f,' % H)
        lines.append('\t\t"floor_y": %.1f,' % st["floor_y"])
        lines.append('\t\t"top": %.1f,' % st["top"])
        lines.append('\t\t"solids": [%s],' % ", ".join(gd_rect(r) for r in st["solids"]))
        lines.append('\t\t"oneways": [%s],' % ", ".join(gd_rect(r) for r in st["oneways"]))
        lines.append("\t},")
    lines.append("}")
    out = os.path.join(ROOT, "scripts", "fight", "stage_data.gd")
    with open(out, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", out)


if __name__ == "__main__":
    main()
