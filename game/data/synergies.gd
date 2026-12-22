class_name Synergies
## 深潜协议 · 道具协同（P3-S：16 组 = 原 8 组迁移 + 8 组新增）。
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
