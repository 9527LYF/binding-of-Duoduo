extends Node
## P2 运行时测试运行器（无头 Godot 场景）：
## --qa-suite=unit|scene|prop|boss|all
## 输出每项 [qa] PASS/FAIL <ID> <detail>，末行 [qa] SUMMARY suite=... passed=.. failed=..
## 仅用于测试，不参与正式游戏流程。

const Digest = preload("res://systems/digest.gd")
const CliRunner = preload("res://cli/cli_runner.gd")
const RunSession = preload("res://cli/run_session.gd")

var main: Node
var passed := 0
var failed := 0
var failures: Array = []
var suite := "all"
var out_path := ""

func _ready() -> void:
	for raw in OS.get_cmdline_user_args():
		var a := str(raw)
		if a.begins_with("--qa-suite="):
			suite = a.substr(11)
		elif a.begins_with("--qa-out="):
			out_path = a.substr(9)
	call_deferred("_run")

func _ok(id: String, cond: bool, detail: String = "") -> void:
	if cond:
		passed += 1
		print("[qa] PASS %s %s" % [id, detail])
	else:
		failed += 1
		failures.append("%s | %s" % [id, detail])
		print("[qa] FAIL %s %s" % [id, detail])

func _info(text: String) -> void:
	print("[qa] INFO %s" % text)

func _new_session(seed_value: int = 777, character: String = "duoduo", test_mode: bool = false) -> RefCounted:
	var s := RunSession.new()
	s.begin_script(main, seed_value, character, {}, {"record": false, "test_mode": test_mode})
	return s

func _to_play(s: RefCounted, max_ticks: int = 240) -> int:
	var n := 0
	while GameState.state != GameState.ST_PLAY and n < max_ticks:
		s.tick({})
		n += 1
	return n

func _room_signature() -> String:
	var rooms: Dictionary = GameState.world.get("rooms", {})
	var keys: Array = rooms.keys()
	keys.sort()
	var parts: Array = []
	for k in keys:
		var r: Dictionary = rooms[k]
		parts.append("%s:%s:%dx%d" % [str(k), str(r["type"]), DungeonGenerator.room_cols(r), DungeonGenerator.room_rows(r)])
	return "|".join(parts)

func _find_room(rtype: String) -> Dictionary:
	for r in GameState.world.get("rooms", {}).values():
		if String(r.get("type", "")) == rtype:
			return r
	return {}

