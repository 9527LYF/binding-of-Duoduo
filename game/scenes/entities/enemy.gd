class_name EnemySystem
## 敌人生成、行为 AI 与三个 Boss 的两阶段弹幕。

static func make_enemy(name: String, x: float, y: float) -> Dictionary:
	var d: Dictionary = Enemies.def(name).duplicate()
	var floor_n := GameState.floor
	var is_boss := Enemies.is_boss(name)
	var hp := float(d["hp"])
	if is_boss:
		hp = Enemies.boss_hp(name, floor_n)
	else:
		hp *= Enemies.floor_hp_mul(floor_n)
	var deep_n := Enemies.deep_index(floor_n, GameState.deep_mode)
	var dmg_extra := Modifiers.int_param("enemyDmgAdd", 0) + Enemies.floor_dmg_bonus_half(floor_n) \
		+ (1 if deep_n >= Enemies.DEEP_DMG_STEP else 0)
	if deep_n > 0:
		hp *= Enemies.deep_hp_mul(deep_n)
	hp *= Modifiers.num("enemyHpMul", 1.0)
	var e: Dictionary = {
		"id": GameState.next_id(), "name": name, "x": x, "y": y,
		"r": float(d["r"]), "hp": hp, "maxHp": hp,
		"speed": float(d["speed"]) * Enemies.deep_speed_mul(deep_n), "dmg": int(d.get("dmg", 1)) + dmg_extra,
		"cost": int(d["cost"]),
		"fly": bool(d.get("fly", false)),
		"leaper": bool(d.get("leaper", false)),
		"erratic": bool(d.get("erratic", false)),
		"shooter": bool(d.get("shooter", false)),
		"behavior": String(d.get("behavior", name)),
		"t": Rng.randf("generation") * 10.0, "cd": Rng.frnd("generation", 1.0, 2.0),
		"kbx": 0.0, "kby": 0.0, "slow": 0.0, "frozen": 0.0,
		"state": "idle", "stateT": 0.0, "chargeT": 0.0,
		"flash": 0.0, "dead": false, "deadAt": -99.0, "crown": false,
		"trait": "", "traitCd": 0.0, "ward": 0,
		"phase2": false, "dirX": 0.0, "dirY": 0.0,
		"bossHp": name == "boss",
		"coreHp": 0.0, "coreMaxHp": 0.0, "coreActive": false,
		"coreRespawnT": 0.0, "weakT": 0.0, "phaseInvuln": 0.0,
		"telegraph": false, "telegraphKind": "", "telegraphAim": 0.0,
		"burnT": 0.0, "burnAcc": 0.0, "burnRate": 0.0, "stunT": 0.0,
	}
	GameState.seenEnemies[name] = true
	return e

static func random_spawn_point() -> Vector2:
	var room: Dictionary = GameState.room
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	for attempt in range(60):
		var x := Rng.rnd("generation", Config.TILE * 2.0, rw - Config.TILE * 2.0)
		var y := Rng.rnd("generation", Config.TILE * 2.0, rh - Config.TILE * 2.0)
		if not DungeonGenerator.point_hits_solid(room, x, y):
			return Vector2(x, y)
	return Vector2(rw * 0.5, rh * 0.5)

static func spawn_room_enemies(room: Dictionary, extra: int) -> void:
	var floor_n := GameState.floor
	var pool: Array = Enemies.pool(floor_n)
	var bonus := int(Curses.num(GameState.curse, "enemyBonus", 0.0))
	var count: int = clampi(2 + floor_n + extra, 2, 7) + bonus
	if String(room.get("affix", "")) == "swarm":
		count += 2
	var elite_p := 0.1 + floor_n * 0.015
	for i in range(count):
		var name := _weighted_pick(pool, floor_n)
		var pos := random_spawn_point()
		var e := make_enemy(name, pos.x, pos.y)
		if Rng.chance("generation", elite_p):
			e["r"] = float(e["r"]) * 1.3
			e["maxHp"] = ceilf(float(e["maxHp"]) * 2.2)
			e["hp"] = e["maxHp"]
			e["crown"] = true
			e["dmg"] = int(e["dmg"]) + 1
			e["trait"] = EliteTraits.roll()
			EliteTraits.init_traits(e)
		RoomAffixes.apply_spawn(room, e)
		room["enemies"].append(e)

static func _weighted_pick(pool: Array, floor_n: int) -> String:
	var total := 0.0
	var weights: Array = []
	for name in pool:
		var cost := int(Enemies.def(name)["cost"])
		var w: float = maxf(0.25, 1.3 - cost * 0.18) + floor_n * 0.05 * cost
		weights.append(w)
		total += w
	var r := Rng.rand("generation") * total
	var acc := 0.0
	for i in range(pool.size()):
		acc += float(weights[i])
		if r <= acc:
			return String(pool[i])
	return String(pool[pool.size() - 1])

static func spawn_boss(room: Dictionary) -> void:
	var name := Enemies.boss_for_floor(GameState.floor)
	var e := make_enemy(name, DungeonGenerator.room_w(room) * 0.5,
		DungeonGenerator.room_h(room) * 0.5 - Config.TILE)
	e["coreMaxHp"] = maxf(4.0, float(e["maxHp"]) * Config.BOSS_CORE_HP_RATIO)
	e["coreHp"] = float(e["coreMaxHp"])
	e["coreActive"] = true
	room["enemies"].append(e)
	room["bossId"] = int(e["id"])
	AudioDirector.boss_rage()
	GameState.bossBarT = 2.0

