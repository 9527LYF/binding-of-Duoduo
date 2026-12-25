extends Node
## 输入抽象层（P1-3）：每 tick 采样一份动作状态，玩法代码只通过 Controls 读取。
## 三种来源：
## - LIVE：真实键鼠（由 main.gd 每渲染帧调用 capture_live_frame 采样一次，固定 tick 消费边沿）；
## - SCRIPT：测试 / Bot 注入（set_script_state 后由 begin_tick 应用并计算边沿）；
## - REPLAY：回放事件（load_replay_events 后按 tick 重放按下/松开变化）。
## 本文件是全仓唯一允许调用 Input.is_action_* 的位置（静态守卫约束）。

const MODE_LIVE := "LIVE"
const MODE_SCRIPT := "SCRIPT"
const MODE_REPLAY := "REPLAY"
const MODES := [MODE_LIVE, MODE_SCRIPT, MODE_REPLAY]

const GAMEPLAY_ACTIONS := [
	"move_left", "move_right", "move_up", "move_down",
	"aim_left", "aim_right", "aim_up", "aim_down",
	"rage", "use_active", "place_bomb", "interact",
]
const ALL_ACTIONS := [
	"move_left", "move_right", "move_up", "move_down",
	"aim_left", "aim_right", "aim_up", "aim_down",
	"rage", "use_active", "place_bomb", "interact",
	"pause", "confirm", "back_to_title", "copy_seed",
	"test", "mute", "music", "select_left", "select_right",
	"meta_contract", "meta_challenge", "meta_daily", "meta_archive", "meta_seed",
	"pause_page", "meta_settings", "meta_deep",
]

var mode: String = MODE_LIVE
var _tick: int = 0
var _pressed: Dictionary = {}
var _just_pressed: Dictionary = {}
var _just_released: Dictionary = {}
var _prev: Dictionary = {}
var _live_pressed_now: Dictionary = {}
var _live_edge_pressed: Dictionary = {}
var _live_edge_released: Dictionary = {}
var _event_press_pending: Dictionary = {}
var _event_release_pending: Dictionary = {}
var _latched_tap: Dictionary = {}
var _latched_release_due: Dictionary = {}
var _script_state: Dictionary = {}
var _replay_by_tick: Dictionary = {}
var text_mode: bool = false
var text_buffer: String = ""
var _mouse_left: bool = false
var _mouse_seen_ms: int = -999999
var _mouse_click_pending: int = 0
var _mouse_wheel_pending: int = 0
var _live_click_pending: int = 0
var _live_wheel_frame: int = 0
var _click_this_tick: bool = false
var _wheel_this_tick: int = 0

func _ready() -> void:
	for action in ALL_ACTIONS:
		if not InputMap.has_action(String(action)):
			push_error("Controls: project.godot 缺少输入动作 '%s'" % action)
	_install_joypad_defaults()
	set_live_mode()

## 手柄默认映射：运行时注入 InputMap（不影响 project.godot 静态动作与 SCRIPT/REPLAY 确定性）。
func _install_joypad_defaults() -> void:
	var axis_bindings := {
		"move_left": [[0, -1.0]], "move_right": [[0, 1.0]],
		"move_up": [[1, -1.0]], "move_down": [[1, 1.0]],
		"aim_left": [[2, -1.0]], "aim_right": [[2, 1.0]],
		"aim_up": [[3, -1.0]], "aim_down": [[3, 1.0]],
		"select_left": [[0, -1.0]], "select_right": [[0, 1.0]],
	}
	var button_bindings := {
		"confirm": [0], "place_bomb": [1], "use_active": [2], "interact": [3],
		"pause": [6], "back_to_title": [4], "rage": [10],
		"move_up": [11], "move_down": [12], "move_left": [13], "move_right": [14],
		"select_left": [13], "select_right": [14],
	}
	for action in ALL_ACTIONS:
		var a := String(action)
		if not InputMap.has_action(a):
			continue
		var has_joy := false
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadMotion or ev is InputEventJoypadButton:
				has_joy = true
				break
		if has_joy:
			continue
		for pair in (axis_bindings.get(a, []) as Array):
			var jm := InputEventJoypadMotion.new()
			jm.axis = int(pair[0])
			jm.axis_value = float(pair[1])
			InputMap.action_add_event(a, jm)
		for bi in (button_bindings.get(a, []) as Array):
			var jb := InputEventJoypadButton.new()
			jb.button_index = int(bi)
			InputMap.action_add_event(a, jb)

## LIVE 专用：鼠标瞄准/左键射击（SCRIPT/REPLAY 恒为 false，不影响回放确定性）。
func live_mouse_aim() -> bool:
	if mode != MODE_LIVE:
		return false
	if _mouse_left:
		return true
	return Time.get_ticks_msec() - _mouse_seen_ms <= 1500

func live_mouse_shooting() -> bool:
	return mode == MODE_LIVE and _mouse_left

