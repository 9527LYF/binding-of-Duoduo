class_name Challenges
## P3-D 六个规则型挑战：固定种子/角色 + 既有规则修正器，不写一次性脚本。

const DEFS := {
	"barehand": {
		"cn": "赤手空拳", "desc": "禁用道具池抽取，仅靠基础能力与资源",
		"seed": 20261222, "character": "duoduo",
		"params": {"itemDrawDisabled": true, "enemyHpMul": 0.85},
	},
	"glasscannon": {
		"cn": "玻璃大炮", "desc": "仅 1 颗红心容器，伤害 ×2",
		"seed": 20261223, "character": "duoduo",
		"params": {"startRedHalf": 2, "damageMul": 2.0},
	},
	"chainreaction": {
		"cn": "连锁反应", "desc": "开局携带爆爆弹与针，敌人生命 +10%",
		"seed": 20261224, "character": "duoduo",
		"params": {"startItems": ["explosive", "pierce"], "enemyHpMul": 1.1},
	},
	"notrade": {
		"cn": "无交易", "desc": "交易房永不开启",
		"seed": 20261225, "character": "duoduo",
		"params": {"dealsDisabled": true},
	},
	"timed": {
		"cn": "限时逃亡", "desc": "2 分钟内通关，否则死亡",
		"seed": 20261226, "character": "duoduo",
		"params": {"tickLimit": 7200},
	},
	"eliterush": {
		"cn": "精英狂欢", "desc": "精英房额外 +2 精英，敌人生命 +10%",
		"seed": 20261227, "character": "duoduo",
		"params": {"eliteExtra": 2, "eliteHpMul": 1.3, "enemyHpMul": 1.1},
	},
}

static func ids() -> Array:
	var out: Array = DEFS.keys()
	out.sort()
	return out

static func def(id: String) -> Dictionary:
	return DEFS.get(id, {})
