extends UiScreenBase
## 模式选择界面：主界面点击「开始游戏」后进入。
## 左卡「单人闯关」→ 关卡树；右卡「双人对战」→ 现有双人掌机对战场景。
## 贴图全部走 UiAssetSlots 槽位，后续替换美术只需按清单放同名切图。

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const STAGE_TREE_SCENE := "res://scenes/stage_tree.tscn"
const DUAL_SCENE := "res://scenes/main.tscn"

const CARD_SIZE := Vector2(760.0, 744.0)
const CARD_Y := 210.0
const CARD_X := [160.0, 1000.0]

var _cards: Array[Control] = []
var _card_tweens: Array = [null, null]
var _focus := 0

# 调试截图：PD_UI_SHOT=绝对路径；PD_UI_DEMO=single|dual|tree 控制聚焦卡片 / 自动进入关卡树
var _shot_path := OS.get_environment("PD_UI_SHOT")
var _shot_demo := OS.get_environment("PD_UI_DEMO")
var _shot_time := 0.0


func _ready() -> void:
	_setup_base("common_bg", Color(0.05, 0.07, 0.16, 0.58))
	_build_header()
	_build_cards()

	if _shot_demo == "dual":
		_focus = 1
	_refresh_focus(false)
	_fade_in()
	if _shot_demo == "tree":
		get_tree().create_timer(0.25).timeout.connect(_choose.bind(0))


func _process(delta: float) -> void:
	if _shot_path.is_empty():
		return
	_shot_time += delta
	if _shot_time >= 0.55:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("[mode_select] saved screenshot ", _shot_path)
		get_tree().quit()


# ------------------------------------------------------------------ 构建

func _build_header() -> void:
	make_back_button(design_root, Vector2(64.0, 48.0))

	var title := make_label(design_root, "选择游戏模式", Vector2(300.0, 26.0), Vector2(1000.0, 88.0),
		66, C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, C_OUTLINE, 9)
	title.name = "Title"
	make_label(design_root, "单人闯关，还是双人对战？选一条路开打。", Vector2(304.0, 110.0),
		Vector2(940.0, 42.0), 26, C_TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, C_OUTLINE, 4)

	var progress_chip := make_chip(design_root,
		"闯关进度  %d / %d" % [Campaign.cleared_count(), StageTreeData.total()],
		Vector2(1516.0, 60.0), Vector2(340.0, 62.0), Color(0.07, 0.09, 0.20, 0.92),
		C_WHITE, 24, C_CYAN, 2)
	progress_chip.name = "ProgressChip"


func _build_cards() -> void:
	_build_card({
		"name": "SingleCard",
		"x": CARD_X[0],
		"accent": C_CYAN,
		"bg_slot": "mode_card_single_bg",
		"title": "单人闯关",
		"tag": "关卡推进",
		"desc": "依次挑战天台、地下拳馆与竹林，\n通关当前关卡即可解锁下一关。",
		"note": "关卡与地图一一绑定，无需单独选图",
		"cta": "进入关卡树",
	}, 0)
	_build_card({
		"name": "DualCard",
		"x": CARD_X[1],
		"accent": C_PINK,
		"bg_slot": "mode_card_dual_bg",
		"title": "双人对战",
		"tag": "同屏对战",
		"desc": "两台掌机面对面对抗，\n三局两胜决出最终胜者。",
		"note": "同屏双掌机，1P 与 2P 各自操作",
		"cta": "开始对战",
	}, 1)


