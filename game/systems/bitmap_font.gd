class_name BitmapFont
## ASCII 用项目自带 5x7 位图字模，非 ASCII（中文）使用 Fusion Pixel 12px 开源字体。
## 中文字体来源与许可见 assets/font/NOTICE.md；ASCII 字模在 assets/font/bitmap5x7.json。

const FONT_JSON := "res://assets/font/bitmap5x7.json"
const CN_FONT := "res://assets/font/fusion-pixel-12px-proportional-zh_hans.ttf"

static var _glyphs: Dictionary = {}
static var _textures: Dictionary = {}
static var _cn_font: Font = null
static var _ready := false

static func _ensure() -> void:
	if _ready:
		return
	_ready = true
	var f := FileAccess.open(FONT_JSON, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if parsed is Dictionary:
			_glyphs = parsed
	for k in _glyphs.keys():
		var rows: Array = _glyphs[k]
		var img := Image.create(5, 7, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in range(mini(7, rows.size())):
			var line: String = String(rows[y])
			for x in range(mini(5, line.length())):
				if line.substr(x, 1) == "1":
					img.set_pixel(x, y, Color(1, 1, 1, 1))
		var t := ImageTexture.create_from_image(img)
		_textures[String(k)] = t
	_cn_font = load(CN_FONT)

static func is_ascii(text: String) -> bool:
	for i in range(text.length()):
		if text.unicode_at(i) > 127:
			return false
	return true

static func _char_width(ch: String, scale: float) -> float:
	var up := ch.to_upper()
	if _textures.has(up):
		return 6.0 * scale
	if _cn_font != null:
		return _cn_font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(7.0 * scale)).x
	return 6.0 * scale

static func text_width(text: String, scale: float) -> float:
	_ensure()
	var w := 0.0
	for i in range(text.length()):
		w += _char_width(text.substr(i, 1), scale)
	return maxf(0.0, w - scale)

## 逐字符混排：ASCII 用 5x7 位图字模，中文使用 Fusion Pixel 像素字体
static func draw_text(ci: CanvasItem, text: String, x: float, y: float,
		scale: float, color: Color, center: bool = false) -> void:
	_ensure()
	if text.is_empty():
		return
	var w := text_width(text, scale)
	var px := x - w * 0.5 if center else x
	var font_size := int(7.0 * scale)
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		var up := ch.to_upper()
		if _textures.has(up):
			ci.draw_texture_rect(_textures[up],
				Rect2(px, y, 5.0 * scale, 7.0 * scale), false, color)
		elif _cn_font != null and ch != " ":
			ci.draw_string(_cn_font, Vector2(px, y + 7.0 * scale), ch,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		px += _char_width(ch, scale)

static func draw_outline(ci: CanvasItem, text: String, x: float, y: float,
		scale: float, color: Color, center: bool = false) -> void:
	draw_text(ci, text, x - scale, y, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x + scale, y, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x, y - scale, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x, y + scale, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x, y, scale, color, center)
