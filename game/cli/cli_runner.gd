extends RefCounted
## 无头仿真 / 回放 / 冒烟 CLI 驱动（在 Godot 主场景加载、autoload 就绪后由 main.gd 调用）。
## 用法（通常经 scripts/cli/*.mjs 包装器调用以捕获引擎 stderr 并扫描未预期错误）：
##   godot --headless --path game -- --sim --seeds=1-10 --character=rotate --bot=greedy --max-ticks=18000 --out=qa/reports/sim.jsonl
##   godot --headless --path game -- --replay=qa/replay/example-replay-v5.json --out=qa/reports/replay-result.json
##   godot --headless --path game -- --smoke
## 退出码：0 成功；1 运行失败/摘要不一致；2 参数或回放结构错误；3 回放版本不匹配。

const RunSession = preload("res://cli/run_session.gd")
const Bots = preload("res://cli/bots.gd")
const Digest = preload("res://systems/digest.gd")
const Replay = preload("res://systems/replay.gd")
const FailureBundle = preload("res://systems/failure_bundle.gd")

const TICK_DT := 1.0 / 60.0
const SUPPORTED_BOTS := ["none", "scripted", "greedy", "explorer"]
const UNSUPPORTED_BOTS := ["random"]

static func is_cli_invocation(args: PackedStringArray) -> bool:
	for raw in args:
		var a := str(raw)
		if a == "--smoke" or a == "--sim" or a == "--replay" or a == "--audit":
			return true
		if a.begins_with("--replay=") or a.begins_with("--cli=") or a.begins_with("--seeds=") or a.begins_with("--seed=") or a.begins_with("--audit=") \
				or a.begins_with("--challenge=") or a.begins_with("--daily=") or a.begins_with("--seed-code=") or a.begins_with("--contracts="):
			return true
	return false

static func _usage() -> String:
	return "\n".join([
		"用法:",
		"  sim:    --sim --seed=N | --seeds=a-b,c,... [--character=duoduo|landou|juanjuan|rotate] [--bot=none|scripted|greedy|explorer]",
		"          [--max-ticks=N] [--repeat=N] [--out=results.jsonl] [--record-dir=DIR] [--trace-digest[=PATH]]",
		"          [--events=events.jsonl] [--failure-dir=DIR] [--fail-fast] [--quiet] [--unlock-profile=none|fixture]",
		"          [--contracts=CT-01,CT-02] [--challenge=bh|...] [--daily=YYYY-MM-DD|today] [--seed-code=DD-XXXX-XXXX]",
		"          [--expect-digest=HEX] [--presentation-churn=N] [--dump-actions=PATH] [--snapshots-dir=DIR]",
		"  replay: --replay=PATH [--out=result.json] [--trace-digest[=PATH]] [--snapshots-dir=DIR] [--dump-actions=PATH]",
		"          [--failure-dir=DIR] [--expect-snapshots=DIR] [--build-id=ID]",
		"  smoke:  --smoke",
		"  regress: --cli=boss-wall（Boss 贴墙/脱困回归）",
		"  audit:  --audit=generation --seeds=a-b,c [--out=audit.jsonl]",
		"注意: --bot=random 仍明确报错；--contracts/--challenge/--daily/--seed-code 与 explorer 为 P3-D 已实现入口。",
	])

static func _parse_opts(args: PackedStringArray) -> Dictionary:
	var opts: Dictionary = {}
	for raw in args:
		var a := str(raw)
		if not a.begins_with("--"):
			continue
		var body := a.substr(2)
		var eq := body.find("=")
		if eq >= 0:
			opts[body.substr(0, eq)] = body.substr(eq + 1)
		else:
			opts[body] = true
	return opts

static func _opt_str(opts: Dictionary, key: String, fallback: String = "") -> String:
	if not opts.has(key):
		return fallback
	var v: Variant = opts[key]
	if v is bool:
		return fallback
	return str(v)

static func _opt_int(opts: Dictionary, key: String, fallback: int) -> int:
	if not opts.has(key):
		return fallback
	var v: Variant = opts[key]
	if v is bool:
		return fallback
	var s := str(v)
	if not s.is_valid_int():
		return fallback
	return int(s)

static func _has_opt_value(opts: Dictionary, key: String) -> bool:
	return opts.has(key) and not (opts[key] is bool)

static func _repo_root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()

static func _abs(p: String) -> String:
	if p.is_absolute_path():
		return p.simplify_path()
	return _repo_root().path_join(p).simplify_path()

static func _rel_display(abs_p: String) -> String:
	var root := _repo_root()
	if abs_p.begins_with(root + "/") or abs_p.begins_with(root + "\\"):
		return abs_p.substr(root.length() + 1).replace("\\", "/")
	return abs_p

static func _build_id(opts: Dictionary) -> String:
	var v := _opt_str(opts, "build-id", "")
	if v.is_empty():
		v = OS.get_environment("P1_BUILD_ID")
	if v.is_empty():
		v = "local"
	return v

static func _failure_dir(opts: Dictionary) -> String:
	var v := _opt_str(opts, "failure-dir", "")
	if v.is_empty():
		return FailureBundle.default_failure_dir()
	return _abs(v)

static func _is_hex64(s: String) -> bool:
	if s.length() != 64:
		return false
	for ch in s:
		if not "0123456789abcdef".contains(ch):
			return false
	return true

static func _parse_seeds(opts: Dictionary) -> Dictionary:
	var out: Array = []
	var err := ""
	var tokens := _opt_str(opts, "seeds", "")
	if not tokens.is_empty():
		for raw_tok in tokens.split(",", false):
			var tok := str(raw_tok).strip_edges()
			if tok.is_empty():
				continue
			if tok.contains("-"):
				var parts := tok.split("-", false)
				if parts.size() != 2 or not str(parts[0]).is_valid_int() or not str(parts[1]).is_valid_int():
					err = "种子区间非法: %s" % tok
					break
				var a := int(parts[0])
				var b := int(parts[1])
				if a < 0 or b < a:
					err = "种子区间非法: %s" % tok
					break
				if b - a > 100000:
					err = "种子区间过大: %s" % tok
					break
				for s in range(a, b + 1):
					out.append(s)
			else:
				if not tok.is_valid_int() or int(tok) < 0:
					err = "种子非法: %s" % tok
					break
				out.append(int(tok))
	if err.is_empty() and _has_opt_value(opts, "seed"):
		var s1 := _opt_str(opts, "seed", "")
		if not s1.is_valid_int() or int(s1) < 0:
			err = "种子非法: %s" % s1
		else:
			out.append(int(s1))
	if err.is_empty() and out.is_empty():
		if not (opts.has("challenge") or opts.has("daily") or opts.has("seed-code")):
			err = "缺少 --seed=N 或 --seeds=..."
	return {"seeds": out, "error": err}

static func _validate_character_choice(character: String) -> String:
	if character == "rotate":
		return ""
	for c in Characters.DEFS:
		if str(c["id"]) == character:
			return ""
	return "未知角色: %s（可用: duoduo, landou, juanjuan, rotate）" % character

static func _default_cfg(unlock_hash: String) -> Dictionary:
	return {
		"contracts": [], "challenge": "", "modifiers": {},
		"unlockSetHash": unlock_hash, "settings": {},
	}