## 界面鼠标：位置使用 960×540 逻辑坐标；点击/滚轮只在 LIVE 生效且边沿只消费一次。
func live_mouse_pos() -> Vector2:
	if mode != MODE_LIVE or not is_inside_tree():
		return Vector2(-1.0, -1.0)
	return get_viewport().get_mouse_position()

func live_mouse_clicked() -> bool:
	return mode == MODE_LIVE and _click_this_tick

func live_mouse_wheel() -> int:
	if mode != MODE_LIVE:
		return 0
	return _wheel_this_tick

func live_mouse_angle(p: Dictionary) -> float:
	if mode != MODE_LIVE or not is_inside_tree():
		return float(p.get("aimAngle", -PI * 0.5))
	var mp: Vector2 = get_viewport().get_mouse_position()
	var wx: float = float(GameState.cam_x) + mp.x / float(Config.SCALE)
	var wy: float = float(GameState.cam_y) + (mp.y - float(Config.HUD_H)) / float(Config.SCALE)
	return atan2(wy - float(p.get("y", 0.0)), wx - float(p.get("x", 0.0)))

func _blank() -> Dictionary:
	var d: Dictionary = {}
	for action in ALL_ACTIONS:
		d[String(action)] = false
	return d

func _reset_state() -> void:
	_tick = 0
	_pressed = _blank()
	_just_pressed = {}
	_just_released = {}
	_prev = _blank()
	_live_pressed_now = _blank()
	_live_edge_pressed = {}
	_live_edge_released = {}
	_event_press_pending = {}
	_event_release_pending = {}
	_latched_tap = {}
	_latched_release_due = {}
	_script_state = _blank()
	_replay_by_tick = {}
	_mouse_left = false
	_mouse_seen_ms = -999999
	_mouse_click_pending = 0
	_mouse_wheel_pending = 0
	_live_click_pending = 0
	_live_wheel_frame = 0
	_click_this_tick = false
	_wheel_this_tick = 0

func set_live_mode() -> void:
	mode = MODE_LIVE
	_reset_state()

func start_text_input(initial: String = "") -> void:
	text_mode = true
	text_buffer = initial

func stop_text_input() -> void:
	text_mode = false
	text_buffer = ""

func set_script_mode() -> void:
	mode = MODE_SCRIPT
	_reset_state()

func set_replay_mode(events: Array = []) -> void:
	mode = MODE_REPLAY
	_reset_state()
	load_replay_events(events)

## 回放事件顺序：{tick:int, action:String, pressed:bool}，按 tick 分组后依文件顺序应用。
func load_replay_events(events: Array) -> void:
	_reset_state()
	var prev_tick := -1
	for ev in events:
		if not (ev is Dictionary):
			push_error("Controls: 回放事件不是对象")
			continue
		var action := String(ev.get("action", ""))
		if not ALL_ACTIONS.has(action):
			push_error("Controls: 回放事件包含未知动作 '%s'" % action)
			continue
		var t := int(ev.get("tick", -1))
		if t < 0 or t < prev_tick:
			push_error("Controls: 回放事件 tick 非法或未按升序排列")
			continue
		prev_tick = t
		if not _replay_by_tick.has(t):
			_replay_by_tick[t] = []
		(_replay_by_tick[t] as Array).append({"action": action, "pressed": bool(ev.get("pressed", false))})

## LIVE 模式事件缓冲：浏览器/窗口可能把按下与抬起投递在同一渲染帧之间，
## 仅靠逐帧轮询会漏掉极短点击；这里把动作按下/抬起事件暂存，由下一次 capture_live_frame 合并。
func _input(event: InputEvent) -> void:
	if mode != MODE_LIVE or event == null:
		return
	if event is InputEventMouseMotion:
		_mouse_seen_ms = Time.get_ticks_msec()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_left = event.pressed
			if event.pressed:
				_mouse_seen_ms = Time.get_ticks_msec()
				_mouse_click_pending += 1
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_mouse_wheel_pending -= 1
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_mouse_wheel_pending += 1
	if text_mode and event is InputEventKey and event.pressed and not event.echo:
		var kc: int = int(event.keycode)
		if kc == KEY_BACKSPACE:
			text_buffer = text_buffer.left(maxi(0, text_buffer.length() - 1))
		elif kc != KEY_ENTER and kc != KEY_KP_ENTER and kc != KEY_ESCAPE:
			var ch := String.chr(int(event.unicode)).to_upper()
			if ch.length() == 1 and "0123456789ABCDEFGHJKMNPQRSTVWXYZ-".contains(ch) \
					and text_buffer.length() < 12:
				text_buffer += ch
	for action in ALL_ACTIONS:
		var a := String(action)
		if event.is_action_pressed(a, false):
			_event_press_pending[a] = true
		elif event.is_action_released(a, false):
			_event_release_pending[a] = true

