extends Node2D
## 主控制器：固定 60Hz 逻辑 tick 累积器、Controls 输入采样与七态状态机。
## LIVE 模式：_process(delta) 只负责累积真实时间并按 1/60s 步进；渲染帧率不改变 tick 序列。
## CLI/回放模式：由 CliRunner 关闭 _process 并逐 tick 手动调用 step()。

const CliRunner = preload("res://cli/cli_runner.gd")
const Digest = preload("res://systems/digest.gd")

const TICK_RATE := 60
const TICK_DT := 1.0 / 60.0
const MAX_TICKS_PER_FRAME := 8
const MAX_FRAME_DELTA := 0.25

var world_view: Node2D = null
var hud_view: Node2D = null

var _world_serial := -1
var _audio_unlocked := false
var _manual_mode := false
var _accum := 0.0
var _live_step_index := 0
var _started_new_run_this_step := false
var _meta_recorded_run := false
var _last_settings_mouse := Vector2(-999.0, -999.0)

func _ready() -> void:
	GameState.state = GameState.ST_TITLE
	var args := OS.get_cmdline_user_args()
	if CliRunner.is_cli_invocation(args):
		_manual_mode = true
		set_process(false)
		call_deferred("_run_cli_entry")
		return
	# 无头 CLI 使用独立的轻量场景 res://cli/cli_main.tscn（无 WorldView/HUD 子节点），跳过绘制层初始化。
	if not _manual_mode:
		world_view = get_node_or_null("WorldView")
		hud_view = get_node_or_null("HUD/HUDView")
		Controls.set_live_mode()
		SettingsStore.reload_settings()
		SettingsStore.apply_current()
		GameState.unlocked_characters = MetaStore.unlocked_characters(
			MetaStore.evaluate_unlocks(MetaStore.load_profile()))

func _run_cli_entry() -> void:
	var code: int = CliRunner.run(self, OS.get_cmdline_user_args())
	get_tree().quit(code)

## 固定 60Hz 累积器：每渲染帧只采样一次真实输入，按固定步长消费。
func _process(delta: float) -> void:
	if _manual_mode:
		return
	Controls.capture_live_frame()
	_accum += clampf(delta, 0.0, MAX_FRAME_DELTA)
	var steps := 0
	while _accum >= TICK_DT and steps < MAX_TICKS_PER_FRAME:
		_accum -= TICK_DT
		steps += 1
		_live_step_index += 1
		Controls.begin_tick(_live_step_index)
		step(TICK_DT)
	if steps >= MAX_TICKS_PER_FRAME:
		_accum = 0.0

func _is_active_state(s: String) -> bool:
	return s == GameState.ST_FLOOR or s == GameState.ST_PLAY \
		or s == GameState.ST_DEATH or s == GameState.ST_WIN

## 单个固定逻辑 tick：输入已在 tick 边界采样完成（Controls.begin_tick）。
func step(dt: float) -> void:
	_started_new_run_this_step = false
	_unlock_audio_on_first_key()
	_handle_global_input()
	var active_before := _is_active_state(GameState.state)
	if GameState.hitstop > 0.0:
		GameState.hitstop = maxf(0.0, GameState.hitstop - dt)
		GameState.tick_timers(dt)
		_finish_tick(active_before)
		return
	match GameState.state:
		GameState.ST_TITLE:
			_update_title(dt)
		GameState.ST_SELECT:
			_update_select(dt)
		GameState.ST_FLOOR:
			GameState.floorT += dt
			if GameState.floorT >= 0.75:
				GameState.set_state(GameState.ST_PLAY)
		GameState.ST_PLAY:
			_update_world(dt)
		GameState.ST_PAUSE:
			_update_pause()
		GameState.ST_DEATH:
			Effects.update(dt)
			if Controls.is_action_just_pressed("confirm") or Controls.is_action_just_pressed("rage"):
				_start_run(false)
		GameState.ST_WIN:
			if Controls.is_action_just_pressed("confirm") or Controls.is_action_just_pressed("rage"):
				_start_run(false)
	GameState.tick_timers(dt)
	_finish_tick(active_before)

func _finish_tick(active_before: bool) -> void:
	# 暂停/标题期间逻辑 tick 不前进；本 tick 若在 DEATH/WIN 重开则从新局 tick=0 重新计数。
	if active_before and not _started_new_run_this_step and _is_active_state(GameState.state):
		GameState.tick += 1
		var tick_limit := Modifiers.int_param("tickLimit", 0)
		if tick_limit > 0 and GameState.tick >= tick_limit \
				and (GameState.state == GameState.ST_PLAY or GameState.state == GameState.ST_FLOOR):
			GameState.player["dead"] = true
			GameState.player["dieT"] = 0.0
			GameState.set_state(GameState.ST_DEATH)
			GameState.add_toast("限时逃亡", "时限已到")
	if Controls.mode == Controls.MODE_LIVE and not _meta_recorded_run \
			and (GameState.state == GameState.ST_WIN or GameState.state == GameState.ST_DEATH):
		_record_meta_run()
	_sync_world()
	if not _manual_mode:
		if world_view != null:
			world_view.queue_redraw()
		if hud_view != null:
			hud_view.queue_redraw()