static func _parse_run_env(opts: Dictionary) -> Dictionary:
	var errors: Array = []
	var bot := _opt_str(opts, "bot", "greedy")
	var bots_arg := _opt_str(opts, "bots", "")
	var bots: Array = []
	if not bots_arg.is_empty():
		for raw_b in bots_arg.split(",", false):
			var b := String(raw_b).strip_edges()
			if UNSUPPORTED_BOTS.has(b):
				errors.append("--bots 中的 %s 尚未实现（P3-D；P1 仅支持 none/scripted/greedy）" % b)
			elif not SUPPORTED_BOTS.has(b):
				errors.append("--bots 中未知 Bot: %s" % b)
			else:
				bots.append(b)
		if bots.is_empty():
			errors.append("--bots 为空或全部非法")
	else:
		if UNSUPPORTED_BOTS.has(bot):
			errors.append("--bot=%s 尚未实现（random/explorer 属后续阶段；P1 仅支持 none/scripted/greedy）" % bot)
		elif not SUPPORTED_BOTS.has(bot):
			errors.append("未知 --bot=%s（P1 支持: none, scripted, greedy）" % bot)
		else:
			bots.append(bot)
	var character := _opt_str(opts, "character", "duoduo")
	var cerr := _validate_character_choice(character)
	if not cerr.is_empty():
		errors.append(cerr)
	var contracts: Array = []
	var contracts_arg := _opt_str(opts, "contracts", "")
	if not contracts_arg.is_empty() and contracts_arg != "none":
		for raw_c in contracts_arg.split(",", false):
			var cid := str(raw_c).strip_edges().to_upper()
			if cid.is_empty():
				continue
			if not Contracts.DEFS.has(cid):
				errors.append("未知契约: %s（可用: %s）" % [cid, ",".join(Contracts.ids())])
			elif not contracts.has(cid):
				contracts.append(cid)
		contracts.sort()
	var challenge := _opt_str(opts, "challenge", "").strip_edges()
	if not challenge.is_empty() and not Challenges.DEFS.has(challenge):
		errors.append("未知挑战: %s（可用: %s）" % [challenge, ",".join(Challenges.ids())])
	var resolved := Modifiers.resolve(contracts, challenge)
	for ce in (resolved.get("errors", []) as Array):
		errors.append(str(ce))
	var daily := _opt_str(opts, "daily", "").strip_edges()
	if daily == "today":
		daily = Time.get_date_string_from_system(true)
	if not daily.is_empty() and not _is_date_string(daily):
		errors.append("--daily 需要 YYYY-MM-DD 或 today: %s" % daily)
	var seed_code := _opt_str(opts, "seed-code", "").strip_edges()
	var seed_code_seed := -1
	if not seed_code.is_empty():
		var dec := SeedCodec.decode(seed_code)
		if not bool(dec.get("ok", false)):
			errors.append("种子码非法: %s" % str(dec.get("error", "")))
		else:
			seed_code_seed = int(dec["seed"])
	var unlock_profile := _opt_str(opts, "unlock-profile", "none")
	var unlock_hash := "fixture:none"
	if unlock_profile == "none":
		unlock_hash = "fixture:none"
	elif unlock_profile == "fixture":
		unlock_hash = "fixture:p1-default"
	else:
		errors.append("未知 --unlock-profile=%s（P1 支持: none, fixture）" % unlock_profile)
	var max_ticks := _opt_int(opts, "max-ticks", 18000)
	if not _has_opt_value(opts, "max-ticks") and opts.has("max-ticks"):
		errors.append("--max-ticks 需要整数")
	elif max_ticks < 0 or max_ticks > 5000000:
		errors.append("--max-ticks 超出范围: %s" % _opt_str(opts, "max-ticks", ""))
	var repeat := _opt_int(opts, "repeat", 1)
	if not _has_opt_value(opts, "repeat") and opts.has("repeat"):
		errors.append("--repeat 需要整数")
	elif repeat < 1 or repeat > 1000:
		errors.append("--repeat 超出范围")
	var expect_digest := _opt_str(opts, "expect-digest", "")
	if not expect_digest.is_empty() and not _is_hex64(expect_digest):
		errors.append("--expect-digest 必须是 64 位小写十六进制 SHA-256")
	var churn := _opt_int(opts, "presentation-churn", 0)
	if churn < 0 or churn > 100000:
		errors.append("--presentation-churn 超出范围")
	return {
		"errors": errors, "bot": bots[0] if not bots.is_empty() else bot, "bots": bots,
		"character": character, "unlock_hash": unlock_hash,
		"contracts": contracts, "challenge": challenge, "daily": daily,
		"seed_code_seed": seed_code_seed,
		"max_ticks": max_ticks, "repeat": repeat, "expect_digest": expect_digest, "churn": churn,
	}

static func _is_date_string(s: String) -> bool:
	var parts := s.split("-", false)
	if parts.size() != 3:
		return false
	if str(parts[0]).length() != 4 or str(parts[1]).length() != 2 or str(parts[2]).length() != 2:
		return false
	for p in parts:
		if not str(p).is_valid_int():
			return false
	var mo := int(parts[1])
	var da := int(parts[2])
	return mo >= 1 and mo <= 12 and da >= 1 and da <= 31

static func run(main: Node, args: PackedStringArray) -> int:
	var opts := _parse_opts(args)
	if opts.has("smoke"):
		return _run_smoke(main, opts)
	if opts.has("audit"):
		return _run_generation_audit(main, opts)
	var cli_mode := _opt_str(opts, "cli", "")
	if cli_mode == "boss-wall":
		return _run_boss_wall_probe(main, opts)
	if opts.has("replay") or cli_mode == "replay":
		return _run_replay(main, opts)
	if opts.has("sim") or cli_mode == "sim" or opts.has("seeds") or opts.has("seed") \
			or opts.has("challenge") or opts.has("daily") or opts.has("seed-code") or opts.has("contracts"):
		return _run_sim(main, opts)
	printerr(_usage())
	return 2

# ---------------------------------------------------------------- Boss 贴墙回归（--cli=boss-wall）
# 断言：
# 1) 泪弹把 Boss 压到左墙时，中心不得进入实心格，且仍能持续造成伤害；
# 2) 若中心被异常置于墙内，脱困逻辑必须在有限 tick 内把它送回可行走区域。
static func _run_boss_wall_probe(main: Node, _opts: Dictionary) -> int:
	var cfg := _default_cfg("fixture:none")
	var session := RunSession.new()
	session.begin_script(main, 12345, "duoduo", cfg, {"record": false})
	var boss_room: Dictionary = {}
	for r in GameState.world["rooms"].values():
		if str(r["type"]) == "boss":
			boss_room = r
			break
	if boss_room.is_empty():
		printerr("[boss-wall] 未找到 boss 房")
		return 1
	main._enter_room(boss_room, "")
	GameState.set_state(GameState.ST_PLAY)
	GameState.doorT = 0.0
	GameState.doorPhase = ""
	GameState.nextRoomEnter = {}
	var boss: Dictionary = {}
	for e in GameState.enemies:
		if Enemies.is_boss(str(e["name"])):
			boss = e
			break
	if boss.is_empty():
		printerr("[boss-wall] 未找到 boss")
		return 1
	var rh := DungeonGenerator.room_h(boss_room)
	boss["x"] = Config.TILE + 2.0
	boss["y"] = rh * 0.5
	boss["hp"] = 9999.0
	boss["maxHp"] = 9999.0
	boss["coreHp"] = 9999.0
	boss["coreMaxHp"] = 9999.0
	var p: Dictionary = GameState.player
	p["x"] = Config.TILE + 60.0
	p["y"] = rh * 0.5
	p["invincible"] = 9999.0
	p["redContainers"] = 198
	p["redHp"] = 198
	p["soulHp"] = 0
	p["maxHearts"] = 99.0
	var hp0 := float(boss["hp"]) + float(boss["coreHp"])
	var min_x := 9999.0
	var solid_run := 0
	var solid_max_run := 0
	var hit_ticks := 0
	for i in range(420):
		var before_hp := float(boss["hp"]) + float(boss["coreHp"])
		session.tick({"aim_left": true})
		var bx := float(boss["x"])
		min_x = minf(min_x, bx)
		if DungeonGenerator.point_hits_solid(boss_room, bx, float(boss["y"])):
			solid_run += 1
			solid_max_run = maxi(solid_max_run, solid_run)
		else:
			solid_run = 0
		if float(boss["hp"]) + float(boss["coreHp"]) < before_hp:
			hit_ticks += 1
	var dmg := hp0 - (float(boss["hp"]) + float(boss["coreHp"]))
	# 阶段 2：人为把中心放进墙内，停止射击，验证脱困安全网。
	boss["x"] = -6.0
	boss["y"] = rh * 0.5
	boss["kbx"] = 0.0
	boss["kby"] = 0.0
	var escaped_tick := -1
	for i in range(180):
		session.tick({})
		if not DungeonGenerator.point_hits_solid(boss_room, float(boss["x"]), float(boss["y"])):
			escaped_tick = i + 1
			break
	var ok := solid_max_run == 0 and hit_ticks >= 5 and dmg > 0.0 and escaped_tick > 0
	print("[boss-wall] boss_x=%.2f min_x=%.2f solid_max_run=%d hits=%d damage=%.2f escaped_tick=%d" % [
		float(boss["x"]), min_x, solid_max_run, hit_ticks, dmg, escaped_tick])
	print("[boss-wall] room_w=%d room_h=%d player_x=%.2f" % [
		DungeonGenerator.room_w(boss_room), rh, float(p["x"])])
	print("boss-wall: %s" % ["PASS" if ok else "FAIL"])
	return 0 if ok else 1

# ---------------------------------------------------------------- 结果字段

static func _frame_entities() -> int:
	var n := 0
	for e in GameState.enemies:
		if not bool(e.get("dead", false)):
			n += 1
	n += GameState.tears.size() + GameState.bullets.size()
	n += GameState.pickups.size() + GameState.chests.size() + GameState.bombs.size()
	return n

static func _sorted_keys(d: Dictionary) -> Array:
	var out: Array = []
	for k in d.keys():
		out.append(str(k))
	out.sort()
	return out

