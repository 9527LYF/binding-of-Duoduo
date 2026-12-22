class_name Deals
## P3-C 交易房类型概率与展示纯函数。
## 概率只消费 Rng 的 generation 流；类型在每层 start_floor 时决定并写入 deal 房的 dealType。
## 首场（无跳过/无恶魔交易）天使 50%；此前每完整跳过一次交易房 +20% 天使，封顶 90%；
## 本局拿过任意恶魔交易后，后续天使概率为 0。

const BASE_ANGEL_CHANCE := 0.5
const SKIP_ANGEL_BONUS := 0.2
const MAX_ANGEL_CHANCE := 0.9

static func angel_chance(devil_taken: int, skipped: int) -> float:
	if devil_taken > 0:
		return 0.0
	return clampf(BASE_ANGEL_CHANCE + float(maxi(0, skipped)) * SKIP_ANGEL_BONUS,
		0.0, MAX_ANGEL_CHANCE)

static func roll_type(devil_taken: int, skipped: int) -> String:
	return "angel" if Rng.randf("generation") < angel_chance(devil_taken, skipped) else "devil"

static func label(type: String) -> String:
	return "天使交易房" if type == "angel" else "恶魔交易房"
