extends RefCounted
## 失败现场包（P1-7）：统一目录 qa/reports/failures/<case>-<seed>-<build>-<timestamp>/
## 包含 meta.json / replay.json / snapshot.json / digest.json / log.txt / report.md。
## 时间只用于目录名与 meta.generatedAt，不进入回放/摘要内容。

const Digest = preload("res://systems/digest.gd")

static func default_failure_dir() -> String:
	var root := ProjectSettings.globalize_path("res://")
	return root.path_join("../qa/reports/failures").simplify_path()

static func _safe_part(s: String, fallback: String) -> String:
	var out := ""
	for ch in s:
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-" or ch == ".":
			out += ch
		else:
			out += "-"
	out = out.strip_edges()
	while out.begins_with("-") or out.begins_with("."):
		out = out.substr(1)
	while out.ends_with("-") or out.ends_with("."):
		out = out.substr(0, out.length() - 1)
	if out.is_empty():
		out = fallback
	return out.substr(0, 48)

static func _truncate_log(text: String, max_chars: int = 64000) -> String:
	if text.length() <= max_chars:
		return text
	var head := max_chars / 2
	var tail := max_chars - head
	return text.substr(0, head) + "\n...[log truncated: kept head+tail %d chars of %d]...\n" % [max_chars, text.length()] + text.substr(text.length() - tail)

static func write_bundle(failure_dir: String, case_id: String, seed: int, build_id: String,
		meta: Dictionary, replay_data: Variant, snapshot: Variant, digest_info: Dictionary,
		log_text: String, report_md: String) -> String:
	var base := failure_dir.strip_edges()
	if base.is_empty():
		base = default_failure_dir()
	var repo_root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var now := Time.get_datetime_string_from_system(true)
	var unix := Time.get_unix_time_from_system()
	var ms := int(round((unix - floor(unix)) * 1000.0))
	var stamp := _safe_part(now.replace(":", "").replace("-", "").replace("T", "-"), "time") + "-%03d" % ms
	var dir_name := "%s-%d-%s-%s" % [_safe_part(case_id, "case"), seed, _safe_part(build_id, "local"), stamp]
	var bundle_dir := base.path_join(dir_name)
	DirAccess.make_dir_recursive_absolute(bundle_dir)
	var bundle_rel := bundle_dir
	if bundle_dir.begins_with(repo_root + "/") or bundle_dir.begins_with(repo_root + "\\"):
		bundle_rel = bundle_dir.substr(repo_root.length() + 1).replace("\\", "/")
	report_md = report_md.replace("{BUNDLE_REL}", bundle_rel)

	var meta_out: Dictionary = meta.duplicate(true)
	meta_out["caseId"] = case_id
	meta_out["seed"] = seed
	meta_out["buildId"] = build_id
	meta_out["bundleDir"] = bundle_rel
	meta_out["generatedAt"] = now + "Z"
	meta_out["gameVersion"] = Config.GAME_VERSION
	meta_out["rulesetVersion"] = Config.RULESET_VERSION
	meta_out["contentVersion"] = Config.CONTENT_VERSION
	meta_out["godotVersion"] = str(Engine.get_version_info().get("string", ""))
	meta_out["os"] = OS.get_name()
	meta_out["replayIncluded"] = replay_data is Dictionary and not (replay_data as Dictionary).is_empty()
	meta_out["snapshotIncluded"] = snapshot is Dictionary and not (snapshot as Dictionary).is_empty()
	var mf := FileAccess.open(bundle_dir.path_join("meta.json"), FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(meta_out, "  ", true, true) + "\n")
		mf.close()
	if meta_out["replayIncluded"]:
		var rf := FileAccess.open(bundle_dir.path_join("replay.json"), FileAccess.WRITE)
		if rf != null:
			rf.store_string(JSON.stringify(replay_data, "  ", false, true) + "\n")
			rf.close()
	if meta_out["snapshotIncluded"]:
		var sf := FileAccess.open(bundle_dir.path_join("snapshot.json"), FileAccess.WRITE)
		if sf != null:
			sf.store_string(Digest.canonical_json(snapshot) + "\n")
			sf.close()
	var df := FileAccess.open(bundle_dir.path_join("digest.json"), FileAccess.WRITE)
	if df != null:
		df.store_string(JSON.stringify(digest_info, "  ", true, true) + "\n")
		df.close()
	var lf := FileAccess.open(bundle_dir.path_join("log.txt"), FileAccess.WRITE)
	if lf != null:
		lf.store_string(_truncate_log(log_text))
		lf.close()
	var rp := FileAccess.open(bundle_dir.path_join("report.md"), FileAccess.WRITE)
	if rp != null:
		rp.store_string(report_md)
		rp.close()
	return bundle_dir
