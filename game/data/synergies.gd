class_name Synergies
## 深潜协议 · 道具协同：只读取玩家持有集合 p["owned"]，不改动 Items.DEFS / itemCounts。
## 组合达成即产生质变，效果写入玩家字段；触发式效果由 Depth.has_syn() 读取。

const DEFS := [
	{"key": "shred", "cn": "撕裂弹幕", "desc": "叉子+泡泡：泪弹穿透，弹幕伤害 +20%", "need": ["dmg", "rate"]},
	{"key": "frostbite", "cn": "霜噬", "desc": "冰棒+向日葵：冰冻概率 +0.2，对冻结目标增伤 35%", "need": ["freeze", "homing"]},
	{"key": "volley", "cn": "五重奏", "desc": "三叶草+弹弹泪：五向齐射，弹射次数 +2", "need": ["triple", "bounce"]},
	{"key": "bloodpact", "cn": "血契", "desc": "吸血酱+玻璃心：击杀回复 1 颗心", "need": ["lifesteal", "glass"]},
	{"key": "chainreaction", "cn": "连锁反应", "desc": "爆爆弹+针：击杀引发范围爆炸", "need": ["explosive", "pierce"]},
	{"key": "mirror", "cn": "镜厅", "desc": "弹弹泪+远视镜：弹墙分裂出 2 发小泪弹", "need": ["bounce", "farsight"]},
	{"key": "overclock", "cn": "超频", "desc": "泡泡+靴子：射速 +20%，弹速 +20%，移速 +10", "need": ["rate", "speed"]},
	{"key": "glasscannon", "cn": "玻璃炮", "desc": "玻璃心+叉子：伤害 +50%（受伤仍更重）", "need": ["glass", "dmg"]},
]

static func check(p: Dictionary) -> Array:
	if not p.has("owned"):
		p["owned"] = {}
	if not p.has("synergies"):
		p["synergies"] = {}
	var owned: Dictionary = p["owned"]
	var syn: Dictionary = p["synergies"]
	var out: Array = []
	for d in DEFS:
		var key := String(d["key"])
		if syn.has(key):
			continue
		var need: Array = d["need"]
		var ok := true
		for id in need:
			if not owned.has(String(id)):
				ok = false
				break
		if not ok:
			continue
		syn[key] = true
		_apply(p, key)
		out.append(d)
	return out

static func has_syn(p: Dictionary, key: String) -> bool:
	var syn: Dictionary = p.get("synergies", {})
	return syn.has(key)

static func count(p: Dictionary) -> int:
	var syn: Dictionary = p.get("synergies", {})
	return syn.size()

static func _apply(p: Dictionary, key: String) -> void:
	match key:
		"shred":
			p["pierce"] = true
			p["synDmgMult"] = float(p.get("synDmgMult", 1.0)) * 1.2
		"frostbite":
			p["freezeChance"] = float(p.get("freezeChance", 0.0)) + 0.2
		"volley":
			p["multishot"] = maxi(int(p.get("multishot", 1)), 5)
			p["synBounces"] = int(p.get("synBounces", 0)) + 2
		"bloodpact":
			p["synHeal"] = 0.5
		"overclock":
			p["fireCd"] = maxf(0.1, float(p["fireCd"]) * 0.8)
			p["shotSpeed"] = float(p["shotSpeed"]) * 1.2
			p["moveSpeed"] = float(p["moveSpeed"]) + 10.0
		"glasscannon":
			p["damage"] = float(p["damage"]) * 1.5
			p["plusDmg"] = float(p["plusDmg"]) * 1.5
