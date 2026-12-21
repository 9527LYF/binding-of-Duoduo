class_name Enemies
## 敌人配置、楼层小怪池、Boss 血量与名称。

const DEFS := {
	"piglet": {"cost": 1, "hp": 3.0, "speed": 38.0, "r": 9.0, "dmg": 0.5},
	"ducky": {"cost": 1, "hp": 4.0, "speed": 30.0, "r": 9.0, "dmg": 0.5},
	"bird": {"cost": 1, "hp": 2.0, "speed": 38.0, "r": 8.0, "dmg": 0.5, "fly": true},
	"wolf": {"cost": 2, "hp": 5.0, "speed": 34.0, "r": 9.0, "dmg": 0.5},
	"snail": {"cost": 2, "hp": 11.0, "speed": 16.0, "r": 11.0, "dmg": 0.5, "shooter": true},
	"frog": {"cost": 2, "hp": 5.0, "speed": 30.0, "r": 9.0, "dmg": 0.5, "leaper": true},
	"spider": {"cost": 1, "hp": 2.5, "speed": 96.0, "r": 8.0, "dmg": 0.5, "erratic": true},
	"bat": {"cost": 1, "hp": 2.0, "speed": 40.0, "r": 8.0, "dmg": 0.5, "fly": true, "behavior": "bird"},
	"wraith": {"cost": 2, "hp": 4.0, "speed": 36.0, "r": 9.0, "dmg": 0.5, "behavior": "piglet"},
	"golem": {"cost": 2, "hp": 6.0, "speed": 30.0, "r": 10.0, "dmg": 0.5, "behavior": "wolf"},
	"cinder": {"cost": 1, "hp": 2.0, "speed": 42.0, "r": 8.0, "dmg": 0.5, "fly": true, "behavior": "bird"},
	"imp": {"cost": 2, "hp": 5.0, "speed": 36.0, "r": 9.0, "dmg": 0.5, "behavior": "piglet"},
	"magma": {"cost": 2, "hp": 5.0, "speed": 30.0, "r": 9.0, "dmg": 0.5, "leaper": true, "behavior": "frog"},
	"boss": {"cost": 99, "hp": 0.0, "speed": 40.0, "r": 20.0, "dmg": 0.5},
	"boss2": {"cost": 99, "hp": 0.0, "speed": 36.0, "r": 18.0, "dmg": 0.5},
	"boss3": {"cost": 99, "hp": 0.0, "speed": 40.0, "r": 21.0, "dmg": 0.5},
}

const FLOOR_POOLS := {
	1: ["piglet", "ducky", "wolf", "bird", "snail", "frog", "spider"],
	2: ["bat", "wraith", "golem"],
	3: ["cinder", "imp", "magma"],
}

const BOSS_NAMES := {"boss": "泥沼巨像", "boss2": "霜铃守卫", "boss3": "熔核暴君"}

static func def(name: String) -> Dictionary:
	return DEFS.get(name, DEFS["piglet"])

static func pool(floor_n: int) -> Array:
	return FLOOR_POOLS.get(int(clampi(floor_n, 1, 3)), FLOOR_POOLS[1])

static func boss_for_floor(floor_n: int) -> String:
	if floor_n >= 3:
		return "boss3"
	if floor_n == 2:
		return "boss2"
	return "boss"

static func boss_hp(name: String, floor_n: int) -> float:
	if name == "boss":
		return 26.0 + floor_n * 14.0
	if name == "boss2":
		return 34.0 + floor_n * 16.0
	return 60.0 + floor_n * 20.0

static func is_boss(name: String) -> bool:
	return name == "boss" or name == "boss2" or name == "boss3"
