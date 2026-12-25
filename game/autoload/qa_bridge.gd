extends Node
## 只读 QA Bridge（P1-8）：仅当 Web QA 构建（导出预设 WebQA 注入 feature "qa"）且页面来自本地地址时，
## 才挂载 window.__TUANZI_QA__ 只读观测接口。正常发布构建（Web 预设无 qa feature）不包含该对象。
## 接口（返回值均为可 JSON 序列化的只读快照）：
##   isReady(): boolean
##   getBuildInfo(): { gameVersion, rulesetVersion, contentVersion, digestVersion, snapshotVersion, godotVersion, qaBuild }
##   getState(): { scene, runStatus, paused, tick, seed, character, contracts, challenge, floor, room, hp, enemies, ... }
## 不提供任何改血、传送、跳关、改种子、加速等写接口。

const Digest = preload("res://systems/digest.gd")
const Replay = preload("res://systems/replay.gd")

var _installed := false
var _callbacks: Array = []
var date_override: String = ""

func _ready() -> void:
	if not OS.has_feature("web"):
		return
	print("[qa] web feature detected, qa=", OS.has_feature("qa"))
	if not OS.has_feature("qa"):
		return
	var qd: Variant = JavaScriptBridge.eval(
		"(function(){try{return String(new URLSearchParams(location.search).get('qaDate')||'');}catch(e){return '';}})()", true)
	date_override = str(qd)
	call_deferred("_try_install")

func _is_local_host() -> bool:
	var r: Variant = JavaScriptBridge.eval(
		"(function(){try{var h=String(location.hostname);return h==='localhost'||h==='127.0.0.1'||h==='[::1]'||h==='::1';}catch(e){return false;}})()", true)
	return bool(r)

func _try_install() -> void:
	if _installed:
		return
	if not _is_local_host():
		return
	var cb_ready := JavaScriptBridge.create_callback(_cb_is_ready)
	var cb_state := JavaScriptBridge.create_callback(_cb_get_state)
	var cb_build := JavaScriptBridge.create_callback(_cb_get_build_info)
	_callbacks = [cb_ready, cb_state, cb_build]
	var window = JavaScriptBridge.get_interface("window")
	if window == null:
		return
	window.__TUANZI_QA_IS_READY__ = cb_ready
	window.__TUANZI_QA_GET_STATE__ = cb_state
	window.__TUANZI_QA_GET_BUILD__ = cb_build
	window.__TUANZI_QA_RESULT__ = null
	var code := """
		(function(){
			var raw = {
				isReady: window.__TUANZI_QA_IS_READY__,
				getState: window.__TUANZI_QA_GET_STATE__,
				getBuildInfo: window.__TUANZI_QA_GET_BUILD__
			};
			function take() {
				var s = window.__TUANZI_QA_RESULT__;
				window.__TUANZI_QA_RESULT__ = null;
				return JSON.parse(s);
			}
			window.__TUANZI_QA__ = Object.freeze({
				isReady: function(){ raw.isReady(); return take(); },
				getState: function(){ raw.getState(); return take(); },
				getBuildInfo: function(){ raw.getBuildInfo(); return take(); }
			});
		})();
	"""
	JavaScriptBridge.eval(code, true)
	_installed = true

func _deliver_result(json: String) -> void:
	var window = JavaScriptBridge.get_interface("window")
	if window != null:
		window.__TUANZI_QA_RESULT__ = json

func _run_status() -> String:
	match GameState.state:
		GameState.ST_TITLE:
			return "title"
		GameState.ST_SELECT:
			return "select"
		GameState.ST_FLOOR, GameState.ST_PLAY:
			return "playing"
		GameState.ST_PAUSE:
			return "paused"
		GameState.ST_DEATH:
			return "dead"
		GameState.ST_WIN:
			return "won"
	return "unknown"

func _cb_is_ready(_args: Array) -> void:
	_deliver_result(JSON.stringify(_installed))

func _cb_get_build_info(_args: Array) -> void:
	_deliver_result(JSON.stringify({
		"gameVersion": Config.GAME_VERSION,
		"rulesetVersion": Config.RULESET_VERSION,
		"contentVersion": Config.CONTENT_VERSION,
		"digestVersion": Digest.DIGEST_VERSION,
		"snapshotVersion": Digest.SNAPSHOT_VERSION,
		"godotVersion": Replay.godot_version(),
		"qaBuild": true,
		"buildInfoFile": "build-info.json",
	}))

