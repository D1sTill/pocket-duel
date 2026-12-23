extends Control
## 游戏主界面（1920×1080 设计稿，运行时等比缩放进 1280×720 安全框）。
## 背景与切图素材来自 art/ui/main_menu/；按钮交互由 MenuSpriteButton 统一处理。
## 点击「开始游戏」进入模式选择界面；其余入口先给出占位弹窗，后续可替换为真实功能。

const UI_DIR := "res://art/ui/main_menu/"
const MODE_SELECT_SCENE := "res://scenes/mode_select.tscn"
const DESIGN_SIZE := Vector2(1920.0, 1080.0)
const SETTINGS_PATH := "user://main_menu.cfg"

# 玩家展示数据（后续可改为读存档 / 接口）
const PLAYER_NAME := "一粒豌豆糕"
const PLAYER_LEVEL := 0
const PLAYER_EXP_TEXT := "0/100"
const PLAYER_EXP_RATIO := 0.52  # 按示例图视觉比例绘制的进度条
const ENERGY_TEXT := "120/120"
const COIN_TEXT := "88000"

const C_WHITE := Color("#FFFFFF")
const C_YELLOW := Color("#FFE24A")
const C_NAVY := Color("#1B2036")
const C_OUTLINE := Color("#1C2238")
const C_CYAN := Color("#63E6E2")
const C_TEXT_DIM := Color("#DCE4F5")

var _design_root: Control
var _bold_font: FontVariation
var _fade: ColorRect
var _starting := false

var _modal_layer: Control
var _modal_panel: Panel
var _modal_title: Label
var _modal_body: Label
var _modal_toggle_btn: Button
var _modal_close_btn: Button
var _modal_tween: Tween
var _muted := false

# 调试截图：PD_MENU_SHOT=绝对路径；PD_MENU_DEMO=settings|task|start 可触发对应入口后截图
var _shot_path := OS.get_environment("PD_MENU_SHOT")
var _shot_demo := OS.get_environment("PD_MENU_DEMO")
var _shot_frames := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bold_font = FontVariation.new()
	_bold_font.base_font = UiKit.font()
	_bold_font.variation_embolden = 0.85

	_build_background()
	_build_design_root()
	_build_hero()
	_build_profile()
	_build_currency()
	_build_side_buttons()
	_build_promo()
	_build_right_buttons()
	_build_modal()
	_build_fade()

	resized.connect(_layout)
	_layout()
	_load_settings()

	if not _shot_path.is_empty():
		if _shot_demo == "settings":
			_open_settings()
		elif _shot_demo == "task":
			_open_task()
		elif _shot_demo == "start":
			get_tree().create_timer(0.1).timeout.connect(_on_action.bind("start"))

	if has_node("/root/Sfx"):
		get_node("/root/Sfx").start_bgm()


func _process(_delta: float) -> void:
	if _shot_path.is_empty():
		return
	_shot_frames += 1
	var quit_frame := 70 if _shot_demo == "start" else 24
	if _shot_frames == quit_frame:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("[menu] saved screenshot ", _shot_path)
		get_tree().quit()


# ------------------------------------------------------------------ 构建

func _build_background() -> void:
	var bg := TextureRect.new()
	bg.name = "Background"
	bg.texture = _tex("bg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)


func _build_design_root() -> void:
	_design_root = Control.new()
	_design_root.name = "DesignRoot"
	_design_root.size = DESIGN_SIZE
	_design_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_design_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_design_root)


func _layout() -> void:
	if _design_root == null:
		return
	var vp := size
	if vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := vp.y / DESIGN_SIZE.y
	_design_root.scale = Vector2(s, s)
	_design_root.position = Vector2((vp.x - DESIGN_SIZE.x * s) * 0.5, 0.0)


func _build_hero() -> void:
	_add_picture(_design_root, "hero", Vector2(538.0, 181.0))