static func _make_result_row(run_index: int, seed: int, character: String, cfg: Dictionary,
		bot_name: String, max_ticks: int, peak: int, session,
		error_msg: String, replay_path: String, bundle_path: String) -> Dictionary:
	var p: Dictionary = GameState.player
	var synergies: Array = _sorted_keys(p.get("synergies", {}) as Dictionary)
	return {
		"schemaVersion": "sim-result-v1",
		"runIndex": run_index,
		"seed": seed,
		"character": character,
		"contracts": (cfg.get("contracts", []) as Array).duplicate(),
		"challenge": str(cfg.get("challenge", "")),
		"modifiers": (cfg.get("modifiers", {}) as Dictionary).duplicate(true),
		"unlockSetHash": str(cfg.get("unlockSetHash", "fixture:none")),
		"rulesetVersion": Config.RULESET_VERSION,
		"contentVersion": Config.CONTENT_VERSION,
		"bot": bot_name,
		"result": session.current_result(),
		"ending": GameState.ending if not GameState.ending.is_empty() else session.current_result(),
		"ticks": GameState.tick,
		"floor": GameState.floor,
		"floorCode": Floors.code_for(GameState.floor),
		"chapter": Floors.chapter_for(GameState.floor),
		"kills": GameState.kills,
		"roomsSeen": GameState.roomsSeen,
		"items": _sorted_keys(p.get("owned", {}) as Dictionary),
		"completedSynergies": synergies,
		"sets": _sorted_keys(p.get("sets", {}) as Dictionary),
		"deal": {
			"type": str(GameState.room.get("dealType", "")),
			"taken": int(GameState.devilDealsTaken) + int(GameState.angelDealsTaken),
			"devilTaken": int(GameState.devilDealsTaken),
			"angelTaken": int(GameState.angelDealsTaken),
			"skipped": int(GameState.dealsSkipped),
		},
		"finalStats": {
			"maxHearts": float(p.get("redContainers", 0)) * 0.5,
			"hearts": (float(p.get("redHp", 0)) + float(p.get("soulHp", 0))) * 0.5,
			"redContainersHalf": int(p.get("redContainers", 0)),
			"redHpHalf": int(p.get("redHp", 0)),
			"soulHpHalf": int(p.get("soulHp", 0)),
			"coins": int(p.get("coins", 0)),
			"bombs": int(p.get("bombs", 0)),
			"keys": int(p.get("keys", 0)),
			"damage": float(p.get("damage", 0.0)),
			"shotSpeed": float(p.get("shotSpeed", 0.0)),
			"fireCd": float(p.get("fireCd", 0.0)),
			"moveSpeed": float(p.get("moveSpeed", 0.0)),
		},
		"initialDigest": session.initial_digest,
		"finalDigest": session.last_digest,
		"peakEntities": peak,
		"error": error_msg,
		"replayPath": replay_path,
		"failureBundlePath": bundle_path,
	}

# ---------------------------------------------------------------- Sim

static func _run_sim(main: Node, opts: Dictionary) -> int:
	var seed_info := _parse_seeds(opts)
	var env := _parse_run_env(opts)
	var errors: Array = []
	for e in env["errors"]:
		errors.append(e)
	if not str(seed_info["error"]).is_empty():
		errors.append(str(seed_info["error"]))
	var seeds: Array = seed_info["seeds"]
	var daily_cfg: Dictionary = {}
	if not str(env["daily"]).is_empty():
		daily_cfg = Daily.config_for(str(env["daily"]))
		seeds = [int(daily_cfg["seed"])]
		if not (env["contracts"] as Array).is_empty() or not str(env["challenge"]).is_empty():
			errors.append("每日模式固定角色/无契约/无挑战，不能同时指定 --contracts 或 --challenge")
	elif int(env["seed_code_seed"]) >= 0:
		seeds = [int(env["seed_code_seed"])]
	elif seeds.is_empty() and not str(env["challenge"]).is_empty():
		seeds = [int(Challenges.def(str(env["challenge"])).get("seed", 20261222))]
	if seeds.is_empty():
		errors.append("缺少种子：--seed/--seeds/--seed-code/--challenge/--daily")
	if not (env["contracts"] as Array).is_empty() and not str(env["challenge"]).is_empty():
		errors.append("挑战模式自带固定修正器，不能同时指定 --contracts")
	if not errors.is_empty():
		for e in errors:
			printerr("[sim] 参数错误: %s" % e)
		printerr(_usage())
		return 2
	var bots: Array = env["bots"]
	var character_choice := str(env["character"])
	if not opts.has("character"):
		if not daily_cfg.is_empty():
			character_choice = str(daily_cfg["character"])
		elif not str(env["challenge"]).is_empty():
			character_choice = str(Challenges.def(str(env["challenge"])).get("character", "duoduo"))
	var unlock_hash := str(env["unlock_hash"])
	var max_ticks := int(env["max_ticks"])
	var repeat := int(env["repeat"])
	var expect_digest := str(env["expect_digest"])
	var churn := int(env["churn"])
	var quiet := opts.has("quiet")
	var fail_fast := opts.has("fail-fast")
	var cfg := _default_cfg(unlock_hash)
	cfg["contracts"] = (env["contracts"] as Array).duplicate()
	cfg["challenge"] = str(env["challenge"])
	cfg["modifiers"] = Modifiers.resolve(cfg["contracts"], cfg["challenge"])
	if not daily_cfg.is_empty():
		cfg["dailyDate"] = str(env["daily"])
		cfg["unlockSetHash"] = str(daily_cfg["unlockSetHash"])
	var build_id := _build_id(opts)
	var failure_dir := _failure_dir(opts)
	var out_path := _opt_str(opts, "out", "")
	if not out_path.is_empty():
		out_path = _abs(out_path)
		var odir := out_path.get_base_dir()
		if not odir.is_empty():
			DirAccess.make_dir_recursive_absolute(odir)
	var events_path := _opt_str(opts, "events", "")
	var events_file: FileAccess = null
	if not events_path.is_empty():
		events_path = _abs(events_path)
		DirAccess.make_dir_recursive_absolute(events_path.get_base_dir())
		events_file = FileAccess.open(events_path, FileAccess.WRITE)
		if events_file == null:
			printerr("[sim] 无法写入 events 文件: %s" % events_path)
			return 2
	var out_file: FileAccess = null
	if not out_path.is_empty():
		out_file = FileAccess.open(out_path, FileAccess.WRITE)
		if out_file == null:
			printerr("[sim] 无法写入输出文件: %s" % out_path)
			return 2
	var record_dir := _opt_str(opts, "record-dir", "")
	if not record_dir.is_empty():
		record_dir = _abs(record_dir)
		DirAccess.make_dir_recursive_absolute(record_dir)
	var trace_opt: Variant = opts.get("trace-digest", null)
	var trace_enabled := opts.has("trace-digest")
	var trace_dir := ""
	var trace_file_single := ""
	if trace_enabled:
		if trace_opt is String and not str(trace_opt).is_empty():
			var tp := _abs(str(trace_opt))
			if tp.ends_with(".jsonl") or tp.ends_with(".json"):
				trace_file_single = tp
			else:
				trace_dir = tp
		else:
			trace_dir = _abs("qa/reports/traces/sim")
	var snapshots_dir := _opt_str(opts, "snapshots-dir", "")
	if not snapshots_dir.is_empty():
		snapshots_dir = _abs(snapshots_dir)
	var dump_actions := _opt_str(opts, "dump-actions", "")
	if not dump_actions.is_empty():
		dump_actions = _abs(dump_actions)

	var total_runs := seeds.size() * repeat
	var run_index := 0
	var failure_count := 0
	var error_count := 0
	var timeouts := 0
	var result_counts: Dictionary = {}
	var started_msec := Time.get_ticks_msec()
	for ri in range(repeat):
		for seed_raw in seeds:
			var seed := int(seed_raw)
			var bot_name := str(bots[run_index % bots.size()])
			var character := character_choice
			if character_choice == "rotate":
				character = str(Characters.DEFS[run_index % Characters.DEFS.size()]["id"])
			var bot = Bots.create(bot_name)
			var single := total_runs == 1
			var trace_path := ""
			if trace_enabled:
				if not trace_file_single.is_empty():
					trace_path = trace_file_single
				else:
					DirAccess.make_dir_recursive_absolute(trace_dir)
					trace_path = trace_dir.path_join("run%04d-seed%d.jsonl" % [run_index, seed])
			var actions_path := ""
			if not dump_actions.is_empty():
				if single:
					actions_path = dump_actions
				else:
					DirAccess.make_dir_recursive_absolute(dump_actions)
					actions_path = dump_actions.path_join("run%04d-seed%d.actions.txt" % [run_index, seed])
			var session := RunSession.new()
			var options := {
				"record": true, "trace": trace_enabled, "trace_path": trace_path,
				"snapshots_dir": snapshots_dir, "actions_path": actions_path,
				"presentation_churn": churn,
			}
			session.begin_script(main, seed, character, cfg, options)
			var peak := _frame_entities()
			var tick_guard := 0
			while not (GameState.state == GameState.ST_WIN or GameState.state == GameState.ST_DEATH):
				if GameState.tick >= max_ticks:
					break
				var actions: Dictionary = {}
				if bot != null:
					actions = bot.decide(GameState.tick)
				var before_tick := GameState.tick
				session.tick(actions)
				peak = maxi(peak, _frame_entities())
				tick_guard += 1
				if GameState.tick <= before_tick:
					break
				if tick_guard > max_ticks + 10:
					break
			session.capture_final()
			session.finalize()
			# 若未在最后一个检查点采样（例如 max_ticks=0），last_digest 仍是初始摘要
			var result := session.current_result()
			result_counts[result] = int(result_counts.get(result, 0)) + 1
			if result == "timeout":
				timeouts += 1
			var err_msg := ""
			var bundle_rel := ""
			var replay_rel := ""
			var need_bundle := false
			if not expect_digest.is_empty() and session.last_digest != expect_digest:
				err_msg = "digest_mismatch"
				need_bundle = true
			# 写入回放（正常或失败都保留：失败包内也需要）
			var replay_data: Dictionary = {}
			if not record_dir.is_empty() or need_bundle:
				replay_data = session.make_replay(bot_name, max_ticks)
			if not record_dir.is_empty():
				var rp := record_dir.path_join("run%04d-seed%d-%s-%s.json" % [run_index, seed, character, bot_name])
				var wr := Replay.write_file(rp, replay_data)
				if wr["ok"]:
					replay_rel = _rel_display(rp)
				else:
					if err_msg.is_empty():
						err_msg = "replay_write_failed"
					need_bundle = true
			if need_bundle:
				var digest_info := {
					"schemaVersion": "digest-v6",
					"kind": "digest_mismatch" if not expect_digest.is_empty() else "replay_write_failed",
					"expectedDigest": expect_digest,
					"actualDigest": session.last_digest,
					"mismatches": [{
						"kind": "final_digest", "tick": GameState.tick,
						"expected": expect_digest, "actual": session.last_digest,
					}],
					"fieldDiff": [],
				}
				var meta := {
					"mode": "sim", "case": "sim-%s-%s" % [character, bot_name],
					"command": "node scripts/cli/sim.mjs " + " ".join(OS.get_cmdline_user_args()),
					"args": Array(OS.get_cmdline_user_args()),
					"seed": seed, "character": character, "bot": bot_name,
					"maxTicks": max_ticks, "result": result, "ticks": GameState.tick,
					"failureType": "digest_mismatch" if not expect_digest.is_empty() else "replay_write_failed",
					"interval": [0, GameState.tick],
					"runIndex": run_index,
					"peakEntities": peak,
				}
				var report_lines: Array = [
					"# 仿真失败现场包",
					"",
					"- 用例：`sim-%s-%s`（runIndex=%d）" % [character, bot_name, run_index],
					"- 失败类型：%s" % digest_info["kind"],
					"- 种子 / 角色 / Bot：`%d` / `%s` / `%s`" % [seed, character, bot_name],
					"- 结束 tick / 结果：%d / %s" % [GameState.tick, result],
					"- 期望最终摘要：`%s`" % expect_digest,
					"- 实际最终摘要：`%s`" % session.last_digest,
					"",
					"## 复现命令（仓库根目录执行）",
					"",
					"```powershell",
					"node scripts/cli/sim.mjs --seed=%d --character=%s --bot=%s --max-ticks=%d --expect-digest=%s" % [seed, character, bot_name, max_ticks, expect_digest],
					"# 包内回放（若 replay.json 存在）:",
					"node scripts/cli/replay.mjs {BUNDLE_REL}/replay.json",
					"```",
					"",
					"## 现场文件",
					"",
					"- `meta.json`：版本/参数/种子/结果",
					"- `replay.json`：该局输入与检查点",
					"- `snapshot.json`：结束 tick 的物理快照",
					"- `digest.json`：期望/实际摘要与差异",
					"- `log.txt`：运行日志",
				]
				var log_text := "\n".join([
					"[sim-failure] case=sim-%s-%s runIndex=%d seed=%d character=%s bot=%s" % [character, bot_name, run_index, seed, character, bot_name],
					"expected=%s" % expect_digest,
					"actual=%s" % session.last_digest,
					"ticks=%d result=%s events=%d" % [GameState.tick, result, session.events.size()],
				]) + "\n"
				var bdir := FailureBundle.write_bundle(failure_dir, "sim-%s-%s" % [character, bot_name],
					seed, build_id, meta, replay_data, session.last_snapshot, digest_info, log_text, "\n".join(report_lines) + "\n")
				bundle_rel = _rel_display(bdir)
				print("[failure-bundle] %s" % bdir)
				error_count += 1
				failure_count += 1
			var row := _make_result_row(run_index, seed, character, cfg, bot_name, max_ticks, peak,
				session, err_msg, replay_rel, bundle_rel)
			if events_file != null:
				for ev in session.events:
					var line_ev: Dictionary = (ev as Dictionary).duplicate(true)
					line_ev["runIndex"] = run_index
					line_ev["seed"] = seed
					line_ev["character"] = character
					events_file.store_line(JSON.stringify(line_ev, "", true, true))
			var line := JSON.stringify(row, "", true, true)
			if out_file != null:
				out_file.store_line(line)
			else:
				print(line)
			run_index += 1
			if fail_fast and error_count > 0:
				break
		if fail_fast and error_count > 0:
			break
	if out_file != null:
		out_file.close()
	if events_file != null:
		events_file.close()
	if not quiet:
		var elapsed := Time.get_ticks_msec() - started_msec
		var parts: Array = []
		var rkeys: Array = _sorted_keys(result_counts)
		for k in rkeys:
			parts.append("%s=%d" % [k, int(result_counts[k])])
		printerr("[sim] runs=%d %s errors=%d timeouts=%d elapsedMs=%d" % [run_index, " ".join(parts), error_count, timeouts, elapsed])
		if not out_path.is_empty():
			printerr("[sim] out=%s" % _rel_display(out_path))
	return 1 if error_count > 0 else 0

