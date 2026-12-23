class_name FightHud
extends Control
## 每个小屏内的 HUD：己方血条在左、对方在右，各自朝向自己玩家。
## 另外负责菜单、选角色、选地图三个界面（每个小屏按"我是谁"画自己的光标），
## 以及首页按 C 唤出的连招表（每个小屏各画一份，× 在各自屏幕的右上角）。

const COL_P1 := Color("e24a3c")
const COL_P2 := Color("3a7be0")
const COL_BG := Color(0.07, 0.07, 0.1, 0.85)
const COL_ENERGY := Color("f6c84c")
const COL_PANEL := Color(0.08, 0.09, 0.13, 0.94)

## 小屏逻辑尺寸（main.gd 的 VIEW_SIZE）
const VIEW_W := 560.0
const VIEW_H := 350.0
## 连招表：整屏铺满，右上角 × 关闭
const SHEET_MARGIN := 6.0
const SHEET_CLOSE_SIZE := 30.0
const SHEET_CLOSE_RECT := Rect2(VIEW_W - SHEET_MARGIN - 8.0 - SHEET_CLOSE_SIZE,
	SHEET_MARGIN + 8.0, SHEET_CLOSE_SIZE, SHEET_CLOSE_SIZE)
const COL_SHEET_BG := Color(0.045, 0.05, 0.075, 0.97)
const COL_SHEET_FRAME := Color(0.32, 0.58, 0.92, 0.95)
const COL_SHEET_HEAD := Color("ffd24a")
const COL_SHEET_KEY := Color("8fd0ff")
const COL_SHEET_BODY := Color(0.90, 0.93, 1.0, 0.94)
const COL_SHEET_NOTE := Color(1, 1, 1, 0.55)
const COL_CLOSE_BG := Color(0.34, 0.12, 0.13, 0.96)
const COL_CLOSE_HOT := Color(0.82, 0.24, 0.22, 1.0)

var world: FightWorld
var me_idx := 0
var font: Font
var logo: Texture2D
## 指针是否压在本屏连招表的 × 上（由 main 写入，用来高亮）
var close_hover := false
var _sheets := {}
var _bgs := {}
var _portraits := {}


## 连招表右上角 × 的矩形（小屏坐标，560x350）
static func sheet_close_rect() -> Rect2:
	return SHEET_CLOSE_RECT



func _ready() -> void:
	font = UiKit.font()
	if ResourceLoader.exists("res://art/title/logo.png"):
		logo = load("res://art/title/logo.png")
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _col(idx: int) -> Color:
	return COL_P1 if idx == 0 else COL_P2


func _name(idx: int) -> String:
	if idx == 1 and world.mode == 1:
		return "电脑 " + world.fighters[1].display_name()
	return world.fighters[idx].display_name()


func _sheet(cid: String) -> Texture2D:
	if not _sheets.has(cid):
		_sheets[cid] = load(Roster.CHARS[cid]["sheet"])
	return _sheets[cid]


func _bg(sid: String) -> Texture2D:
	if not _bgs.has(sid):
		_bgs[sid] = load(StageData.STAGES[sid]["bg"])
	return _bgs[sid]


## 选人卡片里的头像：art/chars/<id>/portrait.png（苍雷 / 赤焰是生图立绘，奶蛙是图集第 0 帧放大）
func _portrait(cid: String) -> Texture2D:
	if not _portraits.has(cid):
		var path := "res://art/chars/%s/portrait.png" % cid
		_portraits[cid] = load(path) if ResourceLoader.exists(path) else null
	return _portraits[cid]


