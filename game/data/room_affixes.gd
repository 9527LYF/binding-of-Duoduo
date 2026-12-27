class_name RoomAffixes
## 深潜协议 · 房间词缀：生成期写入 room["affix"]，进房期生效。

const DEFS := [
	{"key": "haste", "cn": "疾行", "desc": "敌人移速 +35%", "weight": 1.0, "min_floor": 1},
	{"key": "bulwark", "cn": "坚壁", "desc": "敌人前 2 次受击减伤 50%", "weight": 1.0, "min_floor": 1},
	{"key": "rich", "cn": "富矿", "desc": "掉落概率翻倍", "weight": 0.9, "min_floor": 1},
	{"key": "swarm", "cn": "蜂拥", "desc": "敌人数量 +2", "weight": 0.9, "min_floor": 1},
	{"key": "volatile", "cn": "易怒", "desc": "敌人残血时移速 +45%", "weight": 0.9, "min_floor": 2},
	{"key": "pitch", "cn": "晦暗", "desc": "视野收缩，小心暗处", "weight": 0.8, "min_floor": 2},
	{"key": "fierce", "cn": "凶暴", "desc": "敌人伤害 +半格", "weight": 0.8, "min_floor": 2},
]

const CHANCE := 0.65

static func def(key: String) -> Dictionary:
	for d in DEFS:
		if String(d["key"]) == key:
			return d
	return {}

static func roll(floor_n: int) -> String:
	if not Rng.chance("generation", CHANCE):
		return ""
	var pool: Array = []
	var total := 0.0
	for d in DEFS:
		if int(d["min_floor"]) > floor_n:
			continue
		pool.append(d)
		total += float(d["weight"])
	if pool.is_empty():
		return ""
	var r := Rng.rand("generation") * total
	var acc := 0.0
	for d in pool:
		acc += float(d["weight"])
		if r <= acc:
			return String(d["key"])
	return String(pool[pool.size() - 1]["key"])

static func apply_spawn(room: Dictionary, e: Dictionary) -> void:
	match String(room.get("affix", "")):
		"haste":
			e["speed"] = float(e["speed"]) * 1.35
		"bulwark":
			e["ward"] = int(e.get("ward", 0)) + 2
		"volatile":
			e["volatile"] = true
		"fierce":
			e["dmg"] = int(e.get("dmg", 1)) + 1
