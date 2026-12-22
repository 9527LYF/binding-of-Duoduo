extends RefCounted
## 单局运行驱动：sim_runner 与 replay_runner 共用的初始配置、逐 tick 采样、检查点、事件与 trace。
## tick 语义：GameState.tick 为“已完成的逻辑 tick 数”；输入事件记录在 tick 开始时（0 起）。
## 检查点：每 60 tick + 终局 tick；initialDigest 为 tick=0 的初始快照摘要。

const Digest = preload("res://systems/digest.gd")
const TICK_DT := 1.0 / 60.0

var main: Node
var seed: int = 0
var character: String = "duoduo"
var cfg: Dictionary = {}

var events: Array = []
var checkpoints: Array = []
var inputs: Array = []
var initial_snapshot: Dictionary = {}
var initial_digest: String = ""
var last_snapshot: Dictionary = {}
var last_digest: String = ""
var last_snapshot_tick: int = 0

var record_inputs: bool = true
var trace_enabled: bool = false
var trace_path: String = ""
var trace_error: String = ""
var snapshots_dir: String = ""
var actions_path: String = ""
var presentation_churn: int = 0
var force_digest_ticks: Dictionary = {}

var _prev_pressed: Dictionary = {}
var _action_hash := HashingContext.new()
var _input_hash: String = ""
var _trace_file: FileAccess = null
var _actions_file: FileAccess = null
var _connected: bool = false
var _action_lines_for_hash: bool = false

func begin_script(p_main: Node, p_seed: int, p_character: String, p_cfg: Dictionary, options: Dictionary = {}) -> void:
	Controls.set_script_mode()
	_setup(p_main, p_seed, p_character, p_cfg, options)

func begin_replay(p_main: Node, p_seed: int, p_character: String, p_cfg: Dictionary, replay_events: Array, options: Dictionary = {}) -> void:
	Controls.set_replay_mode(replay_events)
	_setup(p_main, p_seed, p_character, p_cfg, options)

func _setup(p_main: Node, p_seed: int, p_character: String, p_cfg: Dictionary, options: Dictionary) -> void:
	main = p_main
	seed = p_seed
	character = p_character
	cfg = p_cfg.duplicate(true)
	record_inputs = bool(options.get("record", true))
	presentation_churn = int(options.get("presentation_churn", 0))
	snapshots_dir = str(options.get("snapshots_dir", ""))
	actions_path = str(options.get("actions_path", ""))
	trace_path = str(options.get("trace_path", ""))
	trace_enabled = bool(options.get("trace", false))
	force_digest_ticks = options.get("force_digest_ticks", {})
	checkpoints = []
	inputs = []
	events = []
	_connect_events()
	main.start_run_explicit(character, seed, cfg, bool(options.get("test_mode", false)))
	_connected = true
	_action_hash = HashingContext.new()
	_action_hash.start(HashingContext.HASH_SHA256)
	_action_hash.update("actions-v1\n".to_utf8_buffer())
	_prev_pressed = Controls.get_pressed(true)
	initial_snapshot = Digest.state_snapshot()
	initial_digest = Digest.digest_of_snapshot(initial_snapshot)
	last_snapshot = initial_snapshot
	last_digest = initial_digest
	last_snapshot_tick = 0
	if trace_enabled:
		if trace_path.is_empty():
			trace_path = "trace-digest.jsonl"
		_ensure_parent(trace_path)
		_trace_file = FileAccess.open(trace_path, FileAccess.WRITE)
		if _trace_file == null:
			trace_error = "无法写入 trace 文件: %s" % trace_path
			trace_enabled = false
		else:
			_trace_file.store_line(JSON.stringify({"tick": 0, "digest": initial_digest}))
	if not actions_path.is_empty():
		_ensure_parent(actions_path)
		_actions_file = FileAccess.open(actions_path, FileAccess.WRITE)
	if not snapshots_dir.is_empty():
		_write_snapshot(0, initial_snapshot)

func _ensure_parent(path: String) -> void:
	var base := path.get_base_dir()
	if not base.is_empty():
		DirAccess.make_dir_recursive_absolute(base)

