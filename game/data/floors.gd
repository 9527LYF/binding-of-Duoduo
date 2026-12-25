class_name Floors
## P3-A 章节/楼层冻结数据表：3 章 × 2 层 = 6 层。
## 说明：GDScript 的 const 不能调用 Array.size()，因此 MAX_FLOOR 与 FLOORS 同表维护，
## 配置守卫/单测会校验两者一致；Config.MAX_FLOOR 直接引用 Floors.MAX_FLOOR。
## 1-1/2-1/3-1 为三章守卫 Boss；1-2/2-2/3-2 为 3 个独立章节 Boss（每层不同）。

const MAX_FLOOR := 6

const FLOORS := [
	{
		"floorIndex": 1, "chapter": 1, "chapterName": "泥沼", "chapterTitle": "第一章 · 泥沼地窖",
		"floorInChapter": 1, "code": "1-1", "theme": 1, "themeName": "泥巴地窖",
		"boss": "boss", "bossEncounter": "mud_guardian", "bossForm": "guardian", "bossName": "泥沼巨像·守卫",
		"roomCountTarget": 13, "branchExtraChance": 0.4, "branchExtraRooms": 2,
	},
	{
		"floorIndex": 2, "chapter": 1, "chapterName": "泥沼", "chapterTitle": "第一章 · 泥沼地窖",
		"floorInChapter": 2, "code": "1-2", "theme": 1, "themeName": "泥巴地窖",
		"boss": "boss4", "bossEncounter": "mud_toad", "bossForm": "apex", "bossName": "腐沼巨蟾",
		"roomCountTarget": 14, "branchExtraChance": 0.4, "branchExtraRooms": 2,
	},
	{
		"floorIndex": 3, "chapter": 2, "chapterName": "霜铃", "chapterTitle": "第二章 · 霜铃回廊",
		"floorInChapter": 1, "code": "2-1", "theme": 2, "themeName": "冰霜地窖",
		"boss": "boss2", "bossEncounter": "frost_guardian", "bossForm": "guardian", "bossName": "霜铃守卫·守卫",
		"roomCountTarget": 14, "branchExtraChance": 0.4, "branchExtraRooms": 2,
	},
	{
		"floorIndex": 4, "chapter": 2, "chapterName": "霜铃", "chapterTitle": "第二章 · 霜铃回廊",
		"floorInChapter": 2, "code": "2-2", "theme": 2, "themeName": "冰霜地窖",
		"boss": "boss5", "bossEncounter": "frost_owl", "bossForm": "apex", "bossName": "霜羽雪鸮",
		"roomCountTarget": 15, "branchExtraChance": 0.4, "branchExtraRooms": 2,
	},
	{
		"floorIndex": 5, "chapter": 3, "chapterName": "熔核", "chapterTitle": "第三章 · 熔核深渊",
		"floorInChapter": 1, "code": "3-1", "theme": 3, "themeName": "熔岩魔窟",
		"boss": "boss3", "bossEncounter": "magma_guardian", "bossForm": "guardian", "bossName": "熔核暴君·守卫",
		"roomCountTarget": 15, "branchExtraChance": 0.4, "branchExtraRooms": 2,
	},
	{
		"floorIndex": 6, "chapter": 3, "chapterName": "熔核", "chapterTitle": "第三章 · 熔核深渊",
		"floorInChapter": 2, "code": "3-2", "theme": 3, "themeName": "熔岩魔窟",
		"boss": "boss6", "bossEncounter": "magma_beast", "bossForm": "apex", "bossName": "熔心炎兽",
		"roomCountTarget": 16, "branchExtraChance": 0.4, "branchExtraRooms": 2,
	},
]

static func def(floor_index: int) -> Dictionary:
	# 深层模式（floor>6）循环复用 1-1..3-2 的章节/主题/Boss 数据，层数本身由 GameState.floor 记录。
	var idx := int(posmod(floor_index - 1, MAX_FLOOR))
	return FLOORS[idx]

static func chapter_for(floor_index: int) -> int:
	return int(def(floor_index).get("chapter", 1))

static func chapter_title(floor_index: int) -> String:
	return String(def(floor_index).get("chapterTitle", ""))

static func theme_for(floor_index: int) -> int:
	return int(def(floor_index).get("theme", 1))

static func code_for(floor_index: int) -> String:
	if floor_index > MAX_FLOOR:
		return "深%d" % int(floor_index)
	return String(def(floor_index).get("code", ""))

static func boss_for(floor_index: int) -> String:
	return String(def(floor_index).get("boss", "boss"))

static func encounter_for(floor_index: int) -> String:
	return String(def(floor_index).get("bossEncounter", ""))

static func is_chapter_start(floor_index: int) -> bool:
	if floor_index > MAX_FLOOR:
		return false
	return int(def(floor_index).get("floorInChapter", 1)) == 1

static func all_codes() -> Array:
	var out: Array = []
	for row in FLOORS:
		out.append(String(row["code"]))
	return out
