class_name Stage
extends Node2D
## 舞台：背景图 + 平台碰撞。数据来自 StageData（由 tools/gen_stages.py 从 pixelcore 原型 plan 生成）。
## 坐标原点在地面顶线：x 向右，y 向上为负。

var id := "roof"
var data: Dictionary = {}
var width := 1920.0
var top := -342.0
var solids: Array[Rect2] = []
var oneways: Array[Rect2] = []

var _bg: Sprite2D


func _ready() -> void:
	_bg = Sprite2D.new()
	_bg.centered = false
	add_child(_bg)
	load_stage(id)


func load_stage(sid: String) -> void:
	data = StageData.STAGES[sid]
	id = sid
	width = float(data["width"])
	top = float(data["top"])
	solids.clear()
	oneways.clear()
	for r in data["solids"]:
		solids.append(r)
	for r in data["oneways"]:
		oneways.append(r)
	_bg.texture = load(data["bg"])
	_bg.scale = Vector2.ONE
	_bg.position = Vector2(0.0, -float(data["floor_y"]))


func name_of(sid: String) -> String:
	return String(StageData.STAGES[sid]["name"])


## 某 x 处角色出生时脚底的高度（只算实心块，忽略单向平台）
func ground_at(x: float) -> float:
	var best := 0.0
	for r in solids:
		if x >= r.position.x and x <= r.end.x:
			best = minf(best, r.position.y)
	return best
