class_name PlayerSystem
## 玩家更新：移动、瞄准射击、计时器、主动道具与交互。

static func update(dt: float) -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	_tick(p, dt)
	if bool(p.get("dead", false)):
		p["dieT"] = float(p["dieT"]) - dt
		if float(p["dieT"]) <= 0.0:
			GameState.set_state(GameState.ST_DEATH)
		return
	_move(p, dt)
	_update_orbit(p, dt)
	_aim(p, dt)
	ItemEffects.tick_active(p, dt)
	if Controls.is_action_just_pressed("use_active"):
		ItemEffects.use_active(p)
	if Controls.is_action_just_pressed("place_bomb"):
		PickupSystem.place_bomb(p)
	if Controls.is_action_just_pressed("interact"):
		PickupSystem.try_interact(p)
	PickupSystem.collect_nearby(p, dt)

static func _tick(p: Dictionary, dt: float) -> void:
	p["invincible"] = maxf(0.0, float(p["invincible"]) - dt)
	p["flashHit"] = maxf(0.0, float(p["flashHit"]) - dt)
	p["shield"] = maxf(0.0, float(p["shield"]) - dt)
	p["shieldFlash"] = maxf(0.0, float(p["shieldFlash"]) - dt)
	p["fireT"] = maxf(0.0, float(p["fireT"]) - dt)
	p["novaHasteT"] = maxf(0.0, float(p.get("novaHasteT", 0.0)) - dt)
	p["frenzyT"] = maxf(0.0, float(p.get("frenzyT", 0.0)) - dt)
	p["speedBoostT"] = maxf(0.0, float(p.get("speedBoostT", 0.0)) - dt)
	p["gluttonT"] = maxf(0.0, float(p.get("gluttonT", 0.0)) - dt)
	p["hasteT"] = maxf(0.0, float(p.get("hasteT", 0.0)) - dt)
	ItemEffects.tick_turret(p, dt)
	_tick_trap(p, dt)
	_tick_bomb_ember(p, dt)
	if bool(p.get("dino", false)):
		p["dinoT"] = float(p["dinoT"]) - dt
		if float(p["dinoT"]) <= 0.0:
			p["dino"] = false
			p["dinoT"] = 0.0
			Effects.world_text(p["x"], p["y"] - 24.0, "变回原样")

## 泥沼陷阱主动：4 秒领域，每 0.25 秒对 60 范围内敌人造成 0.75 伤害并减速。
## 热熔粉留下的灼烧区：2.5 秒，每 0.25 秒对范围内敌人造成 0.5 伤害（=2/秒）并减速。
static func _tick_bomb_ember(p: Dictionary, dt: float) -> void:
	var et := float(p.get("emberT", 0.0))
	if et <= 0.0:
		return
	et = maxf(0.0, et - dt)
	p["emberT"] = et
	var ex := float(p.get("emberX", 0.0))
	var ey := float(p.get("emberY", 0.0))
	p["emberTick"] = float(p.get("emberTick", 0.0)) - dt
	if float(p["emberTick"]) <= 0.0:
		p["emberTick"] = 0.25
		var tick_dmg := Config.BOMB_BURN_DPS * 0.25
		for e in GameState.enemies:
			if bool(e.get("dead", false)):
				continue
			if Rng.dist(ex, ey, float(e.get("x", 0.0)), float(e.get("y", 0.0))) < Config.BOMB_BURN_RADIUS + float(e.get("r", 0.0)):
				e["slow"] = maxf(float(e.get("slow", 0.0)), 0.5)
				Combat.apply_dot(e, tick_dmg)

static func _tick_trap(p: Dictionary, dt: float) -> void:
	var trap_t := float(p.get("trapT", 0.0))
	if trap_t <= 0.0:
		return
	trap_t = maxf(0.0, trap_t - dt)
	p["trapT"] = trap_t
	var tx := float(p.get("trapX", 0.0))
	var ty := float(p.get("trapY", 0.0))
	p["trapTick"] = float(p.get("trapTick", 0.0)) - dt
	if float(p["trapTick"]) <= 0.0:
		p["trapTick"] = 0.25
		var tick_dmg := 0.75
		for e in GameState.enemies:
			if bool(e.get("dead", false)):
				continue
			if Rng.dist(tx, ty, float(e["x"]), float(e["y"])) < 60.0 + float(e.get("r", 0.0)):
				e["slow"] = maxf(float(e.get("slow", 0.0)), 0.6)
				Combat.apply_dot(e, tick_dmg)