# ---------------------------------------------------------------- Replay

static func _write_replay_result(out_path: String, result: Dictionary) -> void:
	if out_path.is_empty():
		return
	var dir := out_path.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(result, "  ", true, true) + "\n")
		f.close()

static func _replay_mismatch_report(seed: int, character: String, bot: String, first: Dictionary,
		expected_cps: Array, final_exp: Dictionary, actual_final: Dictionary, session,
		field_diff: Array) -> String:
	var lines: Array = [
		"# 回放失败现场包",
		"",
		"- 用例：`%s`" % str(first.get("case", "replay-mismatch")),
		"- 失败类型：`%s`" % str(first.get("kind", "")),
		"- 种子 / 角色%s：`%d` / `%s`" % [" / Bot" if not bot.is_empty() else "", seed, character],
		"- 首次不一致 tick：%s（检查点区间 `%s`）" % [str(first.get("tick", "")), str(first.get("interval", []))],
		"- 期望：`%s`" % str(first.get("expected", "")),
		"- 实际：`%s`" % str(first.get("actual", "")),
		"- 终局：期望 tick=%d result=%s dig=%s；实际 tick=%d result=%s dig=%s" % [
			int(final_exp.get("tick", -1)), str(final_exp.get("result", "")), str(final_exp.get("digest", "")),
			int(actual_final.get("tick", -1)), str(actual_final.get("result", "")), str(actual_final.get("digest", "")),
		],
		"",
	]
	if not field_diff.is_empty():
		lines.append("## 字段级差异（前 %d 条）" % field_diff.size())
		lines.append("")
		lines.append("| 字段路径 | 期望 | 实际 |")
		lines.append("|---|---|---|")
		for fd in field_diff:
			lines.append("| `%s` | `%s` | `%s` |" % [
				str(fd.get("path", "")), str(fd.get("expected", "")).replace("|", "\\|"), str(fd.get("actual", "")).replace("|", "\\|")])
		lines.append("")
	lines.append("## 复现命令（仓库根目录执行）")
	lines.append("")
	lines.append("```powershell")
	lines.append("node scripts/cli/replay.mjs {BUNDLE_REL}/replay.json")
	lines.append("```")
	lines.append("")
	lines.append("## 现场文件")
	lines.append("")
	lines.append("- `meta.json`：版本/命令/种子/首错 tick")
	lines.append("- `replay.json`：失败输入回放（含固化配置与期望检查点）")
	lines.append("- `snapshot.json`：首错 tick 的实际逻辑快照")
	lines.append("- `digest.json`：期望/实际摘要、不一致列表与字段级差异")
	lines.append("- `log.txt`：运行日志")
	lines.append("")
	return "\n".join(lines)

