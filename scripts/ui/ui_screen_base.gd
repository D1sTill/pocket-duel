class_name UiScreenBase
extends Control
## 新界面公共基类：1920×1080 设计稿坐标缩放、公共配色、字体、按钮/面板/贴图与转场。
## 模式选择与关卡树都继承本类，保证两个界面的视觉语言与主界面一致。

const DESIGN_SIZE := Vector2(1920.0, 1080.0)

const C_WHITE := Color("#FFFFFF")
const C_YELLOW := Color("#FFE24A")
const C_NAVY := Color("#1B2036")
const C_DEEP := Color("#10162E")
const C_PANEL := Color("#151B36")
const C_OUTLINE := Color("#0D1226")
const C_CYAN := Color("#63E6E2")
const C_PINK := Color("#FF6B9D")
const C_GREEN := Color("#7BE495")
const C_TEXT_DIM := Color("#CFD8EE")
const C_MUTED := Color("#8E99B8")
const C_LOCKED := Color("#4C5678")
const C_LOCKED_BG := Color("#232A45")

var design_root: Control
var bold_font: FontVariation

var _fade: ColorRect
var _fade_tween: Tween
var _navigating := false


func _setup_base(bg_slot: String, shade_color: Color) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bold_font = FontVariation.new()
	bold_font.base_font = UiKit.font()
	bold_font.variation_embolden = 0.85

	# 全屏背景 + 压暗层（保证卡片和文字始终清晰）
	var bg := TextureRect.new()
	bg.name = "Background"
	bg.texture = UiAssetSlots.texture(bg_slot)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = shade_color
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	design_root = Control.new()
	design_root.name = "DesignRoot"
	design_root.size = DESIGN_SIZE
	design_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	design_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(design_root)

	resized.connect(_layout_screen)
	_layout_screen()

	_fade = ColorRect.new()
	_fade.name = "FadeOverlay"
	_fade.color = Color(0.04, 0.05, 0.09, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)

	if has_node("/root/Sfx"):
		get_node("/root/Sfx").start_bgm()


func _layout_screen() -> void:
	if design_root == null:
		return
	var vp := size
	if vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var s := vp.y / DESIGN_SIZE.y
	design_root.scale = Vector2(s, s)
	design_root.position = Vector2((vp.x - DESIGN_SIZE.x * s) * 0.5, 0.0)


func _fade_in() -> void:
	if _fade == null:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "color:a", 0.0, 0.20)
	await _fade_tween.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func navigate_to(scene_path: String, sfx_name := "fight", volume_db := -6.0) -> void:
	if _navigating:
		return
	_navigating = true
	if sfx_name != "" and has_node("/root/Sfx"):
		get_node("/root/Sfx").play(sfx_name, volume_db)
	if _fade == null:
		get_tree().change_scene_to_file(scene_path)
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.22)
	await tw.finished
	get_tree().change_scene_to_file(scene_path)


# ------------------------------------------------------------------ 统一输入（ESC 返回）

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_ESCAPE or k.physical_keycode == KEY_ESCAPE:
		_on_back()
		get_viewport().set_input_as_handled()
		return
	_on_extra_key(k)


func _on_back() -> void:
	pass


func _on_extra_key(_k: InputEventKey) -> void:
	pass


# ------------------------------------------------------------------ 控件工厂

func make_label(parent: Control, text: String, pos: Vector2, box_size: Vector2, font_size: int,
		color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, outline_color := C_OUTLINE,
		outline_size := 0) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.position = pos
	lb.size = box_size
	lb.horizontal_alignment = align
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.add_theme_font_override("font", bold_font)
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", color)
	if outline_size > 0:
		lb.add_theme_color_override("font_outline_color", outline_color)
		lb.add_theme_constant_override("outline_size", outline_size)
	parent.add_child(lb)
	return lb


func make_panel(parent: Control, pos: Vector2, panel_size: Vector2, bg: Color,
		border_color: Color, border_width := 3, radius := 28, shadow := true, shadow_size := 12) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = panel_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", make_box(bg, border_color, border_width, radius, shadow, shadow_size))
	parent.add_child(p)
	return p