static func _move(p: Dictionary, dt: float) -> void:
	var vx := 0.0
	var vy := 0.0
	if Controls.is_action_pressed("move_left"):
		vx -= 1.0
	if Controls.is_action_pressed("move_right"):
		vx += 1.0
	if Controls.is_action_pressed("move_up"):
		vy -= 1.0
	if Controls.is_action_pressed("move_down"):
		vy += 1.0
	var v := Vector2(vx, vy)
	if v.length() > 0.0:
		v = v.normalized()
	p["moving"] = v.length() > 0.0
	p["moveX"] = v.x
	p["moveY"] = v.y
	var fly := bool(p.get("fly", false))
	var room: Dictionary = GameState.room
	var mud := DungeonGenerator.is_mud(room, p["x"], p["y"], fly)
	var on_ice := DungeonGenerator.is_ice(room, p["x"], p["y"], fly)
	# 冰面：有输入时刷新滑行方向；无输入时按上次方向滑行 0.16 秒。
	if on_ice:
		if v.length() > 0.0:
			p["slideX"] = v.x
			p["slideY"] = v.y
			p["slideT"] = 0.16
		elif float(p.get("slideT", 0.0)) > 0.0:
			p["slideT"] = maxf(0.0, float(p["slideT"]) - dt)
			v = Vector2(float(p.get("slideX", 0.0)), float(p.get("slideY", 0.0)))
	var boost := 1.4 if float(p.get("speedBoostT", 0.0)) > 0.0 else 1.0
	var ice_mul := 1.12 if on_ice else 1.0
	var speed := float(p["moveSpeed"]) * (0.72 if mud else 1.0) * ice_mul * boost
	var dx := v.x * speed * dt
	var dy := v.y * speed * dt
	var r := float(p["r"])
	if absf(dx) > 0.0 and _can_be_at(p["x"] + dx, p["y"], r, fly):
		p["x"] = float(p["x"]) + dx
	if absf(dy) > 0.0 and _can_be_at(p["x"], p["y"] + dy, r, fly):
		p["y"] = float(p["y"]) + dy
	# 熔岩：非飞行状态下踩到就受伤（受伤无敌帧由 Combat 负责，不会每 tick 连续扣血）。
	if not fly and DungeonGenerator.is_lava(room, p["x"], p["y"]):
		if float(p.get("invincible", 0.0)) <= 0.0 and not bool(p.get("dead", false)):
			Combat.hurt_player(1)
	if v.length() > 0.0:
		var prev_step := int(floor(float(p["anim"])))
		p["anim"] = float(p["anim"]) + dt * 8.0
		var step := int(floor(float(p["anim"])))
		if step != prev_step and step % 2 == 0:
			AudioDirector.footstep()
			Effects.step_dust(float(p["x"]), float(p["y"]), float(p["moveX"]))
		if absf(v.x) > 0.1:
			p["facedir"] = 1 if v.x > 0.0 else -1
	else:
		p["anim"] = 0.0

## 星轨环（orbit 道具 / 双星环协同）：绕玩家旋转的星屑，接触敌人造成伤害并轻击退。
## 角度与命中冷却都在玩家逻辑字段中，参与快照/回放；纯表现只读这里的结果。
static func _update_orbit(p: Dictionary, dt: float) -> void:
	var n := int(p.get("orbitCount", 0))
	if n <= 0:
		return
	var ang0 := fposmod(float(p.get("orbitAngle", 0.0)) + dt * 2.7, TAU)
	p["orbitAngle"] = ang0
	var cds: Dictionary = p.get("orbitCd", {})
	for k in cds.keys():
		var left := float(cds[k]) - dt
		if left <= 0.0:
			cds.erase(k)
		else:
			cds[k] = left
	var px := float(p["x"])
	var py := float(p["y"])
	for i in range(n):
		var a := ang0 + TAU * float(i) / float(n)
		var ox := px + cos(a) * 30.0
		var oy := py + sin(a) * 30.0
		for e in GameState.enemies:
			if bool(e.get("dead", false)):
				continue
			var eid := str(int(e["id"]))
			if cds.has(eid):
				continue
			if Rng.dist(ox, oy, float(e["x"]), float(e["y"])) < float(e["r"]) + 5.0:
				cds[eid] = 0.4
				Combat.hit_enemy(e, 3.0 + float(p.get("plusDmg", 0.0)) * 0.2, a, false)
				if not bool(e.get("dead", false)):
					e["kbx"] = float(e.get("kbx", 0.0)) + cos(a) * 40.0
					e["kby"] = float(e.get("kby", 0.0)) + sin(a) * 40.0
	p["orbitCd"] = cds

static func _can_be_at(x: float, y: float, r: float, fly: bool) -> bool:
	var room: Dictionary = GameState.room
	for ox in [-r, r]:
		for oy in [-r, r]:
			if DungeonGenerator.point_hits_solid(room, x + ox, y + oy, fly, true):
				return false
	return true

static func _aim(p: Dictionary, _dt: float) -> void:
	var ax := 0.0
	var ay := 0.0
	if Controls.is_action_pressed("aim_left"):
		ax -= 1.0
	if Controls.is_action_pressed("aim_right"):
		ax += 1.0
	if Controls.is_action_pressed("aim_up"):
		ay -= 1.0
	if Controls.is_action_pressed("aim_down"):
		ay += 1.0
	# 键盘方向键瞄准保持最高优先级；LIVE 模式下鼠标移动/LMB 可接管瞄准与射击。
	var kb_len := Vector2(ax, ay).length()
	if kb_len > 0.0:
		p["aimAngle"] = atan2(ay, ax)
		p["aimSet"] = true
	elif Controls.live_mouse_aim():
		p["aimAngle"] = Controls.live_mouse_angle(p)
		p["aimSet"] = true
	var firing := kb_len > 0.0 or Controls.live_mouse_shooting()
	# 纯表现：是否正在瞄准，用于绘制准星；不写玩家字典，不进摘要。
	GameState.fx["aiming"] = kb_len > 0.0 or Controls.live_mouse_shooting()
	if firing and float(p["fireT"]) <= 0.0:
		ProjectileSystem.fire_tear(p)