func _draw() -> void:
	if world == null or world.fighters.size() < 2:
		return
	var me: Fighter = world.fighters[me_idx]
	var op: Fighter = world.fighters[1 - me_idx]
	var w := size.x

	if world.phase == FightWorld.Phase.SELECT_CHAR:
		_draw_char_select(w)
		return
	if world.phase == FightWorld.Phase.SELECT_MAP:
		_draw_map_select(w)
		return

	# 血条
	_bar(Rect2(10, 10, 250, 20), me.hp / Fighter.MAX_HP, _col(me_idx), 2.0, false)
	_bar(Rect2(w - 260, 12, 250, 14), op.hp / Fighter.MAX_HP, _col(1 - me_idx), 1.0, true)
	# 能量
	var er := Rect2(10, 34, 150, 8)
	draw_rect(er, COL_BG)
	var full := me.energy >= Fighter.MAX_ENERGY
	var ec := COL_ENERGY if not full else Color(1.0, 0.95, 0.6).lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015))
	draw_rect(Rect2(er.position, Vector2(er.size.x * me.energy / Fighter.MAX_ENERGY, er.size.y)), ec)
	draw_rect(er, Color(1, 1, 1, 0.7), false, 1.0)
	if full:
		_text(Vector2(166, 43), "C 技能!", 12, HORIZONTAL_ALIGNMENT_LEFT, 120, COL_ENERGY)
	# 名字
	_text(Vector2(10, 58), _name(me_idx), 12, HORIZONTAL_ALIGNMENT_LEFT, 200, Color.WHITE)
	_text(Vector2(w - 260, 58), _name(1 - me_idx), 12, HORIZONTAL_ALIGNMENT_RIGHT, 250, Color.WHITE)
	# 回合灯
	for i in 2:
		var on_me := i < int(world.wins[me_idx])
		var on_op := i < int(world.wins[1 - me_idx])
		draw_circle(Vector2(232 - i * 14, 53), 5.0, Color("ffd24a") if on_me else Color(1, 1, 1, 0.25))
		draw_circle(Vector2(w - 232 + i * 14, 53), 5.0, Color("ffd24a") if on_op else Color(1, 1, 1, 0.25))
	# 计时
	if world.phase != FightWorld.Phase.MENU:
		var t := str(int(ceil(world.timer)))
		var tc := Color.WHITE if world.timer > 10.0 else Color("ff5a4a")
		draw_rect(Rect2(w * 0.5 - 26, 6, 52, 30), COL_BG)
		_text(Vector2(w * 0.5 - 26, 29), t, 22, HORIZONTAL_ALIGNMENT_CENTER, 52, tc)
		_text(Vector2(w * 0.5 - 90, 52), StageData.STAGES[world.last_round_map]["name"],
			12, HORIZONTAL_ALIGNMENT_CENTER, 180, Color(1, 1, 1, 0.75))

	# 连击 / 招式名 / COUNTER：己方在左，对手在右
	_draw_combo(Vector2(12, 100), me, HORIZONTAL_ALIGNMENT_LEFT)
	_draw_combo(Vector2(w - 212, 100), op, HORIZONTAL_ALIGNMENT_RIGHT)

	# 中央消息
	if world.message != "":
		_text_shadow(Vector2(0, 168), world.message, 38, HORIZONTAL_ALIGNMENT_CENTER, w, Color("fff2c8"))
	if world.sub_message != "":
		_text_shadow(Vector2(0, 204), world.sub_message, 17, HORIZONTAL_ALIGNMENT_CENTER, w, Color.WHITE)

	if world.phase == FightWorld.Phase.MENU:
		_draw_menu(w)
		if world.combo_sheet_open:
			_draw_combo_sheet(w)


