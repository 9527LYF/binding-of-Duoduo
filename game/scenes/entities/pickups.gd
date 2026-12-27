class_name PickupSystem
## 拾取物、宝箱、商店（3 格）、恶魔交易、炸弹与出口的交互和结算（P3-S 半心模型）。

## 抛投手套：预测炸弹落点（纯函数，无随机；未拥有手套返回玩家脚下）。
static func bomb_landing_point(p: Dictionary) -> Vector2:
	var px := float(p.get("x", 0.0))
	var py := float(p.get("y", 0.0))
	if not (p.get("owned", {}) as Dictionary).has("tossglove"):
		return Vector2(px, py)
	var room: Dictionary = GameState.room
	if room.is_empty():
		return Vector2(px, py)
	var ang := float(p.get("aimAngle", -PI * 0.5))
	var dx := cos(ang)
	var dy := sin(ang)
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	var last := Vector2(px, py)
	var d := 3.0
	while d <= Config.BOMB_THROW_DIST + 0.001:
		var nx := px + dx * d
		var ny := py + dy * d
		if nx < Config.INSET * 0.5 or ny < Config.INSET * 0.5 or nx > rw - Config.INSET * 0.5 or ny > rh - Config.INSET * 0.5:
			break
		if DungeonGenerator.point_hits_solid(room, nx, ny, false, false):
			break
		last = Vector2(nx, ny)
		d += 3.0
	return last

static func place_bomb(p: Dictionary) -> void:
	if int(p["bombs"]) <= 0:
		return
	p["bombs"] = int(p["bombs"]) - 1
	var bx := float(p.get("x", 0.0))
	var by := float(p.get("y", 0.0))
	var thrown := false
	if (p.get("owned", {}) as Dictionary).has("tossglove"):
		var land := bomb_landing_point(p)
		if land.x != bx or land.y != by:
			bx = land.x
			by = land.y
			thrown = true
	GameState.bombs.append({
		"id": GameState.next_id(), "x": bx, "y": by, "t": Config.BOMB_FUSE,
		"room": GameState.room, "blasted": false,
	})
	if thrown:
		Effects.ring_wave(bx, by, Color(1.0, 0.82, 0.46))
	AudioDirector.charge_up()

static func update_bombs(dt: float) -> void:
	for i in range(GameState.bombs.size() - 1, -1, -1):
		var b: Dictionary = GameState.bombs[i]
		if bool(b["blasted"]):
			GameState.bombs.remove_at(i)
			continue
		b["t"] = float(b["t"]) - dt
		if float(b["t"]) <= 0.0:
			Combat.explode_bomb(b)

static func try_interact(p: Dictionary) -> void:
	if try_open_chest(p):
		return
	if try_buy_deal(p):
		return
	if try_sacrifice(p):
		return
	if try_reroll_shop(p):
		return
	try_buy_shop_item(p)

static func _on_heart_picked(p: Dictionary) -> void:
	if Sets.has_set(p, "glutton"):
		p["gluttonT"] = 3.0
		Effects.world_text(float(p["x"]), float(p["y"]) - 24.0, "贪吃鬼 · 火力提升", true,
			Color(1.0, 0.72, 0.42))

static func try_sacrifice(p: Dictionary) -> bool:
	var room: Dictionary = GameState.room
	if String(room.get("type", "")) != "sacrifice":
		return false
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	if Rng.dist(p["x"], p["y"], cx, cy) >= 32.0:
		return false
	return Rooms.try_sacrifice(p, room)

static func try_open_chest(p: Dictionary) -> bool:
	for c in GameState.chests:
		if bool(c.get("open", false)):
			continue
		if Rng.dist(p["x"], p["y"], c["x"], c["y"]) < Config.CHEST_OPEN_DIST:
			open_chest(c)
			return true
	return false

