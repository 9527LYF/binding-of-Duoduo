class_name Contracts
## P3-D 契约（难度修正器）：只通过 Modifiers.resolve 汇入 run_config.modifiers。

const DEFS := {
	"CT-01": {
		"cn": "硬化", "desc": "敌人生命 +25%，敌人伤害 +半格", "points": 2,
		"params": {"enemyHpMul": 1.25, "enemyDmgAdd": 1},
	},
	"CT-02": {
		"cn": "匮乏", "desc": "初始炸弹 -1，金币掉落 -25%", "points": 1,
		"params": {"startBombsDelta": -1, "coinDropMul": 0.75},
	},
	"CT-03": {
		"cn": "诅咒缠身", "desc": "第 1 层起即带有 1 层楼层诅咒", "points": 2,
		"params": {"curseFromFloor1": true},
	},
	"CT-04": {
		"cn": "精英压迫", "desc": "精英房额外 +1 精英，精英生命 +20%", "points": 1,
		"params": {"eliteExtra": 1, "eliteHpMul": 1.2},
	},
	"CT-05": {
		"cn": "易碎契约", "desc": "红心容器 -1 颗，伤害 +30%", "points": 2,
		"params": {"redContainersDelta": -2, "damageMul": 1.3},
	},
}

## 互斥组合：硬化（高防）与易碎契约（玻璃大炮）不能同时选择。
const EXCLUSIVE := [["CT-01", "CT-05"]]

static func ids() -> Array:
	var out: Array = DEFS.keys()
	out.sort()
	return out

static func def(id: String) -> Dictionary:
	return DEFS.get(id, {})

static func points(id: String) -> int:
	return int(def(id).get("points", 0))

static func total_points(ids: Array) -> int:
	var total := 0
	for raw in ids:
		total += points(str(raw))
	return total
