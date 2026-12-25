class_name SettingsStore
## 玩家设置（音量/震动/全屏/测试模式/新手引导）持久化到 user://settings.json。
## 纯表现/输入偏好：不进入 run_config、快照或摘要，不影响 CLI 仿真与回放。

const SCHEMA := 1
const QUALITY_NAMES := ["low", "medium", "high"]
const DEFAULTS := {
	"master": 1.0, "music": 1.0, "sfx": 1.0, "quality": "high",
	"shake": true, "fullscreen": false, "testmode": true,
	"tutorialSeen": false,
}

static var base_dir: String = "user://"
static var _current: Dictionary = {}
static var _loaded: bool = false

static func set_base_dir(path: String) -> void:
	base_dir = path if path.ends_with("/") else path + "/"
	_loaded = false

static func reset_base_dir() -> void:
	base_dir = "user://"
	_loaded = false

static func _path() -> String:
	return base_dir + "settings.json"

static func defaults() -> Dictionary:
	return DEFAULTS.duplicate(true)

static func _norm_quality(v: String) -> String:
	var q := v.to_lower()
	if q == "low" or q == "medium" or q == "high":
		return q
	return "high"

static func _normalize(raw: Dictionary) -> Dictionary:
	var out := defaults()
	for k in out.keys():
		if not raw.has(k):
			continue
		match String(k):
			"master", "music", "sfx":
				out[k] = clampf(float(raw[k]), 0.0, 1.0)
			"quality":
				out[k] = _norm_quality(String(raw[k]))
			_:
				out[k] = bool(raw[k])
	return out

static func load_settings() -> Dictionary:
	var out := defaults()
	if FileAccess.file_exists(_path()):
		var f := FileAccess.open(_path(), FileAccess.READ)
		if f != null:
			var txt := f.get_as_text()
			f.close()
			var j := JSON.new()
			if j.parse(txt) == OK and j.data is Dictionary:
				out = _normalize(j.data as Dictionary)
	_current = out
	_loaded = true
	return out.duplicate(true)

static func current() -> Dictionary:
	if not _loaded:
		return load_settings()
	return _current.duplicate(true)

static func reload_settings() -> Dictionary:
	return load_settings()

static func _save(d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(base_dir)
	var tmp := _path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "  ", false, true) + "\n")
	f.close()
	var err := DirAccess.rename_absolute(tmp, _path())
	if err != OK:
		if FileAccess.file_exists(_path()):
			DirAccess.remove_absolute(_path())
		DirAccess.rename_absolute(tmp, _path())

static func set_value(key: String, value: Variant) -> Dictionary:
	var d := current()
	if not d.has(key):
		return d
	match String(key):
		"master", "music", "sfx":
			d[key] = clampf(float(value), 0.0, 1.0)
		"quality":
			d[key] = _norm_quality(String(value))
		_:
			d[key] = bool(value)
	_current = d
	_save(d)
	apply_current()
	return d.duplicate(true)

static func toggle_bool(key: String) -> Dictionary:
	var d := current()
	if not d.has(key):
		return d
	return set_value(key, not bool(d.get(key, false)))

static func adjust_volume(key: String, delta: float) -> Dictionary:
	var d := current()
	if not d.has(key):
		return d
	return set_value(key, clampf(snappedf(float(d[key]) + delta, 0.1), 0.0, 1.0))

## 将设置应用到表现层：音量、震动、全屏。
static func apply_current() -> void:
	var d := current()
	if Engine.has_singleton("AudioDirector") or true:
		var tree := Engine.get_main_loop()
		if tree is SceneTree and (tree as SceneTree).root.has_node("AudioDirector"):
			var ad: Node = (tree as SceneTree).root.get_node("AudioDirector")
			if ad.has_method("set_volumes"):
				ad.call("set_volumes", float(d["master"]), float(d["music"]), float(d["sfx"]))
	_apply_fullscreen(bool(d["fullscreen"]))

static func _apply_fullscreen(on: bool) -> void:
	if OS.has_feature("headless") or OS.has_feature("web"):
		return
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.window_get_mode()
	if on:
		if want != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if want == DisplayServer.WINDOW_MODE_FULLSCREEN or want == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

static func quality() -> String:
	return _norm_quality(String(current().get("quality", "high")))

## 0=low 1=medium 2=high
static func quality_level() -> int:
	var q := quality()
	return 0 if q == "low" else (1 if q == "medium" else 2)

static func cycle_quality(dir: int) -> Dictionary:
	var idx := int(posmod(quality_level() + dir, 3))
	return set_value("quality", QUALITY_NAMES[idx])

static func shake_enabled() -> bool:
	return bool(current().get("shake", true))

static func test_mode_enabled() -> bool:
	return bool(current().get("testmode", true))

static func tutorial_seen() -> bool:
	return bool(current().get("tutorialSeen", false))