# ------------------------------------------------------------ 连招表（首页按 C 唤出，每块小屏各一份）
func _draw_combo_sheet(w: float) -> void:
	var p := Rect2(SHEET_MARGIN, SHEET_MARGIN, w - SHEET_MARGIN * 2.0, VIEW_H - SHEET_MARGIN * 2.0)
	draw_rect(Rect2(0, 0, w, VIEW_H), Color(0.02, 0.02, 0.05, 0.86))
	draw_rect(p, COL_SHEET_BG)
	draw_rect(Rect2(p.position, Vector2(p.size.x, 3.0)), COL_SHEET_FRAME)
	draw_rect(p, COL_SHEET_FRAME, false, 2.0)

	_text_shadow(Vector2(18, 31), "连招表", 19, HORIZONTAL_ALIGNMENT_LEFT, 120, Color("fff2c8"))
	_text(Vector2(100, 30), "出招 · 克制 · 进阶", 11, HORIZONTAL_ALIGNMENT_LEFT, 200, COL_SHEET_NOTE)
	_draw_sheet_close()

	var lx := 18.0
	var rx := 288.0
	var y := 52.0
	# ---- 左栏
	_sheet_head(lx, y, "基础操作")
	y += 19.0
	y = _sheet_row(lx, y, 62.0, "1P", "A/D 移动 · W 跳 · S 蹲")
	y = _sheet_row(lx, y, 62.0, "", "J 轻拳 · K 重踢 · L 必杀 · I 防御")
	y = _sheet_row(lx, y, 62.0, "2P", "←/→ 移动 · ↑ 跳 · ↓ 蹲")
	y = _sheet_row(lx, y, 62.0, "", "小键盘 1/2/3/5 = A/B/C/D")
	y += 7.0
	_sheet_head(lx, y, "地面招式")
	y += 19.0
	y = _sheet_row(lx, y, 62.0, "A", "轻拳（中段）· 连按三连")
	y = _sheet_row(lx, y, 62.0, "B", "重踢（中段 · 击飞）")
	y = _sheet_row(lx, y, 62.0, "连段中 B", "派生重踢")
	y += 7.0
	_sheet_head(lx, y, "下段 · 破站立防御")
	y += 19.0
	y = _sheet_row(lx, y, 62.0, "↓ + A", "扫堂腿")
	y = _sheet_row(lx, y, 62.0, "↓ + B", "下段重踢（起手慢）")
	y += 7.0
	_sheet_head(lx, y, "空中 · 破下蹲防御")
	y += 19.0
	y = _sheet_row(lx, y, 62.0, "空中 A", "空中飞踢（上段）")
	_sheet_row(lx, y, 62.0, "空中 B", "空中重踢（上段 · 击飞）")

	# ---- 右栏
	y = 52.0
	_sheet_head(rx, y, "搓招（站在地上）")
	y += 19.0
	y = _sheet_row(rx, y, 66.0, "↓+前+A", "升龙拳（起身击飞）")
	y = _sheet_row(rx, y, 66.0, "↓+前+B", "旋风腿（三段突进）")
	y = _sheet_row(rx, y, 66.0, "↓+后+B", "突进踢（快速前冲）")
	y = _sheet_row(rx, y, 66.0, "↓+后+A", "气弹（耗 30 能量）")
	y = _sheet_note(rx, y, "前 / 后 = 按下 ↓ 时的朝向")
	y += 7.0
	_sheet_head(rx, y, "防御克制")
	y += 19.0
	y = _sheet_row(rx, y, 66.0, "站立防御", "挡中上段 · 被下段破")
	y = _sheet_row(rx, y, 66.0, "下蹲防御", "↓+D 挡中下段 · 被上段破")
	y += 7.0
	_sheet_head(rx, y, "进阶机制")
	y += 19.0
	y = _sheet_row(rx, y, 66.0, "COUNTER", "前摇命中 · 伤害 ×1.25")
	y = _sheet_row(rx, y, 66.0, "连击", "硬直中连中 · 伤害递减")
	y = _sheet_row(rx, y, 66.0, "取消", "命中后可接 A / B")
	y = _sheet_row(rx, y, 66.0, "必杀", "C 键 · 需能量满")
	_sheet_row(rx, y, 66.0, "朝向", "招式朝最后推的方向")

	_text(Vector2(0, VIEW_H - 14.0), "按 C 关闭 · 或点右上角 ×", 11,
		HORIZONTAL_ALIGNMENT_CENTER, w, Color(1, 1, 1, 0.45))


func _draw_sheet_close() -> void:
	var cr := SHEET_CLOSE_RECT
	draw_rect(cr, COL_CLOSE_HOT if close_hover else COL_CLOSE_BG)
	draw_rect(cr, Color(1, 1, 1, 0.9 if close_hover else 0.5), false, 1.5)
	var pad := 9.0
	var a := cr.position + Vector2(pad, pad)
	var b := cr.end - Vector2(pad, pad)
	var c := Color.WHITE if close_hover else Color(1, 1, 1, 0.92)
	draw_line(a, b, c, 2.5, true)
	draw_line(Vector2(b.x, a.y), Vector2(a.x, b.y), c, 2.5, true)


## 小节标题（返回不变，y 由调用方推进）
func _sheet_head(x: float, y: float, txt: String) -> void:
	draw_rect(Rect2(x, y - 11.0, 3.0, 13.0), COL_SHEET_FRAME)
	_text(Vector2(x + 8.0, y), txt, 13, HORIZONTAL_ALIGNMENT_LEFT, 240, COL_SHEET_HEAD)


## 一行「按键 → 说明」，返回下一行的 y
func _sheet_row(x: float, y: float, kw: float, key: String, desc: String) -> float:
	if key != "":
		_text(Vector2(x, y), key, 12, HORIZONTAL_ALIGNMENT_LEFT, kw, COL_SHEET_KEY)
	_text(Vector2(x + kw, y), desc, 12, HORIZONTAL_ALIGNMENT_LEFT, 250.0 - kw, COL_SHEET_BODY)
	return y + 15.0


