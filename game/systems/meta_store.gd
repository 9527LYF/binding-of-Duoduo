class_name MetaStore
## P3-D 本地档案/历史/解锁。只由 LIVE 流程调用；CLI 仿真与回放不读取/写入实时档案。
## 原子写：写 .tmp 后 rename；损坏 JSON 备份为 .corrupt 并回到默认值。

const PROFILE_SCHEMA := 1
const HISTORY_SCHEMA := 1
const HISTORY_LIMIT := 50
const LOCKED := {"turret": "unlock_win", "lullaby": "unlock_runs", "coil": "unlock_items",
	"sprayfan": "unlock_wins_3", "blastpowder": "unlock_endings_2", "soulpact": "unlock_runs_6"}
const BASE_CHARACTERS := ["duoduo", "landou", "juanjuan"]

static var base_dir: String = "user://"

static func set_base_dir(path: String) -> void:
	base_dir = path if path.ends_with("/") else path + "/"

static func reset_base_dir() -> void:
	base_dir = "user://"

static func _profile_path() -> String:
	return base_dir + "profile.json"

static func _history_path() -> String:
	return base_dir + "run_history.json"

static func _str_array(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			var s := str(x)
			if not s.is_empty() and not out.has(s):
				out.append(s)
	out.sort()
	return out

static func _locked_ids() -> Array:
	var out: Array = LOCKED.keys()
	out.sort()
	return out

static func default_unlocked_items() -> Array:
	var locked := _locked_ids()
	var out: Array = []
	for id in Items.all_ids():
		if not locked.has(String(id)):
			out.append(String(id))
	out.sort()
	return out

static func default_profile() -> Dictionary:
	return {
		"schema": PROFILE_SCHEMA,
		"discoveredItems": [], "discoveredEnemies": [], "discoveredRooms": [],
		"endings": [], "bestChallenges": {}, "unlockedItems": default_unlocked_items(),
		"unlockedCharacters": BASE_CHARACTERS.duplicate(),
		"runs": 0, "wins": 0,
	}

static func _normalize_profile(raw: Dictionary) -> Dictionary:
	var p: Dictionary = default_profile()
	p["schema"] = int(raw.get("schema", PROFILE_SCHEMA))
	for key in ["discoveredItems", "discoveredEnemies", "discoveredRooms", "endings"]:
		p[key] = _str_array(raw.get(key, []))
	if raw.get("bestChallenges") is Dictionary:
		p["bestChallenges"] = (raw["bestChallenges"] as Dictionary).duplicate(true)
	if raw.get("unlockedItems") is Array:
		var unlocked := _str_array(raw["unlockedItems"])
		for id in default_unlocked_items():
			if not unlocked.has(String(id)):
				unlocked.append(String(id))
		unlocked.sort()
		p["unlockedItems"] = unlocked
	if raw.get("unlockedCharacters") is Array:
		var chars := _str_array(raw["unlockedCharacters"])
		for cid in BASE_CHARACTERS:
			if not chars.has(String(cid)):
				chars.append(String(cid))
		chars.sort()
		p["unlockedCharacters"] = chars
	p["runs"] = int(raw.get("runs", 0))
	p["wins"] = int(raw.get("wins", 0))
	return p

## 解锁条件与进度（只读；供档案页展示）。
## returns: [{kind, id, name, desc, progress, done}]
static func unlock_hints(profile: Dictionary) -> Array:
	var runs := int(profile.get("runs", 0))
	var wins := int(profile.get("wins", 0))
	var discovered := _str_array(profile.get("discoveredItems", []))
	var unlocked := _str_array(profile.get("unlockedItems", default_unlocked_items()))
	var chars := _str_array(profile.get("unlockedCharacters", BASE_CHARACTERS))
	var endings := _str_array(profile.get("endings", []))
	var hints: Array = [
		{"kind": "mode", "id": "deep", "name": "深层模式", "desc": "通关任意结局 1 次解锁（标题 7 切换）",
			"progress": "%d/1" % mini(wins, 1), "done": wins >= 1},
		{"kind": "character", "id": "tangtang", "name": "隐藏角色 · 阳阴",
			"desc": "通关任意结局 1 次解锁", "progress": "%d/1" % mini(wins, 1), "done": chars.has("tangtang") or wins >= 1},
		{"kind": "item", "id": "turret", "name": "泡塔", "desc": "通关任意结局 1 次解锁",
			"progress": "%d/1" % mini(wins, 1), "done": unlocked.has("turret") or wins >= 1},
		{"kind": "item", "id": "lullaby", "name": "安眠铃", "desc": "完成 3 局游戏解锁",
			"progress": "%d/3" % mini(runs, 3), "done": unlocked.has("lullaby") or runs >= 3},
		{"kind": "item", "id": "coil", "name": "连锁线圈", "desc": "图鉴发现 12 件道具解锁",
			"progress": "%d/12" % mini(discovered.size(), 12), "done": unlocked.has("coil") or discovered.size() >= 12},
		{"kind": "item", "id": "sprayfan", "name": "泥扇", "desc": "通关任意结局 3 次解锁",
			"progress": "%d/3" % mini(wins, 3), "done": unlocked.has("sprayfan") or wins >= 3},
		{"kind": "item", "id": "blastpowder", "name": "火药桶", "desc": "达成 2 个不同结局解锁",
			"progress": "%d/2" % mini(endings.size(), 2), "done": unlocked.has("blastpowder") or endings.size() >= 2},
		{"kind": "item", "id": "soulpact", "name": "魂契", "desc": "完成 6 局游戏解锁",
			"progress": "%d/6" % mini(runs, 6), "done": unlocked.has("soulpact") or runs >= 6},
	]
	return hints

static func evaluate_unlocks(profile: Dictionary) -> Dictionary:
	var unlocked := _str_array(profile.get("unlockedItems", default_unlocked_items()))
	for id in default_unlocked_items():
		if not unlocked.has(String(id)):
			unlocked.append(String(id))
	var discovered := _str_array(profile.get("discoveredItems", []))
	var endings := _str_array(profile.get("endings", []))
	if int(profile.get("wins", 0)) >= 1 and not unlocked.has("turret"):
		unlocked.append("turret")
	if int(profile.get("runs", 0)) >= 3 and not unlocked.has("lullaby"):
		unlocked.append("lullaby")
	if discovered.size() >= 12 and not unlocked.has("coil"):
		unlocked.append("coil")
	if int(profile.get("wins", 0)) >= 3 and not unlocked.has("sprayfan"):
		unlocked.append("sprayfan")
	if endings.size() >= 2 and not unlocked.has("blastpowder"):
		unlocked.append("blastpowder")
	if int(profile.get("runs", 0)) >= 6 and not unlocked.has("soulpact"):
		unlocked.append("soulpact")
	unlocked.sort()
	profile["unlockedItems"] = unlocked
	var chars := _str_array(profile.get("unlockedCharacters", BASE_CHARACTERS))
	for cid in BASE_CHARACTERS:
		if not chars.has(String(cid)):
			chars.append(String(cid))
	if int(profile.get("wins", 0)) >= 1 and not chars.has("tangtang"):
		chars.append("tangtang")
	chars.sort()
	profile["unlockedCharacters"] = chars
	return profile

static func _backup_corrupt(path: String) -> void:
	var backup := path + ".corrupt"
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	DirAccess.rename_absolute(path, backup)

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "missing": true, "data": {}}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "missing": false, "data": {}}
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK or not (j.data is Dictionary):
		_backup_corrupt(path)
		return {"ok": false, "missing": false, "corrupt": true, "data": {}}
	return {"ok": true, "missing": false, "data": j.data}