func _cb_get_state(_args: Array) -> void:
	var p: Dictionary = GameState.player
	var room: Dictionary = GameState.room
	var alive := 0
	for e in GameState.enemies:
		if not bool(e.get("dead", false)):
			alive += 1
	var character := String(p.get("id", ""))
	if character.is_empty():
		character = String(GameState.run_config.get("character", ""))
	var prof: Dictionary = MetaStore.evaluate_unlocks(MetaStore.load_profile())
	var hist: Dictionary = MetaStore.load_history()
	var hist_runs: Array = hist.get("runs", [])
	var last_history: Dictionary = {}
	if not hist_runs.is_empty():
		var le: Dictionary = hist_runs[hist_runs.size() - 1]
		last_history = {
			"seedCode": String(le.get("seedCode", "")), "character": String(le.get("character", "")),
			"mode": String(le.get("mode", "normal")), "result": String(le.get("result", "")),
			"ending": String(le.get("ending", "")), "floor": int(le.get("floor", 0)),
			"challenge": String(le.get("challenge", "")),
			"contracts": (le.get("contracts", []) as Array).duplicate(),
		}
	var door_list: Array = []
	var doors_raw: Dictionary = room.get("doors", {})
	for dk in doors_raw.keys():
		if bool(doors_raw[dk]):
			door_list.append(String(dk))
	door_list.sort()
	var state: Dictionary = {
		"scene": String(GameState.state),
		"state": String(GameState.state),
		"runStatus": _run_status(),
		"paused": GameState.state == GameState.ST_PAUSE,
		"tick": GameState.tick,
		"seed": GameState.seed,
		"character": character,
		"contracts": (GameState.run_config.get("contracts", []) as Array).duplicate(),
		"challenge": String(GameState.run_config.get("challenge", "")),
		"floor": GameState.floor,
		"floorCode": Floors.code_for(GameState.floor),
		"chapter": Floors.chapter_for(GameState.floor),
		"room": {
			"key": "%d,%d" % [int(room.get("gx", 0)), int(room.get("gy", 0))] if not room.is_empty() else "",
			"type": String(room.get("type", "")),
			"cleared": bool(room.get("cleared", false)),
			"locked": bool(room.get("locked", false)),
			"visited": bool(room.get("visited", false)),
			"doors": door_list,
			"cols": DungeonGenerator.room_cols(room) if not room.is_empty() else 0,
			"rows": DungeonGenerator.room_rows(room) if not room.is_empty() else 0,
			"tile": Config.TILE,
			"grid": (room.get("grid", []) as Array).duplicate(true),
		},
		"player": {"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))},
		"hp": (int(p.get("redHp", 0)) + int(p.get("soulHp", 0))) * 0.5,
		"maxHp": int(p.get("redContainers", 0)) * 0.5,
		"redHpHalf": int(p.get("redHp", 0)),
		"redContainersHalf": int(p.get("redContainers", 0)),
		"soulHpHalf": int(p.get("soulHp", 0)),
		"coins": int(p.get("coins", 0)),
		"bombs": int(p.get("bombs", 0)),
		"keys": int(p.get("keys", 0)),
		"enemies": alive,
		"kills": GameState.kills,
		"controlsMode": Controls.mode,
		"controlsTick": Controls.get_tick_index(),
		"testMode": bool(p.get("testMode", false)),
		"setProgress": Sets.progress(p),
		"title": {
			"contracts": GameState.titleContracts.duplicate(),
			"challenge": GameState.titleChallenge,
			"dailyDate": GameState.titleDaily,
			"seedOverride": GameState.titleSeedOverride,
			"seedError": GameState.titleSeedError,
			"archiveOpen": GameState.titleArchiveOpen,
			"clearHistoryConfirm": GameState.titleClearHistoryConfirm,
			"archivePage": GameState.archivePage,
			"archiveListPage": GameState.archiveListPage,
			"archiveSelected": GameState.archiveSelected,
			"settingsOpen": GameState.settingsOpen,
			"selChar": int(GameState.selChar),
			"selectHover": int(GameState.selectHover),
			"titleHover": int(GameState.titleHover),
			"contractPoints": Contracts.total_points(GameState.titleContracts),
			"textMode": Controls.text_mode,
			"textBuffer": Controls.text_buffer,
		},
		"meta": {
			"runs": int(prof.get("runs", 0)), "wins": int(prof.get("wins", 0)),
			"unlockedItems": (prof.get("unlockedItems", []) as Array).duplicate(),
			"unlockedCharacters": MetaStore.unlocked_characters(prof),
			"discoveredItems": (prof.get("discoveredItems", []) as Array).duplicate(),
			"discoveredEnemies": (prof.get("discoveredEnemies", []) as Array).duplicate(),
			"discoveredRooms": (prof.get("discoveredRooms", []) as Array).duplicate(),
			"endings": (prof.get("endings", []) as Array).duplicate(),
			"historyCount": hist_runs.size(),
			"lastHistory": last_history,
		},
		"qa": {
			"bridge": "read-only",
		},
	}
	_deliver_result(JSON.stringify(state))
