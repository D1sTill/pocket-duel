class_name MenuSpriteButton
extends TextureButton
## 主界面切图按钮：悬停放大、按下回弹、点击音效。
## 所有尺寸与位置由父级菜单按 1920×1080 设计稿坐标摆放。

@export var hover_scale := 1.035
@export var press_scale := 0.94
@export var hover_time := 0.10
@export var press_time := 0.06
@export var click_sfx := "select"

var _tween: Tween
var _hovered := false


func _ready() -> void:
	ignore_texture_size = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	pivot_offset = size * 0.5
	mouse_entered.connect(_on_hover_changed.bind(true))
	mouse_exited.connect(_on_hover_changed.bind(false))
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	pressed.connect(_on_pressed)


func _on_hover_changed(on: bool) -> void:
	_hovered = on
	if disabled:
		return
	_scale_to(hover_scale if on else 1.0, hover_time)


func _on_button_down() -> void:
	_scale_to(press_scale, press_time)


func _on_button_up() -> void:
	if disabled:
		return
	_scale_to(hover_scale if _hovered else 1.0, hover_time)


func _on_pressed() -> void:
	if click_sfx != "" and has_node("/root/Sfx"):
		get_node("/root/Sfx").play(click_sfx, -10.0)


func _scale_to(target: float, duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2(target, target), duration)