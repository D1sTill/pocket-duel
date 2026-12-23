class_name UiAssetSlots
extends RefCounted
## 新界面（模式选择 / 关卡树）的贴图槽位表。
## 每个槽位按顺序尝试路径：先找美术组的新切图，找不到就回退到已有素材。
## 后期替换美术时，只需按 art/ui/新界面美术替换清单.md 的命名把同名文件放到指定目录，无需改脚本。

const SLOTS := {
	# ---------- 公共 ----------
	"common_bg": ["res://art/ui/common/bg.png", "res://art/ui/main_menu/bg.png"],
	"common_back": ["res://art/ui/common/btn_back.png"],

	# ---------- 模式选择 ----------
	"mode_single_hero": ["res://art/ui/mode_select/hero_single.png", "res://art/ui/main_menu/hero.png"],
	"mode_single_preview": ["res://art/ui/mode_select/single_preview.png", "res://art/stages/roof.png"],
	"mode_dual_preview": ["res://art/ui/mode_select/dual_preview.png", "res://art/stages/club.png"],
	"mode_dual_avatar_p1": ["res://art/ui/mode_select/dual_p1.png", "res://art/chars/p1/portrait.png"],
	"mode_dual_avatar_p2": ["res://art/ui/mode_select/dual_p2.png", "res://art/chars/p2/portrait.png"],
	"mode_card_single_bg": ["res://art/ui/mode_select/card_single_bg.png"],
	"mode_card_dual_bg": ["res://art/ui/mode_select/card_dual_bg.png"],

	# ---------- 关卡树 ----------
	"stage_tree_bg": ["res://art/ui/stage_tree/bg.png", "res://art/ui/main_menu/bg.png"],
	"stage_roof_thumb": ["res://art/ui/stage_tree/stage_roof.png", "res://art/stages/roof.png"],
	"stage_club_thumb": ["res://art/ui/stage_tree/stage_club.png", "res://art/stages/club.png"],
	"stage_bamboo_thumb": ["res://art/ui/stage_tree/stage_bamboo.png", "res://art/stages/bamboo.png"],
}

const OPTIONAL := ["common_back", "mode_card_single_bg", "mode_card_dual_bg"]

static var _cache := {}


static func texture(slot: String) -> Texture2D:
	if _cache.has(slot):
		return _cache[slot] as Texture2D
	var candidates: Array = SLOTS.get(slot, [])
	for path in candidates:
		var p := String(path)
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is Texture2D:
				_cache[slot] = res
				return res as Texture2D
	if not OPTIONAL.has(slot):
		push_warning("[UiAssetSlots] 贴图槽位没有可用素材：%s" % slot)
	_cache[slot] = null
	return null