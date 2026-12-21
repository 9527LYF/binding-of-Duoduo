class_name ItemEffects
## 道具效果与主动道具的装备、使用和冷却。

static func apply_item(p: Dictionary, def: Dictionary, silent: bool = false) -> void:
	var id: String = def["id"]
	if not p.has("owned"):
		p["owned"] = {}
	p["owned"][id] = true
	match id:
		"dmg":
			p["damage"] = float(p["damage"]) + 1.2
			p["plusDmg"] = float(p["plusDmg"]) + 1.2
		"speed":
			p["moveSpeed"] = float(p["moveSpeed"]) + 22.0
		"rate":
			p["fireCd"] = float(p["fireCd"]) * 0.75
		"range":
			p["range"] = float(p["range"]) + 0.25
		"heartup":
			add_max_heart(p, 1)
		"homing":
			p["homing"] = true
		"triple":
			p["multishot"] = 3
		"pierce":
			p["pierce"] = true
		"mudspray", "thunder", "potion":
			GameState.equip_active(p, def)
		"explosive":
			p["explosive"] = true
		"lifesteal":
			p["lifesteal"] = true
		"freeze":
			p["freezeChance"] = float(p["freezeChance"]) + 0.16
		"lucky":
			p["luck"] = float(p["luck"]) + 1.0
		"wings":
			p["fly"] = true
			p["moveSpeed"] = float(p["moveSpeed"]) + 22.0
		"glass":
			add_max_heart(p, 2)
			p["glass"] = true
		"bounce":
			p["bounce"] = true
		"farsight":
			p["range"] = float(p["range"]) + 0.2
			p["damage"] = float(p["damage"]) + 0.3
			p["plusDmg"] = float(p["plusDmg"]) + 0.3
	if not silent:
		GameState.itemCounts[id] = int(GameState.itemCounts.get(id, 0)) + 1
		GameState.itemsTaken += 1
		GameState.add_toast(String(def["cn"]), String(def["desc"]))
		Effects.sparkle_pickup(p["x"], p["y"])
		AudioDirector.pickup()
		EventBus.item_picked.emit(id)
	Depth.on_item_picked(p)

static func add_max_heart(p: Dictionary, n: int) -> void:
	for i in range(n):
		if int(p["maxHearts"]) >= Config.MAX_HEARTS:
			return
		p["maxHearts"] = int(p["maxHearts"]) + 1
		p["hearts"] = minf(float(p["maxHearts"]), float(p["hearts"]) + 1.0)

static func use_active(p: Dictionary) -> void:
	if p["active"].is_empty() or not bool(p.get("activeReady", false)):
		return
	var def: Dictionary = p["active"]["def"]
	var id: String = def["id"]
	if id == "mudspray":
		for e in GameState.enemies:
			if not e.get("dead", false):
				e["slow"] = maxf(float(e.get("slow", 0.0)), 2.0)
				Effects.mud_splash(e["x"], e["y"])
		AudioDirector.charge()
	elif id == "thunder":
		var best: Dictionary = {}
		var best_d := 1e9
		for e in GameState.enemies:
			if e.get("dead", false):
				continue
			var d := Rng.dist(p["x"], p["y"], e["x"], e["y"])
			if d < best_d:
				best_d = d
				best = e
		if not best.is_empty():
			Effects.lightning_strike(best["x"], best["y"])
			Combat.hit_enemy(best, 12.0 + float(p.get("plusDmg", 0.0)), -PI / 2.0, false)
			AudioDirector.thunder()
	elif id == "potion":
		if float(p["hearts"]) >= float(p["maxHearts"]):
			Effects.world_text(p["x"], p["y"] - 20.0, "生命已满")
			AudioDirector.denied()
			return
		p["hearts"] = minf(float(p["maxHearts"]), float(p["hearts"]) + 1.0)
		AudioDirector.pickup()
	p["activeReady"] = false
	p["activeCharge"] = 0.0

static func tick_active(p: Dictionary, dt: float) -> void:
	if p["active"].is_empty() or bool(p.get("activeReady", false)):
		return
	var cd := maxf(0.1, float(p["active"].get("cooldown", 1.0)))
	p["activeCharge"] = minf(1.0, float(p["activeCharge"]) + dt / cd)
	if float(p["activeCharge"]) >= 1.0:
		p["activeReady"] = true

static func max_out_player(p: Dictionary) -> void:
	# 测试模式 KeyX：满道具。幂等，游戏内反复按 X 不会无限叠数值。
	if bool(p.get("testMode", false)):
		GameState.add_toast("测试模式", "已开启 · 全道具 + 全协同")
		print("[test] 测试模式已开启（就地刷新）: 道具=%d 协同=%d" % [
			GameState.itemsTaken, Synergies.count(p)])
		return
	p["testMode"] = true
	for d in Items.DEFS:
		apply_item(p, d, true)
		GameState.itemCounts[String(d["id"])] = 1
	GameState.itemsTaken = Items.DEFS.size()
	p["hearts"] = p["maxHearts"]
	p["rageMult"] = 1.0
	GameState.add_toast("测试模式", "已开启 · 全道具 + 全协同")
	Effects.ring_wave(p["x"], p["y"], Color(0.62, 0.94, 0.42))
	print("[test] 测试模式开启: 道具=%d 协同=%d 伤害=%.2f 多重射击=%d" % [
		GameState.itemsTaken, Synergies.count(p), float(p["damage"]), int(p["multishot"])])
