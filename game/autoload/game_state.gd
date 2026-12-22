extends Node
## 整局状态单例：保存玩家、敌人、房间、道具、计时器与界面状态，由 systems/ 与 main.gd 更新。

const ST_TITLE := "TITLE"
const ST_PLAY := "PLAY"
const ST_PAUSE := "PAUSE"
const ST_FLOOR := "FLOOR"
const ST_DEATH := "DEATH"
const ST_WIN := "WIN"

var state: String = ST_TITLE
var tick: int = 0
var next_id_counter: int = 0
var run_config: Dictionary = {}
var floor: int = 1
var kills: int = 0
var combo: int = 0
var comboT: float = 0.0
var bestCombo: int = 0
var damageDealt: float = 0.0
var itemsTaken: int = 0
var itemCounts: Dictionary = {}
var itemToast: Dictionary = {}
var roomsSeen: int = 0
var seed: int = 0
var time: float = 0.0
var runTimer: float = 0.0
var floorT: float = -1.2
var rage: float = 0.0
var selChar: int = 0
var selCharAnim: float = 0.0
var devilDealsTaken: int = 0
var poolExhausted: int = 0
var chainBudgetHits: int = 0
var saveSchema: int = 1
var curse: Dictionary = {}
var doorT: float = 0.0
var doorPhase: String = ""          # out=掩入 / in=揭示 / 空=可行动
var doorDir: String = ""
var doorDenyT: float = 0.0
var roomToast: Dictionary = {}
var bossBarT: float = 0.0
var lastErr: Dictionary = {}

var world: Dictionary = {}
var world_serial: int = 0
var room: Dictionary = {}
var player: Dictionary = {}
var enemies: Array = []
var tears: Array = []
var bullets: Array = []
var parts: Array = []
var draws: Array = []
var floatingTexts: Array = []
var items: Array = []
var pickups: Array = []
var bombs: Array = []
var chests: Array = []
var lastRoom: Dictionary = {}
var nextRoomEnter: Dictionary = {"doorT": 0.0}

var cam_x: float = -24.0
var cam_y: float = 0.0
var cam_ready: bool = false
var shake: float = 0.0
var shake_offset: Vector2 = Vector2.ZERO
var hitstop: float = 0.0
var trail_count: int = 0
## 纯表现计时器（枪口后坐、受击脉冲等）：不进 digest，不影响回放。
var fx: Dictionary = {}

func set_state(next: String) -> void:
	if state == next:
		return
	var prev := state
	state = next
	EventBus.state_changed.emit(prev, next)
	if next == ST_WIN:
		EventBus.run_win.emit()
	elif next == ST_DEATH:
		EventBus.run_death.emit()
		AudioDirector.stop_music()

# ---------------------------------------------------------------- 整局流程
## 每局从 1 递增的逻辑 ID（敌人/弹道/掉落/宝箱/炸弹等共用），不进任何静态全局计数。
func next_id() -> int:
	next_id_counter += 1
	return next_id_counter

func _build_run_config(char_id: String, cfg: Dictionary) -> Dictionary:
	return {
		"character": char_id,
		"contracts": (cfg.get("contracts", []) as Array).duplicate(),
		"challenge": String(cfg.get("challenge", "")),
		"modifiers": (cfg.get("modifiers", {}) as Dictionary).duplicate(true),
		"unlockSetHash": String(cfg.get("unlockSetHash", "fixture:none")),
		"settings": (cfg.get("settings", {}) as Dictionary).duplicate(true),
	}

## 开局唯一入口：显式种子（<0 时仅在此生成一次默认种子）+ 全量清理上一局状态。
func new_run(char_id: String, run_seed: int = -1, cfg: Dictionary = {}) -> void:
	seed = run_seed if run_seed >= 0 else Rng.generate_seed()
	Rng.reset_run(seed)
	Depth.reset_run()
	BuildResolver.reset_run()
	tick = 0
	next_id_counter = 0
	run_config = _build_run_config(char_id, cfg)
	floor = 1
	kills = 0
	combo = 0
	comboT = 0.0
	bestCombo = 0
	damageDealt = 0.0
	time = 0.0
	itemsTaken = 0
	itemCounts = {}
	itemToast = {}
	lastErr = {}
	devilDealsTaken = 0
	poolExhausted = 0
	chainBudgetHits = 0
	roomsSeen = 0
	runTimer = 0.0
	rage = 0.0
	hitstop = 0.0
	trail_count = 0
	fx = {}
	curse = {}
	bossBarT = 0.0
	doorT = 0.0
	doorPhase = ""
	doorDir = ""
	doorDenyT = 0.0
	roomToast = {}
	nextRoomEnter = {}
	world = {}
	room = {}
	enemies = []
	tears = []
	bullets = []
	parts = []
	draws = []
	floatingTexts = []
	pickups = []
	bombs = []
	chests = []
	lastRoom = {}
	cam_x = -24.0
	cam_y = 0.0
	cam_ready = false
	shake = 0.0
	shake_offset = Vector2.ZERO
	items = roll_run_items()
	player = make_player(char_id)
	start_floor()
	AudioDirector.start_music()

