class_name ItemPools
## 5 个道具池骨架：treasure / shop / boss / deal(devil|angel) / risk。
## 奖池按道具品质权重 × 道具基础权重抽取；由 GameState.roll_item 负责“不放回”与池空降级。
## 纯配置 + 纯函数（选池/权重/成员）；实际抽取消费 Rng 的 loot 流。

const POOLS := {
	"treasure": {"cn": "宝藏/基座/宝箱池", "tierWeights": {"common": 6.0, "rare": 3.0, "epic": 0.8}},
	"shop": {"cn": "商店道具池", "tierWeights": {"common": 5.0, "rare": 4.0, "epic": 1.2}},
	"boss": {"cn": "Boss 奖励池", "tierWeights": {"common": 0.0, "rare": 4.0, "epic": 2.5}},
	"deal": {"cn": "恶魔/天使交易池", "tierWeights": {"common": 3.0, "rare": 5.0, "epic": 2.0}, "sub": ["deal_devil", "deal_angel"]},
	"risk": {"cn": "风险/挑战奖励池", "tierWeights": {"common": 1.0, "rare": 4.0, "epic": 2.2}},
}

## where / 调用方语义 -> 池 ID（别名表）。
const ALIASES := {
	"": "treasure", "item": "treasure", "chest": "treasure", "treasure": "treasure",
	"shop": "shop", "boss": "boss", "risk": "risk", "challenge": "risk",
	"deal": "deal", "deal_devil": "deal_devil", "devil": "deal_devil", "deal_angel": "deal_angel", "angel": "deal_angel",
}

static func pool_for(where: String) -> String:
	return String(ALIASES.get(where, "treasure"))

static func resolve_pool(where: String) -> String:
	return pool_for(where)

static func is_valid_pool(pool_id: String) -> bool:
	return POOLS.has(pool_id) or pool_id == "deal_devil" or pool_id == "deal_angel"

static func _family(pool_id: String) -> String:
	if pool_id.begins_with("deal_"):
		return "deal"
	return pool_id

static func tier_weights(pool_id: String) -> Dictionary:
	var fam := _family(pool_id)
	if not POOLS.has(fam):
		return {}
	return POOLS[fam]["tierWeights"]

## 池成员（Items.DEFS 顺序，过滤未拥有/已用的由调用方处理）。
static func members(pool_id: String) -> Array:
	var out: Array = []
	for d in Items.DEFS:
		var pools: Array = d.get("pools", [])
		if pool_id == "deal":
			if pools.has("deal_devil") or pools.has("deal_angel"):
				out.append(d)
		elif pools.has(pool_id):
			out.append(d)
	return out

static func member_ids(pool_id: String) -> Array:
	var out: Array = []
	for d in members(pool_id):
		out.append(String(d["id"]))
	return out

## 单件道具在该池的抽中权重（品质权重 × 道具基础权重），不消费随机数。
static func weight_of(pool_id: String, item: Dictionary) -> float:
	var tw := float(tier_weights(pool_id).get(String(item.get("tier", "common")), 0.0))
	return tw * float(item.get("weight", 0.0))

## 纯权重表（未过滤已用）：用于单元校验权重和为 1、调试与平衡报告。
static func normalized_weights(pool_id: String) -> Dictionary:
	var out: Dictionary = {}
	var total := 0.0
	for d in members(pool_id):
		var w := weight_of(pool_id, d)
		if w <= 0.0:
			continue
		out[String(d["id"])] = w
		total += w
	if total <= 0.0:
		return {}
	for k in out.keys():
		out[k] = float(out[k]) / total
	return out

## 从候选数组按池权重加权抽取下标；r 为 [0,1) 的已采样随机数，纯函数便于测试。
static func weighted_index(pool_id: String, candidates: Array, r: float) -> int:
	var total := 0.0
	var weights: Array = []
	for d in candidates:
		var w := weight_of(pool_id, d)
		weights.append(w)
		total += w
	if total <= 0.0:
		return -1
	var target := clampf(r, 0.0, 0.999999) * total
	var acc := 0.0
	for i in range(candidates.size()):
		acc += float(weights[i])
		if target < acc:
			return i
	return candidates.size() - 1
