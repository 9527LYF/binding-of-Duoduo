class_name Combat
## 战斗规则集：伤害结算、掉落、清房、Boss 出口与炸弹。

static func hit_enemy(e: Dictionary, dmg: float, ang: float, pierce: bool) -> void:
	if e.get("dead", false):
		return
	if int(e.get("ward", 0)) > 0 and dmg > 0.0:
		e["ward"] = int(e["ward"]) - 1
		dmg *= 0.5
	if float(e.get("frozen", 0.0)) > 0.0 and Depth.has_syn("frostbite"):
		dmg *= 1.35
	if float(e.get("phaseInvuln", 0.0)) > 0.0:
		Effects.world_text(e["x"], float(e["y"]) - 30.0, "无敌", false,
			Color(0.78, 0.84, 1.0))
		return
	if bool(e.get("coreActive", false)) and dmg > 0.0:
		e["coreHp"] = maxf(0.0, float(e["coreHp"]) - dmg)
		dmg *= Config.BOSS_CORE_DAMAGE_MULT
		if float(e["coreHp"]) <= 0.0:
			e["coreActive"] = false
			e["weakT"] = Config.BOSS_WEAK_DURATION
			e["coreRespawnT"] = Config.BOSS_CORE_RESPAWN
			Effects.world_text(e["x"], float(e["y"]) - 36.0, "核心破坏 · 虚弱！", true,
				Color(1.0, 0.72, 0.38))
			Effects.ring_wave(e["x"], e["y"], Color(0.55, 0.82, 1.0))
			AudioDirector.boss_hurt()
			GameState.add_shake(6.0)
	elif float(e.get("weakT", 0.0)) > 0.0:
		dmg *= 2.0
	e["hp"] = float(e["hp"]) - dmg
	e["flash"] = 0.09
	var kb := (60.0 + (0.0 if pierce else 20.0)) * float(GameState.player.get("kbMul", 1.0))
	e["kbx"] = float(e.get("kbx", 0.0)) + cos(ang) * kb
	e["kby"] = float(e.get("kby", 0.0)) + sin(ang) * kb
	GameState.damageDealt += dmg
	GameState.add_rage(dmg)
	Effects.blood_splash(float(e["x"]), float(e["y"]))
	Effects.hit_spark(float(e["x"]), float(e["y"]), ang)
	if Config.QUALITY_ENABLED:
		GameState.add_shake(2.4)
		if Effects.roll_hit_impact():
			Effects.hit_impact(float(e["x"]), float(e["y"]))
	var p: Dictionary = GameState.player
	if float(p.get("freezeChance", 0.0)) > 0.0 and not Enemies.is_boss(String(e["name"])):
		if Rng.randf("combat") < float(p["freezeChance"]):
			e["frozen"] = 1.6 * float(p.get("freezeDurMul", 1.0))
	AudioDirector.hit()
	if float(e["hp"]) <= 0.0:
		kill_enemy(e)

static func damage_enemy(e: Dictionary, dmg: float, ang: float = 0.0) -> void:
	hit_enemy(e, dmg, ang, false)

## P6：持续伤害（灼烧等）直接扣血，不施加击退/不触发命中特效，死亡走正常 kill_enemy。
static func apply_dot(e: Dictionary, dmg: float) -> void:
	if e.get("dead", false) or dmg <= 0.0:
		return
	e["hp"] = float(e["hp"]) - dmg
	e["flash"] = maxf(float(e.get("flash", 0.0)), 0.05)
	GameState.damageDealt += dmg
	Effects.hit_spark(float(e["x"]), float(e["y"]), 0.0)
	if float(e["hp"]) <= 0.0:
		kill_enemy(e)

