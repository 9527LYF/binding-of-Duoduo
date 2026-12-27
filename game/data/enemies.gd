class_name Enemies
## 敌人配置、楼层小怪池、Boss 血量与名称。

const DEFS := {
	"piglet": {"cost": 1, "hp": 3.0, "speed": 38.0, "r": 9.0, "dmg": 1},
	"ducky": {"cost": 1, "hp": 4.0, "speed": 30.0, "r": 9.0, "dmg": 1},
	"bird": {"cost": 1, "hp": 2.0, "speed": 38.0, "r": 8.0, "dmg": 1, "fly": true},
	"wolf": {"cost": 2, "hp": 5.0, "speed": 34.0, "r": 9.0, "dmg": 1},
	"snail": {"cost": 2, "hp": 11.0, "speed": 16.0, "r": 11.0, "dmg": 1, "shooter": true},
	"frog": {"cost": 2, "hp": 5.0, "speed": 30.0, "r": 9.0, "dmg": 1, "leaper": true},
	"spider": {"cost": 1, "hp": 2.5, "speed": 96.0, "r": 8.0, "dmg": 1, "erratic": true},
	"bat": {"cost": 1, "hp": 2.5, "speed": 42.0, "r": 8.0, "dmg": 1, "fly": true, "behavior": "orbiter"},
	"wraith": {"cost": 2, "hp": 4.0, "speed": 34.0, "r": 9.0, "dmg": 1, "behavior": "phaser"},
	"golem": {"cost": 2, "hp": 7.0, "speed": 26.0, "r": 10.0, "dmg": 1, "behavior": "slammer"},
	"cinder": {"cost": 1, "hp": 2.0, "speed": 46.0, "r": 8.0, "dmg": 1, "fly": true, "behavior": "bomber"},
	"imp": {"cost": 2, "hp": 5.0, "speed": 32.0, "r": 9.0, "dmg": 1, "behavior": "shielded"},
	"magma": {"cost": 2, "hp": 5.5, "speed": 34.0, "r": 9.0, "dmg": 1, "behavior": "charger"},
	"boss": {"cost": 99, "hp": 0.0, "speed": 40.0, "r": 20.0, "dmg": 1},
	"boss2": {"cost": 99, "hp": 0.0, "speed": 36.0, "r": 18.0, "dmg": 1},
	"boss3": {"cost": 99, "hp": 0.0, "speed": 40.0, "r": 21.0, "dmg": 1},
	"boss4": {"cost": 99, "hp": 0.0, "speed": 34.0, "r": 21.0, "dmg": 1},
	"boss5": {"cost": 99, "hp": 0.0, "speed": 44.0, "r": 18.0, "dmg": 1, "fly": true},
	"boss6": {"cost": 99, "hp": 0.0, "speed": 38.0, "r": 23.0, "dmg": 1},
}

const FLOOR_POOLS := {
	1: ["piglet", "ducky", "wolf", "bird", "snail", "frog", "spider"],
	2: ["bat", "wraith", "golem"],
	3: ["cinder", "imp", "magma"],
}

const BOSS_IDS := ["boss", "boss2", "boss3", "boss4", "boss5", "boss6"]
## P6 难度曲线：普怪逐层成长；Boss 仍用 boss_hp(层数)。
const FLOOR_HP_GROWTH := 0.15
const DEEP_HP_GROWTH := 0.20
const DEEP_SPEED_GROWTH := 0.03
const DEEP_DMG_STEP := 3

static func floor_hp_mul(floor_n: int) -> float:
	return 1.0 + FLOOR_HP_GROWTH * float(maxi(0, floor_n - 1))

static func floor_dmg_bonus_half(floor_n: int) -> int:
	return 1 if Floors.chapter_for(floor_n) >= 3 else 0

static func deep_index(floor_n: int, deep_mode: bool) -> int:
	return maxi(0, floor_n - Config.MAX_FLOOR) if deep_mode else 0

static func deep_hp_mul(deep_n: int) -> float:
	return 1.0 + DEEP_HP_GROWTH * float(maxi(0, deep_n))

static func deep_speed_mul(deep_n: int) -> float:
	return 1.0 + DEEP_SPEED_GROWTH * float(mini(maxi(0, deep_n), 6))
const BOSS_NAMES := {
	"boss": "泥沼巨像", "boss2": "霜铃守卫", "boss3": "熔核暴君",
	"boss4": "腐沼巨蟾", "boss5": "霜羽雪鸮", "boss6": "熔心炎兽",
}

const CN_NAMES := {
	"piglet": "泥沼小猪", "ducky": "泡泡鸭", "bird": "飞羽鸟", "wolf": "荒原狼",
	"snail": "慢壳蜗牛", "frog": "跳跳蛙", "spider": "疾行蛛",
	"bat": "环舞蝠", "wraith": "幻影幽魂", "golem": "石像守卫",
	"cinder": "余烬火灵", "imp": "小恶魔", "magma": "熔岩兽",
	"boss": "泥沼巨像", "boss2": "霜铃守卫", "boss3": "熔核暴君",
	"boss4": "腐沼巨蟾", "boss5": "霜羽雪鸮", "boss6": "熔心炎兽",
}

const BEHAVIOR_DESC := {
	"piglet": "中距离蓄力后直线冲撞，靠近时偶发突进。",
	"ducky": "保持距离并发射单发慢速追踪弹。",
	"bird": "蛇形飞行贴近玩家，速度较快。",
	"wolf": "中距离三向扇形散射弹幕。",
	"snail": "移动缓慢，定期发射慢速狙击弹。",
	"frog": "蓄力后跳跃突进到玩家方向。",
	"spider": "高速、无规则变向移动，难以预判。",
	"orbiter": "围绕玩家环绕飞行并定期射击。",
	"phaser": "定期瞬移到玩家附近，靠近后缓慢逼近。",
	"slammer": "靠近后蓄力砸地（圆形预警），范围伤害。",
	"bomber": "快速贴近玩家，死亡时向四周爆出弹幕。",
	"shielded": "保持距离射击，并周期获得护盾减伤（最多 2 层）。",
	"charger": "直线预警后高速冲锋，冲锋结束有硬直。",
}

static func cn(name: String) -> String:
	return String(CN_NAMES.get(name, name))

static func behavior_desc(behavior: String) -> String:
	return String(BEHAVIOR_DESC.get(behavior, "标准追击/射击行为。"))

static func def(name: String) -> Dictionary:
	return DEFS.get(name, DEFS["piglet"])

static func pool(floor_n: int) -> Array:
	# 6 层按章节主题复用 3 套小怪池：1-1/1-2 → 1，2-1/2-2 → 2，3-1/3-2 → 3。
	return FLOOR_POOLS.get(Floors.theme_for(floor_n), FLOOR_POOLS[1])

static func boss_for_floor(floor_n: int) -> String:
	return Floors.boss_for(floor_n)

static func boss_hp(name: String, floor_n: int) -> float:
	if name == "boss":
		return 26.0 + floor_n * 14.0
	if name == "boss2":
		return 34.0 + floor_n * 16.0
	if name == "boss3":
		return 60.0 + floor_n * 20.0
	if name == "boss4":
		return 50.0 + floor_n * 10.0
	if name == "boss5":
		return 60.0 + floor_n * 14.0
	return 90.0 + floor_n * 18.0

static func is_boss(name: String) -> bool:
	return BOSS_IDS.has(name)