static func update(dt: float) -> void:
	var p: Dictionary = GameState.player
	for e in GameState.enemies:
		if bool(e["dead"]):
			continue
		_tick(e, dt)
		if bool(e.get("dead", false)):
			continue
		if float(e.get("stunT", 0.0)) > 0.0:
			continue
		if float(e["frozen"]) > 0.0:
			continue
		var name := String(e["name"])
		if Enemies.is_boss(name):
			_update_boss(e, dt, p)
		else:
			_update_normal(e, dt, p)
		# 接触伤害
		if float(p.get("invincible", 0.0)) <= 0.0 and not bool(p.get("dead", false)):
			if Rng.dist(e["x"], e["y"], p["x"], p["y"]) < float(e["r"]) + float(p["r"]):
				Combat.hurt_player(int(e["dmg"]), Rng.ang_to(e["x"], e["y"], p["x"], p["y"]))

static func _tick_burn(e: Dictionary, dt: float) -> void:
	var bt := float(e.get("burnT", 0.0))
	if bt <= 0.0:
		return
	e["burnT"] = maxf(0.0, bt - dt)
	var rate := float(e.get("burnRate", 0.0))
	var acc := float(e.get("burnAcc", 0.0)) + rate * dt
	if bool(e.get("dead", false)):
		e["burnAcc"] = acc
		return
	if float(e["burnT"]) <= 0.0:
		if acc > 0.0:
			Combat.apply_dot(e, acc)
		e["burnAcc"] = 0.0
	elif acc >= 0.5:
		var chunk := floorf(acc * 2.0) / 2.0
		if chunk > 0.0:
			Combat.apply_dot(e, chunk)
			acc -= chunk
		e["burnAcc"] = acc
	else:
		e["burnAcc"] = acc

static func _tick(e: Dictionary, dt: float) -> void:
	e["t"] = float(e["t"]) + dt
	e["cd"] = float(e["cd"]) - dt
	e["slow"] = maxf(0.0, float(e["slow"]) - dt)
	e["frozen"] = maxf(0.0, float(e["frozen"]) - dt)
	e["flash"] = maxf(0.0, float(e["flash"]) - dt)
	e["stunT"] = maxf(0.0, float(e.get("stunT", 0.0)) - dt)
	_tick_burn(e, dt)
	if bool(e.get("dead", false)):
		return
	var decay := pow(0.001, dt)
	e["kbx"] = float(e["kbx"]) * decay
	e["kby"] = float(e["kby"]) * decay
	if DungeonGenerator.point_hits_solid(GameState.room, e["x"], e["y"], bool(e["fly"])):
		# 安全网：中心已在实心格（历史/异常状态）时，向最近可行走格脱困。
		_unstick(e, dt)
	else:
		# 击退同样走碰撞检查，避免把敌人推入墙体后无法再移动。
		_move(e, float(e["kbx"]), float(e["kby"]), dt)

static func _speed_mul(e: Dictionary) -> float:
	var s := 0.5 if float(e["slow"]) > 0.0 else 1.0
	s *= Curses.num(GameState.curse, "enemySpeedMul", 1.0)
	var _pl: Dictionary = GameState.player
	if not _pl.is_empty() and bool(_pl.get("slowfield", false)):
		if Rng.dist(float(e["x"]), float(e["y"]), float(_pl["x"]), float(_pl["y"])) < 64.0:
			s *= 0.85
	if bool(e.get("volatile", false)) and float(e["hp"]) < float(e["maxHp"]) * 0.4:
		s *= 1.45
	if DungeonGenerator.is_mud(GameState.room, e["x"], e["y"], bool(e["fly"])):
		s *= 0.72
	return s

static func _move(e: Dictionary, vx: float, vy: float, dt: float) -> void:
	var fly := bool(e["fly"])
	var nx := float(e["x"]) + vx * dt
	var ny := float(e["y"]) + vy * dt
	if not DungeonGenerator.point_hits_solid(GameState.room, nx, e["y"], fly):
		e["x"] = nx
	if not DungeonGenerator.point_hits_solid(GameState.room, e["x"], ny, fly):
		e["y"] = ny
	else:
		e["y"] = clampf(float(e["y"]), Config.TILE,
			DungeonGenerator.room_h(GameState.room) - Config.TILE)

## 中心落入实心格时的脱困：BFS 找最近可行走格中心，按固定速度直线靠过去。
## 只在异常状态触发；正常移动与击退都不会进入实心格。
static func _unstick(e: Dictionary, dt: float) -> void:
	var room: Dictionary = GameState.room
	var target := _nearest_open_tile(room, float(e["x"]), float(e["y"]), bool(e["fly"]))
	var tx := (float(target.x) + 0.5) * Config.TILE
	var ty := (float(target.y) + 0.5) * Config.TILE
	var dx := tx - float(e["x"])
	var dy := ty - float(e["y"])
	var dist := sqrt(dx * dx + dy * dy)
	if dist < 0.001:
		return
	var step := minf(dist, 140.0 * dt)
	e["x"] = float(e["x"]) + dx / dist * step
	e["y"] = float(e["y"]) + dy / dist * step