func _unlock_audio_on_first_key() -> void:
	if _audio_unlocked or _manual_mode or Controls.mode != Controls.MODE_LIVE:
		return
	for action in ["confirm", "move_left", "move_right", "move_up", "move_down",
			"aim_left", "aim_right", "aim_up", "aim_down", "rage", "pause", "test"]:
		if Controls.is_action_just_pressed(action):
			_audio_unlocked = true
			AudioDirector.on_first_key()
			return
	if Controls.live_mouse_clicked():
		_audio_unlocked = true
		AudioDirector.on_first_key()

func _handle_global_input() -> void:
	# SCRIPT / REPLAY 强制忽略真实键盘上的菜单与调试开关，避免误触污染。
	if Controls.mode != Controls.MODE_LIVE:
		return
	if Controls.is_action_just_pressed("mute"):
		AudioDirector.toggle_mute()
	if Controls.is_action_just_pressed("music"):
		AudioDirector.toggle_music()
	var s := GameState.state
	if Controls.is_action_just_pressed("copy_seed"):
		if s == GameState.ST_PAUSE or s == GameState.ST_DEATH or s == GameState.ST_WIN:
			DisplayServer.clipboard_set(str(GameState.seed))
			print("[seed] copied: %d" % GameState.seed)
	if Controls.is_action_just_pressed("back_to_title"):
		if s == GameState.ST_SELECT:
			GameState.set_state(GameState.ST_TITLE)
			return
		elif s == GameState.ST_PAUSE or s == GameState.ST_DEATH or s == GameState.ST_WIN:
			GameState.set_state(GameState.ST_TITLE)
			AudioDirector.stop_music()
			GameState.itemToast = {}
			GameState.pausePage = 0
			GameState.pauseItemPage = 0
			GameState.settingsOpen = false
			return
		elif s == GameState.ST_PLAY or s == GameState.ST_FLOOR:
			GameState.set_state(GameState.ST_PAUSE)
			GameState.pausePage = 0
			GameState.pauseItemPage = 0
			AudioDirector.ui_confirm()
			return
	if Controls.is_action_just_pressed("test") and SettingsStore.test_mode_enabled():
		if s == GameState.ST_TITLE or s == GameState.ST_DEATH or s == GameState.ST_WIN:
			_start_run(true)
		elif s == GameState.ST_PLAY or s == GameState.ST_FLOOR or s == GameState.ST_PAUSE:
			ItemEffects.max_out_player(GameState.player)

const SETTINGS_ROWS := ["master", "music", "sfx", "quality", "shake", "fullscreen", "testmode", "back"]
const SETTINGS_LABELS := ["主音量", "音乐音量", "音效音量", "画质", "屏幕震动", "全屏（仅桌面）", "测试模式（X）", "返回"]

func _open_settings() -> void:
	GameState.settingsOpen = true
	GameState.settingsCursor = 0
	AudioDirector.ui_confirm()

func _close_settings() -> void:
	GameState.settingsOpen = false
	AudioDirector.ui_confirm()

func _settings_adjust(key: String, dir: int) -> void:
	var cur: Dictionary = SettingsStore.current()
	if key == "quality":
		SettingsStore.cycle_quality(-1 if dir < 0 else 1)
		AudioDirector.ui_move()
	elif key == "shake" or key == "fullscreen" or key == "testmode":
		if dir != 0:
			SettingsStore.set_value(key, not bool(cur.get(key, false)))
			AudioDirector.ui_move()
	elif key == "master" or key == "music" or key == "sfx":
		SettingsStore.adjust_volume(key, 0.1 * float(dir))
		AudioDirector.ui_move()