static func kill_enemy(e: Dictionary) -> void:
	if e.get("dead", false):
		return
	e["dead"] = true
	e["deadAt"] = GameState.time
	GameState.kills += 1
	GameState.damageDealt += 999.0   # 旧版原有行为
	if Config.QUALITY_ENABLED:
		GameState.hitstop = maxf(GameState.hitstop, Config.QUALITY_HITSTOP)
		GameState.add_shake(5.0)
		Effects.hit_impact(float(e["x"]), float(e["y"]), Color(1.0, 0.86, 0.45))
	var p: Dictionary = GameState.player
	var is_boss := Enemies.is_boss(String(e["name"]))
	if is_boss:
		for o in GameState.enemies:
			if not o.get("dead", false) and o["id"] != e["id"]:
				o["dead"] = true
				o["deadAt"] = GameState.time
		drop_boss_loot(e)
		AudioDirector.boss_dead()
		GameState.add_shake(8.0)
		EventBus.boss_killed.emit(e)
	else:
		if String(e.get("behavior", "")) == "bomber":
			for i in range(8):
				ProjectileSystem.fire_enemy_bullet(float(e["x"]), float(e["y"]),
					TAU * float(i) / 8.0 + float(e.get("t", 0.0)), 96.0, 1)
			Effects.ring_wave(float(e["x"]), float(e["y"]), Color(1.0, 0.55, 0.3))
		drop_loot(e)
		Effects.death_burst(float(e["x"]), float(e["y"]))
		AudioDirector.kill()
	if GameState.room.get("bossId", -1) == int(e["id"]):
		GameState.room["bossId"] = -1
	Depth.on_kill(e)
	BuildResolver.dispatch(p, "on_kill", {"enemy": e})
	check_room_clear()

static func check_room_clear() -> void:
	var r: Dictionary = GameState.room
	for e in GameState.enemies:
		if not e.get("dead", false):
			return
	if bool(r.get("cleared", false)):
		return
	if RoomRules.is_challenge(r):
		if not RoomRules.advance_wave_or_finish(r):
			# 波次之间：门仍锁，等待 RoomRules.tick_between 部署下一波
			return
		RoomRules.grant_challenge_reward(r)
	r["cleared"] = true
	r["locked"] = false
	r["unlockT"] = Config.DOOR_UNLOCK_T
	# P6 交易概率：无伤清房计数（本房未受击 +1）；非 Boss 房 8% 掉落 1 颗魂心。
	if GameState.roomHits == 0:
		GameState.floorNoHitRooms += 1
	var empty_cx := DungeonGenerator.room_w(r) * 0.5
	var empty_cy := DungeonGenerator.room_h(r) * 0.5
	if int(r.get("bossId", -1)) < 0 and String(r.get("type", "")) != "boss":
		if Rng.chance("loot", Config.SOUL_DROP_ROOM_CLEAR_CHANCE):
			spawn_draw("soul", empty_cx + Rng.rnd("loot", -22.0, 22.0), empty_cy + Rng.rnd("loot", -16.0, 16.0))
	AudioDirector.clear()
	Effects.ring_wave(empty_cx, empty_cy, Color(0.55, 1.0, 0.72))
	EventBus.room_cleared.emit(r)
	BuildResolver.dispatch(GameState.player, "on_room_clear", {"room": r})
	if String(r.get("type", "")) == "boss":
		activate_boss_exit()

static func room_cleared() -> bool:
	for e in GameState.enemies:
		if not e.get("dead", false):
			return false
	if RoomRules.pending_between_wave(GameState.room):
		return false
	if RoomRules.is_challenge(GameState.room):
		var ch: Dictionary = GameState.room.get("challenge", {})
		if not ch.is_empty() and not bool(ch.get("done", false)):
			return false
	return true

