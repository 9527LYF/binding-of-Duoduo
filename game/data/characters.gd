class_name Characters
## 三角色配置：属性、像素配色、怒气名与初始主动/专属初始被动道具。

const DEFS := [
	{
		"id": "duoduo", "name": "朵朵", "maxHearts": 3,
		"damage": 1.5, "shotSpeed": 300.0, "fireCd": 0.42, "moveSpeed": 150.0,
		"rageName": "泥团震击", "rageDesc": "震荡全场敌人并清空敌弹",
		"color": "#ff9db0", "startActive": null,
		"startPassive": {"id": "bond_flower", "cn": "花种护符", "desc": "专属初始被动：泪弹弹射 +1，移速 +8"},
	},
	{
		"id": "landou", "name": "蓝豆", "maxHearts": 4,
		"damage": 1.5, "shotSpeed": 300.0, "fireCd": 0.62, "moveSpeed": 150.0,
		"rageName": "蛮牛冲撞", "rageDesc": "无敌冲撞·横扫全场敌人",
		"color": "#7db4ff", "startActive": null,
		"startPassive": {"id": "bond_horn", "cn": "牛角护符", "desc": "专属初始被动：击退 +50%，伤害 +0.2"},
	},
	{
		"id": "juanjuan", "name": "卷卷", "maxHearts": 5,
		"damage": 1.0, "shotSpeed": 330.0, "fireCd": 0.28, "moveSpeed": 150.0,
		"rageName": "云绒屏障", "rageDesc": "生成 5 秒免疫所有伤害的护盾",
		"color": "#c9a9f5",
		"startActive": {
			"id": "potion", "kind": "active", "name": "Milk", "cn": "药瓶",
			"desc": "主动·喝一口立刻回复 1 颗心", "cooldown": 6.0,
		},
	},
]

static func count() -> int:
	return DEFS.size()

static func by_index(i: int) -> Dictionary:
	return DEFS[int(posmod(i, DEFS.size()))]

static func by_id(id: String) -> Dictionary:
	for d in DEFS:
		if d["id"] == id:
			return d
	return DEFS[0]