func _update_settings_input() -> void:
	var rows := SETTINGS_ROWS.size()
	var mp := Controls.live_mouse_pos()
	var hover_row := UiLayout.settings_row_at(mp)
	if mp != _last_settings_mouse:
		_last_settings_mouse = mp
		if hover_row >= 0:
			GameState.settingsCursor = hover_row
	if Controls.is_action_just_pressed("move_up"):
		GameState.settingsCursor = int(posmod(GameState.settingsCursor - 1, rows))
		AudioDirector.ui_move()
	elif Controls.is_action_just_pressed("move_down"):
		GameState.settingsCursor = int(posmod(GameState.settingsCursor + 1, rows))
		AudioDirector.ui_move()
	var key := String(SETTINGS_ROWS[clampi(GameState.settingsCursor, 0, rows - 1)])
	var mouse_handled := false
	if Controls.live_mouse_clicked() and hover_row >= 0:
		mouse_handled = true
		if key == "back":
			_close_settings()
			return
		if key == "quality":
			SettingsStore.cycle_quality(1)
			AudioDirector.ui_move()
		elif key == "master" or key == "music" or key == "sfx":
			var bar := UiLayout.settings_bar_rect(hover_row)
			if bar.has_point(mp):
				var v := clampf((mp.x - bar.position.x) / bar.size.x, 0.0, 1.0)
				SettingsStore.set_value(key, snappedf(v, 0.05))
			else:
				SettingsStore.adjust_volume(key, 0.1)
			AudioDirector.ui_move()
		else:
			var cur_m: Dictionary = SettingsStore.current()
			SettingsStore.set_value(key, not bool(cur_m.get(key, false)))
			AudioDirector.ui_confirm()
	if not mouse_handled:
		if Controls.is_action_just_pressed("move_left"):
			_settings_adjust(key, -1)
		elif Controls.is_action_just_pressed("move_right"):
			_settings_adjust(key, 1)
		if Controls.is_action_just_pressed("confirm"):
			if key == "back":
				_close_settings()
				return
			var cur2: Dictionary = SettingsStore.current()
			if key == "quality":
				SettingsStore.cycle_quality(1)
			elif key == "shake" or key == "fullscreen" or key == "testmode":
				SettingsStore.set_value(key, not bool(cur2.get(key, false)))
			else:
				SettingsStore.adjust_volume(key, 0.1)
			AudioDirector.ui_confirm()
	if Controls.is_action_just_pressed("pause") or Controls.is_action_just_pressed("back_to_title") \
			or Controls.is_action_just_pressed("meta_settings"):
		_close_settings()

func _update_pause() -> void:
	if GameState.settingsOpen:
		_update_settings_input()
		return
	if Controls.is_action_just_pressed("pause"):
		GameState.set_state(GameState.ST_PLAY)
		AudioDirector.ui_confirm()
		return
	if Controls.is_action_just_pressed("meta_settings"):
		_open_settings()
		return
	if Controls.is_action_just_pressed("pause_page"):
		GameState.pausePage = int(posmod(GameState.pausePage + 1, UiLayout.PAUSE_PAGES))
		GameState.pauseItemPage = 0
		AudioDirector.ui_move()
		return
	if GameState.pausePage == 1:
		var max_page := maxi(0, int(ceil(float(_owned_item_defs().size()) / float(UiLayout.PAUSE_ITEMS_PER_PAGE))) - 1)
		if Controls.is_action_just_pressed("select_left") or Controls.is_action_just_pressed("move_left"):
			GameState.pauseItemPage = int(posmod(GameState.pauseItemPage - 1, max_page + 1))
			AudioDirector.ui_move()
		elif Controls.is_action_just_pressed("select_right") or Controls.is_action_just_pressed("move_right"):
			GameState.pauseItemPage = int(posmod(GameState.pauseItemPage + 1, max_page + 1))
			AudioDirector.ui_move()

## 当前持有的全部道具定义（池道具 + 初始被动 + 主动）。
func _owned_item_defs() -> Array:
	var out: Array = []
	var p: Dictionary = GameState.player
	if p.is_empty():
		return out
	var owned: Dictionary = p.get("owned", {})
	var seen: Dictionary = {}
	for id in owned.keys():
		var sid := String(id)
		if bool(owned[id]) and not seen.has(sid):
			seen[sid] = true
			var d := _item_def_for(sid)
			if not d.is_empty():
				out.append(d)
	var act: Dictionary = p.get("active", {})
	if not act.is_empty():
		var ad: Dictionary = act.get("def", {})
		var aid := String(ad.get("id", ""))
		if not aid.is_empty() and not seen.has(aid):
			seen[aid] = true
			out.append(ad)
	return out

func _item_def_for(id: String) -> Dictionary:
	if Items.has_id(id):
		return Items.by_id(id)
	for c in Characters.DEFS:
		var sp: Variant = (c as Dictionary).get("startPassive", null)
		if sp is Dictionary and String((sp as Dictionary).get("id", "")) == id:
			var d: Dictionary = (sp as Dictionary).duplicate(true)
			d["kind"] = "passive"
			return d
	return {}

func _start_run(test_mode: bool = false, run_seed: int = -1, cfg: Dictionary = {}) -> void:
	var use_cfg: Dictionary = cfg.duplicate(true)
	var char_id := String(Characters.by_index(GameState.selChar)["id"])
	var use_seed := run_seed
	if use_cfg.is_empty():
		if not test_mode:
			if not GameState.titleDaily.is_empty():
				var dc: Dictionary = Daily.config_for(GameState.titleDaily)
				use_seed = int(dc["seed"])
				char_id = str(dc["character"])
				use_cfg["dailyDate"] = GameState.titleDaily
				use_cfg["unlockSetHash"] = str(dc["unlockSetHash"])
			elif not GameState.titleChallenge.is_empty():
				var cd: Dictionary = Challenges.def(GameState.titleChallenge)
				if use_seed < 0:
					use_seed = int(cd.get("seed", 20261222))
				char_id = str(cd.get("character", char_id))
				use_cfg["challenge"] = GameState.titleChallenge
			else:
				if use_seed < 0 and GameState.titleSeedOverride >= 0:
					use_seed = int(GameState.titleSeedOverride)
				if not GameState.titleContracts.is_empty():
					use_cfg["contracts"] = GameState.titleContracts.duplicate()
		var prof := MetaStore.load_profile()
		prof = MetaStore.evaluate_unlocks(prof)
		if not String(use_cfg.get("dailyDate", "")).is_empty():
			# 每日固定全 36 件池：不受本地解锁进度影响，与 CLI 每日一致。
			use_cfg["unlockedItems"] = Items.all_ids()
		else:
			use_cfg["unlockedItems"] = MetaStore.unlocked_items(prof)
		use_cfg["unlockedCharacters"] = MetaStore.unlocked_characters(prof)
	if not test_mode and String(use_cfg.get("challenge", "")).is_empty():
		if GameState.titleDeep and String(use_cfg.get("dailyDate", "")).is_empty():
			use_cfg["deep"] = true
	start_run_explicit(char_id, use_seed, use_cfg, test_mode)

