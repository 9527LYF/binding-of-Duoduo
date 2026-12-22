class_name RoomRules
## 房间规则与挑战房波次（P3-S/P3-A）：数据驱动波次预算、生成敌人、奖励基座与概率房。
## 普通房 / 安全宝藏房 / 挑战房 / 诅咒房 / 牺牲房 / 恶魔交易房的状态写入 room Dictionary 并进入快照。

const CHALLENGE_WAVES := [
	{"count": 2, "elite": 1, "bonus": 0},
	{"count": 3, "elite": 1, "bonus": 1},
]
const CHALLENGE_REWARD_POOL := "risk"

## P3-A 生成约束（与 Floors 表共同冻结）：
## - 必选：start/boss/item/treasure/shop/secret 各 1；
## - 1-2 起 challenge 1（不在起点→Boss 主干上）；1-2 起 sacrifice 概率 35%，≤1/层；
## - 第二章起 curse 概率 35%，≤1/层；1-2 起 elite 1（沿用 P3-S）；
## - 隐藏房需与 ≥2 间普通房相邻并记录爆破候选。
const CURSE_MIN_CHAPTER := 2
const CURSE_CHANCE := 0.35
const CHALLENGE_MIN_FLOOR := 2
const SACRIFICE_MIN_FLOOR := 2
const SACRIFICE_CHANCE := 0.35
const ELITE_MIN_FLOOR := 2
const VAULT_MIN_FLOOR := 2
const VAULT_CHANCE := 0.25
const SECRET_MIN_NORMAL_NEIGHBORS := 2
const REQUIRED_ONCE := ["start", "boss", "item", "treasure", "shop", "secret"]
const AT_MOST_ONCE := ["challenge", "curse", "sacrifice", "elite", "deal", "vault"]

static func is_challenge(room: Dictionary) -> bool:
	return String(room.get("type", "")) == "challenge"

static func should_spawn_curse(floor_n: int) -> bool:
	if Floors.chapter_for(floor_n) < CURSE_MIN_CHAPTER:
		return false
	return Rng.chance("generation", CURSE_CHANCE)

static func should_spawn_sacrifice(floor_n: int) -> bool:
	if floor_n < SACRIFICE_MIN_FLOOR:
		return false
	return Rng.chance("generation", SACRIFICE_CHANCE)

static func should_spawn_vault(floor_n: int) -> bool:
	if floor_n < VAULT_MIN_FLOOR:
		return false
	return Rng.chance("generation", VAULT_CHANCE)

## P3-A 骨架：只初始化房间状态容器；半心支付与领奖在 P3-C 实现（复用 Economy.pay_half_heart）。
static func init_curse_room(room: Dictionary) -> void:
	room["cursePaid"] = false

static func init_sacrifice_room(room: Dictionary) -> void:
	room["sacrifice"] = {
		"tier": 0, "maxTier": Rooms.SACRIFICE_MAX_TIER,
		"claimed": [], "available": true,
	}

static func init_challenge(room: Dictionary) -> void:
	room["challenge"] = {
		"wave": 0,
		"total": CHALLENGE_WAVES.size(),
		"done": false,
		"reward": GameState.roll_item(CHALLENGE_REWARD_POOL),
	}
	spawn_challenge_wave(room, 0)

static func wave_def(wave: int) -> Dictionary:
	return CHALLENGE_WAVES[clampi(wave, 0, CHALLENGE_WAVES.size() - 1)]

## 生成第 wave 波敌人：数量按表，首只/次只带精英概率；不放回由敌人池正常随机。
static func spawn_challenge_wave(room: Dictionary, wave: int) -> void:
	var d := wave_def(wave)
	var pool: Array = Enemies.pool(GameState.floor)
	var count := int(d.get("count", 2)) + int(d.get("bonus", 0))
	var elite_p := float(d.get("elite", 1)) * 0.5 + float(GameState.floor) * 0.02
	for i in range(count):
		var name := EnemySystem._weighted_pick(pool, GameState.floor)
		var pos := EnemySystem.random_spawn_point()
		var e: Dictionary = EnemySystem.make_enemy(name, pos.x, pos.y)
		if i == 0 and Rng.chance("generation", clampf(elite_p, 0.0, 0.75)):
			e["r"] = float(e["r"]) * 1.25
			e["maxHp"] = ceilf(float(e["maxHp"]) * 2.0)
			e["hp"] = e["maxHp"]
			e["crown"] = true
			e["dmg"] = int(e.get("dmg", 1)) + 1
			e["maxHp"] = ceilf(float(e["maxHp"]) * Modifiers.num("eliteHpMul", 1.0))
			e["hp"] = e["maxHp"]
			e["trait"] = EliteTraits.roll()
			EliteTraits.init_traits(e)
		RoomAffixes.apply_spawn(room, e)
		room["enemies"].append(e)

## 当前波全灭后的推进；返回 true 表示整间挑战已完成，可执行最终清房。
static func advance_wave_or_finish(room: Dictionary) -> bool:
	var ch: Dictionary = room.get("challenge", {})
	if ch.is_empty():
		return true
	if bool(ch.get("done", false)):
		return true
	var next_wave := int(ch.get("wave", 0)) + 1
	if next_wave < int(ch.get("total", CHALLENGE_WAVES.size())):
		ch["wave"] = next_wave
		ch["betweenT"] = 0.35
		return false
	ch["done"] = true
	return true

## 最终波清完后放置奖励基座（每间挑战房只发一次）。
static func grant_challenge_reward(room: Dictionary) -> void:
	var ch: Dictionary = room.get("challenge", {})
	if ch.is_empty() or bool(ch.get("rewardGranted", false)):
		return
	ch["rewardGranted"] = true
	var reward: Dictionary = ch.get("reward", {})
	if reward.is_empty():
		return
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	room["pedestals"].append({"id": GameState.next_id(), "x": cx, "y": cy, "item": reward})

## 波间计时：由 main._update_world 每 tick 调用；部署下一波。
static func tick_between(room: Dictionary, dt: float) -> bool:
	if not is_challenge(room):
		return false
	var ch: Dictionary = room.get("challenge", {})
	if ch.is_empty() or bool(ch.get("done", false)):
		return false
	var bt := float(ch.get("betweenT", 0.0))
	if bt <= 0.0:
		return false
	bt = maxf(0.0, bt - dt)
	ch["betweenT"] = bt
	if bt <= 0.0:
		spawn_challenge_wave(room, int(ch.get("wave", 0)))
		Effects.world_text(DungeonGenerator.room_w(room) * 0.5, DungeonGenerator.room_h(room) * 0.5,
			"第 %d 波" % (int(ch.get("wave", 0)) + 1), true, Color(1.0, 0.72, 0.38))
		AudioDirector.charge_up()
		return true
	return false

static func pending_between_wave(room: Dictionary) -> bool:
	if not is_challenge(room):
		return false
	var ch: Dictionary = room.get("challenge", {})
	return not ch.is_empty() and not bool(ch.get("done", false)) and float(ch.get("betweenT", 0.0)) > 0.0