func _build_profile() -> void:
	_add_picture(_design_root, "avatar_frame", Vector2(92.0, 44.0))
	_add_picture(_design_root, "avatar", Vector2(100.0, 68.0))

	var name_label := _add_label(_design_root, PLAYER_NAME, Vector2(236.0, 72.0), Vector2(200.0, 42.0),
		30, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, Color("#4C58B8"), 3)
	name_label.name = "PlayerName"

	var lv_label := _add_label(_design_root, "LV.%d" % PLAYER_LEVEL, Vector2(228.0, 164.0), Vector2(92.0, 32.0),
		25, C_YELLOW, HORIZONTAL_ALIGNMENT_LEFT, C_OUTLINE, 4)
	lv_label.name = "PlayerLevel"

	var exp_text := _add_label(_design_root, PLAYER_EXP_TEXT, Vector2(390.0, 138.0), Vector2(108.0, 30.0),
		20, C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, C_OUTLINE, 3)
	exp_text.name = "ExpText"

	var bar := Control.new()
	bar.name = "ExpBar"
	bar.position = Vector2(295.0, 173.0)
	bar.size = Vector2(206.0, 14.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void: _draw_slant_bar(bar, PLAYER_EXP_RATIO))
	_design_root.add_child(bar)


func _draw_slant_bar(bar: Control, ratio: float) -> void:
	var w: float = bar.size.x
	var h: float = bar.size.y
	var slant: float = 5.0
	var back := PackedVector2Array([
		Vector2(slant, 0.0), Vector2(w, 0.0), Vector2(w - slant, h), Vector2(0.0, h)
	])
	bar.draw_colored_polygon(back, Color("#BFC4DA"))
	var fill_w: float = maxf(slant + 2.0, slant + (w - slant) * clampf(ratio, 0.0, 1.0))
	var fill := PackedVector2Array([
		Vector2(slant, 0.0), Vector2(fill_w, 0.0), Vector2(maxf(0.0, fill_w - slant), h), Vector2(0.0, h)
	])
	bar.draw_colored_polygon(fill, C_YELLOW)


func _build_currency() -> void:
	_add_picture(_design_root, "bar_energy", Vector2(1039.0, 59.0))
	_add_label(_design_root, ENERGY_TEXT, Vector2(1088.0, 62.0), Vector2(116.0, 46.0),
		28, C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, C_OUTLINE, 3).name = "EnergyText"
	_add_icon_button("btn_add", Vector2(1208.0, 74.0), "shop", "BtnAddEnergy")

	_add_picture(_design_root, "bar_coin", Vector2(1280.0, 66.0))
	_add_label(_design_root, COIN_TEXT, Vector2(1344.0, 64.0), Vector2(90.0, 46.0),
		28, C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, C_OUTLINE, 3).name = "CoinText"
	_add_icon_button("btn_add", Vector2(1438.0, 74.0), "shop", "BtnAddCoin")


func _build_side_buttons() -> void:
	_add_side_entry("btn_settings", Vector2(109.0, 460.0), "设置", "settings", "BtnSettings")
	_add_side_entry("btn_rank", Vector2(109.0, 585.0), "榜单", "rank", "BtnRank")
	_add_side_entry("btn_signin", Vector2(109.0, 724.0), "签到", "signin", "BtnSignin")


func _add_side_entry(tex_name: String, pos: Vector2, label_text: String, action: String, node_name: String) -> void:
	_add_icon_button(tex_name, pos, action, node_name)
	_add_label(_design_root, label_text, Vector2(pos.x - 14.0, pos.y + 72.0), Vector2(114.0, 36.0),
		24, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, C_OUTLINE, 6).name = node_name + "Label"


func _build_promo() -> void:
	_add_button("promo_event", Vector2(1365.0, 212.0), "event", "BtnEvent", 1.02, 0.97)


func _build_right_buttons() -> void:
	_add_icon_button("btn_task", Vector2(1302.0, 548.0), "task", "BtnTask", 1.045, 0.94)
	_add_icon_button("btn_shop", Vector2(1484.0, 549.0), "shop", "BtnShop", 1.045, 0.94)
	_add_icon_button("btn_codex", Vector2(1679.0, 549.0), "codex", "BtnCodex", 1.045, 0.94)
	_add_button("btn_start", Vector2(1235.0, 734.0), "start", "BtnStart", 1.02, 0.955)


