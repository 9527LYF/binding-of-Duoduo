extends Node2D
## 主控制器：Input Map、六态状态机、主循环与房间切换。
## 当前由 _process(delta) 驱动 step()，随渲染帧推进玩法；固定 tick 与输入抽象见 docs/determinism.md。

@onready var world_view: Node2D = $WorldView
@onready var hud_view: Node2D = $HUD/HUDView

var _world_serial := -1
var _audio_unlocked := false

const ACTIONS := {
	"move_left": [KEY_A], "move_right": [KEY_D],
	"move_up": [KEY_W], "move_down": [KEY_S],
	"aim_left": [KEY_LEFT], "aim_right": [KEY_RIGHT],
	"aim_up": [KEY_UP], "aim_down": [KEY_DOWN],
	"rage": [KEY_R], "pause": [KEY_P, KEY_ESCAPE],
	"confirm": [KEY_ENTER, KEY_SPACE], "use_active": [KEY_SPACE],
	"place_bomb": [KEY_B], "interact": [KEY_E],
	"mute": [KEY_M], "music": [KEY_T], "test": [KEY_X],
	"back_to_title": [KEY_Q],
	"select_left": [KEY_LEFT, KEY_A], "select_right": [KEY_RIGHT, KEY_D],
}

func _ready() -> void:
	_setup_input_map()
	GameState.state = GameState.ST_TITLE
	if OS.get_cmdline_user_args().has("--smoke"):
		_run_smoke()

## 无渲染的自检：模拟一局，验证地牢生成、房间进入、敌人 AI 与状态机不抛异常。
## 用法: godot --headless --path game -- --smoke
func _run_smoke() -> void:
	_start_run(true)
	_sync_world()
	# 进入一个战斗房，覆盖敌人生成、AI、弹幕与战斗链路
	for r in GameState.world["rooms"].values():
		if String(r["type"]) == "combat":
			_enter_room(r, "")
			r["affix"] = "rich"
			if not GameState.enemies.is_empty():
				var ve: Dictionary = GameState.enemies[0]
				ve["crown"] = true
				ve["trait"] = "vortex"
				ve["traitCd"] = 0.1
				ve["hp"] = 9999.0
				ve["maxHp"] = 9999.0
			break
	var affixed := 0
	for ar in GameState.world["rooms"].values():
		if not String(ar.get("affix", "")).is_empty():
			affixed += 1
	var type_counts := {}
	var size_counts := {}
	for tr in GameState.world["rooms"].values():
		var tt := String(tr["type"])
		type_counts[tt] = int(type_counts.get(tt, 0)) + 1
		var sk := "%dx%d" % [DungeonGenerator.room_cols(tr), DungeonGenerator.room_rows(tr)]
		size_counts[sk] = int(size_counts.get(sk, 0)) + 1
	print("[smoke] room types: ", type_counts)
	print("[smoke] room sizes: ", size_counts)
	var boss_room: Dictionary = GameState.world["start"]
	for br in GameState.world["rooms"].values():
		if String(br["type"]) == "boss":
			boss_room = br
			break
	print("[smoke] fixed sizes: start=%dx%d boss=%dx%d" % [
		DungeonGenerator.room_cols(GameState.world["start"]),
		DungeonGenerator.room_rows(GameState.world["start"]),
		DungeonGenerator.room_cols(boss_room), DungeonGenerator.room_rows(boss_room)])
	print("[smoke] start: floor=%d rooms=%d affixed=%d enemies=%d items=%d state=%s" % [
		GameState.floor, GameState.world["rooms"].size(), affixed, GameState.enemies.size(),
		GameState.items.size(), GameState.state])
	var max_bullets := 0
	for i in range(900):
		if i % 20 == 0 and not GameState.player.is_empty():
			GameState.player["aimAngle"] = float(i) * 0.37
			ProjectileSystem.fire_tear(GameState.player)
		if i == 400:
			var dummy: Dictionary = EnemySystem.make_enemy(
				String(Enemies.pool(GameState.floor)[0]), 100.0, 80.0)
			dummy["crown"] = true
			dummy["trait"] = "splitter"
			GameState.enemies.append(dummy)
			Combat.kill_enemy(dummy)
			GameState.player["freezeChance"] = 0.0
		step(Config.DT)
		max_bullets = maxi(max_bullets, GameState.bullets.size())
	print("[smoke] end: state=%s floor=%d kills=%d bestCombo=%d synergies=%d grade=%s enemies=%d maxBullets=%d hp=%.1f tears=%d bullets=%d parts=%d" % [
		GameState.state, GameState.floor, GameState.kills, GameState.bestCombo,
		Depth.synergy_count(), Depth.grade(), GameState.enemies.size(), max_bullets,
		float(GameState.player.get("hearts", 0.0)), GameState.tears.size(),
		GameState.bullets.size(), GameState.parts.size()])
	get_tree().quit()