func start_floor() -> void:
	curse = Curses.roll(floor) if floor > 1 else {}
	world = DungeonGenerator.gen_floor(floor, curse)
	world_serial += 1
	room = {}
	enemies = []
	tears = []
	bullets = []
	parts = []
	trail_count = 0
	draws = []
	floatingTexts = []
	pickups = []
	bombs = []
	chests = []
	lastRoom = {}
	nextRoomEnter = {}
	doorT = 0.0
	doorPhase = ""
	doorDir = ""
	doorDenyT = 0.0
	hitstop = 0.0
	floorT = -1.2
	cam_ready = false
	EventBus.floor_enter.emit(floor)

func goto_next_floor() -> void:
	# 旧版只 floor++ + startFloor()，不切 FLOOR 状态，因此过层没有横幅
	floor += 1
	start_floor()
	AudioDirector.next_floor()

func roll_run_items() -> Array:
	var out: Array = []
	for d in Items.DEFS:
		var copy: Dictionary = d.duplicate(true)
		copy["_used"] = false
		out.append(copy)
	return out

## P3-S 权重池抽取：
## - where 映射到池（treasure/shop/boss/deal_devil/deal_angel/risk，5 大池）；
## - 只在未使用的池成员中按“池品质权重 × 道具权重”加权抽取（Rng 的 loot 流）；
## - 抽中即标记 _used（不放回）；池空时显式降级为余烬并记录 poolExhausted，不再返回冒充道具。
func roll_item(where: String = "") -> Dictionary:
	var pool_id := ItemPools.pool_for(where)
	var allowed: Dictionary = {}
	for mid in ItemPools.member_ids(pool_id):
		allowed[String(mid)] = true
	var candidates: Array = []
	for it in items:
		if bool(it.get("_used", false)):
			continue
		if allowed.has(String(it.get("id", ""))):
			candidates.append(it)
	if candidates.is_empty():
		poolExhausted += 1
		print("[pool] %s 池已抽空 -> 余烬补偿" % pool_id)
		return Items.FALLBACK.duplicate(true)
	var idx := ItemPools.weighted_index(pool_id, candidates, Rng.randf("loot"))
	var chosen: Dictionary = candidates[maxi(idx, 0)]
	chosen["_used"] = true
	return chosen

func make_player(char_id: String) -> Dictionary:
	var c: Dictionary = Characters.by_id(char_id)
	var whole := int(c["maxHearts"])
	var p: Dictionary = {
		"id": c["id"], "name": c["name"], "color": c["color"],
		"rageName": c["rageName"], "rageDesc": c["rageDesc"],
		"redContainers": whole * 2, "redHp": whole * 2, "soulHp": 0,
		"base": {
			"damage": float(c["damage"]), "shotSpeed": float(c["shotSpeed"]),
			"fireCd": float(c["fireCd"]), "moveSpeed": float(c["moveSpeed"]),
			"range": 0.55,
		},
		"damage": float(c["damage"]), "shotSpeed": float(c["shotSpeed"]),
		"fireCd": float(c["fireCd"]), "moveSpeed": float(c["moveSpeed"]),
		"x": 144.0, "y": 88.0, "r": 7.0, "range": 0.55,
		"multishot": 1, "homing": false, "pierce": false,
		"plusDmg": 0.0, "invincible": 0.0,
		"aimAngle": -PI / 2.0, "aimSet": false, "fireT": 0.0,
		"anim": 0.0, "facedir": 1, "shield": 0.0, "shieldFlash": 0.0,
		"flashHit": 0.0, "luck": 0.0,
		"explosive": false, "lifesteal": false, "fly": false,
		"bounce": false, "glass": false, "dino": false, "dinoT": 0.0,
		"freezeChance": 0.0, "coins": 0, "bombs": 1, "keys": 0,
		"dead": false, "dieT": 0.0,
		"active": {}, "activeReady": false, "activeCharge": 1.0,
		"rageMult": 1.0,
		"owned": {}, "synergies": {}, "sets": {}, "synDmgMult": 1.0,
		"synHeal": 0.0, "synBounces": 0, "testMode": false,
		"orbitCount": 0, "orbitAngle": 0.0, "orbitCd": {},
		"novaHasteT": 0.0, "speedBoostT": 0.0, "setSticky": false,
	}
	var start_active: Variant = c.get("startActive", null)
	if start_active != null:
		equip_active(p, start_active)
	BuildResolver.resolve(p)
	return p

func equip_active(p: Dictionary, def: Dictionary) -> void:
	if not p["active"].is_empty() and p["active"].get("def", {})["id"] != def["id"]:
		drop_active(p)
	p["active"] = {
		"def": def, "kind": def["id"], "name": def["cn"],
		"cooldown": float(def.get("cooldown", Items.ACTIVE_COOLDOWN.get(def["id"], 4.0))),
	}
	p["activeReady"] = true
	p["activeCharge"] = 0.0