## 每渲染帧调用一次：读取真实输入；边沿在下一个固定 tick 被消费一次。
func capture_live_frame() -> void:
	if mode != MODE_LIVE:
		return
	var now: Dictionary = {}
	for action in ALL_ACTIONS:
		var a := String(action)
		var physical := Input.is_action_pressed(a)
		var down := physical
		if _event_press_pending.has(a):
			_live_edge_pressed[a] = true
			if not physical:
				# 极短点击：锁存到至少一个固定 tick 消费了按下边沿后再释放
				_latched_tap[a] = true
		if _latched_tap.has(a):
			down = true
		if _latched_release_due.has(a):
			if not physical and not _live_edge_pressed.has(a):
				down = false
				_live_edge_released[a] = true
				_latched_release_due.erase(a)
				_latched_tap.erase(a)
		if _event_release_pending.has(a):
			if _latched_tap.has(a) and not physical:
				_latched_release_due[a] = true
			else:
				down = false
				_live_edge_released[a] = true
		if not physical and not _latched_tap.has(a) and not _event_press_pending.has(a):
			down = false
		now[a] = down
	_event_press_pending.clear()
	_event_release_pending.clear()
	_live_click_pending += _mouse_click_pending
	_mouse_click_pending = 0
	_live_wheel_frame += _mouse_wheel_pending
	_mouse_wheel_pending = 0
	_live_pressed_now = now

## 脚本/Bot 注入：下一次 begin_tick 生效；未提到的动作视为松开。
func set_script_state(state: Dictionary) -> void:
	if mode != MODE_SCRIPT:
		return
	var next := _blank()
	for k in state.keys():
		var action := String(k)
		if not ALL_ACTIONS.has(action):
			push_error("Controls: 脚本输入包含未知动作 '%s'" % action)
			continue
		next[action] = bool(state[k])
	_script_state = next

func clear_script_state() -> void:
	if mode == MODE_SCRIPT:
		_script_state = _blank()

func begin_tick(tick_index: int) -> void:
	_tick = tick_index
	_prev = _pressed.duplicate()
	_just_pressed = {}
	_just_released = {}
	match mode:
		MODE_LIVE:
			_pressed = _live_pressed_now.duplicate()
			for a in _live_edge_pressed.keys():
				if bool(_pressed.get(a, false)):
					_just_pressed[a] = true
			for a in _live_edge_released.keys():
				if not bool(_pressed.get(a, false)):
					_just_released[a] = true
			_live_edge_pressed = {}
			_live_edge_released = {}
			_click_this_tick = _live_click_pending > 0
			if _live_click_pending > 0:
				_live_click_pending -= 1
			_wheel_this_tick = _live_wheel_frame
			_live_wheel_frame = 0
		MODE_SCRIPT:
			_pressed = _script_state.duplicate()
			_derive_edges()
			_click_this_tick = false
			_wheel_this_tick = 0
		MODE_REPLAY:
			var evs: Array = _replay_by_tick.get(tick_index, [])
			for ev in evs:
				_pressed[String(ev["action"])] = bool(ev["pressed"])
			_derive_edges()
			_click_this_tick = false
			_wheel_this_tick = 0

func _derive_edges() -> void:
	for action in ALL_ACTIONS:
		var a := String(action)
		var was := bool(_prev.get(a, false))
		var now := bool(_pressed.get(a, false))
		if now and not was:
			_just_pressed[a] = true
		elif was and not now:
			_just_released[a] = true

func is_action_pressed(action: String) -> bool:
	if not _pressed.has(action):
		push_error("Controls: 未知动作 '%s'" % action)
		return false
	return bool(_pressed[action])

func is_action_just_pressed(action: String) -> bool:
	if not _pressed.has(action):
		push_error("Controls: 未知动作 '%s'" % action)
		return false
	return _just_pressed.has(action)

func is_action_just_released(action: String) -> bool:
	if not _pressed.has(action):
		push_error("Controls: 未知动作 '%s'" % action)
		return false
	return _just_released.has(action)

func get_tick_index() -> int:
	return _tick

func get_pressed(only_gameplay: bool = true) -> Dictionary:
	var keys: Array = GAMEPLAY_ACTIONS if only_gameplay else ALL_ACTIONS
	var out: Dictionary = {}
	for action in keys:
		var a := String(action)
		out[a] = bool(_pressed.get(a, false))
	return out

func get_just_pressed(only_gameplay: bool = true) -> Dictionary:
	var keys: Array = GAMEPLAY_ACTIONS if only_gameplay else ALL_ACTIONS
	var out: Dictionary = {}
	for action in keys:
		var a := String(action)
		if _just_pressed.has(a):
			out[a] = true
	return out

## 用于“逐 tick 动作快照”校验的规范化一行文本。
func action_trace_line(tick_index: int) -> String:
	var parts: Array = []
	for action in GAMEPLAY_ACTIONS:
		parts.append("%s=%d" % [action, 1 if bool(_pressed.get(String(action), false)) else 0])
	return "%d|%s" % [tick_index, ",".join(parts)]