static func _nearest_open_tile(room: Dictionary, wx: float, wy: float, fly: bool) -> Vector2i:
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	var start := Vector2i(int(floor(wx / Config.TILE)), int(floor(wy / Config.TILE)))
	var lo_x := -8
	var hi_x := cols + 8
	var lo_y := -8
	var hi_y := rows + 8
	var frontier: Array = [start]
	var seen := {start: true}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var guard := 0
	while not frontier.is_empty() and guard < 4096:
		guard += 1
		var cur: Vector2i = frontier.pop_front()
		if cur.x >= 0 and cur.y >= 0 and cur.x < cols and cur.y < rows:
			if not DungeonGenerator.point_hits_solid(room,
					(float(cur.x) + 0.5) * Config.TILE,
					(float(cur.y) + 0.5) * Config.TILE, fly):
				return cur
		for d in dirs:
			var nxt: Vector2i = cur + d
			if nxt.x < lo_x or nxt.x > hi_x or nxt.y < lo_y or nxt.y > hi_y:
				continue
			if seen.has(nxt):
				continue
			seen[nxt] = true
			frontier.append(nxt)
	return Vector2i(cols / 2, rows / 2)

static func _shoot(e: Dictionary, ang: float, spd: float, kind: int = 0) -> void:
	ProjectileSystem.fire_enemy_bullet(e["x"], e["y"], ang, spd, kind)

static func spawn_splitlings(e: Dictionary) -> void:
	for i in range(2):
		var room: Dictionary = GameState.room
		var x := clampf(float(e["x"]) + (12.0 if i == 0 else -12.0),
			Config.TILE * 1.5, DungeonGenerator.room_w(room) - Config.TILE * 1.5)
		var y := clampf(float(e["y"]) + (8.0 if i == 0 else -8.0),
			Config.TILE * 1.5, DungeonGenerator.room_h(room) - Config.TILE * 1.5)
		var child := make_enemy(String(e["name"]), x, y)
		child["hp"] = maxf(1.0, float(e["maxHp"]) * 0.3)
		child["maxHp"] = child["hp"]
		child["r"] = float(child["r"]) * 0.75
		child["speed"] = float(child["speed"]) * 1.2
		child["crown"] = false
		child["trait"] = ""
		GameState.enemies.append(child)
	Effects.puff(e["x"], e["y"])
	Effects.world_text(e["x"], float(e["y"]) - 26.0, "分裂！", false,
		EliteTraits.color("splitter"))

static func _tick_trait(e: Dictionary, dt: float, p: Dictionary) -> bool:
	var tr := String(e.get("trait", ""))
	if tr.is_empty():
		return false
	e["traitCd"] = float(e.get("traitCd", 0.0)) - dt
	if tr == "vortex":
		if float(e["traitCd"]) <= 0.0:
			e["traitCd"] = 2.2
			for i in range(6):
				_shoot(e, TAU * float(i) / 6.0 + float(e["t"]) * 0.3, 110.0, 0)
			AudioDirector.charge()
		return false
	if tr == "charger":
		if String(e.get("traitState", "idle")) == "dash":
			_move(e, cos(float(e.get("traitAim", 0.0))) * 260.0,
				sin(float(e.get("traitAim", 0.0))) * 260.0, dt)
			e["traitT"] = float(e.get("traitT", 0.0)) - dt
			if float(e["traitT"]) <= 0.0:
				e["traitState"] = "idle"
			return true
		if float(e["traitCd"]) <= 0.0:
			e["traitState"] = "dash"
			e["traitT"] = 0.45
			e["traitAim"] = Rng.ang_to(e["x"], e["y"], p["x"], p["y"])
			e["traitCd"] = 2.6
			AudioDirector.charge()
			return true
	return false

static func _clear_normal_telegraph(e: Dictionary) -> void:
	e["telegraph"] = false
	e["telegraphKind"] = ""
	e["telegraphAim"] = 0.0