func _build_card(spec: Dictionary, index: int) -> void:
	var accent: Color = spec["accent"]
	var card := Control.new()
	card.name = String(spec["name"])
	card.position = Vector2(float(spec["x"]), CARD_Y)
	card.size = CARD_SIZE
	card.pivot_offset = CARD_SIZE * 0.5
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	design_root.add_child(card)
	_cards.append(card)

	# 卡片阴影 + 底板（优先使用可替换的整卡底板切图）
	make_panel(card, Vector2(7.0, 9.0), CARD_SIZE, Color(0.02, 0.03, 0.08, 0.55),
		Color.TRANSPARENT, 0, 30, false)
	var custom_bg := UiAssetSlots.texture(String(spec["bg_slot"]))
	if custom_bg != null:
		make_cover(card, custom_bg, Vector2.ZERO, CARD_SIZE)
	else:
		make_panel(card, Vector2.ZERO, CARD_SIZE, C_PANEL, accent, 4, 30, false)

	if index == 0:
		_build_single_preview(card)
	else:
		_build_dual_preview(card)

	make_label(card, String(spec["title"]), Vector2(36.0, 368.0), Vector2(430.0, 72.0),
		56, C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, C_OUTLINE, 6)
	make_chip(card, String(spec["tag"]), Vector2(596.0, 382.0), Vector2(130.0, 44.0),
		Color(0.07, 0.09, 0.20, 0.88), accent, 21, accent, 2)

	var desc := make_label(card, String(spec["desc"]), Vector2(36.0, 440.0), Vector2(688.0, 80.0),
		25, C_TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, C_OUTLINE, 2)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if index == 0:
		_build_single_stage_chips(card)
	else:
		_build_dual_feature_chips(card)

	make_label(card, String(spec["note"]), Vector2(36.0, 592.0), Vector2(688.0, 32.0),
		20, C_MUTED, HORIZONTAL_ALIGNMENT_LEFT)

	# 整卡点击层（CTA 会盖在它上面，单独响应）
	var hit := make_transparent_button(card, Vector2.ZERO, CARD_SIZE)
	hit.name = "HitButton"
	hit.mouse_entered.connect(_on_card_hover.bind(index, true))
	hit.mouse_exited.connect(_on_card_hover.bind(index, false))
	hit.button_down.connect(_on_card_down.bind(index))
	hit.button_up.connect(_on_card_up.bind(index))
	hit.pressed.connect(_choose.bind(index))

	var cta := make_button(card, String(spec["cta"]), Vector2(24.0, 638.0), Vector2(712.0, 82.0),
		accent, Color("#10162E"), 32, 22, C_OUTLINE)
	cta.name = "CtaButton"
	cta.mouse_entered.connect(_on_card_hover.bind(index, true))
	cta.mouse_exited.connect(_on_card_hover.bind(index, false))
	cta.pressed.connect(_choose.bind(index))


func _build_single_preview(card: Control) -> void:
	make_cover(card, UiAssetSlots.texture("mode_single_preview"), Vector2(24.0, 24.0), Vector2(712.0, 326.0))
	# 主角立绘复用主界面 hero，后续可单独替换为单人模式专供立绘
	make_picture(card, UiAssetSlots.texture("mode_single_hero"), Vector2(520.0, 42.0), Vector2(188.0, 306.0))
	make_chip(card, "STAGE 01-03", Vector2(40.0, 40.0), Vector2(190.0, 46.0),
		Color(0.07, 0.09, 0.20, 0.90), C_CYAN, 22, C_CYAN, 2)


func _build_dual_preview(card: Control) -> void:
	make_cover(card, UiAssetSlots.texture("mode_dual_preview"), Vector2(24.0, 24.0), Vector2(712.0, 326.0))
	var scrim := ColorRect.new()
	scrim.position = Vector2(24.0, 24.0)
	scrim.size = Vector2(712.0, 326.0)
	scrim.color = Color(0.04, 0.06, 0.15, 0.30)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(scrim)

	# 双方头像框：左 1P 青色，右 2P 粉色
	make_panel(card, Vector2(108.0, 96.0), Vector2(172.0, 172.0), Color(0.08, 0.10, 0.22, 0.90), C_CYAN, 4, 86, false)
	make_picture(card, UiAssetSlots.texture("mode_dual_avatar_p1"), Vector2(116.0, 104.0), Vector2(156.0, 156.0))
	make_panel(card, Vector2(480.0, 96.0), Vector2(172.0, 172.0), Color(0.08, 0.10, 0.22, 0.90), C_PINK, 4, 86, false)
	make_picture(card, UiAssetSlots.texture("mode_dual_avatar_p2"), Vector2(488.0, 104.0), Vector2(156.0, 156.0))

	make_chip(card, "1P", Vector2(146.0, 68.0), Vector2(96.0, 38.0), C_CYAN, Color("#10162E"), 21)
	make_chip(card, "2P", Vector2(518.0, 68.0), Vector2(96.0, 38.0), C_PINK, Color("#10162E"), 21)

	var vs := make_label(card, "VS", Vector2(322.0, 138.0), Vector2(116.0, 82.0),
		64, C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, C_OUTLINE, 9)
	vs.pivot_offset = Vector2(58.0, 41.0)


