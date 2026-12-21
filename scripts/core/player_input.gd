class_name PlayerInput
extends RefCounted
## 单个玩家的输入状态：触控 / 键盘写入原始值，update() 负责生成"刚按下"边沿

# 原始状态（由触控或键盘写入）
var move_x := 0.0
var up := false
var down := false
var a := false
var b := false
var c := false
var d := false

# 是否有触点正压在本玩家的掌机上（用于键盘/触控优先级）
var touch_active := false

# 极短点按的缓冲，保证一帧内按下又松开的键不会丢
var _tap_a := false
var _tap_b := false
var _tap_c := false
var _tap_d := false
var _tap_up := false

# 边沿输出
var a_pressed := false
var b_pressed := false
var c_pressed := false
var d_pressed := false
var up_pressed := false
var left_pressed := false
var right_pressed := false

var _pa := false
var _pb := false
var _pc := false
var _pd := false
var _pup := false
var _pl := false
var _pr := false


func set_btn(btn: String, v: bool) -> void:
	match btn:
		"a": a = v
		"b": b = v
		"c": c = v
		"d": d = v


func tap(btn: String) -> void:
	match btn:
		"a": _tap_a = true
		"b": _tap_b = true
		"c": _tap_c = true
		"d": _tap_d = true
		"up": _tap_up = true


func update() -> void:
	var na := a or _tap_a
	var nb := b or _tap_b
	var nc := c or _tap_c
	var nd := d or _tap_d
	var nu := up or _tap_up
	a_pressed = na and not _pa
	b_pressed = nb and not _pb
	c_pressed = nc and not _pc
	d_pressed = nd and not _pd
	up_pressed = nu and not _pup
	var nl := move_x < -0.4
	var nr := move_x > 0.4
	left_pressed = nl and not _pl
	right_pressed = nr and not _pr
	_pa = na
	_pb = nb
	_pc = nc
	_pd = nd
	_pup = nu
	_pl = nl
	_pr = nr
	_tap_a = false
	_tap_b = false
	_tap_c = false
	_tap_d = false
	_tap_up = false


func clear() -> void:
	move_x = 0.0
	up = false
	down = false
	a = false
	b = false
	c = false
	d = false
	_tap_a = false
	_tap_b = false
	_tap_c = false
	_tap_d = false
	_tap_up = false