static func _update_normal(e: Dictionary, dt: float, p: Dictionary) -> void:
	if _tick_trait(e, dt, p):
		return
	if String(e.get("behavior", "")) != "slammer" and String(e.get("behavior", "")) != "charger":
		_clear_normal_telegraph(e)
	var behavior := String(e["behavior"])
	var d := Rng.dist(e["x"], e["y"], p["x"], p["y"])
	var ang := Rng.ang_to(e["x"], e["y"], p["x"], p["y"])
	var sp := float(e["speed"]) * _speed_mul(e)
	match behavior:
		"piglet", "wraith", "imp":
			var mul := 1.0
			if d > 46.0 and d <= 110.0:
				mul = 0.55
			if String(e["state"]) == "charge":
				e["stateT"] = float(e["stateT"]) - dt
				_move(e, cos(float(e["aim"])) * 175.0, sin(float(e["aim"])) * 175.0, dt)
				if float(e["stateT"]) <= 0.0:
					e["state"] = "idle"
			elif String(e["state"]) == "wind":
				e["stateT"] = float(e["stateT"]) - dt
				if float(e["stateT"]) <= 0.0:
					e["state"] = "charge"
					e["stateT"] = 0.7
					e["aim"] = ang
					AudioDirector.charge()
			elif d < 46.0 and float(e["cd"]) <= 0.0:
				e["state"] = "wind"
				e["stateT"] = 0.42
				e["cd"] = Rng.frnd("combat", 1.8, 2.8)
			else:
				_move(e, cos(ang) * sp * mul, sin(ang) * sp * mul, dt)
		"ducky":
			var mul2 := 1.2 if d > 140.0 else (-0.7 if d < 70.0 else 0.9)
			_move(e, cos(ang) * sp * mul2, sin(ang) * sp * mul2, dt)
			if float(e["cd"]) <= 0.0:
				_shoot(e, ang, 130.0, 1)
				e["cd"] = Rng.frnd("combat", 2.2, 3.4)
		"wolf", "golem":
			var mul3 := 1.1 if d > 170.0 else (-0.9 if d < 95.0 else 0.75)
			_move(e, cos(ang) * sp * mul3, sin(ang) * sp * mul3, dt)
			if float(e["cd"]) <= 0.0:
				for off in [-0.22, 0.0, 0.22]:
					_shoot(e, ang + float(off), 165.0, 0)
				e["cd"] = Rng.frnd("combat", 1.8, 2.8)
		"bird", "bat", "cinder":
			var vx := (cos(ang) + sin(float(e["t"]) * 2.4) * 0.9) * sp * 0.8
			var vy := sin(ang) * sp * 0.8
			_move(e, vx, vy, dt)
		"snail":
			_move(e, cos(ang) * sp, sin(ang) * sp, dt)
			if float(e["cd"]) <= 0.0:
				_shoot(e, ang, 78.0, 2)
				e["cd"] = Rng.frnd("combat", 2.0, 3.0)
		"frog", "magma":
			if String(e["state"]) == "leap":
				e["stateT"] = float(e["stateT"]) - dt
				_move(e, cos(float(e.get("aim", 0.0))) * 200.0,
					sin(float(e.get("aim", 0.0))) * 200.0, dt)
				if float(e["stateT"]) <= 0.0:
					e["state"] = "idle"
			elif String(e["state"]) == "wind":
				e["stateT"] = float(e["stateT"]) - dt
				if float(e["stateT"]) <= 0.0:
					e["state"] = "leap"
					e["stateT"] = 0.55
					e["aim"] = ang
					AudioDirector.charge()
			elif float(e["cd"]) <= 0.0:
				e["state"] = "wind"
				e["stateT"] = 0.45
				e["cd"] = Rng.frnd("combat", 2.2, 3.4)
			else:
				_move(e, cos(ang) * sp * 0.4, sin(ang) * sp * 0.4, dt)
		"orbiter":
			var orbit_dir := 1.0 if int(e["id"]) % 2 == 0 else -1.0
			var radial := 0.0
			if d > 92.0:
				radial = 1.0
			elif d < 58.0:
				radial = -1.0
			var vx2 := cos(ang) * sp * radial - sin(ang) * sp * 0.85 * orbit_dir
			var vy2 := sin(ang) * sp * radial + cos(ang) * sp * 0.85 * orbit_dir
			_move(e, vx2, vy2, dt)
			if float(e["cd"]) <= 0.0:
				_shoot(e, ang, 132.0, 2)
				e["cd"] = Rng.frnd("combat", 2.0, 3.0)
		"phaser":
			if float(e["cd"]) <= 0.0 and d > 42.0:
				var a2 := ang + Rng.frnd("combat", -0.95, 0.95)
				var rad2 := Rng.frnd("combat", 62.0, 92.0)
				var tx2 := clampf(float(p["x"]) + cos(a2) * rad2, Config.TILE * 2.0,
					DungeonGenerator.room_w(GameState.room) - Config.TILE * 2.0)
				var ty2 := clampf(float(p["y"]) + sin(a2) * rad2, Config.TILE * 2.0,
					DungeonGenerator.room_h(GameState.room) - Config.TILE * 2.0)
				if not DungeonGenerator.point_hits_solid(GameState.room, tx2, ty2, bool(e["fly"])):
					Effects.puff(float(e["x"]), float(e["y"]))
					e["x"] = tx2
					e["y"] = ty2
					Effects.puff(tx2, ty2)
					e["cd"] = Rng.frnd("combat", 2.8, 3.8)
					return
				e["cd"] = 0.4
			_move(e, cos(ang) * sp * 0.5, sin(ang) * sp * 0.5, dt)
		"slammer":
			_clear_normal_telegraph(e)
			if String(e["state"]) == "slam_wind":
				e["stateT"] = float(e["stateT"]) - dt
				e["telegraph"] = true
				e["telegraphKind"] = "circle"
				e["telegraphAim"] = ang
				if float(e["stateT"]) <= 0.0:
					e["state"] = "idle"
					var slam_r := 58.0
					Effects.ring_wave(float(e["x"]), float(e["y"]), Color(1.0, 0.55, 0.3))
					AudioDirector.charge()
					if Rng.dist(float(e["x"]), float(e["y"]), float(p["x"]), float(p["y"])) < slam_r + float(p["r"]):
						Combat.hurt_player(int(e["dmg"]), ang)
					e["cd"] = Rng.frnd("combat", 2.4, 3.2)
			elif float(e["cd"]) <= 0.0 and d < 84.0:
				e["state"] = "slam_wind"
				e["stateT"] = 0.5
				e["telegraph"] = true
				e["telegraphKind"] = "circle"
				e["telegraphAim"] = ang
				AudioDirector.charge_up()
			else:
				_move(e, cos(ang) * sp, sin(ang) * sp, dt)
		"bomber":
			_move(e, cos(ang) * sp * 1.15, sin(ang) * sp * 1.15, dt)
		"shielded":
			e["wardT"] = float(e.get("wardT", 3.0)) - dt
			if float(e["wardT"]) <= 0.0:
				e["wardT"] = 4.0
				if int(e.get("ward", 0)) < 2:
					e["ward"] = int(e.get("ward", 0)) + 1
					Effects.ring_wave(float(e["x"]), float(e["y"]), Color(0.45, 0.75, 1.0))
			var mul_s := 0.0
			if d < 74.0:
				mul_s = -0.8
			elif d > 128.0:
				mul_s = 0.8
			else:
				mul_s = 0.0
			var side := 1.0 if int(e["id"]) % 2 == 0 else -1.0
			_move(e, cos(ang) * sp * mul_s - sin(ang) * sp * 0.6 * side,
				sin(ang) * sp * mul_s + cos(ang) * sp * 0.6 * side, dt)
			if float(e["cd"]) <= 0.0:
				_shoot(e, ang, 140.0, 1)
				e["cd"] = Rng.frnd("combat", 2.2, 3.1)
		"charger":
			_clear_normal_telegraph(e)
			var cst := String(e["state"])
			if cst == "ch_wind":
				e["stateT"] = float(e["stateT"]) - dt
				e["telegraph"] = true
				e["telegraphKind"] = "line"
				e["telegraphAim"] = float(e.get("aim", ang))
				if float(e["stateT"]) <= 0.0:
					e["state"] = "ch_dash"
					e["stateT"] = 0.55
					AudioDirector.charge()
			elif cst == "ch_dash":
				e["stateT"] = float(e["stateT"]) - dt
				_move(e, cos(float(e.get("aim", 0.0))) * 245.0,
					sin(float(e.get("aim", 0.0))) * 245.0, dt)
				if float(e["stateT"]) <= 0.0:
					e["state"] = "idle"
			elif float(e["cd"]) <= 0.0 and d < 150.0:
				e["state"] = "ch_wind"
				e["stateT"] = 0.45
				e["aim"] = ang
				e["telegraph"] = true
				e["telegraphKind"] = "line"
				e["telegraphAim"] = ang
				e["cd"] = Rng.frnd("combat", 2.2, 3.0)
				AudioDirector.charge_up()
			else:
				_move(e, cos(ang) * sp * 0.55, sin(ang) * sp * 0.55, dt)
		"spider":
			e["chargeT"] = float(e["chargeT"]) - dt
			if float(e["chargeT"]) <= 0.0:
				e["chargeT"] = Rng.frnd("combat", 0.25, 0.6)
				var a := Rng.randf("combat") * TAU
				if d < 150.0 and Rng.chance("combat", 0.6):
					a = ang
				e["dirX"] = cos(a)
				e["dirY"] = sin(a)
			_move(e, float(e["dirX"]) * sp, float(e["dirY"]) * sp, dt)
		_:
			_move(e, cos(ang) * sp, sin(ang) * sp, dt)

