class_name UiKit
extends RefCounted
## UI 公共资源（字体等）

static var _font: Font = null
static var debug_touch := false


static func font() -> Font:
	if _font == null:
		if ResourceLoader.exists("res://fonts/NotoSansSC-Regular.otf"):
			_font = load("res://fonts/NotoSansSC-Regular.otf")
		else:
			_font = ThemeDB.fallback_font
	return _font