func _finite(v: float) -> bool:
	return not is_nan(v) and not is_inf(v)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	await get_tree().process_frame
	Controls.set_script_mode()
	var suites: Array = ["unit", "scene", "prop", "boss"] if suite == "all" else [suite]
	for name in suites:
		match String(name):
			"unit":
				_suite_unit()
			"scene":
				_suite_scene()
			"prop":
				await _suite_prop()
			"boss":
				_suite_boss()
			"perf":
				_suite_perf()
			_: 
				_ok("SUITE", false, "unknown suite: %s" % name)
	_info("finished suite=%s passed=%d failed=%d" % [suite, passed, failed])
	for f in failures:
		print("[qa] DETAIL %s" % f)
	if not out_path.is_empty():
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_line(JSON.stringify({
				"suite": suite, "passed": passed, "failed": failed, "failures": failures,
			}))
			f.close()
	print("[qa] SUMMARY suite=%s passed=%d failed=%d" % [suite, passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

# ---------------------------------------------------------------- unit
func _suite_unit() -> void:
	# ---- RNG
	Rng.reset_run(12345)
	var g1 := [Rng.randf("generation"), Rng.randf("generation"), Rng.chance("generation", 0.5)]
	Rng.reset_run(12345)
	var g2 := [Rng.randf("generation"), Rng.randf("generation"), Rng.chance("generation", 0.5)]
	_ok("RNG-01", g1 == g2, "same seed -> same generation stream")
	Rng.reset_run(12345)
	var c1 := Rng.randf("combat")
	Rng.reset_run(12345)
	Rng.randf("generation")
	var c2 := Rng.randf("combat")
	_ok("RNG-02", is_equal_approx(c1, c2), "streams are independent")
	GameState.new_run("duoduo", 4242, {})
	var d0 := Digest.state_digest()
	Rng.churn_presentation(100)
	_ok("RNG-03", Digest.state_digest() == d0, "presentation churn does not affect digest")
	var stream_keys: Array = Rng.state_snapshot().keys()
	stream_keys.sort()
	_ok("RNG-04", stream_keys == ["combat", "generation", "loot"], str(stream_keys))

	# ---- GEN
	GameState.new_run("duoduo", 31337, {})
	var sig1 := _room_signature()
	GameState.new_run("duoduo", 31337, {})
	var sig2 := _room_signature()
	_ok("GEN-01", sig1 == sig2, "same seed floor signature identical")
	GameState.new_run("duoduo", 31338, {})
	_ok("GEN-02", _room_signature() != sig1, "different seed changes floor")
	GameState.new_run("duoduo", 31337, {})
	var has_start := false
	var has_boss := false
	for r in GameState.world["rooms"].values():
		if String(r["type"]) == "start":
			has_start = true
		elif String(r["type"]) == "boss":
			has_boss = true
	_ok("GEN-03", has_start and has_boss and not GameState.world["rooms"].is_empty(), "start+boss rooms exist")
	_new_session(31337)
	var audit1: Dictionary = CliRunner._audit_floor(1)
	_ok("GEN-04", (audit1["violations"] as Array).is_empty(), "audit violations=%d %s" % [(audit1["violations"] as Array).size(), str((audit1["violations"] as Array).slice(0, 1))])
	var audit_all_ok := true
	for fl in range(1, Config.MAX_FLOOR + 1):
		var wtypes := {}
		var world_now := DungeonGenerator.gen_floor(fl, {})
		for r in world_now["rooms"].values():
			wtypes[r["type"]] = true
		if not wtypes.has("boss"):
			audit_all_ok = false
	_ok("GEN-05", audit_all_ok, "every floor has boss room")

	# ---- CMB
	var s := _new_session(901)
	var p: Dictionary = GameState.player
	var e := EnemySystem.make_enemy("piglet", float(p["x"]) + 30.0, float(p["y"]))
	var hp0 := float(e["hp"])
	Combat.hit_enemy(e, 1.0, 0.0, false)
	_ok("CMB-01", float(e["hp"]) < hp0 and float(e["flash"]) > 0.0 and float(e["kbx"]) > 0.0,
		"hp %.2f->%.2f flash=%.2f kbx=%.1f" % [hp0, float(e["hp"]), float(e["flash"]), float(e["kbx"])])
	e = EnemySystem.make_enemy("piglet", 60.0, 60.0)
	e["ward"] = 1
	hp0 = float(e["hp"])
	Combat.hit_enemy(e, 2.0, 0.0, false)
	_ok("CMB-02", is_equal_approx(float(e["hp"]), hp0 - 1.0) and int(e["ward"]) == 0,
		"ward absorbs 50%%: hp %.2f -> %.2f" % [hp0, float(e["hp"])])
	e["dead"] = true
	var hp1 := float(e["hp"])
	Combat.hit_enemy(e, 2.0, 0.0, false)
	_ok("CMB-03", is_equal_approx(float(e["hp"]), hp1), "dead enemy ignores damage")
	s = _new_session(902)
	p = GameState.player
	e = EnemySystem.make_enemy("piglet", float(p["x"]) + 20.0, float(p["y"]))
	e["hp"] = 0.5
	GameState.enemies.append(e)
	var kills0 := GameState.kills
	Combat.hit_enemy(e, 5.0, 0.0, false)
	_ok("CMB-04", bool(e["dead"]) and GameState.kills == kills0 + 1, "kill_enemy via hit_enemy")
	s = _new_session(903)
	p = GameState.player
	p["invincible"] = 0.0
	p["shield"] = 0.0
	var hearts0 := float(p["hearts"])
	Combat.hurt_player(0.5)
	_ok("CMB-05", is_equal_approx(float(p["hearts"]), hearts0 - 0.5) and float(p["invincible"]) > 0.0,
		"hurt %.2f and iframe %.2f" % [float(p["hearts"]), float(p["invincible"])])
	var hearts1 := float(p["hearts"])
	Combat.hurt_player(0.5)
	_ok("CMB-06", is_equal_approx(float(p["hearts"]), hearts1), "invincible ignores second hit")
	p["invincible"] = 0.0
	p["shield"] = 1.0
	hearts1 = float(p["hearts"])
	Combat.hurt_player(1.0)
	_ok("CMB-07", is_equal_approx(float(p["hearts"]), hearts1) and float(p["shieldFlash"]) > 0.0, "shield blocks hit")
	p["shield"] = 0.0
	p["invincible"] = 0.0
	p["hearts"] = 0.5
	Combat.hurt_player(1.0)
	_ok("CMB-08", bool(p["dead"]), "lethal damage sets dead")

	# ---- HP / ITEM
	s = _new_session(904)
	p = GameState.player
	p["maxHearts"] = 3
	p["hearts"] = 1.0
	ItemEffects.add_max_heart(p, 1)
	_ok("HP-01", int(p["maxHearts"]) == 4 and is_equal_approx(float(p["hearts"]), 2.0),
		"maxHearts=%d hearts=%.1f" % [int(p["maxHearts"]), float(p["hearts"])])
	p["maxHearts"] = Config.MAX_HEARTS
	p["hearts"] = float(Config.MAX_HEARTS)
	ItemEffects.add_max_heart(p, 1)
	_ok("HP-02", int(p["maxHearts"]) == Config.MAX_HEARTS, "maxHearts cap=%d" % Config.MAX_HEARTS)
	p["hearts"] = 1.0
	GameState.equip_active(p, Items.by_id("potion"))
	p["activeReady"] = true
	ItemEffects.use_active(p)
	_ok("HP-03", is_equal_approx(float(p["hearts"]), 2.0) and not bool(p["activeReady"]), "potion heals 1 and consumes charge")
	p["hearts"] = float(p["maxHearts"])
	p["activeReady"] = true
	ItemEffects.use_active(p)
	_ok("HP-04", bool(p["activeReady"]) and is_equal_approx(float(p["hearts"]), float(p["maxHearts"])),
		"potion at full hp is not consumed")

	# ---- PICK
	s = _new_session(905)
	p = GameState.player
	p["coins"] = 0
	GameState.pickups.append({"id": GameState.next_id(), "kind": "coin", "x": p["x"], "y": p["y"], "t": 0.0})
	PickupSystem.collect_nearby(p, 1.0 / 60.0)
	_ok("PICK-01", int(p["coins"]) == 1 and GameState.pickups.is_empty(), "coin +1")
	p["keys"] = 0
	p["bombs"] = 0
	GameState.pickups.append({"id": GameState.next_id(), "kind": "key", "x": p["x"], "y": p["y"], "t": 0.0})
	GameState.pickups.append({"id": GameState.next_id(), "kind": "bomb", "x": p["x"], "y": p["y"], "t": 0.0})
	PickupSystem.collect_nearby(p, 1.0 / 60.0)
	_ok("PICK-02", int(p["keys"]) == 1 and int(p["bombs"]) == 1, "key+bomb collected")
	p["hearts"] = 1.0
	GameState.draws.append({"id": GameState.next_id(), "x": p["x"], "y": p["y"], "t": 0.0})
	PickupSystem.collect_nearby(p, 1.0 / 60.0)
	_ok("PICK-03", is_equal_approx(float(p["hearts"]), 2.0) and GameState.draws.is_empty(), "heart drop heals 1")
	var room: Dictionary = GameState.room
	var dmg0 := float(p["damage"])
	room["pedestals"] = [{"id": GameState.next_id(), "x": p["x"], "y": p["y"], "item": Items.by_id("dmg")}]
	PickupSystem.collect_nearby(p, 1.0 / 60.0)
	_ok("PICK-04", float(p["damage"]) > dmg0 and (room["pedestals"] as Array).is_empty(),
		"pedestal item applied: dmg %.2f -> %.2f" % [dmg0, float(p["damage"])])
	GameState.chests = [{"id": GameState.next_id(), "x": p["x"], "y": p["y"], "open": false, "locked": true,
		"item": Items.by_id("dmg"), "room": room}]
	p["keys"] = 0
	var taken0 := GameState.itemsTaken
	PickupSystem.open_chest(GameState.chests[0])
	_ok("PICK-05", not bool(GameState.chests[0]["open"]) and GameState.itemsTaken == taken0, "locked chest requires key")
	p["keys"] = 1
	PickupSystem.open_chest(GameState.chests[0])
	_ok("PICK-06", bool(GameState.chests[0]["open"]) and int(p["keys"]) == 0 and GameState.itemsTaken == taken0 + 1,
		"locked chest opens with key")
	GameState.room["shopItems"] = [{"id": GameState.next_id(), "x": p["x"], "y": p["y"],
		"item": Items.by_id("dmg"), "price": 5, "bought": false}]
	p["coins"] = 4
	PickupSystem.try_buy_shop_item(p)
	_ok("PICK-07", not bool(GameState.room["shopItems"][0]["bought"]) and int(p["coins"]) == 4, "shop rejects insufficient coins")
	p["coins"] = 10
	PickupSystem.try_buy_shop_item(p)
	_ok("PICK-08", bool(GameState.room["shopItems"][0]["bought"]) and int(p["coins"]) == 5, "shop purchase deducts price")
	GameState.equip_active(p, Items.by_id("mudspray"))
	p["activeCharge"] = 0.0
	p["activeReady"] = false
	ItemEffects.tick_active(p, 100.0)
	_ok("ITEM-01", bool(p["activeReady"]) and is_equal_approx(float(p["activeCharge"]), 1.0), "active item charge reaches ready")

	# ---- BUILD / CFG / CHAR / FLOW
	_ok("CFG-01", Config.GAME_VERSION != "" and Config.RULESET_VERSION == "ruleset-p1-2" and Config.TICK_RATE == 60,
		"%s / %s / %dHz" % [Config.GAME_VERSION, Config.RULESET_VERSION, Config.TICK_RATE])
	_ok("CHAR-01", Characters.count() == 3 and String(Characters.by_id("duoduo")["id"]) == "duoduo"
		and String(Characters.by_id("landou")["id"]) == "landou"
		and String(Characters.by_id("juanjuan")["id"]) == "juanjuan", "3 characters")
	var snap := {"a": 1.23456, "b": 0.00002, "z": [3.14159]}
	var cj1 := Digest.canonical_json(snap)
	var cj2 := Digest.canonical_json(snap)
	_ok("BUILD-01", cj1 == cj2 and cj1.contains("\"a\":1.2346") and cj1.contains("\"b\":0"), "canonical rounding stable")
	GameState.new_run("duoduo", 111, {})
	var first: Dictionary = GameState.roll_item("test")
	_ok("BUILD-02", String(first["id"]) == String(Items.DEFS[Items.DEFS.size() - 1]["id"]),
		"roll_item keeps legacy reverse order: %s" % String(first["id"]))
	for i in range(Items.DEFS.size()):
		GameState.roll_item("test")
	var fallback: Dictionary = GameState.roll_item("test")
	_ok("BUILD-03", String(fallback["id"]) == "dmg", "exhausted pool falls back to dmg")
	GameState.new_run("duoduo", 111, {})
	GameState.kills = 5
	GameState.combo = 4
	GameState.enemies.append({"id": 999})
	GameState.new_run("duoduo", 111, {})
	_ok("FLOW-01", GameState.kills == 0 and GameState.combo == 0 and GameState.enemies.is_empty()
		and String(GameState.player["id"]) == "duoduo" and not GameState.world.is_empty(), "new_run resets run state")
	var fl0 := GameState.floor
	GameState.goto_next_floor()
	_ok("FLOW-02", GameState.floor == fl0 + 1 and not GameState.world.is_empty() and GameState.room.is_empty(),
		"goto_next_floor -> floor %d" % GameState.floor)

# ---------------------------------------------------------------- scene
func _suite_scene() -> void:
	# 进房/锁门/清房
	var s := _new_session(1201)
	var start_room: Dictionary = GameState.room
	_ok("SCENE-01", not start_room.is_empty() and String(start_room["type"]) == "start", "start room entered")
	var combat_room := _find_room("combat")
	if not combat_room.is_empty():
		main._enter_room(combat_room, "w")
		_ok("SCENE-02", GameState.room == combat_room and bool(combat_room["locked"]) and GameState.doorPhase == "in",
			"combat room locked=%s enemies=%d" % [str(combat_room["locked"]), (combat_room["enemies"] as Array).size()])
		main._unlock_room(combat_room)
		_ok("SCENE-03", not bool(combat_room["locked"]) and bool(combat_room["cleared"])
			and is_equal_approx(float(combat_room["unlockT"]), Config.DOOR_UNLOCK_T), "unlock_room clears lock with door timer")
	else:
		_ok("SCENE-02", false, "no combat room generated")
		_ok("SCENE-03", false, "no combat room generated")

	# 连击与评级
	s = _new_session(1202)
	Depth.reset_run()
	GameState.bestCombo = 0
	GameState.combo = 0
	GameState.comboT = 0.0
	var p: Dictionary = GameState.player
	for i in range(4):
		Depth.on_kill(EnemySystem.make_enemy("piglet", float(p["x"]) + 10.0, float(p["y"])))
	_ok("SCENE-04", GameState.bestCombo >= 4 and Depth.grade() != "D", "combo=%d grade=%s" % [GameState.bestCombo, Depth.grade()])

	# Boss 核心周期：破核 -> 虚弱双倍 -> 重建
	s = _new_session(1203)
	var boss_room := _find_room("boss")
	if not boss_room.is_empty():
		main._enter_room(boss_room, "w")
		var boss: Dictionary = {}
		for e2 in GameState.enemies:
			if Enemies.is_boss(String(e2["name"])):
				boss = e2
		var ok_core := not boss.is_empty() and bool(boss["coreActive"]) and float(boss["coreHp"]) > 0.0
		_ok("SCENE-05", ok_core, "boss has active core")
		if ok_core:
			var core_hp := float(boss["coreHp"])
			Combat.hit_enemy(boss, core_hp, 0.0, false)
			_ok("SCENE-06", not bool(boss["coreActive"]) and float(boss["weakT"]) > 0.0 and float(boss["coreRespawnT"]) > 0.0,
				"core broken: weakT=%.2f respawnT=%.2f" % [float(boss["weakT"]), float(boss["coreRespawnT"])])
			var hp_before := float(boss["hp"])
			Combat.hit_enemy(boss, 2.0, 0.0, false)
			_ok("SCENE-07", is_equal_approx(hp_before - float(boss["hp"]), 4.0), "weak state doubles damage: %.2f" % (hp_before - float(boss["hp"])))
			boss["weakT"] = 0.0
			boss["coreRespawnT"] = 0.01
			EnemySystem._update_boss(boss, 0.02, GameState.player)
			_ok("SCENE-08", bool(boss["coreActive"]) and is_equal_approx(float(boss["coreHp"]), float(boss["coreMaxHp"])),
				"core respawns with full coreHp")
	else:
		for id in ["SCENE-05", "SCENE-06", "SCENE-07", "SCENE-08"]:
			_ok(id, false, "no boss room generated")

	# 过门两段转换
	s = _new_session(1204)
	var room0: Dictionary = GameState.room
	var neighbor: Dictionary = {}
	var dir_used := ""
	for dname in DungeonGenerator.DIRS.keys():
		if not bool(room0["doors"].get(dname, false)):
			continue
		var np: Vector2i = Vector2i(int(room0["gx"]), int(room0["gy"])) + DungeonGenerator.DIRS[dname]
		var nk := DungeonGenerator.key(np.x, np.y)
		if GameState.world["rooms"].has(nk):
			neighbor = GameState.world["rooms"][nk]
			dir_used = String(dname)
			break
	if not neighbor.is_empty():
		main._begin_room_transition(neighbor, dir_used)
		var started := GameState.doorPhase == "out" and not GameState.nextRoomEnter.is_empty()
		var guard := 0
		while GameState.room != neighbor and guard < 120:
			s.tick({})
			guard += 1
		var guard2 := 0
		while (GameState.doorT > 0.0 or GameState.nextRoomEnter.size() > 0) and guard2 < 240:
			s.tick({})
			guard2 += 1
		_ok("SCENE-09", started and GameState.room == neighbor and GameState.doorT <= 0.0 and GameState.doorPhase == "in",
			"door transition dir=%s ticks=%d" % [dir_used, guard + guard2])
	else:
		_ok("SCENE-09", false, "no neighbor room for door transition")

	# 死亡后确认重开（新一局清理）
	s = _new_session(1205)
	_to_play(s, 120)
	GameState.kills = 3
	GameState.combo = 2
	GameState.set_state(GameState.ST_DEATH)
	s.tick({"confirm": true})
	_ok("SCENE-10", GameState.state == GameState.ST_FLOOR and GameState.kills == 0 and GameState.combo == 0,
		"restart after death: state=%s tick=%d" % [GameState.state, GameState.tick])

	# 第 3 层 Boss 击破 → 出口 → 通关
	s = _new_session(1206)
	GameState.floor = Config.MAX_FLOOR
	GameState.start_floor()
	main._sync_world()
	_to_play(s, 240)
	var boss_room3 := _find_room("boss")
	if not boss_room3.is_empty():
		main._enter_room(boss_room3, "w")
		GameState.doorT = 0.0
		GameState.doorPhase = ""
		for e3 in GameState.enemies:
			Combat.kill_enemy(e3)
		var exit_ok := bool(boss_room3.get("exit", false)) and bool(boss_room3.get("victory", false))
		var p2: Dictionary = GameState.player
		p2["x"] = float(boss_room3["exitX"])
		p2["y"] = float(boss_room3["exitY"])
		PickupSystem.collect_nearby(p2, 1.0 / 60.0)
		_ok("SCENE-11", exit_ok and GameState.state == GameState.ST_WIN,
			"victory exit on floor %d -> state=%s" % [Config.MAX_FLOOR, GameState.state])
	else:
		_ok("SCENE-11", false, "no floor3 boss room")

# ---------------------------------------------------------------- prop (500 seeds)
func _suite_prop() -> void:
	var seeds_count := 500
	var arg_seeds := ""
	for raw in OS.get_cmdline_user_args():
		var a := str(raw)
		if a.begins_with("--qa-seeds="):
			arg_seeds = a.substr(11)
	if not arg_seeds.is_empty():
		seeds_count = maxi(1, int(arg_seeds))
	var floors := 0
	var violations := 0
	var nonfinite := 0
	var negative := 0
	var pool_bad := 0
	var first_violation := ""
	var jsonl_path := ""
	for raw in OS.get_cmdline_user_args():
		var a := str(raw)
		if a.begins_with("--qa-prop-out="):
			jsonl_path = a.substr(14)
	var rows: Array = []
	for seed_value in range(1, seeds_count + 1):
		GameState.new_run("duoduo", seed_value, {})
		var p: Dictionary = GameState.player
		var p_bad := false
		for key in ["hearts", "maxHearts", "damage", "shotSpeed", "fireCd", "moveSpeed", "x", "y", "range", "invincible", "shield"]:
			var v := float(p.get(key, 0.0))
			if not _finite(v):
				p_bad = true
			if key in ["hearts", "maxHearts", "shield", "invincible"] and v < 0.0:
				p_bad = true
		if p_bad:
			negative += 1
		for key in ["coins", "bombs", "keys"]:
			if int(p.get(key, 0)) < 0:
				negative += 1
				p_bad = true
		var snap := Digest.state_snapshot()
		var json := Digest.canonical_json(snap)
		var has_nonfinite := json.contains("__nonfinite__") or json.contains("nan") or json.contains("inf")
		if has_nonfinite:
			nonfinite += 1
		var items: Array = GameState.items
		var valid_ids := Items.all_ids()
		var ids_seen := {}
		var pool_ok := items.size() == Items.DEFS.size()
		for it in items:
			var iid := String(it.get("id", ""))
			if not valid_ids.has(iid) or ids_seen.has(iid):
				pool_ok = false
			ids_seen[iid] = true
		if not pool_ok:
			pool_bad += 1
		var seed_floors: Array = []
		var seed_violations := 0
		for fl in range(1, Config.MAX_FLOOR + 1):
			var af: Dictionary = CliRunner._audit_floor(fl)
			var vlist: Array = af["violations"]
			floors += 1
			violations += vlist.size()
			seed_violations += vlist.size()
			if not vlist.is_empty() and first_violation.is_empty():
				first_violation = "seed=%d floor=%d %s" % [seed_value, fl, str(vlist[0])]
			seed_floors.append({"floor": fl, "rooms": int(af["rooms"]), "violations": vlist.size(),
				"branchExtra": int(af["branchExtra"])})
			if fl < Config.MAX_FLOOR:
				GameState.goto_next_floor()
		rows.append({"seed": seed_value, "nonfinite": has_nonfinite, "negative": p_bad,
			"poolBad": not pool_ok, "violations": seed_violations, "floors": seed_floors})
	if not jsonl_path.is_empty():
		var f := FileAccess.open(jsonl_path, FileAccess.WRITE)
		if f != null:
			for row in rows:
				f.store_line(JSON.stringify(row))
			f.close()
	_ok("PROP-01", seeds_count == 500 or arg_seeds != "", "seeds=%d" % seeds_count)
	_ok("PROP-02", violations == 0, "floors=%d violations=%d %s" % [floors, violations, first_violation])
	_ok("PROP-03", nonfinite == 0, "nonfinite snapshots=%d" % nonfinite)
	_ok("PROP-04", negative == 0, "negative/invalid player resources=%d" % negative)
	_ok("PROP-05", pool_bad == 0, "invalid item pools=%d" % pool_bad)

# ---------------------------------------------------------------- perf (logic baseline)
func _suite_perf() -> void:
	var t0 := Time.get_ticks_usec()
	for i in range(100):
		DungeonGenerator.gen_floor(1 + (i % Config.MAX_FLOOR), {})
	var gen_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var s := _new_session(20261222, "duoduo", false)
	_to_play(s, 240)
	var t1 := Time.get_ticks_usec()
	for i in range(600):
		var actions := {}
		if i % 120 < 60:
			actions["aim_right"] = true
			actions["move_down"] = true
		else:
			actions["aim_up"] = true
			actions["move_right"] = true
		if i % 90 == 0:
			actions["rage"] = true
		s.tick(actions)
	var sim_ms := float(Time.get_ticks_usec() - t1) / 1000.0
	var t2 := Time.get_ticks_usec()
	for i in range(50):
		GameState.new_run("duoduo", 2000 + i, {})
	var newrun_ms := float(Time.get_ticks_usec() - t2) / 1000.0
	var payload := {
		"generate_100_ms": snappedf(gen_ms, 0.1),
		"sim_600_ms": snappedf(sim_ms, 0.1),
		"newrun_50_ms": snappedf(newrun_ms, 0.1),
		"godot": Engine.get_version_info().get("string", ""),
	}
	print("[perf] " + JSON.stringify(payload))
	_ok("PERF-01", gen_ms < 8000.0, "generate_100_ms=%.1f (threshold < 8000)" % gen_ms)
	_ok("PERF-02", sim_ms < 8000.0, "sim_600_ms=%.1f (threshold < 8000)" % sim_ms)
	_ok("PERF-03", newrun_ms < 8000.0, "newrun_50_ms=%.1f (threshold < 8000)" % newrun_ms)

# ---------------------------------------------------------------- boss flow
func _boss_actions(aim_dx: float, aim_dy: float, guard: int) -> Dictionary:
	var a := {}
	if aim_dx < -1.0:
		a["aim_left"] = true
	elif aim_dx > 1.0:
		a["aim_right"] = true
	if aim_dy < -1.0:
		a["aim_up"] = true
	elif aim_dy > 1.0:
		a["aim_down"] = true
	# 简单走位：远离子弹与 Boss 的横向拉扯（每 90 tick 换一次纵向方向）
	var phase := int(guard / 90) % 2
	if aim_dx > 0.0:
		a["move_left"] = true
	else:
		a["move_right"] = true
	if phase == 0:
		a["move_up"] = true
	else:
		a["move_down"] = true
	return a

func _suite_boss() -> void:
	var s := _new_session(20261222, "duoduo", true)
	GameState.floor = Config.MAX_FLOOR
	GameState.start_floor()
	main._sync_world()
	_to_play(s, 240)
	var boss_room := _find_room("boss")
	if boss_room.is_empty():
		_ok("BOSS-01", false, "no boss room")
		return
	main._enter_room(boss_room, "w")
	GameState.doorT = 0.0
	GameState.doorPhase = ""
	var boss: Dictionary = {}
	for e in GameState.enemies:
		if Enemies.is_boss(String(e["name"])):
			boss = e
	if boss.is_empty():
		_ok("BOSS-01", false, "boss enemy missing")
		return
	var boss_name := String(boss["name"])
	var kills0 := GameState.kills
	var saw_phase2 := false
	var saw_telegraph := false
	var ticks := 0
	var max_ticks := 5400
	var p: Dictionary = GameState.player
	while ticks < max_ticks and not bool(boss.get("dead", false)) and not bool(p.get("dead", false)):
		var dx := float(boss["x"]) - float(p["x"])
		var dy := float(boss["y"]) - float(p["y"])
		s.tick(_boss_actions(dx, dy, ticks))
		if bool(boss.get("phase2", false)):
			saw_phase2 = true
		if bool(boss.get("telegraph", false)):
			saw_telegraph = true
		ticks += 1
	_ok("BOSS-01", bool(boss.get("dead", false)), "boss=%s killed ticks=%d kills=%d pdead=%s php=%.1f" % [
		boss_name, ticks, GameState.kills, str(p.get("dead", false)), float(p["hearts"])])
	_ok("BOSS-02", saw_phase2, "phase2 observed=%s" % str(saw_phase2))
	_ok("BOSS-03", saw_telegraph, "telegraph observed=%s" % str(saw_telegraph))
	_ok("BOSS-04", GameState.kills >= kills0 + 1, "kill count incremented: %d -> %d" % [kills0, GameState.kills])
	_ok("BOSS-05", bool(boss_room.get("exit", false)) and bool(boss_room.get("cleared", false)),
		"exit=%s cleared=%s" % [str(boss_room.get("exit", false)), str(boss_room.get("cleared", false))])
	if bool(boss.get("dead", false)):
		# 清完残余小怪（Boss3 召唤物；kill_enemy 已批量击杀，保险起见再清一次）
		for e in GameState.enemies:
			if not bool(e.get("dead", false)):
				Combat.kill_enemy(e)
		GameState.add_shake(0.0)
		p["x"] = float(boss_room["exitX"])
		p["y"] = float(boss_room["exitY"])
		var guard := 0
		while GameState.state != GameState.ST_WIN and guard < 30:
			s.tick({})
			guard += 1
		_ok("BOSS-06", GameState.state == GameState.ST_WIN, "exit -> state=%s ticks=%d" % [GameState.state, ticks + guard])
	else:
		_ok("BOSS-06", false, "boss not killed; state=%s" % GameState.state)