## 一行灰色小字注释
func _sheet_note(x: float, y: float, txt: String) -> float:
	_text(Vector2(x, y), txt, 11, HORIZONTAL_ALIGNMENT_LEFT, 250.0, COL_SHEET_NOTE)
	return y + 15.0


func _draw_menu(w: float) -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.03, 0.03, 0.06, 0.72))
	if logo != null:
		var lw := 250.0
		var lh := lw * float(logo.get_height()) / float(logo.get_width())
		draw_texture_rect(logo, Rect2((w - lw) * 0.5, 4, lw, lh), false)
	var y := 150.0
	_menu_line(Vector2(0, y), "A 键    双人对战", 19, Color("ffd24a"))
	_menu_line(Vector2(0, y + 26), "B 键    人机对战", 19, Color("8fd0ff"))
	_menu_line(Vector2(0, y + 52), "C 键    连招表", 19, Color("8fd0ff"))
	var flip_txt := "开" if world.p2_flipped else "关"
	_menu_line(Vector2(0, y + 78), "D 键    2P 画面旋转：" + flip_txt, 13, Color(1, 1, 1, 0.85))
	var dim := Color(1, 1, 1, 0.62)
	_menu_line(Vector2(0, y + 102), "A 轻拳   B 重踢   C 必杀(能量满)   D 防御   ↓+D 下蹲防御", 11, dim)
	_menu_line(Vector2(0, y + 122), "三局两胜 · 地图由双方各选一张 · 招式与克制详见「连招表」", 11, dim)


func _draw_combo(pos: Vector2, f: Fighter, align: int) -> void:
	if f.combo >= 2 and f.combo_timer > 0.0:
		_text_shadow(pos, "%d 连击" % f.combo, 24, align, 200, Color("ffd24a"))
		_text(Vector2(pos.x, pos.y + 18), "%d 伤害" % int(round(f.combo_dmg)), 12, align, 200, Color(1, 1, 1, 0.85))
	if f.move_timer > 0.0 and f.move_name != "":
		_text(Vector2(pos.x, pos.y + 36), f.move_name, 14, align, 200, Color("8fd0ff"))
	if f.counter_timer > 0.0:
		_text_shadow(Vector2(pos.x, pos.y + 58), "COUNTER!", 18, align, 200, Color("ff6a4a"))


func _menu_line(pos: Vector2, txt: String, fsize: int, col: Color) -> void:
	_text_shadow(pos, txt, fsize, HORIZONTAL_ALIGNMENT_CENTER, size.x, col)