static func _update_boss(e: Dictionary, dt: float, p: Dictionary) -> void:
	var name := String(e["name"])
	var d := Rng.dist(e["x"], e["y"], p["x"], p["y"])
	var ang := Rng.ang_to(e["x"], e["y"], p["x"], p["y"])
	var sp := float(e["speed"]) * _speed_mul(e)
	e["phaseInvuln"] = maxf(0.0, float(e.get("phaseInvuln", 0.0)) - dt)
	if not bool(e["phase2"]) and float(e["hp"]) <= float(e["maxHp"]) * 0.5:
		e["phase2"] = true
		e["phaseInvuln"] = Config.BOSS_PHASE_INVULN
		EventBus.boss_phase_changed.emit(e)
		GameState.add_shake(5.0 if name == "boss2" or name == "boss4" else 6.0)
		AudioDirector.boss_hurt()
		Effects.ring_wave(e["x"], e["y"], Color(1.0, 0.55, 0.35))
		Effects.world_text(e["x"], float(e["y"]) - 34.0, "阶段转换", true,
			Color(1.0, 0.55, 0.35))
	if float(e.get("weakT", 0.0)) > 0.0:
		e["weakT"] = maxf(0.0, float(e["weakT"]) - dt)
	elif float(e.get("coreMaxHp", 0.0)) > 0.0 and not bool(e.get("coreActive", false)):
		e["coreRespawnT"] = float(e.get("coreRespawnT", 0.0)) - dt
		if float(e["coreRespawnT"]) <= 0.0:
			e["coreActive"] = true
			e["coreHp"] = float(e["coreMaxHp"])
			Effects.world_text(e["x"], float(e["y"]) - 34.0, "护盾重建", false,
				Color(0.55, 0.82, 1.0))
	_update_boss_telegraph(e, ang)
	match name:
		"boss":
			_update_boss1(e, dt, d, ang, sp)
		"boss2":
			_update_boss2(e, dt, d, ang, sp)
		"boss3":
			_update_boss3(e, dt, d, ang, sp)
		"boss4":
			_update_boss4(e, dt, d, ang, sp)
		"boss5":
			_update_boss5(e, dt, d, ang, sp)
		_:
			_update_boss6(e, dt, d, ang, sp)

static func _update_boss_telegraph(e: Dictionary, ang: float) -> void:
	var name := String(e["name"])
	var kind := ""
	var aim := ang
	var state := String(e.get("state", ""))
	if name == "boss":
		if state == "lunge":
			kind = "line"
			aim = float(e.get("aim", ang))
		elif state == "burst" or state == "mire":
			kind = "circle"
	elif name == "boss2":
		if state == "shards":
			kind = "circle"
		elif float(e.get("cd", 0.0)) <= 0.45 and float(e.get("cd", 0.0)) > 0.0:
			kind = "circle"
	elif name == "boss3":
		if state == "windup":
			kind = "slam"
		elif state == "summon":
			kind = "summon"
		elif state == "pulse":
			kind = "circle"
	elif name == "boss4":
		if state == "lunge":
			kind = "line"
			aim = float(e.get("aim", ang))
		elif state == "bubbles":
			kind = "circle"
		elif state == "spawn":
			kind = "summon"
	elif name == "boss5":
		if state == "feathers" or state == "gale":
			kind = "circle"
		elif state == "dive":
			kind = "line"
			aim = float(e.get("aim", ang))
	elif name == "boss6":
		if state == "charge":
			kind = "line"
			aim = float(e.get("aim", ang))
		elif state == "nova":
			kind = "circle"
		elif state == "spawn":
			kind = "summon"
	e["telegraph"] = not kind.is_empty()
	e["telegraphKind"] = kind
	e["telegraphAim"] = aim