static func _run_replay(main: Node, opts: Dictionary) -> int:
	if not _has_opt_value(opts, "replay"):
		printerr("[replay] 缺少 --replay=PATH")
		return 2
	var replay_arg := _opt_str(opts, "replay", "")
	var replay_abs := _abs(replay_arg)
	var loaded := Replay.load_file(replay_abs)
	if not loaded["ok"]:
		printerr("[replay] %s" % loaded["error"])
		return 2
	var data: Variant = loaded["data"]
	var val: Dictionary = Replay.validate(data)
	if int(val["code"]) == 3:
		printerr("[replay] 回放版本不匹配，拒绝执行（code=3）:")
		for mm in val["versionMismatches"]:
			printerr("  - %s: 期望 %s，回放中为 %s" % [mm["field"], str(mm["expected"]), str(mm["actual"])])
		return 3
	if int(val["code"]) != 0:
		printerr("[replay] 回放结构非法（code=2）:")
		for er in val["errors"]:
			printerr("  - %s" % er)
		return 2
	var d: Dictionary = data
	var seed := int(d["seed"])
	var character := str(d["character"])
	var cfg := {
		"contracts": (d["contracts"] as Array).duplicate(),
		"challenge": str(d["challenge"]),
		"modifiers": (d["modifiers"] as Dictionary).duplicate(true),
		"unlockSetHash": str(d["unlockSetHash"]),
		"settings": (d["settings"] as Dictionary).duplicate(true),
	}
	if d.has("dailyDate"):
		cfg["dailyDate"] = str(d["dailyDate"])
	var annotations: Dictionary = d.get("annotations", {})
	var bot_name := str(annotations.get("bot", ""))
	var exp_initial := str(d["initialDigest"])
	var expected_cps: Array = []
	var cp_map: Dictionary = {}
	var force_ticks: Dictionary = {}
	for raw in (d["checkpoints"] as Array):
		var t := int(raw["tick"])
		var dig := str(raw["digest"])
		expected_cps.append({"tick": t, "digest": dig})
		cp_map[t] = dig
		force_ticks[t] = true
	var fe: Dictionary = d["final"]
	var final_exp := {
		"tick": int(fe["tick"]), "digest": str(fe["digest"]),
		"result": str(fe["result"]), "floor": int(fe["floor"]), "ending": str(fe["ending"]),
	}
	force_ticks[int(fe["tick"])] = true
	var norm_events: Array = []
	for raw in (d["inputs"] as Array):
		norm_events.append({"tick": int(raw["tick"]), "action": str(raw["action"]), "pressed": bool(raw["pressed"])})
	var trace_enabled := opts.has("trace-digest")
	var trace_path := _opt_str(opts, "trace-digest", "")
	if trace_enabled:
		if trace_path.is_empty():
			trace_path = _abs("qa/reports/traces/replay-%s.trace.jsonl" % replay_arg.get_file().get_basename())
		else:
			trace_path = _abs(trace_path)
	var snapshots_dir := _opt_str(opts, "snapshots-dir", "")
	if not snapshots_dir.is_empty():
		snapshots_dir = _abs(snapshots_dir)
	var actions_path := _opt_str(opts, "dump-actions", "")
	if not actions_path.is_empty():
		actions_path = _abs(actions_path)
	var out_path := _opt_str(opts, "out", "qa/reports/replay/replay-result-v1.json")
	out_path = _abs(out_path)
	var failure_dir := _failure_dir(opts)
	var build_id := _build_id(opts)
	var expect_snapshots := _opt_str(opts, "expect-snapshots", "")
	if not expect_snapshots.is_empty():
		expect_snapshots = _abs(expect_snapshots)

	var session := RunSession.new()
	var options := {
		"record": false, "trace": trace_enabled, "trace_path": trace_path,
		"snapshots_dir": snapshots_dir, "actions_path": actions_path,
		"force_digest_ticks": force_ticks,
	}
	session.begin_replay(main, seed, character, cfg, norm_events, options)
	var mismatches: Array = []
	var first: Dictionary = {}
	var prev_cp_tick := 0
	var checked: Dictionary = {}
	var failure_snapshot: Dictionary = session.initial_snapshot
	if session.initial_digest != exp_initial:
		first = {
			"kind": "initial_digest", "tick": 0, "interval": [0, 0],
			"expected": exp_initial, "actual": session.initial_digest,
		}
		mismatches.append(first)
	while first.is_empty() and GameState.tick < int(final_exp["tick"]) \
			and GameState.state != GameState.ST_WIN and GameState.state != GameState.ST_DEATH:
		var before_tick := GameState.tick
		session.tick(null)
		var t := GameState.tick
		if t <= before_tick:
			first = {"kind": "tick_stalled", "tick": t, "interval": [prev_cp_tick, t],
				"expected": int(final_exp["tick"]), "actual": t}
			mismatches.append(first)
			failure_snapshot = session.last_snapshot
			break
		if cp_map.has(t) and not checked.has(t):
			checked[t] = true
			if session.last_digest != str(cp_map[t]):
				first = {
					"kind": "checkpoint_digest", "tick": t, "interval": [prev_cp_tick, t],
					"expected": str(cp_map[t]), "actual": session.last_digest,
				}
				mismatches.append(first)
				failure_snapshot = session.last_snapshot
				break
			prev_cp_tick = t
	# 未实际到达的期望检查点
	if first.is_empty():
		for cp in expected_cps:
			var ct := int(cp["tick"])
			if not checked.has(ct):
				first = {
					"kind": "checkpoint_missing", "tick": ct, "interval": [prev_cp_tick, ct],
					"expected": str(cp["digest"]), "actual": null,
				}
				mismatches.append(first)
				break
	# 终局比较
	if first.is_empty():
		if GameState.tick != int(final_exp["tick"]):
			first = {
				"kind": "final_tick", "tick": GameState.tick, "interval": [prev_cp_tick, GameState.tick],
				"expected": int(final_exp["tick"]), "actual": GameState.tick,
			}
			mismatches.append(first)
		elif session.last_digest != str(final_exp["digest"]):
			first = {
				"kind": "final_digest", "tick": GameState.tick, "interval": [prev_cp_tick, GameState.tick],
				"expected": str(final_exp["digest"]), "actual": session.last_digest,
			}
			mismatches.append(first)
		elif session.current_result() != str(final_exp["result"]):
			first = {
				"kind": "final_result", "tick": GameState.tick, "interval": [prev_cp_tick, GameState.tick],
				"expected": str(final_exp["result"]), "actual": session.current_result(),
			}
			mismatches.append(first)
		elif GameState.floor != int(final_exp["floor"]):
			first = {
				"kind": "final_floor", "tick": GameState.tick, "interval": [prev_cp_tick, GameState.tick],
				"expected": int(final_exp["floor"]), "actual": GameState.floor,
			}
			mismatches.append(first)
		elif session.current_result() != str(final_exp["ending"]):
			first = {
				"kind": "final_ending", "tick": GameState.tick, "interval": [prev_cp_tick, GameState.tick],
				"expected": str(final_exp["ending"]), "actual": session.current_result(),
			}
			mismatches.append(first)
	# 终局快照摘要（若尚未在终局 tick 采样）
	if first.is_empty() or session.last_snapshot_tick != GameState.tick:
		if first.is_empty():
			var fs := Digest.state_snapshot()
			var fdig := Digest.digest_of_snapshot(fs)
			session.last_snapshot = fs
			session.last_digest = fdig
			session.last_snapshot_tick = GameState.tick
			if fdig != str(final_exp["digest"]):
				first = {
					"kind": "final_digest", "tick": GameState.tick, "interval": [prev_cp_tick, GameState.tick],
					"expected": str(final_exp["digest"]), "actual": fdig,
				}
				mismatches.append(first)
		elif session.last_snapshot_tick != GameState.tick:
			session.last_snapshot = Digest.state_snapshot()
			session.last_snapshot_tick = GameState.tick
	if first.is_empty():
		failure_snapshot = session.last_snapshot
	# 输入重建一致性（记录时与回放时逐 tick 动作快照哈希）
	var exp_input_hash := str(annotations.get("inputTraceSha256", ""))
	if exp_input_hash.is_empty():
		exp_input_hash = ""
	var actual_input_hash := ""
	session.finalize()
	actual_input_hash = session.input_trace_sha256()
	if first.is_empty() and not exp_input_hash.is_empty() and exp_input_hash != actual_input_hash:
		first = {
			"kind": "input_trace", "tick": GameState.tick, "interval": [0, GameState.tick],
			"expected": exp_input_hash, "actual": actual_input_hash,
		}
		mismatches.append(first)
		failure_snapshot = session.last_snapshot
	var actual_final := {
		"tick": GameState.tick, "digest": session.last_digest,
		"result": session.current_result(), "floor": GameState.floor,
		"ending": session.current_result(),
	}
	var ok := mismatches.is_empty()
	var result := {
		"schemaVersion": "replay-result-v1",
		"ok": ok,
		"replayPath": _rel_display(replay_abs),
		"seed": seed, "character": character,
		"expected": {
			"initialDigest": exp_initial, "checkpoints": expected_cps,
			"final": final_exp, "inputTraceSha256": exp_input_hash,
		},
		"actual": {
			"initialDigest": session.initial_digest, "checkpoints": session.checkpoints,
			"final": actual_final, "inputTraceSha256": actual_input_hash,
		},
		"firstMismatch": first if not first.is_empty() else null,
		"mismatches": mismatches,
	}
	_write_replay_result(out_path, result)
	var bundle_rel := ""
	if not ok:
		first["case"] = "replay-" + str(first.get("kind", "mismatch"))
		var field_diff: Array = []
		if not expect_snapshots.is_empty():
			var expected_snap_path := "%s/%06d.json" % [expect_snapshots.trim_suffix("/"), int(first.get("tick", 0))]
			if FileAccess.file_exists(expected_snap_path):
				var ef := FileAccess.open(expected_snap_path, FileAccess.READ)
				if ef != null:
					var parsed: Variant = JSON.parse_string(ef.get_as_text())
					ef.close()
					if parsed is Dictionary:
						field_diff = Digest.diff_snapshots(parsed, failure_snapshot, 80)
		var digest_info := {
			"schemaVersion": "digest-v6",
			"kind": str(first.get("kind", "")),
			"firstMismatch": first,
			"mismatches": mismatches,
			"expected": {"initialDigest": exp_initial, "checkpoints": expected_cps, "final": final_exp},
			"actual": {"initialDigest": session.initial_digest, "checkpoints": session.checkpoints, "final": actual_final},
			"fieldDiff": field_diff,
			"inputTraceSha256": {"expected": exp_input_hash, "actual": actual_input_hash, "match": exp_input_hash == actual_input_hash},
		}
		var meta := {
			"mode": "replay", "case": first["case"], "command": "node scripts/cli/replay.mjs " + replay_arg,
			"args": Array(OS.get_cmdline_user_args()), "replay": replay_arg,
			"seed": seed, "character": character, "bot": bot_name,
			"failureType": str(first.get("kind", "")),
			"firstMismatchTick": int(first.get("tick", 0)),
			"interval": first.get("interval", []),
			"expectedDigest": str(first.get("expected", "")),
			"actualDigest": str(first.get("actual", "")),
			"resultFile": _rel_display(out_path),
			"mismatchCount": mismatches.size(),
		}
		var log_lines: Array = [
			"[replay-failure] kind=%s tick=%s interval=%s" % [str(first.get("kind", "")), str(first.get("tick", "")), str(first.get("interval", []))],
			"expected=%s" % str(first.get("expected", "")),
			"actual=%s" % str(first.get("actual", "")),
			"expectedFinal=%s" % JSON.stringify(final_exp),
			"actualFinal=%s" % JSON.stringify(actual_final),
		]
		var report_md := _replay_mismatch_report(seed, character, bot_name, first, expected_cps, final_exp, actual_final, session, field_diff)
		var bdir := FailureBundle.write_bundle(failure_dir, str(first["case"]), seed, build_id,
			meta, d, failure_snapshot, digest_info, "\n".join(log_lines) + "\n", report_md)
		bundle_rel = _rel_display(bdir)
		result["failureBundlePath"] = bundle_rel
		_write_replay_result(out_path, result)
		print("[replay] FAIL kind=%s tick=%s expected=%s actual=%s" % [
			str(first.get("kind", "")), str(first.get("tick", "")), str(first.get("expected", "")), str(first.get("actual", ""))])
		print("[replay] result: %s" % _rel_display(out_path))
		print("[failure-bundle] %s" % bdir)
		return 1
	print("[replay] PASS seed=%d character=%s ticks=%d result=%s finalDigest=%s checkpoints=%d" % [
		seed, character, GameState.tick, session.current_result(), session.last_digest, session.checkpoints.size()])
	print("[replay] result: %s" % _rel_display(out_path))
	return 0

