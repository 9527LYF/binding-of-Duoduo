extends Node
## P2 运行时测试运行器（无头 Godot 场景）：
## --qa-suite=unit|scene|prop|boss|all
## 输出每项 [qa] PASS/FAIL <ID> <detail>，末行 [qa] SUMMARY suite=... passed=.. failed=..
## 仅用于测试，不参与正式游戏流程。

const Digest = preload("res://systems/digest.gd")
const CliRunner = preload("res://cli/cli_runner.gd")
const RunSession = preload("res://cli/run_session.gd")
const Bots = preload("res://cli/bots.gd")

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
	p["soulHp"] = 0
	var red0 := int(p["redHp"])
	Combat.hurt_player(1)
	_ok("CMB-05", int(p["redHp"]) == red0 - 1 and float(p["invincible"]) > 0.0,
		"hurt 1 half: redHp %d -> %d iframe %.2f" % [red0, int(p["redHp"]), float(p["invincible"])])
	var red1 := int(p["redHp"])
	Combat.hurt_player(1)
	_ok("CMB-06", int(p["redHp"]) == red1, "invincible ignores second hit")
	p["invincible"] = 0.0
	p["shield"] = 1.0
	red1 = int(p["redHp"])
	Combat.hurt_player(1)
	_ok("CMB-07", int(p["redHp"]) == red1 and float(p["shieldFlash"]) > 0.0, "shield blocks hit")
	p["shield"] = 0.0
	p["invincible"] = 0.0
	p["soulHp"] = 0
	p["redHp"] = 1
	Combat.hurt_player(1)
	_ok("CMB-08", bool(p["dead"]) and int(p["redHp"]) == 0, "lethal half-heart damage sets dead")

	# ---- HP / ITEM / 半心模型
	s = _new_session(904)
	p = GameState.player
	p["redContainers"] = 6
	p["redHp"] = 2
	ItemEffects.add_max_heart(p, 1)
	_ok("HP-01", int(p["redContainers"]) == 8 and int(p["redHp"]) == 4,
		"redContainers=%d redHp=%d (half units)" % [int(p["redContainers"]), int(p["redHp"])])
	p["redContainers"] = Config.MAX_RED_HALF
	p["redHp"] = Config.MAX_RED_HALF
	ItemEffects.add_max_heart(p, 1)
	_ok("HP-02", int(p["redContainers"]) == Config.MAX_RED_HALF, "redContainers cap=%d half" % Config.MAX_RED_HALF)
	p["redHp"] = 2
	GameState.equip_active(p, Items.by_id("potion"))
	p["activeReady"] = true
	ItemEffects.use_active(p)
	_ok("HP-03", int(p["redHp"]) == 4 and not bool(p["activeReady"]), "potion heals 2 half (1 heart) and consumes charge")
	p["redHp"] = int(p["redContainers"])
	p["activeReady"] = true
	ItemEffects.use_active(p)
	_ok("HP-04", bool(p["activeReady"]) and int(p["redHp"]) == int(p["redContainers"]),
		"potion at full red hp is not consumed")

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
	p["redHp"] = 2
	GameState.draws.append({"id": GameState.next_id(), "kind": "red", "x": p["x"], "y": p["y"], "t": 0.0})
	PickupSystem.collect_nearby(p, 1.0 / 60.0)
	_ok("PICK-03", int(p["redHp"]) == 4 and GameState.draws.is_empty(), "red heart drop heals 2 half")
	var room: Dictionary = GameState.room
	var dmg0 := float(p["damage"])
	room["pedestals"] = [{"id": GameState.next_id(), "x": p["x"], "y": p["y"], "item": Items.by_id("dmg")}]
	PickupSystem.collect_nearby(p, 1.0 / 60.0)
	_ok("PICK-04", float(p["damage"]) > dmg0 and (room["pedestals"] as Array).is_empty(),
		"pedestal item applied: dmg %.2f -> %.2f" % [dmg0, float(p["damage"])])
	GameState.chests = [{"id": GameState.next_id(), "x": p["x"], "y": p["y"], "open": false, "locked": true,
		"item": Items.by_id("speed"), "room": room}]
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
	_ok("CFG-01", Config.GAME_VERSION == "0.8.3" and Config.RULESET_VERSION == "ruleset-p6-4"
		and Config.CONTENT_VERSION == "content-p6-4" and Config.TICK_RATE == 60,
		"%s / %s / %s / %dHz" % [Config.GAME_VERSION, Config.RULESET_VERSION, Config.CONTENT_VERSION, Config.TICK_RATE])
	_ok("CHAR-01", Characters.count() == 4 and String(Characters.by_id("duoduo")["id"]) == "duoduo"
		and String(Characters.by_id("landou")["id"]) == "landou"
		and String(Characters.by_id("juanjuan")["id"]) == "juanjuan"
		and String(Characters.by_id("tangtang")["id"]) == "tangtang"
		and Characters.is_hidden("tangtang") and Characters.base_ids().size() == 3, "4 characters (3 base + hidden)")
	var snap := {"a": 1.23456, "b": 0.00002, "z": [3.14159]}
	var cj1 := Digest.canonical_json(snap)
	var cj2 := Digest.canonical_json(snap)
	var snap_gd := Digest.SNAPSHOT_VERSION == "snapshot-v6" and Digest.DIGEST_VERSION == "digest-v6"
	_ok("BUILD-01", cj1 == cj2 and cj1.contains("\"a\":1.2346") and cj1.contains("\"b\":0") and snap_gd, "canonical rounding stable; snapshot-v5/digest-v5")
	GameState.new_run("duoduo", 111, {})
	var pool_seen := {}
	var pool_ok := true
	var run_pool_set := {}
	for rp in GameState.run_pool:
		run_pool_set[String(rp)] = true
	var only_run_pool := true
	for i in range(Config.RUN_POOL_SIZE):
		var it: Dictionary = GameState.roll_item("item")
		var iid := String(it["id"])
		if not run_pool_set.has(iid):
			only_run_pool = false
		if pool_seen.has(iid):
			pool_ok = false
		pool_seen[iid] = true
		GameState.mark_item_used(iid)   # ruleset-p3-2：真正获得时才从不放回池移除
	_ok("BUILD-02", pool_ok and only_run_pool and pool_seen.size() == Config.RUN_POOL_SIZE \
		and (GameState.run_pool as Array).size() == Config.RUN_POOL_SIZE and int(GameState.poolExhausted) == 0,
		"run pool %d items; draws exhaust exactly run pool without replacement: %d" % [int(Config.RUN_POOL_SIZE), pool_seen.size()])
	# P6：全部本局池道具获得后，可叠加被动允许重复出现（不再直接只出余烬）
	var stk_dup_it: Dictionary = GameState.roll_item("item")
	var stk_dup_id := String(stk_dup_it.get("id", ""))
	var stk_dup_ok: bool = stk_dup_id != "fallback" and (GameState.run_pool as Array).has(stk_dup_id) 		and bool(Items.by_id(stk_dup_id).get("stack", false)) and int(GameState.poolExhausted) == 0
	GameState.new_run("duoduo", 112, {})
	var stk_p: Dictionary = GameState.player
	stk_p["owned"] = {"dmg": true}
	stk_p["itemStacks"] = {"dmg": 1}
	BuildResolver.resolve(stk_p)
	var stk_dmg1 := float(stk_p["damage"])
	ItemEffects.apply_item(stk_p, Items.by_id("dmg"), true)
	var stk_stack_ok: bool = int((stk_p["itemStacks"] as Dictionary).get("dmg", 0)) == 2 		and is_equal_approx(float(stk_p["damage"]), stk_dmg1 + 1.2)
	stk_p["owned"]["triple"] = true
	stk_p["itemStacks"]["triple"] = 1
	BuildResolver.resolve(stk_p)
	var stk_ms1 := int(stk_p["multishot"])
	ItemEffects.apply_item(stk_p, Items.by_id("triple"), true)
	var stk_unique_ok: bool = int(stk_p["multishot"]) == stk_ms1 		and int((stk_p["itemStacks"] as Dictionary).get("triple", 1)) == 1
	# 没有任何可叠加候选时才降级余烬
	GameState.new_run("duoduo", 113, {})
	GameState.run_pool = []
	GameState.items = [{"id": "triple", "_used": true}]
	var stk_fallback: Dictionary = GameState.roll_item("item")
	_ok("BUILD-03", stk_dup_ok and stk_stack_ok and stk_unique_ok and String(stk_fallback["id"]) == "fallback" 		and int(GameState.poolExhausted) == 1,
		"all owned -> duplicate stackable %s; dmg stack 1.7→2.9; unique triple not stacked; no stackable -> fallback=%s poolExhausted=%d" % [
			stk_dup_id, String(stk_fallback["id"]), int(GameState.poolExhausted)])
	GameState.new_run("duoduo", 111, {})
	GameState.kills = 5
	GameState.enemies.append({"id": 999})
	GameState.new_run("duoduo", 111, {})
	_ok("FLOW-01", GameState.kills == 0 and GameState.enemies.is_empty()
		and String(GameState.player["id"]) == "duoduo" and not GameState.world.is_empty(), "new_run resets run state")
	var fl0 := GameState.floor
	GameState.goto_next_floor()
	_ok("FLOW-02", GameState.floor == fl0 + 1 and not GameState.world.is_empty() and GameState.room.is_empty(),
		"goto_next_floor -> floor %d" % GameState.floor)

	# ================= P3-S：池 / 协同 / 构筑 / 半心 / 商店 / 挑战 / 交易 / Boss =================
	# ---- 权重池骨架
	var pools_ok: bool = ItemPools.is_valid_pool("treasure") and ItemPools.is_valid_pool("shop")
	pools_ok = pools_ok and ItemPools.is_valid_pool("boss") and ItemPools.is_valid_pool("deal")
	pools_ok = pools_ok and ItemPools.is_valid_pool("deal_devil") and ItemPools.is_valid_pool("deal_angel")
	pools_ok = pools_ok and ItemPools.is_valid_pool("risk")
	pools_ok = pools_ok and ItemPools.members("deal_devil").size() >= 2 and ItemPools.members("deal_angel").size() >= 2 and ItemPools.members("risk").size() >= 1
	var every_in_pool: bool = true
	for d in Items.DEFS:
		var has_pool := false
		for pid in d.get("pools", []):
			if ["treasure", "shop", "boss", "deal_devil", "deal_angel", "risk"].has(String(pid)):
				has_pool = true
		if not has_pool:
			every_in_pool = false
	var active_cnt := Items.active_ids().size()
	_ok("P3-POOL-01", pools_ok and every_in_pool and active_cnt == 17 and Items.DEFS.size() == 85,
		"5 池可解析（deal 含 devil/angel）；85 件池道具/17 主动；每件至少属 1 池")

	var nw: Dictionary = ItemPools.normalized_weights("treasure")
	var nw_sum := 0.0
	var w_common := 0.0
	var w_epic := 0.0
	for wid in nw.keys():
		nw_sum += float(nw[wid])
		match String(Items.by_id(String(wid))["tier"]):
			"common": w_common += float(nw[wid])
			"epic": w_epic += float(nw[wid])
	var boss_members: Array = ItemPools.members("boss")
	var boss_no_common := true
	for bd in boss_members:
		if String(bd["tier"]) == "common":
			boss_no_common = false
	var devil_ok: bool = true
	for dd in ItemPools.members("deal_devil"):
		if not (dd.get("pools", []) as Array).has("deal_devil"):
			devil_ok = false
	_ok("P3-POOL-02", is_equal_approx(nw_sum, 1.0) and w_common > w_epic and boss_no_common and devil_ok,
		"归一化和=%.4f 普通权重 %.2f > 史诗 %.2f；boss 池无普通、devil 成员合法" % [nw_sum, w_common, w_epic])

	var idx_lo := ItemPools.weighted_index("boss", boss_members, 0.0)
	var idx_hi := ItemPools.weighted_index("boss", boss_members, 0.999999)
	GameState.new_run("duoduo", 7013, {})
	var devil_ids: Array = ItemPools.member_ids("deal_devil")
	for did in devil_ids:
		GameState.mark_item_used(String(did))
	var borrow: Dictionary = GameState.roll_item("deal_devil")
	var borrow_ok: bool = String(borrow.get("id", "")) != "fallback" \
		and not devil_ids.has(String(borrow.get("id", ""))) and int(GameState.poolExhausted) == 0
	_ok("P3-POOL-03", idx_lo == 0 and idx_hi == boss_members.size() - 1 and borrow_ok,
		"轮盘边界: r=0 -> 0, r->1 -> %d；devil 子池成员均已被拿后借用全局未用池（%s，非余烬）" % [idx_hi, String(borrow.get("id", ""))])

	# ---- 16 协同
	var s3 := _new_session(7001)
	var p3: Dictionary = GameState.player
	var syn_all_ok: bool = true
	for d in Synergies.DEFS:
		p3["owned"] = {}
		for nid in d["need"]:
			p3["owned"][String(nid)] = true
		BuildResolver.resolve(p3)
		if not Synergies.has_syn(p3, String(d["key"])):
			syn_all_ok = false
	_ok("P3-SYN-01", Synergies.DEFS.size() == 36 and syn_all_ok and Sets.count(p3) == Sets.count(p3),
		"36 组协同逐组仅凭 need 即可激活（顺序无关/只走 BuildResolver）")

	# 旧 18 件对照（数值按原规则迁移到半心/整数口径）
	p3["owned"] = {"dmg": true, "rate": true}
	BuildResolver.resolve(p3)
	var old_a: bool = is_equal_approx(float(p3["damage"]), 2.9) and is_equal_approx(float(p3["fireCd"]), 0.40 * 0.75) \
		and bool(p3["pierce"]) and is_equal_approx(float(p3["synDmgMult"]), 1.2)
	p3["owned"] = {"glass": true, "dmg": true}
	BuildResolver.resolve(p3)
	var old_b: bool = is_equal_approx(float(p3["damage"]), 4.35) and is_equal_approx(float(p3["plusDmg"]), 1.8) and bool(p3["glass"])
	p3["owned"] = {"rate": true, "speed": true}
	BuildResolver.resolve(p3)
	var old_c: bool = is_equal_approx(float(p3["fireCd"]), 0.40 * 0.75 * 0.8) and is_equal_approx(float(p3["moveSpeed"]), 184.0) \
		and is_equal_approx(float(p3["shotSpeed"]), 360.0)
	p3["owned"] = {"triple": true, "bounce": true}
	BuildResolver.resolve(p3)
	var old_d: bool = int(p3["multishot"]) == 5 and int(p3["synBounces"]) == 2
	p3["owned"] = {"freeze": true, "homing": true}
	BuildResolver.resolve(p3)
	var old_e: bool = is_equal_approx(float(p3["freezeChance"]), 0.36) and bool(p3["homing"])
	_ok("P3-SYN-02", old_a and old_b and old_c and old_d and old_e,
		"旧 18 件对照：shred/glasscannon/overclock/volley/frostbite 数值与旧版一致")

	# ---- 1 套装
	p3["owned"] = {"mudspray": true, "bounce": true}
	var si1: Dictionary = BuildResolver.resolve(p3)
	var set_before: bool = (p3["sets"] as Dictionary).is_empty() and not bool(p3["setSticky"])
	p3["owned"]["sprout"] = true
	var si2: Dictionary = BuildResolver.resolve(p3)
	var set_after: bool = Sets.has_set(p3, "sticky_family") and (si2["newSets"] as Array).has("sticky_family") \
		and bool(p3["setSticky"]) and is_equal_approx(float(p3["synDmgMult"]), 1.15)
	var dm1 := float(p3["synDmgMult"])
	var si3: Dictionary = BuildResolver.resolve(p3)
	var set_idem: bool = (si3["newSets"] as Array).is_empty() and is_equal_approx(float(p3["synDmgMult"]), dm1)
	p3["owned"].erase("sprout")
	BuildResolver.resolve(p3)
	var set_off: bool = (p3["sets"] as Dictionary).is_empty() and not bool(p3["setSticky"])
	_ok("P3-SET-01", Sets.DEFS.size() == 6 and Sets.pieces_of("sticky_family").size() == 3 and set_before and set_after and set_idem and set_off,
		"5 套装；黏黏家族 3 件：未齐不触发/集齐幂等/移件关闭，newSets=%s" % str(si2["newSets"]))

	# ---- 构筑顺序无关 + 应用道具（容器收益）
	var s4 := _new_session(7002)
	var p4: Dictionary = GameState.player
	var order_a := ["dmg", "rate", "freeze", "homing", "triple", "bounce", "speed"]
	var order_b := ["speed", "bounce", "triple", "homing", "freeze", "rate", "dmg"]
	p4["owned"] = {}
	for oid in order_a:
		p4["owned"][oid] = true
	BuildResolver.resolve(p4)
	var sig_a := [float(p4["damage"]), float(p4["fireCd"]), float(p4["shotSpeed"]), float(p4["moveSpeed"]),
		int(p4["multishot"]), float(p4["freezeChance"]), float(p4["synDmgMult"]), int(p4["synBounces"]), bool(p4["pierce"])]
	p4["owned"] = {}
	for oid in order_b:
		p4["owned"][oid] = true
	BuildResolver.resolve(p4)
	var sig_b := [float(p4["damage"]), float(p4["fireCd"]), float(p4["shotSpeed"]), float(p4["moveSpeed"]),
		int(p4["multishot"]), float(p4["freezeChance"]), float(p4["synDmgMult"]), int(p4["synBounces"]), bool(p4["pierce"])]
	ItemEffects.apply_item(p4, Items.by_id("heartup"), true)
	var hu_ok: bool = int(p4["redContainers"]) == 8 and int(p4["redHp"]) == 8
	var taken_before_dup := int(GameState.itemsTaken)
	ItemEffects.apply_item(p4, Items.by_id("heartup"), true)
	var dup_ok: bool = int(p4["redContainers"]) == 8 and int(GameState.itemsTaken) == taken_before_dup
	_ok("P3-BUILD-01", str(sig_a) == str(sig_b) and hu_ok and dup_ok,
		"A/B 两种拾取顺序派生值完全一致；heartup +2 半格容器并回 2 半格红心；重复拾取幂等")

	# ---- hooks 与预算
	var s5 := _new_session(7003)
	var p5: Dictionary = GameState.player
	p5["owned"] = {"lifesteal": true}
	BuildResolver.resolve(p5)
	p5["redHp"] = 2
	p5["soulHp"] = 0
	BuildResolver.dispatch(p5, "on_kill", {"enemy": {"id": -1, "x": 0.0, "y": 0.0}})
	var hook_heal: bool = int(p5["redHp"]) == 3
	p5["owned"] = {"lifesteal": true, "souljar": true, "mudspray": true, "bounce": true, "sprout": true}
	BuildResolver.resolve(p5)
	p5["soulHp"] = 0
	p5["redHp"] = 4
	var hits0 := int(GameState.chainBudgetHits)
	for i in range(20):
		BuildResolver.dispatch(p5, "on_kill", {"enemy": {"id": -1, "x": 0.0, "y": 0.0}})
	var budget_ok: bool = int(GameState.chainBudgetHits) > hits0
	_ok("P3-HOOK-01", hook_heal and budget_ok,
		"on_kill：吸血回复 1 半格=%s；同 tick 超 24 次调度被预算截断 hits=%d" % [str(hook_heal), int(GameState.chainBudgetHits) - hits0])

	# ---- 半心模型：伤害顺序 / 玻璃心 / 拾取 / 支付
	var s6 := _new_session(7004)
	var p6: Dictionary = GameState.player
	p6["redContainers"] = 8
	p6["redHp"] = 5
	p6["soulHp"] = 3
	p6["invincible"] = 0.0
	p6["shield"] = 0.0
	Combat.hurt_player(2)
	var order1: bool = int(p6["soulHp"]) == 1 and int(p6["redHp"]) == 5
	p6["invincible"] = 0.0
	Combat.hurt_player(2)
	var order2: bool = int(p6["soulHp"]) == 0 and int(p6["redHp"]) == 4
	_ok("P3-HP-01", order1 and order2, "伤害先扣魂心再扣红心：5+3 -2 -> 5+1 -> 4+0")

	var s7 := _new_session(7005)
	var p7: Dictionary = GameState.player
	ItemEffects.apply_item(p7, Items.by_id("glass"), true)
	var glass_cap: bool = int(p7["redContainers"]) == 10 and int(p7["redHp"]) == 10
	p7["redHp"] = 5
	p7["soulHp"] = 0
	p7["invincible"] = 0.0
	p7["shield"] = 0.0
	Combat.hurt_player(1)
	var glass_hurt: bool = int(p7["redHp"]) == 3
	_ok("P3-HP-02", glass_cap and glass_hurt and bool(p7["glass"]), "玻璃心 +2 颗红心容器；每次受伤额外 +1 半格（5->3）")

	var s8 := _new_session(7006)
	var p8: Dictionary = GameState.player
	p8["soulHp"] = 0
	GameState.draws.clear()
	GameState.draws.append({"id": GameState.next_id(), "kind": "soul", "x": p8["x"], "y": p8["y"], "t": 0.0})
	PickupSystem.collect_nearby(p8, 1.0 / 60.0)
	var soul_gain: bool = int(p8["soulHp"]) == 2 and GameState.draws.is_empty()
	p8["soulHp"] = Config.SOUL_CAP_HALF
	GameState.draws.append({"id": GameState.next_id(), "kind": "soul", "x": p8["x"], "y": p8["y"], "t": 0.0})
	PickupSystem.collect_nearby(p8, 1.0 / 60.0)
	var soul_full: bool = int(p8["soulHp"]) == Config.SOUL_CAP_HALF and GameState.draws.size() == 1
	GameState.draws.clear()
	p8["redHp"] = int(p8["redContainers"])
	GameState.draws.append({"id": GameState.next_id(), "kind": "red", "x": p8["x"], "y": p8["y"], "t": 0.0})
	PickupSystem.collect_nearby(p8, 1.0 / 60.0)
	var red_full: bool = int(p8["redHp"]) == int(p8["redContainers"]) and GameState.draws.size() == 1
	GameState.draws.clear()
	_ok("P3-HP-03", soul_gain and soul_full and red_full, "魂心掉落 +2 半格；魂心/红心满值时不消耗留在地上")

	var s9 := _new_session(7007)
	var p9: Dictionary = GameState.player
	p9["soulHp"] = 1
	p9["redHp"] = 3
	var pay1: bool = Economy.pay_half_heart(p9) and int(p9["soulHp"]) == 0 and int(p9["redHp"]) == 3
	var pay2: bool = Economy.pay_half_heart(p9) and int(p9["redHp"]) == 2
	p9["redHp"] = 0
	p9["soulHp"] = 0
	var pay3: bool = not Economy.pay_half_heart(p9)
	p9["redContainers"] = 6
	p9["redHp"] = 6
	var payc1: bool = Economy.pay_containers(p9, 2) and int(p9["redContainers"]) == 2 and int(p9["redHp"]) == 2
	var payc2: bool = not Economy.pay_containers(p9, 1) and int(p9["redContainers"]) == 2
	_ok("P3-HP-04", pay1 and pay2 and pay3 and payc1 and payc2,
		"pay_half_heart 优先魂心、不足拒绝；pay_containers 扣容器并至少保留 1 颗红心（余额 2 半格）")

	# ---- P4：魂心/红心差异、支付底线、死亡判定
	GameState.new_run("duoduo", 7101, {})
	var p4a: Dictionary = GameState.player
	p4a["redHp"] = 4
	p4a["soulHp"] = 2
	p4a["invincible"] = 0.0
	p4a["shield"] = 0.0
	Combat.hurt_player(1)
	var p4a_ok: bool = int(p4a["soulHp"]) == 1 and int(p4a["redHp"]) == 4
	p4a["invincible"] = 0.0
	Combat.hurt_player(2)
	p4a_ok = p4a_ok and int(p4a["soulHp"]) == 0 and int(p4a["redHp"]) == 3
	# 玻璃心：魂心完全吸收的伤害不追加额外半格；穿透到红心才 +1 半格
	GameState.new_run("duoduo", 7102, {})
	var p4b: Dictionary = GameState.player
	p4b["glass"] = true
	p4b["redHp"] = 4
	p4b["soulHp"] = 2
	p4b["invincible"] = 0.0
	p4b["shield"] = 0.0
	Combat.hurt_player(1)
	var glass_soul_ok: bool = int(p4b["soulHp"]) == 1 and int(p4b["redHp"]) == 4
	p4b["invincible"] = 0.0
	Combat.hurt_player(2)
	var glass_red_ok: bool = int(p4b["soulHp"]) == 0 and int(p4b["redHp"]) == 2
	_ok("P4-HP-01", p4a_ok and glass_soul_ok and glass_red_ok,
		"魂心优先扣除；玻璃心额外 +1 半格仅在穿透红心时生效（红 4→2）")

	GameState.new_run("duoduo", 7103, {})
	var p4c: Dictionary = GameState.player
	p4c["redHp"] = 0
	p4c["soulHp"] = 2
	p4c["invincible"] = 0.0
	p4c["shield"] = 0.0
	Combat.hurt_player(1)
	var alive_soul: bool = not bool(p4c["dead"]) and int(p4c["soulHp"]) == 1 and int(p4c["redHp"]) == 0
	p4c["invincible"] = 0.0
	Combat.hurt_player(1)
	var dead_soul: bool = bool(p4c["dead"]) and int(p4c["soulHp"]) == 0
	_ok("P4-HP-02", alive_soul and dead_soul, "0 红心 + 魂心：扣魂心仍存活；魂心也归零才死亡")

	GameState.new_run("duoduo", 7104, {})
	var p4d: Dictionary = GameState.player
	p4d["redHp"] = 1
	p4d["soulHp"] = 0
	var pay_floor_1: bool = not Economy.can_pay_half_heart(p4d) and not Economy.pay_half_heart(p4d) and int(p4d["redHp"]) == 1
	p4d["redHp"] = 2
	var pay_floor_2: bool = Economy.can_pay_half_heart(p4d) and Economy.pay_half_heart(p4d) and int(p4d["redHp"]) == 1 \
		and not Economy.can_pay_half_heart(p4d)
	p4d["redHp"] = 0
	p4d["soulHp"] = 2
	var pay_floor_3: bool = Economy.pay_half_heart(p4d) and int(p4d["soulHp"]) == 1 and int(p4d["redHp"]) == 0 \
		and not Economy.can_pay_half_heart(p4d)
	_ok("P4-HP-03", pay_floor_1 and pay_floor_2 and pay_floor_3,
		"半心支付后至少保留 1 半格（红 1 拒绝 / 红 2→1 / 魂 2→1 后拒绝）")

	# ---- P4：拾魂罐只清房回魂心；on_kill 不回
	GameState.new_run("duoduo", 7105, {})
	var p4e: Dictionary = GameState.player
	p4e["owned"] = {"souljar": true}
	BuildResolver.resolve(p4e)
	p4e["soulHp"] = 0
	BuildResolver.dispatch(p4e, "on_kill", {"enemy": {"id": -1, "x": 0.0, "y": 0.0}})
	var jar_kill_ok: bool = int(p4e["soulHp"]) == 0
	BuildResolver.dispatch(p4e, "on_room_clear", {"room": {}})
	var jar_clear_ok: bool = int(p4e["soulHp"]) == 1
	_ok("P4-HOOK-01", jar_kill_ok and jar_clear_ok,
		"拾魂罐：on_kill 不回魂心，on_room_clear 回 1 半格（与描述一致）")

	# ---- P4：挑战初始道具不能重复抽到
	GameState.new_run("duoduo", 7106, {"challenge": "chainreaction"})
	var used_ok := true
	for it in GameState.items:
		var iid := String(it.get("id", ""))
		if iid == "explosive" or iid == "pierce":
			used_ok = used_ok and bool(it.get("_used", false))
	var owned_ok: bool = bool((GameState.player["owned"] as Dictionary).has("explosive")) and bool((GameState.player["owned"] as Dictionary).has("pierce"))
	var dup_ok2: bool = true
	for k in range(80):
		var drawn: Dictionary = GameState.roll_item("treasure", [])
		if String(drawn.get("id", "")) == "explosive" or String(drawn.get("id", "")) == "pierce":
			dup_ok2 = false
	_ok("P4-CHALLENGE-01", used_ok and owned_ok and dup_ok2,
		"连锁反应初始道具 explosive/pierce 已标记 used，80 次抽池不会重复出现")

	# ---- P4：每日固定全 36 件池（不同档案/CLI 初始摘要一致）
	MetaStore.set_base_dir("user://qa_daily_test/")
	for fn in ["profile.json", "profile.json.corrupt", "profile.json.tmp", "run_history.json", "run_history.json.tmp"]:
		if FileAccess.file_exists("user://qa_daily_test/" + String(fn)):
			DirAccess.remove_absolute("user://qa_daily_test/" + String(fn))
	var day_str := "2026-12-24"
	var dcfg: Dictionary = Daily.config_for(day_str)
	GameState.titleDaily = day_str
	main._start_run(false)
	var live_snap1 := Digest.state_digest()
	var live_pool_ok: bool = (GameState.run_pool as Array).size() == Config.RUN_POOL_SIZE
	var used_count := 0
	for it2 in GameState.items:
		if not bool(it2.get("_used", false)):
			used_count += 1
	live_pool_ok = live_pool_ok and used_count == Config.RUN_POOL_SIZE
	var live_cfg_hash := str(GameState.run_config.get("unlockSetHash", ""))
	var cli_cfg: Dictionary = {"dailyDate": day_str, "unlockSetHash": str(dcfg["unlockSetHash"])}
	GameState.titleDaily = ""
	main.start_run_explicit(str(dcfg["character"]), int(dcfg["seed"]), cli_cfg, false)
	var cli_snap := Digest.state_digest()
	# 构造高解锁档案（全部解锁 + 阳阴）后再进每日：仍应同一初始摘要
	var high_prof: Dictionary = MetaStore.default_profile()
	high_prof["unlockedItems"] = Items.all_ids()
	high_prof["unlockedCharacters"] = ["duoduo", "landou", "juanjuan", "tangtang"]
	high_prof["wins"] = 9
	MetaStore.save_profile(high_prof)
	GameState.titleDaily = day_str
	main._start_run(false)
	var live_snap2 := Digest.state_digest()
	GameState.titleDaily = ""
	MetaStore.reset_base_dir()
	_ok("P4-DAILY-01", live_pool_ok and live_snap1 == cli_snap and live_snap1 == live_snap2 \
		and live_cfg_hash == str(dcfg["unlockSetHash"]),
		"每日固定 36 件本局池（种子决定）且 LIVE/CLI/高解锁档案初始摘要一致 hash=%s" % live_cfg_hash)

	# ---- P4：设置持久化与音量/震动应用
	SettingsStore.set_base_dir("user://qa_settings_test/")
	for fn in ["settings.json", "settings.json.tmp"]:
		if FileAccess.file_exists("user://qa_settings_test/" + String(fn)):
			DirAccess.remove_absolute("user://qa_settings_test/" + String(fn))
	var st0: Dictionary = SettingsStore.reload_settings()
	var set_ok: bool = is_equal_approx(float(st0["master"]), 1.0) and bool(st0["shake"]) and not bool(st0["tutorialSeen"])
	SettingsStore.adjust_volume("master", -0.3)
	SettingsStore.set_value("shake", false)
	SettingsStore.set_value("testmode", false)
	var st1: Dictionary = SettingsStore.reload_settings()
	set_ok = set_ok and is_equal_approx(float(st1["master"]), 0.7) and not bool(st1["shake"]) and not bool(st1["testmode"]) \
		and FileAccess.file_exists("user://qa_settings_test/settings.json")
	var ad_vol: Dictionary = AudioDirector.volume_data()
	set_ok = set_ok and is_equal_approx(float(ad_vol["master"]), 0.7)
	GameState.shake = 0.0
	GameState.add_shake(6.0)
	var shake_off_ok: bool = is_equal_approx(GameState.shake, 0.0)
	SettingsStore.set_value("shake", true)
	GameState.add_shake(6.0)
	set_ok = set_ok and shake_off_ok and float(GameState.shake) > 0.0
	var q0_ok: bool = SettingsStore.quality() == "high" and SettingsStore.quality_level() == 2
	SettingsStore.cycle_quality(-1)
	var q1_ok: bool = SettingsStore.quality() == "medium" and SettingsStore.quality_level() == 1
	SettingsStore.cycle_quality(-1)
	var q2_ok: bool = SettingsStore.quality() == "low" and SettingsStore.quality_level() == 0
	SettingsStore.cycle_quality(1)
	SettingsStore.reset_base_dir()
	SettingsStore.reload_settings()
	SettingsStore.apply_current()
	GameState.shake = 0.0
	_ok("P4-SETTINGS-01", set_ok and q0_ok and q1_ok and q2_ok, "设置默认值/音量 0.7/画质高→中→低循环/震动与测试模式开关持久化并即时应用")

	# ---- P4：输入扩展（鼠标仅 LIVE；手柄映射注入；脚本/回放不受影响）
	var joy_move := false
	for ev in InputMap.action_get_events("move_left"):
		if ev is InputEventJoypadMotion:
			joy_move = true
	var joy_confirm := false
	for ev in InputMap.action_get_events("confirm"):
		if ev is InputEventJoypadButton:
			joy_confirm = true
	var input_ok: bool = Controls.mode == Controls.MODE_SCRIPT and not Controls.live_mouse_aim() \
		and not Controls.live_mouse_shooting() and joy_move and joy_confirm \
		and Controls.ALL_ACTIONS.has("pause_page") and Controls.ALL_ACTIONS.has("meta_settings") \
		and not Controls.GAMEPLAY_ACTIONS.has("pause_page")
	AudioDirector.set_zone(2, false)
	var z1: Dictionary = AudioDirector.zone_data()
	AudioDirector.set_zone(3, true)
	var z2: Dictionary = AudioDirector.zone_data()
	AudioDirector.set_volumes(1.0, 1.0, 1.0)
	AudioDirector.set_zone(1, false)
	_ok("P4-INPUT-01", input_ok and int(z1["theme"]) == 2 and not bool(z1["boss"]) and int(z2["theme"]) == 3 and bool(z2["boss"]),
		"鼠标瞄准仅 LIVE 生效；手柄映射注入 move_left/confirm；pause_page/meta_settings 属界面动作；音乐分区可切换")

	# ---- P4：新道具/协同/魂织套装
	GameState.new_run("duoduo", 7201, {})
	var p4i1: Dictionary = GameState.player
	p4i1["owned"] = {"bigtear": true, "soulprism": true, "soulcage": true, "slowfield": true, "greedy": true}
	BuildResolver.resolve(p4i1)
	var p4i1_ok: bool = is_equal_approx(float(p4i1["tearSizeBonus"]), 3.0) \
		and is_equal_approx(float(p4i1["fireCd"]), 0.40 * 1.15) \
		and bool(p4i1["slowfield"]) and is_equal_approx(float(p4i1["soulDmgPerHeart"]), 0.04) \
		and int(p4i1["soulCapBonus"]) == 4 and is_equal_approx(Economy.soul_cap(p4i1), 16.0) \
		and is_equal_approx(BuildResolver.price_coupon(p4i1), 0.10)
	# 魂织套装：再 +4 半格上限、每心 +2% 伤害；heal_soul_half 尊重动态上限
	p4i1["owned"]["soulbloom"] = true
	BuildResolver.resolve(p4i1)
	var p4i1_set_ok: bool = Sets.has_set(p4i1, "soul_weave") and int(p4i1["soulCapBonus"]) == 8 \
		and is_equal_approx(float(p4i1["soulDmgPerHeart"]), 0.06) and Economy.soul_cap(p4i1) == 20
	p4i1["soulHp"] = 19
	Economy.heal_soul_half(p4i1, 4)
	p4i1_set_ok = p4i1_set_ok and int(p4i1["soulHp"]) == 20
	_ok("P4-ITEMS-01", p4i1_ok and p4i1_set_ok,
		"新道具：大泪滴+3尺寸/伤害+0.8/间隔×1.15；魂棱镜+魂笼+魂织=魂心上限20、每心+6%；凝霜领域/贪心偶像生效")

	# 新协同：回声共鸣/大爆炸/冰上芭蕾/血金/过载/魂堡
	GameState.new_run("duoduo", 7202, {})
	var p4i2: Dictionary = GameState.player
	p4i2["owned"] = {"echo": true, "triple": true, "bigtear": true, "explosive": true,
		"ricochet": true, "freeze": true, "lifesteal": true, "greedy": true,
		"frenzy": true, "rate": true, "soulcage": true, "soulshard": true}
	BuildResolver.resolve(p4i2)
	var p4i2_ok: bool = (p4i2["synergies"] as Dictionary).has("echoes") and (p4i2["synergies"] as Dictionary).has("bigbang") \
		and (p4i2["synergies"] as Dictionary).has("slippery") and (p4i2["synergies"] as Dictionary).has("bloodgreed") \
		and (p4i2["synergies"] as Dictionary).has("overdrive") and (p4i2["synergies"] as Dictionary).has("soul_fortress") \
		and is_equal_approx(float(p4i2["echoChance"]), 0.40) and is_equal_approx(float(p4i2["echoDmg"]), 0.8) \
		and is_equal_approx(float(p4i2["blastRadiusMul"]), 1.5) and is_equal_approx(float(p4i2["blastDmgMul"]), 1.3) \
		and is_equal_approx(float(p4i2["freezeChance"]), 0.16 + 0.14) \
		and is_equal_approx(BuildResolver.price_coupon(p4i2), 0.15) \
		and is_equal_approx(float(p4i2["activeCdMul"]), 0.8) and is_equal_approx(float(p4i2["frenzyBonusT"]), 1.5)
	# 魂堡 on_hurt：回半格魂心 + 护盾 1.1s；魂心未满
	p4i2["soulHp"] = 1
	p4i2["soulCapBonus"] = 8
	p4i2["shield"] = 0.0
	BuildResolver.dispatch(p4i2, "on_hurt", {"dmg": 1})
	var p4i2_hurt_ok: bool = int(p4i2["soulHp"]) == 2 and float(p4i2["shield"]) >= 1.09
	# 魂笼 on_room_enter：带魂心进房 0.5s 护盾
	p4i2["shield"] = 0.0
	BuildResolver.dispatch(p4i2, "on_room_enter", {"hasEnemies": true})
	p4i2_hurt_ok = p4i2_hurt_ok and float(p4i2["shield"]) >= 0.5
	# 魂花 3 房回半格；苔藓 4 房回半格红
	p4i2["owned"] = {"soulbloom": true, "moss": true}
	BuildResolver.resolve(p4i2)
	p4i2["soulHp"] = 0
	p4i2["redHp"] = 4
	for i in range(3):
		BuildResolver.dispatch(p4i2, "on_room_clear", {})
	var bloom_ok: bool = int(p4i2["soulHp"]) == 1
	for i in range(4):
		BuildResolver.dispatch(p4i2, "on_room_clear", {})
	var moss_ok: bool = int(p4i2["redHp"]) == 5
	_ok("P4-SYNERGY-01", p4i2_ok and p4i2_hurt_ok and bloom_ok and moss_ok,
		"6 组新协同参数精确；魂堡受伤回魂心+护盾1.1s；魂笼进房0.5s盾；魂花3房/苔藓4房回复")

	# 新主动「辣椒酱」真实执行 + 大泪滴/狂暴/魂棱镜的泪弹数值
	GameState.new_run("duoduo", 7203, {})
	var p4i3: Dictionary = GameState.player
	p4i3["owned"] = {"frenzy": true, "rate": true, "bigtear": true, "soulprism": true}
	BuildResolver.resolve(p4i3)
	p4i3["soulHp"] = 4
	GameState.equip_active(p4i3, Items.by_id("frenzy"))
	p4i3["activeReady"] = true
	ItemEffects.use_active(p4i3)
	var frenzy_ok: bool = is_equal_approx(float(p4i3["frenzyT"]), 4.5) and not bool(p4i3["activeReady"])
	GameState.tears.clear()
	p4i3["aimAngle"] = 0.0
	ProjectileSystem.fire_tear(p4i3)
	var tear0: Dictionary = GameState.tears[0]
	var base_dmg := float(p4i3["damage"])
	var expect_dmg := base_dmg * (1.25 if float(p4i3["frenzyT"]) > 0.0 else 1.0) \
		* (1.0 + float(p4i3["soulDmgPerHeart"]) * 2.0) * float(p4i3["synDmgMult"])
	var tear_ok: bool = is_equal_approx(float(tear0["r"]), 8.0) \
		and is_equal_approx(float(tear0["dmg"]), expect_dmg) \
		and is_equal_approx(float(p4i3["fireT"]), float(p4i3["fireCd"]) * 0.5)
	var p4i3_ok: bool = frenzy_ok and tear_ok
	# 拾取金币触发被动/幸运（用固定 RNG 检查可重复，不强制触发）
	p4i3["owned"] = {"jackpot": true}
	BuildResolver.resolve(p4i3)
	GameState.pickups.clear()
	p4i3["coins"] = 0
	GameState.pickups.append({"id": GameState.next_id(), "kind": "coin", "x": p4i3["x"], "y": p4i3["y"], "t": 0.0})
	PickupSystem.collect_nearby(p4i3, 1.0 / 60.0)
	p4i3_ok = p4i3_ok and int(p4i3["coins"]) >= 1 and GameState.pickups.is_empty()
	_ok("P4-ITEMS-02", p4i3_ok,
		"辣椒酱主动：狂暴4.5s（过载+1.5s）且冷却-20%；大泪滴r=8、狂暴/魂棱镜伤害公式与射速翻倍正确")

	# ---- P4：深层模式（循环 1-6 数据、最多 12 层、6/12 层胜利判定）
	GameState.new_run("duoduo", 7204, {"deep": true})
	var deep_ok: bool = bool(GameState.deep_mode) and String(Floors.code_for(7)) == "深7" \
		and Floors.theme_for(7) == 1 and Enemies.boss_for_floor(7) == "boss" \
		and Floors.theme_for(9) == 2 and Enemies.boss_for_floor(10) == "boss5" and Floors.theme_for(12) == 3
	GameState.floor = 6
	GameState.room = {"type": "boss", "cols": 17, "rows": 11, "grid": [], "doors": {}, "sealed": false, "cleared": true}
	Combat.activate_boss_exit()
	deep_ok = deep_ok and not bool(GameState.room.get("victory", true))
	GameState.goto_next_floor()
	deep_ok = deep_ok and GameState.floor == 7 and String(GameState.world.get("bossEncounter", "")) == "mud_guardian" \
		and String(GameState.world.get("code", "")) == "深7"
	var deep_enemy: Dictionary = EnemySystem.make_enemy("piglet", 50.0, 50.0)
	var base_pig := float((Enemies.DEFS["piglet"] as Dictionary)["hp"])
	deep_ok = deep_ok and float(deep_enemy["maxHp"]) > base_pig * 1.15
	GameState.floor = 12
	GameState.room = {"type": "boss", "cols": 17, "rows": 11, "grid": [], "doors": {}, "sealed": false, "cleared": true}
	Combat.activate_boss_exit()
	deep_ok = deep_ok and bool(GameState.room.get("victory", false))
	GameState.new_run("duoduo", 7205, {})
	deep_ok = deep_ok and not bool(GameState.deep_mode) and not bool(GameState.run_config.get("deep", true))
	_ok("P4-DEEP-01", deep_ok,
		"深层：第7层=1-1主题/Boss、9层=2章、10层=boss5、12层=3章；第6层不胜利、第12层胜利；敌人成长")

	# ---- P4：章节地形/布局与敌人新行为
	GameState.new_run("duoduo", 7206, {})
	var layout_ok := true
	var tile_seen := {}
	for fi4 in range(1, 7):
		GameState.floor = fi4
		GameState.start_floor()
		for rr2 in (GameState.world["rooms"] as Dictionary).values():
			var room2: Dictionary = rr2
			if String(room2.get("layout", "")) == "":
				layout_ok = false
			for cc in range(DungeonGenerator.room_cols(room2)):
				for rrow in range(DungeonGenerator.room_rows(room2)):
					var tv := int((room2["grid"] as Array)[cc][rrow])
					if tv == Config.G_ICE or tv == Config.G_LAVA:
						tile_seen[tv] = int(tile_seen.get(tv, 0)) + 1
	var terrain_ok: bool = layout_ok and tile_seen.has(Config.G_ICE) and tile_seen.has(Config.G_LAVA) \
		and int(tile_seen.get(Config.G_ICE, 0)) > 10 and int(tile_seen.get(Config.G_LAVA, 0)) > 10
	# 冰面滑行：松手后仍沿上次方向滑行
	GameState.new_run("duoduo", 7207, {})
	main._enter_room(GameState.world["start"], "")
	var pl_ice: Dictionary = GameState.player
	var room_ice: Dictionary = GameState.room
	var pc := int(floor(float(pl_ice["x"]) / Config.TILE))
	var pr := int(floor(float(pl_ice["y"]) / Config.TILE))
	room_ice["grid"][pc][pr] = Config.G_ICE
	room_ice["grid"][pc + 1][pr] = Config.G_ICE
	Controls.set_script_state({"move_right": true})
	Controls.begin_tick(GameState.tick + 1)
	var x0 := float(pl_ice["x"])
	PlayerSystem.update(1.0 / 60.0)
	var x1 := float(pl_ice["x"])
	Controls.set_script_state({})
	Controls.begin_tick(GameState.tick + 2)
	PlayerSystem.update(1.0 / 60.0)
	var x2 := float(pl_ice["x"])
	var ice_ok: bool = x1 > x0 and x2 > x1
	# 熔岩：站在熔岩格上受伤
	GameState.new_run("duoduo", 7208, {})
	main._enter_room(GameState.world["start"], "")
	var pl_lava: Dictionary = GameState.player
	var room_lava: Dictionary = GameState.room
	var lc := int(floor(float(pl_lava["x"]) / Config.TILE))
	var lr := int(floor(float(pl_lava["y"]) / Config.TILE))
	room_lava["grid"][lc][lr] = Config.G_LAVA
	pl_lava["invincible"] = 0.0
	var rh0 := int(pl_lava["redHp"])
	Controls.set_script_state({})
	PlayerSystem.update(1.0 / 60.0)
	var lava_ok: bool = int(pl_lava["redHp"]) == rh0 - 1
	_ok("P4-TERRAIN-01", terrain_ok and ice_ok and lava_ok,
		"房间布局字段全覆盖；冰/熔岩出现在 2/3 章房间；冰面松手滑行；熔岩踩踏扣半格")

	# 敌人新行为：bomber 死亡弹幕 / slammer 预警 / charger 冲锋 / orbiter 射击 / phaser 瞬移 / shielded 护盾
	GameState.new_run("duoduo", 7209, {})
	main._enter_room(GameState.world["start"], "")
	GameState.state = GameState.ST_PLAY
	var pe: Dictionary = GameState.player
	pe["invincible"] = 99.0
	var eb: Dictionary = EnemySystem.make_enemy("cinder", float(pe["x"]) + 60.0, float(pe["y"]))
	eb["hp"] = 0.1
	GameState.enemies = [eb]
	GameState.bullets.clear()
	Combat.kill_enemy(eb)
	var bomber_ok: bool = GameState.bullets.size() >= 8
	var eg: Dictionary = EnemySystem.make_enemy("golem", float(pe["x"]) + 40.0, float(pe["y"]))
	eg["cd"] = 0.0
	GameState.enemies = [eg]
	EnemySystem.update(1.0 / 60.0)
	var slammer_ok: bool = String(eg["state"]) == "slam_wind" and bool(eg.get("telegraph", false)) \
		and String(eg.get("telegraphKind", "")) == "circle"
	var em: Dictionary = EnemySystem.make_enemy("magma", float(pe["x"]) + 80.0, float(pe["y"]))
	em["cd"] = 0.0
	GameState.enemies = [em]
	EnemySystem.update(1.0 / 60.0)
	var charger_ok: bool = String(em["state"]) == "ch_wind" and String(em.get("telegraphKind", "")) == "line"
	var ea: Dictionary = EnemySystem.make_enemy("bat", float(pe["x"]) + 70.0, float(pe["y"]))
	ea["cd"] = 0.0
	GameState.enemies = [ea]
	GameState.bullets.clear()
	EnemySystem.update(1.0 / 60.0)
	var orbiter_ok: bool = GameState.bullets.size() >= 1
	var ew: Dictionary = EnemySystem.make_enemy("wraith", float(pe["x"]) + 120.0, float(pe["y"]))
	ew["cd"] = 0.0
	GameState.enemies = [ew]
	var wx0 := float(ew["x"])
	EnemySystem.update(1.0 / 60.0)
	var phaser_ok: bool = float(ew["x"]) != wx0 and float(ew["cd"]) > 1.0
	var ei: Dictionary = EnemySystem.make_enemy("imp", float(pe["x"]) + 90.0, float(pe["y"]))
	ei["ward"] = 0
	ei["wardT"] = 0.01
	ei["cd"] = 0.0
	GameState.enemies = [ei]
	GameState.bullets.clear()
	EnemySystem.update(1.0 / 60.0)
	var shielded_ok: bool = int(ei["ward"]) >= 1 and GameState.bullets.size() >= 1
	_ok("P4-ENEMY-01", bomber_ok and slammer_ok and charger_ok and orbiter_ok and phaser_ok and shielded_ok,
		"6 种新敌人行为：自爆死亡弹幕/石像鬼预警砸地/熔岩怪冲锋预警/蝙蝠环绕射击/幽影瞬移/小恶魔护盾")

	# ---- P4：鼠标 UI 布局与命中（主菜单/选角/档案/设置）
	var ui_ok: bool = UiLayout.title_hit(Vector2(480, 203)) == 7 \
		and UiLayout.title_hit(Vector2(480, 308)) == 3 \
		and UiLayout.title_hit(Vector2(340, 245)) == 0 \
		and UiLayout.title_hit(Vector2(20, 20)) == -1 \
		and UiLayout.select_hit(Vector2(40, 240)) == 0 \
		and UiLayout.select_hit(Vector2(920, 240)) == 1 \
		and UiLayout.select_hit(Vector2(480, 240)) == 2 \
		and UiLayout.archive_tab_at(Vector2(670, 81)) == 2 \
		and UiLayout.archive_item_slot_at(UiLayout.archive_item_cell(4).get_center()) == 4 \
		and UiLayout.archive_enemy_slot_at(UiLayout.archive_enemy_cell(7).get_center()) == 7 \
		and UiLayout.ARCHIVE_ITEM_PER_PAGE == 24 \
		and not Controls.live_mouse_clicked() and Controls.live_mouse_wheel() == 0 \
		and Controls.live_mouse_pos() == Vector2(-1, -1) \
		and UiLayout.settings_row_at(UiLayout.settings_row_rect(2).get_center()) == 2
	# 图鉴分页：80 件 / 24 件每页 = 4 页，最末页不越界；档案页签与布局矩形均在面板内
	ui_ok = ui_ok and int(ceil(float(Items.DEFS.size()) / float(UiLayout.ARCHIVE_ITEM_PER_PAGE))) == 4 \
		and UiLayout.archive_item_cell(23).end.y <= 430.0 \
		and UiLayout.archive_enemy_cell(19).end.y <= 430.0 \
		and UiLayout.archive_ending_rect(2).end.y <= 480.0
	_ok("P4-UI-01", ui_ok,
		"主菜单 7 项+开始/选角箭头与角色区/档案页签/道具 24 格每页(80件4页)/敌人 20 格/设置行命中；SCRIPT 模式鼠标无效")

	# ---- 商店公式 / 3 格 / 折扣 / 不重 roll
	var price_ok: bool = Economy.shop_price(12, 0.0) == 12 and Economy.shop_price(12, 2.0) == 11 \
		and Economy.shop_price(12, 20.0, 0.5) == 8 and Economy.shop_price(1, 100.0) >= 1
	_ok("P3-SHOP-01", price_ok and is_equal_approx(Economy.shop_discount(20.0, 0.5), 0.35),
		"价格公式 round(base*(1-clamp(luck*0.04+coupon,0,0.35))): 12/0->12, 12/2->11, 12/20+0.5->8")

	var s10 := _new_session(7008)
	var p10: Dictionary = GameState.player
	var shop_room3: Dictionary = _find_room("shop")
	if not shop_room3.is_empty():
		main._enter_room(shop_room3, "w")
	var shop_items: Array = shop_room3.get("shopItems", [])
	var kinds := {"item": 0, "consumable": 0}
	for it in shop_items:
		if bool(it.get("bought", false)):
			continue
		kinds[String(it.get("kind", "item"))] = int(kinds.get(String(it.get("kind", "item")), 0)) + 1
	var shop_three: bool = shop_items.size() == 3 and int(kinds["item"]) == 2 and int(kinds["consumable"]) == 1
	var price_match: bool = true
	var would_reroll := false
	for it in shop_items:
		var expect_p := Economy.shop_price(int(it["basePrice"]), float(p10["luck"]), BuildResolver.price_coupon(p10))
		if int(it["price"]) != expect_p:
			price_match = false
	var ids_before := []
	for it in shop_items:
		ids_before.append("%s@%d" % [String(it["item"]["id"]), int(it["price"])])
	# 金币不足不扣费
	var pick_slot: Dictionary = shop_items[0]
	p10["coins"] = int(pick_slot["price"]) - 1
	p10["x"] = pick_slot["x"]
	p10["y"] = pick_slot["y"]
	PickupSystem.try_buy_shop_item(p10)
	var poor_ok: bool = not bool(pick_slot.get("bought", false)) and int(p10["coins"]) == int(pick_slot["price"]) - 1
	# 足够则扣费发货
	p10["coins"] = int(pick_slot["price"])
	PickupSystem.try_buy_shop_item(p10)
	var buy_ok: bool = bool(pick_slot.get("bought", false)) and int(p10["coins"]) == 0
	# 消耗品格：可用则生效，已满则拒绝且不扣费
	var cons_slot: Dictionary = {}
	for it in shop_items:
		if String(it.get("kind", "")) == "consumable":
			cons_slot = it
	if not cons_slot.is_empty():
		var cdef: Dictionary = cons_slot["item"]
		match String(cdef["id"]):
			"cons_heart":
				p10["redHp"] = int(p10["redContainers"])
			"cons_soul":
				p10["soulHp"] = Config.SOUL_CAP_HALF
		if String(cdef["id"]) in ["cons_heart", "cons_soul"]:
			p10["coins"] = int(cons_slot["price"]) + 5
			p10["x"] = cons_slot["x"]
			p10["y"] = cons_slot["y"]
			var coins_full_before := int(p10["coins"])
			PickupSystem.try_buy_shop_item(p10)
			var cons_refuse: bool = not bool(cons_slot.get("bought", false)) and int(p10["coins"]) == coins_full_before
			# 使其可用后购买
			if String(cdef["id"]) == "cons_heart":
				p10["redHp"] = 2
			else:
				p10["soulHp"] = 0
			PickupSystem.try_buy_shop_item(p10)
			var cons_buy: bool = bool(cons_slot.get("bought", false)) and int(p10["coins"]) == coins_full_before - int(cons_slot["price"])
			_ok("P3-SHOP-02", shop_three and price_match and poor_ok and buy_ok and cons_refuse and cons_buy,
				"商店 3 格=2 道具+1 消耗品、价格与公式一致、金币不足拒绝、购买扣费、消耗品满值拒绝/可用生效")
		else:
			p10["coins"] = int(cons_slot["price"])
			p10["x"] = cons_slot["x"]
			p10["y"] = cons_slot["y"]
			var kv0 := int(p10["keys"]) + int(p10["bombs"])
			PickupSystem.try_buy_shop_item(p10)
			var cons_buy2: bool = bool(cons_slot.get("bought", false)) and int(p10["coins"]) == 0 and (int(p10["keys"]) + int(p10["bombs"])) == kv0 + 1
			_ok("P3-SHOP-02", shop_three and price_match and poor_ok and buy_ok and cons_buy2,
				"商店 3 格=2 道具+1 消耗品、价格与公式一致、金币不足拒绝、购买扣费、钥匙/炸弹消耗品生效")
	# 重进商店不重 roll
	main._enter_room(shop_room3, "w")
	var ids_after := []
	for it in shop_items:
		ids_after.append("%s@%d" % [String(it["item"]["id"]), int(it["price"])])
	_ok("P3-SHOP-03", str(ids_before) == str(ids_after),
		"重进商店库存/价格不重 roll: %s" % str(ids_after))
	# 消耗品纯函数边界
	var ct_p: Dictionary = GameState.player
	ct_p["redHp"] = ct_p["redContainers"]
	var heart_refuse: bool = not Economy.apply_consumable(ct_p, Consumables.by_id("cons_heart"))
	ct_p["redHp"] = 2
	var heart_use: bool = Economy.apply_consumable(ct_p, Consumables.by_id("cons_heart")) and int(ct_p["redHp"]) == 4

	# ---- 安全宝藏房
	var s11 := _new_session(7009)
	var treasure_room: Dictionary = _find_room("treasure")
	var treasure_ok: bool = not treasure_room.is_empty()
	if treasure_ok:
		main._enter_room(treasure_room, "w")
		treasure_ok = (GameState.enemies as Array).is_empty() and not bool(treasure_room["locked"]) \
			and (treasure_room["pedestals"] as Array).size() == 1 and (treasure_room["chests"] as Array).size() == 1 \
			and bool(treasure_room["chests"][0]["locked"])
	_ok("P3-TREASURE-01", treasure_ok and heart_refuse and heart_use,
		"安全宝藏房无怪不锁门：基座 1 + 上锁箱 1；消耗品满值拒绝/可用生效")

	# ---- 挑战房 2 波
	var s12 := _new_session(7010)
	GameState.floor = 2
	GameState.start_floor()
	main._sync_world()
	var chall: Dictionary = _find_room("challenge")
	var chall_ok: bool = not chall.is_empty()
	if chall_ok:
		main._enter_room(chall, "w")
		var ch: Dictionary = chall["challenge"]
		chall_ok = not ch.is_empty()
		var alive0 := 0
		for en in GameState.enemies:
			if not bool(en.get("dead", false)):
				alive0 += 1
		var wave0_ok: bool = int(ch["total"]) == 2 and int(ch["wave"]) == 0 and not bool(ch["done"]) and alive0 >= 2 and bool(chall["locked"])
		# 清掉第 1 波（动态循环处理分裂词缀）
		var guard_k := 0
		while guard_k < 80:
			var found := false
			for en in chall["enemies"]:
				if not bool(en.get("dead", false)):
					Combat.kill_enemy(en)
					found = true
					break
			guard_k += 1
			if not found:
				break
		var between_ok: bool = int(ch["wave"]) == 1 and not bool(ch["done"]) and float(ch["betweenT"]) > 0.0 \
			and bool(chall["locked"]) and not bool(chall["cleared"]) and not Combat.room_cleared()
		RoomRules.tick_between(chall, 0.5)
		var wave1_alive := 0
		for en in GameState.enemies:
			if not bool(en.get("dead", false)):
				wave1_alive += 1
		var wave1_ok: bool = wave1_alive >= 2 and int(ch["wave"]) == 1
		guard_k = 0
		while guard_k < 120:
			var found2 := false
			for en in GameState.enemies:
				if not bool(en.get("dead", false)):
					Combat.kill_enemy(en)
					found2 = true
					break
			guard_k += 1
			if not found2:
				break
		var done_ok: bool = bool(ch["done"]) and bool(chall["cleared"]) and not bool(chall["locked"]) \
			and (chall["pedestals"] as Array).size() == 1 and bool(ch["rewardGranted"])
		_ok("P3-CHALLENGE-01", wave0_ok and between_ok and wave1_ok and done_ok,
			"挑战房 2 波：首波 %d 只、波间锁门 pending、次波 %d 只、清完解锁并发奖励基座" % [alive0, wave1_alive])
	else:
		_ok("P3-CHALLENGE-01", false, "floor2 未生成挑战房")
	_ok("P3-CHALLENGE-02", RoomRules.CHALLENGE_WAVES.size() == 2 and RoomRules.CHALLENGE_REWARD_POOL == "risk",
		"挑战房波次配置 = 2 波，奖励来自 risk 池")

	# ---- 恶魔交易房：Boss 清场后开启 / 2 报价 / 容器支付边界
	var s13 := _new_session(7011)
	var p13: Dictionary = GameState.player
	var deal_room: Dictionary = _find_room("deal")
	var boss_room13: Dictionary = _find_room("boss")
	var deal_initial: bool = not deal_room.is_empty() and bool(deal_room.get("sealed", false)) and (deal_room.get("dealOffers", []) as Array).is_empty()
	deal_room["dealType"] = "devil"   # 固定本测试为恶魔房，验证容器支付边界
	main._enter_room(boss_room13, "w")
	var gkill := 0
	while gkill < 30:
		var fk := false
		for en in GameState.enemies:
			if not bool(en.get("dead", false)):
				Combat.kill_enemy(en)
				fk = true
				break
		gkill += 1
		if not fk:
			break
	var deal_open: bool = not bool(deal_room.get("sealed", true)) and bool(boss_room13.get("exit", false))
	main._enter_room(deal_room, "w")
	var offers: Array = deal_room.get("dealOffers", [])
	var offers_ok: bool = offers.size() == 2 and String(deal_room.get("dealType", "")) == "devil"
	for o in offers:
		if int(o.get("containers", 0)) < 1 or int(o.get("containers", 0)) > 2:
			offers_ok = false
		if String(o["item"]["id"]) != "fallback" and not (o["item"].get("pools", []) as Array).has("deal_devil"):
			offers_ok = false
	# 第一件：足够容器可买；第二件：只剩 1 颗红心容器时拒绝且不扣费
	p13["redContainers"] = 12
	p13["redHp"] = 12
	p13["x"] = float(offers[0]["x"])
	p13["y"] = float(offers[0]["y"])
	var c0 := int(offers[0]["containers"])
	PickupSystem.try_buy_deal(p13)
	var bought0: bool = bool(offers[0]["bought"]) and int(GameState.devilDealsTaken) == 1
	var after_buy_cap := int(p13["redContainers"])
	var red_le_cap: bool = int(p13["redHp"]) <= int(p13["redContainers"])
	p13["redContainers"] = 2
	p13["redHp"] = 2
	p13["x"] = float(offers[1]["x"])
	p13["y"] = float(offers[1]["y"])
	PickupSystem.try_buy_deal(p13)
	var reject1: bool = not bool(offers[1]["bought"]) and int(p13["redContainers"]) == 2 and int(GameState.devilDealsTaken) == 1
	_ok("P3-DEAL-01", deal_initial and deal_open and offers_ok and bought0 and red_le_cap and reject1,
		"交易房初始 sealed→Boss 清场开启→2 个 devil 报价；可支付后 remaining=%d 且红心<=容器；仅剩 1 颗容器时拒绝" % after_buy_cap)

	# ---- Boss 招式数据表
	var p3_boss_ids := ["boss", "boss2", "boss3", "boss4", "boss5", "boss6"]
	var bp_ok: bool = BossPatterns.DEFS.size() == 6
	for bname in p3_boss_ids:
		var nm := String(BossPatterns.NEW_MOVES.get(bname, ""))
		var md: Dictionary = BossPatterns.def(bname, nm)
		if md.is_empty() or float(md.get("weight", 0.0)) <= 0.0 or float(md.get("windup", 0.0)) <= 0.0:
			bp_ok = false
		if not BossPatterns.moves(bname).has(nm):
			bp_ok = false
	Rng.reset_run(7011)
	var bp_pick_ok: bool = true
	for bname in p3_boss_ids:
		for i in range(40):
			var picked := BossPatterns.pick(bname, i % 2 == 1)
			if BossPatterns.def(bname, picked).is_empty():
				bp_pick_ok = false
	_ok("P3-BOSS-01", bp_ok and bp_pick_ok, "6 Boss 各 3 个数据表招式（新 Boss：spawn/dive/charge），权重轮盘只返回合法招式")

	# ---- 快照 v2 字段
	GameState.new_run("duoduo", 7012, {})
	var snap_v2 := Digest.state_snapshot()
	var v2_ok: bool = String(snap_v2["digestVersion"]) == "digest-v6" \
		and (snap_v2["run"] as Dictionary).has("devilDealsTaken") and (snap_v2["run"] as Dictionary).has("poolExhausted") \
		and (snap_v2["player"] as Dictionary).has("redContainers") and (snap_v2["player"] as Dictionary).has("soulHp") \
		and (snap_v2["player"] as Dictionary).has("sets")
	var start_room_snap: Dictionary = (snap_v2["world"]["rooms"] as Dictionary).get("0,0", {})
	v2_ok = v2_ok and start_room_snap.has("sealed") and start_room_snap.has("challenge") and start_room_snap.has("dealOffers")
	_ok("P3-DIGEST-01", v2_ok, "snapshot-v6 含半心字段、sets、devilDealsTaken/poolExhausted、deepMode 与房间新字段")

	# ---- 掉落物落点收拢（不再掉到墙里/岩石里捡不到）
	var s14 := _new_session(7014)
	var room14: Dictionary = GameState.room
	var p14: Dictionary = GameState.player
	GameState.pickups.clear()
	GameState.draws.clear()
	Combat.spawn_pickup("coin", -999.0, 9999.0)
	Combat.spawn_draw("soul", -999.0, -999.0)
	var rw14 := DungeonGenerator.room_w(room14)
	var rh14 := DungeonGenerator.room_h(room14)
	var pk14: Dictionary = GameState.pickups[GameState.pickups.size() - 1]
	var dr14: Dictionary = GameState.draws[GameState.draws.size() - 1]
	var clamped: bool = float(pk14["x"]) >= 24.0 and float(pk14["x"]) <= rw14 - 24.0 \
		and float(pk14["y"]) >= 24.0 and float(pk14["y"]) <= rh14 - 24.0 \
		and float(dr14["x"]) >= 24.0 and float(dr14["x"]) <= rw14 - 24.0 \
		and float(dr14["y"]) >= 24.0 and float(dr14["y"]) <= rh14 - 24.0
	var not_solid: bool = not DungeonGenerator.point_hits_solid(room14, float(pk14["x"]), float(pk14["y"])) \
		and not DungeonGenerator.point_hits_solid(room14, float(dr14["x"]), float(dr14["y"]))
	Combat.spawn_pickup("coin", rw14 - 1.0, rh14 * 0.5)
	var epk: Dictionary = GameState.pickups[GameState.pickups.size() - 1]
	var coins_before := int(p14["coins"])
	p14["x"] = minf(float(epk["x"]), rw14 - 23.0)
	p14["y"] = float(epk["y"])
	PickupSystem.collect_nearby(p14, 1.0 / 60.0)
	var edge_ok: bool = int(p14["coins"]) == coins_before + 1 and not GameState.pickups.has(epk)
	_ok("P3-DROP-01", clamped and not_solid and edge_ok,
		"越界/贴墙掉落收拢到内圈 [24,rw-24] 非实心格（x=%.1f）；右墙边金币靠近后可拾取" % float(epk["x"]))

	# ================= P3-A：3 章 6 层 / 生成器 v2 / 房间生态 =================
	var expected_codes := ["1-1", "1-2", "2-1", "2-2", "3-1", "3-2"]
	var floors_ok: bool = Floors.MAX_FLOOR == 6 and Config.MAX_FLOOR == 6 and Floors.FLOORS.size() == 6 \
		and str(Floors.all_codes()) == str(expected_codes)
	var encounter_set: Dictionary = {}
	var floor_boss_set: Dictionary = {}
	for fi in range(1, 7):
		var fd: Dictionary = Floors.def(fi)
		var want_chapter := int(ceil(float(fi) / 2.0))
		if int(fd.get("floorIndex", 0)) != fi or int(fd.get("chapter", 0)) != want_chapter \
				or String(fd.get("code", "")) != expected_codes[fi - 1] \
				or Enemies.boss_for_floor(fi) != String(fd.get("boss", "")) \
				or Enemies.pool(fi).is_empty() \
				or String(fd.get("bossEncounter", "")).is_empty() \
				or String(fd.get("chapterTitle", "")).is_empty() \
				or String(fd.get("themeName", "")).is_empty():
			floors_ok = false
		encounter_set[String(fd.get("bossEncounter", ""))] = true
		floor_boss_set[Enemies.boss_for_floor(fi)] = true
		if not Enemies.BOSS_NAMES.has(Enemies.boss_for_floor(fi)) or not BossPatterns.DEFS.has(Enemies.boss_for_floor(fi)):
			floors_ok = false
	var chapter_starts := [1, 3, 5]
	for fi2 in range(1, 7):
		if Floors.is_chapter_start(fi2) != chapter_starts.has(fi2):
			floors_ok = false
	_ok("P3A-FLOORS-01", floors_ok and encounter_set.size() == 6 and floor_boss_set.size() == 6,
		"6 层=3 章×2：%s；6 层 Boss 各不相同（含新 boss4/5/6），MAX_FLOOR=%d" % [str(Floors.all_codes()), Config.MAX_FLOOR])

	var p3a_gen_ok := true
	var p3a_gen_detail := ""
	GameState.new_run("duoduo", 20261222, {})
	for fi3 in range(1, 7):
		var af: Dictionary = CliRunner._audit_floor(fi3)
		var aflist: Array = af["violations"]
		if not aflist.is_empty():
			p3a_gen_ok = false
			p3a_gen_detail = "floor %d: %s" % [fi3, str(aflist[0])]
			break
		if not bool(af["finalized"]) or not String(af["secretFallback"]).is_empty() \
				or not (af["generationFallbacks"] as Array).is_empty() \
				or String(af["code"]) != expected_codes[fi3 - 1]:
			p3a_gen_ok = false
			p3a_gen_detail = "floor %d finalized/fallback/code" % fi3
			break
		var p3a_secret_room: Dictionary = {}
		for rr in GameState.world["rooms"].values():
			if not bool(rr.get("finalized", false)):
				p3a_gen_ok = false
				p3a_gen_detail = "unfinalized room on floor %d" % fi3
				break
			if String(rr.get("type", "")) == "secret":
				p3a_secret_room = rr
		if not p3a_gen_ok:
			break
		if p3a_secret_room.is_empty() or not bool(p3a_secret_room.get("hiddenFromMap", false)):
			p3a_gen_ok = false
			p3a_gen_detail = "hidden initial state on floor %d" % fi3
			break
		if fi3 < 6:
			GameState.goto_next_floor()
	_ok("P3A-GEN-01", p3a_gen_ok,
		"seed=20261222 六层约束审计（连通/最远 Boss/死路/隐藏候选/统一 finalize）：%s" % (
			p3a_gen_detail if not p3a_gen_ok else "0 violations"))

	var s_h := _new_session(20261222)
	var hworld: Dictionary = GameState.world
	var hsc: Dictionary = hworld.get("secretCandidate", {})
	var hsec_key := String(hsc.get("to", ""))
	var hfrom_key := String(hsc.get("from", ""))
	var hrooms: Dictionary = hworld["rooms"]
	var hsec: Dictionary = hrooms.get(hsec_key, {})
	var hfrom: Dictionary = hrooms.get(hfrom_key, {})
	var hidden_ok: bool = not hsec.is_empty() and not hfrom.is_empty() \
		and bool(hsec.get("hiddenFromMap", false)) and String(hfrom.get("type", "")) == "combat"
	# P6.3 真隐藏房：初始无门、hiddenFromMap 保持；清完相邻锚点后地图出现裂纹线索（crack），仍需炸弹开门
	var hsec_doors_closed := true
	for hdn in DungeonGenerator.DIRS.keys():
		if bool((hsec.get("doors", {}) as Dictionary).get(hdn, false)):
			hsec_doors_closed = false
	hidden_ok = hidden_ok and hsec_doors_closed
	var hclue_before := false
	if hidden_ok:
		var hmap0: Dictionary = MinimapView.build(hworld, GameState.room)
		for hc0 in hmap0.get("cells", []):
			if String(hc0.get("key", "")) == hsec_key and String(hc0.get("icon", "")) == "crack":
				hclue_before = true
	if hidden_ok:
		main._enter_room(hfrom, "w")
		hidden_ok = bool(hsec.get("hiddenFromMap", false)) and not bool(hsec.get("visited", false)) and not hclue_before
		var hguard := 0
		while hguard < 80:
			var hfound := false
			for hen in GameState.enemies:
				if not bool(hen.get("dead", false)):
					Combat.kill_enemy(hen)
					hfound = true
					break
			hguard += 1
			if not hfound:
				break
		var hmap1: Dictionary = MinimapView.build(hworld, GameState.room)
		var hclue: Dictionary = {}
		for hc1 in hmap1.get("cells", []):
			if String(hc1.get("key", "")) == hsec_key:
				hclue = hc1
		hidden_ok = hidden_ok and not hclue.is_empty() and String(hclue.get("icon", "")) == "crack" \
			and bool(hclue.get("clue", false)) and not bool(hclue.get("visited", true)) \
			and not bool((hfrom.get("doors", {}) as Dictionary).get(String(hsc.get("dir", "")), false))
	_ok("P3A-SECRET-01", hidden_ok,
		"真隐藏房：开局无门不可进；清完相邻锚点 %s 后地图显示裂纹线索(crack)但门仍未开，需炸弹爆破" % hfrom_key)

	var p3a_skel_ok: bool = Rooms.DEFS.size() == 13 and Rooms.label("curse") == "诅咒房" \
		and Rooms.label("sacrifice") == "牺牲房" and Rooms.label("vault") == "宝库房" \
		and Config.MINIMAP_COLORS.has("vault") and Rooms.SACRIFICE_TIERS.size() == 4 \
		and Rooms.SACRIFICE_MAX_TIER == 4 \
		and Config.MINIMAP_COLORS.has("curse") and Config.MINIMAP_COLORS.has("sacrifice") \
		and Config.MINIMAP_COLORS.has("elite")
	var sr_test: Dictionary = {"type": "sacrifice"}
	Rooms.init_state(sr_test)
	var cr_test: Dictionary = {"type": "curse", "cursePaid": true}
	Rooms.init_state(cr_test)
	p3a_skel_ok = p3a_skel_ok and int(sr_test["sacrifice"]["maxTier"]) == 4 \
		and int(sr_test["sacrifice"]["tier"]) == 0 and not bool(cr_test["cursePaid"])
	GameState.new_run("duoduo", 1, {})
	var p3a_seen_sac := false
	var p3a_seen_curse := false
	for fi4 in range(1, 7):
		for rr4 in GameState.world["rooms"].values():
			if String(rr4.get("type", "")) == "sacrifice":
				p3a_seen_sac = true
				p3a_skel_ok = p3a_skel_ok and int((rr4.get("sacrifice", {}) as Dictionary).get("maxTier", 0)) == 4
			elif String(rr4.get("type", "")) == "curse":
				p3a_seen_curse = true
				p3a_skel_ok = p3a_skel_ok and not bool(rr4.get("cursePaid", true))
		if fi4 < 6:
			GameState.goto_next_floor()
	_ok("P3A-ROOM-01", p3a_skel_ok and p3a_seen_sac and p3a_seen_curse,
		"诅咒/牺牲房骨架：标签/小地图色/牺牲 4 档表/cursePaid+sacrifice 状态容器；seed1 两类均生成")

	GameState.new_run("duoduo", 20261222, {})
	var p3a_snap := Digest.state_snapshot()
	var p3a_world: Dictionary = p3a_snap["world"]
	var p3a_s0: Dictionary = (p3a_world["rooms"] as Dictionary).get("0,0", {})
	var p3a_secret_snap: Dictionary = {}
	for p3a_rk in (p3a_world["rooms"] as Dictionary).keys():
		if String((p3a_world["rooms"] as Dictionary)[p3a_rk].get("type", "")) == "secret":
			p3a_secret_snap = (p3a_world["rooms"] as Dictionary)[p3a_rk]
	var p3a_digest_ok: bool = String(p3a_snap["schemaVersion"]) == "snapshot-v6" \
		and String(p3a_snap["digestVersion"]) == "digest-v6" \
		and p3a_world.has("floorIndex") and p3a_world.has("chapter") and p3a_world.has("code") \
		and p3a_world.has("bossKey") and p3a_world.has("bossEncounter") \
		and p3a_world.has("mainPath") and p3a_world.has("secretCandidate") and p3a_world.has("generation") \
		and bool(p3a_s0.get("finalized", false)) and bool(p3a_secret_snap.get("finalized", false)) \
		and p3a_secret_snap.has("hiddenFromMap")
	_ok("P3A-DIGEST-01", p3a_digest_ok,
		"snapshot-v6 包含 finalized 与 world.floorIndex/code/bossKey/mainPath/secretCandidate/generation")

	# ================= P3-B/C/D 完整内容回归 =================
	# ---- P3-B：36 道具 / 24 协同 / 3 套装 / 角色初始被动
	GameState.new_run("duoduo", 8801, {})
	var p3b: Dictionary = GameState.player
	var p3b_ok: bool = Items.DEFS.size() == 85 and Items.active_ids().size() == 17 \
		and Synergies.DEFS.size() == 36 and Sets.DEFS.size() == 6
	var all_pieces: Dictionary = {}
	for sd in Sets.DEFS:
		if (sd["pieces"] as Array).size() != 3:
			p3b_ok = false
		for pid in sd["pieces"]:
			all_pieces[String(pid)] = true
	p3b_ok = p3b_ok and all_pieces.size() == 18
	p3b_ok = p3b_ok and (p3b["owned"] as Dictionary).has("bond_flower") and int(p3b.get("startBounces", 0)) == 1
	p3b["owned"] = {"lullaby": true, "snowbloom": true, "freeze": true}
	BuildResolver.resolve(p3b)
	p3b_ok = p3b_ok and bool(p3b["setFroststar"]) and Sets.has_set(p3b, "froststar")
	p3b["owned"] = {"luckycat": true, "magnet": true, "soulshard": true}
	BuildResolver.resolve(p3b)
	p3b_ok = p3b_ok and bool(p3b["setGlutton"]) and Sets.has_set(p3b, "glutton") \
		and float(p3b["pickupRadiusMul"]) > 1.5
	p3b["owned"] = {"guard": true, "knockback": true, "battery": true, "snowbloom": true,
		"lullaby": true, "turret": true, "mint": true, "coil": true, "spike": true}
	BuildResolver.resolve(p3b)
	p3b_ok = p3b_ok and float(p3b["kbMul"]) >= 1.5 and float(p3b["activeCdMul"]) < 0.75 \
		and float(p3b["freezeChance"]) > 0.0
	p3b["owned"] = {"guard": true}
	BuildResolver.resolve(p3b)
	p3b["shield"] = 0.0
	BuildResolver.dispatch(p3b, "on_room_enter", {})
	p3b_ok = p3b_ok and float(p3b["shield"]) >= 1.2
	_ok("P3B-ITEMS-01", p3b_ok, "85 件池道具/17 主动/36 协同/6 套装（18 个唯一套件）；霜星/贪吃鬼/魂织/护身符与角色专属初始被动")

	# ---- P3-B：3 个新主动道具真实执行
	p3b["owned"] = {"mint": true, "battery": true}
	BuildResolver.resolve(p3b)
	p3b["active"] = {"def": Items.by_id("mint")}
	p3b["activeReady"] = true
	p3b["coins"] = 0
	ItemEffects.use_active(p3b)
	var mint_first := int(p3b["coins"])
	var mint_first_used := not bool(p3b["activeReady"])
	p3b["activeReady"] = true
	ItemEffects.use_active(p3b)
	var mint_ok: bool = mint_first == 8 and mint_first_used and int(p3b["coins"]) == 8 and bool(p3b["activeReady"])
	p3b["active"] = {"def": Items.by_id("turret")}
	p3b["activeReady"] = true
	ItemEffects.use_active(p3b)
	var turret_ok: bool = float(p3b.get("turretT", 0.0)) >= 6.0
	var dummy: Dictionary = {"id": 999, "name": "dummy", "dead": false, "x": 100.0, "y": 100.0,
		"r": 8.0, "slow": 0.0, "frozen": 0.0}
	GameState.enemies = [dummy]
	p3b["active"] = {"def": Items.by_id("lullaby")}
	p3b["activeReady"] = true
	ItemEffects.use_active(p3b)
	var lullaby_ok: bool = float(dummy["slow"]) >= 2.0 and float(dummy["frozen"]) >= 1.0
	_ok("P3B-ACTIVE-01", mint_ok and turret_ok and lullaby_ok,
		"聚宝盆每层首次 6+2 金币且同层第二次拒绝；泡塔 turretT>=6；安眠铃冻结/减速全场")

	# ---- P3-B：新道具独立行为（P3 质量缺口）
	GameState.new_run("duoduo", 8810, {})
	var q2: Dictionary = GameState.player
	q2["owned"] = {"luckycat": true, "magnet": true, "snowbloom": true, "knockback": true, "battery": true}
	BuildResolver.resolve(q2)
	var items2_ok: bool = float(q2["luck"]) >= 0.5 and float(q2["coinDropBonus"]) >= 0.08 \
		and float(q2["pickupRadiusMul"]) > 1.5 and float(q2["freezeChance"]) > 0.07 \
		and float(q2["kbMul"]) > 1.4 and float(q2["activeCdMul"]) <= 0.75
	q2["owned"] = {"guard": true}
	BuildResolver.resolve(q2)
	q2["shield"] = 0.0
	BuildResolver.dispatch(q2, "on_room_enter", {})
	items2_ok = items2_ok and float(q2["shield"]) >= 1.2
	q2["owned"] = {"soulshard": true}
	BuildResolver.resolve(q2)
	q2["shield"] = 0.0
	BuildResolver.dispatch(q2, "on_hurt", {})
	items2_ok = items2_ok and float(q2["shield"]) >= 0.6
	q2["owned"] = {"spike": true}
	BuildResolver.resolve(q2)
	var spd: Dictionary = EnemySystem.make_enemy("piglet", float(q2["x"]) + 12.0, float(q2["y"]))
	spd["id"] = 9101
	spd["hp"] = 100.0; spd["maxHp"] = 100.0
	GameState.enemies = [spd]
	var spd_hp := float(spd["hp"])
	BuildResolver.dispatch(q2, "on_hurt", {})
	items2_ok = items2_ok and float(spd["hp"]) < spd_hp
	q2["owned"] = {"coil": true}
	BuildResolver.resolve(q2)
	var csrc: Dictionary = EnemySystem.make_enemy("piglet", float(q2["x"]) + 40.0, float(q2["y"]))
	var ctgt: Dictionary = EnemySystem.make_enemy("piglet", float(q2["x"]) + 70.0, float(q2["y"]))
	csrc["id"] = 9102
	ctgt["id"] = 9103
	ctgt["hp"] = 100.0; ctgt["maxHp"] = 100.0
	GameState.enemies = [csrc, ctgt]
	var ctgt_hp := float(ctgt["hp"])
	BuildResolver.dispatch(q2, "on_kill", {"enemy": csrc})
	items2_ok = items2_ok and float(ctgt["hp"]) < ctgt_hp
	_ok("P3B-ITEMS-02", items2_ok,
		"幸运猫/磁石/霜花/弹簧拳套/发条电池派生；护身符/魂片/尖刺甲/连锁线圈逐项独立触发")

	# ---- P3-B：新协同独立行为 + 霜爆去重回归
	GameState.new_run("duoduo", 8811, {})
	var q3: Dictionary = GameState.player
	q3["owned"] = {"luckycat": true, "magnet": true}
	BuildResolver.resolve(q3)
	var syn2_ok: bool = Synergies.has_syn(q3, "goldrush") and float(q3["pickupRadiusMul"]) > 1.5
	GameState.pickups.clear()
	q3["coins"] = 0
	Combat.spawn_pickup("coin", float(q3["x"]), float(q3["y"]))
	PickupSystem.collect_nearby(q3, 1.0 / 60.0)
	syn2_ok = syn2_ok and int(q3["coins"]) == 2
	q3["owned"] = {"guard": true, "knockback": true}
	BuildResolver.resolve(q3)
	q3["shield"] = 0.0
	BuildResolver.dispatch(q3, "on_room_enter", {})
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "bulwark") and float(q3["shield"]) >= 2.2 \
		and float(q3["kbMul"]) >= 2.2
	q3["owned"] = {"spike": true, "heartup": true}
	BuildResolver.resolve(q3)
	var tb: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 10.0, float(q3["y"]))
	tb["id"] = 9201
	tb["hp"] = 100.0
	tb["maxHp"] = 100.0
	GameState.enemies = [tb]
	var tb_hp := float(tb["hp"])
	BuildResolver.dispatch(q3, "on_hurt", {})
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "thornburst") and float(tb["hp"]) <= tb_hp - 7.5
	q3["owned"] = {"turret": true, "sprout": true}
	BuildResolver.resolve(q3)
	q3["active"] = {"def": Items.by_id("turret")}
	q3["activeReady"] = true
	ItemEffects.use_active(q3)
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "turretlink") and float(q3.get("turretT", 0.0)) >= 8.0
	q3["owned"] = {"mint": true, "battery": true}
	BuildResolver.resolve(q3)
	q3["active"] = {"def": Items.by_id("mint")}
	q3["activeReady"] = true
	q3["coins"] = 0
	ItemEffects.use_active(q3)
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "mint_charge") and int(q3["coins"]) == 8 \
		and float(q3["activeCdMul"]) <= 0.8
	q3["owned"] = {"snowbloom": true, "freeze": true}
	BuildResolver.resolve(q3)
	var ss_src: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 20.0, float(q3["y"]))
	var ss_tgt: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 30.0, float(q3["y"]))
	ss_src["id"] = 9202; ss_tgt["id"] = 9203
	ss_src["frozen"] = 1.0
	ss_tgt["hp"] = 100.0; ss_tgt["maxHp"] = 100.0
	GameState.enemies = [ss_src, ss_tgt]
	var ss_hp := float(ss_tgt["hp"])
	BuildResolver.dispatch(q3, "on_kill", {"enemy": ss_src})
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "snowstorm") and float(q3["freezeChance"]) > 0.3 \
		and float(ss_tgt["hp"]) < ss_hp
	q3["owned"] = {"snowbloom": true, "soulshard": true}
	BuildResolver.resolve(q3)
	q3["soulHp"] = 0
	var fs_src: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 20.0, float(q3["y"]))
	fs_src["id"] = 9204
	fs_src["frozen"] = 1.0
	GameState.enemies = [fs_src]
	BuildResolver.dispatch(q3, "on_kill", {"enemy": fs_src})
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "frostsoul") and int(q3["soulHp"]) >= 1
	q3["owned"] = {"coil": true, "battery": true}
	BuildResolver.resolve(q3)
	var sc_src: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 20.0, float(q3["y"]))
	var sc1: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 40.0, float(q3["y"]))
	var sc2: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 60.0, float(q3["y"]))
	sc_src["id"] = 9205; sc1["id"] = 9206; sc2["id"] = 9207
	sc1["hp"] = 100.0; sc1["maxHp"] = 100.0; sc2["hp"] = 100.0; sc2["maxHp"] = 100.0
	GameState.enemies = [sc_src, sc1, sc2]
	var sc1_hp := float(sc1["hp"]); var sc2_hp := float(sc2["hp"])
	BuildResolver._chain_lightning(q3, sc_src, 2, 5.0)
	syn2_ok = syn2_ok and Synergies.has_syn(q3, "stormchain") and float(sc1["hp"]) < sc1_hp and float(sc2["hp"]) < sc2_hp
	q3["owned"] = {"lullaby": true, "snowbloom": true, "freeze": true}
	BuildResolver.resolve(q3)
	var fb_src: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 20.0, float(q3["y"]))
	var fb_tgt: Dictionary = EnemySystem.make_enemy("piglet", float(q3["x"]) + 30.0, float(q3["y"]))
	fb_src["id"] = 9208; fb_tgt["id"] = 9209
	fb_src["frozen"] = 1.0
	fb_tgt["hp"] = 100.0; fb_tgt["maxHp"] = 100.0
	GameState.enemies = [fb_src, fb_tgt]
	var fb_hp := float(fb_tgt["hp"])
	BuildResolver.dispatch(q3, "on_kill", {"enemy": fb_src})
	syn2_ok = syn2_ok and absf((fb_hp - float(fb_tgt["hp"])) - 5.0) < 0.01
	_ok("P3B-SYNERGY-02", syn2_ok,
		"淘金热/壁垒/尖刺爆裂/双联炮塔/聚财充能/暴风雪/霜魂/雷链独立断言；霜星+暴风雪同杀只触发一次霜爆")

	# ---- P3-C：天使/恶魔交易概率、二选一、跳过计数
	GameState.new_run("duoduo", 8802, {})
	var p3c: Dictionary = GameState.player
	var deal_ok: bool = is_equal_approx(Deals.angel_chance(0, 0), 0.40) \
		and is_equal_approx(Deals.angel_chance(0, 1), 0.55) \
		and is_equal_approx(Deals.angel_chance(0, 0, 8, 0), 0.72) \
		and is_equal_approx(Deals.angel_chance(0, 0, 0, 4), 0.16) \
		and is_equal_approx(Deals.angel_chance(5, 0, 0, 0), 0.05) \
		and is_equal_approx(Deals.angel_chance(1, 2), 0.52)
	var p3c_deal_room: Dictionary = {}
	for rr in (GameState.world.get("rooms", {}) as Dictionary).values():
		if String(rr.get("type", "")) == "deal":
			p3c_deal_room = rr
	if not p3c_deal_room.is_empty():
		p3c_deal_room["dealType"] = "angel"
		p3c_deal_room["dealOffers"] = []
		p3c_deal_room["dealPicked"] = false
		ShopSystem.populate_deal(p3c_deal_room, p3c)
		deal_ok = deal_ok and (p3c_deal_room["dealOffers"] as Array).size() == 2 \
			and int(p3c_deal_room["dealOffers"][0]["containers"]) == 0
		var off0: Dictionary = p3c_deal_room["dealOffers"][0]
		p3c["x"] = float(off0["x"])
		p3c["y"] = float(off0["y"])
		GameState.room = p3c_deal_room
		p3c["soulHp"] = 0
		var angel_pick: bool = PickupSystem.try_buy_deal(p3c)
		deal_ok = deal_ok and angel_pick and bool(p3c_deal_room["dealPicked"]) \
			and bool(p3c_deal_room["dealOffers"][0]["bought"]) and bool(p3c_deal_room["dealOffers"][1]["bought"]) \
			and GameState.floorDealBought and int(GameState.angelDealsTaken) == 1 and int(p3c["soulHp"]) >= 2
		deal_ok = deal_ok and not PickupSystem.try_buy_deal(p3c)
	else:
		deal_ok = false
	GameState.new_run("duoduo", 8803, {})
	var skip0 := int(GameState.dealsSkipped)
	GameState.goto_next_floor()
	deal_ok = deal_ok and int(GameState.dealsSkipped) == skip0 + 1
	_ok("P3C-DEAL-01", deal_ok, "交易概率新公式（基础40%/跳过+15%/无伤+4%上限32%/恶魔-18%/受击-6%上限24%/夹取5-95%）；天使 2 选 1 唯一并附赠魂心；离层跳过计数+1")

	# ---- P3-C：炸弹清岩 + 隐藏门爆破（幂等）
	GameState.new_run("duoduo", 20261222, {})
	var cand: Dictionary = GameState.world.get("secretCandidate", {})
	var bomb_ok: bool = not cand.is_empty()
	if bomb_ok:
		var from_room: Dictionary = GameState.world["rooms"][String(cand["from"])]
		var to_room: Dictionary = GameState.world["rooms"][String(cand["to"])]
		from_room["grid"][1][1] = Config.G_ROCK
		var cleared: int = DungeonGenerator.clear_rocks(from_room, Config.TILE * 1.5, Config.TILE * 1.5, Config.BOMB_RADIUS)
		bomb_ok = bomb_ok and cleared >= 1 and int(from_room["grid"][1][1]) == Config.G_FLOOR
		var fc: Array = cand["fromCell"]
		var pre_closed := not bool((from_room["doors"] as Dictionary).get(String(cand["dir"]), false)) and bool(to_room.get("hiddenFromMap", false))
		var bx := (float(fc[0]) + 0.5) * Config.TILE
		var by := (float(fc[1]) + 0.5) * Config.TILE
		var opened: bool = DungeonGenerator.open_secret_if_bomb(from_room, bx, by)
		bomb_ok = bomb_ok and pre_closed and (cand.get("entries", []) as Array).size() >= 2
		bomb_ok = bomb_ok and opened and not bool(to_room["hiddenFromMap"]) \
			and bool((from_room["doors"] as Dictionary).get(String(cand["dir"]), false)) \
			and bool((to_room["doors"] as Dictionary).get(String(cand["toDir"]), false))
		bomb_ok = bomb_ok and not DungeonGenerator.open_secret_if_bomb(from_room, bx, by)
	_ok("P3C-BOMB-01", bomb_ok, "炸弹半径内 G_ROCK→G_FLOOR；命中 fromCell 打开对应隐藏门两侧、揭示并幂等")

	# ---- P3-C：牺牲房 4 档支付/奖励与拒绝
	GameState.new_run("duoduo", 8804, {})
	var p3s: Dictionary = GameState.player
	var sac_room: Dictionary = {"type": "sacrifice", "cols": 17, "rows": 11, "grid": [], "doors": {},
		"enemies": [], "chests": [], "pedestals": [], "droppedItems": [], "draws": [], "pickups": [], "bombs": []}
	Rooms.init_state(sac_room)
	p3s["soulHp"] = 1
	p3s["redHp"] = 4
	p3s["coins"] = 0
	var s1_ok: bool = Rooms.try_sacrifice(p3s, sac_room) and int(p3s["soulHp"]) == 0 \
		and int(sac_room["sacrifice"]["tier"]) == 1 and int(p3s["coins"]) == 8
	var s2_ok: bool = Rooms.try_sacrifice(p3s, sac_room) and int(p3s["redHp"]) == 3 \
		and int(sac_room["sacrifice"]["tier"]) == 2 and int(p3s["soulHp"]) >= 2
	var s3_ok: bool = Rooms.try_sacrifice(p3s, sac_room) and int(sac_room["sacrifice"]["tier"]) == 3
	var s4_ok: bool = Rooms.try_sacrifice(p3s, sac_room) and int(sac_room["sacrifice"]["tier"]) == 4
	var red_before := int(p3s["redHp"])
	Rooms.try_sacrifice(p3s, sac_room)
	var s5_ok: bool = int(sac_room["sacrifice"]["tier"]) == 4 and int(p3s["redHp"]) == red_before
	p3s["soulHp"] = 0
	p3s["redHp"] = 0
	sac_room["sacrifice"]["tier"] = 0
	Rooms.try_sacrifice(p3s, sac_room)
	var s6_ok: bool = int(sac_room["sacrifice"]["tier"]) == 0 and int(p3s["redHp"]) == 0
	_ok("P3C-SACRIFICE-01", s1_ok and s2_ok and s3_ok and s4_ok and s5_ok and s6_ok,
		"牺牲房 4 档：魂心优先/红心余量其次；档位与奖励递增；满档与生命不足拒绝且不扣")

	# ---- P3-C：诅咒房奖励
	GameState.new_run("duoduo", 8805, {})
	var curse_room: Dictionary = {"type": "curse", "cols": 17, "rows": 11, "grid": [], "doors": {},
		"enemies": [], "chests": [], "pedestals": [], "droppedItems": [], "draws": [], "pickups": [], "bombs": []}
	Rooms.init_state(curse_room)
	Rooms.grant_curse_rewards(curse_room)
	_ok("P3C-CURSE-01", (curse_room["pedestals"] as Array).size() == 1 and (curse_room["chests"] as Array).size() == 1 \
		and bool(curse_room["chests"][0].get("locked", false)) and not bool(curse_room["cursePaid"]),
		"诅咒房首次奖励：1 风险池基座 + 1 上锁风险箱；cursePaid 由进入付费流程置位")

	# ---- P3-D：修正器/契约/挑战
	var mod_r1: Dictionary = Modifiers.resolve(["CT-01"], "")
	var mod_r2: Dictionary = Modifiers.resolve(["CT-01", "CT-05"], "")
	var mod_ok: bool = bool(mod_r1["valid"]) and is_equal_approx(float(mod_r1["enemyHpMul"]), 1.25) \
		and int(mod_r1["enemyDmgAdd"]) == 1 and not bool(mod_r2["valid"])
	mod_ok = mod_ok and Contracts.total_points(["CT-01", "CT-02"]) == 3 \
		and Contracts.points("CT-05") == 2
	GameState.new_run("duoduo", 8806, {"contracts": ["CT-02"], "challenge": ""})
	mod_ok = mod_ok and int(GameState.player["bombs"]) == 0 \
		and int((GameState.run_config["modifiers"] as Dictionary).get("startBombsDelta", 0)) == -1
	GameState.new_run("duoduo", 8807, {"contracts": [], "challenge": "glasscannon"})
	mod_ok = mod_ok and int(GameState.player["redContainers"]) == 2 \
		and is_equal_approx(float(GameState.player["base"]["damage"]), float(Characters.by_id("duoduo")["damage"]) * 2.0) \
		and String(GameState.run_config["challenge"]) == "glasscannon"
	GameState.new_run("duoduo", 8808, {"contracts": [], "challenge": "notrade"})
	mod_ok = mod_ok and Modifiers.flag("dealsDisabled") and Challenges.DEFS.size() == 6 and Contracts.DEFS.size() == 5
	_ok("P3D-MOD-01", mod_ok, "5 契约/6 挑战：硬化/互斥/匮乏/玻璃大炮参数精确生效；挑战固定种子/角色/Modifiers")

	# ---- P3-D：三结局
	var end_ok: bool = Endings.resolve({"sets": {"sticky_family": true}}) == Endings.UNITY
	var old_dev := int(GameState.devilDealsTaken)
	GameState.devilDealsTaken = 0
	end_ok = end_ok and Endings.resolve({"sets": {}}) == Endings.INNOCENT
	GameState.devilDealsTaken = 1
	end_ok = end_ok and Endings.resolve({"sets": {}}) == Endings.ESCAPE
	GameState.devilDealsTaken = old_dev
	_ok("P3D-ENDING-01", end_ok, "三结局优先级：归一（任意三件套）> 清白者（无套装无恶魔交易）> 逃出地牢")

	# ---- P3-D：种子码/每日
	var sc := SeedCodec.encode(42)
	var dec: Dictionary = SeedCodec.decode(sc)
	var seed_ok: bool = sc.begins_with("DD-") and sc.length() == 12 and bool(dec["ok"]) \
		and int(dec["seed"]) == 42 and SeedCodec.encode(0) != SeedCodec.encode(1) \
		and not bool(SeedCodec.decode("DD-0000-0001")["ok"])
	var d1 := Daily.seed_for("2026-12-22")
	var d2 := Daily.seed_for("2026-12-23")
	seed_ok = seed_ok and d1 != d2 and d1 == Daily.seed_for("2026-12-22") and d1 >= 0 and d1 <= 0x7fffffff
	_ok("P3D-SEED-01", seed_ok, "种子码 %s 往返 seed=42；非法校验位拒绝；每日日期派生稳定且随日期变化" % sc)

	# ---- P3-D：档案/历史/解锁/损坏恢复
	MetaStore.set_base_dir("user://qa_meta_test/")
	for fn in ["profile.json", "run_history.json", "profile.json.corrupt", "profile.json.tmp", "run_history.json.tmp"]:
		if FileAccess.file_exists("user://qa_meta_test/" + String(fn)):
			DirAccess.remove_absolute("user://qa_meta_test/" + String(fn))
	var prof0: Dictionary = MetaStore.load_profile()
	var meta_ok: bool = int(prof0["runs"]) == 0 and (prof0["unlockedItems"] as Array).size() < Items.DEFS.size()
	for i in range(55):
		MetaStore.append_history({"i": i})
	var hist: Dictionary = MetaStore.load_history()
	meta_ok = meta_ok and (hist["runs"] as Array).size() == 50 and int(hist["runs"][49]["i"]) == 54
	MetaStore.record_run({"result": "victory", "ending": "归一", "items": ["dmg", "speed"],
		"enemies": ["piglet"], "rooms": ["start"], "challenge": "notrade", "ticks": 100, "floor": 6})
	var prof1: Dictionary = MetaStore.load_profile()
	meta_ok = meta_ok and int(prof1["runs"]) == 1 and int(prof1["wins"]) == 1 \
		and (prof1["endings"] as Array).has("归一") and (prof1["discoveredItems"] as Array).has("dmg") \
		and (prof1["unlockedItems"] as Array).has("turret") \
		and (prof1["unlockedCharacters"] as Array).has("tangtang")
	var pf := FileAccess.open("user://qa_meta_test/profile.json", FileAccess.WRITE)
	pf.store_string("not json")
	pf.close()
	var prof2: Dictionary = MetaStore.load_profile()
	meta_ok = meta_ok and int(prof2["runs"]) == 0 and FileAccess.file_exists("user://qa_meta_test/profile.json.corrupt")
	MetaStore.clear_history()
	meta_ok = meta_ok and (MetaStore.load_history()["runs"] as Array).is_empty()
	MetaStore.reset_base_dir()
	_ok("P3D-META-01", meta_ok, "档案默认 33/36 解锁；历史 55→50 裁剪；记录胜利/发现/解锁；损坏备份回空；清空历史")
	_ok("P3D-BOT-01", Bots.create("explorer") != null and Bots.create("greedy") != null,
		"ExplorerBot 与 GreedyBot 均可创建")

	# ================= P3-L：阳阴（原隐藏角色槽位）/ 雷暴 / 凶暴 / 宝库 =================
	var cdef: Dictionary = Characters.by_id("tangtang")
	var cprof: Dictionary = MetaStore.default_profile()
	var c_ok: bool = String(cdef["name"]) == "阳阴" and bool(cdef.get("hidden", false)) \
		and String(cdef["startPassive"]["id"]) == "bond_candy" \
		and not MetaStore.unlocked_characters(cprof).has("tangtang") \
		and Characters.selectable_indices(MetaStore.unlocked_characters(cprof)) == [0, 1, 2]
	cprof["wins"] = 1
	cprof = MetaStore.evaluate_unlocks(cprof)
	c_ok = c_ok and MetaStore.unlocked_characters(cprof).has("tangtang") \
		and Characters.selectable_ids(MetaStore.unlocked_characters(cprof)).has("tangtang")
	for di in range(1, 40):
		var dstr := "2026-12-%02d" % di if di <= 31 else "2027-01-%02d" % (di - 31)
		if Daily.character_for(dstr) == "tangtang":
			c_ok = false
	GameState.new_run("tangtang", 8812, {})
	var cp: Dictionary = GameState.player
	c_ok = c_ok and cp["owned"].has("bond_candy") and float(cp["moveSpeed"]) >= 173.0
	cp["shield"] = 0.0
	BuildResolver.dispatch(cp, "on_room_enter", {})
	c_ok = c_ok and float(cp["shield"]) >= 0.8
	_ok("P3L-CHARACTER-01", c_ok, "阳阴：隐藏黑框眼镜奶龙/2 红心/镜框护符/通关解锁/选角门控/每日不选隐藏")

	GameState.new_run("tangtang", 8813, {})
	var cr: Dictionary = GameState.player
	var re: Dictionary = EnemySystem.make_enemy("piglet", float(cr["x"]) + 20.0, float(cr["y"]))
	re["id"] = 9301
	re["hp"] = 100.0; re["maxHp"] = 100.0
	GameState.enemies = [re]
	GameState.bullets = [{"x": 0.0, "y": 0.0, "vx": 0.0, "vy": 0.0}]
	GameState.rage = Config.RAGE_MAX
	GameState.unleash_rage()
	var cr_ok: bool = GameState.rage < Config.RAGE_MAX and float(re["slow"]) >= 3.0 \
		and float(cr["invincible"]) >= 1.0 and float(re["hp"]) < 100.0 and GameState.bullets.is_empty()
	_ok("P3L-CHARACTER-02", cr_ok, "阳阴怒气（阴阳吐息）：清弹/短暂无敌/伤害/减速，怒气清零")

	GameState.new_run("duoduo", 8814, {})
	var st: Dictionary = GameState.player
	st["owned"] = {"thunder": true, "coil": true, "battery": true}
	BuildResolver.resolve(st)
	var set1_ok: bool = bool(st["setStorm"]) and Sets.has_set(st, "storm") \
		and Synergies.has_syn(st, "stormchain")
	st["active"] = {"def": Items.by_id("thunder")}
	st["activeReady"] = true
	var td: Array = []
	for i in range(3):
		var de: Dictionary = EnemySystem.make_enemy("piglet", float(st["x"]) + 30.0 + i * 20.0, float(st["y"]))
		de["id"] = 9400 + i
		de["hp"] = 100.0; de["maxHp"] = 100.0
		td.append(de)
	GameState.enemies = td
	ItemEffects.use_active(st)
	var hit_count := 0
	for de in td:
		if float(de["hp"]) < 100.0:
			hit_count += 1
	set1_ok = set1_ok and hit_count == 2
	var lsrc: Dictionary = EnemySystem.make_enemy("piglet", float(st["x"]) + 10.0, float(st["y"]))
	var l1: Dictionary = EnemySystem.make_enemy("piglet", float(st["x"]) + 30.0, float(st["y"]))
	var l2: Dictionary = EnemySystem.make_enemy("piglet", float(st["x"]) + 50.0, float(st["y"]))
	lsrc["id"] = 9410; l1["id"] = 9411; l2["id"] = 9412
	l1["hp"] = 100.0; l1["maxHp"] = 100.0; l2["hp"] = 100.0; l2["maxHp"] = 100.0
	GameState.enemies = [lsrc, l1, l2]
	BuildResolver._chain_lightning(st, lsrc, 1, 5.0)
	var hit2 := 0
	if float(l1["hp"]) < 100.0:
		hit2 += 1
	if float(l2["hp"]) < 100.0:
		hit2 += 1
	set1_ok = set1_ok and hit2 == 2
	_ok("P3L-SET-01", set1_ok, "雷暴：thunder/coil/battery；雷击 2 目标；线圈链 1+1 目标")

	var aff_ok: bool = RoomAffixes.DEFS.size() == 7 and int(RoomAffixes.def("fierce").get("min_floor", 0)) == 2
	var ad: Dictionary = {"dmg": 1, "speed": 1.0}
	RoomAffixes.apply_spawn({"affix": "fierce"}, ad)
	aff_ok = aff_ok and int(ad["dmg"]) == 2
	_ok("P3L-AFFIX-01", aff_ok, "凶暴词缀：min_floor=2，敌人伤害 +半格")

	# 宝库：搜索含宝库的确定性种子，校验生成约束
	var vault_seed := 0
	var vault_floor := 0
	var vault_ok := true
	var vault_found := false
	for vs in range(1, 21):
		GameState.new_run("duoduo", vs, {})
		for vf in range(1, 7):
			var vcount := 0
			var vroom: Dictionary = {}
			for rr in GameState.world["rooms"].values():
				if String(rr.get("type", "")) == "vault":
					vcount += 1
					vroom = rr
			if vcount > 1:
				vault_ok = false
			if vf < RoomRules.VAULT_MIN_FLOOR and vcount > 0:
				vault_ok = false
			if vcount == 1:
				var vkey := DungeonGenerator.key(int(vroom["gx"]), int(vroom["gy"]))
				if DungeonGenerator._degree(vroom) != 1 or (GameState.world.get("mainPath", []) as Array).has(vkey) \
						or bool(vroom.get("vaultPaid", false)) or not bool(vroom.get("finalized", false)):
					vault_ok = false
				if not bool((GameState.world.get("generation", {}) as Dictionary).get("rolls", {}).get("vault", false)):
					vault_ok = false
				if not vault_found:
					vault_found = true
					vault_seed = vs
					vault_floor = vf
			if vf < 6:
				GameState.goto_next_floor()
		if vault_found:
			break
	_ok("P3L-VAULT-01", vault_ok and vault_found,
		"宝库生成：每层≤1、1-1 不生成、死路且不占 Boss 主干、rolls.vault 一致（seed=%d floor=%d）" % [vault_seed, vault_floor])

	var vault_ok2 := false
	if vault_seed > 0:
		GameState.new_run("duoduo", vault_seed, {})
		for vi in range(1, vault_floor):
			GameState.goto_next_floor()
		var vroom2: Dictionary = _find_room("vault")
		var vkey2 := DungeonGenerator.key(int(vroom2["gx"]), int(vroom2["gy"]))
		var vneighbor: Dictionary = {}
		var vdir := ""
		for rk in (GameState.world["rooms"] as Dictionary).keys():
			var rr2: Dictionary = GameState.world["rooms"][rk]
			for dname in DungeonGenerator.DIRS.keys():
				if not bool((rr2["doors"] as Dictionary).get(dname, false)):
					continue
				var np2: Vector2i = Vector2i(int(rr2["gx"]), int(rr2["gy"])) + DungeonGenerator.DIRS[dname]
				if DungeonGenerator.key(np2.x, np2.y) == vkey2:
					vneighbor = rr2
					vdir = String(dname)
					break
			if not vneighbor.is_empty():
				break
		if not vneighbor.is_empty() and not vroom2.is_empty():
			GameState.room = vneighbor
			GameState.doorT = 0.0
			GameState.doorPhase = ""
			GameState.nextRoomEnter = {}
			vneighbor["locked"] = false
			vneighbor["sealed"] = false
			var vp: Dictionary = GameState.player
			var vrw := DungeonGenerator.room_w(vneighbor)
			var vrh := DungeonGenerator.room_h(vneighbor)
			var act := "move_left"
			match vdir:
				"e": act = "move_right"
				"n": act = "move_up"
				"s": act = "move_down"
			var cst := {"move_left": false, "move_right": false, "move_up": false, "move_down": false}
			cst[act] = true
			Controls.set_script_state(cst)
			vp["keys"] = 0
			match vdir:
				"w": vp["x"] = 0.0; vp["y"] = vrh * 0.5
				"e": vp["x"] = vrw; vp["y"] = vrh * 0.5
				"n": vp["x"] = vrw * 0.5; vp["y"] = 0.0
				"s": vp["x"] = vrw * 0.5; vp["y"] = vrh
			Controls.begin_tick(GameState.tick + 100)
			main._check_room_transition()
			var blocked_ok := GameState.nextRoomEnter.is_empty() and int(vp["keys"]) == 0
			vp["keys"] = 1
			match vdir:
				"w": vp["x"] = 0.0; vp["y"] = vrh * 0.5
				"e": vp["x"] = vrw; vp["y"] = vrh * 0.5
				"n": vp["x"] = vrw * 0.5; vp["y"] = 0.0
				"s": vp["x"] = vrw * 0.5; vp["y"] = vrh
			Controls.begin_tick(GameState.tick + 101)
			main._check_room_transition()
			var gate_ok := not GameState.nextRoomEnter.is_empty() and int(vp["keys"]) == 1
			Controls.clear_script_state()
			GameState.nextRoomEnter = {}
			GameState.doorPhase = ""
			GameState.doorT = 0.0
			main._enter_room(vroom2, "w")
			var paid_ok := int(vp["keys"]) == 0 and bool(vroom2["vaultPaid"]) \
				and (vroom2["pedestals"] as Array).size() == 2
			main._enter_room(vroom2, "w")
			var reenter_ok := int(vp["keys"]) == 0 and (vroom2["pedestals"] as Array).size() == 2
			vault_ok2 = blocked_ok and gate_ok and paid_ok and reenter_ok
	_ok("P3L-VAULT-02", vault_ok2, "宝库支付：无钥匙拒绝、有钥匙扣 1 把、首次发 2 基座、重入不再收费")

	# ================= P5-M6：探索式小地图（纯表现层，不改 GameState/摘要） =================
	var mw_s := _new_session(20261222)
	var mw_world: Dictionary = GameState.world
	var mw_rooms: Dictionary = mw_world["rooms"]
	var mw_start: Dictionary = mw_world["start"]
	var mw_v0: Dictionary = MinimapView.build(mw_world, mw_start)
	var mw_v0_keys: Dictionary = {}
	for mc in mw_v0["cells"]:
		mw_v0_keys[String(mc["key"])] = mc
	var mw_start_key := MinimapView.key(int(mw_start["gx"]), int(mw_start["gy"]))
	var mw_expected := 1
	for dn in DungeonGenerator.DIRS.keys():
		if not bool((mw_start["doors"] as Dictionary).get(dn, false)):
			continue
		var mdv: Vector2i = DungeonGenerator.DIRS[dn]
		var mnk := MinimapView.key(int(mw_start["gx"]) + mdv.x, int(mw_start["gy"]) + mdv.y)
		if mw_rooms.has(mnk) and not bool((mw_rooms[mnk] as Dictionary).get("hiddenFromMap", false)):
			mw_expected += 1
	var mw_ok: bool = mw_v0["cells"].size() == mw_expected and int(mw_v0["visited"]) == 1 \
		and mw_v0_keys.has(mw_start_key) and bool(mw_v0_keys[mw_start_key]["current"]) \
		and mw_v0["cells"].size() < mw_rooms.size()
	for mc2 in mw_v0["cells"]:
		if String(mc2["key"]) != mw_start_key and bool(mc2["visited"]):
			mw_ok = false
		if bool((mc2["room"] as Dictionary).get("hiddenFromMap", false)):
			mw_ok = false
	_ok("P5-MAP-01", mw_ok,
		"起点仅显示已访问起点+门连通邻房轮廓（%d/%d 房，已探 1）；隐藏房/远处房间不显示" % [
			mw_v0["cells"].size(), mw_rooms.size()])

	var syn_rooms: Dictionary = {
		"0,0": {"gx": 0, "gy": 0, "type": "start", "doors": {"e": true, "s": true},
			"visited": true, "cleared": false, "locked": false, "hiddenFromMap": false},
		"1,0": {"gx": 1, "gy": 0, "type": "combat", "doors": {"w": true, "e": true, "s": true},
			"visited": false, "cleared": false, "locked": false, "hiddenFromMap": false},
		"2,0": {"gx": 2, "gy": 0, "type": "treasure", "doors": {"w": true},
			"visited": false, "cleared": false, "locked": false, "hiddenFromMap": false},
		"0,1": {"gx": 0, "gy": 1, "type": "shop", "doors": {"n": true},
			"visited": false, "cleared": false, "locked": false, "hiddenFromMap": false},
		"1,1": {"gx": 1, "gy": 1, "type": "secret", "doors": {"n": true},
			"visited": false, "cleared": false, "locked": false, "hiddenFromMap": true},
	}
	var syn_world: Dictionary = {"rooms": syn_rooms}
	var sv0: Dictionary = MinimapView.build(syn_world, syn_rooms["0,0"])
	var keys0: Dictionary = {}
	for msc in sv0["cells"]:
		keys0[String(msc["key"])] = bool(msc["visited"])
	var sv0_ok: bool = sv0["cells"].size() == 3 and keys0.has("0,0") and keys0.has("1,0") \
		and keys0.has("0,1") and not keys0.has("2,0") and not keys0.has("1,1") \
		and bool(keys0["0,0"]) and not bool(keys0["1,0"]) and not bool(keys0["0,1"])
	syn_rooms["1,0"]["visited"] = true
	syn_rooms["1,0"]["locked"] = true
	var sv1: Dictionary = MinimapView.build(syn_world, syn_rooms["1,0"])
	var keys1: Dictionary = {}
	for msc in sv1["cells"]:
		keys1[String(msc["key"])] = bool(msc["visited"])
	var sv1_ok: bool = keys1.has("1,0") and bool(keys1["1,0"]) \
		and not keys1.has("2,0") and not keys1.has("1,1")
	syn_rooms["1,0"]["cleared"] = true
	syn_rooms["1,0"]["locked"] = false
	var sv2: Dictionary = MinimapView.build(syn_world, syn_rooms["1,0"])
	var keys2: Dictionary = {}
	for msc in sv2["cells"]:
		keys2[String(msc["key"])] = bool(msc["visited"])
	var c2map: Dictionary = {}
	for msc2 in sv2["cells"]:
		c2map[String(msc2["key"])] = msc2
	var sv2_ok: bool = keys2.has("2,0") and not bool(keys2["2,0"]) and c2map.has("1,1") \
		and bool(c2map["1,1"].get("clue", false)) and String(c2map["1,1"].get("icon", "")) == "crack" \
		and not bool(c2map["1,1"].get("visited", true))
	syn_rooms["1,1"]["hiddenFromMap"] = false
	var sv3: Dictionary = MinimapView.build(syn_world, syn_rooms["1,0"])
	var keys3: Dictionary = {}
	for msc in sv3["cells"]:
		keys3[String(msc["key"])] = bool(msc["visited"])
	var c3map: Dictionary = {}
	for msc3 in sv3["cells"]:
		c3map[String(msc3["key"])] = msc3
	var sv3_ok: bool = keys3.has("1,1") and not bool(keys3["1,1"]) \
		and not bool(c3map["1,1"].get("clue", true)) and String(c3map["1,1"].get("icon", "")) == "question"
	var sv_links: Array = MinimapView.links(syn_world, sv3)
	_ok("P5-MAP-02", sv0_ok and sv1_ok and sv2_ok and sv3_ok and sv_links.size() == 4,
		"清房揭示相邻轮廓：战斗中不提前揭示，清房后宝箱房轮廓出现；隐藏房清房后显示裂纹线索(crack)、爆破后转普通轮廓(?)；连廊 %d" % sv_links.size())

	var icons_ok: bool = MinimapView.icon_for({"type": "treasure", "visited": true}) == "chest" \
		and MinimapView.icon_for({"type": "boss", "visited": true}) == "skull" \
		and MinimapView.icon_for({"type": "shop", "visited": true}) == "coin" \
		and MinimapView.icon_for({"type": "vault", "visited": true}) == "key" \
		and MinimapView.icon_for({"type": "challenge", "visited": true}) == "swords" \
		and MinimapView.icon_for({"type": "sacrifice", "visited": true}) == "flame" \
		and MinimapView.icon_for({"type": "deal", "visited": true, "dealType": "angel"}) == "angel" \
		and MinimapView.icon_for({"type": "deal", "visited": true, "dealType": "devil"}) == "devil" \
		and MinimapView.icon_for({"type": "curse", "visited": true}) == "eye" \
		and MinimapView.icon_for({"type": "elite", "visited": true}) == "crown" \
		and MinimapView.icon_for({"type": "start", "visited": true}) == "flag" \
		and MinimapView.icon_for({"type": "secret", "visited": true}) == "question" \
		and MinimapView.icon_for({"type": "combat", "visited": false}) == "battle" \
		and MinimapView.icon_for({"type": "combat", "visited": true, "cleared": true}) == "cleared" \
		and MinimapView.icon_for({"type": "combat", "visited": true, "cleared": false}) == "battle"
	var mpr := MinimapView.panel_rect()
	var msize_ok: bool = mpr.size.x >= 180.0 and mpr.size.y >= 130.0 and int(sv0["cell"]) >= 24
	_ok("P5-MAP-03", icons_ok and msize_ok,
		"房型图标映射全（chest/skull/coin/key/swords/flame/angel/devil/eye/crown/flag/question/cleared/battle）；面板 %dx%d，3×3 图 cell=%d" % [
			int(mpr.size.x), int(mpr.size.y), int(sv0["cell"])])