## P6 金币出口：站在商店老板旁按 E，花 5 金币刷新尚未购买的商品（可重复）。
static func try_reroll_shop(p: Dictionary) -> bool:
	var room: Dictionary = GameState.room
	if String(room.get("type", "")) != "shop":
		return false
	var sk: Dictionary = room.get("shopkeep", {})
	if sk.is_empty() or Rng.dist(p["x"], p["y"], sk["x"], sk["y"]) >= 30.0:
		return false
	var slots: Array = []
	for it in room.get("shopItems", []):
		if not bool(it.get("bought", false)):
			slots.append(it)
	if slots.is_empty():
		Effects.world_text(float(sk["x"]), float(sk["y"]) - 16.0, "商品已售罄")
		AudioDirector.denied()
		return true
	var cost := int(Config.SHOP_REROLL_COST)
	if int(p.get("coins", 0)) < cost:
		Effects.world_text(float(sk["x"]), float(sk["y"]) - 16.0, "刷新需要 %d 金币" % cost)
		AudioDirector.denied()
		return true
	p["coins"] = int(p["coins"]) - cost
	var luck := float(p.get("luck", 0.0))
	var coupon := BuildResolver.price_coupon(p)
	var reserved: Array = []
	for old in slots:
		var old_item: Dictionary = old.get("item", {})
		var old_id := String(old_item.get("id", ""))
		if not old_id.is_empty() and String(old.get("kind", "")) != "consumable":
			reserved.append(old_id)
	for it2 in slots:
		if String(it2.get("kind", "")) == "consumable":
			var pool: Array = []
			for cid in Consumables.SHOP_IDS:
				if String(cid) != String((it2.get("item", {}) as Dictionary).get("id", "")):
					pool.append(cid)
			var cons_id := String(Rng.pick("loot", pool))
			var cons: Dictionary = Consumables.by_id(cons_id).duplicate(true)
			it2["item"] = cons
			it2["basePrice"] = int(cons.get("basePrice", 6))
			it2["price"] = Economy.shop_price(int(it2["basePrice"]), luck, coupon)
		else:
			var item: Dictionary = GameState.roll_item("shop", reserved)
			if String(item.get("id", "")) != "fallback":
				reserved.append(String(item.get("id", "")))
			it2["item"] = item
			var bp := Economy.item_base_price(item)
			it2["basePrice"] = bp
			it2["price"] = Economy.shop_price(bp, luck, coupon)
	Effects.world_text(float(sk["x"]), float(sk["y"]) - 18.0, "商店刷新 -%d 金币" % cost, true,
		Color(1.0, 0.84, 0.42))
	AudioDirector.coin()
	return true

## 商店交互：金币不足/已售/消耗品已满时只提示、不扣费；扣费与发货在同一分支完成。
static func try_buy_shop_item(p: Dictionary) -> void:
	for it in GameState.room.get("shopItems", []):
		if bool(it.get("bought", false)):
			continue
		if Rng.dist(p["x"], p["y"], it["x"], it["y"]) >= Config.SHOP_INTERACT_DIST:
			continue
		var item: Dictionary = it["item"]
		var price := int(it["price"])
		if int(p["coins"]) < price:
			Effects.world_text(it["x"], it["y"] - 16.0, "金币不够")
			AudioDirector.denied()
			return
		if String(item.get("kind", "")) == "consumable" and String(item.get("id", "")) != "fallback":
			if not Economy.can_use_consumable(p, item):
				Effects.world_text(it["x"], it["y"] - 16.0, "已满，不需要")
				AudioDirector.denied()
				return
			p["coins"] = int(p["coins"]) - price
			it["bought"] = true
			Economy.apply_consumable(p, item)
			EventBus.shop_purchased.emit(it)
			AudioDirector.pickup()
			Effects.sparkle_pickup(it["x"], it["y"])
			return
		p["coins"] = int(p["coins"]) - price
		it["bought"] = true
		ItemEffects.apply_item(p, item)
		ShopSystem.refresh_prices(GameState.room, p)
		EventBus.shop_purchased.emit(it)
		AudioDirector.pickup()
		Effects.sparkle_pickup(it["x"], it["y"])
		return