# ------------------------------------------------------------------ 弹窗与转场

func _build_modal() -> void:
	_modal_layer = Control.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.size = DESIGN_SIZE
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_layer.visible = false
	_design_root.add_child(_modal_layer)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.size = DESIGN_SIZE
	dim.color = Color(0.04, 0.05, 0.10, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(dim)

	_modal_panel = Panel.new()
	_modal_panel.name = "Panel"
	_modal_panel.position = Vector2(580.0, 310.0)
	_modal_panel.size = Vector2(760.0, 460.0)
	_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_NAVY
	sb.border_color = C_CYAN
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(26)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0.0, 8.0)
	_modal_panel.add_theme_stylebox_override("panel", sb)
	_modal_layer.add_child(_modal_panel)

	_modal_title = _add_label(_modal_panel, "", Vector2(40.0, 34.0), Vector2(680.0, 62.0),
		38, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, C_OUTLINE, 3)
	_modal_title.name = "Title"

	var accent := ColorRect.new()
	accent.name = "Accent"
	accent.position = Vector2(340.0, 102.0)
	accent.size = Vector2(80.0, 6.0)
	accent.color = C_CYAN
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_panel.add_child(accent)

	_modal_body = _add_label(_modal_panel, "", Vector2(60.0, 138.0), Vector2(640.0, 176.0),
		26, C_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, C_OUTLINE, 2)
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.name = "Body"

	_modal_toggle_btn = _make_text_button("音效：开", false)
	_modal_toggle_btn.name = "BtnToggleSound"
	_modal_toggle_btn.pressed.connect(_toggle_mute)
	_modal_panel.add_child(_modal_toggle_btn)

	_modal_close_btn = _make_text_button("关闭", true)
	_modal_close_btn.name = "BtnCloseModal"
	_modal_close_btn.pressed.connect(_close_modal)
	_modal_panel.add_child(_modal_close_btn)


