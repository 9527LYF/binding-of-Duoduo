class_name Synergies
## 深潜协议 · 道具协同（P3-S 16 组；P3-B 扩为 24 组）。
## 只读取玩家持有集合 p["owned"]；派生效果统一由 BuildResolver.resolve(p) 计算并写入 p["synergies"]。
## 本文件不再在拾取时一次性改写属性（避免顺序依赖/重复叠加）；has_syn/count 只读 p["synergies"]。

const DEFS := [
	{"key": "shred", "cn": "撕裂弹幕", "desc": "叉子+泡泡：泪弹穿透，弹幕伤害 +20%", "need": ["dmg", "rate"]},
	{"key": "frostbite", "cn": "霜噬", "desc": "冰棒+向日葵：冰冻概率 +0.2，对冻结目标增伤 35%", "need": ["freeze", "homing"]},
	{"key": "volley", "cn": "五重奏", "desc": "三叶草+弹弹泪：五向齐射，弹射次数 +2", "need": ["triple", "bounce"]},
	{"key": "bloodpact", "cn": "血契", "desc": "吸血酱+玻璃心：击杀额外回复半格红心（合计 1 颗心）", "need": ["lifesteal", "glass"]},
	{"key": "chainreaction", "cn": "连锁反应", "desc": "爆爆弹+针：击杀引发范围爆炸", "need": ["explosive", "pierce"]},
	{"key": "mirror", "cn": "镜厅", "desc": "弹弹泪+远视镜：弹墙分裂出 2 发小泪弹", "need": ["bounce", "farsight"]},
	{"key": "overclock", "cn": "超频", "desc": "泡泡+靴子：射速 +20%，弹速 +20%，移速 +10", "need": ["rate", "speed"]},
	{"key": "glasscannon", "cn": "玻璃炮", "desc": "玻璃心+叉子：伤害 +50%（受伤仍更重）", "need": ["glass", "dmg"]},
	{"key": "zephyr", "cn": "疾风残影", "desc": "流萤闪步+靴子：闪现后 1.2 秒移速 +40%，并在原地震伤周围敌人", "need": ["blink", "speed"]},
	{"key": "clarity", "cn": "澄心", "desc": "净泪铃+拾魂罐：净化额外回复半格魂心，护盾延长 0.5 秒", "need": ["purify", "souljar"]},
	{"key": "supernova", "cn": "超新星", "desc": "星屑爆裂+泡泡：星爆后 2 秒内射速翻倍并多射 1 发泪弹", "need": ["nova", "rate"]},
	{"key": "twinorbit", "cn": "双星环", "desc": "星轨环+双叶芽：环绕星屑 +1 颗", "need": ["orbit", "sprout"]},
	{"key": "soulbond", "cn": "魂之契约", "desc": "拾魂罐+果酱心：进入有敌人的房间时获得 1.5 秒护盾", "need": ["souljar", "heartup"]},
	{"key": "shardstorm", "cn": "星屑风暴", "desc": "净泪铃+双叶芽：清除的敌弹最多 6 发化为追踪泪弹", "need": ["purify", "sprout"]},
	{"key": "thornheart", "cn": "荆棘之心", "desc": "星轨环+玻璃心：受伤时向周围释放星环反击并减速", "need": ["orbit", "glass"]},
	{"key": "gale", "cn": "风暴之翼", "desc": "羽翼+雷击：雷击同时劈向最近 3 个敌人，并获得 0.6 秒无敌", "need": ["wings", "thunder"]},
	{"key": "snowstorm", "cn": "暴风雪", "desc": "霜花+冰棒：冻结概率 +0.12，冻结目标死亡时触发霜爆", "need": ["snowbloom", "freeze"]},
	{"key": "stormchain", "cn": "雷链", "desc": "连锁线圈+发条电池：击杀时电击最多 2 个额外敌人", "need": ["coil", "battery"]},
	{"key": "goldrush", "cn": "淘金热", "desc": "招财猫+磁石：每拾取 1 金币额外获得 1 金币，拾取范围 +40%", "need": ["luckycat", "magnet"]},
	{"key": "bulwark", "cn": "壁垒", "desc": "护身符+弹簧拳套：进房护盾延长至 2 秒，击退 +50%", "need": ["guard", "knockback"]},
	{"key": "thornburst", "cn": "尖刺爆裂", "desc": "尖刺甲+果酱心：受伤时释放大范围尖刺反击", "need": ["spike", "heartup"]},
	{"key": "turretlink", "cn": "双联炮塔", "desc": "泡塔+双叶芽：泡塔持续 +2 秒，每次齐射 +1 发", "need": ["turret", "sprout"]},
	{"key": "mint_charge", "cn": "聚财充能", "desc": "聚宝盆+发条电池：聚宝盆每层首次使用额外 +2 金币，主动冷却 -20%", "need": ["mint", "battery"]},
	{"key": "frostsoul", "cn": "霜魂", "desc": "霜花+魂片：击杀冻结敌人回复半格魂心", "need": ["snowbloom", "soulshard"]},
	{"key": "echoes", "cn": "回声共鸣", "desc": "回声铃+三叶草：回声概率 +15%，回声伤害提升至 80%", "need": ["echo", "triple"]},
	{"key": "bigbang", "cn": "大爆炸", "desc": "大泪滴+爆爆弹：爆炸范围 +50%，爆炸伤害 +30%", "need": ["bigtear", "explosive"]},
	{"key": "slippery", "cn": "冰上芭蕾", "desc": "弹珠+冰棒：弹射泪弹命中时额外 +14% 冰冻概率", "need": ["ricochet", "freeze"]},
	{"key": "bloodgreed", "cn": "血金", "desc": "吸血酱+贪心偶像：金币掉落 +8%，商店折扣再 -5%", "need": ["lifesteal", "greedy"]},
	{"key": "overdrive", "cn": "过载", "desc": "辣椒酱+泡泡：狂暴持续 +1.5 秒，主动冷却 -20%", "need": ["frenzy", "rate"]},
	{"key": "soul_fortress", "cn": "魂堡", "desc": "魂笼+魂片：魂心未满时受伤回复半格魂心，受伤护盾额外 +0.5 秒", "need": ["soulcage", "soulshard"]},
	# ---- P6 新增 6 组协同（新机制联动；总数 30→36）----
	{"key": "triggerhappy", "cn": "暴击本能", "desc": "锐牙+利爪：暴击率 +8%，暴击伤害 +25%", "need": ["crit", "claw"]},
	{"key": "caramel", "cn": "焦糖", "desc": "辣椒粉+糖浆：命中减速 +0.4 秒，灼烧持续 +2 秒", "need": ["pepper", "syrup"]},
	{"key": "sharpshooter", "cn": "狙击手", "desc": "聚焦镜+弹弓：泪弹散布再 ×0.6，弹速 +15%", "need": ["focus", "slingshot"]},
	{"key": "soulwell", "cn": "魂井", "desc": "魂珀+魂契：魂心上限 +1 颗；受伤且魂心未满时回复半格魂心", "need": ["soulamber", "soulpact"]},
	{"key": "blastcore", "cn": "爆破核心", "desc": "火药桶+血怒：炸弹伤害再 +25%，红心未满时伤害加成额外 +15%", "need": ["blastpowder", "berserk"]},
	{"key": "miserly", "cn": "守财通道", "desc": "守财奴+镀金弹：金币增伤上限 +0.6，镀金弹掉币概率 +6%", "need": ["miser", "gilded"]},
]