## 恶魔交易：支付红心容器（1–2 颗），支付后必须至少保留 1 颗红心容器；可买多件直到不够。
static func try_buy_deal(p: Dictionary) -> bool:
	var room: Dictionary = GameState.room
	if String(room.get("dealType", "devil")) == "angel":
		if bool(room.get("dealPicked", false)):
			return false
		for offer in room.get("dealOffers", []):
			if bool(offer.get("bought", false)):
				continue
			if Rng.dist(p["x"], p["y"], offer["x"], offer["y"]) >= Config.SHOP_INTERACT_DIST:
				continue
			var item: Dictionary = offer["item"]
			offer["bought"] = true
			for other in room.get("dealOffers", []):
				other["bought"] = true
			room["dealPicked"] = true
			GameState.floorDealBought = true
			GameState.angelDealsTaken += 1
			ItemEffects.apply_item(p, item)
			var angel_soul := Economy.heal_soul_half(p, 2)
			AudioDirector.pickup()
			Effects.sparkle_pickup(offer["x"], offer["y"])
			Effects.world_text(float(offer["x"]), float(offer["y"]) - 24.0,
				"天使交易 · 二选一" + (" · 魂心 +1" if angel_soul > 0 else ""))
			return true
		return false
	for offer in room.get("dealOffers", []):
		if bool(offer.get("bought", false)):
			continue
		if Rng.dist(p["x"], p["y"], offer["x"], offer["y"]) >= Config.SHOP_INTERACT_DIST:
			continue
		var item: Dictionary = offer["item"]
		var cost := int(offer.get("containers", Economy.deal_cost(item)))
		if not Economy.pay_containers(p, cost):
			Effects.world_text(offer["x"], offer["y"] - 16.0,
				"红心容器不足（至少保留 1 颗）")
			AudioDirector.denied()
			return true
		offer["bought"] = true
		ItemEffects.apply_item(p, item)
		GameState.devilDealsTaken += 1
		GameState.floorDealBought = true
		AudioDirector.pickup()
		Effects.sparkle_pickup(offer["x"], offer["y"])
		Effects.world_text(float(offer["x"]), float(offer["y"]) - 24.0,
			"恶魔交易 · 失去 %d 颗红心容器" % cost)
		return true
	return false

static func open_chest(c: Dictionary) -> void:
	var p: Dictionary = GameState.player
	var locked := bool(c.get("locked", false))
	if locked:
		if int(p.get("keys", 0)) < Config.LOCKED_CHEST_KEY_COST:
			Effects.world_text(c["x"], c["y"] - 18.0,
				"需要 %d 把钥匙" % Config.LOCKED_CHEST_KEY_COST)
			AudioDirector.denied()
			return
		p["keys"] = int(p["keys"]) - Config.LOCKED_CHEST_KEY_COST
		Effects.world_text(c["x"], c["y"] - 18.0, "开锁 -1 钥匙")
	c["open"] = true
	EventBus.chest_opened.emit(c)
	AudioDirector.charge_up()
	Effects.sparkle_pickup(c["x"], c["y"])
	if c.has("item") and c["item"] != null:
		ItemEffects.apply_item(p, c["item"])
		return
	var roll := Rng.randf("loot")
	var luck := float(p.get("luck", 0.0))
	if locked:
		if roll < 0.6:
			ItemEffects.apply_item(p, GameState.roll_item("chest"))
		else:
			var coins := 6 + int(Rng.randf("loot") * 6.0) + int(luck * 2.0)
			for i in range(coins):
				Combat.spawn_pickup("coin",
					float(c["x"]) + Rng.rnd("loot", -14.0, 14.0), float(c["y"]))
		return
	if roll < 0.45:
		var n := 2 + int(Rng.randf("loot") * 4.0) + int(luck)
		for i in range(n):
			Combat.spawn_pickup("coin", float(c["x"]) + Rng.rnd("loot", -14.0, 14.0), float(c["y"]))
	elif roll < 0.65:
		p["keys"] = int(p["keys"]) + 1
		AudioDirector.coin()
	elif roll < 0.8:
		p["bombs"] = int(p["bombs"]) + 1
		AudioDirector.coin()
	else:
		ItemEffects.apply_item(p, GameState.roll_item("chest"))

