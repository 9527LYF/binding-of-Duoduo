class_name Deals
## P6 交易房类型概率与展示纯函数（与表现挂钩，不再固定 50% 或一次恶魔永久清零）。
## 概率只消费 Rng 的 generation 流；类型在 Boss 清场开启交易房时按当前层表现掷出并写入 dealType。
## 天使概率 = clamp(0.40 + 0.15×跳过 + 0.04×本层无伤清房(上限0.32) - 0.18×已买恶魔 - 0.06×本层受击(上限0.24), 0.05, 0.95)
## 恶魔交易不再将天使概率归零，只作为惩罚项；继续无伤/跳过/受击后可回升。

const BASE_ANGEL_CHANCE := 0.40
const SKIP_ANGEL_BONUS := 0.15
const NO_HIT_BONUS := 0.04
const NO_HIT_BONUS_MAX := 0.32
const DEVIL_PENALTY := 0.18
const HIT_PENALTY := 0.06
const HIT_PENALTY_MAX := 0.24
const MIN_ANGEL_CHANCE := 0.05
const MAX_ANGEL_CHANCE := 0.95

static func angel_chance(devil_taken: int, skipped: int, no_hit_rooms: int = 0, hits: int = 0) -> float:
	var skip_bonus := float(maxi(0, skipped)) * SKIP_ANGEL_BONUS
	var hit_bonus := minf(float(maxi(0, no_hit_rooms)) * NO_HIT_BONUS, NO_HIT_BONUS_MAX)
	var devil_pen := float(maxi(0, devil_taken)) * DEVIL_PENALTY
	var hit_pen := minf(float(maxi(0, hits)) * HIT_PENALTY, HIT_PENALTY_MAX)
	return clampf(BASE_ANGEL_CHANCE + skip_bonus + hit_bonus - devil_pen - hit_pen,
		MIN_ANGEL_CHANCE, MAX_ANGEL_CHANCE)

static func devil_chance(devil_taken: int, skipped: int, no_hit_rooms: int = 0, hits: int = 0) -> float:
	return 1.0 - angel_chance(devil_taken, skipped, no_hit_rooms, hits)

static func roll_type(devil_taken: int, skipped: int, no_hit_rooms: int = 0, hits: int = 0) -> String:
	return "angel" if Rng.randf("generation") < angel_chance(devil_taken, skipped, no_hit_rooms, hits) else "devil"

static func current_angel_chance() -> float:
	return angel_chance(GameState.devilDealsTaken, GameState.dealsSkipped,
		GameState.floorNoHitRooms, GameState.floorHits)

static func current_devil_chance() -> float:
	return 1.0 - current_angel_chance()

## 当前层交易房是否已掷出类型（Boss 清场后为 "angel"/"devil"，否则 ""）。
static func resolved_type_current_floor() -> String:
	var rooms: Dictionary = GameState.world.get("rooms", {})
	for rk in rooms.keys():
		var r: Dictionary = rooms[rk]
		if String(r.get("type", "")) == "deal":
			var t := String(r.get("dealType", ""))
			if not t.is_empty():
				return t
	return ""

## HUD/面板展示用：未定显示实时概率；已定显示 0/100%。
static func display_angel_chance() -> float:
	var fixed := resolved_type_current_floor()
	if not fixed.is_empty():
		return 1.0 if fixed == "angel" else 0.0
	return current_angel_chance()

static func label(type: String) -> String:
	return "天使交易房" if type == "angel" else "恶魔交易房"
