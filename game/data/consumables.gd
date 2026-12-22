class_name Consumables
## 商店消耗品格（2 道具 + 1 消耗品）：使用后立即生效并进快照；不进道具池、不计入道具持有数。

const DEFS := {
	"cons_heart": {"id": "cons_heart", "kind": "consumable", "name": "Red Berry", "cn": "红心果", "desc": "回复 1 颗红心", "tier": "common", "basePrice": 6},
	"cons_soul": {"id": "cons_soul", "kind": "consumable", "name": "Soul Drop", "cn": "魂心露", "desc": "获得 1 颗魂心（最多 6 颗）", "tier": "rare", "basePrice": 9},
	"cons_key": {"id": "cons_key", "kind": "consumable", "name": "Key", "cn": "钥匙", "desc": "钥匙 +1", "tier": "common", "basePrice": 5},
	"cons_bomb": {"id": "cons_bomb", "kind": "consumable", "name": "Bomb", "cn": "炸弹", "desc": "炸弹 +1", "tier": "common", "basePrice": 4},
}

const SHOP_IDS := ["cons_heart", "cons_soul", "cons_key", "cons_bomb"]

static func by_id(id: String) -> Dictionary:
	return DEFS.get(id, {})

static func base_price(id: String) -> int:
	return int(DEFS.get(id, {}).get("basePrice", 6))
