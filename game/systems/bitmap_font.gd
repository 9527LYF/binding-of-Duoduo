class_name BitmapFont
## 文本绘制：中文/ASCII 统一使用 Fusion Pixel 12px 像素字体（原生 12px 整数倍：12/24/36/48），
## 关闭抗锯齿/子像素，保证像素硬边与中文可读性；5x7 位图字模保留为字体缺失时的回退。
## 字体来源与许可见 assets/font/NOTICE.md。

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
	if _cn_font != null:
		for pl in _cn_font.get_property_list():
			var prop := String(pl.get("name", ""))
			if prop == "antialiasing":
				_cn_font.set(prop, TextServer.FONT_ANTIALIASING_NONE)
			elif prop == "hinting":
				_cn_font.set(prop, TextServer.HINTING_NONE)
			elif prop == "subpixel_positioning":
				_cn_font.set(prop, TextServer.SUBPIXEL_POSITIONING_DISABLED)
			elif prop == "multichannel_signed_distance_field":
				_cn_font.set(prop, false)
			elif prop == "force_autohinter":
				_cn_font.set(prop, false)

## 12px 原生字号的整数倍；小字统一 12px，避免 8px 缩小导致糊/丢笔画。
static func _font_size(scale: float) -> int:
	var mult := maxi(1, int(round(7.0 * scale / 12.0)))
	return 12 * mult

static func is_ascii(text: String) -> bool:
	for i in range(text.length()):
		if text.unicode_at(i) > 127:
			return false
	return true

static func _char_width(ch: String, scale: float) -> float:
	if _cn_font != null:
		return _cn_font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(scale)).x
	var up := ch.to_upper()
	if _textures.has(up):
		return 6.0 * scale
	return 6.0 * scale

static func text_width(text: String, scale: float) -> float:
	_ensure()
	if text.is_empty():
		return 0.0
	if _cn_font != null:
		return _cn_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(scale)).x
	var w := 0.0
	for i in range(text.length()):
		w += _char_width(text.substr(i, 1), scale)
	return maxf(0.0, w - scale)

static func draw_text(ci: CanvasItem, text: String, x: float, y: float,
		scale: float, color: Color, center: bool = false) -> void:
	_ensure()
	if text.is_empty():
		return
	var w := text_width(text, scale)
	var px := roundf(x - w * 0.5 if center else x)
	var py := roundf(y)
	if _cn_font != null:
		var fs := _font_size(scale)
		var baseline := roundf(py + float(fs) * 0.86)
		ci.draw_string(_cn_font, Vector2(px, baseline), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
		return
	# 回退：5x7 ASCII 位图字模
	var px2 := px
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		var up := ch.to_upper()
		if _textures.has(up):
			ci.draw_texture_rect(_textures[up],
				Rect2(px2, py, 6.0 * scale, 8.0 * scale), false, color)
		px2 += 6.0 * scale

static func draw_outline(ci: CanvasItem, text: String, x: float, y: float,
		scale: float, color: Color, center: bool = false) -> void:
	draw_text(ci, text, x - scale, y, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x + scale, y, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x, y - scale, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x, y + scale, scale, Color(0.13, 0.10, 0.11), center)
	draw_text(ci, text, x, y, scale, color, center)