## 显式开局入口（LIVE 默认种子 / 仿真 / 回放 / 重开都走这里）。
func start_run_explicit(character_id: String, run_seed: int, cfg: Dictionary = {},
		test_mode: bool = false) -> void:
	var c: Dictionary = Characters.by_id(character_id)
	GameState.new_run(String(c["id"]), run_seed, cfg)
	# 仅 QA 预览构建（custom_features=qa）：?qaFloor=1..6 直接跳到指定楼层起始房，用于三章场景/光影截图核对；正式构建不包含。
	if OS.has_feature("qa") and OS.has_feature("web"):
		var qf: Variant = JavaScriptBridge.eval("parseInt((new URLSearchParams(location.search)).get('qaFloor') || '0', 10) || 0", true)
		var qfn := int(qf) if qf != null else 0
		if qfn >= 1 and qfn <= Config.MAX_FLOOR:
			GameState.floor = qfn
			GameState.start_floor()
	if test_mode:
		GameState.run_config["testMode"] = true
	Controls.stop_text_input()
	_meta_recorded_run = false
	GameState.set_state(GameState.ST_FLOOR)
	_started_new_run_this_step = true
	AudioDirector.set_zone(Floors.theme_for(GameState.floor), false)
	if Controls.mode == Controls.MODE_LIVE and not _manual_mode and not SettingsStore.tutorial_seen() and not test_mode:
		GameState.tutorialT = 14.0
	if test_mode:
		ItemEffects.max_out_player(GameState.player)
		GameState.floorT = 0.75       # 跳过楼层横幅
	BuildResolver.dispatch(GameState.player, "on_run_start", {})
	_sync_world()
	AudioDirector.start_music()

func _record_meta_run() -> void:
	_meta_recorded_run = true
	# 测试模式（标题 X 开局或局内 X 满道具）只用于调试：不写档案/历史/解锁/结局。
	if bool(GameState.player.get("testMode", false)) or bool(GameState.run_config.get("testMode", false)):
		return
	var p: Dictionary = GameState.player
	var items: Array = []
	for id in (p.get("owned", {}) as Dictionary).keys():
		if Items.has_id(String(id)):
			items.append(String(id))
	var rooms: Array = []
	for rk in (GameState.world.get("rooms", {}) as Dictionary).keys():
		var r: Dictionary = GameState.world["rooms"][rk]
		if bool(r.get("visited", false)):
			rooms.append(String(r.get("type", "")))
	var enemies: Array = []
	for ename in GameState.seenEnemies.keys():
		enemies.append(String(ename))
	var rc: Dictionary = GameState.run_config
	var mode := "normal"
	if not str(rc.get("dailyDate", "")).is_empty():
		mode = "daily"
	elif not str(rc.get("challenge", "")).is_empty():
		mode = "challenge"
	elif not (rc.get("contracts", []) as Array).is_empty():
		mode = "contract"
	var result := "victory" if GameState.state == GameState.ST_WIN else "death"
	var entry: Dictionary = {
		"mode": mode, "date": str(rc.get("dailyDate", "")),
		"seedCode": SeedCodec.encode(GameState.seed), "seed": GameState.seed,
		"character": String(p.get("id", "")),
		"contracts": (rc.get("contracts", []) as Array).duplicate(),
		"challenge": str(rc.get("challenge", "")),
		"result": result,
		"ending": GameState.ending if not GameState.ending.is_empty() else result,
		"floor": GameState.floor, "kills": GameState.kills, "ticks": GameState.tick,
		"rulesetVersion": Config.RULESET_VERSION, "finalDigest": Digest.state_digest(),
		"items": items, "rooms": rooms, "enemies": enemies, "time": GameState.runTimer,
	}
	var prof_after: Dictionary = MetaStore.record_run(entry)
	GameState.unlocked_characters = MetaStore.unlocked_characters(prof_after)