## 仅计算当前满足的协同 key 列表（不写玩家字段、不改属性）。BuildResolver 负责汇总。
static func check(p: Dictionary) -> Array:
	var owned: Dictionary = p.get("owned", {})
	var out: Array = []
	for d in DEFS:
		var ok := true
		for id in d["need"]:
			if not owned.has(String(id)):
				ok = false
				break
		if ok:
			out.append(d)
	return out

## 返回当前应生效的协同 key 字典（key -> true）。
static func evaluate(owned: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for d in DEFS:
		var ok := true
		for id in d["need"]:
			if not owned.has(String(id)):
				ok = false
				break
		if ok:
			out[String(d["key"])] = true
	return out

static func by_key(key: String) -> Dictionary:
	for d in DEFS:
		if String(d["key"]) == key:
			return d
	return {}

static func has_syn(p: Dictionary, key: String) -> bool:
	var syn: Dictionary = p.get("synergies", {})
	return syn.has(key)

static func count(p: Dictionary) -> int:
	var syn: Dictionary = p.get("synergies", {})
	return syn.size()

## 某件道具参与的全部协同（图鉴「相关协同」与拾取预览用；纯只读）。
static func involving(item_id: String) -> Array:
	var out: Array = []
	for d in DEFS:
		if (d["need"] as Array).has(item_id):
			out.append(d)
	return out

static func need_cn(need: Array) -> String:
	var names: Array = []
	for raw in need:
		var nid := String(raw)
		var label := nid
		if Items.has_id(nid):
			label = String(Items.by_id(nid).get("cn", nid))
		names.append(label)
	return " + ".join(names)

## 拾取/购买前预览：如果获得 item_id 会新激活哪些协同/套装，或让套装进度到几件。
## 返回空串表示没有可提示内容。只读、不消费随机数、不写玩家状态。
static func preview_for(p: Dictionary, item_id: String) -> String:
	if item_id.is_empty() or not Items.has_id(item_id):
		return ""
	var owned: Dictionary = (p.get("owned", {}) as Dictionary).duplicate()
	if owned.has(item_id):
		return ""
	owned[item_id] = true
	var have_syn: Dictionary = p.get("synergies", {})
	var new_syn: Array = []
	for d in DEFS:
		var key := String(d["key"])
		if have_syn.has(key) or not (d["need"] as Array).has(item_id):
			continue
		var ok := true
		for nid in d["need"]:
			if not owned.has(String(nid)):
				ok = false
				break
		if ok:
			new_syn.append(String(d["cn"]))
	var have_sets: Dictionary = p.get("sets", {})
	var new_sets: Array = []
	var near_sets: Array = []
	for sd in Sets.DEFS:
		if not (sd["pieces"] as Array).has(item_id):
			continue
		var skey := String(sd["key"])
		if have_sets.has(skey):
			continue
		var have := 0
		for piece in sd["pieces"]:
			if owned.has(String(piece)):
				have += 1
		if have >= (sd["pieces"] as Array).size():
			new_sets.append(String(sd["cn"]))
		elif have >= 2:
			near_sets.append("%s %d/%d" % [String(sd["cn"]), have, (sd["pieces"] as Array).size()])
	var parts: Array = []
	if not new_syn.is_empty():
		parts.append("将激活协同：" + "、".join(new_syn))
	if not new_sets.is_empty():
		parts.append("将集齐套装：" + "、".join(new_sets))
	elif not near_sets.is_empty():
		parts.append("套装进度：" + "、".join(near_sets))
	return " · ".join(parts)