static func _update_boss1(e: Dictionary, dt: float, d: float, ang: float, sp: float) -> void:
	var state := String(e["state"])
	var phase2 := bool(e["phase2"])
	if state == "lunge":
		e["stateT"] = float(e["stateT"]) - dt
		var lunge_spd := 195.0 if phase2 else 150.0
		_move(e, cos(float(e.get("aim", 0.0))) * lunge_spd,
			sin(float(e.get("aim", 0.0))) * lunge_spd, dt)
		if float(e["stateT"]) <= 0.0:
			e["state"] = "idle"
		return
	if state == "burst":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0 and float(e["cd"]) <= 0.0:
			var bc := 14 if phase2 else 10
			for i in range(bc):
				_shoot(e, TAU * float(i) / float(bc) + sin(float(e["t"])), 120.0 if not phase2 else 142.0, 2)
			if phase2:
				for i in range(6):
					_shoot(e, TAU * (float(i) + 0.5) / 6.0 - float(e["t"]) * 0.5, 84.0, 1)
			AudioDirector.hit()
			e["cd"] = BossPatterns.cooldown("boss", "burst", phase2)
			e["state"] = "idle"
		return
	if state == "mire":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0 and float(e["cd"]) <= 0.0:
			var mv := BossPatterns.def("boss", "mire")
			var rings := int(mv.get("rings", 2)) + (1 if phase2 else 0)
			var count := int(mv.get("count", 10)) + (2 if phase2 else 0)
			for ring in range(rings):
				for i in range(count):
					_shoot(e, TAU * float(i) / float(count) + float(ring) * 0.16 + float(e["t"]) * 0.4,
						float(mv.get("speed", 108.0)) * (1.15 if phase2 else 1.0), int(mv.get("kind", 1)))
			AudioDirector.hit()
			e["cd"] = BossPatterns.cooldown("boss", "mire", phase2)
			e["state"] = "idle"
		return
	var drift := 46.0 if phase2 else 32.0
	var a := ang if d > 130.0 else sin(float(e["t"]) * (2.0 if phase2 else 1.3)) * PI
	_move(e, cos(a) * drift, sin(a) * drift, dt)
	if float(e["cd"]) <= 0.0:
		var pick := BossPatterns.pick("boss", phase2)
		match pick:
			"lunge":
				e["state"] = "lunge"
				e["stateT"] = 0.5
				e["aim"] = ang
				AudioDirector.charge()
				e["cd"] = BossPatterns.cooldown("boss", "lunge", phase2)
			"mire":
				e["state"] = "mire"
				e["stateT"] = float(BossPatterns.def("boss", "mire").get("windup", 0.55)) * (0.8 if phase2 else 1.0)
				AudioDirector.charge_up()
				e["cd"] = 0.8
			_:
				e["state"] = "burst"
				e["stateT"] = 0.45
				e["cd"] = 0.8

static func _update_boss2(e: Dictionary, _dt: float, d: float, ang: float, _sp: float) -> void:
	var phase2 := bool(e["phase2"])
	var state := String(e["state"])
	if state == "shards":
		e["stateT"] = float(e["stateT"]) - _dt
		if float(e["stateT"]) <= 0.0:
			var mv := BossPatterns.def("boss2", "shards")
			var count := int(mv.get("count2", 7)) if phase2 else int(mv.get("count", 5))
			var spd := float(mv.get("speed", 165.0))
			for i in range(count):
				var off := (float(i) - float(count - 1) * 0.5) * 0.16
				_shoot(e, ang + off, spd, int(mv.get("kind", 2)))
			if phase2:
				for i in range(8):
					_shoot(e, TAU * float(i) / 8.0 + float(e["t"]) * 0.9, 96.0, 2)
			AudioDirector.hit()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss2", "shards", phase2)
		return
	var drift := 46.0 if phase2 else 34.0
	var a := ang if d > 140.0 else sin(float(e["t"]) * 1.1) * 0.7
	_move(e, cos(a) * drift, sin(a) * drift, _dt)
	if float(e["cd"]) > 0.0:
		return
	var pick := BossPatterns.pick("boss2", phase2)
	match pick:
		"fan":
			var foffs := [-0.36, -0.18, 0.0, 0.18, 0.36] if phase2 else [-0.26, 0.0, 0.26]
			for off in foffs:
				_shoot(e, ang + float(off), 150.0, 2)
			e["cd"] = BossPatterns.cooldown("boss2", "fan", phase2)
		"ring":
			var n := 12 if phase2 else 8
			for rr in range(2 if phase2 else 1):
				for i in range(n):
					_shoot(e, TAU * (float(i) + 0.5 * float(rr)) / float(n) + float(e["t"]) * 1.6,
						(120.0 if rr == 0 else 86.0) if phase2 else 100.0, 2)
			e["cd"] = BossPatterns.cooldown("boss2", "ring", phase2)
		_:
			e["state"] = "shards"
			e["stateT"] = float(BossPatterns.def("boss2", "shards").get("windup", 0.45))
			AudioDirector.charge_up()