func _setup_input_map() -> void:
	for action in ACTIONS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = int(code)
			InputMap.action_add_event(action, ev)

## 主循环跟随渲染帧：Web 上固定物理步长补帧会出现「一帧推进两步、只画一次」的跳跃。
## dt 钳制到 1/240..1/20，低帧率下不会穿墙，也不会一次推进过量。
func _process(delta: float) -> void:
	step(clampf(delta, 1.0 / 240.0, 1.0 / 20.0))

func step(dt: float) -> void:
	_unlock_audio_on_first_key()
	_handle_global_input()
	if GameState.hitstop > 0.0:
		GameState.hitstop = maxf(0.0, GameState.hitstop - dt)
		GameState.tick_timers(dt)
		_sync_world()
		world_view.queue_redraw()
		hud_view.queue_redraw()
		return
	match GameState.state:
		GameState.ST_TITLE:
			_update_title(dt)
		GameState.ST_FLOOR:
			GameState.floorT += dt
			if GameState.floorT >= 0.75:
				GameState.set_state(GameState.ST_PLAY)
		GameState.ST_PLAY:
			_update_world(dt)
		GameState.ST_PAUSE:
			if Input.is_action_just_pressed("pause"):
				GameState.set_state(GameState.ST_PLAY)
		GameState.ST_DEATH:
			Effects.update(dt)
			if Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("rage"):
				_start_run(false)
		GameState.ST_WIN:
			if Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("rage"):
				_start_run(false)
	GameState.tick_timers(dt)
	_sync_world()
	world_view.queue_redraw()
	hud_view.queue_redraw()

func _unlock_audio_on_first_key() -> void:
	if _audio_unlocked:
		return
	for action in ["confirm", "move_left", "move_right", "move_up", "move_down",
			"aim_left", "aim_right", "aim_up", "aim_down", "rage", "pause", "test"]:
		if Input.is_action_just_pressed(action):
			_audio_unlocked = true
			AudioDirector.on_first_key()
			return

func _handle_global_input() -> void:
	if Input.is_action_just_pressed("mute"):
		AudioDirector.toggle_mute()
	if Input.is_action_just_pressed("music"):
		AudioDirector.toggle_music()
	var s := GameState.state
	if Input.is_action_just_pressed("back_to_title"):
		if s == GameState.ST_PAUSE or s == GameState.ST_DEATH or s == GameState.ST_WIN:
			GameState.set_state(GameState.ST_TITLE)
			AudioDirector.stop_music()
			GameState.itemToast = {}
			GameState.combo = 0
			GameState.comboT = 0.0
			return
		elif s == GameState.ST_PLAY or s == GameState.ST_FLOOR:
			GameState.set_state(GameState.ST_PAUSE)
			return
	if Input.is_action_just_pressed("test"):
		if s == GameState.ST_TITLE or s == GameState.ST_DEATH or s == GameState.ST_WIN:
			_start_run(true)
		elif s == GameState.ST_PLAY or s == GameState.ST_FLOOR or s == GameState.ST_PAUSE:
			ItemEffects.max_out_player(GameState.player)

func _start_run(test_mode: bool = false) -> void:
	var c: Dictionary = Characters.by_index(GameState.selChar)
	GameState.new_run(String(c["id"]))
	GameState.set_state(GameState.ST_FLOOR)
	if test_mode:
		ItemEffects.max_out_player(GameState.player)
		GameState.floorT = 0.75       # 跳过楼层横幅
	AudioDirector.start_music()

func _update_title(dt: float) -> void:
	if Input.is_action_just_pressed("select_left"):
		GameState.selChar = int(posmod(GameState.selChar + 2, Characters.count()))
	if Input.is_action_just_pressed("select_right"):
		GameState.selChar = int(posmod(GameState.selChar + 1, Characters.count()))
	if Input.is_action_just_pressed("confirm"):
		_start_run(false)
	var diff := float(GameState.selChar) - GameState.selCharAnim
	if diff > float(Characters.count()) * 0.5:
		diff -= float(Characters.count())
	if diff < -float(Characters.count()) * 0.5:
		diff += float(Characters.count())
	GameState.selCharAnim += diff * minf(1.0, dt * 9.0)
	if absf(diff) < 0.02:
		GameState.selCharAnim = float(GameState.selChar)