func _update_title(dt: float) -> void:
	if GameState.settingsOpen:
		_update_settings_input()
		return
	if Controls.text_mode:
		if Controls.is_action_just_pressed("confirm"):
			var dec := SeedCodec.decode(Controls.text_buffer)
			if bool(dec.get("ok", false)):
				GameState.titleSeedOverride = int(dec["seed"])
				GameState.titleSeedError = ""
				Controls.stop_text_input()
			else:
				GameState.titleSeedError = str(dec.get("error", "种子码非法"))
		elif Controls.is_action_just_pressed("back_to_title") or Controls.is_action_just_pressed("pause"):
			Controls.stop_text_input()
			GameState.titleSeedError = ""
		return
	if GameState.titleArchiveOpen:
		_update_archive_input()
		return
	var mp := Controls.live_mouse_pos()
	var hit := UiLayout.title_hit(mp)
	GameState.titleHover = hit
	if Controls.live_mouse_clicked() and hit >= 0:
		_title_activate(hit)
		return
	if Controls.is_action_just_pressed("meta_settings"):
		_title_activate(5)
		return
	if Controls.is_action_just_pressed("meta_archive"):
		_title_activate(3)
		return
	if Controls.is_action_just_pressed("meta_contract"):
		_title_activate(0)
	if Controls.is_action_just_pressed("meta_challenge"):
		_title_activate(1)
	if Controls.is_action_just_pressed("meta_daily"):
		_title_activate(2)
	if Controls.is_action_just_pressed("meta_deep"):
		_title_activate(6)
		return
	if Controls.is_action_just_pressed("meta_seed"):
		_title_activate(4)
		return
	if Controls.is_action_just_pressed("confirm"):
		_title_activate(7)

## 主菜单激活：0 契约 / 1 挑战 / 2 每日 / 3 档案 / 4 种子码 / 5 设置 / 6 深层 / 7 开始游戏。
func _title_activate(idx: int) -> void:
	match idx:
		0:
			GameState.titleChallenge = ""
			GameState.titleDaily = ""
			var presets: Array = [[], ["CT-01"], ["CT-02"], ["CT-03"], ["CT-04"], ["CT-05"], ["CT-01", "CT-02"], ["CT-03", "CT-04"]]
			var pidx := 0
			for i in range(presets.size()):
				if str(presets[i]) == str(GameState.titleContracts):
					pidx = (i + 1) % presets.size()
					break
			GameState.titleContracts = (presets[pidx] as Array).duplicate()
			AudioDirector.ui_move()
		1:
			GameState.titleContracts = []
			GameState.titleDaily = ""
			GameState.titleDeep = false
			GameState.titleSeedOverride = -1
			var chs: Array = ["", "barehand", "glasscannon", "chainreaction", "notrade", "timed", "eliterush"]
			var cidx := 0
			for i in range(chs.size()):
				if String(chs[i]) == GameState.titleChallenge:
					cidx = (i + 1) % chs.size()
					break
			GameState.titleChallenge = String(chs[cidx])
			AudioDirector.ui_move()
		2:
			GameState.titleContracts = []
			GameState.titleChallenge = ""
			GameState.titleDeep = false
			GameState.titleSeedOverride = -1
			if GameState.titleDaily.is_empty():
				var daily_date := Time.get_date_string_from_system(true)
				if not QaBridge.date_override.is_empty():
					daily_date = QaBridge.date_override
				GameState.titleDaily = daily_date
			else:
				GameState.titleDaily = ""
			AudioDirector.ui_move()
		3:
			GameState.titleArchiveOpen = true
			GameState.archivePage = 0
			GameState.archiveListPage = 0
			GameState.archiveSelected = 0
			GameState.titleClearHistoryConfirm = false
			AudioDirector.ui_confirm()
		4:
			GameState.titleSeedError = ""
			var initial := SeedCodec.encode(GameState.titleSeedOverride if GameState.titleSeedOverride >= 0 else GameState.seed)
			Controls.start_text_input(initial)
			AudioDirector.ui_confirm()
		5:
			_open_settings()
		6:
			var prof_deep := MetaStore.evaluate_unlocks(MetaStore.load_profile())
			if int(prof_deep.get("wins", 0)) >= 1:
				GameState.titleDeep = not GameState.titleDeep
				if GameState.titleDeep:
					GameState.titleContracts = []
				AudioDirector.ui_confirm()
			else:
				GameState.titleDeep = false
				AudioDirector.denied()
		7:
			GameState.titleArchiveOpen = false
			GameState.titleClearHistoryConfirm = false
			GameState.titleSeedError = ""
			AudioDirector.ui_confirm()
			GameState.set_state(GameState.ST_SELECT)

func _archive_set_tab(tab: int) -> void:
	if tab < 0 or tab > 2:
		return
	GameState.archivePage = tab
	GameState.archiveListPage = 0
	GameState.archiveSelected = 0
	GameState.titleClearHistoryConfirm = false
	AudioDirector.ui_move()

func _close_archive() -> void:
	GameState.titleArchiveOpen = false
	GameState.titleClearHistoryConfirm = false
	AudioDirector.ui_confirm()

func _archive_clear_history() -> void:
	MetaStore.clear_history()
	GameState.titleClearHistoryConfirm = false
	AudioDirector.ui_confirm()