func _build_single_stage_chips(card: Control) -> void:
	var ids := StageTreeData.ids()
	for i in ids.size():
		var sid := String(ids[i])
		var cfg := StageTreeData.config(sid)
		var text := "%02d  %s · %s" % [int(cfg["chapter"]), String(cfg["name"]), _stage_state_text(sid)]
		var bg := C_LOCKED_BG
		var fg := C_MUTED
		var border := Color.TRANSPARENT
		if Campaign.is_cleared(sid):
			bg = Color("#1F4D4B")
			fg = C_GREEN
			border = C_GREEN
		elif Campaign.is_unlocked(sid):
			bg = Color("#2B3152")
			fg = C_YELLOW
			border = C_YELLOW
		make_chip(card, text, Vector2(43.0 + i * 230.0, 530.0), Vector2(214.0, 56.0), bg, fg, 19, border, 2)


func _build_dual_feature_chips(card: Control) -> void:
	var texts := ["3 名角色", "3 张地图", "三局两胜"]
	for i in texts.size():
		var bg := Color("#2B3152")
		var fg := C_WHITE
		var border := Color.TRANSPARENT
		if i == 2:
			bg = Color("#4A2238")
			fg = C_PINK
			border = C_PINK
		make_chip(card, texts[i], Vector2(43.0 + i * 230.0, 530.0), Vector2(214.0, 56.0),
			bg, fg, 21, border, 2)


func _stage_state_text(stage_id: String) -> String:
	if Campaign.is_cleared(stage_id):
		return "已通关"
	if Campaign.is_unlocked(stage_id):
		return "可挑战"
	return "未解锁"


# ------------------------------------------------------------------ 交互与动画

func _on_card_hover(index: int, entered: bool) -> void:
	if _navigating:
		return
	if entered:
		_set_focus(index, true)
	elif _focus == index:
		_scale_card(index, 1.0, 0.10)


func _on_card_down(index: int) -> void:
	_scale_card(index, 0.985, 0.06)


func _on_card_up(index: int) -> void:
	_scale_card(index, 1.02 if _focus == index else 1.0, 0.10)


func _set_focus(index: int, animate := true) -> void:
	if index < 0 or index >= _cards.size():
		return
	_focus = index
	_refresh_focus(animate)


func _refresh_focus(animate := true) -> void:
	for i in _cards.size():
		var target := 1.02 if i == _focus else 1.0
		if animate:
			_scale_card(i, target, 0.12)
		else:
			_cards[i].scale = Vector2(target, target)


func _scale_card(index: int, target: float, duration: float) -> void:
	var card := _cards[index]
	var old: Tween = _card_tweens[index]
	if old != null and old.is_valid():
		old.kill()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2(target, target), duration)
	_card_tweens[index] = tw


func _choose(index: int) -> void:
	if _navigating:
		return
	if index == 0:
		navigate_to(STAGE_TREE_SCENE, "select", -8.0)
	else:
		navigate_to(DUAL_SCENE, "fight", -6.0)


func _on_back() -> void:
	navigate_to(MAIN_MENU_SCENE, "select", -10.0)


func _on_extra_key(k: InputEventKey) -> void:
	if _navigating:
		return
	match k.keycode:
		KEY_LEFT, KEY_A:
			_set_focus(0, true)
		KEY_RIGHT, KEY_D:
			_set_focus(1, true)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_choose(_focus)