# ---------------------------------------------------------------- Smoke

static func _run_smoke(main: Node, opts: Dictionary) -> int:
	var seed := 12345
	var cfg := _default_cfg("fixture:none")
	var session := RunSession.new()
	session.begin_script(main, seed, "duoduo", cfg, {"record": false, "test_mode": true})
	var target: Dictionary = {}
	for r in GameState.world["rooms"].values():
		if str(r["type"]) == "combat":
			target = r
			break
	var ok := true
	var fail_reasons: Array = []
	if target.is_empty():
		ok = false
		fail_reasons.append("未找到 combat 房")
	else:
		main._enter_room(target, "")
		target["affix"] = "rich"
		var dummy: Dictionary = {}
		for e in GameState.enemies:
			if not bool(e.get("dead", false)):
				dummy = e
				break
		if dummy.is_empty():
			dummy = EnemySystem.make_enemy(str(Enemies.pool(GameState.floor)[0]), 100.0, 80.0)
			GameState.enemies.append(dummy)
			if not target.has("enemies") or not (target["enemies"] as Array).has(dummy):
				target["enemies"].append(dummy)
		dummy["crown"] = true
		dummy["trait"] = "vortex"
		dummy["traitCd"] = 0.1
		dummy["hp"] = 9999.0
		dummy["maxHp"] = 9999.0
		var affixed := 0
		var type_counts := {}
		var size_counts := {}
		for tr in GameState.world["rooms"].values():
			if not str(tr.get("affix", "")).is_empty():
				affixed += 1
			var tt := str(tr["type"])
			type_counts[tt] = int(type_counts.get(tt, 0)) + 1
			var sk := "%dx%d" % [DungeonGenerator.room_cols(tr), DungeonGenerator.room_rows(tr)]
			size_counts[sk] = int(size_counts.get(sk, 0)) + 1
		print("[smoke] room types: ", type_counts)
		print("[smoke] room sizes: ", size_counts)
		var boss_room: Dictionary = GameState.world["start"]
		for br in GameState.world["rooms"].values():
			if str(br["type"]) == "boss":
				boss_room = br
				break
		print("[smoke] fixed sizes: start=%dx%d boss=%dx%d" % [
			DungeonGenerator.room_cols(GameState.world["start"]),
			DungeonGenerator.room_rows(GameState.world["start"]),
			DungeonGenerator.room_cols(boss_room), DungeonGenerator.room_rows(boss_room)])
		print("[smoke] start: floor=%d rooms=%d affixed=%d enemies=%d items=%d state=%s seed=%d" % [
			GameState.floor, GameState.world["rooms"].size(), affixed, GameState.enemies.size(),
			GameState.items.size(), GameState.state, GameState.seed])
		var max_bullets := 0
		var max_parts := 0
		var aim_dirs := ["aim_right", "aim_down", "aim_left", "aim_up"]
		for i in range(900):
			if i == 400:
				var splitter: Dictionary = EnemySystem.make_enemy(
					str(Enemies.pool(GameState.floor)[0]), 100.0, 80.0)
				splitter["crown"] = true
				splitter["trait"] = "splitter"
				splitter["hp"] = 1.0
				splitter["maxHp"] = 1.0
				GameState.enemies.append(splitter)
				target["enemies"].append(splitter)
				Combat.kill_enemy(splitter)
				GameState.player["freezeChance"] = 0.0
			var actions: Dictionary = {}
			actions[str(aim_dirs[int(i / 12) % 4])] = true
			var before_tick := GameState.tick
			session.tick(actions)
			max_bullets = maxi(max_bullets, GameState.bullets.size())
			max_parts = maxi(max_parts, GameState.parts.size())
			if GameState.tick <= before_tick:
				break
			if GameState.state == GameState.ST_DEATH or GameState.state == GameState.ST_WIN:
				break
		session.finalize()
		print("[smoke] end: state=%s floor=%d kills=%d synergies=%d sets=%d enemies=%d maxBullets=%d hp=%.1f tears=%d bullets=%d parts=%d" % [
			GameState.state, GameState.floor, GameState.kills,
			Depth.synergy_count(), Sets.count(GameState.player), GameState.enemies.size(), max_bullets,
			(float(GameState.player.get("redHp", 0)) + float(GameState.player.get("soulHp", 0))) * 0.5,
			GameState.tears.size(), GameState.bullets.size(), GameState.parts.size()])
		if GameState.floor != 1:
			fail_reasons.append("floor != 1")
		if GameState.kills < 1:
			fail_reasons.append("kills < 1")
		if max_bullets < 1:
			fail_reasons.append("maxBullets < 1")
		if max_parts < 1:
			fail_reasons.append("无粒子特效")
		if GameState.player.is_empty():
			fail_reasons.append("player 为空")
		else:
			var px := float(GameState.player.get("x", 0.0))
			var py := float(GameState.player.get("y", 0.0))
			if not (is_finite(px) and is_finite(py)):
				fail_reasons.append("玩家坐标非有限数")
		if not (GameState.state == GameState.ST_PLAY or GameState.state == GameState.ST_DEATH or GameState.state == GameState.ST_WIN):
			fail_reasons.append("结束状态异常: %s" % GameState.state)
	if not fail_reasons.is_empty():
		ok = false
	print("smoke: %s%s" % ["PASS" if ok else "FAIL", "" if ok else " (" + "; ".join(fail_reasons) + ")"])
	return 0 if ok else 1

# ---------------------------------------------------------------- Generation audit

static func _audit_room_positions(room: Dictionary, violations: Array) -> void:
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	var rtype := str(room.get("type", ""))
	var key := _room_key_text(room)
	var probes: Array = []
	var cx := rw * 0.5
	var cy := rh * 0.5
	match rtype:
		"item":
			probes.append(["pedestal", cx, cy - 8.0])
		"treasure":
			probes.append(["pedestal", cx, cy - 8.0])
			probes.append(["chest", cx - 40.0, cy])
		"shop":
			probes.append(["shopkeep", cx, cy - 34.0])
			probes.append(["shopItem0", cx - 48.0, cy])
			probes.append(["shopItem1", cx, cy])
			probes.append(["shopConsumable", cx + 48.0, cy])
		"deal":
			probes.append(["dealOffer0", cx - 28.0, cy])
			probes.append(["dealOffer1", cx + 28.0, cy])
		"secret":
			probes.append(["chest", cx, cy])
		"boss":
			probes.append(["boss", cx, cy - Config.TILE])
	for ch in (room.get("chests", []) as Array):
		if ch is Dictionary:
			probes.append(["chest", float(ch["x"]), float(ch["y"])])
	for x in probes:
		var px := float(x[1])
		var py := float(x[2])
		var c := int(floor(px / float(Config.TILE)))
		var r := int(floor(py / float(Config.TILE)))
		if px < Config.TILE or px > rw - Config.TILE or py < Config.TILE or py > rh - Config.TILE \
				or c < 1 or r < 1 or c > cols - 2 or r > rows - 2:
			violations.append("%s %s 越界 (%s): (%.1f,%.1f) room=%dx%d" % [key, rtype, str(x[0]), px, py, cols, rows])
		elif int(room["grid"][c][r]) == Config.G_WALL:
			violations.append("%s %s 落在墙上 (%s): (%.1f,%.1f)" % [key, rtype, str(x[0]), px, py])

static func _room_key_text(room: Dictionary) -> String:
	return "%d,%d" % [int(room.get("gx", 0)), int(room.get("gy", 0))]