static func _update_boss3(e: Dictionary, dt: float, _d: float, ang: float, _sp: float) -> void:
	var phase2 := bool(e["phase2"])
	var state := String(e["state"])
	if state == "windup":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			_slam(e)
			if phase2:
				for i in range(8):
					_shoot(e, TAU * float(i) / 8.0 + float(e["t"]) * 0.4, 104.0, 1)
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss3", "slam", phase2)
		return
	if state == "pulse":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv := BossPatterns.def("boss3", "pulse")
			var count := int(mv.get("count2", 18)) if phase2 else int(mv.get("count", 14))
			for i in range(count):
				_shoot(e, TAU * float(i) / float(count) + float(e["t"]) * 0.8,
					float(mv.get("speed", 120.0)), int(mv.get("kind", 2)))
			AudioDirector.hit()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss3", "pulse", phase2)
		return
	if state == "summon":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var alive := 0
			for o in GameState.enemies:
				if not o.get("dead", false) and String(o["name"]) == "ducky":
					alive += 1
			var n := mini(3, 4 - alive) if phase2 else 2
			for i in range(maxi(0, n)):
				var pos := random_spawn_point()
				GameState.enemies.append(make_enemy("ducky", pos.x, pos.y))
			AudioDirector.boss_hurt()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss3", "summon", phase2)
		return
	var sp := 52.0 if phase2 else 38.0
	_move(e, cos(ang) * sp, sin(ang) * sp, dt)
	if float(e["cd"]) > 0.0:
		return
	var pick := BossPatterns.pick("boss3", phase2)
	match pick:
		"slam":
			e["state"] = "windup"
			e["stateT"] = 0.6
			AudioDirector.charge_up()
		"summon":
			e["state"] = "summon"
			e["stateT"] = 0.65
			AudioDirector.charge_up()
		_:
			e["state"] = "pulse"
			e["stateT"] = float(BossPatterns.def("boss3", "pulse").get("windup", 0.5))
			AudioDirector.charge_up()

static func _spawn_boss_minions(e: Dictionary, minion_name: String, want: int, cap: int) -> void:
	var alive := 0
	for o in GameState.enemies:
		if not o.get("dead", false) and String(o["name"]) == minion_name:
			alive += 1
	var n := mini(want, maxi(0, cap - alive))
	for i in range(n):
		var pos := random_spawn_point()
		GameState.enemies.append(make_enemy(minion_name, pos.x, pos.y))

## boss4 腐沼巨蟾：舌击冲锋 + 慢速沼泡环 + 孵化小青蛙（1-2 章末 Boss）。
static func _update_boss4(e: Dictionary, dt: float, _d: float, ang: float, _sp: float) -> void:
	var phase2 := bool(e["phase2"])
	var state := String(e["state"])
	if state == "lunge":
		e["stateT"] = float(e["stateT"]) - dt
		_move(e, cos(float(e.get("aim", 0.0))) * (215.0 if phase2 else 170.0),
			sin(float(e.get("aim", 0.0))) * (215.0 if phase2 else 170.0), dt)
		if float(e["stateT"]) <= 0.0:
			if phase2:
				for i in range(6):
					_shoot(e, TAU * float(i) / 6.0 - float(e["t"]) * 0.4, 88.0, 1)
			e["state"] = "idle"
		return
	if state == "bubbles":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv := BossPatterns.def("boss4", "bubbles")
			var count := int(mv.get("count2", 12)) if phase2 else int(mv.get("count", 8))
			for i in range(count):
				_shoot(e, TAU * float(i) / float(count) + float(e["t"]) * 0.3,
					float(mv.get("speed", 100.0)), int(mv.get("kind", 1)))
			if phase2:
				for i in range(6):
					_shoot(e, TAU * (float(i) + 0.5) / 6.0 - float(e["t"]) * 0.3, 78.0, 1)
			AudioDirector.hit()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss4", "bubbles", phase2)
		return
	if state == "spawn":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv2 := BossPatterns.def("boss4", "spawn")
			var want := int(mv2.get("count2", 3)) if phase2 else int(mv2.get("count", 2))
			_spawn_boss_minions(e, "frog", want, 4)
			AudioDirector.boss_hurt()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss4", "spawn", phase2)
		return
	var sp := 40.0 if phase2 else 28.0
	_move(e, cos(ang) * sp, sin(ang) * sp, dt)
	if float(e["cd"]) > 0.0:
		return
	var pick := BossPatterns.pick("boss4", phase2)
	match pick:
		"tongue":
			e["state"] = "lunge"
			e["stateT"] = float(BossPatterns.def("boss4", "tongue").get("windup", 0.45))
			e["aim"] = ang
			AudioDirector.charge()
			e["cd"] = BossPatterns.cooldown("boss4", "tongue", phase2)
		"bubbles":
			e["state"] = "bubbles"
			e["stateT"] = float(BossPatterns.def("boss4", "bubbles").get("windup", 0.45))
			AudioDirector.charge_up()
		_:
			e["state"] = "spawn"
			e["stateT"] = float(BossPatterns.def("boss4", "spawn").get("windup", 0.65))
			AudioDirector.charge_up()