func _archive_item_pages() -> int:
	return maxi(1, int(ceil(float(Items.DEFS.size()) / float(UiLayout.ARCHIVE_ITEM_PER_PAGE))))

## 档案/图鉴输入：鼠标（标签页、道具/敌人条目、翻页、清空历史、关闭）与键盘（A/D 切页、C 清空、Esc/4 关闭）并存。
func _update_archive_input() -> void:
	var mp := Controls.live_mouse_pos()
	var clicked := Controls.live_mouse_clicked()
	var wheel := Controls.live_mouse_wheel()
	if GameState.titleClearHistoryConfirm:
		if Controls.is_action_just_pressed("confirm") or (clicked and UiLayout.ARCHIVE_CLEAR.has_point(mp)):
			_archive_clear_history()
		elif Controls.is_action_just_pressed("back_to_title") or Controls.is_action_just_pressed("pause") \
				or Controls.is_action_just_pressed("meta_archive") or clicked:
			GameState.titleClearHistoryConfirm = false
			AudioDirector.ui_move()
		return
	if clicked:
		if UiLayout.ARCHIVE_CLOSE.has_point(mp):
			_close_archive()
			return
		var tab := UiLayout.archive_tab_at(mp)
		if tab >= 0:
			_archive_set_tab(tab)
			return
		if not UiLayout.ARCHIVE_PANEL.has_point(mp):
			_close_archive()
			return
	if Controls.is_action_just_pressed("select_left") or Controls.is_action_just_pressed("select_right"):
		var dirp := -1 if Controls.is_action_just_pressed("select_left") else 1
		_archive_set_tab(int(posmod(GameState.archivePage + dirp, 3)))
		return
	if Controls.is_action_just_pressed("back_to_title") or Controls.is_action_just_pressed("pause") \
			or Controls.is_action_just_pressed("meta_archive"):
		_close_archive()
		return
	if Controls.is_action_just_pressed("confirm"):
		_close_archive()
		return
	var page := int(posmod(GameState.archivePage, 3))
	if page == 0:
		if Controls.is_action_just_pressed("copy_seed") or (clicked and UiLayout.ARCHIVE_CLEAR.has_point(mp)):
			if Controls.is_action_just_pressed("copy_seed") or clicked:
				GameState.titleClearHistoryConfirm = true
				AudioDirector.ui_move()
	elif page == 1:
		if clicked:
			var slot := UiLayout.archive_item_slot_at(mp)
			if slot >= 0:
				var idx := GameState.archiveListPage * UiLayout.ARCHIVE_ITEM_PER_PAGE + slot
				if idx < Items.DEFS.size():
					GameState.archiveSelected = idx
					AudioDirector.ui_move()
				return
			if UiLayout.ARCHIVE_PREV.has_point(mp):
				var np := int(posmod(GameState.archiveListPage - 1, _archive_item_pages()))
				if np != GameState.archiveListPage:
					GameState.archiveListPage = np
					GameState.archiveSelected = np * UiLayout.ARCHIVE_ITEM_PER_PAGE
					AudioDirector.ui_move()
				return
			if UiLayout.ARCHIVE_NEXT.has_point(mp):
				var np2 := int(posmod(GameState.archiveListPage + 1, _archive_item_pages()))
				if np2 != GameState.archiveListPage:
					GameState.archiveListPage = np2
					GameState.archiveSelected = np2 * UiLayout.ARCHIVE_ITEM_PER_PAGE
					AudioDirector.ui_move()
				return
		if wheel != 0:
			var np3 := clampi(GameState.archiveListPage + wheel, 0, _archive_item_pages() - 1)
			if np3 != GameState.archiveListPage:
				GameState.archiveListPage = np3
				GameState.archiveSelected = np3 * UiLayout.ARCHIVE_ITEM_PER_PAGE
				AudioDirector.ui_move()
	elif page == 2:
		if clicked:
			var eslot := UiLayout.archive_enemy_slot_at(mp)
			if eslot >= 0:
				GameState.archiveSelected = eslot
				AudioDirector.ui_move()
				return

## 每日/挑战强制角色（返回 "" 表示普通模式可自由选角）。
func _forced_mode_character() -> String:
	if not GameState.titleDaily.is_empty():
		return str(Daily.config_for(GameState.titleDaily).get("character", ""))
	if not GameState.titleChallenge.is_empty():
		return str(Challenges.def(GameState.titleChallenge).get("character", ""))
	return ""

func _char_index(char_id: String) -> int:
	for i in range(Characters.DEFS.size()):
		if String(Characters.DEFS[i]["id"]) == char_id:
			return i
	return -1

