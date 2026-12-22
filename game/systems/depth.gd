class_name Depth
## 深潜协议门面：协同 / 房间词缀 / 精英 / 连击的统一接线点。
## 不持有实例状态（除连锁爆炸的递归保护），所有持久状态存于 GameState 与实体 Dictionary。

const COMBO_WINDOW := 4.0
const COMBO_CAP := 20
const GRADE_STEPS := [0, 3, 6, 10, 15, 20]
const GRADE_NAMES := ["D", "C", "B", "A", "S", "S+"]

static var _blast_depth := 0

static func reset_run() -> void:
	_blast_depth = 0

static func damage_mult() -> float:
	return 1.0 + minf(float(GameState.combo), float(COMBO_CAP)) * 0.02

static func move_mult() -> float:
	return 1.0 + minf(float(GameState.combo), float(COMBO_CAP)) * 0.006

static func grade() -> String:
	var g := "D"
	for i in range(GRADE_STEPS.size()):
		if GameState.combo >= int(GRADE_STEPS[i]):
			g = String(GRADE_NAMES[i])
	return g

static func synergy_count() -> int:
	return Synergies.count(GameState.player)

static func has_syn(key: String) -> bool:
	return Synergies.has_syn(GameState.player, key)

static func loot_mult() -> float:
	return 2.0 if String(GameState.room.get("affix", "")) == "rich" else 1.0

static func room_dark() -> bool:
	return String(GameState.room.get("affix", "")) == "pitch"

static func tick(dt: float) -> void:
	if GameState.combo <= 0:
		return
	GameState.comboT = maxf(0.0, GameState.comboT - dt)
	if GameState.comboT <= 0.0:
		if GameState.combo >= 3:
			_break_feedback("连击超时")
		GameState.combo = 0

static func on_hurt() -> void:
	if GameState.combo >= 3:
		_break_feedback("连击中断")
	GameState.combo = 0
	GameState.comboT = 0.0

static func _break_feedback(text: String) -> void:
	var p: Dictionary = GameState.player
	if not p.is_empty():
		Effects.world_text(p["x"], float(p["y"]) - 28.0, text, false, Color(1.0, 0.55, 0.60))
	AudioDirector.denied()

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
	GameState.combo += 1
	GameState.comboT = COMBO_WINDOW
	GameState.bestCombo = maxi(GameState.bestCombo, GameState.combo)
	if GameState.combo % 5 == 0:
		Effects.world_text(e["x"], float(e["y"]) - 20.0,
			"%d 连击 · %s" % [GameState.combo, grade()], true, Color(1.0, 0.84, 0.42))
		Effects.ring_wave(e["x"], e["y"], Color(1.0, 0.55, 0.30))
		AudioDirector.charge_up()
		_grant_milestone(e)
	if bool(e.get("crown", false)):
		var tr := String(e.get("trait", ""))
		if not tr.is_empty():
			Effects.world_text(e["x"], float(e["y"]) - 34.0,
				"精英 · " + EliteTraits.cn(tr), false, EliteTraits.color(tr))
		if tr == "splitter":
			EnemySystem.spawn_splitlings(e)
	if has_syn("chainreaction") and _blast_depth < 2:
		_blast_depth += 1
		var dmg := 6.0 * damage_mult()
		for o in GameState.enemies:
			if o.get("dead", false) or int(o["id"]) == int(e["id"]):
				continue
			if Rng.dist(e["x"], e["y"], o["x"], o["y"]) < 56.0:
				Combat.hit_enemy(o, dmg, Rng.ang_to(e["x"], e["y"], o["x"], o["y"]), false)
		Effects.burst(e["x"], e["y"], Color(1.0, 0.55, 0.25), 12, 110.0)
		Effects.ring_wave(e["x"], e["y"], Color(1.0, 0.55, 0.25))
		_blast_depth -= 1

static func _grant_milestone(e: Dictionary) -> void:
	var c := GameState.combo
	if c != 5 and c != 10 and c != 20:
		return
	var x := float(e["x"])
	var y := float(e["y"])
	var gained := ""
	if c == 5 or c == 20:
		GameState.draws.append({"id": GameState.next_id(), "kind": "red", "x": x, "y": y, "t": 0.0})
		gained = "心"
	if c == 10 or c == 20:
		GameState.pickups.append({"id": GameState.next_id(), "kind": "key", "x": x + 10.0, "y": y,
			"t": 0.0, "room": GameState.room})
		gained = "心 + 钥匙" if c == 20 else "钥匙"
	Effects.world_text(x, y - 32.0, "连击奖励 · " + gained, false, Color(0.62, 1.0, 0.62))
