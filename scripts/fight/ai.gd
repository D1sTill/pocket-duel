class_name AIController
extends RefCounted
## 人机对手：距离判断 + 随机出招 + 反应延迟。
## 会用下段扫堂腿破站立防御、跳起飞踢破下蹲防御，偶尔搓招（↓前A / ↓后B / ↓前B）。

var _think := 0.0
var _plan := 0
var _plan_time := 0.0
var _rng := RandomNumberGenerator.new()
## 搓招输入序列（每项是一帧持续时长 + 方向 / 按键）
var _macro: Array = []
var _macro_t := 0.0
## 被岩石 / 木箱 / 外机挡住时的"卡住"计时（见 _stuck_check）
var _stuck_t := 0.0
var _last_x := 0.0


func _init() -> void:
	_rng.randomize()


func think(delta: float, me: Fighter, opp: Fighter, inp: PlayerInput) -> void:
	inp.move_x = 0.0
	inp.up = false
	inp.down = false
	inp.a = false
	inp.b = false
	inp.c = false
	inp.d = false
	if not _macro.is_empty():
		_run_macro(delta, me, opp, inp)
		return
	if me.state == Fighter.S.ATTACK:
		return
	_think -= delta
	_plan_time -= delta
	var dist := absf(me.position.x - opp.position.x)
	var dir := 1.0 if opp.position.x >= me.position.x else -1.0
	if _think > 0.0:
		_apply(me, opp, inp, dist, dir)
		_stuck_check(delta, me, inp)
		return
	_think = _rng.randf_range(0.12, 0.32)
	var r := _rng.randf()
	var opp_guard := opp.state == Fighter.S.BLOCK
	if opp.state == Fighter.S.ATTACK and dist < 150.0 and r < 0.45:
		_plan = 3  # 防御
		_plan_time = _rng.randf_range(0.25, 0.5)
	elif dist > 170.0:
		_plan = 0  # 靠近
		_plan_time = _rng.randf_range(0.3, 0.7)
	elif dist > 105.0:
		_plan = 1 if r < 0.55 else 4  # 靠近或跳
		_plan_time = _rng.randf_range(0.2, 0.45)
	else:
		if me.energy >= Fighter.MAX_ENERGY and r < 0.3:
			_plan = 6  # 技能
		elif opp_guard and not opp.crouching and r < 0.6:
			_plan = 7  # 对手站着防 → 下段扫堂腿
		elif opp_guard and opp.crouching and r < 0.6:
			_plan = 8  # 对手蹲着防 → 跳起飞踢
		elif r < 0.42:
			_plan = 2  # 轻拳连击
		elif r < 0.58:
			_plan = 5  # 重击
		elif r < 0.70:
			_plan = 7
		elif r < 0.80:
			_plan = 8
		elif r < 0.90:
			_plan = 9  # 搓招
		elif r < 0.96:
			_plan = 3  # 防御
		else:
			_plan = 0
		_plan_time = _rng.randf_range(0.15, 0.4)
	_apply(me, opp, inp, dist, dir)
	_stuck_check(delta, me, inp)


## 一直想走却没走动（被岩石 / 木箱 / 外机挡住）：隔一会儿跳一下翻过去
func _stuck_check(delta: float, me: Fighter, inp: PlayerInput) -> void:
	if inp.move_x == 0.0 or not me.on_floor:
		_stuck_t = 0.0
		_last_x = me.position.x
		return
	if absf(me.position.x - _last_x) < 0.8:
		_stuck_t += delta
	else:
		_stuck_t = 0.0
	_last_x = me.position.x
	if _stuck_t > 0.25 and _stuck_t < 0.40:
		inp.up = true
	elif _stuck_t >= 0.40:
		_stuck_t = 0.0


func _apply(me: Fighter, opp: Fighter, inp: PlayerInput, dist: float, dir: float) -> void:
	# 朝向跟随摇杆：出招前先确认已经面向对手，否则先推一下摇杆把身体转过来
	var facing_ok := int(me.facing) == int(signf(dir))
	match _plan:
		0:
			inp.move_x = dir
		1:
			inp.move_x = dir
			if dist < 140.0 and facing_ok:
				inp.a = true
		2:
			# 交替按下，模拟连按轻拳打出三连击
			if facing_ok:
				inp.a = (Time.get_ticks_msec() / 140) % 2 == 0
			else:
				inp.move_x = dir
		3:
			inp.d = true
			inp.down = dist < 120.0 and _rng.randf() < 0.5
			if _plan_time <= 0.0:
				_plan = 0
		4:
			inp.up = true
			inp.move_x = dir
			if _plan_time <= 0.0:
				_plan = 1
		5:
			if facing_ok:
				inp.b = true
			else:
				inp.move_x = dir
		6:
			if facing_ok:
				inp.c = true
			else:
				inp.move_x = dir
		7:
			# 下段：按住下再出轻拳
			if facing_ok:
				inp.down = true
				inp.a = (Time.get_ticks_msec() / 120) % 2 == 0
			else:
				inp.move_x = dir
		8:
			# 跳起飞踢：起跳后在空中按轻拳
			inp.up = _plan_time > 0.18
			inp.move_x = dir
			inp.a = _plan_time <= 0.18 and facing_ok
		9:
			# 突进踢（kind 1）要故意先转身，所以不看 facing_ok；升龙 / 旋风必须先面向对手
			var kind := _rng.randi_range(0, 2)
			if kind == 1 or facing_ok:
				_start_macro(kind)
			else:
				inp.move_x = dir
	if _plan_time <= 0.0 and _plan in [1, 2, 5, 6, 7, 8, 9]:
		_plan = 0


func _start_macro(kind: int) -> void:
	match kind:
		0:  # ↓→ + A 升龙拳
			_macro = [{"t": 0.10, "down": true}, {"t": 0.08, "down": true, "fwd": true},
				{"t": 0.08, "fwd": true, "a": true}]
		1:  # 突进踢：招式朝最后推的方向打出，所以先转身背对对手，再 ↓ + 朝对手方向 + B
			_macro = [{"t": 0.10, "back": true}, {"t": 0.10, "down": true},
				{"t": 0.08, "down": true, "fwd": true}, {"t": 0.08, "fwd": true, "b": true}]
		_:  # ↓→ + B 旋风腿
			_macro = [{"t": 0.10, "down": true}, {"t": 0.08, "down": true, "fwd": true},
				{"t": 0.08, "fwd": true, "b": true}]
	_macro_t = 0.0
	_plan = 0


func _run_macro(delta: float, me: Fighter, opp: Fighter, inp: PlayerInput) -> void:
	var dir := 1.0 if opp.position.x >= me.position.x else -1.0
	var st: Dictionary = _macro[0]
	_macro_t += delta
	if st.get("down", false):
		inp.down = true
	if st.get("fwd", false):
		inp.move_x = dir
	if st.get("back", false):
		inp.move_x = -dir
	if st.get("a", false):
		inp.a = true
	if st.get("b", false):
		inp.b = true
	if _macro_t >= float(st["t"]):
		_macro.pop_front()
		_macro_t = 0.0
