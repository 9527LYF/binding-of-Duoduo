extends Node
## 整局状态单例：保存玩家、敌人、房间、道具、计时器与界面状态，由 systems/ 与 main.gd 更新。

const ST_TITLE := "TITLE"
const ST_SELECT := "SELECT"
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
var dealsSkipped: int = 0
var angelDealsTaken: int = 0
var floorDealBought: bool = false
## 当前层交易概率表现（P6）：清房无伤 +天使概率，受击 −天使概率；随 start_floor 重置。
var floorNoHitRooms: int = 0
var floorHits: int = 0
var roomHits: int = 0
var ending: String = ""
var deep_mode: bool = false
var titleContracts: Array = []
var titleChallenge: String = ""
var titleDaily: String = ""
var titleSeedOverride: int = -1
var titleArchiveOpen: bool = false
var titleClearHistoryConfirm: bool = false
var titleSeedError: String = ""
var titleDeep: bool = false
## 纯界面/引导状态：不进快照/摘要。
var archivePage: int = 0
var pausePage: int = 0
var pauseItemPage: int = 0
var settingsOpen: bool = false
var settingsCursor: int = 0
var tutorialT: float = 0.0
var titleHover: int = -1
var selectHover: int = -1
var archiveSelected: int = 0
var archiveListPage: int = 0
var unlocked_items: Array = []
var unlocked_characters: Array = ["duoduo", "landou", "juanjuan"]
## P6：本局可用池（按种子从全部池道具中抽 Config.RUN_POOL_SIZE 件；非本局池道具视为不可用）。
var run_pool: Array = []
var seenEnemies: Dictionary = {}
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
		if ending.is_empty():
			ending = Endings.resolve(player)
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
	var resolved := Modifiers.resolve(cfg.get("contracts", []) as Array, str(cfg.get("challenge", "")))
	var unlock_hash := String(cfg.get("unlockSetHash", "fixture:none"))
	var daily_date := str(cfg.get("dailyDate", ""))
	# 每日固定全量池：不再用本地档案解锁集合覆盖 daily:<ruleset> 哈希，保证 LIVE/CLI/不同档案一致。
	if daily_date.is_empty() and cfg.has("unlockedItems"):
		unlock_hash = MetaStore.hash_for(cfg.get("unlockedItems", []) as Array)
	return {
		"character": char_id,
		"contracts": (cfg.get("contracts", []) as Array).duplicate(),
		"challenge": String(cfg.get("challenge", "")),
		"modifiers": resolved,
		"unlockSetHash": unlock_hash,
		"dailyDate": daily_date,
		"deep": bool(cfg.get("deep", false)),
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
	deep_mode = bool(cfg.get("deep", false))
	kills = 0
	damageDealt = 0.0
	time = 0.0
	itemsTaken = 0
	itemCounts = {}
	itemToast = {}
	lastErr = {}
	devilDealsTaken = 0
	dealsSkipped = 0
	angelDealsTaken = 0
	floorDealBought = false
	floorNoHitRooms = 0
	floorHits = 0
	roomHits = 0
	ending = ""
	unlocked_items = (cfg.get("unlockedItems", []) as Array).duplicate()
	unlocked_characters = (cfg.get("unlockedCharacters", Characters.base_ids()) as Array).duplicate()
	if Characters.is_hidden(char_id) and not unlocked_characters.has(char_id):
		unlocked_characters.append(char_id)
	seenEnemies = {}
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
	titleClearHistoryConfirm = false
	archivePage = 0
	pausePage = 0
	pauseItemPage = 0
	settingsOpen = false
	settingsCursor = 0
	tutorialT = 0.0
	titleHover = -1
	selectHover = -1
	archiveSelected = 0
	archiveListPage = 0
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
	run_pool = ItemPools.roll_run_pool(seed, Items.all_ids(), Config.RUN_POOL_SIZE)
	items = roll_run_items()
	player = make_player(char_id)
	start_floor()
	AudioDirector.start_music()

func start_floor() -> void:
	floor = clampi(floor, 1, Config.DEEP_MAX_FLOOR if deep_mode else Config.MAX_FLOOR)
	curse = Curses.roll(floor) if floor > 1 else {}
	if floor == 1 and Modifiers.flag("curseFromFloor1"):
		curse = Curses.DEFS[String(Rng.pick("generation", Curses.IDS))].duplicate()
	world = DungeonGenerator.gen_floor(floor, curse)
	world["secretOpened"] = false
	floorDealBought = false
	floorNoHitRooms = 0
	floorHits = 0
	roomHits = 0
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
	# 仅允许在 1..MAX_FLOOR 内推进；章节/主题由 Floors 表派生，楼层状态本身只保存 floor 序号。
	if floor >= Config.MAX_FLOOR and not deep_mode:
		return
	if floor >= Config.DEEP_MAX_FLOOR:
		return
	if not floorDealBought and not Modifiers.flag("dealsDisabled"):
		for rk in (world.get("rooms", {}) as Dictionary).keys():
			if String((world["rooms"][rk] as Dictionary).get("type", "")) == "deal":
				dealsSkipped += 1
				break
	floor += 1
	start_floor()
	AudioDirector.next_floor()

func roll_run_items() -> Array:
	var pool: Dictionary = {}
	for pid in run_pool:
		pool[String(pid)] = true
	var out: Array = []
	for d in Items.DEFS:
		var copy: Dictionary = d.duplicate(true)
		var id := String(d.get("id", ""))
		var locked := not unlocked_items.is_empty() and not unlocked_items.has(id)
		copy["_used"] = locked or not pool.has(id)
		out.append(copy)
	return out

## P3-S 权重池抽取（P3-A 起 ruleset-p3-3）：
## - where 映射到池（treasure/shop/boss/deal_devil/deal_angel/risk，5 大池）；
## - 只在未获得（_used=false）的池成员中按“池品质权重 × 道具权重”加权抽取（Rng 的 loot 流）；
## - 抽到不立即消耗：真正拾取进玩家（ItemEffects.apply_item -> mark_item_used）才标记 _used（不放回）；
## - 小池（deal/risk）成员全被拿完时先回退到“全部未用道具”通用池，只有 24 件全部获得后才降级为余烬并记录 poolExhausted；
## - exclude 用于同一批报价（商店 2 格/交易 2 件）内部去重，不写状态。
func roll_item(where: String = "", exclude: Array = []) -> Dictionary:
	if Modifiers.flag("itemDrawDisabled"):
		return Items.FALLBACK.duplicate(true)
	var pool_id := ItemPools.pool_for(where)
	var excluded: Dictionary = {}
	for ex in exclude:
		excluded[String(ex)] = true
	var allowed: Dictionary = {}
	for mid in ItemPools.member_ids(pool_id):
		allowed[String(mid)] = true
	var candidates: Array = []
	for it in items:
		var iid := String(it.get("id", ""))
		if bool(it.get("_used", false)) or excluded.has(iid):
			continue
		if allowed.has(iid):
			candidates.append(it)
	var fallback_pool := false
	if candidates.is_empty():
		# 该池未用成员为空：先借用全局未用池（避免恶魔/风险等小池被其它来源挤空提前变余烬）
		for it in items:
			var iid2 := String(it.get("id", ""))
			if bool(it.get("_used", false)) or excluded.has(iid2):
				continue
			candidates.append(it)
		if candidates.is_empty():
			# P6：全部本局池道具已获得后，允许「可叠加被动」重复出现（优先当前池），不再直接只出余烬。
			var dup_pool: Array = []
			var dup_any: Array = []
			for it in items:
				var iid3 := String(it.get("id", ""))
				if excluded.has(iid3) or not run_pool.has(iid3):
					continue
				if not Items.has_id(iid3) or not bool(Items.by_id(iid3).get("stack", false)):
					continue
				dup_any.append(it)
				if allowed.has(iid3):
					dup_pool.append(it)
			var dup_cands: Array = dup_pool if not dup_pool.is_empty() else dup_any
			if not dup_cands.is_empty():
				var dup_idx := ItemPools.weighted_index(pool_id if not dup_pool.is_empty() else "treasure",
					dup_cands, Rng.randf("loot"))
				return dup_cands[maxi(dup_idx, 0)]
			poolExhausted += 1
			print("[pool] %s 池已抽空且无可叠加道具 -> 余烬补偿" % pool_id)
			return Items.FALLBACK.duplicate(true)
		fallback_pool = true
	var idx := ItemPools.weighted_index("treasure" if fallback_pool else pool_id, candidates, Rng.randf("loot"))
	return candidates[maxi(idx, 0)]

## 真正获得道具时调用：把对应池条目标记为已用（全局不放回）；余烬/角色药水不占池。
func mark_item_used(id: String) -> void:
	if id == "fallback" or id == "potion":
		return
	for it in items:
		if String(it.get("id", "")) == id:
			it["_used"] = true
			return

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
		"owned": {}, "itemStacks": {}, "synergies": {}, "sets": {}, "synDmgMult": 1.0,
		"synHeal": 0.0, "synBounces": 0, "testMode": false,
		"orbitCount": 0, "orbitAngle": 0.0, "orbitCd": {},
		"novaHasteT": 0.0, "speedBoostT": 0.0, "setSticky": false,
		"tearSizeBonus": 0.0, "echoChance": 0.0, "echoDmg": 0.5,
		"splashRadius": 0.0, "splashMul": 0.3, "ricochetMul": 1.0,
		"frenzyT": 0.0, "frenzyBonusT": 0.0, "soulDmgPerHeart": 0.0,
		"soulCapBonus": 0, "soulbloomCount": 0, "mossCount": 0,
		"slideT": 0.0, "slideX": 0.0, "slideY": 0.0, "deepScale": 1.0,
	}
	var mods: Dictionary = Modifiers.active()
	if absf(float(mods.get("damageMul", 1.0)) - 1.0) > 0.0001:
		p["base"]["damage"] = float(p["base"]["damage"]) * float(mods["damageMul"])
		p["damage"] = float(p["damage"]) * float(mods["damageMul"])
	if int(mods.get("redContainersDelta", 0)) != 0:
		p["redContainers"] = maxi(2, int(p["redContainers"]) + int(mods["redContainersDelta"]))
		p["redHp"] = int(p["redContainers"])
	if int(mods.get("startRedHalf", 0)) > 0:
		p["redContainers"] = maxi(2, int(mods["startRedHalf"]))
		p["redHp"] = int(p["redContainers"])
	p["bombs"] = maxi(0, int(p["bombs"]) + int(mods.get("startBombsDelta", 0)))
	for sid in (mods.get("startItems", []) as Array):
		p["owned"][String(sid)] = true
		mark_item_used(String(sid))
	var start_passive: Variant = c.get("startPassive", null)
	if start_passive is Dictionary:
		p["owned"][String(start_passive.get("id", ""))] = true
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
	var spot := DungeonGenerator.safe_point(room, x, float(p["y"]))
	room.get("droppedItems", []).append({"id": next_id(), "def": old, "x": spot.x, "y": spot.y, "noPickupT": 0.7})
	Effects.world_text(spot.x, spot.y - 18.0, "脱落 · 去地上拾取可切换")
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
	if state != ST_TITLE and state != ST_SELECT and state != ST_PAUSE and state != ST_WIN and state != ST_DEATH:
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
	if not SettingsStore.shake_enabled():
		shake = 0.0
		shake_offset = Vector2.ZERO
		return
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
			Combat.hit_enemy(e, 18.0 + float(player.get("damage", 1.5)) * 2.0, 0.0, false)
		bullets.clear()
		Effects.world_text(player["x"], player["y"] - 26.0, "泥团震击！")
	elif id == "landou":
		player["invincible"] = Config.DINO_DURATION
		player["dino"] = true
		player["dinoT"] = Config.DINO_DURATION
		add_shake(18.0)
		bullets.clear()
		for e in enemies:
			Combat.hit_enemy(e, 14.0 + float(player.get("damage", 1.5)) * 1.5, 0.0, false)
			e["slow"] = maxf(float(e.get("slow", 0.0)), 2.0)
	elif id == "tangtang":
		player["invincible"] = maxf(float(player["invincible"]), 1.0)
		add_shake(12.0)
		AudioDirector.charge_up()
		Effects.ring_wave(player["x"], player["y"])
		Effects.ring_wave(player["x"], player["y"])
		bullets.clear()
		for e in enemies:
			Combat.hit_enemy(e, 10.0 + float(player.get("damage", 2.0)) * 1.5, 0.0, false)
			if not bool(e.get("dead", false)):
				e["slow"] = maxf(float(e.get("slow", 0.0)), 3.0)
		Effects.world_text(player["x"], player["y"] - 26.0, "糖潮回响！")
	else:
		player["shield"] = 5.0
		player["invincible"] = maxf(float(player["invincible"]), 0.8)
		player["shieldFlash"] = 0.3
		add_shake(8.0)
		AudioDirector.charge_up()
		Effects.ring_wave(player["x"], player["y"])
		Effects.ring_wave(player["x"], player["y"])
		Effects.burst(player["x"], player["y"], Color(0.37, 0.69, 1.0), 26, 110.0)
