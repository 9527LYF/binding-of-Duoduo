class_name BossPatterns
## Boss 招式数据表（P3-S：每个 Boss 新增 1 个数据表招式；保留原核心/破核/阶段机制）。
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
}

const NEW_MOVES := {"boss": "mire", "boss2": "shards", "boss3": "pulse"}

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
		if phase2 and id != "summon":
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
