class_name Sets
## 套装定义：集齐 3 件套件即激活（只读 owned；ACTIVE 由 BuildResolver 写入 p["sets"]）。
## P3-S：1 个三件套「黏黏家族」；套件均来自 24 件池道具，不额外增加道具总数。

const DEFS := [
	{
		"key": "sticky_family", "cn": "黏黏家族",
		"pieces": ["mudspray", "bounce", "sprout"],
		"desc": "3 件：泪弹弹射 +1、伤害 +15%，击杀时溅出减速泥浆",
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
