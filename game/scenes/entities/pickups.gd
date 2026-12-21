class_name PickupSystem
## 拾取物、宝箱、商店、炸弹与出口的交互和结算。

static func place_bomb(p: Dictionary) -> void:
	if int(p["bombs"]) <= 0:
		return
	p["bombs"] = int(p["bombs"]) - 1
	GameState.bombs.append({
		"id": GameState.next_id(), "x": p["x"], "y": p["y"], "t": Config.BOMB_FUSE,
		"room": GameState.room, "blasted": false,
	})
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
	try_buy_shop_item(p)

static func try_open_chest(p: Dictionary) -> bool:
	for c in GameState.chests:
		if bool(c.get("open", false)):
			continue
		if Rng.dist(p["x"], p["y"], c["x"], c["y"]) < Config.CHEST_OPEN_DIST:
			open_chest(c)
			return true
	return false

static func try_buy_shop_item(p: Dictionary) -> void:
	for it in GameState.room.get("shopItems", []):
		if bool(it.get("bought", false)):
			continue
		if Rng.dist(p["x"], p["y"], it["x"], it["y"]) >= Config.SHOP_INTERACT_DIST:
			continue
		var price := int(it["price"])
		if int(p["coins"]) < price:
			Effects.world_text(it["x"], it["y"] - 16.0, "金币不够")
			AudioDirector.denied()
			return
		p["coins"] = int(p["coins"]) - price
		it["bought"] = true
		ItemEffects.apply_item(p, it["item"])
		EventBus.shop_purchased.emit(it)
		AudioDirector.pickup()
		Effects.sparkle_pickup(it["x"], it["y"])
		return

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
	# 心
	for i in range(GameState.draws.size() - 1, -1, -1):
		var d: Dictionary = GameState.draws[i]
		if Rng.dist(p["x"], p["y"], d["x"], d["y"]) < 14.0:
			if float(p["hearts"]) >= float(p["maxHearts"]):
				Effects.world_text(d["x"], d["y"] - 12.0, "已满")
			else:
				p["hearts"] = minf(float(p["maxHearts"]), float(p["hearts"]) + 1.0)
				AudioDirector.pickup()
				Effects.sparkle_pickup(d["x"], d["y"])
			GameState.draws.remove_at(i)
	# 金币 / 钥匙 / 炸弹
	for i in range(GameState.pickups.size() - 1, -1, -1):
		var pk: Dictionary = GameState.pickups[i]
		pk["t"] = float(pk.get("t", 0.0)) + dt
		if Rng.dist(p["x"], p["y"], pk["x"], pk["y"]) >= 15.0:
			continue
		match String(pk["kind"]):
			"coin": p["coins"] = int(p["coins"]) + 1
			"key": p["keys"] = int(p["keys"]) + 1
			"bomb": p["bombs"] = int(p["bombs"]) + 1
		AudioDirector.coin()
		Effects.sparkle_pickup(pk["x"], pk["y"])
		GameState.pickups.remove_at(i)
	# 道具基座（自动拾取）
	for i in range(room.get("pedestals", []).size() - 1, -1, -1):
		var pe: Dictionary = room["pedestals"][i]
		if Rng.dist(p["x"], p["y"], pe["x"], pe["y"]) < 22.0:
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