func make_box(bg: Color, border_color: Color, border_width := 0, radius := 16,
		shadow := false, shadow_size := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border_width > 0:
		sb.set_border_width_all(border_width)
		sb.border_color = border_color
	if shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
		sb.shadow_size = shadow_size
		sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


func make_chip(parent: Control, text: String, pos: Vector2, chip_size: Vector2, bg: Color,
		fg: Color, font_size := 20, border_color := Color.TRANSPARENT, border_width := 0) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = chip_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var radius := int(minf(chip_size.y * 0.5, 22.0))
	p.add_theme_stylebox_override("panel", make_box(bg, border_color, border_width, radius, false))
	parent.add_child(p)
	var lb := make_label(p, text, Vector2.ZERO, chip_size, font_size, fg, HORIZONTAL_ALIGNMENT_CENTER)
	lb.name = "Label"
	return p


func make_cover(parent: Control, tex: Texture2D, pos: Vector2, cover_size: Vector2,
		modulate := Color.WHITE) -> TextureRect:
	var clip := Control.new()
	clip.position = pos
	clip.size = cover_size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(clip)

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture = tex
	tr.position = Vector2.ZERO
	tr.size = cover_size
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.modulate = modulate
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(tr)
	return tr


func make_picture(parent: Control, tex: Texture2D, pos: Vector2, pic_size: Vector2,
		modulate := Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = tex
	tr.position = pos
	tr.size = pic_size
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.modulate = modulate
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func make_transparent_button(parent: Control, pos: Vector2, btn_size: Vector2) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = btn_size
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	parent.add_child(b)
	return b


func apply_button_style(b: Button, bg: Color, fg: Color, font_size := 28,
		radius := 20, border_color := C_OUTLINE, border_width := 3) -> void:
	b.add_theme_font_override("font", bold_font)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", Color("#95A0BE"))
	b.add_theme_stylebox_override("normal", make_box(bg, border_color, border_width, radius, true, 5))
	b.add_theme_stylebox_override("hover", make_box(bg.lightened(0.12), border_color, border_width, radius, true, 6))
	b.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.18), border_color, border_width, radius, false))
	b.add_theme_stylebox_override("disabled", make_box(Color("#39415F"), Color("#59648A"), border_width, radius, false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func make_button(parent: Control, text: String, pos: Vector2, btn_size: Vector2, bg: Color,
		fg: Color, font_size := 28, radius := 20, border_color := C_OUTLINE) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = btn_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", bold_font)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", Color("#95A0BE"))
	b.add_theme_stylebox_override("normal", make_box(bg, border_color, 3, radius, true, 5))
	b.add_theme_stylebox_override("hover", make_box(bg.lightened(0.12), border_color, 3, radius, true, 6))
	b.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.18), border_color, 3, radius, false))
	b.add_theme_stylebox_override("disabled", make_box(Color("#39415F"), Color("#59648A"), 3, radius, false))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(b)
	return b


func make_back_button(parent: Control, pos := Vector2(64.0, 48.0)) -> Control:
	# 有替换切图 art/ui/common/btn_back.png 时用切图，否则用统一风格文字按钮
	var tex := UiAssetSlots.texture("common_back")
	if tex != null:
		var b := MenuSpriteButton.new()
		b.name = "BtnBack"
		b.texture_normal = tex
		b.position = pos
		var h := 68.0
		b.size = Vector2(h * tex.get_size().x / maxf(1.0, tex.get_size().y), h)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		b.pressed.connect(_on_back)
		parent.add_child(b)
		b.pivot_offset = b.size * 0.5
		return b
	var btn := make_button(parent, "←  返回", pos, Vector2(196.0, 64.0), Color("#1A2140"), C_WHITE, 27, 24, C_CYAN)
	btn.name = "BtnBack"
	btn.pressed.connect(_on_back)
	return btn