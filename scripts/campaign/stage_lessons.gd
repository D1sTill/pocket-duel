class_name StageLessons
## 单人闯关（新手教学）关卡配置：3 关，一关一张地图，一关一位守关 Boss。
##
## 每节课都在教连招表里的一招 / 一个机制：
##   - 开课时屏幕中间弹出胶囊（tokens 就是胶囊上显示的搓招按键），点击后缩到屏幕上方；
##   - 敌人 NPC 在屏幕右侧生成（enemy.name / hp / ai），按 goal 判定是否掌握；
##   - 完成全部教学后进 Boss 战（kind = "boss"，goal.type = "defeat"），击败 Boss 即通关。
##
## tokens 写法：A / B / C / D = 掌机按键（A 轻拳 B 重踢 C 必杀 D 防御）；↓ ↑ ← → = 方向；
##             其他文字会画成文字胶囊（如 "↓+A"）。
## goal.type：
##   hit     —— 用 name 指定的招式命中（min_combo 需要连击数，count 次数默认 1）
##   block   —— 挡住敌人 count 次攻击（crouch = true 要求下蹲防御）
##   counter —— 在敌人出招前摇里抢先命中 count 次
##   defeat  —— 击败 Boss（敌人血量归零）
## enemy.ai：dummy 站着挨打 / guard_stand 站立防御 / guard_crouch 下蹲防御 /
##           puncher 走近后定时重踢 / telegraph 走近后蓄力下段重踢（可抢 COUNTER）/ boss 正常人机 AI