# ------------------------------------------------------------ 选角色
func _draw_char_select(w: float) -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.05, 0.08, 0.9))
	_text_shadow(Vector2(0, 30), "选择角色", 22, HORIZONTAL_ALIGNMENT_CENTER, w, Color("fff2c8"))
	_text(Vector2(0, 46), "你是 %dP  ·  角色通关单人闯关后解锁" % (me_idx + 1), 12, HORIZONTAL_ALIGNMENT_CENTER, w, _col(me_idx))

	var ids: Array = Roster.ORDER
	var n := ids.size()
	var cw := 150.0
	var gap := 16.0
	var x0 := (w - (cw * n + gap * (n - 1))) * 0.5
	var y0 := 54.0
	var ch := 142.0
	var unlocked: Array = UnlockData.unlocked_fighters()
	for i in n:
		var cid := String(ids[i])
		var cfg: Dictionary = Roster.CHARS[cid]
		var r := Rect2(x0 + i * (cw + gap), y0, cw, ch)
		var is_unlocked: bool = unlocked.has(cid)
		var mine: bool = world.sel_char[me_idx] == cid
		var theirs: bool = world.sel_char[1 - me_idx] == cid
		var accent: Color = cfg["accent"]
		draw_rect(r, COL_PANEL)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 3.0)), accent if is_unlocked else Color(accent.r, accent.g, accent.b, 0.35))
		# 头像：有人物立绘的用立绘，否则退回图集第 0 帧
		var box := Rect2(r.position.x + (cw - 90.0) * 0.5, r.position.y + 8.0, 90.0, 90.0)
		var pt := _portrait(cid)
		var tint_col := Color.WHITE if is_unlocked else Color(0.32, 0.37, 0.5, 1.0)
		if pt != null:
			draw_texture_rect(pt, box, false, tint_col)
		else:
			var fsize: Vector2i = cfg["frame"]
			draw_texture_rect_region(_sheet(cid), box, Rect2(0, 0, fsize.x, fsize.y), tint_col)
		_text(Vector2(r.position.x, r.position.y + 118.0), String(cfg["name"]),
			16, HORIZONTAL_ALIGNMENT_CENTER, cw, Color.WHITE if is_unlocked else Color(0.62, 0.68, 0.8))
		if is_unlocked:
			_text(Vector2(r.position.x, r.position.y + 134.0), _tag(mine, theirs), 11,
				HORIZONTAL_ALIGNMENT_CENTER, cw, _col(me_idx) if mine else (_col(1 - me_idx) if theirs else Color(1, 1, 1, 0.55)))
			if mine:
				draw_rect(r.grow(3.0), _col(me_idx), false, 3.0)
			elif theirs:
				draw_rect(r.grow(2.0), _col(1 - me_idx), false, 1.5)
		else:
			# 未解锁：压暗 + 锁提示
			draw_rect(Rect2(r.position.x + 1.0, r.position.y + 3.0, r.size.x - 2.0, r.size.y - 4.0), Color(0.04, 0.05, 0.1, 0.45))
			_text(Vector2(r.position.x, r.position.y + 134.0), UnlockData.unlock_hint(cid), 10,
				HORIZONTAL_ALIGNMENT_CENTER, cw, Color(1, 0.74, 0.36, 0.95))

	# 关卡 Boss 角色池（占位）
	var bl := "关卡 Boss 角色池（占位，暂不可选）"
	_text(Vector2(x0, 212.0), bl, 11, HORIZONTAL_ALIGNMENT_LEFT, w, Color(1, 1, 1, 0.55))
	var bosses: Array = UnlockData.bosses()
	var by := 218.0
	var bh := 42.0
	for i in bosses.size():
		var e: Dictionary = bosses[i]
		var cid2 := String(e["id"])
		var r2 := Rect2(x0 + i * (cw + gap), by, cw, bh)
		var ecol: Color = e.get("accent", Color(0.6, 0.8, 0.9))
		var got: bool = UnlockData.is_unlocked(cid2)
		draw_rect(r2, Color(0.07, 0.08, 0.13, 0.94))
		draw_rect(r2, Color(ecol.r, ecol.g, ecol.b, 0.75 if got else 0.35), false, 1.5)
		_text(Vector2(r2.position.x, r2.position.y + 17.0), "%s · BOSS" % String(e.get("name", "")), 13,
			HORIZONTAL_ALIGNMENT_CENTER, cw, ecol if got else Color(ecol.r, ecol.g, ecol.b, 0.6))
		var sub := "已加入 · 待补齐" if got else "%s后加入" % UnlockData.unlock_hint(cid2).trim_prefix("通关「").replace("」解锁", "")
		_text(Vector2(r2.position.x, r2.position.y + 34.0), sub, 10, HORIZONTAL_ALIGNMENT_CENTER, cw,
			Color(1, 1, 1, 0.65) if got else Color(1, 1, 1, 0.42))

	_text(Vector2(0, 280.0), "左右 选择     A 确认     B 撤销", 13, HORIZONTAL_ALIGNMENT_CENTER, w, Color(1, 1, 1, 0.8))
	_text(Vector2(0, 300.0), _lock_line(), 12, HORIZONTAL_ALIGNMENT_CENTER, w, Color("ffd24a"))
	_text(Vector2(0, 318.0), "键盘：1P A/D 移动 J 确认 K 撤销    2P ←/→ 移动 小键盘1 确认 小键盘2 撤销",
		10, HORIZONTAL_ALIGNMENT_CENTER, w, Color(1, 1, 1, 0.5))


func _tag(mine: bool, theirs: bool) -> String:
	var s := ""
	if mine:
		s += "%dP" % (me_idx + 1)
		if world.locked[me_idx]:
			s += " ✔"
	if theirs:
		if s != "":
			s += " / "
		s += "%dP" % (2 - me_idx)
		if world.locked[1 - me_idx]:
			s += " ✔"
	return s


func _lock_line() -> String:
	if world.mode == 1:
		return "电脑自动选择中…" if not world.locked[1] else "双方已确认"
	var a := "已确认" if world.locked[0] else "选择中"
	var b := "已确认" if world.locked[1] else "选择中"
	return "1P %s    2P %s" % [a, b]


