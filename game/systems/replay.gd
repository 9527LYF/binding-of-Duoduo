extends RefCounted
## replay-v1 读写与校验（无第三方依赖；完整 JSON Schema 见 qa/replay/replay-v1.schema.json）。
## 回放只认文件内固化配置，不读取实时档案/系统日期；版本不匹配返回 code=3，结构错误返回 code=2。

const Schema := "replay-v2"

static func godot_version() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d.%s.%s.%s" % [
		int(v.get("major", 0)), int(v.get("minor", 0)), int(v.get("patch", 0)),
		str(v.get("status", "")), str(v.get("build", "")), str(v.get("hash", "")).substr(0, 9)]

static func _is_hex_digest(s: Variant) -> bool:
	if not (s is String):
		return false
	var t := str(s)
	if t.length() != 64:
		return false
	for ch in t:
		if not "0123456789abcdef".contains(ch):
			return false
	return true

static func _character_ok(id: String) -> bool:
	for c in Characters.DEFS:
		if str(c["id"]) == id:
			return true
	return false

static func validate(data: Variant) -> Dictionary:
	var errors: Array = []
	var version_mismatches: Array = []
	if not (data is Dictionary):
		return {"code": 2, "ok": false, "versionOk": false, "errors": ["回放根节点必须是对象"], "versionMismatches": []}
	var d: Dictionary = data
	var required_header := [
		"schemaVersion", "gameVersion", "rulesetVersion", "contentVersion", "godotVersion",
		"digestVersion", "snapshotVersion", "tickRate", "seed", "character", "contracts",
		"challenge", "modifiers", "unlockSetHash", "settings", "inputs", "initialDigest",
		"checkpoints", "final",
	]
	for k in required_header:
		if not d.has(k):
			errors.append("缺少头部字段: %s" % k)
	# 版本字段先判：不匹配时明确返回 code=3，不能静默跑出“假不一致”
	var expect_versions := {
		"schemaVersion": Schema,
		"rulesetVersion": Config.RULESET_VERSION,
		"contentVersion": Config.CONTENT_VERSION,
		"digestVersion": "digest-v2",
		"snapshotVersion": "snapshot-v2",
		"godotVersion": godot_version(),
	}
	for k in expect_versions.keys():
		if not d.has(k):
			errors.append("缺少版本字段: %s" % k)
		elif str(d[k]) != str(expect_versions[k]):
			version_mismatches.append({
				"field": str(k), "expected": str(expect_versions[k]), "actual": str(d[k]),
			})
	if d.has("tickRate") and (not (d["tickRate"] is int or d["tickRate"] is float) or int(d["tickRate"]) != Config.TICK_RATE):
		version_mismatches.append({"field": "tickRate", "expected": Config.TICK_RATE, "actual": d["tickRate"]})
	if not version_mismatches.is_empty():
		return {"code": 3, "ok": false, "versionOk": false, "errors": errors, "versionMismatches": version_mismatches}
	if not errors.is_empty():
		return {"code": 2, "ok": false, "versionOk": false, "errors": errors, "versionMismatches": []}
	# 类型与取值校验
	if not d["seed"] is int and not d["seed"] is float:
		errors.append("seed 必须是整数")
	elif int(d["seed"]) < 0:
		errors.append("seed 必须 >= 0")
	if not (d["character"] is String) or not _character_ok(str(d["character"])):
		errors.append("character 不在角色集合中: %s" % str(d["character"]))
	if not (d["contracts"] is Array):
		errors.append("contracts 必须是数组")
	if not (d["challenge"] is String):
		errors.append("challenge 必须是字符串")
	if not (d["modifiers"] is Dictionary):
		errors.append("modifiers 必须是对象")
	if not (d["unlockSetHash"] is String):
		errors.append("unlockSetHash 必须是字符串")
	if not (d["settings"] is Dictionary):
		errors.append("settings 必须是对象")
	if not _is_hex_digest(d["initialDigest"]):
		errors.append("initialDigest 必须是 64 位小写十六进制 SHA-256")
	if not (d["inputs"] is Array):
		errors.append("inputs 必须是数组")
	else:
		var prev_tick := -1
		var seen_tick_action: Dictionary = {}
		var idx := 0
		for raw in d["inputs"]:
			if not (raw is Dictionary):
				errors.append("inputs[%d] 必须是对象" % idx)
				idx += 1
				continue
			var ev: Dictionary = raw
			if not ev.has("tick") or not (ev["tick"] is int or ev["tick"] is float):
				errors.append("inputs[%d].tick 必须是整数" % idx)
			if not ev.has("action") or not (ev["action"] is String) or not Controls.GAMEPLAY_ACTIONS.has(str(ev["action"])):
				errors.append("inputs[%d].action 非法: %s" % [idx, str(ev.get("action", ""))])
			if not ev.has("pressed") or not (ev["pressed"] is bool):
				errors.append("inputs[%d].pressed 必须是布尔值" % idx)
			if ev.has("tick") and (ev["tick"] is int or ev["tick"] is float):
				var t := int(ev["tick"])
				if t < prev_tick:
					errors.append("inputs[%d] 未按 tick 升序排列" % idx)
				prev_tick = t
				var key := "%d|%s" % [t, str(ev.get("action", ""))]
				if seen_tick_action.has(key):
					errors.append("inputs[%d] 同一 tick 重复动作: %s" % [idx, key])
				seen_tick_action[key] = true
			idx += 1
	if not (d["checkpoints"] is Array):
		errors.append("checkpoints 必须是数组")
	else:
		var prev_cp := -1
		var ci := 0
		for raw in d["checkpoints"]:
			if not (raw is Dictionary):
				errors.append("checkpoints[%d] 必须是对象" % ci)
				ci += 1
				continue
			var cp: Dictionary = raw
			if not cp.has("tick") or not (cp["tick"] is int or cp["tick"] is float) or int(cp["tick"]) < 0:
				errors.append("checkpoints[%d].tick 非法" % ci)
			else:
				var t := int(cp["tick"])
				if t <= prev_cp:
					errors.append("checkpoints[%d].tick 必须严格递增" % ci)
				prev_cp = t
			if not cp.has("digest") or not _is_hex_digest(cp["digest"]):
				errors.append("checkpoints[%d].digest 必须是 64 位小写十六进制 SHA-256" % ci)
			ci += 1
	if not (d["final"] is Dictionary):
		errors.append("final 必须是对象")
	else:
		var f: Dictionary = d["final"]
		for k in ["tick", "digest", "result", "floor", "ending"]:
			if not f.has(k):
				errors.append("final 缺少字段: %s" % k)
		if f.has("tick") and (not (f["tick"] is int or f["tick"] is float) or int(f["tick"]) < 0):
			errors.append("final.tick 非法")
		if f.has("digest") and not _is_hex_digest(f["digest"]):
			errors.append("final.digest 必须是 64 位小写十六进制 SHA-256")
		if f.has("result") and not ["victory", "death", "timeout"].has(str(f["result"])):
			errors.append("final.result 非法: %s" % str(f["result"]))
		if f.has("floor") and not (f["floor"] is int or f["floor"] is float):
			errors.append("final.floor 必须是整数")
		if f.has("ending") and not (f["ending"] is String):
			errors.append("final.ending 必须是字符串")
	if d.has("annotations") and not (d["annotations"] is Dictionary):
		errors.append("annotations 必须是对象")
	if not errors.is_empty():
		return {"code": 2, "ok": false, "versionOk": true, "errors": errors, "versionMismatches": []}
	return {"code": 0, "ok": true, "versionOk": true, "errors": [], "versionMismatches": []}

static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "回放文件不存在: %s" % path, "data": null}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "无法读取回放文件: %s" % path, "data": null}
	var txt := f.get_as_text()
	f.close()
	var json := JSON.new()
	var err := json.parse(txt)
	if err != OK:
		return {"ok": false, "error": "JSON 解析失败（line %d: %s）" % [json.get_error_line(), json.get_error_message()], "data": null}
	return {"ok": true, "error": "", "data": json.data}

static func write_file(path_or_empty: String, data: Dictionary) -> Dictionary:
	if path_or_empty.is_empty():
		return {"ok": false, "error": "未指定回放输出路径"}
	var dir := path_or_empty.get_base_dir()
	if not dir.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(path_or_empty, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "无法写入回放文件: %s" % path_or_empty}
	f.store_string(JSON.stringify(data, "  ", false, true) + "\n")
	f.close()
	return {"ok": true, "error": ""}
