class_name ShopSystem
## 商店 3 格（2 件 shop 池道具 + 1 件消耗品）与恶魔交易房（2 个报价）的库存生成。
## 库存/最终价格/是否已售都在房间首次进入时一次确定并写入快照；UI 与扣费共用同一个 price 字段。

const SHOP_X_OFFSETS := [-48.0, 0.0, 48.0]

## 按当前幸运/折扣重算未购商品价格（离开/重进商店或购得幸运道具后调用，保证价格与折扣面板一致）。
static func refresh_prices(room: Dictionary, p: Dictionary) -> void:
	if String(room.get("type", "")) != "shop":
		return
	var luck := float(p.get("luck", 0.0))
	var coupon := BuildResolver.price_coupon(p)
	for it in room.get("shopItems", []):
		if bool(it.get("bought", false)) or not it.has("basePrice"):
			continue
		it["price"] = Economy.shop_price(int(it["basePrice"]), luck, coupon)

static func populate_shop(room: Dictionary, p: Dictionary) -> void:
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	room["shopkeep"] = {"x": cx, "y": cy - 34.0}
	var luck := float(p.get("luck", 0.0))
	var coupon := BuildResolver.price_coupon(p)
	var reserved: Array = []
	for i in range(Config.SHOP_ITEM_SLOTS):
		var item: Dictionary = GameState.roll_item("shop", reserved)
		if String(item.get("id", "")) != "fallback":
			reserved.append(String(item.get("id", "")))
		var base_price := Economy.item_base_price(item)
		var price := Economy.shop_price(base_price, luck, coupon)
		room["shopItems"].append({
			"id": GameState.next_id(), "x": cx + float(SHOP_X_OFFSETS[i]), "y": cy,
			"item": item, "basePrice": base_price, "price": price, "bought": false, "kind": "item",
		})
	var cons_id: String = Rng.pick("loot", Consumables.SHOP_IDS)
	var cons: Dictionary = Consumables.by_id(cons_id).duplicate(true)
	if not cons.is_empty():
		var base2 := int(cons.get("basePrice", 6))
		var price2 := Economy.shop_price(base2, luck, coupon)
		room["shopItems"].append({
			"id": GameState.next_id(), "x": cx + float(SHOP_X_OFFSETS[2]), "y": cy,
			"item": cons, "basePrice": base2, "price": price2, "bought": false, "kind": "consumable",
		})

## P3-C：交易房类型在 start_floor 决定（dealType=devil/angel）；恶魔容器价，天使 2 选 1 免费。
static func populate_deal(room: Dictionary, _p: Dictionary) -> void:
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	var deal_type := String(room.get("dealType", ""))
	if deal_type.is_empty():
		deal_type = Deals.roll_type(GameState.devilDealsTaken, GameState.dealsSkipped,
			GameState.floorNoHitRooms, GameState.floorHits)
		room["dealType"] = deal_type
	if deal_type != "angel":
		deal_type = "devil"
	room["dealType"] = deal_type
	room["dealPicked"] = false
	# 契约商人 NPC（纯表现位置；不参与玩法随机与快照字段）
	room["dealKeeper"] = {"x": cx, "y": cy - 40.0}
	room["dealOffers"] = []
	var reserved: Array = []
	for i in range(Config.DEAL_OFFER_COUNT):
		var item: Dictionary = GameState.roll_item("deal_angel" if deal_type == "angel" else "deal_devil", reserved)
		if String(item.get("id", "")) != "fallback":
			reserved.append(String(item.get("id", "")))
		room["dealOffers"].append({
			"id": GameState.next_id(), "x": cx + (-28.0 + float(i) * 56.0), "y": cy,
			"item": item, "containers": 0 if deal_type == "angel" else Economy.deal_cost(item),
			"bought": false,
		})
