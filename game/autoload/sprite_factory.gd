extends Node
## 像素纹理缓存：默认加载精修覆盖包 sprites_hd，缺失时回退到基线 sprites。
## 基线为项目内程序化像素资产；精修包由 qa/tools/refine_sprites.mjs 生成，保持轮廓与尺寸不变。

const BASE_DIR := "res://assets/sprites/"
const HD_DIR := "res://assets/sprites_hd/"
var _dir := BASE_DIR
var _index: Dictionary = {}
var _cache: Dictionary = {}

func _ready() -> void:
	if Config.QUALITY_ENABLED and Config.QUALITY_HD_SPRITES:
		var hd := FileAccess.open(HD_DIR + "sprites.json", FileAccess.READ)
		if hd != null:
			hd.close()
			_dir = HD_DIR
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

func has_tex(key: String) -> bool:
	return _index.has(key)

func tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	if not _index.has(key):
		return null
	var entry: Dictionary = _index[key]
	var res: Resource = load(_dir + String(entry.get("file", "")))
	if res is Texture2D:
		_cache[key] = res
		return res
	return null

## 两帧精灵：frame("hero", 0) -> hero_0
func frame(key: String, i: int) -> Texture2D:
	return tex("%s_%d" % [key, i])

func size_of(key: String) -> Vector2:
	if not _index.has(key):
		return Vector2.ZERO
	var entry: Dictionary = _index[key]
	return Vector2(float(entry.get("w", 0)), float(entry.get("h", 0)))

func floor_tile(floor_n: int, variant: int) -> Texture2D:
	return tex("floorThemes_%d_floorVars_%d" % [floor_n, int(clampi(variant, 0, 3))])

func floor_wall(floor_n: int) -> Texture2D:
	return tex("floorThemes_%d_wall" % floor_n)

func item_icon(id: String) -> Texture2D:
	return tex("itemIcons_" + id)