# ---------------------------------------------------------------- scene
	# ================= P6：80 道具 / 36 本局池 / 新机制 / 交易与魂心 / 经济 / 局外 =================
	GameState.new_run("duoduo", 9901, {})
	var rp_a: Array = GameState.run_pool.duplicate()
	GameState.new_run("duoduo", 9901, {})
	var rp_b: Array = GameState.run_pool.duplicate()
	var p6_pool_ok: bool = (rp_a as Array).size() == Config.RUN_POOL_SIZE and rp_a == rp_b
	for rpid in rp_a:
		if not Items.has_id(String(rpid)):
			p6_pool_ok = false
	GameState.new_run("duoduo", 9902, {})
	GameState.room = GameState.world["start"]
	var p6n: Dictionary = GameState.player
	p6n["owned"] = {"crit": true, "claw": true, "syrup": true, "pepper": true, "focus": true, "slingshot": true,
		"miser": true, "gilded": true, "fan": true, "berserk": true, "blastpowder": true, "bombfruit": true}
	BuildResolver.resolve(p6n)
	var p6_pass_ok: bool = Synergies.has_syn(p6n, "triggerhappy") and Synergies.has_syn(p6n, "caramel") \
		and Synergies.has_syn(p6n, "sharpshooter") and Synergies.has_syn(p6n, "miserly") \
		and Sets.has_set(p6n, "blast_expert") and is_equal_approx(float(p6n["critChance"]), 0.33) \
		and is_equal_approx(float(p6n["critMul"]), 2.75) and is_equal_approx(float(p6n["tearSlow"]), 1.2) \
		and is_equal_approx(float(p6n["burnTime"]), 5.0) and is_equal_approx(float(p6n["spreadMul"]), 0.45 * 1.6 * 0.6) \
		and is_equal_approx(float(p6n["coinDmgCap"]), 1.8) and is_equal_approx(float(p6n["gildChance"]), 0.16) \
		and int(p6n["multishot"]) == 2 and float(p6n["shotSpeed"]) > 440.0 \
		and is_equal_approx(float(p6n["lowHpDmgMul"]), 1.40) and is_equal_approx(float(p6n["bombDmgMul"]), 1.5 * 1.3 * 1.25)
	# 金币动态增伤 + 红心未满增伤（狂暴）：直接验证泪弹伤害公式
	p6n["coins"] = 100
	p6n["redHp"] = p6n["redContainers"]
	p6n["aimAngle"] = 0.0
	GameState.tears.clear()
	ProjectileSystem.fire_tear(p6n)
	var tear_full: Dictionary = GameState.tears[0]
	var exp_full := (float(p6n["damage"]) + minf(floorf(100.0 / 10.0) * 0.12, float(p6n["coinDmgCap"]))) \
		* float(p6n["synDmgMult"])
	var p6_dyn_ok: bool = is_equal_approx(float(tear_full["dmg"]), exp_full) 		and is_equal_approx(ProjectileSystem.tear_damage_preview(p6n), exp_full)
	p6n["redHp"] = 1
	GameState.tears.clear()
	ProjectileSystem.fire_tear(p6n)
	var tear_low: Dictionary = GameState.tears[0]
	p6_dyn_ok = p6_dyn_ok and is_equal_approx(float(tear_low["dmg"]), exp_full * 1.40)
	# 暴击/减速/灼烧/镀金：用固定种子只验证命中后状态与概率字段接线
	var p6_tgt: Dictionary = EnemySystem.make_enemy("piglet", float(p6n["x"]) + 30.0, float(p6n["y"]))
	p6_tgt["id"] = 99501
	p6_tgt["hp"] = 500.0
	p6_tgt["maxHp"] = 500.0
	GameState.enemies = [p6_tgt]
	GameState.tears = [{
		"id": GameState.next_id(), "x": float(p6_tgt["x"]) - 2.0, "y": float(p6_tgt["y"]),
		"vx": 300.0, "vy": 0.0, "r": 5.0, "dmg": 5.0, "life": 0.5,
		"homing": false, "pierce": false, "hit": {}, "dead": false, "spark": false,
		"bounce": false, "bounces": 0, "explosive": false, "splitOnBounce": false, "splitDone": true, "trailT": 0.0,
	}]
	ProjectileSystem.update(1.0 / 60.0)
	p6_dyn_ok = p6_dyn_ok and (float(p6_tgt["hp"]) < 500.0) and float(p6_tgt.get("slow", 0.0)) > 0.5 \
		and float(p6_tgt.get("burnT", 0.0)) > 4.0 and float(p6_tgt.get("burnRate", 0.0)) > 1.0
	_ok("P6-ITEMS-01", p6_pool_ok and p6_pass_ok and p6_dyn_ok,
		"80 件池/36 本局池种子确定；新被动暴击/减速/灼烧/散布/金币增伤/血怒/爆破套装与协同数值正确")

	# 8 件新主动真实执行
	GameState.new_run("duoduo", 9903, {})
	GameState.room = GameState.world["start"]
	var p6_act_p: Dictionary = GameState.player
	p6_act_p["owned"] = {"bombfruit": true, "blastpowder": true, "pepper": true}
	BuildResolver.resolve(p6_act_p)
	var p6_active_ok := true
	# 泥扇：8 发泪弹
	GameState.tears.clear()
	ItemEffects.use_active_with(p6_act_p, "sprayfan")
	p6_active_ok = p6_active_ok and GameState.tears.size() == 8
	# 疾风糖：移速+射速计时
	ItemEffects.use_active_with(p6_act_p, "syrupspeed")
	p6_active_ok = p6_active_ok and float(p6_act_p.get("speedBoostT", 0.0)) >= 3.0 and float(p6_act_p.get("hasteT", 0.0)) >= 3.0
	# 泥沼陷阱：trapT 4 秒
	ItemEffects.use_active_with(p6_act_p, "mudtrap")
	p6_active_ok = p6_active_ok and float(p6_act_p.get("trapT", 0.0)) >= 4.0
	# 圣水：回半格红心 + 清弹
	p6_act_p["redHp"] = 3
	GameState.bullets = [{"id": 1, "x": 0.0, "y": 0.0, "r": 4.0, "vx": 0.0, "vy": 0.0, "life": 1.0, "dead": false}]
	ItemEffects.use_active_with(p6_act_p, "holywater")
	p6_active_ok = p6_active_ok and int(p6_act_p["redHp"]) == 4 and GameState.bullets.is_empty()
	# 铁皮：2 秒护盾并震退
	p6_act_p["shield"] = 0.0
	var p6_iron_e: Dictionary = EnemySystem.make_enemy("piglet", float(p6_act_p["x"]) + 40.0, float(p6_act_p["y"]))
	p6_iron_e["id"] = 99502
	p6_iron_e["kbx"] = 0.0
	GameState.enemies = [p6_iron_e]
	ItemEffects.use_active_with(p6_act_p, "ironhide")
	p6_active_ok = p6_active_ok and float(p6_act_p["shield"]) >= 2.0 and absf(float(p6_iron_e["kbx"])) > 1.0
	# 招财铃：吸取金币/钥匙/炸弹
	p6_act_p["coins"] = 0; p6_act_p["keys"] = 0; p6_act_p["bombs"] = 0
	GameState.pickups = [
		{"id": GameState.next_id(), "kind": "coin", "x": 20.0, "y": 20.0, "t": 0.0},
		{"id": GameState.next_id(), "kind": "coin", "x": 30.0, "y": 20.0, "t": 0.0},
		{"id": GameState.next_id(), "kind": "key", "x": 40.0, "y": 20.0, "t": 0.0},
		{"id": GameState.next_id(), "kind": "bomb", "x": 50.0, "y": 20.0, "t": 0.0},
	]
	ItemEffects.use_active_with(p6_act_p, "goldmagnet")
	p6_active_ok = p6_active_ok and int(p6_act_p["coins"]) == 2 and int(p6_act_p["keys"]) == 1 \
		and int(p6_act_p["bombs"]) == 1 and GameState.pickups.is_empty()
	# 炸弹果：脚下爆炸伤敌且不消耗库存
	p6_act_p["bombs"] = 0
	p6_act_p["invincible"] = 0.0
	var p6_bomb_e: Dictionary = EnemySystem.make_enemy("piglet", float(p6_act_p["x"]) + 24.0, float(p6_act_p["y"]))
	p6_bomb_e["id"] = 99503
	p6_bomb_e["hp"] = 100.0; p6_bomb_e["maxHp"] = 100.0
	GameState.enemies = [p6_bomb_e]
	ItemEffects.use_active_with(p6_act_p, "bombfruit")
	p6_active_ok = p6_active_ok and float(p6_bomb_e["hp"]) < 100.0 and float(p6_act_p["invincible"]) > 0.0
	# 魂契：红心转魂心 + 护盾
	p6_act_p["redHp"] = 4
	p6_act_p["soulHp"] = 0
	p6_act_p["soulCapBonus"] = 0
	ItemEffects.use_active_with(p6_act_p, "soulpact")
	p6_active_ok = p6_active_ok and int(p6_act_p["redHp"]) == 3 and int(p6_act_p["soulHp"]) == 2 and float(p6_act_p["shield"]) >= 1.0
	_ok("P6-ITEMS-02", p6_active_ok,
		"8 件新主动：泥扇 8 弹/疾风糖双加速/泥沼陷阱/圣水回血红心清弹/铁皮护盾击退/招财铃吸物/炸弹果无库存爆炸/魂契转魂心")

	# 敌人逐层成长与第 3 章伤害
	GameState.new_run("duoduo", 9904, {})
	GameState.floor = 1
	var es1: Dictionary = EnemySystem.make_enemy("piglet", 60.0, 60.0)
	GameState.floor = 6
	var es6: Dictionary = EnemySystem.make_enemy("piglet", 60.0, 60.0)
	var p6_scale_ok: bool = is_equal_approx(float(es1["hp"]), 3.0) and is_equal_approx(float(es6["hp"]), 3.0 * Enemies.floor_hp_mul(6)) \
		and int(es1["dmg"]) == 1 and int(es6["dmg"]) == 2
	_ok("P6-SCALE-01", p6_scale_ok,
		"普怪逐层 HP×(1+0.15×(floor-1))、第3章伤害+1半格；第6层猪 HP=%.2f dmg=%d" % [float(es6["hp"]), int(es6["dmg"])])

	# 商店刷新金币出口（5 金币）
	GameState.new_run("duoduo", 9905, {})
	var p6_shop_p: Dictionary = GameState.player
	var shop_room6 := {"type": "shop", "shopkeep": {"x": 100.0, "y": 80.0}, "shopItems": [
		{"id": 1, "x": 100.0, "y": 120.0, "kind": "item", "item": GameState.roll_item("shop"), "basePrice": 12, "price": 12, "bought": false},
		{"id": 2, "x": 148.0, "y": 120.0, "kind": "item", "item": GameState.roll_item("shop"), "basePrice": 12, "price": 12, "bought": false},
		{"id": 3, "x": 196.0, "y": 120.0, "kind": "consumable", "item": Consumables.by_id("cons_key").duplicate(true), "basePrice": 5, "price": 5, "bought": false},
	]}
	GameState.room = shop_room6
	p6_shop_p["x"] = 100.0; p6_shop_p["y"] = 80.0; p6_shop_p["coins"] = 7
	var reroll1 := PickupSystem.try_reroll_shop(p6_shop_p)
	var p6_shop_ok: bool = reroll1 and int(p6_shop_p["coins"]) == 2 and String(shop_room6["shopItems"][2]["item"]["id"]) != "cons_key" \
		and String(shop_room6["shopItems"][0]["item"]["id"]) != ""
	p6_shop_p["coins"] = 1
	PickupSystem.try_reroll_shop(p6_shop_p)
	p6_shop_ok = p6_shop_ok and int(p6_shop_p["coins"]) == 1
	_ok("P6-ECON-01", p6_shop_ok, "商店老板处 E 花 5 金币刷新 3 格未购商品；金币不足拒绝且不扣费")

	# 局外解锁：新增 3 件锁定道具与提示
	var p6_prof: Dictionary = MetaStore.default_profile()
	var p6_meta_ok: bool = (MetaStore.unlock_hints(p6_prof) as Array).size() == 8 \
		and not MetaStore.default_unlocked_items().has("sprayfan") \
		and not MetaStore.default_unlocked_items().has("blastpowder") \
		and not MetaStore.default_unlocked_items().has("soulpact")
	p6_prof["wins"] = 3
	p6_prof["runs"] = 6
	p6_prof["endings"] = ["归一", "清白者"]
	p6_prof = MetaStore.evaluate_unlocks(p6_prof)
	p6_meta_ok = p6_meta_ok and (p6_prof["unlockedItems"] as Array).has("sprayfan") \
		and (p6_prof["unlockedItems"] as Array).has("blastpowder") \
		and (p6_prof["unlockedItems"] as Array).has("soulpact")
	_ok("P6-META-01", p6_meta_ok, "新增 3 件锁定道具（3 胜/2 结局/6 局）与 8 条解锁提示；达成后自动解锁")

	# P6-AUDIT-01：描述数值真实生效（贪心偶像金币掉落）+ 预览射速/多重与实际发射一致
	GameState.new_run("duoduo", 9910, {})
	var aud: Dictionary = GameState.player
	aud["owned"] = {"greedy": true}
	BuildResolver.resolve(aud)
	var aud_greedy_ok: bool = is_equal_approx(float(aud["coinDropBonus"]), 0.08) \
		and is_equal_approx(BuildResolver.price_coupon(aud), 0.10)
	aud["owned"] = {"greedy": true, "lifesteal": true}
	BuildResolver.resolve(aud)
	aud_greedy_ok = aud_greedy_ok and Synergies.has_syn(aud, "bloodgreed") \
		and is_equal_approx(float(aud["coinDropBonus"]), 0.16) \
		and is_equal_approx(BuildResolver.price_coupon(aud), 0.15)
	aud["owned"] = {"rate": true, "fan": true}
	BuildResolver.resolve(aud)
	aud["frenzyT"] = 1.0
	aud["hasteT"] = 1.0
	aud["gluttonT"] = 1.0
	aud["aimAngle"] = 0.0
	GameState.tears.clear()
	ProjectileSystem.fire_tear(aud)
	var aud_iv := ProjectileSystem.tear_interval_preview(aud)
	var aud_cnt := ProjectileSystem.tear_count_preview(aud)
	var aud_preview_ok: bool = is_equal_approx(float(aud["fireT"]), aud_iv) and GameState.tears.size() == aud_cnt \
		and int(aud_cnt) == 2 and is_equal_approx(aud_iv, float(aud["fireCd"]) * 0.8 * 0.5 * 0.74)
	_ok("P6-AUDIT-01", aud_greedy_ok and aud_preview_ok,
		"贪心偶像金币掉落+8%（血金合计+16%、折扣10%/+5%）；狂暴/疾风糖/暴食下的预览射速与多重与实际发射一致")

	# P6-AUDIT-02：交易概率面板 = 公式 = 掷出阈值；已定后显示 100%/0%
	GameState.new_run("duoduo", 9911, {})
	GameState.devilDealsTaken = 0
	GameState.dealsSkipped = 1
	GameState.floorNoHitRooms = 3
	GameState.floorHits = 1
	var aud_exp_angel := Deals.angel_chance(0, 1, 3, 1)
	var aud_display_live := Deals.display_angel_chance()
	Rng.reset_run(424242)
	var aud_sample := Rng.randf("generation")
	Rng.reset_run(424242)
	var aud_rolled := Deals.roll_type(0, 1, 3, 1)
	var aud_roll_ok: bool = aud_rolled == ("angel" if aud_sample < aud_exp_angel else "devil")
	var aud_deal_room: Dictionary = _find_room("deal")
	var aud_fixed_ok := false
	if not aud_deal_room.is_empty():
		aud_deal_room["dealType"] = "angel"
		var fa := Deals.display_angel_chance()
		aud_deal_room["dealType"] = "devil"
		var fd := Deals.display_angel_chance()
		aud_fixed_ok = is_equal_approx(fa, 1.0) and is_equal_approx(fd, 0.0)
	_ok("P6-AUDIT-02", is_equal_approx(aud_exp_angel, 0.61) and is_equal_approx(aud_display_live, 0.61) \
		and aud_roll_ok and aud_fixed_ok,
		"交易概率面板=公式=掷出阈值（0.61）；天使/恶魔已定后显示100%%/0%%")

	# P6-AUDIT-03：商店刷新价格与当前折扣一致（购买幸运道具/重进商店后）
	GameState.new_run("duoduo", 9912, {})
	var aud_shop_p: Dictionary = GameState.player
	var aud_shop_room := {"type": "shop", "shopItems": [
		{"basePrice": 12, "price": 12, "bought": false},
		{"basePrice": 18, "price": 18, "bought": true},
	]}
	aud_shop_p["luck"] = 0.0
	ShopSystem.refresh_prices(aud_shop_room, aud_shop_p)
	var aud_p0 := int(aud_shop_room["shopItems"][0]["price"])
	aud_shop_p["luck"] = 5.0
	ShopSystem.refresh_prices(aud_shop_room, aud_shop_p)
	var aud_p1 := int(aud_shop_room["shopItems"][0]["price"])
	var aud_p2 := int(aud_shop_room["shopItems"][1]["price"])
	_ok("P6-AUDIT-03", aud_p0 == 12 and aud_p1 == Economy.shop_price(12, 5.0, BuildResolver.price_coupon(aud_shop_p)) \
		and aud_p1 < aud_p0 and aud_p2 == 18,
		"商店未购商品按当前幸运/折扣重算（%d→%d 金币），已购商品价格不变" % [aud_p0, aud_p1])

	# P6-BOMB-01：抛投手套
	GameState.new_run("duoduo", 9920, {})
	GameState.room = GameState.world["start"]
	var p6b_p: Dictionary = GameState.player
	p6b_p["owned"] = {"tossglove": true}
	BuildResolver.resolve(p6b_p)
	p6b_p["x"] = 80.0
	p6b_p["y"] = 88.0
	p6b_p["aimAngle"] = 0.0
	p6b_p["bombs"] = 3
	var p6b_land := PickupSystem.bomb_landing_point(p6b_p)
	var p6b_throw_ok: bool = p6b_land.x > float(p6b_p["x"]) + 20.0 and p6b_land.x <= float(p6b_p["x"]) + Config.BOMB_THROW_DIST + 0.01 and absf(p6b_land.y - float(p6b_p["y"])) < 0.01
	GameState.bombs.clear()
	PickupSystem.place_bomb(p6b_p)
	p6b_throw_ok = p6b_throw_ok and GameState.bombs.size() == 1 and is_equal_approx(float(GameState.bombs[0]["x"]), p6b_land.x) and int(p6b_p["bombs"]) == 2
	p6b_p["bombs"] = 1
	p6b_p["y"] = DungeonGenerator.room_h(GameState.room) - 30.0
	p6b_p["aimAngle"] = PI * 0.5
	var p6b_land_wall := PickupSystem.bomb_landing_point(p6b_p)
	p6b_throw_ok = p6b_throw_ok and p6b_land_wall.y <= DungeonGenerator.room_h(GameState.room) - Config.TILE and p6b_land_wall.y >= float(p6b_p["y"])
	GameState.new_run("duoduo", 9921, {})
	GameState.room = GameState.world["start"]
	var p6b_p0: Dictionary = GameState.player
	p6b_p0["x"] = 64.0
	p6b_p0["y"] = 64.0
	p6b_p0["aimAngle"] = 0.0
	p6b_p0["bombs"] = 1
	GameState.bombs.clear()
	PickupSystem.place_bomb(p6b_p0)
	p6b_throw_ok = p6b_throw_ok and GameState.bombs.size() == 1 and is_equal_approx(float(GameState.bombs[0]["x"]), 64.0) and is_equal_approx(float(GameState.bombs[0]["y"]), 64.0)
	_ok("P6-BOMB-01", p6b_throw_ok, "抛投手套：落点=实际放置（<=84px，撞墙停止）；无手套仍放脚下")

	# P6-BOMB-02：矿工帽 / 热熔粉 / 炸弹开箱直接获得道具
	GameState.new_run("duoduo", 9922, {})
	GameState.room = GameState.world["start"]
	var p6b_p2: Dictionary = GameState.player
	p6b_p2["owned"] = {"minerhelmet": true, "thermite": true}
	BuildResolver.resolve(p6b_p2)
	var p6b_room2: Dictionary = GameState.room
	p6b_p2["x"] = 100.0
	p6b_p2["y"] = 90.0
	p6b_p2["invincible"] = 1.0
	for p6b_rc in [[5, 3], [5, 4], [5, 5], [6, 3], [5, 6], [6, 4], [4, 4], [4, 5], [5, 2], [6, 2]]:
		p6b_room2["grid"][int(p6b_rc[0])][int(p6b_rc[1])] = Config.G_ROCK
	p6b_room2["grid"][6][5] = Config.G_MUD
	p6b_room2["grid"][7][3] = Config.G_ICE
	p6b_room2["grid"][7][4] = Config.G_LAVA
	GameState.chests = [{"id": 992201, "x": 105.0, "y": 90.0, "open": false, "locked": true, "item": Items.by_id("dmg"), "room": p6b_room2}]
	GameState.pickups.clear()
	GameState.draws.clear()
	GameState.tears.clear()
	GameState.enemies = []
	GameState.bombs = [{"id": 992202, "x": 100.0, "y": 90.0, "t": 0.0, "room": p6b_room2, "blasted": false}]
	Combat.explode_bomb(GameState.bombs[0])
	var p6b_rock_ok: bool = int(p6b_room2["grid"][5][3]) == Config.G_FLOOR and int(p6b_room2["grid"][5][4]) == Config.G_FLOOR and int(p6b_room2["grid"][4][4]) == Config.G_FLOOR
	var p6b_hazard_ok: bool = int(p6b_room2["grid"][5][6]) == Config.G_FLOOR and int(p6b_room2["grid"][6][4]) == Config.G_FLOOR and int(p6b_room2["grid"][6][5]) == Config.G_FLOOR and int(p6b_room2["grid"][7][3]) == Config.G_FLOOR and int(p6b_room2["grid"][7][4]) == Config.G_FLOOR
	var p6b_chest_ok: bool = bool(GameState.chests[0]["open"]) and (p6b_p2["owned"] as Dictionary).has("dmg")
	var p6b_drop_n: int = GameState.pickups.size() + GameState.draws.size()
	var p6b_miner_ok: bool = p6b_drop_n > 0
	var p6b_ember_ok: bool = is_equal_approx(float(p6b_p2.get("emberT", 0.0)), Config.BOMB_BURN_TIME) and is_equal_approx(float(p6b_p2.get("emberX", 0.0)), 100.0)
	var p6b_be: Dictionary = EnemySystem.make_enemy("piglet", 110.0, 100.0)
	p6b_be["id"] = 992203
	p6b_be["hp"] = 100.0
	p6b_be["maxHp"] = 100.0
	GameState.enemies = [p6b_be]
	PlayerSystem._tick_bomb_ember(p6b_p2, 0.25)
	p6b_ember_ok = p6b_ember_ok and float(p6b_be["hp"]) < 100.0 and float(p6b_be.get("slow", 0.0)) > 0.0
	_ok("P6-BOMB-02", p6b_rock_ok and p6b_hazard_ok and p6b_chest_ok and p6b_miner_ok and p6b_ember_ok,
		"炸弹清岩/热熔粉固化泥冰熔岩→地板；矿工帽掉落 %d 件资源；炸弹开箱直接获得道具；余烬区造成伤害+减速" % p6b_drop_n)

	# P6-BOMB-03：震荡引信（眩晕/打断/破盾）与集束雷管（破片/连锁）
	GameState.new_run("duoduo", 9923, {})
	GameState.room = GameState.world["start"]
	var p6b_p3: Dictionary = GameState.player
	p6b_p3["owned"] = {"shockfuse": true, "clusterfuse": true}
	BuildResolver.resolve(p6b_p3)
	p6b_p3["x"] = 76.0
	p6b_p3["y"] = 56.0
	p6b_p3["invincible"] = 1.0
	var p6b_room3: Dictionary = GameState.room
	var p6b_e3: Dictionary = EnemySystem.make_enemy("golem", 92.0, 56.0)
	p6b_e3["id"] = 992301
	p6b_e3["hp"] = 200.0
	p6b_e3["maxHp"] = 200.0
	p6b_e3["ward"] = 2
	p6b_e3["state"] = "slam_wind"
	p6b_e3["stateT"] = 0.5
	p6b_e3["telegraph"] = true
	p6b_e3["telegraphKind"] = "circle"
	GameState.enemies = [p6b_e3]
	GameState.tears.clear()
	GameState.bombs.clear()
	var p6b_b3a := {"id": 992302, "x": 76.0, "y": 56.0, "t": 0.0, "room": p6b_room3, "blasted": false}
	var p6b_b3b := {"id": 992303, "x": 92.0, "y": 56.0, "t": 1.0, "room": p6b_room3, "blasted": false}
	GameState.bombs = [p6b_b3a, p6b_b3b]
	Combat.explode_bomb(p6b_b3a)
	var p6b_shock_ok: bool = float(p6b_e3.get("stunT", 0.0)) >= Config.BOMB_STUN_TIME - 0.01 and int(p6b_e3["ward"]) == 0 and String(p6b_e3["state"]) == "idle" and not bool(p6b_e3["telegraph"])
	p6b_e3["cd"] = 0.0
	GameState.bullets.clear()
	EnemySystem.update(0.1)
	p6b_shock_ok = p6b_shock_ok and float(p6b_e3["stunT"]) > 0.0 and String(p6b_e3["state"]) == "idle" and GameState.bullets.is_empty()
	var p6b_cluster_ok: bool = GameState.tears.size() >= 6 and float(p6b_b3b["t"]) <= 0.08
	_ok("P6-BOMB-03", p6b_shock_ok and p6b_cluster_ok,
		"震荡引信：眩晕1.2s/打断砸地预警/清空2层护盾且眩晕期间不行动；集束雷管：6破片泪弹+连锁引爆邻近炸弹")

	# P6：门洞通行走廊（偏移门中心也能通过；锁门时不生效）
	GameState.new_run("duoduo", 9906, {})
	var door_room: Dictionary = GameState.world["start"]
	var dcell: Vector2i = DungeonGenerator.door_cell(door_room, "w")
	var dcx := (float(dcell.x) + 0.5) * Config.TILE
	var dcy := (float(dcell.y) + 0.5) * Config.TILE
	var door_no_grace := DungeonGenerator.point_hits_solid(door_room, dcx, dcy + 9.0, false, false)
	var door_grace := DungeonGenerator.point_hits_solid(door_room, dcx, dcy + 9.0, false, true)
	door_room["locked"] = true
	var door_locked := DungeonGenerator.point_hits_solid(door_room, dcx, dcy + 9.0, false, true)
	door_room["locked"] = false
	_ok("P6-DOOR-01", door_no_grace and not door_grace and door_locked,
		"门洞通行走廊：偏移 9px 无宽限撞墙 / 有宽限可过 / 锁门仍阻挡")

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

	# P6：连击/评级机制已移除（击杀不再累积连击或评级）
	s = _new_session(1202)
	var p: Dictionary = GameState.player
	for i in range(4):
		Depth.on_kill(EnemySystem.make_enemy("piglet", float(p["x"]) + 10.0, float(p["y"])))
	_ok("SCENE-04", GameState.get("combo") == null and GameState.get("bestCombo") == null, "combo/grade removed")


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
	GameState.set_state(GameState.ST_DEATH)
	s.tick({"confirm": true})
	_ok("SCENE-10", GameState.state == GameState.ST_FLOOR and GameState.kills == 0,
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
		_ok("SCENE-11", false, "no final floor boss room")

	# 诅咒房进入支付：无半心阻止、足够时扣 1 半心、奖励只发一次
	var sc2 := _new_session(1)
	var croom: Dictionary = {}
	for cf in range(1, 7):
		croom = _find_room("curse")
		if not croom.is_empty():
			break
		if cf < 6:
			GameState.goto_next_floor()
	if not croom.is_empty():
		var ckey := DungeonGenerator.key(int(croom["gx"]), int(croom["gy"]))
		var cneigh: Dictionary = {}
		var cdir := ""
		for rk in (GameState.world["rooms"] as Dictionary).keys():
			var rr3: Dictionary = GameState.world["rooms"][rk]
			for dname in DungeonGenerator.DIRS.keys():
				if not bool((rr3["doors"] as Dictionary).get(dname, false)):
					continue
				var np3: Vector2i = Vector2i(int(rr3["gx"]), int(rr3["gy"])) + DungeonGenerator.DIRS[dname]
				if DungeonGenerator.key(np3.x, np3.y) == ckey:
					cneigh = rr3
					cdir = String(dname)
					break
			if not cneigh.is_empty():
				break
		var cgate_ok := false
		var cpay_ok := false
		if not cneigh.is_empty():
			GameState.room = cneigh
			GameState.doorT = 0.0
			GameState.doorPhase = ""
			GameState.nextRoomEnter = {}
			cneigh["locked"] = false
			cneigh["sealed"] = false
			var cp2: Dictionary = GameState.player
			var crw := DungeonGenerator.room_w(cneigh)
			var crh := DungeonGenerator.room_h(cneigh)
			var cact := "move_left"
			match cdir:
				"e": cact = "move_right"
				"n": cact = "move_up"
				"s": cact = "move_down"
			var cst2 := {"move_left": false, "move_right": false, "move_up": false, "move_down": false}
			cst2[cact] = true
			Controls.set_script_state(cst2)
			cp2["soulHp"] = 0
			cp2["redHp"] = 0
			match cdir:
				"w": cp2["x"] = 0.0; cp2["y"] = crh * 0.5
				"e": cp2["x"] = crw; cp2["y"] = crh * 0.5
				"n": cp2["x"] = crw * 0.5; cp2["y"] = 0.0
				"s": cp2["x"] = crw * 0.5; cp2["y"] = crh
			Controls.begin_tick(GameState.tick + 200)
			main._check_room_transition()
			var cblocked := GameState.nextRoomEnter.is_empty() and int(cp2["redHp"]) == 0 \
				and int(cp2["soulHp"]) == 0
			cp2["redHp"] = 4
			match cdir:
				"w": cp2["x"] = 0.0; cp2["y"] = crh * 0.5
				"e": cp2["x"] = crw; cp2["y"] = crh * 0.5
				"n": cp2["x"] = crw * 0.5; cp2["y"] = 0.0
				"s": cp2["x"] = crw * 0.5; cp2["y"] = crh
			Controls.begin_tick(GameState.tick + 201)
			main._check_room_transition()
			var copen := not GameState.nextRoomEnter.is_empty() and int(cp2["redHp"]) == 4
			Controls.clear_script_state()
			GameState.nextRoomEnter = {}
			GameState.doorPhase = ""
			GameState.doorT = 0.0
			main._enter_room(croom, "w")
			var pay1 := bool(croom.get("cursePaid", false)) and int(cp2["redHp"]) == 3 \
				and (croom["pedestals"] as Array).size() == 1 and (croom["chests"] as Array).size() == 1
			main._enter_room(croom, "w")
			var pay2 := int(cp2["redHp"]) == 3 and (croom["pedestals"] as Array).size() == 1 \
				and (croom["chests"] as Array).size() == 1
			cgate_ok = cblocked and copen
			cpay_ok = pay1 and pay2
		_ok("SCENE-12", cgate_ok and cpay_ok,
			"诅咒房：无半心阻止进入；足够半心进入扣 1 半心并只发一次奖励；重入不重复")
	else:
		_ok("SCENE-12", false, "no curse room generated")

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
		for key in ["damage", "shotSpeed", "fireCd", "moveSpeed", "x", "y", "range", "invincible", "shield"]:
			var v := float(p.get(key, 0.0))
			if not _finite(v):
				p_bad = true
			if key in ["shield", "invincible"] and v < 0.0:
				p_bad = true
		var rc := int(p.get("redContainers", 0))
		var rh := int(p.get("redHp", 0))
		var sh := int(p.get("soulHp", 0))
		if rc < 2 or rc > Config.MAX_RED_HALF or rh < 0 or rh > rc or sh < 0 or sh > Config.SOUL_CAP_HALF:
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
				"branchExtra": int(af["branchExtra"]), "code": String(af["code"]),
				"finalized": bool(af["finalized"]), "secretFallback": String(af["secretFallback"]),
				"generationFallbacks": (af["generationFallbacks"] as Array).duplicate()})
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