static func activate_boss_exit() -> void:
	var r: Dictionary = GameState.room
	r["exit"] = true
	r["exitX"] = DungeonGenerator.room_w(r) * 0.5
	r["exitY"] = DungeonGenerator.room_h(r) * 0.5 + Config.TILE * 2.0
	r["victory"] = GameState.floor >= Config.MAX_FLOOR \
		and (not GameState.deep_mode or GameState.floor >= Config.DEEP_MAX_FLOOR)
	r["exitMag"] = 0.0
	# Boss 清场后开启交易房（解除相邻 sealed 门）；挑战“无交易”等由 Modifiers 在后续接入。
	var rooms: Dictionary = GameState.world.get("rooms", {})
	if Modifiers.flag("dealsDisabled"):
		GameState.add_toast("无交易挑战", "交易房不会开启")
		return
	for rk in rooms.keys():
		var dr: Dictionary = rooms[rk]
		if String(dr.get("type", "")) == "deal" and bool(dr.get("sealed", false)):
			# P6：到 Boss 清场时按当前层表现掷出交易类型（HUD 左侧实时显示概率）。
			if String(dr.get("dealType", "")).is_empty():
				dr["dealType"] = Deals.roll_type(GameState.devilDealsTaken, GameState.dealsSkipped,
					GameState.floorNoHitRooms, GameState.floorHits)
			if String(dr.get("dealType", "devil")) == "angel":
				GameState.add_toast("天使交易房已开启", "免费二选一，并附带 1 颗魂心")
			else:
				GameState.add_toast("恶魔交易房已开启", "支付红心容器换取强力道具")
			dr["sealed"] = false

static func loot_multiplier() -> float:
	return Curses.num(GameState.curse, "lootMul", 1.0) * Depth.loot_mult()

static func drop_loot(e: Dictionary) -> void:
	var p: Dictionary = GameState.player
	var luck := float(p.get("luck", 0.0))
	var mul := loot_multiplier()
	var elite := bool(e.get("crown", false))
	if elite:
		for i in range(2):
			spawn_pickup("coin", float(e["x"]) + (i * 12.0 - 6.0), float(e["y"]))
		if Rng.chance("loot", Config.SOUL_DROP_ELITE_CHANCE):
			spawn_draw("soul", float(e["x"]) + 2.0, float(e["y"]))
		if Rng.chance("loot", 0.5):
			var cspot := DungeonGenerator.safe_point(GameState.room, float(e["x"]), float(e["y"]) + 14.0)
			GameState.chests.append({
				"id": GameState.next_id(), "x": cspot.x, "y": cspot.y, "open": false,
				"item": GameState.roll_item("chest"), "room": GameState.room,
			})
	if Rng.chance("loot", (Config.HEART_DROP_BASE + float(p.get("redDropBonus", 0.0))) * mul):
		spawn_draw("red", float(e["x"]), float(e["y"]))
	if Rng.chance("loot", (Config.COIN_DROP_BASE + luck * 0.05 + float(p.get("coinDropBonus", 0.0))) * mul * float(Modifiers.num("coinDropMul", 1.0))):
		spawn_pickup("coin", e["x"], e["y"])
		if Rng.chance("loot", 0.18 * mul):
			spawn_pickup("coin", float(e["x"]) + 8.0, float(e["y"]))
	if Rng.chance("loot", (Config.KEY_DROP_BASE + luck * 0.02 + float(p.get("keyDropBonus", 0.0))) * mul):
		spawn_pickup("key", float(e["x"]) + 6.0, e["y"])
	if Rng.chance("loot", (Config.BOMB_DROP_BASE + float(p.get("bombDropBonus", 0.0))) * mul):
		spawn_pickup("bomb", float(e["x"]) - 6.0, e["y"])

static func drop_boss_loot(b: Dictionary) -> void:
	var n := 16 + int(Rng.randf("loot") * 10.0)
	for i in range(n):
		var a := TAU * float(i) / float(n)
		var rad := 18.0 + Rng.randf("loot") * 24.0
		spawn_pickup("coin", float(b["x"]) + cos(a) * rad, float(b["y"]) + sin(a) * rad)
	spawn_pickup("bomb", float(b["x"]) - 26.0, float(b["y"]) + 6.0)
	spawn_pickup("bomb", float(b["x"]) + 26.0, float(b["y"]) + 6.0)
	spawn_pickup("key", b["x"], float(b["y"]) - 26.0)
	spawn_draw("soul", float(b["x"]) + 18.0, float(b["y"]) + 10.0)
	var bspot := DungeonGenerator.safe_point(GameState.room, float(b["x"]), float(b["y"]) + 14.0)
	GameState.chests.append({
		"id": GameState.next_id(), "x": bspot.x, "y": bspot.y, "open": false,
		"item": GameState.roll_item("boss"), "room": GameState.room,
	})
	Effects.ring_wave(b["x"], b["y"])

