# 本文件由 tools/gen_stages.py 自动生成，请勿手改
class_name StageData

## 舞台数据：背景图 + 平台碰撞（坐标原点在地面顶线，x 向右，y 向上为负）
## 平台全部是地图背景里自带的凹凸面，矩形见 tools/gen_stages.py 的 RELIEF

const ORDER := ["roof", "club", "bamboo"]

const STAGES := {
	"roof": {
		"id": "roof",
		"name": "天台",
		"blurb": "夜色天台 · 外机平台",
		"accent": Color("f2b632"),
		"bg": "res://art/stages/roof.png",
		"width": 1920.0,
		"height": 1080.0,
		"floor_y": 900.0,
		"top": -406.0,
		"solids": [Rect2(1170, -105, 187, 105)],
		"oneways": [Rect2(1335, -184, 585, 20), Rect2(1397, -224, 83, 20), Rect2(1510, -288, 180, 20), Rect2(1725, -406, 80, 20), Rect2(1870, -395, 50, 20)],
	},
	"club": {
		"id": "club",
		"name": "地下拳馆",
		"blurb": "地下拳馆 · 箱桶铁管",
		"accent": Color("e2703a"),
		"bg": "res://art/stages/club.png",
		"width": 1920.0,
		"height": 1080.0,
		"floor_y": 900.0,
		"top": -173.0,
		"solids": [Rect2(1172, -66, 128, 66), Rect2(1387, -126, 91, 126), Rect2(1588, -900, 44, 900)],
		"oneways": [Rect2(297, -141, 104, 20), Rect2(403, -173, 100, 20), Rect2(509, -94, 125, 20), Rect2(660, -128, 727, 20)],
	},
	"bamboo": {
		"id": "bamboo",
		"name": "竹林",
		"blurb": "晨雾竹林 · 岩石错落",
		"accent": Color("6fbf73"),
		"bg": "res://art/stages/bamboo.png",
		"width": 1920.0,
		"height": 1080.0,
		"floor_y": 900.0,
		"top": -228.0,
		"solids": [Rect2(288, -122, 144, 122), Rect2(1235, -92, 80, 92), Rect2(1435, -120, 140, 120), Rect2(1800, -228, 120, 228)],
		"oneways": [Rect2(740, -96, 80, 20), Rect2(1385, -194, 130, 20)],
	},
}
