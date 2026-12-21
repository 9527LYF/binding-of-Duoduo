class_name EliteTraits
## 深潜协议 · 精英词缀：为带皇冠的精英怪注入一种额外行为词缀。

const DEFS := [
	{"key": "vortex", "cn": "漩涡", "desc": "周期发射 6 向弹幕"},
	{"key": "charger", "cn": "冲锋", "desc": "周期朝玩家高速突进"},
	{"key": "splitter", "cn": "分裂", "desc": "死亡时分裂出 2 只小怪"},
	{"key": "warden", "cn": "守卫", "desc": "前 2 次受击减伤 50%"},
]

static func roll() -> String:
	var d: Dictionary = Rng.pick("generation", DEFS)
	return String(d["key"])

static func cn(key: String) -> String:
	for d in DEFS:
		if String(d["key"]) == key:
			return String(d["cn"])
	return key

static func color(key: String) -> Color:
	match key:
		"vortex":
			return Color(0.62, 0.47, 0.98)
		"charger":
			return Color(1.0, 0.45, 0.28)
		"splitter":
			return Color(0.55, 0.92, 0.48)
		"warden":
			return Color(0.42, 0.75, 1.0)
		_:
			return Color(1.0, 0.84, 0.30)

static func init_traits(e: Dictionary) -> void:
	match String(e.get("trait", "")):
		"vortex":
			e["traitCd"] = Rng.frnd("generation", 0.8, 1.6)
		"charger":
			e["traitCd"] = Rng.frnd("generation", 1.0, 2.0)
		"warden":
			e["ward"] = int(e.get("ward", 0)) + 2