const STAGES := {
	"roof": {
		"name": "新兵试炼",
		"subtitle": "夜色天台 · 拳脚入门",
		"player_char": "p1",
		"lessons": [
			{
				"id": "r_light3",
				"title": "三连轻拳",
				"tokens": ["A", "A", "A"],
				"joiner": "›",
				"desc": "轻拳命中后可以取消接下一拳，连按三次 A 打出三段连击。",
				"goal_text": "用三连轻拳的第三下「连踢」命中对手",
				"goal": {"type": "hit", "name": "连踢", "min_combo": 3},
				"gap": 140.0,
				"enemy": {"name": "训练木人", "char": "p2", "hp": 80.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "r_heavy",
				"title": "重踢击飞",
				"tokens": ["B"],
				"desc": "按 B 重踢：出手比轻拳慢，但伤害更高，还能把对手踢飞。",
				"goal_text": "用「重踢」命中对手",
				"goal": {"type": "hit", "name": "重踢"},
				"gap": 140.0,
				"enemy": {"name": "训练木人", "char": "p2", "hp": 80.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "r_sweep",
				"title": "扫堂腿 · 下段破防",
				"tokens": ["↓", "A"],
				"desc": "按住 ↓ 再按 A 使扫堂腿。它是下段攻击，能打穿站立防御。",
				"goal_text": "用「扫堂腿」打中正在站立防御的对手",
				"goal": {"type": "hit", "name": "扫堂腿"},
				"gap": 140.0,
				"enemy": {"name": "防御木人", "char": "p2", "hp": 80.0, "tint": Color(0.82, 0.86, 0.92),
					"accent": Color("9fb4d8"), "ai": "guard_stand"},
			},
			{
				"id": "r_upper",
				"title": "升龙拳 · 搓招",
				"tokens": ["↓", "→", "A"],
				"desc": "按住 ↓ 再推 →（前），然后按 A。升龙拳带身位上挑，能把对手击飞。",
				"goal_text": "搓出「升龙拳」命中对手",
				"goal": {"type": "hit", "name": "升龙拳"},
				"gap": 140.0,
				"enemy": {"name": "训练木人", "char": "p2", "hp": 80.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "r_boss",
				"kind": "boss",
				"title": "守关 Boss · 铁桩",
				"tokens": ["A 轻拳", "B 重踢", "↓+A 扫堂腿", "C 必杀"],
				"joiner": "·",
				"desc": "天台守擂的 Boss「铁桩」登场！用刚才学会的招式击败他，就能通关并解锁下一关。",
				"goal_text": "击败 Boss「铁桩」",
				"goal": {"type": "defeat"},
				"gap": 230.0,
				"enemy": {"name": "铁桩", "tag": "天台守擂", "char": "p2", "hp": 90.0, "tint": Color(0.85, 0.88, 0.93),
					"accent": Color("c7cdd6"), "ai": "boss", "boss_cycle": [1.4, 1.3]},
			},
		],
	},
	"club": {
		"name": "连段与防御",
		"subtitle": "地下拳馆 · 连招进阶",
		"player_char": "p1",
		"lessons": [
			{
				"id": "c_cancel",
				"title": "轻拳 → 重踢 · 取消派生",
				"tokens": ["A", "B"],
				"joiner": "›",
				"desc": "轻拳命中后立刻按 B，取消收招直接接重踢，形成两连击。",
				"goal_text": "用轻拳接重踢打出 2 连击",
				"goal": {"type": "hit", "name": "重踢", "min_combo": 2},
				"gap": 140.0,
				"enemy": {"name": "拳馆陪练", "char": "p3", "hp": 80.0, "tint": Color(0.84, 0.80, 0.74),
					"accent": Color("e08a5a"), "ai": "dummy"},
			},
			{
				"id": "c_guard",
				"title": "下蹲防御",
				"tokens": ["↓", "D"],
				"desc": "按住 ↓ + D 进入下蹲防御，可以挡住中段与下段攻击，但挡不住上段。",
				"goal_text": "用下蹲防御挡住陪练的 2 次重踢",
				"goal": {"type": "block", "crouch": true, "count": 2},
				"gap": 110.0,
				"enemy": {"name": "拳馆陪练", "char": "p3", "hp": 80.0, "tint": Color(0.84, 0.80, 0.74),
					"accent": Color("e08a5a"), "ai": "puncher", "interval": 1.1},
			},
			{
				"id": "c_lowheavy",
				"title": "下段重踢",
				"tokens": ["↓", "B"],
				"desc": "按住 ↓ 再按 B：下段重踢起手较慢，但伤害更高，同样能破站立防御。",
				"goal_text": "用「下段重踢」打中正在站立防御的对手",
				"goal": {"type": "hit", "name": "下段重踢"},
				"gap": 140.0,
				"enemy": {"name": "防御木人", "char": "p2", "hp": 80.0, "tint": Color(0.82, 0.86, 0.92),
					"accent": Color("9fb4d8"), "ai": "guard_stand"},
			},
			{
				"id": "c_spin",
				"title": "旋风腿 · 搓招",
				"tokens": ["↓", "→", "B"],
				"desc": "按住 ↓ 再推 →（前），然后按 B。旋风腿一边突进一边打三轮。",
				"goal_text": "搓出「旋风腿」命中对手",
				"goal": {"type": "hit", "name": "旋风腿"},
				"gap": 140.0,
				"enemy": {"name": "训练木人", "char": "p2", "hp": 90.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "c_qwave",
				"title": "气弹 · 反向搓招",
				"tokens": ["←", "↓", "→", "A"],
				"desc": "招式朝最后推的方向打出：先推 ← 转身，再搓 ↓ → A（即连招表的 ↓+后+A），气弹就会朝对手飞出。",
				"goal_text": "用「气弹」命中对手（消耗 30 能量）",
				"goal": {"type": "hit", "name": "气弹"},
				"gap": 240.0,
				"energy": "full",
				"enemy": {"name": "训练木人", "char": "p2", "hp": 80.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "c_special",
				"title": "必杀 · 能量全满",
				"tokens": ["C"],
				"desc": "能量槽满时按 C 释放必杀技，命中造成高额伤害并击飞对手。",
				"goal_text": "用「必杀」命中对手",
				"goal": {"type": "hit", "name": "必杀"},
				"gap": 240.0,
				"energy": "full",
				"enemy": {"name": "训练木人", "char": "p2", "hp": 90.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "c_boss",
				"kind": "boss",
				"title": "守关 Boss · 黑曜",
				"tokens": ["A 连拳", "A→B 取消", "↓+A 扫堂腿", "C 必杀"],
				"joiner": "·",
				"desc": "地下拳馆的擂主「黑曜」！用连段、破防与必杀击败他。",
				"goal_text": "击败 Boss「黑曜」",
				"goal": {"type": "defeat"},
				"gap": 230.0,
				"enemy": {"name": "黑曜", "tag": "拳馆擂主", "char": "p3", "hp": 110.0, "tint": Color(0.62, 0.55, 0.85),
					"accent": Color("9b6be0"), "ai": "boss", "boss_cycle": [1.9, 1.0]},
			},
		],
	},
	"bamboo": {
		"name": "实战进阶",
		"subtitle": "晨雾竹林 · 空中与进阶",
		"player_char": "p1",
		"lessons": [
			{
				"id": "b_air",
				"title": "空中飞踢 · 破下蹲防御",
				"tokens": ["↑", "A"],
				"desc": "按 W / ↑（摇杆向上）起跳，在空中按 A 使出飞踢。上段能打穿下蹲防御。",
				"goal_text": "用「空中飞踢」打中正在下蹲防御的对手",
				"goal": {"type": "hit", "name": "空中飞踢"},
				"gap": 150.0,
				"enemy": {"name": "蹲防木人", "char": "p2", "hp": 80.0, "tint": Color(0.82, 0.86, 0.92),
					"accent": Color("9fb4d8"), "ai": "guard_crouch"},
			},
			{
				"id": "b_airheavy",
				"title": "空中重踢",
				"tokens": ["↑", "B"],
				"desc": "起跳后按 B 使出空中重踢：上段、伤害更高，还能击飞对手。",
				"goal_text": "用「空中重踢」命中对手",
				"goal": {"type": "hit", "name": "空中重踢"},
				"gap": 150.0,
				"enemy": {"name": "训练木人", "char": "p2", "hp": 80.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "b_dashkick",
				"title": "突进踢 · 反向搓招",
				"tokens": ["←", "↓", "→", "B"],
				"desc": "突进踢会朝最后推的方向冲：先推 ← 转身，再搓 ↓ → B（即连招表的 ↓+后+B），就会朝对手突进。",
				"goal_text": "搓出「突进踢」命中对手",
				"goal": {"type": "hit", "name": "突进踢"},
				"gap": 100.0,
				"enemy": {"name": "训练木人", "char": "p2", "hp": 80.0, "tint": Color(0.95, 0.86, 0.72),
					"accent": Color("e0b070"), "ai": "dummy"},
			},
			{
				"id": "b_counter",
				"title": "COUNTER · 抢招",
				"tokens": ["A"],
				"desc": "对手出招前摇时抢先打中他，就会触发 COUNTER（伤害 ×1.25）。看到他蓄力就按 A！",
				"goal_text": "在对手出招前摇里抢先命中 1 次",
				"goal": {"type": "counter", "count": 1},
				"gap": 86.0,
				"slow_windup": true,
				"enemy": {"name": "竹林武僧", "char": "p3", "hp": 80.0, "tint": Color(0.76, 0.84, 0.74),
					"accent": Color("8fd0a8"), "ai": "telegraph", "interval": 1.6},
			},
			{
				"id": "b_boss",
				"kind": "boss",
				"title": "守关 Boss · 青岚",
				"tokens": ["A 连拳", "B 重踢", "↑A 飞踢", "C 必杀"],
				"joiner": "·",
				"desc": "竹林隐士「青岚」是最后一位守关 Boss。击败他，单人闯关全部通关！",
				"goal_text": "击败 Boss「青岚」",
				"goal": {"type": "defeat"},
				"gap": 230.0,
				"enemy": {"name": "青岚", "tag": "竹林隐士", "char": "p2", "hp": 130.0, "tint": Color(0.58, 0.92, 0.80),
					"accent": Color("57c7a0"), "ai": "boss", "boss_cycle": [2.6, 0.6]},
			},
		],
	},
}


static func stage_ids() -> Array:
	return STAGES.keys()


static func get_stage(stage_id: String) -> Dictionary:
	return STAGES.get(stage_id, {})


static func lessons_of(stage_id: String) -> Array:
	return get_stage(stage_id).get("lessons", [])


static func lesson_count(stage_id: String) -> int:
	return lessons_of(stage_id).size()


## 关卡描述（关卡树右侧详情「关卡目标」用）
static func objective_of(stage_id: String) -> String:
	var st := get_stage(stage_id)
	if st.is_empty():
		return ""
	var n := lessons_of(stage_id).size()
	var boss_name := ""
	var arr := lessons_of(stage_id)
	if n > 0:
		boss_name = String(arr[n - 1].get("enemy", {}).get("name", ""))
	return "新手教学共 %d 节：从基础拳脚、搓招和防御一路练到 Boss 战；击败守关 Boss「%s」即可通关。" % [n, boss_name]