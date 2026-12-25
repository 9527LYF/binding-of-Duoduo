class_name Economy
## 生命与经济纯函数（P3-S 半心整数模型）：
## redContainers / redHp / soulHp 全部以“半格”为 1 单位（1 颗整心 = 2 半格）。
## 红心掉落只回 redHp（不超 redContainers，满值不消耗）；魂心只回 soulHp（不超 SOUL_CAP_HALF）。
## 商店/交易/消耗品共用本模块的价格、支付与生效函数，UI 只读最终字段。

const SHOP_LUCK_STEP := 0.04
const SHOP_DISCOUNT_CAP := 0.35
const SHOP_ITEM_BASE := {"common": 12, "rare": 18, "epic": 26}
const RED_HEART_HALF := 2
const SOUL_HEART_HALF := 2

# ---------------------------------------------------------------- 生命
static func hurt_player_half(p: Dictionary, dmg_half: int) -> int:
	var d := maxi(0, dmg_half)
	if d <= 0:
		return 0
	var soul := int(p.get("soulHp", 0))
	var absorbed := mini(soul, d)
	p["soulHp"] = soul - absorbed
	d -= absorbed
	var before := int(p.get("redHp", 0))
	p["redHp"] = maxi(0, before - d)
	return before - int(p["redHp"])

static func heal_red_half(p: Dictionary, amount_half: int) -> int:
	var cap := int(p.get("redContainers", 0))
	var before := int(p.get("redHp", 0))
	if before >= cap or amount_half <= 0:
		return 0
	p["redHp"] = mini(cap, before + amount_half)
	return int(p["redHp"]) - before

## 魂心上限（半格）：基础上限 12，受魂笼/魂织套装等 soulCapBonus 扩展。
static func soul_cap(p: Dictionary) -> int:
	return Config.SOUL_CAP_HALF + maxi(0, int(p.get("soulCapBonus", 0)))

static func heal_soul_half(p: Dictionary, amount_half: int) -> int:
	var before := int(p.get("soulHp", 0))
	var cap := soul_cap(p)
	if before >= cap or amount_half <= 0:
		return 0
	p["soulHp"] = mini(cap, before + amount_half)
	return int(p["soulHp"]) - before

static func add_red_containers(p: Dictionary, amount_half: int, heal_half: int = 0) -> int:
	var before := int(p.get("redContainers", 0))
	p["redContainers"] = clampi(before + amount_half, 0, Config.MAX_RED_HALF)
	var gained := int(p["redContainers"]) - before
	if heal_half > 0 and gained > 0:
		heal_red_half(p, mini(heal_half, gained))
	return gained

## 红心掉落/药水：只回红心，满值返回 0（调用方不得消耗）。
static func consume_red_heart(p: Dictionary) -> int:
	return heal_red_half(p, RED_HEART_HALF)

## 魂心掉落/消耗品：只回魂心，满值返回 0（调用方不得消耗）。
static func consume_soul_heart(p: Dictionary) -> int:
	return heal_soul_half(p, SOUL_HEART_HALF)

## 旧版“1 颗心”的效果（如连击里程碑/药水）：只作用于红心，满值返回 false 且不改动。
static func full_heart_heal(p: Dictionary) -> bool:
	if int(p.get("redHp", 0)) >= int(p.get("redContainers", 0)):
		return false
	heal_red_half(p, RED_HEART_HALF)
	return true

## 支付后至少保留 1 半格生命（防止出现 0 血存活/0 血被魂心吊命的异常状态）。
static func can_pay_half_heart(p: Dictionary) -> bool:
	return int(p.get("soulHp", 0)) + int(p.get("redHp", 0)) >= 2

## 统一半心支付（诅咒/牺牲房）：优先魂心，其次红心余量；不足返回 false 且不扣任何值。
static func pay_half_heart(p: Dictionary) -> bool:
	if not can_pay_half_heart(p):
		return false
	var soul := int(p.get("soulHp", 0))
	if soul > 0:
		p["soulHp"] = soul - 1
	else:
		p["redHp"] = int(p["redHp"]) - 1
	return true

## 恶魔交易容器支付：扣除 redContainers，支付后必须至少保留 1 颗红心容器（2 半格）；
## 红心余量随容器上限下调（不额外回血）。不足时不变更并返回 false。
static func pay_containers(p: Dictionary, containers: int) -> bool:
	var cost := containers * 2
	if containers < 0:
		return false
	if int(p.get("redContainers", 0)) - cost < 2:
		return false
	p["redContainers"] = int(p["redContainers"]) - cost
	if int(p["redHp"]) > int(p["redContainers"]):
		p["redHp"] = int(p["redContainers"])
	return true

static func deal_cost(item: Dictionary) -> int:
	if String(item.get("id", "")) == "fallback":
		return 0
	return 2 if String(item.get("tier", "common")) == "epic" else 1

# ---------------------------------------------------------------- 商店价格
static func shop_discount(luck: float, coupon: float = 0.0) -> float:
	return clampf(luck * SHOP_LUCK_STEP + coupon, 0.0, SHOP_DISCOUNT_CAP)

static func shop_price(base_price: int, luck: float, coupon: float = 0.0) -> int:
	var disc := shop_discount(luck, coupon)
	return maxi(1, int(round(float(base_price) * (1.0 - disc))))

static func item_base_price(item: Dictionary) -> int:
	return int(SHOP_ITEM_BASE.get(String(item.get("tier", "common")), 12))

# ---------------------------------------------------------------- 消耗品
static func can_use_consumable(p: Dictionary, def: Dictionary) -> bool:
	match String(def.get("id", "")):
		"cons_heart":
			return int(p.get("redHp", 0)) < int(p.get("redContainers", 0))
		"cons_soul":
			return int(p.get("soulHp", 0)) < soul_cap(p)
		"cons_key", "cons_bomb":
			return true
	return false

## 使用消耗品并立即生效；不可用时返回 false 且不扣任何资源。
static func apply_consumable(p: Dictionary, def: Dictionary) -> bool:
	if not can_use_consumable(p, def):
		return false
	match String(def.get("id", "")):
		"cons_heart":
			heal_red_half(p, RED_HEART_HALF)
		"cons_soul":
			heal_soul_half(p, SOUL_HEART_HALF)
		"cons_key":
			p["keys"] = int(p.get("keys", 0)) + 1
		"cons_bomb":
			p["bombs"] = int(p.get("bombs", 0)) + 1
	return true