static func _audit_floor(floor_n: int) -> Dictionary:
	var violations: Array = []
	var rooms: Dictionary = GameState.world.get("rooms", {})
	var target := int(GameState.world.get("target", 0))
	var keys_in_order: Array = rooms.keys()
	var types: Dictionary = {}
	var sizes: Dictionary = {}
	var finalized_ok := true
	var finalized_missing: Array = []
	for rk in keys_in_order:
		var room: Dictionary = rooms[rk]
		var rtype := str(room.get("type", ""))
		types[rtype] = int(types.get(rtype, 0)) + 1
		if not bool(room.get("finalized", false)):
			finalized_ok = false
			finalized_missing.append(str(rk))
			violations.append("%s 未经过 finalize" % rk)
		var cols := DungeonGenerator.room_cols(room)
		var rows := DungeonGenerator.room_rows(room)
		var sk := "%dx%d" % [cols, rows]
		sizes[sk] = int(sizes.get(sk, 0)) + 1
		var grid: Array = room.get("grid", [])
		if room.get("cols") != cols or room.get("rows") != rows or grid.size() != cols:
			violations.append("%s 网格尺寸不一致" % rk)
			continue
		for c in range(cols):
			if not (grid[c] is Array) or (grid[c] as Array).size() != rows:
				violations.append("%s 网格列 %d 行数不一致" % [rk, c])
				break
		for dname in DungeonGenerator.DIRS.keys():
			var has_door := bool((room.get("doors", {}) as Dictionary).get(dname, false))
			var cell := DungeonGenerator.door_cell(room, dname)
			if has_door:
				if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
					violations.append("%s 门格越界: %s" % [rk, dname])
				elif int(grid[cell.x][cell.y]) != Config.G_DOOR_OPEN:
					violations.append("%s 门格不是打开状态: %s" % [rk, dname])
				var np: Vector2i = Vector2i(int(room["gx"]), int(room["gy"])) + DungeonGenerator.DIRS[dname]
				var nk := DungeonGenerator.key(np.x, np.y)
				if not rooms.has(nk):
					violations.append("%s 门 %s 指向不存在的房间 %s" % [rk, dname, nk])
				elif not bool((rooms[nk].get("doors", {}) as Dictionary).get(DungeonGenerator.OPPOSITE[dname], false)):
					violations.append("%s 门 %s 对侧 %s 无回门" % [rk, dname, nk])
		var deco := 0
		for c in range(cols):
			for r in range(rows):
				var tv := int(grid[c][r])
				if tv == Config.G_ROCK or tv == Config.G_MUD or tv == Config.G_GRASS \
						or tv == Config.G_ICE or tv == Config.G_LAVA:
					deco += 1
					if c < 1 or r < 1 or c > cols - 2 or r > rows - 2:
						violations.append("%s 装饰格越界: (%d,%d)" % [rk, c, r])
				if (c == 0 or r == 0 or c == cols - 1 or r == rows - 1) and tv != Config.G_WALL and tv != Config.G_DOOR_OPEN:
					violations.append("%s 边界格非法: (%d,%d) tile=%d" % [rk, c, r, tv])
		_audit_room_positions(room, violations)
	# 房间约束：必选 1、概率房至多 1、楼层门槛与“未命中回落 combat”一致。
	for rt in RoomRules.REQUIRED_ONCE:
		if int(types.get(rt, 0)) != 1:
			violations.append("必选房型数量非法: %s=%d" % [rt, int(types.get(rt, 0))])
	for rt in RoomRules.AT_MOST_ONCE:
		if int(types.get(rt, 0)) > 1:
			violations.append("房型超过每层上限: %s=%d" % [rt, int(types.get(rt, 0))])
	if floor_n >= RoomRules.CHALLENGE_MIN_FLOOR and int(types.get("challenge", 0)) != 1:
		violations.append("挑战房缺失（1-2 起每层 1 间）: %d" % int(types.get("challenge", 0)))
	if floor_n < RoomRules.CHALLENGE_MIN_FLOOR and int(types.get("challenge", 0)) > 0:
		violations.append("1-1 不应生成挑战房")
	if Floors.chapter_for(floor_n) < RoomRules.CURSE_MIN_CHAPTER and int(types.get("curse", 0)) > 0:
		violations.append("第二章前不应生成诅咒房")
	if floor_n < RoomRules.SACRIFICE_MIN_FLOOR and int(types.get("sacrifice", 0)) > 0:
		violations.append("1-1 不应生成牺牲房")
	if floor_n < RoomRules.VAULT_MIN_FLOOR and int(types.get("vault", 0)) > 0:
		violations.append("1-1 不应生成宝库房")
	var main_path_keys: Array = GameState.world.get("mainPath", [])
	for rk_v in keys_in_order:
		var rv: Dictionary = rooms[rk_v]
		if String(rv.get("type", "")) == "vault":
			if DungeonGenerator._degree(rv) != 1:
				violations.append("%s 宝库房不是死路" % rk_v)
			if main_path_keys.has(rk_v):
				violations.append("%s 宝库房占用了 Boss 主干" % rk_v)
	if floor_n >= RoomRules.ELITE_MIN_FLOOR and int(types.get("elite", 0)) != 1:
		violations.append("精英房缺失（1-2 起每层 1 间）: %d" % int(types.get("elite", 0)))
	var deal_count := int(types.get("deal", 0))
	if keys_in_order.size() - deal_count != target:
		violations.append("非交易房数量 %d != target %d" % [keys_in_order.size() - deal_count, target])
	var branch_count := int((GameState.world.get("generation", {}) as Dictionary).get("extraBranches", 0))
	# 连通性：从起始房沿门 BFS，应能到达全部非隐藏/含交易房房间（含 Boss 房）。
	var start_room_no: Dictionary = GameState.world.get("start", {})
	var start_key := DungeonGenerator.key(int(start_room_no.get("gx", 0)), int(start_room_no.get("gy", 0)))
	var seen: Dictionary = {}
	var dist_map: Dictionary = {}
	if not rooms.has(start_key):
		violations.append("缺少起始房: %s" % start_key)
	else:
		seen = {start_key: true}
		dist_map[start_key] = 0
		var queue: Array = [start_key]
		while not queue.is_empty():
			var ck: String = queue.pop_front()
			var cr: Dictionary = rooms[ck]
			var cur_d := int(dist_map.get(ck, 0))
			for dname in DungeonGenerator.DIRS.keys():
				if not bool((cr.get("doors", {}) as Dictionary).get(dname, false)):
					continue
				var np3: Vector2i = Vector2i(int(cr["gx"]), int(cr["gy"])) + DungeonGenerator.DIRS[dname]
				var nk3 := DungeonGenerator.key(np3.x, np3.y)
				if rooms.has(nk3) and not seen.has(nk3):
					seen[nk3] = true
					dist_map[nk3] = cur_d + 1
					queue.append(nk3)
		var hidden_unopened := 0
		for rk_x in keys_in_order:
			var rx: Dictionary = rooms[rk_x]
			if String(rx.get("type", "")) == "secret" and bool(rx.get("hiddenFromMap", false)):
				hidden_unopened += 1
		if seen.size() != rooms.size() - hidden_unopened:
			violations.append("房间图不连通: start=%s reachable=%d/%d" % [start_key, seen.size(), rooms.size()])
	# Boss 必须是最远房之一，且与世界元数据一致。
	var boss_keys: Array = []
	for rk1 in keys_in_order:
		if str((rooms[rk1] as Dictionary).get("type", "")) == "boss":
			boss_keys.append(str(rk1))
	var boss_key := str(boss_keys[0]) if boss_keys.size() == 1 else ""
	if boss_keys.size() != 1:
		violations.append("Boss 房数量非法: %d" % boss_keys.size())
	if boss_key != str(GameState.world.get("bossKey", "")):
		violations.append("world.bossKey=%s 与实际 Boss 房 %s 不一致" % [str(GameState.world.get("bossKey", "")), boss_key])
	if not boss_key.is_empty():
		var max_dist := -1
		for rk2 in keys_in_order:
			# 恶魔交易房是 Boss 清场后才开启的旁挂入口，不参与“最远房”比较。
			if str((rooms[rk2] as Dictionary).get("type", "")) == "deal":
				continue
			if dist_map.has(rk2):
				max_dist = maxi(max_dist, int(dist_map[rk2]))
		if int(dist_map.get(boss_key, -1)) != max_dist:
			violations.append("Boss 不是最远房: dist=%d max=%d" % [int(dist_map.get(boss_key, -1)), max_dist])
	var main_path: Array = GameState.world.get("mainPath", [])
	var main_ok := main_path.size() >= 2 and String(main_path[0]) == start_key and String(main_path[main_path.size() - 1]) == boss_key
	for i in range(main_path.size() - 1):
		var ka := str(main_path[i])
		var kb := str(main_path[i + 1])
		if not rooms.has(ka) or not rooms.has(kb):
			main_ok = false
			break
		var ra: Dictionary = rooms[ka]
		var rb: Dictionary = rooms[kb]
		var found_edge := false
		for dname in DungeonGenerator.DIRS.keys():
			var np4: Vector2i = Vector2i(int(ra["gx"]), int(ra["gy"])) + DungeonGenerator.DIRS[dname]
			if DungeonGenerator.key(np4.x, np4.y) == kb and bool((ra.get("doors", {}) as Dictionary).get(dname, false)) \
					and bool((rb.get("doors", {}) as Dictionary).get(DungeonGenerator.OPPOSITE[dname], false)):
				found_edge = true
				break
		if not found_edge:
			main_ok = false
			break
	if not main_ok:
		violations.append("mainPath 不是合法的起点→Boss 门路径")
	var challenge_on_main := false
	for rk3 in keys_in_order:
		if str((rooms[rk3] as Dictionary).get("type", "")) == "challenge" and main_path.has(rk3):
			challenge_on_main = true
			violations.append("挑战房位于起点→Boss 主干: %s" % rk3)
	# 宝藏/商店必须优先落在死路。
	for dead_type in ["treasure", "shop"]:
		for rk4 in keys_in_order:
			var rr4: Dictionary = rooms[rk4]
			if str(rr4.get("type", "")) != dead_type:
				continue
			var deg := 0
			for dname in DungeonGenerator.DIRS.keys():
				if bool((rr4.get("doors", {}) as Dictionary).get(dname, false)):
					deg += 1
			if deg != 1:
				violations.append("%s 未落在死路: degree=%d key=%s" % [dead_type, deg, rk4])
	# 隐藏房：贴邻 ≥2 间非隐藏普通房 + 可爆破门候选元数据一致。
	var secret_key := ""
	for rk5 in keys_in_order:
		if str((rooms[rk5] as Dictionary).get("type", "")) == "secret":
			secret_key = str(rk5)
			break
	var hidden_adj_normal := 0
	if secret_key.is_empty():
		violations.append("缺少隐藏房")
	else:
		var sr: Dictionary = rooms[secret_key]
		if not bool(sr.get("hiddenFromMap", false)):
			violations.append("隐藏房初始 hiddenFromMap 应为 true")
		for dname in DungeonGenerator.DIRS.keys():
			var np5: Vector2i = Vector2i(int(sr["gx"]), int(sr["gy"])) + DungeonGenerator.DIRS[dname]
			var nk5 := DungeonGenerator.key(np5.x, np5.y)
			if rooms.has(nk5) and str((rooms[nk5] as Dictionary).get("type", "")) == "combat":
				hidden_adj_normal += 1
		if hidden_adj_normal < RoomRules.SECRET_MIN_NORMAL_NEIGHBORS:
			violations.append("隐藏房邻接普通房不足: %d < %d" % [hidden_adj_normal, RoomRules.SECRET_MIN_NORMAL_NEIGHBORS])
		var sc: Dictionary = GameState.world.get("secretCandidate", {})
		if sc.is_empty():
			violations.append("隐藏房缺少可爆破门候选")
		else:
			var from_key := str(sc.get("from", ""))
			var to_key := str(sc.get("to", ""))
			var sdir := str(sc.get("dir", ""))
			var to_dir := str(sc.get("toDir", ""))
			if not rooms.has(from_key) or not rooms.has(to_key) or to_key != secret_key:
				violations.append("隐藏门候选房间 key 非法: %s -> %s" % [from_key, to_key])
			elif DungeonGenerator.OPPOSITE.get(sdir, "") != to_dir or not DungeonGenerator.DIRS.has(sdir):
				violations.append("隐藏门候选方向非法: %s/%s" % [sdir, to_dir])
			else:
				var fr: Dictionary = rooms[from_key]
				if str(fr.get("type", "")) != "combat":
					violations.append("隐藏门候选 from 不是普通房: %s" % from_key)
				# P6.3 真隐藏房：初始两侧门均关闭（墙体），炸弹命中任意锚点裂纹门格才会开门。
				for dc_x in DungeonGenerator.DIRS.keys():
					if bool((sr.get("doors", {}) as Dictionary).get(dc_x, false)):
						violations.append("隐藏房初始不应有门")
						break
				if bool((fr.get("doors", {}) as Dictionary).get(sdir, false)):
					violations.append("隐藏门候选锚点门初始不应开启")
				var sentries: Array = sc.get("entries", [])
				if sentries.size() < RoomRules.SECRET_MIN_NORMAL_NEIGHBORS:
					violations.append("隐藏门候选 entries 数量不足")
				for raw_se in sentries:
					if not (raw_se is Dictionary):
						violations.append("隐藏门 entries 项非法")
						continue
					var se: Dictionary = raw_se
					var se_from := String(se.get("from", ""))
					var se_dir := String(se.get("dir", ""))
					var se_tdir := String(se.get("toDir", ""))
					if not rooms.has(se_from) or str((rooms[se_from] as Dictionary).get("type", "")) != "combat":
						violations.append("隐藏门 entries from 非法: %s" % se_from)
						continue
					var se_fr: Dictionary = rooms[se_from]
					if DungeonGenerator.OPPOSITE.get(se_dir, "") != se_tdir or not DungeonGenerator.DIRS.has(se_dir):
						violations.append("隐藏门 entries 方向非法: %s/%s" % [se_dir, se_tdir])
						continue
					if bool((se_fr.get("doors", {}) as Dictionary).get(se_dir, false)):
						violations.append("隐藏门 entries 锚点门初始不应开启: %s" % se_from)
					var se_fc: Vector2i = DungeonGenerator.door_cell(se_fr, se_dir)
					var se_tc: Vector2i = DungeonGenerator.door_cell(sr, se_tdir)
					var se_f_arr: Array = se.get("fromCell", [])
					var se_t_arr: Array = se.get("toCell", [])
					if se_f_arr.size() != 2 or int(se_f_arr[0]) != se_fc.x or int(se_f_arr[1]) != se_fc.y \
							or se_t_arr.size() != 2 or int(se_t_arr[0]) != se_tc.x or int(se_t_arr[1]) != se_tc.y:
						violations.append("隐藏门 entries 门格坐标不一致: %s" % se_from)
				var anchors: Array = sc.get("anchors", [])
				if anchors.size() < RoomRules.SECRET_MIN_NORMAL_NEIGHBORS:
					violations.append("隐藏门候选 anchors 数量不足")
				for ak in anchors:
					var ak_s := str(ak)
					if not rooms.has(ak_s) or str((rooms[ak_s] as Dictionary).get("type", "")) != "combat":
						violations.append("隐藏门锚点不是普通房: %s" % ak_s)
	if str(GameState.world.get("bossEncounter", "")) != Floors.encounter_for(floor_n):
		violations.append("bossEncounter 与 Floors 表不一致: %s" % str(GameState.world.get("bossEncounter", "")))
	if str(GameState.world.get("code", "")) != Floors.code_for(floor_n):
		violations.append("world.code 与 Floors 表不一致: %s" % str(GameState.world.get("code", "")))
	return {
		"floor": floor_n, "target": target, "rooms": rooms.size(), "branchExtra": branch_count,
		"branchKeys": [], "branchRooms": [],
		"finalized": finalized_ok, "finalizedMissing": finalized_missing,
		"code": str(GameState.world.get("code", "")),
		"bossKey": boss_key, "bossEncounter": str(GameState.world.get("bossEncounter", "")),
		"secretFallback": str(GameState.world.get("secretFallback", "")),
		"generationFallbacks": ((GameState.world.get("generation", {}) as Dictionary).get("fallbacks", []) as Array).duplicate(),
		"hiddenAdjacentNormal": hidden_adj_normal, "challengeOnMain": challenge_on_main,
		"types": types, "sizes": sizes, "violations": violations,
	}

