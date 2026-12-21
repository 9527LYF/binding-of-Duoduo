class_name Curses
## 楼层诅咒定义与楼层抽取规则。

const DEFS := {
	"dark": {"id": "dark", "name": "黑暗诅咒", "desc": "视野受限，小心暗处", "dark": true},
	"greed": {"id": "greed", "name": "贪婪诅咒", "desc": "敌人与战利品更多", "enemyBonus": 2, "lootMul": 1.6},
	"shadow": {"id": "shadow", "name": "暗影诅咒", "desc": "敌人移动更快", "enemySpeedMul": 1.35},
	"labyrinth": {"id": "labyrinth", "name": "迷宫诅咒", "desc": "楼层更大、岔路更多"},
}
const IDS := ["dark", "greed", "shadow", "labyrinth"]

static func roll(floor_n: int) -> Dictionary:
	if floor_n < 2 or not Rng.chance("generation", 0.6):
		return {}
	var id: String = Rng.pick("generation", IDS)
	return DEFS[id].duplicate()

static func has_flag(curse: Dictionary, key: String) -> bool:
	return curse.has(key) and bool(curse[key])

static func num(curse: Dictionary, key: String, fallback: float) -> float:
	return float(curse.get(key, fallback))