func _run_extra_boss_floor(floor_n: int) -> Dictionary:
	var s := _new_session(20261222, "duoduo", true)
	GameState.floor = floor_n
	GameState.start_floor()
	main._sync_world()
	_to_play(s, 240)
	var br: Dictionary = _find_room("boss")
	if br.is_empty():
		return {"ok": false, "name": "", "ticks": 0}
	main._enter_room(br, "w")
	GameState.doorT = 0.0
	GameState.doorPhase = ""
	var b: Dictionary = {}
	for e in GameState.enemies:
		if Enemies.is_boss(String(e["name"])):
			b = e
	if b.is_empty():
		return {"ok": false, "name": "", "ticks": 0}
	# P6 测试模式满 80 道具后 DPS 显著提高；为保证新 Boss 的预警阶段可被观测，单独放大测试用血量。
	b["maxHp"] = float(b["maxHp"]) * 24.0
	b["hp"] = b["maxHp"]
	var saw_phase2 := false
	var saw_telegraph := false
	var ticks := 0
	var p: Dictionary = GameState.player
	while ticks < 2400 and not bool(b.get("dead", false)) and not bool(p.get("dead", false)):
		var dx := float(b["x"]) - float(p["x"])
		var dy := float(b["y"]) - float(p["y"])
		s.tick(_boss_actions(dx, dy, ticks))
		if bool(b.get("phase2", false)):
			saw_phase2 = true
		if bool(b.get("telegraph", false)):
			saw_telegraph = true
		ticks += 1
	var nm := String(b["name"])
	return {"ok": bool(b.get("dead", false)) and saw_phase2 and saw_telegraph
		and nm == Enemies.boss_for_floor(floor_n), "name": nm, "ticks": ticks,
		"phase2": saw_phase2, "telegraph": saw_telegraph, "dead": bool(b.get("dead", false))}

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
	# 测试模式满 80 道具后 DPS 很高：放大 Boss/核心血量，保证预警与阶段转换可被观测。
	boss["maxHp"] = float(boss["maxHp"]) * 6.0
	boss["hp"] = boss["maxHp"]
	boss["coreMaxHp"] = float(boss.get("coreMaxHp", 0.0)) * 6.0
	boss["coreHp"] = boss["coreMaxHp"]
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
	_ok("BOSS-01", bool(boss.get("dead", false)), "boss=%s killed ticks=%d kills=%d pdead=%s pq=%d/%d" % [
		boss_name, ticks, GameState.kills, str(p.get("dead", false)),
		int(p.get("redHp", 0)) + int(p.get("soulHp", 0)), int(p.get("redContainers", 0))])
	_ok("BOSS-02", saw_phase2, "phase2 observed=%s" % str(saw_phase2))
	_ok("BOSS-03", saw_telegraph, "telegraph observed=%s" % str(saw_telegraph))
	_ok("BOSS-04", GameState.kills >= kills0 + 1, "kill count incremented: %d -> %d" % [kills0, GameState.kills])
	_ok("BOSS-05", bool(boss_room.get("exit", false)) and bool(boss_room.get("cleared", false)),
		"exit=%s cleared=%s" % [str(boss_room.get("exit", false)), str(boss_room.get("cleared", false))])
	if bool(boss.get("dead", false)):
		# 清完残余小怪（Boss 召唤物；kill_enemy 已批量击杀，保险起见再清一次）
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
	var extra_ok := true
	var extra_parts: Array = []
	for ef in [2, 4]:
		var er := _run_extra_boss_floor(ef)
		extra_parts.append("%d-%s(ticks=%d,p2=%s,tel=%s)" % [
			ef, str(er.get("name", "?")), int(er.get("ticks", 0)),
			str(er.get("phase2", false)), str(er.get("telegraph", false))])
		if not bool(er.get("ok", false)):
			extra_ok = false
	_ok("BOSS-07", extra_ok, "章末新 Boss 流程（2/4 层）：%s" % " ".join(extra_parts))