## 掉落物统一入口：落点收进可到达内圈并避开实心格（避免金币/钥匙掉进墙里或岩石里捡不到）。
static func spawn_pickup(kind: String, x: float, y: float) -> void:
	var spot := DungeonGenerator.safe_point(GameState.room, x, y)
	GameState.pickups.append({
		"id": GameState.next_id(), "kind": kind, "x": spot.x, "y": spot.y, "t": 0.0, "room": GameState.room,
	})

## 红心/魂心掉落统一入口（同样做落点收拢）。
static func spawn_draw(kind: String, x: float, y: float) -> void:
	var spot := DungeonGenerator.safe_point(GameState.room, x, y)
	GameState.draws.append({
		"id": GameState.next_id(), "kind": kind, "x": spot.x, "y": spot.y, "t": 0.0,
	})

static func hurt_player(dmg_half: int = 1, _ang: float = 0.0) -> void:
	var p: Dictionary = GameState.player
	if p.is_empty() or float(p.get("invincible", 0.0)) > 0.0 or bool(p.get("dead", false)):
		return
	if float(p.get("shield", 0.0)) > 0.0:
		p["shieldFlash"] = 0.18
		Effects.ring_wave(p["x"], p["y"], Color(0.37, 0.69, 1.0))
		Effects.blood_splash(p["x"], p["y"])
		return
	var d := maxi(1, int(dmg_half))
	var soul_before := int(p.get("soulHp", 0))
	# 玻璃心额外 +半格只作用于穿透到红心的伤害：魂心完全吸收的伤害不触发。
	if bool(p.get("glass", false)) and d > soul_before:
		d += 1
	Economy.hurt_player_half(p, d)
	GameState.floorHits += 1
	GameState.roomHits += 1
	p["invincible"] = Config.HURT_INVULN
	p["flashHit"] = 0.25
	GameState.add_shake(5.0)
	AudioDirector.hurt()
	Effects.blood_splash(p["x"], p["y"])
	EventBus.player_hurt.emit(d)
	if int(p["redHp"]) <= 0 and int(p["soulHp"]) <= 0:
		p["dead"] = true
		p["dieT"] = 1.6
	if not bool(p.get("dead", false)):
		BuildResolver.dispatch(p, "on_hurt", {"dmg": d})