static func collect_nearby(p: Dictionary, dt: float) -> void:
	var room: Dictionary = GameState.room
	var radius_mult := maxf(1.0, float(p.get("pickupRadiusMul", 1.0)))
	# 红心 / 魂心掉落：只回对应池；满值时不消耗、留在地上（每次靠近只提示一次）
	var full_hint_text := ""
	var full_hint_x := 0.0
	var full_hint_y := 0.0
	for i in range(GameState.draws.size() - 1, -1, -1):
		var d: Dictionary = GameState.draws[i]
		if Rng.dist(p["x"], p["y"], d["x"], d["y"]) >= 14.0 * radius_mult:
			continue
		var kind := String(d.get("kind", "red"))
		if kind == "soul":
			if Economy.consume_soul_heart(p) > 0:
				AudioDirector.pickup()
				Effects.sparkle_pickup(d["x"], d["y"])
				_on_heart_picked(p)
				GameState.draws.remove_at(i)
			elif full_hint_text.is_empty():
				full_hint_text = "魂心已满"
				full_hint_x = float(d["x"])
				full_hint_y = float(d["y"])
		else:
			if Economy.consume_red_heart(p) > 0:
				AudioDirector.pickup()
				Effects.sparkle_pickup(d["x"], d["y"])
				_on_heart_picked(p)
				GameState.draws.remove_at(i)
			elif full_hint_text.is_empty():
				full_hint_text = "红心已满"
				full_hint_x = float(d["x"])
				full_hint_y = float(d["y"])
	if not full_hint_text.is_empty():
		if not bool(GameState.fx.get("heartHintShown", false)):
			GameState.fx["heartHintShown"] = true
			Effects.world_text(full_hint_x, full_hint_y - 12.0, full_hint_text)
	else:
		GameState.fx["heartHintShown"] = false
	# 金币 / 钥匙 / 炸弹
	for i in range(GameState.pickups.size() - 1, -1, -1):
		var pk: Dictionary = GameState.pickups[i]
		pk["t"] = float(pk.get("t", 0.0)) + dt
		if Rng.dist(p["x"], p["y"], pk["x"], pk["y"]) >= 15.0 * radius_mult:
			continue
		match String(pk["kind"]):
			"coin":
				var gain := 2 if Synergies.has_syn(p, "goldrush") else 1
				if (p.get("owned", {}) as Dictionary).has("jackpot") and Rng.chance("loot", 0.15):
					gain += 2
					Effects.world_text(pk["x"], float(pk["y"]) - 12.0, "招财 +2", false, Color(1.0, 0.86, 0.42))
				p["coins"] = int(p["coins"]) + gain
			"key": p["keys"] = int(p["keys"]) + 1
			"bomb": p["bombs"] = int(p["bombs"]) + 1
		AudioDirector.coin()
		Effects.sparkle_pickup(pk["x"], pk["y"])
		GameState.pickups.remove_at(i)
	# 道具基座（自动拾取）
	for i in range(room.get("pedestals", []).size() - 1, -1, -1):
		var pe: Dictionary = room["pedestals"][i]
		if Rng.dist(p["x"], p["y"], pe["x"], pe["y"]) < 22.0 * radius_mult:
			ItemEffects.apply_item(p, pe["item"])
			room["pedestals"].remove_at(i)
	# 地上脱落的主动道具
	for i in range(room.get("droppedItems", []).size() - 1, -1, -1):
		var di: Dictionary = room["droppedItems"][i]
		di["noPickupT"] = float(di["noPickupT"]) - dt
		if float(di["noPickupT"]) <= 0.0 and Rng.dist(p["x"], p["y"], di["x"], di["y"]) < 22.0:
			ItemEffects.apply_item(p, di["def"], true)
			Effects.world_text(di["x"], di["y"] - 16.0, "切换为 " + String(di["def"]["cn"]))
			AudioDirector.pickup()
			room["droppedItems"].remove_at(i)
	# Boss 出口：踏入即通关 / 下一层
	if bool(room.get("exit", false)) and Combat.room_cleared():
		if Rng.dist(p["x"], p["y"], room["exitX"], room["exitY"]) < 18.0:
			if bool(room.get("victory", false)):
				GameState.set_state(GameState.ST_WIN)
			else:
				room["exit"] = false
				GameState.goto_next_floor()