func _build_fade() -> void:
	_fade = ColorRect.new()
	_fade.name = "FadeOverlay"
	_fade.color = Color(0.04, 0.05, 0.09, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func _show_modal(title: String, body: String, with_toggle := false) -> void:
	_modal_title.text = title
	_modal_body.text = body
	_modal_toggle_btn.visible = with_toggle
	if with_toggle:
		_modal_toggle_btn.position = Vector2(120.0, 350.0)
		_modal_toggle_btn.size = Vector2(250.0, 66.0)
		_modal_close_btn.position = Vector2(390.0, 350.0)
		_modal_close_btn.size = Vector2(250.0, 66.0)
		_update_toggle_text()
	else:
		_modal_close_btn.position = Vector2(255.0, 350.0)
		_modal_close_btn.size = Vector2(250.0, 66.0)

	if _modal_tween != null and _modal_tween.is_valid():
		_modal_tween.kill()
	_modal_layer.visible = true
	_modal_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_modal_panel.pivot_offset = _modal_panel.size * 0.5
	_modal_panel.scale = Vector2(0.94, 0.94)
	_modal_tween = create_tween().set_parallel(true)
	_modal_tween.tween_property(_modal_layer, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.14)
	_modal_tween.tween_property(_modal_panel, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_modal() -> void:
	if not _modal_layer.visible:
		return
	if _modal_tween != null and _modal_tween.is_valid():
		_modal_tween.kill()
	_modal_tween = create_tween()
	_modal_tween.tween_property(_modal_layer, "modulate:a", 0.0, 0.12)
	_modal_tween.tween_callback(func() -> void: _modal_layer.visible = false)


func _open_settings() -> void:
	_show_modal("设置", "音效与背景音乐", true)


func _open_task() -> void:
	_show_modal("任务", "每日任务与成长任务将在后续版本开放。", false)


func _toggle_mute() -> void:
	_muted = not _muted
	_apply_mute()
	_update_toggle_text()
	_save_settings()


func _apply_mute() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx >= 0:
		AudioServer.set_bus_mute(idx, _muted)


func _update_toggle_text() -> void:
	_modal_toggle_btn.text = "音效：关" if _muted else "音效：开"


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_muted = bool(cfg.get_value("audio", "muted", false))
	_apply_mute()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", _muted)
	cfg.save(SETTINGS_PATH)


# ------------------------------------------------------------------ 交互

func _on_action(action: String) -> void:
	match action:
		"start":
			_start_game()
		"settings":
			_open_settings()
		"rank":
			_show_modal("榜单", "赛季排行与好友战绩将在后续版本开放。")
		"signin":
			_show_modal("签到", "每日签到与连续签到奖励将在后续版本开放。")
		"task":
			_open_task()
		"shop":
			_show_modal("商城", "金币与体力购买入口将在后续版本开放。")
		"codex":
			_show_modal("图鉴", "角色、招式与场景图鉴将在后续版本开放。")
		"event":
			_show_modal("活动页面", "限时活动与新手福利将在后续版本开放。")


func _start_game() -> void:
	if _starting:
		return
	_starting = true
	if has_node("/root/Sfx"):
		get_node("/root/Sfx").play("fight", -6.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	await tw.finished
	get_tree().change_scene_to_file(MODE_SELECT_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE and _modal_layer.visible:
			_close_modal()
			get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ 节点工具

func _tex(tex_name: String) -> Texture2D:
	var path := UI_DIR + tex_name + ".png"
	if not ResourceLoader.exists(path):
		push_warning("[main_menu] 缺少贴图：" + path)
		return null
	var res: Resource = load(path)
	return res as Texture2D


func _add_picture(parent: Control, tex_name: String, pos: Vector2, size_override = null) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _tex(tex_name)
	tr.position = pos
	if size_override is Vector2:
		tr.size = size_override
	elif tr.texture != null:
		tr.size = tr.texture.get_size()
	else:
		tr.size = Vector2.ZERO
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func _add_button(tex_name: String, pos: Vector2, action: String, node_name: String,
		hover_scale := 1.035, press_scale := 0.94) -> MenuSpriteButton:
	var b := MenuSpriteButton.new()
	b.name = node_name
	b.texture_normal = _tex(tex_name)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.position = pos
	b.size = b.texture_normal.get_size() if b.texture_normal != null else Vector2(86.0, 86.0)
	b.hover_scale = hover_scale
	b.press_scale = press_scale
	b.pressed.connect(_on_action.bind(action))
	_design_root.add_child(b)
	return b


func _add_icon_button(tex_name: String, pos: Vector2, action: String, node_name: String,
		hover_scale := 1.06, press_scale := 0.93) -> MenuSpriteButton:
	return _add_button(tex_name, pos, action, node_name, hover_scale, press_scale)


func _add_label(parent: Control, text: String, pos: Vector2, box_size: Vector2, font_size: int,
		color: Color, align: HorizontalAlignment, outline_color: Color, outline_size: int) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.position = pos
	lb.size = box_size
	lb.horizontal_alignment = align
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.add_theme_font_override("font", _bold_font)
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", color)
	lb.add_theme_color_override("font_outline_color", outline_color)
	lb.add_theme_constant_override("outline_size", outline_size)
	parent.add_child(lb)
	return lb


func _make_text_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _bold_font)
	b.add_theme_font_size_override("font_size", 26)
	var font_color := Color("#132238") if primary else C_WHITE
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_hover_color", font_color)
	b.add_theme_color_override("font_pressed_color", font_color)

	var normal := _make_button_box(Color("#3FCBD0") if primary else Color("#353D5C"))
	var hover := _make_button_box(Color("#57E1E6") if primary else Color("#454E74"))
	var pressed_sb := _make_button_box(Color("#2CAEB4") if primary else Color("#2A3150"))
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed_sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


func _make_button_box(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb
