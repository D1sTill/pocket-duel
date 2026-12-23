class_name FightWorld
extends Node2D
## 战斗世界：舞台、两名角色、判定、回合流程、飞弹与特效，外加选角色 / 选地图流程。
## 整个世界只存在一份，被两个 SubViewport 共享渲染（各自镜头）。

signal flip_toggle_requested

enum Phase { MENU, SELECT_CHAR, SELECT_MAP, INTRO, FIGHT, ROUND_END, MATCH_END }

const ROUND_TIME := 60.0
const WINS_NEEDED := 2
## 角色离舞台边缘的最小距离（保证最宽的角色精灵也完整留在画面内）
const WALL := 110.0
## 飞弹（技能）特效帧：wave 气功波 / sound 声波
const PROJ_FRAMES := {"wave": [3, 4, 5], "sound": [8, 9, 10]}
## pixelfx 图集目录（由 tools/pixelfx_export.py 导出：<名字>.png + <名字>.json）
const PIXFX_DIR := "res://art/fx/pixelfx/"
## pixelfx 特效表：特效名 -> [图集名, 播放倍速, 缩放, 锚点（帧内像素坐标，对准命中点）, 最长播放秒数（0 = 播完）]
const PIXFX := {
	"hit": ["hit-spark", 1.0, 3.0, Vector2(44, 41), 0.30],
	"heavy": ["crit-hit", 1.8, 3.0, Vector2(90, 84), 0.0],
	"block": ["shield-block", 2.2, 3.0, Vector2(55, 66), 0.0],
}
## 气弹（wave）按角色主色换色：角色 id -> 图集名；[播放倍速, 缩放, 锚点]
const PIXFX_PROJ := {"p2": "plasma-blue", "p3": "plasma-red"}
const PIXFX_PROJ_CFG := [1.0, 3.0, Vector2(108, 30)]
## PD_DEBUG=poses：依次展示的动画名（用来目视检查帧图集）
const POSE_ANIMS := ["idle", "run", "crouch", "block", "crouchblock", "jump", "fall", "hit",
	"launch", "ko", "win", "light1", "light2", "light3", "heavy", "sweep", "air", "upper",
	"spin", "dashkick", "special", "cast"]

class FxItem:
	var node: Sprite2D
	var frames: Array = []
	var t := 0.0
	var dur := 0.2
	## pixelfx 图集数据（非空时按每帧时长播放，忽略 frames / dur）
	var pfx: Dictionary = {}
	var speed := 1.0

var stage: Stage
var stage_width := 1920.0
## 世界时间（秒）：搓招指令的历史记录用它计时
var time := 0.0
var phase: int = Phase.MENU
var phase_time := 0.0
var round_no := 1
var wins := [0, 0]
var timer := ROUND_TIME
var hitstop := 0.0
var fight_active := false
var mode := 0  # 0 双人  1 人机
var message := ""
var sub_message := ""
## 首页按 C 唤出的连招表（每块小屏各画一份）；打开时菜单的 A / B / D 全部失效
var combo_sheet_open := false
## 新手教学关（StagePlay）接管回合流程：FIGHT 阶段不再自己计时 / 判负，胜负由教学脚本判定
var tutorial_mode := false
## 命中日志（教学关判定教学目标用）：每次 _apply_hit 结算成功（hit / counter / block）追加一条
var hit_log: Array = []
var p2_flipped := true
## 选人 / 选图状态
var sel_char := ["p1", "p2"]
var sel_map := ["roof", "roof"]
var locked := [false, false]
var map_queue: Array = []
var last_round_map := "roof"
var fighters: Array[Fighter] = []
var cams: Array[CameraRig] = []
var inputs: Array[PlayerInput] = []
var projectiles: Array = []
var fx_items: Array = []
var fx_tex: Texture2D
## 特效开关：true = 用 pixelfx 图集；false = 全部退回旧的 fx_sheet.png（环境变量 PD_PFX=0）
var use_pixelfx := true
var _pixfx_cache := {}
var ai := AIController.new()
var debug_ai_p1 := false
var debug_ai_p2 := false
var debug_low_hp := false
var debug_log := false
var debug_force_special := false
var debug_passive_p2 := false
## 调试脚本接管输入（PD_DEBUG=flow / climb / moves 时用），跳过键盘轮询
var debug_script := false
var debug_script_mode := "flow"
## 调试：冻结两名角色的状态机（PD_DEBUG=poses 用，直接摆动画帧）
var debug_freeze := false
## 调试：当前摆出来的动画名（截图文件名用）
var debug_pose_name := ""
var _script_t := 0.0
var _script_step := 0
var _climb_log := 0.0
var _move_step := 0
var _move_t := 0.0
var _stage_push := 0.0
var _rng := RandomNumberGenerator.new()
var _last_phase := -1
var _winner := -1
var _win_applied := false


func _ready() -> void:
	_rng.randomize()
	fx_tex = load("res://art/fx/fx_sheet.png")
	stage = Stage.new()
	stage.id = "roof"
	add_child(stage)
	stage_width = stage.width
	for i in 2:
		var f := Fighter.new()
		f.player_index = i
		f.world = self
		f.input = PlayerInput.new()
		add_child(f)
		fighters.append(f)
		inputs.append(f.input)
	fighters[0].opponent = fighters[1]
	fighters[1].opponent = fighters[0]
	reset_positions()
	Sfx.start_bgm()


func reset_positions() -> void:
	var x1 := stage_width * 0.5 - 190.0
	var x2 := stage_width * 0.5 + 190.0
	fighters[0].reset(Vector2(x1, stage.ground_at(x1)), 1)
	fighters[1].reset(Vector2(x2, stage.ground_at(x2)), -1)
	if debug_low_hp:
		fighters[0].hp = 18.0
		fighters[1].hp = 18.0
	for c in cams:
		c.stage_w = stage_width
		c.top_limit = stage.top - 330.0
		c.snap()


## 进入选人界面（双人对战角色按单人闯关进度解锁，见 UnlockData）
func open_select(m: int) -> void:
	mode = m
	locked = [false, false]
	var avail: Array = UnlockData.unlocked_fighters()
	sel_char = [String(avail[0]), String(avail[mini(1, avail.size() - 1)])]
	sel_map = [StageData.ORDER[0], StageData.ORDER[0]]
	phase = Phase.SELECT_CHAR
	phase_time = 0.0
	fight_active = false
	message = ""
	sub_message = ""


func start_match(m: int) -> void:
	mode = m
	wins = [0, 0]
	round_no = 1
	map_queue = [sel_map[0], sel_map[1], "?"]
	if sel_map[0] == sel_map[1]:
		map_queue = [sel_map[0], sel_map[0], sel_map[0]]
	fighters[0].set_char(sel_char[0])
	fighters[1].set_char(sel_char[1])
	_start_round()


## 本回合地图：前两局按 P1、P2 选择的顺序；第三局（1:1 时）从两张里随机
func _round_map() -> String:
	var sid := String(map_queue[mini(round_no - 1, map_queue.size() - 1)])
	if sid == "?":
		var pool := [sel_map[0], sel_map[1]]
		sid = String(pool[_rng.randi_range(0, pool.size() - 1)])
	return sid


func _start_round() -> void:
	_clear_projectiles()
	var sid := _round_map()
	last_round_map = sid
	stage.load_stage(sid)
	stage_width = stage.width
	reset_positions()
	timer = ROUND_TIME
	phase = Phase.INTRO
	phase_time = 0.0
	fight_active = false
	_winner = -1
	_win_applied = false
	message = "ROUND %d" % round_no
	sub_message = stage.name_of(sid)
	Sfx.play("round", -6.0)
	if debug_log:
		print("[round] no=%d map=%s queue=%s chars=%s/%s" % [round_no, sid, str(map_queue), sel_char[0], sel_char[1]])


func _clear_projectiles() -> void:
	for p in projectiles:
		p["node"].queue_free()
	projectiles.clear()
	for f in fighters:
		f.projectile_alive = false


func _physics_process(delta: float) -> void:
	time += delta
	if debug_script:
		_run_script(delta)
	else:
		_apply_keyboard()
	if mode == 1 and phase == Phase.FIGHT and not debug_passive_p2:
		ai.think(delta, fighters[1], fighters[0], inputs[1])
	if debug_ai_p1 and phase == Phase.FIGHT:
		ai.think(delta, fighters[0], fighters[1], inputs[0])
	if debug_ai_p2 and phase == Phase.FIGHT:
		ai.think(delta, fighters[1], fighters[0], inputs[1])
	if debug_force_special and phase == Phase.FIGHT:
		fighters[0].energy = Fighter.MAX_ENERGY
		inputs[0].c = fighters[0].state != Fighter.S.ATTACK
	for inp in inputs:
		inp.update()

	if hitstop > 0.0:
		hitstop -= delta
	else:
		_phase(delta)
		if not debug_freeze:
			for f in fighters:
				f.step(delta)
		_update_projectiles(delta)
	if debug_log and phase != _last_phase:
		_last_phase = phase
		print("[phase] %s round=%d wins=%s timer=%.1f map=%s" % [Phase.keys()[phase], round_no, str(wins), timer, last_round_map])
	_update_fx(delta)


func _apply_keyboard() -> void:
	var keys := [
		[KEY_A, KEY_D, KEY_W, KEY_S, KEY_J, KEY_K, KEY_L, KEY_I],
		[KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_5],
	]
	for i in 2:
		# 人机模式下 2P 从开场起就交给电脑
		if mode == 1 and i == 1 and phase >= Phase.INTRO:
			continue
		var inp := inputs[i]
		if inp.touch_active:
			continue
		var k: Array = keys[i]
		var l := Input.is_physical_key_pressed(k[0])
		var r := Input.is_physical_key_pressed(k[1])
		inp.move_x = (1.0 if r else 0.0) - (1.0 if l else 0.0)
		inp.up = Input.is_physical_key_pressed(k[2])
		inp.down = Input.is_physical_key_pressed(k[3])
		inp.a = Input.is_physical_key_pressed(k[4])
		inp.b = Input.is_physical_key_pressed(k[5])
		inp.c = Input.is_physical_key_pressed(k[6])
		inp.d = Input.is_physical_key_pressed(k[7])


func _any_pressed(btn: String) -> bool:
	for inp in inputs:
		match btn:
			"a":
				if inp.a_pressed:
					return true
			"b":
				if inp.b_pressed:
					return true
			"c":
				if inp.c_pressed:
					return true
			"d":
				if inp.d_pressed:
					return true
	return false


## 打开 / 关闭连招表（只在首页有效）
func set_combo_sheet(open: bool) -> void:
	if open and phase != Phase.MENU:
		return
	if combo_sheet_open == open:
		return
	combo_sheet_open = open
	Sfx.play("select", -6.0)
	print("[combo] sheet_open=%s" % str(combo_sheet_open))


func _cycle(arr: Array, cur: String, dir: int) -> String:
	var i := arr.find(cur)
	if i < 0:
		i = 0
	i = posmod(i + dir, arr.size())
	return String(arr[i])


## 选人 / 选图：各自用左右移动光标、A 确认、B 撤销；人机模式 2P 由电脑随机选择
func _select_tick(delta: float) -> void:
	phase_time += delta
	var is_char := phase == Phase.SELECT_CHAR
	var options: Array = UnlockData.unlocked_fighters() if is_char else StageData.ORDER
	var sel: Array = sel_char if is_char else sel_map
	for i in 2:
		var inp := inputs[i]
		if mode == 1 and i == 1:
			if not locked[1] and phase_time >= 0.7:
				sel[1] = String(options[_rng.randi_range(0, options.size() - 1)])
				locked[1] = true
				Sfx.play("select", -8.0)
			continue
		if locked[i]:
			if inp.b_pressed:
				locked[i] = false
				Sfx.play("select", -10.0)
			continue
		if inp.left_pressed:
			sel[i] = _cycle(options, String(sel[i]), -1)
			Sfx.play("select", -10.0)
		elif inp.right_pressed:
			sel[i] = _cycle(options, String(sel[i]), 1)
			Sfx.play("select", -10.0)
		if inp.a_pressed:
			locked[i] = true
			Sfx.play("select", -6.0)
	if locked[0] and locked[1]:
		locked = [false, false]
		phase_time = 0.0
		if is_char:
			phase = Phase.SELECT_MAP
			Sfx.play("round", -8.0)
		else:
			start_match(mode)


func _phase(delta: float) -> void:
	phase_time += delta
	match phase:
		Phase.MENU:
			# C：开 / 关连招表（键盘 L、小键盘 3、掌机 C 键都走这里；字母 C 由 main 处理）
			if _any_pressed("c"):
				set_combo_sheet(not combo_sheet_open)
				return
			if combo_sheet_open:
				return
			if _any_pressed("a"):
				open_select(0)
			elif _any_pressed("b"):
				open_select(1)
			elif _any_pressed("d"):
				flip_toggle_requested.emit()
		Phase.SELECT_CHAR, Phase.SELECT_MAP:
			_select_tick(delta)
		Phase.INTRO:
			if phase_time >= 0.9 and message != "FIGHT!":
				message = "FIGHT!"
				sub_message = ""
				Sfx.play("fight", -4.0)
			if phase_time >= 1.4:
				phase = Phase.FIGHT
				phase_time = 0.0
				fight_active = true
				message = ""
		Phase.FIGHT:
			if tutorial_mode:
				return
			timer -= delta
			if timer <= 0.0:
				timer = 0.0
				_end_round("TIME UP")
			elif fighters[0].hp <= 0.0 or fighters[1].hp <= 0.0:
				_end_round("K.O.")
		Phase.ROUND_END:
			if phase_time >= 1.2 and not _win_applied:
				_win_applied = true
				if _winner >= 0:
					fighters[_winner].set_win()
					Sfx.play("win", -4.0)
			if phase_time >= 2.8:
				if wins[0] >= WINS_NEEDED or wins[1] >= WINS_NEEDED:
					phase = Phase.MATCH_END
					phase_time = 0.0
					message = "%s 胜利!" % _name_of(0 if wins[0] >= WINS_NEEDED else 1)
					sub_message = "A 键 再来一局    B 键 返回菜单"
				else:
					round_no += 1
					_start_round()
		Phase.MATCH_END:
			if _any_pressed("a"):
				start_match(mode)
			elif _any_pressed("b"):
				back_to_menu()


func back_to_menu() -> void:
	phase = Phase.MENU
	phase_time = 0.0
	fight_active = false
	hitstop = 0.0
	combo_sheet_open = false
	_clear_projectiles()
	reset_positions()
	message = ""
	sub_message = ""


func _name_of(idx: int) -> String:
	if idx == 1 and mode == 1:
		return "电脑"
	return fighters[idx].display_name()


func _end_round(kind: String) -> void:
	phase = Phase.ROUND_END
	phase_time = 0.0
	fight_active = false
	message = kind
	var a := fighters[0].hp
	var b := fighters[1].hp
	if a > b:
		_winner = 0
	elif b > a:
		_winner = 1
	else:
		_winner = -1
	if _winner >= 0:
		wins[_winner] += 1
		sub_message = "%s 拿下本回合" % _name_of(_winner)
	else:
		sub_message = "平局"


# ------------------------------------------------------------ 判定
## 结算一次命中：连击累计 + 伤害递减 + COUNTER + 特效 / 音效 / 震屏。返回 take_hit 的结果。
func _apply_hit(attacker: Fighter, def: Fighter, atk: Dictionary, from_x: float, fx_pos: Vector2, flip: bool) -> String:
	var scale := 1.0
	if def.in_hitstun():
		attacker.combo += 1
		scale = maxf(0.45, 1.0 - 0.12 * float(attacker.combo - 1))
	else:
		attacker.combo = 1
		attacker.combo_dmg = 0.0
	var a2 := atk.duplicate()
	a2["scale"] = scale
	var res := def.take_hit(a2, from_x)
	if res == "none":
		return res
	if debug_log:
		print("[hit] atk=%s res=%s def_hp=%.0f combo=%d" % [String(atk.get("name", "?")), res, def.hp, attacker.combo])
	var heavy: bool = atk.get("heavy", false)
	# 教学关判定用的命中日志（只留最近 256 条）
	if hit_log.size() >= 256:
		hit_log.pop_front()
	hit_log.append({"t": time, "attacker": attacker.player_index, "name": String(atk.get("name", "")),
		"res": res, "combo": attacker.combo, "heavy": heavy, "def_crouch": def.crouching, "hp": def.hp})
	if res == "block":
		# flip = 攻击者面朝左。护盾图集默认罩在角色右侧（防来自右边的攻击），所以要取反才朝向攻击者
		spawn_fx(fx_pos, "block", not flip)
		attacker.energy = minf(Fighter.MAX_ENERGY, attacker.energy + 3.0)
		return res
	attacker.energy = minf(Fighter.MAX_ENERGY, attacker.energy + 8.0)
	attacker.combo_dmg += float(atk["dmg"]) * scale * (1.25 if res == "counter" else 1.0)
	attacker.combo_timer = 1.6
	attacker.move_name = String(atk.get("name", ""))
	attacker.move_timer = 1.1
	if res == "counter":
		attacker.counter_timer = 1.0
	spawn_fx(fx_pos, "heavy" if (heavy or res == "counter") else "hit", flip)
	Sfx.play("heavy_hit" if heavy else "hit", -4.0)
	_shake(9.0 if heavy else 5.0)
	return res


func try_hit(attacker: Fighter, atk: Dictionary) -> void:
	if phase != Phase.FIGHT:
		return
	var def := attacker.opponent
	if def == null or def.invulnerable():
		return
	var hb := attacker.hitbox()
	var tb := def.hurtbox()
	if not hb.intersects(tb):
		return
	hitstop = float(atk["stop"])
	var center := Vector2(clampf(hb.get_center().x, tb.position.x, tb.end.x), tb.get_center().y - 10.0)
	var res := _apply_hit(attacker, def, atk, attacker.position.x, center, attacker.facing < 0)
	if res != "none":
		attacker.attack_hit = true


func spawn_projectile(owner_f: Fighter, atk: Dictionary) -> void:
	var kind := str(owner_f.cfg["special_fx"])
	var frames: Array = PROJ_FRAMES.get(kind, PROJ_FRAMES["wave"])
	var node := Sprite2D.new()
	node.region_enabled = true
	var small := String(atk.get("name", "")) == "气弹"
	var ps := float(owner_f.cfg["proj_scale"])
	var pfx := {}
	if use_pixelfx and kind == "wave":
		pfx = _pixfx(String(PIXFX_PROJ.get(str(owner_f.cfg["id"]), "")))
	if not pfx.is_empty():
		# pixelfx：锚点（弹头）对准判定框中心；整数倍缩放，保持像素大小和角色一致
		var sz: Vector2 = pfx["size"]
		var anc: Vector2 = PIXFX_PROJ_CFG[2]
		node.texture = pfx["tex"]
		node.centered = false
		ps = 2.0 if small else float(PIXFX_PROJ_CFG[1])
		node.scale = Vector2(ps, ps)
		node.flip_h = owner_f.facing < 0
		node.offset = Vector2(-(sz.x - anc.x) if node.flip_h else -anc.x, -anc.y)
		node.region_rect = pfx["rects"][0]
	else:
		node.texture = fx_tex
		node.region_rect = Rect2(int(frames[0]) * 32, 0, 32, 32)
		if small:
			ps *= 0.75
		node.scale = Vector2(ps, ps)
		node.flip_h = owner_f.facing < 0
	node.position = owner_f.position + Vector2(owner_f.facing * 52.0, float(owner_f.cfg["proj_y"]))
	add_child(node)
	projectiles.append({"node": node, "owner": owner_f.player_index, "facing": owner_f.facing,
		"t": 0.0, "dead": false, "frames": frames, "pfx": pfx,
		"dmg": float(atk.get("pdmg", 18.0)), "kb": float(atk.get("pkb", 420.0)),
		"name": String(atk.get("name", "气弹"))})
	owner_f.projectile_alive = true
	_shake(4.0)


func _update_projectiles(delta: float) -> void:
	for p in projectiles:
		var node: Sprite2D = p["node"]
		p["t"] += delta
		node.position.x += float(p["facing"]) * 640.0 * delta
		var pfx: Dictionary = p["pfx"]
		if not pfx.is_empty():
			var rects: Array = pfx["rects"]
			node.region_rect = rects[int(p["t"] * 30.0 * float(PIXFX_PROJ_CFG[0])) % rects.size()]
		else:
			var frames: Array = p["frames"]
			var idx := int(frames[int(p["t"] * 14.0) % frames.size()])
			node.region_rect = Rect2(idx * 32, 0, 32, 32)
		var owner_f := fighters[int(p["owner"])]
		var def := owner_f.opponent
		if not p["dead"] and phase == Phase.FIGHT and def != null and not def.invulnerable():
			var hb := Rect2(node.position.x - 20.0, node.position.y - 26.0, 40.0, 52.0)
			if hb.intersects(def.hurtbox()):
				p["dead"] = true
				var pd := {"dmg": float(p["dmg"]), "kb": float(p["kb"]), "height": "mid",
					"heavy": true, "launch": true, "name": String(p["name"])}
				hitstop = 0.09
				_apply_hit(owner_f, def, pd, node.position.x - float(p["facing"]) * 30.0,
					node.position, p["facing"] < 0)
		if p["dead"] or node.position.x < -40.0 or node.position.x > stage_width + 40.0:
			node.queue_free()
			p["remove"] = true
			owner_f.projectile_alive = false
	var keep: Array = []
	for p in projectiles:
		if not p.has("remove"):
			keep.append(p)
	projectiles = keep