func drop_active(p: Dictionary) -> void:
	if p["active"].is_empty():
		return
	var old: Dictionary = p["active"]["def"]
	var x: float = float(p["x"]) - 34.0
	if x < 16.0:
		x = float(p["x"]) + 34.0
	x = clampf(x, 16.0, DungeonGenerator.room_w(room) - 16.0)
	room.get("droppedItems", []).append({"id": next_id(), "def": old, "x": x, "y": p["y"], "noPickupT": 0.7})
	Effects.world_text(x, p["y"] - 18.0, "脱落 · 去地上拾取可切换")
	p["active"] = {}
	p["activeReady"] = false
	p["activeCharge"] = 1.0

# ---------------------------------------------------------------- 计时与反馈
func add_rage(dmg: float) -> void:
	var before := rage
	rage = minf(Config.RAGE_MAX, rage + dmg * float(player.get("rageMult", 1.0)))
	if before < Config.RAGE_MAX and rage >= Config.RAGE_MAX:
		Effects.world_text(player["x"], player["y"] - 24.0, "R 大招就绪！")
		AudioDirector.rage_ready()
		EventBus.rage_full.emit()

func add_toast(name: String, desc: String) -> void:
	itemToast = {"name": name, "desc": desc, "t": 2.5}

func tick_timers(dt: float) -> void:
	time += dt
	if state != ST_TITLE and state != ST_PAUSE and state != ST_WIN and state != ST_DEATH:
		runTimer += dt
	if not itemToast.is_empty():
		itemToast["t"] = float(itemToast["t"]) - dt
		if float(itemToast["t"]) <= 0.0:
			itemToast = {}
	if not lastErr.is_empty():
		lastErr["t"] = float(lastErr["t"]) - dt
		if float(lastErr["t"]) <= 0.0:
			lastErr = {}
	doorDenyT = maxf(0.0, doorDenyT - dt)
	if not roomToast.is_empty():
		roomToast["t"] = float(roomToast["t"]) - dt
		if float(roomToast["t"]) <= 0.0:
			roomToast = {}

func add_shake(amount: float) -> void:
	shake = minf(9.0, maxf(shake, amount))

func update_camera(dt: float) -> void:
	var vw: float = float(Config.CANVAS_W) / float(Config.SCALE)
	var vh: float = float(Config.CANVAS_H - Config.HUD_H) / float(Config.SCALE)
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	# 房间比视口窄时水平居中，变宽时跟随玩家；纵向始终跟随并夹在房间内
	var target_x: float = (rw - vw) * 0.5
	if rw > vw:
		target_x = clampf(float(player.get("x", 0.0)) - vw * 0.5, 0.0, rw - vw)
	var target_y: float = float(player.get("y", 0.0)) - vh * 0.5
	target_y = clampf(target_y, -8.0, rh - vh + 8.0)
	if not cam_ready:
		cam_x = target_x
		cam_y = target_y
		cam_ready = true
	else:
		var follow := 1.0 - pow(0.88, dt * 60.0)
		cam_x = lerpf(cam_x, target_x, follow)
		cam_y = lerpf(cam_y, target_y, follow)
	shake = maxf(0.0, shake - dt * 26.0)
	shake_offset = Vector2(
		Rng.frnd("presentation", -1.0, 1.0),
		Rng.frnd("presentation", -1.0, 1.0)
	) * shake

func world_to_screen(wx: float, wy: float) -> Vector2:
	return Vector2(
		(wx - cam_x) * Config.SCALE + shake_offset.x,
		(wy - cam_y) * Config.SCALE + Config.HUD_H + shake_offset.y
	)

# ---------------------------------------------------------------- 大招
func unleash_rage() -> void:
	if player.is_empty() or rage < Config.RAGE_MAX:
		Effects.world_text(player.get("x", 0.0), player.get("y", 0.0) - 22.0,
			"怒气 %d/100 · R 大招未就绪" % int(rage))
		AudioDirector.denied()
		return
	rage = 0.0
	var id: String = player["id"]
	if id == "duoduo":
		player["invincible"] = maxf(float(player["invincible"]), 1.2)
		add_shake(16.0)
		AudioDirector.boom()
		Effects.ring_wave(player["x"], player["y"])
		Effects.ring_wave(player["x"], player["y"])
		for e in enemies:
			Combat.hit_enemy(e, 16.0 + float(player["plusDmg"]), 0.0, false)
		bullets.clear()
		Effects.world_text(player["x"], player["y"] - 26.0, "泥团震击！")
	elif id == "landou":
		player["invincible"] = Config.DINO_DURATION
		player["dino"] = true
		player["dinoT"] = Config.DINO_DURATION
		add_shake(18.0)
		bullets.clear()
		for e in enemies:
			Combat.hit_enemy(e, 14.0 + float(player["plusDmg"]), 0.0, false)
			e["slow"] = maxf(float(e.get("slow", 0.0)), 2.0)
	else:
		player["shield"] = 5.0
		player["invincible"] = maxf(float(player["invincible"]), 0.8)
		player["shieldFlash"] = 0.3
		add_shake(8.0)
		AudioDirector.charge_up()
		Effects.ring_wave(player["x"], player["y"])
		Effects.ring_wave(player["x"], player["y"])
		Effects.burst(player["x"], player["y"], Color(0.37, 0.69, 1.0), 26, 110.0)
