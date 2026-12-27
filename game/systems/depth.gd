class_name Depth
## 深潜协议门面：协同 / 房间词缀 / 精英 / 击杀特效的统一接线点。
## P6：旧的连续击杀计数/评级/里程碑奖励机制已移除（用户反馈对玩法无帮助），本模块只保留
## on_kill 的精英词缀（分裂）与「连锁反应」协同爆炸，以及 loot/dark 房间词缀读取。

static var _blast_depth := 0

static func reset_run() -> void:
	_blast_depth = 0

static func synergy_count() -> int:
	return Synergies.count(GameState.player)

static func has_syn(key: String) -> bool:
	return Synergies.has_syn(GameState.player, key)

static func loot_mult() -> float:
	return 2.0 if String(GameState.room.get("affix", "")) == "rich" else 1.0

static func room_dark() -> bool:
	return String(GameState.room.get("affix", "")) == "pitch"

static func on_item_picked(p: Dictionary, info: Dictionary = {}) -> void:
	# 协同/套装由 BuildResolver.resolve 统一重算；这里只负责新激活项的提示与音效。
	var new_syn: Array = info.get("newSynergies", [])
	for key in new_syn:
		var d: Dictionary = Synergies.by_key(str(key))
		if d.is_empty():
			continue
		Effects.world_text(p["x"], float(p["y"]) - 30.0,
			"协同 · " + String(d["cn"]), true, Color(1.0, 0.84, 0.42))
		Effects.ring_wave(p["x"], p["y"], Color(1.0, 0.72, 0.30))
		AudioDirector.charge_up()
	var new_sets: Array = info.get("newSets", [])
	for key in new_sets:
		Effects.world_text(p["x"], float(p["y"]) - 38.0,
			"套装 · " + Sets.cn(str(key)), true, Color(0.62, 1.0, 0.72))
		Effects.ring_wave(p["x"], p["y"], Color(0.62, 1.0, 0.72))
		GameState.add_toast("套装 · " + Sets.cn(str(key)), Sets.desc(str(key)))
		AudioDirector.charge_up()

static func on_room_enter(room: Dictionary) -> void:
	var key := String(room.get("affix", ""))
	if key.is_empty() or bool(room.get("affixShown", false)):
		return
	room["affixShown"] = true
	var d: Dictionary = RoomAffixes.def(key)
	if not d.is_empty():
		GameState.add_toast("词缀 · " + String(d["cn"]), String(d["desc"]))

static func on_kill(e: Dictionary) -> void:
	if bool(e.get("crown", false)):
		var tr := String(e.get("trait", ""))
		if not tr.is_empty():
			Effects.world_text(e["x"], float(e["y"]) - 34.0,
				"精英 · " + EliteTraits.cn(tr), false, EliteTraits.color(tr))
		if tr == "splitter":
			EnemySystem.spawn_splitlings(e)
	if has_syn("chainreaction") and _blast_depth < 2:
		_blast_depth += 1
		var dmg := 6.0
		for o in GameState.enemies:
			if o.get("dead", false) or int(o["id"]) == int(e["id"]):
				continue
			if Rng.dist(e["x"], e["y"], o["x"], o["y"]) < 56.0:
				Combat.hit_enemy(o, dmg, Rng.ang_to(e["x"], e["y"], o["x"], o["y"]), false)
		Effects.burst(e["x"], e["y"], Color(1.0, 0.55, 0.25), 12, 110.0)
		Effects.ring_wave(e["x"], e["y"], Color(1.0, 0.55, 0.25))
		_blast_depth -= 1