func _write_snapshot(tick_n: int, snap: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(snapshots_dir)
	var path := "%s/%06d.json" % [snapshots_dir.trim_suffix("/"), tick_n]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(Digest.canonical_json(snap))
		f.close()

func _is_terminal() -> bool:
	return GameState.state == GameState.ST_WIN or GameState.state == GameState.ST_DEATH

func current_result() -> String:
	if GameState.state == GameState.ST_WIN:
		return "victory"
	if GameState.state == GameState.ST_DEATH:
		return "death"
	return "timeout"

## 执行一个逻辑 tick。SCRIPT 模式传入 Bot 动作；REPLAY 模式传 null（由 Controls 内部事件表驱动）。
func tick(actions: Variant = null) -> void:
	var tick_before := GameState.tick
	if Controls.mode == Controls.MODE_SCRIPT:
		if actions is Dictionary:
			Controls.set_script_state(actions)
		elif actions == null:
			Controls.set_script_state({})
	Controls.begin_tick(tick_before)
	var pressed := Controls.get_pressed(true)
	if record_inputs:
		for action in Controls.GAMEPLAY_ACTIONS:
			var a := str(action)
			var now := bool(pressed.get(a, false))
			var was := bool(_prev_pressed.get(a, false))
			if now != was:
				inputs.append({"tick": tick_before, "action": a, "pressed": now})
	_prev_pressed = pressed.duplicate()
	var line := Controls.action_trace_line(tick_before)
	_action_hash.update((line + "\n").to_utf8_buffer())
	if _actions_file != null:
		_actions_file.store_line(line)
	if presentation_churn > 0:
		# 验收用：故意多消耗表现流，玩法摘要必须保持不变。
		Rng.churn_presentation(presentation_churn)
	main.step(TICK_DT)
	var t_new := GameState.tick
	var terminal := _is_terminal()
	var take := trace_enabled or not snapshots_dir.is_empty() \
		or (t_new % 60 == 0) or terminal or force_digest_ticks.has(t_new)
	if take:
		var snap := Digest.state_snapshot()
		var dig := Digest.digest_of_snapshot(snap)
		last_snapshot = snap
		last_digest = dig
		last_snapshot_tick = t_new
		if trace_enabled and _trace_file != null:
			_trace_file.store_line(JSON.stringify({"tick": t_new, "digest": dig}))
		if not snapshots_dir.is_empty():
			_write_snapshot(t_new, snap)
		if (t_new % 60 == 0) or terminal:
			checkpoints.append({"tick": t_new, "digest": dig})

## 若当前 tick 尚未采样（例如非 60 倍数超时结束），补齐终局快照/摘要。
func capture_final() -> void:
	if last_snapshot_tick == GameState.tick and not last_digest.is_empty():
		return
	var snap := Digest.state_snapshot()
	last_snapshot = snap
	last_digest = Digest.digest_of_snapshot(snap)
	last_snapshot_tick = GameState.tick
	if not snapshots_dir.is_empty():
		_write_snapshot(GameState.tick, snap)

func finalize() -> void:
	if _trace_file != null:
		_trace_file.close()
		_trace_file = null
	if _actions_file != null:
		_actions_file.close()
		_actions_file = null
	if _input_hash.is_empty():
		_input_hash = _action_hash.finish().hex_encode()
	_disconnect_events()
	_connected = false

func input_trace_sha256() -> String:
	if _input_hash.is_empty():
		# 未 finalize 时允许读取（会结束哈希上下文，之后 finalize 复用缓存值）
		_input_hash = _action_hash.finish().hex_encode()
	return _input_hash

func make_replay(bot_name: String, max_ticks: int, annotations: Dictionary = {}) -> Dictionary:
	var notes: Dictionary = {
		"bot": bot_name,
		"maxTicks": max_ticks,
		"inputTraceSha256": input_trace_sha256(),
		"eventCount": events.size(),
	}
	for k in annotations.keys():
		notes[k] = annotations[k]
	return {
		"schemaVersion": "replay-v4",
		"gameVersion": Config.GAME_VERSION,
		"rulesetVersion": Config.RULESET_VERSION,
		"contentVersion": Config.CONTENT_VERSION,
		"godotVersion": _godot_version(),
		"digestVersion": Digest.DIGEST_VERSION,
		"snapshotVersion": Digest.SNAPSHOT_VERSION,
		"tickRate": Config.TICK_RATE,
		"seed": seed,
		"character": character,
		"contracts": (cfg.get("contracts", []) as Array).duplicate(),
		"challenge": str(cfg.get("challenge", "")),
		"modifiers": (cfg.get("modifiers", {}) as Dictionary).duplicate(true),
		"unlockSetHash": str(cfg.get("unlockSetHash", "fixture:none")),
		"dailyDate": str(cfg.get("dailyDate", "")),
		"settings": (cfg.get("settings", {}) as Dictionary).duplicate(true),
		"inputs": inputs.duplicate(true),
		"initialDigest": initial_digest,
		"checkpoints": checkpoints.duplicate(true),
		"final": {
			"tick": GameState.tick,
			"digest": last_digest,
			"result": current_result(),
			"floor": GameState.floor,
			"ending": GameState.ending if not GameState.ending.is_empty() else current_result(),
		},
		"annotations": notes,
	}

func _godot_version() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d.%s.%s.%s" % [
		int(v.get("major", 0)), int(v.get("minor", 0)), int(v.get("patch", 0)),
		str(v.get("status", "")), str(v.get("build", "")), str(v.get("hash", "")).substr(0, 9)]

