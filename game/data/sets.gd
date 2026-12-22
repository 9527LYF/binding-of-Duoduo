class_name Sets
## 套装定义：集齐 3 件套件即激活（只读 owned；ACTIVE 由 BuildResolver 写入 p["sets"]）。
## P3-S 1 套「黏黏家族」；P3-B 扩为 3 套（+霜星、贪吃鬼）；套件均来自 36 件池道具。

const DEFS := [
	{
		"key": "sticky_family", "cn": "黏黏家族",
		"pieces": ["mudspray", "bounce", "sprout"],
		"desc": "3 件：泪弹弹射 +1、伤害 +15%，击杀时溅出减速泥浆",
	},
	{
		"key": "froststar", "cn": "霜星",
		"pieces": ["lullaby", "snowbloom", "freeze"],
		"desc": "3 件：冻结敌人死亡时触发霜爆，对周围敌人造成伤害并减速",
	},
	{
		"key": "glutton", "cn": "贪吃鬼",
		"pieces": ["luckycat", "magnet", "soulshard"],
		"desc": "3 件：拾取红心/魂心后 3 秒内伤害 +20%、射速 +20%（可刷新不叠加）",
	},
]

static func pieces_of(key: String) -> Array:
	for d in DEFS:
		if String(d["key"]) == key:
			return d["pieces"]
	return []

static func cn(key: String) -> String:
	for d in DEFS:
		if String(d["key"]) == key:
			return String(d["cn"])
	return key

static func desc(key: String) -> String:
	for d in DEFS:
		if String(d["key"]) == key:
			return String(d["desc"])
	return ""

## 返回当前 owned 下已集齐的套装字典（只含 key -> true，顺序无关）。
static func active_for(owned: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for d in DEFS:
		var ok := true
		for p in d["pieces"]:
			if not owned.has(String(p)):
				ok = false
				break
		if ok:
			out[String(d["key"])] = true
	return out

static func has_set(p: Dictionary, key: String) -> bool:
	return (p.get("sets", {}) as Dictionary).has(key)

static func count(p: Dictionary) -> int:
	return (p.get("sets", {}) as Dictionary).size()
