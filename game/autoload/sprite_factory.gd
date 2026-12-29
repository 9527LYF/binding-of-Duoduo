extends Node
## 像素纹理缓存：默认加载精修覆盖包 sprites_hd，缺失时回退到基线 sprites。
## 基线为项目内程序化像素资产；精修包由 qa/tools/refine_sprites.mjs 生成，保持轮廓与尺寸不变。

const BASE_DIR := "res://assets/sprites/"
const HD_DIR := "res://assets/sprites_hd/"
const HD2_DIR := "res://assets/sprites_2x/"
## art_v2 覆盖包（1 美术像素 = 1 逻辑像素，原生高精度重绘；见 docs/art/art-upgrade-plan.md）。
const V2_DIR := "res://assets/art_v2/"
## 九宫格/UI 面板等纯界面贴图（不参与精灵索引的 size_of 查找，直接按 key 取）。
var _dir := BASE_DIR
var _density: int = 1
var _index: Dictionary = {}
var _cache: Dictionary = {}
var _v2_keys: Dictionary = {}

func _ready() -> void:
	if Config.QUALITY_ENABLED and Config.QUALITY_HD_SPRITES:
		if Config.RENDER_DENSITY >= 2 and FileAccess.file_exists(HD2_DIR + "sprites.json"):
			_dir = HD2_DIR
			_density = Config.RENDER_DENSITY
		else:
			var hd := FileAccess.open(HD_DIR + "sprites.json", FileAccess.READ)
			if hd != null:
				hd.close()
				_dir = HD_DIR
				_density = 1
	var f := FileAccess.open(_dir + "sprites.json", FileAccess.READ)
	if f == null and _dir != BASE_DIR:
		_dir = BASE_DIR
		f = FileAccess.open(_dir + "sprites.json", FileAccess.READ)
	if f == null:
		push_error("SpriteFactory: 缺少 sprites.json，请检查 game/assets 下的精灵索引")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_index = parsed
	_load_v2_overlay()

## 把 art_v2 覆盖包合入索引：同键覆盖旧包，未覆盖的键继续回落旧包（渐进推广）。
## 条目可带 "d"（逻辑尺寸除数，size_of = w/d）；由 tex() 按 "path" 直接加载。
func _load_v2_overlay() -> void:
	_v2_keys.clear()
	var f := FileAccess.open(V2_DIR + "manifest.json", FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	for k in parsed.keys():
		if String(k).begins_with("_"):
			continue
		var entry: Variant = parsed[k]
		if not (entry is Dictionary) or not entry.has("file"):
			continue
		var e: Dictionary = entry.duplicate()
		e["path"] = V2_DIR + String(e["file"])
		_index[String(k)] = e
		_v2_keys[String(k)] = true

func has_v2(key: String) -> bool:
	return _v2_keys.has(key)

func has_art_v2() -> bool:
	return not _v2_keys.is_empty()

func has_tex(key: String) -> bool:
	return _index.has(key)

func tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	if not _index.has(key):
		return null
	var entry: Dictionary = _index[key]
	var res: Resource = load(String(entry.get("path", _dir + String(entry.get("file", "")))))
	if res is Texture2D:
		_cache[key] = res
		return res
	return null

## 两帧精灵：frame("hero", 0) -> hero_0
func frame(key: String, i: int) -> Texture2D:
	return tex("%s_%d" % [key, i])

## 返回逻辑尺寸（世界/UI 逻辑像素）；2× 资产包物理尺寸是逻辑尺寸的 RENDER_DENSITY 倍。
func size_of(key: String) -> Vector2:
	if not _index.has(key):
		return Vector2.ZERO
	var entry: Dictionary = _index[key]
	var div := float(entry.get("d", _density))
	if div <= 0.0:
		div = float(_density)
	return Vector2(float(entry.get("w", 0)) / div, float(entry.get("h", 0)) / div)

func pixel_size_of(key: String) -> Vector2:
	if not _index.has(key):
		return Vector2.ZERO
	var entry: Dictionary = _index[key]
	return Vector2(float(entry.get("w", 0)), float(entry.get("h", 0)))

func density() -> int:
	return _density

func uses_2x() -> bool:
	return _density >= 2 and _dir == HD2_DIR

func floor_tile(floor_n: int, variant: int) -> Texture2D:
	return tex("floorThemes_%d_floorVars_%d" % [floor_n, int(clampi(variant, 0, 3))])

func floor_wall(floor_n: int) -> Texture2D:
	return tex("floorThemes_%d_wall" % floor_n)

func item_icon(id: String) -> Texture2D:
	return tex("itemIcons_" + id)