func _update_world(dt: float) -> void:
	if Input.is_action_just_pressed("pause"):
		GameState.set_state(GameState.ST_PAUSE)
		return
	if Input.is_action_just_pressed("rage"):
		GameState.unleash_rage()
	# 过门黑场期间冻结战斗与移动，只保留粒子和过门时序
	var transitioning := GameState.doorT > 0.0 or not GameState.nextRoomEnter.is_empty()
	if not transitioning:
		PlayerSystem.update(dt)
		ProjectileSystem.update(dt)
		PickupSystem.update_bombs(dt)
		EnemySystem.update(dt)
		Depth.tick(dt)
	Effects.update(dt)
	GameState.doorT = maxf(0.0, GameState.doorT - dt)
	_advance_door_transition()
	GameState.bossBarT = maxf(0.0, GameState.bossBarT - dt)
	var r: Dictionary = GameState.room
	if float(r.get("unlockT", 0.0)) > 0.0:
		r["unlockT"] = maxf(0.0, float(r["unlockT"]) - dt)
	# 保险：非 Boss 房已无存活敌人却仍锁门时强制解锁并播放开门动效
	if not r.is_empty() and String(r.get("type", "")) != "boss" and bool(r.get("locked", false)):
		if Combat.room_cleared():
			_unlock_room(r)
	GameState.update_camera(dt)
	_check_room_transition()

func _sync_world() -> void:
	if GameState.world.is_empty():
		return
	if _world_serial == GameState.world_serial:
		return
	_world_serial = GameState.world_serial
	_enter_room(GameState.world["start"], "")

func _enter_room(room: Dictionary, from_dir: String) -> void:
	GameState.lastRoom = GameState.room
	GameState.nextRoomEnter = {}
	GameState.room = room
	GameState.enemies = room["enemies"]
	GameState.chests = room["chests"]
	GameState.pickups = room["pickups"]
	GameState.draws = room["draws"]
	GameState.bombs = room["bombs"]
	GameState.tears.clear()
	GameState.bullets.clear()
	GameState.parts.clear()
	GameState.floatingTexts.clear()
	var p: Dictionary = GameState.player
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	var cx := rw * 0.5
	var cy := rh * 0.5
	# from_dir 指玩家所走过的那扇门在「新房间」里的方位，出生点必须贴该门内侧
	match from_dir:
		"w":
			p["x"] = Config.INSET
			p["y"] = cy
		"e":
			p["x"] = rw - Config.INSET
			p["y"] = cy
		"n":
			p["x"] = cx
			p["y"] = Config.INSET
		"s":
			p["x"] = cx
			p["y"] = rh - Config.INSET
		_:
			p["x"] = cx
			p["y"] = cy
	p["moving"] = false
	if not bool(room.get("visited", false)):
		room["visited"] = true
		GameState.roomsSeen += 1
		_populate_room(room)
	_reveal_secret_neighbors(room)
	var alive: Array = []
	for e in room["enemies"]:
		if not e.get("dead", false):
			alive.append(e)
	room["enemies"] = alive
	GameState.enemies = room["enemies"]
	room["unlockT"] = 0.0
	room["locked"] = not GameState.enemies.is_empty()
	GameState.doorT = Config.DOOR_T
	GameState.doorPhase = "in"
	GameState.doorDir = from_dir
	GameState.cam_ready = false
	Depth.on_room_enter(room)
	EventBus.room_entered.emit(room)
	if not from_dir.is_empty():
		Effects.ring_wave(float(p["x"]), float(p["y"]), Color(0.58, 0.82, 1.0))
		GameState.add_shake(1.6)
		GameState.roomToast = {"text": _room_label(room), "t": 1.3}

func _room_label(room: Dictionary) -> String:
	match String(room.get("type", "")):
		"start": return "起点房"
		"boss": return "Boss 房"
		"item": return "道具房"
		"treasure": return "宝藏房"
		"shop": return "商店"
		"secret": return "隐藏房"
		"elite": return "精英房"
	return "战斗房"

func _populate_room(room: Dictionary) -> void:
	var type := String(room["type"])
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	match type:
		"item":
			room["pedestals"].append({"x": cx, "y": cy - 8.0, "item": GameState.roll_item("item")})
		"treasure":
			room["pedestals"].append({"x": cx, "y": cy - 8.0, "item": GameState.roll_item("treasure")})
			room["chests"].append({
				"x": cx - 40.0, "y": cy, "open": false, "locked": true,
				"item": GameState.roll_item("chest"), "room": room,
			})
			EnemySystem.spawn_room_enemies(room, 2)
		"shop":
			room["shopkeep"] = {"x": cx, "y": cy - 34.0}
			room["shopItems"].append({"x": cx - 34.0, "y": cy, "item": GameState.roll_item("shop"), "price": 12, "bought": false})
			room["shopItems"].append({"x": cx + 34.0, "y": cy, "item": GameState.roll_item("shop"), "price": 18, "bought": false})
		"secret":
			room["chests"].append({
				"x": cx, "y": cy, "open": false, "locked": true,
				"item": GameState.roll_item("chest"), "room": room,
			})
		"boss":
			EnemySystem.spawn_boss(room)
		"combat":
			EnemySystem.spawn_room_enemies(room, 0)
			if Rng.chance(0.3):
				room["chests"].append({
					"x": Rng.rnd(48.0, DungeonGenerator.room_w(room) - 48.0),
					"y": Rng.rnd(48.0, DungeonGenerator.room_h(room) - 48.0),
					"open": false, "item": GameState.roll_item("chest"), "room": room,
				})
		"elite":
			var n := 2 if Rng.chance(0.35) else 1
			for i in range(n):
				var ee: Dictionary = EnemySystem.make_enemy(
					String(Rng.pick(Enemies.pool(GameState.floor))),
					cx + (float(i) - (float(n) - 1.0) * 0.5) * 44.0, cy)
				ee["crown"] = true
				ee["trait"] = EliteTraits.roll()
				EliteTraits.init_traits(ee)
				room["enemies"].append(ee)
	if bool(room.get("locked", false)) and type != "boss":
		AudioDirector.door()