func _update_select(dt: float) -> void:
	if Controls.is_action_just_pressed("pause"):
		GameState.set_state(GameState.ST_TITLE)
		return
	var sel_indices := Characters.selectable_indices(GameState.unlocked_characters)
	if sel_indices.is_empty():
		sel_indices = [0]
	var forced := _forced_mode_character()
	var forced_idx := _char_index(forced) if not forced.is_empty() else -1
	if forced_idx >= 0:
		GameState.selChar = forced_idx
	if not sel_indices.has(GameState.selChar):
		GameState.selChar = int(sel_indices[0])
	var sel_pos := sel_indices.find(GameState.selChar)
	var shover := UiLayout.select_hit(Controls.live_mouse_pos())
	GameState.selectHover = shover
	var sclicked := Controls.live_mouse_clicked()
	if forced_idx < 0:
		var move_dir := 0
		if Controls.is_action_just_pressed("select_left"):
			move_dir = -1
		elif Controls.is_action_just_pressed("select_right"):
			move_dir = 1
		elif sclicked and shover == 0:
			move_dir = -1
		elif sclicked and shover == 1:
			move_dir = 1
		if move_dir != 0:
			GameState.selChar = int(sel_indices[int(posmod(sel_pos + move_dir, sel_indices.size()))])
			AudioDirector.ui_move()
	if Controls.is_action_just_pressed("confirm") or (sclicked and shover == 2):
		AudioDirector.ui_confirm()
		_start_run(false)
		return
	var sel_count := sel_indices.size()
	var diff := float(GameState.selChar) - GameState.selCharAnim
	if diff > float(sel_count) * 0.5:
		diff -= float(sel_count)
	if diff < -float(sel_count) * 0.5:
		diff += float(sel_count)
	GameState.selCharAnim += diff * minf(1.0, dt * 9.0)
	if absf(diff) < 0.02:
		GameState.selCharAnim = float(GameState.selChar)

func _update_world(dt: float) -> void:
	if Controls.is_action_just_pressed("pause"):
		GameState.set_state(GameState.ST_PAUSE)
		GameState.pausePage = 0
		GameState.pauseItemPage = 0
		AudioDirector.ui_confirm()
		return
	if GameState.tutorialT > 0.0:
		GameState.tutorialT = maxf(0.0, GameState.tutorialT - dt)
		if GameState.tutorialT <= 0.0:
			SettingsStore.set_value("tutorialSeen", true)
	if Controls.is_action_just_pressed("rage"):
		GameState.unleash_rage()
	# 过门黑场期间冻结战斗与移动，只保留粒子和过门时序
	var transitioning := GameState.doorT > 0.0 or not GameState.nextRoomEnter.is_empty()
	if not transitioning:
		PlayerSystem.update(dt)
		ProjectileSystem.update(dt)
		PickupSystem.update_bombs(dt)
		EnemySystem.update(dt)
		RoomRules.tick_between(GameState.room, dt)
		Effects.update(dt)
	GameState.doorT = maxf(0.0, GameState.doorT - dt)
	_advance_door_transition()
	GameState.bossBarT = maxf(0.0, GameState.bossBarT - dt)
	var r: Dictionary = GameState.room
	if float(r.get("unlockT", 0.0)) > 0.0:
		r["unlockT"] = maxf(0.0, float(r["unlockT"]) - dt)
	# 保险：非 Boss 房已无存活敌人却仍锁门时强制解锁并播放开门动效
	if not r.is_empty() and String(r.get("type", "")) != "boss" and bool(r.get("locked", false)):
		if Combat.room_cleared() and not RoomRules.pending_between_wave(r):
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
	GameState.roomHits = 0
	GameState.enemies = room["enemies"]
	GameState.chests = room["chests"]
	GameState.pickups = room["pickups"]
	GameState.draws = room["draws"]
	GameState.bombs = room["bombs"]
	# 兼容 P1 测试直接调用 _enter_room 的旧房间字典
	if not room.has("dealOffers"):
		room["dealOffers"] = []
	if not room.has("sealed"):
		room["sealed"] = false
	if not room.has("challenge"):
		room["challenge"] = {}
	if not room.has("vaultPaid"):
		room["vaultPaid"] = false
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
	var vault_ready := true
	if String(room.get("type", "")) == "vault" and not bool(room.get("vaultPaid", false)):
		if int(p.get("keys", 0)) > 0:
			p["keys"] = int(p.get("keys", 0)) - 1
			room["vaultPaid"] = true
		else:
			vault_ready = false
	if not bool(room.get("visited", false)) and vault_ready:
		room["visited"] = true
		GameState.roomsSeen += 1
		_populate_room(room)
	if String(room.get("type", "")) == "shop":
		ShopSystem.refresh_prices(room, p)
	if String(room.get("type", "")) == "curse" and not bool(room.get("cursePaid", false)):
		if Economy.pay_half_heart(p):
			room["cursePaid"] = true
			Rooms.grant_curse_rewards(room)
			GameState.add_toast("诅咒房", "支付半心，获得风险奖励")
		else:
			Effects.world_text(float(p["x"]), float(p["y"]) - 22.0, "生命不足，诅咒房拒绝进入")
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
	AudioDirector.set_zone(Floors.theme_for(GameState.floor), String(room.get("type", "")) == "boss")
	EventBus.room_entered.emit(room)
	BuildResolver.dispatch(p, "on_room_enter", {"room": room, "hasEnemies": not GameState.enemies.is_empty()})
	if not from_dir.is_empty():
		Effects.ring_wave(float(p["x"]), float(p["y"]), Color(0.58, 0.82, 1.0))
		GameState.add_shake(1.6)
		GameState.roomToast = {"text": _room_label(room), "t": 1.3}

