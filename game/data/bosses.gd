class_name BossPatterns
## Boss 招式数据表（P3-S 起 3 个 Boss；P3-A 扩展新增 boss4/5/6，使 6 层各有一个独立 Boss）。
## 字段：cn 名称 / weight 权重 / cdMin,cdMax 冷却 / telegraph 预警类型 / 招式积木参数。
## 选招固定用 Rng 的 combat 流 + 权重轮盘（见 pick()）。

const DEFS := {
	"boss": {
		"lunge": {"cn": "泥沼冲撞", "weight": 4.0, "cdMin": 2.6, "cdMax": 3.6, "telegraph": "line"},
		"burst": {"cn": "泥环", "weight": 1.5, "cdMin": 2.0, "cdMax": 2.8, "telegraph": "circle"},
		"mire": {"cn": "泥沼漩涡", "weight": 1.5, "cdMin": 2.4, "cdMax": 3.2, "telegraph": "circle", "rings": 2, "count": 10, "speed": 108.0, "kind": 1, "windup": 0.55},
	},
	"boss2": {
		"fan": {"cn": "冰棱扇", "weight": 4.0, "cdMin": 2.0, "cdMax": 2.4, "telegraph": "circle"},
		"ring": {"cn": "霜环", "weight": 1.5, "cdMin": 1.6, "cdMax": 2.2, "telegraph": "circle"},
		"shards": {"cn": "冰晶散射", "weight": 1.5, "cdMin": 2.2, "cdMax": 2.8, "telegraph": "circle", "count": 5, "count2": 7, "speed": 165.0, "kind": 2, "windup": 0.45},
	},
	"boss3": {
		"slam": {"cn": "熔岩砸击", "weight": 4.0, "cdMin": 2.2, "cdMax": 3.0, "telegraph": "slam"},
		"summon": {"cn": "熔核召唤", "weight": 1.5, "cdMin": 6.0, "cdMax": 7.5, "telegraph": "summon"},
		"pulse": {"cn": "熔核脉冲", "weight": 1.5, "cdMin": 2.2, "cdMax": 3.0, "telegraph": "circle", "count": 14, "count2": 18, "speed": 120.0, "kind": 2, "windup": 0.5},
	},
	"boss4": {
		"tongue": {"cn": "舌击", "weight": 4.0, "cdMin": 2.4, "cdMax": 3.2, "telegraph": "line", "windup": 0.45, "speed": 170.0},
		"bubbles": {"cn": "沼泡", "weight": 2.0, "cdMin": 2.2, "cdMax": 2.8, "telegraph": "circle", "count": 8, "count2": 12, "speed": 100.0, "kind": 1, "windup": 0.45},
		"spawn": {"cn": "孵卵", "weight": 1.2, "cdMin": 5.5, "cdMax": 7.0, "telegraph": "summon", "count": 2, "count2": 3, "windup": 0.65},
	},
	"boss5": {
		"feathers": {"cn": "冰羽扇", "weight": 4.0, "cdMin": 1.9, "cdMax": 2.5, "telegraph": "circle", "count": 5, "count2": 7, "speed": 170.0, "kind": 2, "windup": 0.4},
		"gale": {"cn": "霜风环", "weight": 1.8, "cdMin": 2.0, "cdMax": 2.7, "telegraph": "circle", "count": 12, "count2": 16, "speed": 125.0, "kind": 2, "windup": 0.45},
		"dive": {"cn": "俯冲掠袭", "weight": 2.0, "cdMin": 2.4, "cdMax": 3.0, "telegraph": "line", "windup": 0.35, "speed": 190.0},
	},
	"boss6": {
		"charge": {"cn": "熔火冲锋", "weight": 4.0, "cdMin": 2.3, "cdMax": 3.0, "telegraph": "line", "windup": 0.4, "speed": 205.0},
		"nova": {"cn": "爆炎新星", "weight": 1.7, "cdMin": 2.2, "cdMax": 2.9, "telegraph": "circle", "count": 14, "count2": 18, "speed": 130.0, "kind": 2, "windup": 0.5},
		"spawn": {"cn": "熔火召来", "weight": 1.3, "cdMin": 5.8, "cdMax": 7.2, "telegraph": "summon", "count": 2, "count2": 3, "windup": 0.65},
	},
}

const NEW_MOVES := {
	"boss": "mire", "boss2": "shards", "boss3": "pulse",
	"boss4": "spawn", "boss5": "dive", "boss6": "charge",
}

static func def(boss_name: String, move_id: String) -> Dictionary:
	return (DEFS.get(boss_name, {}) as Dictionary).get(move_id, {})

static func moves(boss_name: String) -> Dictionary:
	return DEFS.get(boss_name, {})

static func cooldown(boss_name: String, move_id: String, phase2: bool) -> float:
	var d := def(boss_name, move_id)
	var lo := float(d.get("cdMin", 2.0))
	var hi := float(d.get("cdMax", 3.0))
	if phase2:
		lo *= 0.82
		hi *= 0.82
	return Rng.frnd("combat", lo, hi)

## 权重轮盘选招（只消费 combat 流；纯数据 + 随机数）。
static func pick(boss_name: String, phase2: bool) -> String:
	var table := moves(boss_name)
	var ids: Array = table.keys()
	ids.sort()
	var total := 0.0
	var weights: Array = []
	for id in ids:
		var w := float((table[id] as Dictionary).get("weight", 1.0))
		if phase2 and id != "summon" and id != "spawn":
			w *= 1.15
		weights.append(w)
		total += w
	var r := Rng.randf("combat") * total
	var acc := 0.0
	for i in range(ids.size()):
		acc += float(weights[i])
		if r <= acc:
			return String(ids[i])
	return String(ids[ids.size() - 1])