# ------------------------------------------------------------ 选地图
func _draw_map_select(w: float) -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.05, 0.08, 0.9))
	_text_shadow(Vector2(0, 34), "选择地图", 24, HORIZONTAL_ALIGNMENT_CENTER, w, Color("fff2c8"))
	_text(Vector2(0, 54), "你是 %dP" % (me_idx + 1), 13, HORIZONTAL_ALIGNMENT_CENTER, w, _col(me_idx))

	var ids: Array = StageData.ORDER
	var n := ids.size()
	var cw := 168.0
	var gap := 10.0
	var x0 := (w - (cw * n + gap * (n - 1))) * 0.5
	for i in n:
		var sid := String(ids[i])
		var st: Dictionary = StageData.STAGES[sid]
		var r := Rect2(x0 + i * (cw + gap), 72.0, cw, 150.0)
		var mine: bool = world.sel_map[me_idx] == sid
		var theirs: bool = world.sel_map[1 - me_idx] == sid
		var accent: Color = st["accent"]
		draw_rect(r, COL_PANEL)
		var tex := _bg(sid)
		var th := Rect2(r.position.x + 6.0, r.position.y + 6.0, cw - 12.0, 82.0)
		# 缩略图取背景中间偏下的一块（地面与台阶所在）
		var sw := float(tex.get_width()) * 0.5
		var sh := sw * th.size.y / th.size.x
		draw_texture_rect_region(tex, th, Rect2((tex.get_width() - sw) * 0.5, tex.get_height() * 0.55 - sh * 0.5, sw, sh))
		draw_rect(th, accent, false, 1.5)
		_text(Vector2(r.position.x, r.position.y + 108.0), String(st["name"]),
			17, HORIZONTAL_ALIGNMENT_CENTER, cw, Color.WHITE)
		_text(Vector2(r.position.x, r.position.y + 126.0), String(st["blurb"]),
			11, HORIZONTAL_ALIGNMENT_CENTER, cw, Color(1, 1, 1, 0.65))
		_text(Vector2(r.position.x, r.position.y + 144.0), _tag(mine, theirs),
			12, HORIZONTAL_ALIGNMENT_CENTER, cw, _col(me_idx) if mine else _col(1 - me_idx))
		if mine:
			draw_rect(r.grow(3.0), _col(me_idx), false, 3.0)
		elif theirs:
			draw_rect(r.grow(2.0), _col(1 - me_idx), false, 1.5)
	_text(Vector2(0, 252.0), "左右 选择     A 确认     B 撤销", 14, HORIZONTAL_ALIGNMENT_CENTER, w, Color(1, 1, 1, 0.8))
	# 回合地图顺序预览
	var a := String(world.sel_map[0])
	var b := String(world.sel_map[1])
	var na := String(StageData.STAGES[a]["name"])
	var nb := String(StageData.STAGES[b]["name"])
	var line := ""
	if a == b:
		line = "双方同图：三局都在「%s」" % na
	else:
		line = "第1局 %s（1P）  第2局 %s（2P）  第3局 随机" % [na, nb]
	_text(Vector2(0, 278.0), line, 14, HORIZONTAL_ALIGNMENT_CENTER, w, Color("ffd24a"))
	_text(Vector2(0, 302.0), _lock_line(), 13, HORIZONTAL_ALIGNMENT_CENTER, w, Color(1, 1, 1, 0.8))
	_text(Vector2(0, 326.0), "键盘：1P A/D 移动 J 确认 K 撤销    2P ←/→ 移动 小键盘1 确认 小键盘2 撤销",
		11, HORIZONTAL_ALIGNMENT_CENTER, w, Color(1, 1, 1, 0.5))


func _bar(r: Rect2, ratio: float, col: Color, border: float, anchor_right: bool) -> void:
	draw_rect(r.grow(2.0), COL_BG)
	var fill := r
	fill.size.x = r.size.x * clampf(ratio, 0.0, 1.0)
	if anchor_right:
		fill.position.x = r.end.x - fill.size.x
	draw_rect(fill, col)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, r.size.y * 0.35)), Color(1, 1, 1, 0.22))
	draw_rect(r.grow(2.0), Color(1, 1, 1, 0.75), false, border)


func _text(pos: Vector2, txt: String, fsize: int, align: int, width: float, col: Color) -> void:
	draw_string(font, pos, txt, align, width, fsize, col)


func _text_shadow(pos: Vector2, txt: String, fsize: int, align: int, width: float, col: Color) -> void:
	draw_string(font, pos + Vector2(2, 2), txt, align, width, fsize, Color(0, 0, 0, 0.85))
	draw_string(font, pos, txt, align, width, fsize, col)