static func _run_generation_audit(main: Node, opts: Dictionary) -> int:
	var seed_info := _parse_seeds(opts)
	if not str(seed_info["error"]).is_empty():
		printerr("[audit] %s" % str(seed_info["error"]))
		return 2
	var seeds: Array = seed_info["seeds"]
	var out_path := _opt_str(opts, "out", "")
	var out_file: FileAccess = null
	if not out_path.is_empty():
		out_path = _abs(out_path)
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		out_file = FileAccess.open(out_path, FileAccess.WRITE)
		if out_file == null:
			printerr("[audit] 无法写入输出文件: %s" % out_path)
			return 2
	var cfg := _default_cfg("fixture:none")
	var totals := {"seeds": 0, "floors": 0, "branchFloors": 0, "branchAnomalies": 0, "violations": 0, "secretFallbacks": 0, "tiny15x9": 0, "minW": 99, "minH": 99}
	for seed_raw in seeds:
		var seed := int(seed_raw)
		main.start_run_explicit("duoduo", seed, cfg, false)
		var floors: Array = []
		for fl in range(1, Config.MAX_FLOOR + 1):
			if GameState.floor != fl:
				break
			var af := _audit_floor(fl)
			floors.append(af)
			totals["floors"] = int(totals["floors"]) + 1
			if int(af["branchExtra"]) > 0:
				totals["branchFloors"] = int(totals["branchFloors"]) + 1
			if not str(af.get("secretFallback", "")).is_empty():
				totals["secretFallbacks"] = int(totals["secretFallbacks"]) + 1
			totals["violations"] = int(totals["violations"]) + (af["violations"] as Array).size()
			for sk in (af["sizes"] as Dictionary).keys():
				var parts := str(sk).split("x")
				var w := int(parts[0])
				var h := int(parts[1])
				totals["minW"] = mini(int(totals["minW"]), w)
				totals["minH"] = mini(int(totals["minH"]), h)
				if w == 15 and h == 9:
					totals["tiny15x9"] = int(totals["tiny15x9"]) + int(af["sizes"][sk])
			if fl < Config.MAX_FLOOR:
				GameState.goto_next_floor()
				main._sync_world()
		totals["seeds"] = int(totals["seeds"]) + 1
		var row := {"schemaVersion": "generation-audit-v2", "seed": seed, "floors": floors}
		var line := JSON.stringify(row, "", true, true)
		if out_file != null:
			out_file.store_line(line)
		else:
			print(line)
	if out_file != null:
		out_file.close()
	if not opts.has("quiet"):
		printerr("[audit] seeds=%d floors=%d branchFloors=%d branchAnomalies=%d secretFallbacks=%d violations=%d tiny15x9=%d minSize=%dx%d" % [
			int(totals["seeds"]), int(totals["floors"]), int(totals["branchFloors"]),
			int(totals["branchAnomalies"]), int(totals["secretFallbacks"]), int(totals["violations"]), int(totals["tiny15x9"]),
			int(totals["minW"]), int(totals["minH"])])
		if not out_path.is_empty():
			printerr("[audit] out=%s" % _rel_display(out_path))
	return 0