func _rkey(room: Dictionary) -> String:
	if room.is_empty() or not room.has("gx") or not room.has("gy"):
		return ""
	return "%d,%d" % [int(room["gx"]), int(room["gy"])]

func _push_event(kind: String, data: Dictionary = {}) -> void:
	var ev: Dictionary = {"tick": GameState.tick, "type": kind}
	for k in data.keys():
		ev[k] = data[k]
	events.append(ev)

func _connect_events() -> void:
	if _connected:
		return
	EventBus.room_entered.connect(_on_room_entered)
	EventBus.room_cleared.connect(_on_room_cleared)
	EventBus.boss_killed.connect(_on_boss_killed)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.chest_opened.connect(_on_chest_opened)
	EventBus.shop_purchased.connect(_on_shop_purchased)
	EventBus.item_picked.connect(_on_item_picked)
	EventBus.floor_enter.connect(_on_floor_enter)
	EventBus.run_win.connect(_on_run_win)
	EventBus.run_death.connect(_on_run_death)

func _disconnect_events() -> void:
	if EventBus.room_entered.is_connected(_on_room_entered):
		EventBus.room_entered.disconnect(_on_room_entered)
	if EventBus.room_cleared.is_connected(_on_room_cleared):
		EventBus.room_cleared.disconnect(_on_room_cleared)
	if EventBus.boss_killed.is_connected(_on_boss_killed):
		EventBus.boss_killed.disconnect(_on_boss_killed)
	if EventBus.boss_phase_changed.is_connected(_on_boss_phase_changed):
		EventBus.boss_phase_changed.disconnect(_on_boss_phase_changed)
	if EventBus.chest_opened.is_connected(_on_chest_opened):
		EventBus.chest_opened.disconnect(_on_chest_opened)
	if EventBus.shop_purchased.is_connected(_on_shop_purchased):
		EventBus.shop_purchased.disconnect(_on_shop_purchased)
	if EventBus.item_picked.is_connected(_on_item_picked):
		EventBus.item_picked.disconnect(_on_item_picked)
	if EventBus.floor_enter.is_connected(_on_floor_enter):
		EventBus.floor_enter.disconnect(_on_floor_enter)
	if EventBus.run_win.is_connected(_on_run_win):
		EventBus.run_win.disconnect(_on_run_win)
	if EventBus.run_death.is_connected(_on_run_death):
		EventBus.run_death.disconnect(_on_run_death)

func _on_room_entered(room) -> void:
	if room is Dictionary:
		_push_event("room_entered", {"room": _rkey(room), "roomType": str(room.get("type", ""))})

func _on_room_cleared(room) -> void:
	if room is Dictionary:
		_push_event("room_cleared", {"room": _rkey(room), "roomType": str(room.get("type", ""))})

func _on_boss_killed(e) -> void:
	if e is Dictionary:
		_push_event("boss_killed", {"id": int(e.get("id", 0)), "name": str(e.get("name", ""))})

func _on_boss_phase_changed(e) -> void:
	if e is Dictionary:
		_push_event("boss_phase_changed", {"id": int(e.get("id", 0)), "name": str(e.get("name", ""))})

func _on_chest_opened(c) -> void:
	if c is Dictionary:
		_push_event("chest_opened", {"id": int(c.get("id", 0)), "locked": bool(c.get("locked", false))})

func _on_shop_purchased(it) -> void:
	if it is Dictionary:
		_push_event("shop_purchased", {
			"id": int(it.get("id", 0)),
			"item": str((it.get("item", {}) as Dictionary).get("id", "")),
			"price": int(it.get("price", 0)),
		})

func _on_item_picked(id) -> void:
	_push_event("item_picked", {"item": str(id)})

func _on_floor_enter(floor_n) -> void:
	_push_event("floor_enter", {"floor": int(floor_n)})

func _on_run_win() -> void:
	_push_event("run_win", {"result": "victory"})

func _on_run_death() -> void:
	_push_event("run_death", {"result": "death"})