static func _write_json_atomic(path: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(base_dir)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  ", false, true) + "\n")
	f.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	return err == OK

static func load_profile() -> Dictionary:
	var r := _read_json(_profile_path())
	if bool(r.get("missing", false)):
		return default_profile()
	if not bool(r.get("ok", false)):
		return default_profile()
	return _normalize_profile(r["data"] as Dictionary)

static func save_profile(profile: Dictionary) -> bool:
	return _write_json_atomic(_profile_path(), profile)

static func hash_for(ids: Array) -> String:
	var sorted := _str_array(ids)
	return "unlock-v1:" + ",".join(sorted).sha256_text()

static func unlocked_items(profile: Dictionary) -> Array:
	return _str_array(profile.get("unlockedItems", default_unlocked_items()))

static func unlocked_characters(profile: Dictionary) -> Array:
	var out := _str_array(profile.get("unlockedCharacters", BASE_CHARACTERS))
	for cid in BASE_CHARACTERS:
		if not out.has(String(cid)):
			out.append(String(cid))
	out.sort()
	return out

static func default_history() -> Dictionary:
	return {"schema": HISTORY_SCHEMA, "runs": []}

static func load_history() -> Dictionary:
	var r := _read_json(_history_path())
	if bool(r.get("missing", false)):
		return default_history()
	if not bool(r.get("ok", false)):
		return default_history()
	var d: Dictionary = r["data"]
	var runs: Array = []
	if d.get("runs") is Array:
		runs = (d["runs"] as Array).duplicate(true)
	return {"schema": int(d.get("schema", HISTORY_SCHEMA)), "runs": runs}

static func append_history(entry: Dictionary) -> Dictionary:
	var h := load_history()
	var runs: Array = h.get("runs", [])
	runs.append(entry.duplicate(true))
	while runs.size() > HISTORY_LIMIT:
		runs.pop_front()
	h["runs"] = runs
	_write_json_atomic(_history_path(), h)
	return h

static func clear_history() -> void:
	_write_json_atomic(_history_path(), default_history())

static func record_run(entry: Dictionary) -> Dictionary:
	var profile := load_profile()
	profile["runs"] = int(profile.get("runs", 0)) + 1
	if String(entry.get("result", "")) == "victory":
		profile["wins"] = int(profile.get("wins", 0)) + 1
	for key in ["items", "enemies", "rooms"]:
		var field: String = {"items": "discoveredItems", "enemies": "discoveredEnemies", "rooms": "discoveredRooms"}[key]
		var arr: Array = profile.get(field, [])
		for v in (entry.get(key, []) as Array):
			if not arr.has(str(v)):
				arr.append(str(v))
		arr.sort()
		profile[field] = arr
	var ending := String(entry.get("ending", ""))
	if not ending.is_empty() and ending != "death" and ending != "timeout" and not (profile["endings"] as Array).has(ending):
		(profile["endings"] as Array).append(ending)
		(profile["endings"] as Array).sort()
	var ch := String(entry.get("challenge", ""))
	if not ch.is_empty():
		var best: Dictionary = profile.get("bestChallenges", {})
		var cur: Dictionary = best.get(ch, {})
		var wins := int(cur.get("wins", 0)) + (1 if String(entry.get("result", "")) == "victory" else 0)
		var runs := int(cur.get("runs", 0)) + 1
		best[ch] = {"wins": wins, "runs": runs,
			"bestFloor": maxi(int(cur.get("bestFloor", 0)), int(entry.get("floor", 0))),
			"bestTicks": mini(int(cur.get("bestTicks", 999999999)), int(entry.get("ticks", 0)))}
		profile["bestChallenges"] = best
	profile = evaluate_unlocks(profile)
	save_profile(profile)
	append_history(entry)
	return profile