## boss5 霜羽雪鸮：冰羽扇形 + 霜风环 + 俯冲（2-2 章末 Boss，飞行）。
static func _update_boss5(e: Dictionary, dt: float, d: float, ang: float, _sp: float) -> void:
	var phase2 := bool(e["phase2"])
	var state := String(e["state"])
	if state == "feathers":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv := BossPatterns.def("boss5", "feathers")
			var count := int(mv.get("count2", 7)) if phase2 else int(mv.get("count", 5))
			for i in range(count):
				var off := (float(i) - float(count - 1) * 0.5) * 0.16
				_shoot(e, ang + off, float(mv.get("speed", 170.0)), int(mv.get("kind", 2)))
			if phase2:
				for i in range(4):
					_shoot(e, ang + PI * 0.5 + float(i) * PI * 0.5, 100.0, 2)
			AudioDirector.hit()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss5", "feathers", phase2)
		return
	if state == "gale":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv2 := BossPatterns.def("boss5", "gale")
			var count2 := int(mv2.get("count2", 16)) if phase2 else int(mv2.get("count", 12))
			for i in range(count2):
				_shoot(e, TAU * float(i) / float(count2) + float(e["t"]) * 0.7,
					float(mv2.get("speed", 125.0)), int(mv2.get("kind", 2)))
			AudioDirector.hit()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss5", "gale", phase2)
		return
	if state == "dive":
		e["stateT"] = float(e["stateT"]) - dt
		var dodge_spd := 235.0 if phase2 else 190.0
		_move(e, cos(float(e.get("aim", 0.0))) * dodge_spd,
			sin(float(e.get("aim", 0.0))) * dodge_spd, dt)
		if float(e["stateT"]) <= 0.0:
			if phase2:
				for i in range(4):
					_shoot(e, float(e.get("aim", 0.0)) + PI * 0.25 + float(i) * PI * 0.5, 126.0, 2)
			e["state"] = "idle"
		return
	var drift := 64.0 if phase2 else 50.0
	var a := ang if d > 120.0 else sin(float(e["t"]) * 1.8) * PI
	_move(e, cos(a) * drift, sin(a) * drift, dt)
	if float(e["cd"]) > 0.0:
		return
	var pick := BossPatterns.pick("boss5", phase2)
	match pick:
		"feathers":
			e["state"] = "feathers"
			e["stateT"] = float(BossPatterns.def("boss5", "feathers").get("windup", 0.4))
			AudioDirector.charge_up()
		"gale":
			e["state"] = "gale"
			e["stateT"] = float(BossPatterns.def("boss5", "gale").get("windup", 0.45))
			AudioDirector.charge_up()
		_:
			e["state"] = "dive"
			e["stateT"] = float(BossPatterns.def("boss5", "dive").get("windup", 0.35))
			e["aim"] = ang
			AudioDirector.charge()
			e["cd"] = BossPatterns.cooldown("boss5", "dive", phase2)

## boss6 熔心炎兽：熔火冲锋 + 爆炎新星 + 熔火召来（3-2 最终 Boss）。
static func _update_boss6(e: Dictionary, dt: float, _d: float, ang: float, _sp: float) -> void:
	var phase2 := bool(e["phase2"])
	var state := String(e["state"])
	if state == "charge":
		e["stateT"] = float(e["stateT"]) - dt
		_move(e, cos(float(e.get("aim", 0.0))) * (235.0 if phase2 else 205.0),
			sin(float(e.get("aim", 0.0))) * (235.0 if phase2 else 205.0), dt)
		if float(e["stateT"]) <= 0.0:
			var cc := 10 if phase2 else 6
			for i in range(cc):
				_shoot(e, TAU * float(i) / float(cc) + float(e["t"]), 100.0, 2)
			AudioDirector.hit()
			e["state"] = "idle"
		return
	if state == "nova":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv := BossPatterns.def("boss6", "nova")
			var count := int(mv.get("count2", 18)) if phase2 else int(mv.get("count", 14))
			for rr in range(2 if phase2 else 1):
				for i in range(count):
					_shoot(e, TAU * (float(i) + 0.5 * float(rr)) / float(count) + float(e["t"]) * 0.8,
						float(mv.get("speed", 130.0)) * (1.0 if rr == 0 else 0.74), int(mv.get("kind", 2)))
			AudioDirector.hit()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss6", "nova", phase2)
		return
	if state == "spawn":
		e["stateT"] = float(e["stateT"]) - dt
		if float(e["stateT"]) <= 0.0:
			var mv2 := BossPatterns.def("boss6", "spawn")
			var want := int(mv2.get("count2", 3)) if phase2 else int(mv2.get("count", 2))
			_spawn_boss_minions(e, "cinder", want, 4)
			AudioDirector.boss_hurt()
			e["state"] = "idle"
			e["cd"] = BossPatterns.cooldown("boss6", "spawn", phase2)
		return
	var sp := 48.0 if phase2 else 36.0
	_move(e, cos(ang) * sp, sin(ang) * sp, dt)
	if float(e["cd"]) > 0.0:
		return
	var pick := BossPatterns.pick("boss6", phase2)
	match pick:
		"charge":
			e["state"] = "charge"
			e["stateT"] = float(BossPatterns.def("boss6", "charge").get("windup", 0.4))
			e["aim"] = ang
			AudioDirector.charge()
			e["cd"] = BossPatterns.cooldown("boss6", "charge", phase2)
		"nova":
			e["state"] = "nova"
			e["stateT"] = float(BossPatterns.def("boss6", "nova").get("windup", 0.5))
			AudioDirector.charge_up()
		_:
			e["state"] = "spawn"
			e["stateT"] = float(BossPatterns.def("boss6", "spawn").get("windup", 0.65))
			AudioDirector.charge_up()

static func _slam(e: Dictionary) -> void:
	var p: Dictionary = GameState.player
	GameState.add_shake(7.0)
	AudioDirector.boom()
	Effects.burst(e["x"], e["y"], Color(0.62, 0.94, 0.42), 16, 130.0)
	for o in GameState.enemies:
		if not o.get("dead", false) and int(o["id"]) != int(e["id"]):
			if Rng.dist(e["x"], e["y"], o["x"], o["y"]) < 110.0:
				Combat.hit_enemy(o, 4.0, 0.0, false)
	if Rng.dist(e["x"], e["y"], p["x"], p["y"]) < 110.0:
		Combat.hurt_player(1)