static func explode_bomb(b: Dictionary) -> void:
	b["blasted"] = true
	var p: Dictionary = GameState.player
	var bx := float(b["x"])
	var by := float(b["y"])
	var room: Dictionary = GameState.room
	var bomb_r := Config.BOMB_RADIUS * float(p.get("bombRadiusMul", 1.0))
	var bomb_d := Config.BOMB_DMG * float(p.get("bombDmgMul", 1.0))
	var owned: Dictionary = p.get("owned", {})
	# 热熔粉：固化危险地形并留下灼烧区
	if bool(owned.get("thermite", false)):
		DungeonGenerator.convert_hazards_at(room, bx, by, bomb_r)
		p["emberT"] = Config.BOMB_BURN_TIME
		p["emberX"] = bx
		p["emberY"] = by
		p["emberTick"] = 0.0
	# 岩石清理 + 矿工帽资源掉落
	var rock_positions: Array = DungeonGenerator.clear_rocks_at(room, bx, by, bomb_r)
	if bool(owned.get("minerhelmet", false)):
		for raw_rp in rock_positions:
			var rp: Vector2 = raw_rp
			if Rng.chance("loot", 0.35):
				spawn_pickup("coin", rp.x, rp.y)
			if Rng.chance("loot", 0.08):
				spawn_pickup("bomb", rp.x, rp.y)
			if Rng.chance("loot", 0.06):
				spawn_pickup("key", rp.x, rp.y)
			if Rng.chance("loot", 0.05):
				spawn_draw("red", rp.x, rp.y)
	if DungeonGenerator.open_secret_if_bomb(room, bx, by):
		GameState.add_toast("隐藏门已炸开", "隐藏房已揭开，可进入探索")
		AudioDirector.charge_up()
	var has_shock := bool(owned.get("shockfuse", false))
	for e in GameState.enemies:
		if e.get("dead", false):
			continue
		if Rng.dist(bx, by, e["x"], e["y"]) < bomb_r + float(e["r"]):
			var a := Rng.ang_to(bx, by, e["x"], e["y"])
			hit_enemy(e, bomb_d + float(p.get("plusDmg", 0.0)) * 0.4, a, false)
			e["kbx"] = float(e.get("kbx", 0.0)) + cos(a) * 120.0
			e["kby"] = float(e.get("kby", 0.0)) + sin(a) * 120.0
			if has_shock and not bool(e.get("dead", false)):
				var stun := Config.BOMB_STUN_BOSS if Enemies.is_boss(String(e["name"])) else Config.BOMB_STUN_TIME
				e["stunT"] = maxf(float(e.get("stunT", 0.0)), stun)
				e["state"] = "idle"
				e["stateT"] = 0.0
				e["traitState"] = "idle"
				e["telegraph"] = false
				e["telegraphKind"] = ""
				e["telegraphAim"] = 0.0
				e["ward"] = 0
	# 集束雷管：6 发破片泪弹 + 连锁引爆范围内其他炸弹
	if bool(owned.get("clusterfuse", false)):
		var frag_dmg := ProjectileSystem.tear_damage_preview(p) * 0.6
		for fi in range(6):
			var fa := TAU * float(fi) / 6.0 + Rng.frnd("combat", 0.0, TAU / 6.0)
			GameState.tears.append({
				"id": GameState.next_id(), "x": bx + cos(fa) * 10.0, "y": by + sin(fa) * 10.0,
				"vx": cos(fa) * 260.0, "vy": sin(fa) * 260.0, "r": 5.0,
				"dmg": frag_dmg, "life": 0.5, "homing": false, "pierce": false,
				"hit": {}, "dead": false, "spark": false, "bounce": false, "bounces": 0,
				"explosive": false, "splitOnBounce": false, "splitDone": true, "trailT": 0.0,
			})
		for raw_ob in GameState.bombs:
			if not (raw_ob is Dictionary):
				continue
			var ob: Dictionary = raw_ob
			if int(ob.get("id", 0)) == int(b.get("id", 0)) or bool(ob.get("blasted", false)):
				continue
			if Rng.dist(bx, by, float(ob.get("x", 0.0)), float(ob.get("y", 0.0))) <= bomb_r + Config.TILE:
				ob["t"] = minf(float(ob.get("t", 0.0)), 0.08)
	# 宝箱：炸弹直接炸开并取得箱内道具（无道具时爆金币）
	for c in GameState.chests:
		if not bool(c.get("open", false)) and Rng.dist(bx, by, c["x"], c["y"]) < bomb_r + Config.TILE:
			c["open"] = true
			AudioDirector.charge_up()
			if c.has("item") and c["item"] != null:
				ItemEffects.apply_item(p, c["item"])
				Effects.sparkle_pickup(float(c["x"]), float(c["y"]))
			else:
				var coins := 2 + int(Rng.randf("loot") * 4.0)
				for i in range(coins):
					spawn_pickup("coin", float(c["x"]) + Rng.rnd("loot", -12.0, 12.0), float(c["y"]))
	if float(p.get("invincible", 0.0)) <= 0.0 and Rng.dist(bx, by, p["x"], p["y"]) < bomb_r:
		hurt_player(1)
	GameState.add_shake(7.0)
	AudioDirector.boom()
	Effects.burst(bx, by, Color(1.0, 0.72, 0.30), 22, 150.0)
	Effects.ring_wave(bx, by)