# ------------------------------------------------------------ 特效
## 读取一张 pixelfx 图集（只读一次）。返回 {} = 没有这张图集，调用方退回旧特效。
func _pixfx(fx_name: String) -> Dictionary:
	if _pixfx_cache.has(fx_name):
		return _pixfx_cache[fx_name]
	var d := {}
	var tex_path := PIXFX_DIR + fx_name + ".png"
	var json_path := PIXFX_DIR + fx_name + ".json"
	if fx_name != "" and ResourceLoader.exists(tex_path) and FileAccess.file_exists(json_path):
		var j = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		if j is Dictionary and j.has("frames") and j.has("meta"):
			var rects: Array = []
			var durs: Array = []
			for f in j["frames"]:
				var r: Dictionary = f["frame"]
				rects.append(Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"])))
				durs.append(float(f.get("duration", 33.0)) / 1000.0)
			var p: Dictionary = j["meta"]["pixelfx"]
			var fs: Array = p["frameSize"]
			d = {"tex": load(tex_path), "rects": rects, "durs": durs,
				"loop": bool(p["loop"]), "size": Vector2(float(fs[0]), float(fs[1]))}
	_pixfx_cache[fx_name] = d
	return d


func spawn_fx(pos: Vector2, kind: String, flip := false) -> void:
	var item := FxItem.new()
	var node := Sprite2D.new()
	node.region_enabled = true
	node.position = pos
	item.node = node
	var cfg: Array = PIXFX.get(kind, []) if use_pixelfx else []
	if not cfg.is_empty() and not _pixfx(cfg[0]).is_empty():
		# pixelfx：整帧绘制，锚点对准命中点；flip_h 时锚点跟着左右镜像
		var d := _pixfx(cfg[0])
		item.pfx = d
		item.speed = cfg[1]
		item.dur = cfg[4]  # 最长播放秒数（0 = 播完）
		var s: float = cfg[2]
		var anc: Vector2 = cfg[3]
		var sz: Vector2 = d["size"]
		node.texture = d["tex"]
		node.centered = false
		node.scale = Vector2(s, s)
		node.flip_h = flip
		node.offset = Vector2(-(sz.x - anc.x) if flip else -anc.x, -anc.y)
		node.region_rect = d["rects"][0]
		add_child(node)
		fx_items.append(item)
		return
	# 旧图集（fx_sheet.png，32x32 单行）
	node.texture = fx_tex
	node.scale = Vector2(3.0, 3.0)
	node.flip_h = flip
	add_child(node)
	match kind:
		"hit", "heavy":
			item.frames = [0, 1, 2]
			item.dur = 0.18
		"block":
			item.frames = [0, 1]
			item.dur = 0.14
			node.modulate = Color(0.7, 0.9, 1.4, 1.0)
		"dust":
			item.frames = [6, 7]
			item.dur = 0.22
	node.region_rect = Rect2(item.frames[0] * 32, 0, 32, 32)
	fx_items.append(item)


func spawn_dust(pos: Vector2) -> void:
	spawn_fx(pos + Vector2(0.0, -10.0), "dust")


func _update_fx(delta: float) -> void:
	var keep: Array = []
	for item in fx_items:
		var it: FxItem = item
		it.t += delta
		if not it.pfx.is_empty():
			# pixelfx：按每帧自己的时长播放，播完即销毁
			var rects: Array = it.pfx["rects"]
			var durs: Array = it.pfx["durs"]
			var tt := it.t * it.speed
			var acc := 0.0
			var fi := rects.size() - 1
			for i in durs.size():
				acc += float(durs[i])
				if tt < acc:
					fi = i
					break
			if tt >= acc or (it.dur > 0.0 and it.t >= it.dur):
				it.node.queue_free()
				continue
			it.node.region_rect = rects[fi]
			keep.append(it)
			continue
		if it.t >= it.dur:
			it.node.queue_free()
			continue
		var i := mini(int(it.t / it.dur * it.frames.size()), it.frames.size() - 1)
		it.node.region_rect = Rect2(int(it.frames[i]) * 32, 0, 32, 32)
		keep.append(it)
	fx_items = keep


func _shake(amount: float) -> void:
	for c in cams:
		c.shake = maxf(c.shake, amount)


# ------------------------------------------------------------ 调试脚本（PD_DEBUG=flow）
## 无人值守跑通：菜单 → 选人 → 选图（两人选不同图）→ 三局两胜，全程打印回合地图顺序
func _run_script(delta: float) -> void:
	if debug_script_mode == "climb":
		_run_climb(delta)
		return
	if debug_script_mode == "moves":
		_run_moves(delta)
		return
	if debug_script_mode == "guard":
		_run_guard(delta)
		return
	if debug_script_mode == "counter":
		_run_counter(delta)
		return
	if debug_script_mode == "facing":
		_run_facing(delta)
		return
	if debug_script_mode == "poses":
		_run_poses(delta)
		return
	if debug_script_mode == "fx":
		_run_fx(delta)
		return
	if debug_script_mode == "stage":
		_run_stage(delta)
		return
	_script_t += delta
	for inp in inputs:
		inp.move_x = 0.0
		inp.up = false
		inp.down = false
		inp.a = false
		inp.b = false
		inp.c = false
		inp.d = false
	if _script_t < 0.5:
		return
	_script_t = 0.0
	match phase:
		Phase.MENU:
			inputs[0].tap("a")
		Phase.SELECT_CHAR:
			if _script_step == 0:
				inputs[0].move_x = 1.0
				_script_step = 1
			elif _script_step == 1:
				inputs[0].tap("a")
				_script_step = 2
			elif _script_step == 2:
				inputs[1].move_x = 1.0
				_script_step = 3
			else:
				inputs[1].tap("a")
				_script_step = 4
		Phase.SELECT_MAP:
			if _script_step == 4:
				inputs[1].move_x = 1.0
				_script_step = 5
			elif _script_step == 5:
				inputs[1].move_x = 1.0
				_script_step = 6
			elif _script_step == 6:
				inputs[0].tap("a")
				_script_step = 7
			else:
				inputs[1].tap("a")
				_script_step = 8
		Phase.MATCH_END:
			if _script_step != 99:
				_script_step = 99
				print("[flow] match end wins=%s" % str(wins))


## PD_DEBUG=climb：1P 一路向左 + 一直按住跳，验证台阶能一级级跳上去
func _run_climb(delta: float) -> void:
	for inp in inputs:
		inp.move_x = 0.0
		inp.up = false
		inp.down = false
		inp.a = false
		inp.b = false
		inp.c = false
		inp.d = false
	if phase != Phase.FIGHT:
		return
	var f := fighters[0]
	f.input.move_x = -1.0
	f.input.up = true
	_climb_log += delta
	if _climb_log >= 0.5:
		_climb_log = 0.0
		print("[climb] x=%.0f y=%.0f on_floor=%s oneway=%s" % [f.position.x, f.position.y, str(f.on_floor), str(f.on_oneway)])


## PD_DEBUG=stage：依次把两名角色放到地图上每块凹凸面的顶面（实心块再从两侧往里推），
## 打印落点并截图，验证碰撞矩形与地图里的岩石 / 箱子 / 外机对得上
func _run_stage(delta: float) -> void:
	for inp in inputs:
		inp.move_x = 0.0
		inp.up = false
		inp.down = false
		inp.a = false
		inp.b = false
		inp.c = false
		inp.d = false
	if phase != Phase.FIGHT:
		return
	inputs[0].move_x = _stage_push
	inputs[1].move_x = -_stage_push
	_move_t += delta
	if _move_t < 0.9:
		return
	_move_t = 0.0
	# 每块面两步：先站上顶面；实心块再从左右两侧往里推
	var steps: Array = []
	for r in stage.solids:
		if r.size.y < 600.0:
			steps.append(["stand", r])
		steps.append(["wall", r])
	for r in stage.oneways:
		steps.append(["stand", r])
	for f in fighters:
		print("[stage] %dP pos=(%.1f, %.1f) on_floor=%s on_oneway=%s" % [
			f.player_index + 1, f.position.x, f.position.y, str(f.on_floor), str(f.on_oneway)])
	if _move_step >= steps.size():
		return
	var kind: String = steps[_move_step][0]
	var r: Rect2 = steps[_move_step][1]
	var f0 := fighters[0]
	var f1 := fighters[1]
	if kind == "wall":
		f0.position = Vector2(maxf(FightWorld.WALL, r.position.x - 40.0), -6.0)
		f1.position = Vector2(minf(stage_width - FightWorld.WALL, r.end.x + 40.0), -6.0)
		_stage_push = 1.0
	else:
		_stage_push = 0.0
		# 1P 站这块，2P 站下一块能站的（没有就站在旁边的地面上）
		f0.position = Vector2(r.position.x + r.size.x * 0.5, r.position.y - 6.0)
		var next := Rect2()
		for i in range(_move_step + 1, steps.size()):
			if steps[i][0] == "stand":
				next = steps[i][1]
				break
		if next.size.x > 0.0:
			f1.position = Vector2(next.position.x + next.size.x * 0.5, next.position.y - 6.0)
		else:
			f1.position = Vector2(clampf(f0.position.x + 150.0, FightWorld.WALL, stage_width - FightWorld.WALL), -6.0)
	for f in fighters:
		f.vel = Vector2.ZERO
	print("[stage] step=%d %s rect=(%.0f, %.0f, %.0f, %.0f)" % [
		_move_step, kind, r.position.x, r.position.y, r.size.x, r.size.y])
	_move_step += 1


## PD_DEBUG=counter：2P 先出慢招（重踢），1P 紧接着出轻拳抢在前摇里命中 → 应判定 COUNTER
func _run_counter(delta: float) -> void:
	var inp := inputs[0]
	var op := inputs[1]
	for i in inputs:
		i.move_x = 0.0
		i.up = false
		i.down = false
		i.a = false
		i.b = false
		i.c = false
		i.d = false
	if phase != Phase.FIGHT:
		return
	var dist := absf(fighters[1].position.x - fighters[0].position.x)
	var dir := 1.0 if fighters[1].position.x >= fighters[0].position.x else -1.0
	if _move_step == 0:
		if dist > 80.0:
			inp.move_x = dir
			return
		_move_step = 1
		_move_t = 0.0
	if _move_step >= 3:
		if _move_step != 999:
			_move_step = 999
			print("[counter] done opp_hp=%.0f" % fighters[1].hp)
		return
	_move_t += delta
	if _move_step == 1:
		# 2P 出重踢（前摇 0.12 秒），1P 稍后出轻拳（前摇 0.06 秒）
		op.b = _move_t < 0.10
		inp.a = _move_t >= 0.03 and _move_t < 0.12
		if _move_t > 1.0:
			print("[counter] case=%d opp_hp=%.0f" % [_move_step, fighters[1].hp])
			_move_step = 2
			_move_t = 0.0
	else:
		# 第二轮：1P 出慢招，2P 抢攻 → 2P 应打出 COUNTER
		inp.b = _move_t < 0.10
		op.a = _move_t >= 0.03 and _move_t < 0.12
		if _move_t > 1.0:
			print("[counter] case=%d my_hp=%.0f" % [_move_step, fighters[0].hp])
			_move_step = 3
			_move_t = 0.0


## PD_DEBUG=fx：2P 站着不动，1P 依次打出 轻拳（命中）→ 轻拳（被防御）→ 重踢（命中）→ 必杀飞弹（命中），
## 用来目视检查 pixelfx 特效（命中 / 防御 / 重击 / 飞弹）
func _run_fx(delta: float) -> void:
	for i in inputs:
		i.move_x = 0.0
		i.up = false
		i.down = false
		i.a = false
		i.b = false
		i.c = false
		i.d = false
	if phase != Phase.FIGHT:
		return
	# who = 出手的一方（0 = 1P，1 = 2P）；guard = 另一方按住防御
	var script: Array = [
		{"who": 0, "btn": "a", "wait": 1.0, "tag": "1P 轻击命中"},
		{"who": 0, "btn": "a", "guard": true, "wait": 0.9, "tag": "1P 轻击被防"},
		{"who": 0, "btn": "b", "wait": 1.3, "tag": "1P 重击命中"},
		{"who": 0, "back": true, "wait": 0.45, "tag": "1P 后撤拉开距离"},
		{"who": 0, "btn": "c", "wait": 1.6, "tag": "1P 必杀飞弹"},
		{"who": 1, "btn": "a", "wait": 1.0, "tag": "2P 轻击命中"},
		{"who": 1, "btn": "a", "guard": true, "wait": 0.9, "tag": "2P 轻击被防"},
		{"who": 1, "back": true, "wait": 0.45, "tag": "2P 后撤拉开距离"},
		{"who": 1, "btn": "c", "wait": 1.6, "tag": "2P 必杀飞弹"},
	]
	if _move_step == 0:
		_move_step = 1
		_move_t = 0.0
	if _move_step - 1 >= script.size():
		if _move_step != 999:
			_move_step = 999
			print("[fx] done hp=%s" % str([fighters[0].hp, fighters[1].hp]))
		return
	var st: Dictionary = script[_move_step - 1]
	var btn := String(st.get("btn", ""))
	var who := int(st.get("who", 0))
	var inp := inputs[who]
	var op := inputs[1 - who]
	var f := fighters[who]
	var o := fighters[1 - who]
	f.energy = Fighter.MAX_ENERGY  # 让飞弹搓得出来
	var dir := 1.0 if o.position.x >= f.position.x else -1.0
	var dist := absf(o.position.x - f.position.x)
	if _move_t == 0.0:
		# 每一步开头：等对手落地站稳，再走到出手距离（飞弹则反过来，要拉开距离才看得出飞行）
		if st.has("btn") and (o.in_hitstun() or not o.on_floor or o.state == Fighter.S.KO):
			return
		if btn == "c" and dist < 280.0:
			inp.move_x = -dir
			return
		if btn != "c" and dist > 92.0:
			inp.move_x = dir
			return
	_move_t += delta
	if st.get("back", false):
		inp.move_x = -dir
	if st.get("guard", false):
		op.d = true
	if btn == "c":
		# 先朝对手推一下摇杆把脸转回来，再按键
		if _move_t < 0.10:
			inp.move_x = dir
		elif _move_t < 0.18:
			inp.set(btn, true)
	elif btn != "" and _move_t < 0.08:
		inp.set(btn, true)
	if _move_t >= float(st["wait"]):
		if st.has("tag"):
			print("[fx] step=%d %s opp_hp=%.0f dist=%.0f" % [_move_step, String(st["tag"]), o.hp, dist])
		_move_step += 1
		_move_t = 0.0


## PD_DEBUG=maps：不打架，只打印回合地图顺序规则的结果（第三局随机抽样 n 次）
func debug_probe_maps(n: int) -> void:
	sel_map = [StageData.ORDER[0], StageData.ORDER[2]]
	map_queue = [sel_map[0], sel_map[1], "?"]
	print("[maps] picks p1=%s p2=%s" % [sel_map[0], sel_map[1]])
	round_no = 1
	print("[maps] round1 -> %s" % _round_map())
	round_no = 2
	print("[maps] round2 -> %s" % _round_map())
	var count := {}
	for i in n:
		round_no = 3
		var m := _round_map()
		count[m] = int(count.get(m, 0)) + 1
	print("[maps] round3 x%d -> %s" % [n, str(count)])
	sel_map = [StageData.ORDER[0], StageData.ORDER[0]]
	map_queue = [sel_map[0], sel_map[0], sel_map[0]]
	print("[maps] same pick -> round1=%s round2=%s round3=%s" % [_round_map(), _round_map(), _round_map()])


## PD_DEBUG=moves：2P 站着不动，1P 依次打出 升龙 / 突进踢 / 旋风腿 / 扫堂腿 / 空中飞踢 / 三连轻击，
## 用来验证搓招指令、下蹲与空中攻击、连击计数都能正常触发。
func _run_moves(delta: float) -> void:
	var inp := inputs[0]
	var op := inputs[1]
	for i in inputs:
		i.move_x = 0.0
		i.up = false
		i.down = false
		i.a = false
		i.b = false
		i.c = false
		i.d = false
	if phase != Phase.FIGHT:
		return
	var f := fighters[0]
	var dir := 1.0 if fighters[1].position.x >= f.position.x else -1.0
	var dist := absf(fighters[1].position.x - f.position.x)
	if _move_step == 0:
		if dist > 96.0:
			inp.move_x = dir
			return
		_move_step = 1
		_move_t = 0.0
		print("[moves] start dist=%.0f" % dist)
	var script: Array = [
		{"t": 0.12, "down": true},
		{"t": 0.10, "down": true, "fwd": true},
		{"t": 0.08, "fwd": true, "a": true},
		{"t": 1.0},
		{"t": 0.12, "back": true},
		{"t": 0.12, "down": true},
		{"t": 0.10, "down": true, "fwd": true},
		{"t": 0.08, "fwd": true, "b": true},
		{"t": 1.0},
		{"t": 0.12, "down": true},
		{"t": 0.10, "down": true, "fwd": true},
		{"t": 0.08, "fwd": true, "b": true},
		{"t": 1.2},
		{"t": 0.30, "fwd": true},
		{"t": 0.10, "down": true, "a": true},
		{"t": 0.9},
		{"t": 0.05, "up": true, "fwd": true},
		{"t": 0.16, "fwd": true},
		{"t": 0.10, "fwd": true, "a": true},
		{"t": 0.9},
		{"t": 0.05, "a": true},
		{"t": 0.14},
		{"t": 0.05, "a": true},
		{"t": 0.14},
		{"t": 0.05, "a": true},
		{"t": 1.0},
	]
	if _move_step - 1 >= script.size():
		if _move_step != 999:
			_move_step = 999
			print("[moves] done opp_hp=%.0f" % fighters[1].hp)
		return
	var st: Dictionary = script[_move_step - 1]
	_move_t += delta
	if st.get("down", false):
		inp.down = true
	if st.get("up", false):
		inp.up = true
	if st.get("fwd", false):
		inp.move_x = dir
	if st.get("back", false):
		inp.move_x = -dir
	if st.get("a", false):
		inp.a = true
	if st.get("b", false):
		inp.b = true
	if _move_t >= float(st["t"]):
		_move_step += 1
		_move_t = 0.0
		if debug_log:
			print("[moves] step=%d state=%d opp_hp=%.0f combo=%d facing=%d dist=%.0f atk=%s" % [_move_step, f.state,
				fighters[1].hp, f.combo, f.facing, dist, String(f.attack.get("name", "-"))])


## PD_DEBUG=guard：验证克制关系——
##   1) 2P 站立防御，1P 扫堂腿（下段）→ 应破防命中
##   2) 2P 下蹲防御，1P 扫堂腿 → 应被挡住
##   3) 2P 站立防御，1P 空中飞踢（上段）→ 应被挡住
##   4) 2P 下蹲防御，1P 空中飞踢 → 应破防命中
func _run_guard(delta: float) -> void:
	var inp := inputs[0]
	var op := inputs[1]
	for i in inputs:
		i.move_x = 0.0
		i.up = false
		i.down = false
		i.a = false
		i.b = false
		i.c = false
		i.d = false
	if phase != Phase.FIGHT:
		return
	var f := fighters[0]
	var dir := 1.0 if fighters[1].position.x >= f.position.x else -1.0
	var dist := absf(fighters[1].position.x - f.position.x)
	if _move_step == 0:
		_move_step = 1
		_move_t = 0.0
	var case_no := _move_step - 1
	if case_no >= 4:
		if _move_step != 999:
			_move_step = 999
			print("[guard] done")
		return
	# 2P 的防御姿态：偶数用例站立防御，奇数用例下蹲防御
	var crouch_guard := case_no % 2 == 1
	op.d = true
	op.down = crouch_guard
	# 每个用例开头：等对手从硬直里恢复，再走到出手距离
	if _move_t == 0.0:
		if fighters[1].in_hitstun() or fighters[1].state == Fighter.S.KO:
			return
		if dist > 92.0:
			inp.move_x = dir
			return
	_move_t += delta
	if case_no <= 1:
		# 下段：扫堂腿
		if _move_t < 0.12:
			inp.down = true
		elif _move_t < 0.22:
			inp.down = true
			inp.a = true
		elif _move_t > 1.1:
			print("[guard] case=%d low_atk=true crouch_guard=%s opp_hp=%.0f" % [case_no, str(crouch_guard), fighters[1].hp])
			_move_step += 1
			_move_t = 0.0
	else:
		# 上段：跳起来打空中飞踢
		if _move_t < 0.05:
			inp.up = true
			inp.move_x = dir
		elif _move_t < 0.20:
			inp.move_x = dir
		elif _move_t < 0.32:
			inp.move_x = dir
			inp.a = true
		elif _move_t > 1.2:
			print("[guard] case=%d low_atk=false crouch_guard=%s opp_hp=%.0f" % [case_no, str(crouch_guard), fighters[1].hp])
			_move_step += 1
			_move_t = 0.0


## PD_DEBUG=facing：验证"朝向由最近一次摇杆 / 方向键输入决定，招式朝最后推的方向打出"
##   1) 推左 → 面向左；推右 → 面向右
##   2) 面向右时搓 ↓←+B → 突进踢朝左（朝摇杆方向，而不是朝对手）
##   3) 面向右时搓 ↓←+A → 气弹朝左
##   4) 面向左时搓 ↓←+A（此时 ← 是"前"）→ 升龙拳朝左
##   5) 推右 + B 同一帧 → 重踢朝右；推左 + B 同一帧 → 重踢朝左；蹲着推右 + B → 旋风腿朝右
##   6) 背对对手按防御 → 自动转向对手
func _run_facing(delta: float) -> void:
	var inp := inputs[0]
	for i in inputs:
		i.move_x = 0.0
		i.up = false
		i.down = false
		i.a = false
		i.b = false
		i.c = false
		i.d = false
	if phase != Phase.FIGHT:
		return
	var f := fighters[0]
	f.energy = Fighter.MAX_ENERGY  # 让气弹搓得出来
	var script: Array = [
		{"t": 0.30, "mx": -1.0, "tag": "推左"},
		{"t": 0.30, "mx": 1.0, "tag": "推右"},
		{"t": 0.12, "down": true, "tag": "↓(面向右)"},
		{"t": 0.10, "down": true, "mx": -1.0, "tag": "↓←"},
		{"t": 0.08, "mx": -1.0, "b": true, "tag": "←+B"},
		{"t": 0.90, "tag": "突进踢收招"},
		{"t": 0.30, "mx": 1.0, "tag": "推右"},
		{"t": 0.12, "down": true, "tag": "↓(面向右)"},
		{"t": 0.10, "down": true, "mx": -1.0, "tag": "↓←"},
		{"t": 0.08, "mx": -1.0, "a": true, "tag": "←+A"},
		{"t": 0.90, "tag": "气弹收招"},
		{"t": 0.30, "mx": -1.0, "tag": "推左"},
		{"t": 0.12, "down": true, "tag": "↓(面向左)"},
		{"t": 0.10, "down": true, "mx": -1.0, "tag": "↓←(此时是前)"},
		{"t": 0.08, "mx": -1.0, "a": true, "tag": "←+A"},
		{"t": 0.90, "tag": "升龙拳收招"},
		{"t": 0.30, "mx": -1.0, "tag": "推左"},
		{"t": 0.25, "mx": 1.0, "b": true, "tag": "推右+B(同一帧)"},
		{"t": 0.90, "tag": "重踢收招"},
		{"t": 0.30, "mx": -1.0, "tag": "推左"},
		{"t": 0.25, "mx": -1.0, "b": true, "tag": "推左+B(同一帧)"},
		{"t": 0.90, "tag": "重踢(朝左)收招"},
		{"t": 0.25, "down": true, "mx": 1.0, "b": true, "tag": "蹲+推右+B"},
		{"t": 0.90, "tag": "蹲踢收招"},
		{"t": 0.30, "mx": -1.0, "tag": "推左(背对对手)"},
		{"t": 0.40, "d": true, "tag": "按防御"},
		{"t": 0.20, "tag": "结束"},
	]
	if _move_step >= script.size():
		if _move_step != 999:
			_move_step = 999
			print("[facing] done")
		return
	var st: Dictionary = script[_move_step]
	if st.has("mx"):
		inp.move_x = float(st["mx"])
	if st.get("down", false):
		inp.down = true
	if st.get("a", false):
		inp.a = true
	if st.get("b", false):
		inp.b = true
	if st.get("d", false):
		inp.d = true
	_move_t += delta
	if _move_t >= float(st["t"]):
		print("[facing] step=%d %s facing=%d atk=%s x=%.0f" % [_move_step + 1, String(st.get("tag", "")),
			f.facing, String(f.attack.get("name", "-")), f.position.x])
		_move_step += 1
		_move_t = 0.0


## PD_DEBUG=poses：冻结状态机，把 1P 依次摆成各个动画的最后一帧，方便目视检查帧图集
func _run_poses(delta: float) -> void:
	for inp in inputs:
		inp.move_x = 0.0
		inp.up = false
		inp.down = false
		inp.a = false
		inp.b = false
		inp.c = false
		inp.d = false
	if phase != Phase.FIGHT:
		return
	if _move_step >= POSE_ANIMS.size():
		if _move_step != 999:
			_move_step = 999
			print("[poses] done")
		return
	var f := fighters[0]
	var aname := String(POSE_ANIMS[_move_step])
	debug_pose_name = aname
	var n := 0
	if f.anim.sprite_frames != null and f.anim.sprite_frames.has_animation(aname):
		n = f.anim.sprite_frames.get_frame_count(aname)
	f.debug_pose(aname, maxi(0, n - 1))
	_move_t += delta
	if _move_t >= 0.35:
		print("[poses] %d/%d %s frames=%d" % [_move_step + 1, POSE_ANIMS.size(), aname, n])
		_move_step += 1
		_move_t = 0.0