func _reveal_secret_neighbors(room: Dictionary) -> void:
	var rooms: Dictionary = GameState.world["rooms"]
	for d in DungeonGenerator.DIRS.keys():
		var np: Vector2i = Vector2i(int(room["gx"]), int(room["gy"])) + DungeonGenerator.DIRS[d]
		var k := DungeonGenerator.key(np.x, np.y)
		if rooms.has(k):
			rooms[k]["hiddenFromMap"] = false

## 清房解锁：门闩退场动画与清房音效一起触发，避免「怪死完了门还红着」。
func _unlock_room(room: Dictionary) -> void:
	if not bool(room.get("locked", false)):
		return
	room["locked"] = false
	room["cleared"] = true
	room["unlockT"] = Config.DOOR_UNLOCK_T
	AudioDirector.clear()
	Effects.ring_wave(DungeonGenerator.room_w(room) * 0.5,
		DungeonGenerator.room_h(room) * 0.5, Color(0.55, 1.0, 0.72))
	EventBus.room_cleared.emit(room)

## 过门分两段：先走到黑场，再在黑场中点换房并揭示新房间。
func _begin_room_transition(next_room: Dictionary, dir: String) -> void:
	if not GameState.nextRoomEnter.is_empty():
		return
	GameState.nextRoomEnter = {
		"room": next_room,
		"dir": dir,
		"from_dir": DungeonGenerator.OPPOSITE[dir],
	}
	GameState.doorPhase = "out"
	GameState.doorDir = dir
	GameState.doorT = Config.DOOR_T
	AudioDirector.door()

func _advance_door_transition() -> void:
	if GameState.doorPhase != "out" or GameState.nextRoomEnter.is_empty():
		return
	if GameState.doorT > Config.DOOR_T * 0.5:
		return
	var pending: Dictionary = GameState.nextRoomEnter
	GameState.nextRoomEnter = {}
	_enter_room(pending["room"], String(pending["from_dir"]))
	GameState.doorPhase = "in"

func _check_room_transition() -> void:
	var p: Dictionary = GameState.player
	var room: Dictionary = GameState.room
	if room.is_empty() or not GameState.nextRoomEnter.is_empty() or GameState.doorT > 0.0 \
			or bool(p.get("dead", false)):
		return
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	var dir := ""
	if float(p["x"]) < Config.EDGE and Input.is_action_pressed("move_left"):
		dir = "w"
	elif float(p["x"]) > rw - Config.EDGE and Input.is_action_pressed("move_right"):
		dir = "e"
	elif float(p["y"]) < Config.EDGE and Input.is_action_pressed("move_up"):
		dir = "n"
	elif float(p["y"]) > rh - Config.EDGE and Input.is_action_pressed("move_down"):
		dir = "s"
	if dir.is_empty() or not bool(room["doors"].get(dir, false)):
		return
	var np: Vector2i = Vector2i(int(room["gx"]), int(room["gy"])) + DungeonGenerator.DIRS[dir]
	var k := DungeonGenerator.key(np.x, np.y)
	var rooms: Dictionary = GameState.world["rooms"]
	if not rooms.has(k):
		_push_back(p, dir)
		return
	var nb: Dictionary = rooms[k]
	if bool(room.get("locked", false)) or bool(nb.get("locked", false)):
		_push_back(p, dir)
		if GameState.doorDenyT <= 0.0:
			GameState.doorDenyT = 0.45
			AudioDirector.denied()
		return
	_begin_room_transition(nb, dir)

func _push_back(p: Dictionary, dir: String) -> void:
	var room: Dictionary = GameState.room
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	match dir:
		"w": p["x"] = Config.CLEAR
		"e": p["x"] = rw - Config.CLEAR
		"n": p["y"] = Config.CLEAR
		"s": p["y"] = rh - Config.CLEAR