func _room_label(room: Dictionary) -> String:
	if String(room.get("type", "")) == "deal":
		return Deals.label(String(room.get("dealType", "devil")))
	return Rooms.entry_text(String(room.get("type", "")))

func _populate_room(room: Dictionary) -> void:
	var type := String(room["type"])
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	match type:
		"item":
			room["pedestals"].append({"id": GameState.next_id(), "x": cx, "y": cy - 8.0, "item": GameState.roll_item("item")})
		"treasure":
			# P3-S 安全宝藏房：只有基座道具 + 上锁箱，不再刷 2 只怪
			room["pedestals"].append({"id": GameState.next_id(), "x": cx, "y": cy - 8.0, "item": GameState.roll_item("treasure")})
			room["chests"].append({
				"id": GameState.next_id(),
				"x": cx - 40.0, "y": cy, "open": false, "locked": true,
				"item": GameState.roll_item("chest"), "room": room,
			})
		"vault":
			var vault_boss: Dictionary = GameState.roll_item("boss")
			var vault_risk: Dictionary = GameState.roll_item("risk", [String(vault_boss.get("id", ""))])
			room["pedestals"].append({"id": GameState.next_id(), "x": cx - 36.0, "y": cy, "item": vault_boss})
			room["pedestals"].append({"id": GameState.next_id(), "x": cx + 36.0, "y": cy, "item": vault_risk})
		"shop":
			ShopSystem.populate_shop(room, GameState.player)
		"deal":
			ShopSystem.populate_deal(room, GameState.player)
		"challenge":
			RoomRules.init_challenge(room)
		"curse", "sacrifice":
			# P3-A 房间骨架：状态容器已冻结；半心支付/领奖交互在 P3-C 实现。
			Rooms.init_state(room)
		"secret":
			room["chests"].append({
				"id": GameState.next_id(),
				"x": cx, "y": cy, "open": false, "locked": true,
				"item": GameState.roll_item("chest"), "room": room,
			})
		"boss":
			EnemySystem.spawn_boss(room)
		"combat":
			EnemySystem.spawn_room_enemies(room, 0)
			if Rng.chance("generation", 0.3):
				room["chests"].append({
					"id": GameState.next_id(),
					"x": Rng.rnd("generation", 48.0, DungeonGenerator.room_w(room) - 48.0),
					"y": Rng.rnd("generation", 48.0, DungeonGenerator.room_h(room) - 48.0),
					"open": false, "item": GameState.roll_item("chest"), "room": room,
				})
		"elite":
			var n := 2 if Rng.chance("generation", 0.35) else 1
			n += Modifiers.int_param("eliteExtra", 0)
			for i in range(n):
				var ee: Dictionary = EnemySystem.make_enemy(
					String(Rng.pick("generation", Enemies.pool(GameState.floor))),
					cx + (float(i) - (float(n) - 1.0) * 0.5) * 44.0, cy)
				ee["crown"] = true
				ee["trait"] = EliteTraits.roll()
				ee["maxHp"] = ceilf(float(ee["maxHp"]) * Modifiers.num("eliteHpMul", 1.0))
				ee["hp"] = ee["maxHp"]
				EliteTraits.init_traits(ee)
				room["enemies"].append(ee)
	if bool(room.get("locked", false)) and type != "boss":
		AudioDirector.door()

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
	if float(p["x"]) < Config.EDGE and Controls.is_action_pressed("move_left"):
		dir = "w"
	elif float(p["x"]) > rw - Config.EDGE and Controls.is_action_pressed("move_right"):
		dir = "e"
	elif float(p["y"]) < Config.EDGE and Controls.is_action_pressed("move_up"):
		dir = "n"
	elif float(p["y"]) > rh - Config.EDGE and Controls.is_action_pressed("move_down"):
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
	if String(nb.get("type", "")) == "curse" and not bool(nb.get("cursePaid", false)) \
			and not Economy.can_pay_half_heart(p):
		_push_back(p, dir)
		if GameState.doorDenyT <= 0.0:
			GameState.doorDenyT = 0.45
			Effects.world_text(float(p["x"]), float(p["y"]) - 18.0, "需要半心才能进入诅咒房")
			AudioDirector.denied()
		return
	if String(nb.get("type", "")) == "vault" and not bool(nb.get("vaultPaid", false)) \
			and int(p.get("keys", 0)) <= 0:
		_push_back(p, dir)
		if GameState.doorDenyT <= 0.0:
			GameState.doorDenyT = 0.45
			Effects.world_text(float(p["x"]), float(p["y"]) - 18.0, "需要 1 把钥匙开启宝库房")
			AudioDirector.denied()
		return
	if bool(room.get("locked", false)) or bool(nb.get("locked", false)) or bool(nb.get("sealed", false)):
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
