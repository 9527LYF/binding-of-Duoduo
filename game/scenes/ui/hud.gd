extends Node2D
## HUD 与全部界面：标题、角色选择、HUD、暂停、死亡/胜利结算与小地图。

## 纯表现：界面脉冲计时（不参与玩法，不进 digest）。
var _last_hp := -1.0
var _last_coins := -1
var _last_bombs := -1
var _last_keys := -1
var _last_items := -1
var _hurt_at := -99.0
var _coin_at := -99.0
## 拾取飞入 HUD 的图标（纯视图状态）与事件横幅。
var _flyers: Array = []
var _toast_icon := ""
var _clear_banner_at := -99.0
var _boss_intro_at := -99.0
var _boss_name := ""
var _boss_phase_at := -99.0
var _boss_dead_at := -99.0
var _rage_full_at := -99.0
## 标题界面背景与灯光贴图（纯表现，首次进入标题时生成）。
var _title_bg: ImageTexture
var _title_glow: ImageTexture
var _title_vignette: ImageTexture
var _title_bg_v3: Texture2D = null

func _radial_tex(n: int, inner: Color, outer: Color) -> ImageTexture:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var c := float(n - 1) * 0.5
	for y in range(n):
		for x in range(n):
			var u: float = clampf(Vector2(x - c, y - c).length() / c, 0.0, 1.0)
			img.set_pixel(x, y, inner.lerp(outer, clampf((u - 0.15) / 0.85, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _build_title_assets() -> void:
	if _title_glow == null:
		_title_glow = _radial_tex(64, Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.0))
	if _title_vignette == null:
		_title_vignette = _radial_tex(96, Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.62))
	if _title_bg != null:
		return
	var cell := Config.TILE * Config.SCALE
	var img := Image.create_empty(Config.CANVAS_W, Config.CANVAS_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.035, 0.032, 0.055))
	var wall_tex := SpriteFactory.floor_wall(1)
	if wall_tex != null:
		var wi: Image = wall_tex.get_image()
		if wi != null:
			if wi.get_format() != Image.FORMAT_RGBA8:
				wi.convert(Image.FORMAT_RGBA8)
			wi = wi.duplicate()
			wi.resize(cell, cell, Image.INTERPOLATE_NEAREST)
			for gy in range(0, 3):
				for gx in range(0, 20):
					img.blit_rect(wi, Rect2i(0, 0, cell, cell), Vector2i(gx * cell, gy * cell))
	var floor_imgs: Array = []
	for v in range(4):
		var ft := SpriteFactory.floor_tile(1, v)
		if ft == null:
			continue
		var fi: Image = ft.get_image()
		if fi == null:
			continue
		if fi.get_format() != Image.FORMAT_RGBA8:
			fi.convert(Image.FORMAT_RGBA8)
		fi = fi.duplicate()
		fi.resize(cell, cell, Image.INTERPOLATE_NEAREST)
		floor_imgs.append(fi)
	if not floor_imgs.is_empty():
		for gy in range(3, 12):
			for gx in range(0, 20):
				var ti: Image = floor_imgs[(gx * 7 + gy * 13) % floor_imgs.size()]
				img.blit_rect(ti, Rect2i(0, 0, cell, cell), Vector2i(gx * cell, gy * cell))
	_title_bg = ImageTexture.create_from_image(img)

func _draw_torch(x: float, y: float) -> void:
	var t := GameState.time
	var fl := 1.0 + 0.06 * sin(t * 11.0 + x * 0.07)
	if _title_glow != null:
		var gr := 96.0 * fl
		draw_texture_rect(_title_glow, Rect2(x - gr, y - 40.0 - gr, gr * 2.0, gr * 2.0),
			false, Color(1.0, 0.56, 0.24, 0.30))
	draw_rect(Rect2(x - 10, y + 4, 20, 5), Color(0.15, 0.11, 0.13))
	draw_rect(Rect2(x - 4, y + 9, 8, 16), Color(0.24, 0.18, 0.16))
	draw_rect(Rect2(x - 8, y + 25, 16, 4), Color(0.13, 0.09, 0.11))
	var f1 := sin(t * 9.0 + x) * 2.0
	var f2 := sin(t * 13.0 + x * 0.3) * 1.5
	var h := 24.0 + f1
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 8, y + 4), Vector2(x + 8, y + 4),
		Vector2(x + 4 + f2, y - h * 0.55), Vector2(x + f1, y - h),
		Vector2(x - 4 + f2 * 0.5, y - h * 0.5),
	]), Color(1.0, 0.48, 0.18, 0.92))
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 4, y + 4), Vector2(x + 4, y + 4),
		Vector2(x + 2, y - h * 0.45), Vector2(x + f1 * 0.4, y - h * 0.68),
		Vector2(x - 2, y - h * 0.35),
	]), Color(1.0, 0.86, 0.46, 0.95))

func _ready() -> void:
	if not EventBus.item_picked.is_connected(_on_item_picked):
		EventBus.item_picked.connect(_on_item_picked)
	if not EventBus.room_entered.is_connected(_on_room_entered):
		EventBus.room_entered.connect(_on_room_entered)
	if not EventBus.room_cleared.is_connected(_on_room_cleared):
		EventBus.room_cleared.connect(_on_room_cleared)
	if not EventBus.boss_phase_changed.is_connected(_on_boss_phase_changed):
		EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	if not EventBus.boss_killed.is_connected(_on_boss_killed):
		EventBus.boss_killed.connect(_on_boss_killed)
	if not EventBus.state_changed.is_connected(_on_state_changed):
		EventBus.state_changed.connect(_on_state_changed)
	if not EventBus.rage_full.is_connected(_on_rage_full):
		EventBus.rage_full.connect(_on_rage_full)

func _on_rage_full() -> void:
	_rage_full_at = GameState.time

func _on_item_picked(id: String) -> void:
	_toast_icon = id

func _on_room_entered(room: Dictionary) -> void:
	if String(room.get("type", "")) != "boss":
		return
	for e in room.get("enemies", []):
		if bool(e.get("dead", false)):
			continue
		if Enemies.is_boss(String(e["name"])):
			_boss_name = String(Enemies.BOSS_NAMES.get(String(e["name"]), "Boss"))
			_boss_intro_at = GameState.time
			AudioDirector.boss_intro()
			break

func _on_room_cleared(room: Dictionary) -> void:
	if String(room.get("type", "")) == "boss":
		return
	_clear_banner_at = GameState.time

func _on_boss_phase_changed(_e: Dictionary) -> void:
	_boss_intro_at = -99.0
	_boss_phase_at = GameState.time

func _on_boss_killed(_e: Dictionary) -> void:
	_boss_intro_at = -99.0
	_boss_phase_at = -99.0
	_boss_dead_at = GameState.time

func _on_state_changed(_from: String, to: String) -> void:
	if to == GameState.ST_PLAY:
		return
	_flyers.clear()
	_rage_full_at = -99.0
	_last_hp = -1.0
	_last_coins = -1
	_last_bombs = -1
	_last_keys = -1
	_last_items = -1
	if to == GameState.ST_TITLE or to == GameState.ST_SELECT or to == GameState.ST_FLOOR:
		_toast_icon = ""
		_clear_banner_at = -99.0
		_boss_intro_at = -99.0
		_boss_name = ""
		_boss_phase_at = -99.0
		_boss_dead_at = -99.0

func _txt(text: String, x: float, y: float, scale: float,
		color: Color, center: bool = false) -> void:
	BitmapFont.draw_text(self, text, x, y, scale, color, center)

func _outline(text: String, x: float, y: float, scale: float,
		color: Color, center: bool = false) -> void:
	BitmapFont.draw_outline(self, text, x, y, scale, color, center)

func _icon(key: String, x: float, y: float, w: float, h: float,
		color: Color = Color.WHITE) -> void:
	var tex := SpriteFactory.tex(key)
	if tex != null:
		draw_texture_rect(tex, Rect2(x, y, w, h), false, color)

## 九宫格贴图绘制（对称边距 m，逻辑像素）：四角 1:1，边/中拉伸。
func _draw_nine(tex: Texture2D, rect: Rect2, m: float, mod: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var mm := minf(m, minf(rect.size.x, rect.size.y) * 0.5)
	var sx := [0.0, m, tw - m, tw]
	var sy := [0.0, m, th - m, th]
	var dx := [rect.position.x, rect.position.x + mm, rect.end.x - mm, rect.end.x]
	var dy := [rect.position.y, rect.position.y + mm, rect.end.y - mm, rect.end.y]
	for iy in range(3):
		for ix in range(3):
			var src := Rect2(float(sx[ix]), float(sy[iy]), float(sx[ix + 1]) - float(sx[ix]), float(sy[iy + 1]) - float(sy[iy]))
			var dst := Rect2(float(dx[ix]), float(dy[iy]), float(dx[ix + 1]) - float(dx[ix]), float(dy[iy + 1]) - float(dy[iy]))
			if src.size.x > 0.0 and src.size.y > 0.0 and dst.size.x > 0.0 and dst.size.y > 0.0:
				draw_texture_rect_region(tex, dst, src, mod)

func _draw() -> void:
	match GameState.state:
		GameState.ST_TITLE:
			_draw_title()
			if GameState.settingsOpen:
				_draw_settings()
			return
		GameState.ST_SELECT:
			_draw_select()
			if GameState.settingsOpen:
				_draw_settings()
			return
		_:
			if GameState.room.is_empty():
				return
			_draw_hud()
			_draw_flyers()
			if GameState.state == GameState.ST_PLAY:
				_draw_screen_fx()
			_draw_toast()
			_draw_room_toast()
			_draw_banners()
			if GameState.state == GameState.ST_PLAY:
				_draw_tutorial()
	if GameState.state == GameState.ST_FLOOR:
		_draw_floor_banner()
	elif GameState.state == GameState.ST_PAUSE:
		_draw_pause()
	elif GameState.state == GameState.ST_DEATH:
		_draw_death()
	elif GameState.state == GameState.ST_WIN:
		_draw_win()
	if GameState.settingsOpen:
		_draw_settings()

func _draw_hud() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var now := GameState.time
	var hp_now := (float(p["redHp"]) + float(p["soulHp"])) * 0.5
	var coins_now := int(p["coins"])
	var bombs_now := int(p["bombs"])
	var keys_now := int(p["keys"])
	var items_now := int(GameState.itemsTaken)
	var playing := GameState.state == GameState.ST_PLAY
	if _last_hp >= 0.0 and hp_now < _last_hp - 0.001:
		_hurt_at = now
	if _last_coins >= 0 and coins_now > _last_coins:
		_coin_at = now
	if playing and not p.is_empty():
		var from_pt := GameState.world_to_screen(float(p["x"]), float(p["y"]) - 8.0)
		if _last_coins >= 0 and coins_now > _last_coins:
			_spawn_flyers("coin", mini(coins_now - _last_coins, 6), from_pt, Vector2(24, 50))
		if _last_bombs >= 0 and bombs_now > _last_bombs:
			_spawn_flyers("bombPickup", mini(bombs_now - _last_bombs, 3), from_pt, Vector2(88, 50))
		if _last_keys >= 0 and keys_now > _last_keys:
			_spawn_flyers("key", mini(keys_now - _last_keys, 3), from_pt, Vector2(150, 50))
		if _last_items >= 0 and items_now > _last_items:
			_spawn_flyers("itemIcons_" + _toast_icon, mini(items_now - _last_items, 2),
				from_pt, Vector2(488, 16))
		if _last_hp >= 0.0 and hp_now > _last_hp + 0.001:
			var max_slots := maxi(1, int(ceil(float(int(p["redContainers"])) * 0.5)))
			var hint := clampi(int(ceilf(float(int(p["redHp"])) * 0.5)) - 1, 0, max_slots - 1)
			_spawn_flyers("heartFull", 1, from_pt, Vector2(25.0 + hint * 30.0, 22.0))
	_last_hp = hp_now
	_last_coins = coins_now
	_last_bombs = bombs_now
	_last_keys = keys_now
	_last_items = items_now
	var hurt_pulse := clampf(1.0 - (now - _hurt_at) / 0.35, 0.0, 1.0)
	var coin_pulse := clampf(1.0 - (now - _coin_at) / 0.30, 0.0, 1.0)
	# HUD 底栏（纯表现）：art_v2 使用预烘焙暗石质顶栏；旧包回落矩形拼接。
	var _v2_hud := SpriteFactory.has_v2("ui_hud_bar")
	if _v2_hud:
		draw_texture_rect(SpriteFactory.tex("ui_hud_bar"), Rect2(0, 0, Config.CANVAS_W, Config.HUD_H), false)
	else:
		draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.HUD_H), Config.HUD_BG)
		draw_rect(Rect2(0, 0, Config.CANVAS_W, 18), Color(0.10, 0.10, 0.145, 0.50))
		draw_rect(Rect2(0, 18, Config.CANVAS_W, 22), Color(0.065, 0.065, 0.10, 0.50))
		draw_rect(Rect2(0, 40, Config.CANVAS_W, 22), Color(0.046, 0.046, 0.072, 0.70))
		draw_rect(Rect2(0, 0, Config.CANVAS_W, 2), Color(0.20, 0.18, 0.24, 0.85))
		draw_rect(Rect2(0, 62, Config.CANVAS_W, 2), Color(0.028, 0.025, 0.040, 1.0))
		draw_rect(Rect2(0, 62, Config.CANVAS_W, 1), Color(0.62, 0.47, 0.30, 0.62))
		for sx in [4.0, Config.CANVAS_W - 8.0]:
			draw_rect(Rect2(sx, 5, 4, 4), Color(0.62, 0.47, 0.30, 0.55))
			draw_rect(Rect2(sx + 1, 6, 2, 2), Color(0.18, 0.13, 0.10, 0.9))
		for sx in [386.0, 512.0, 864.0]:
			draw_line(Vector2(sx, 6), Vector2(sx, 58), Color(1, 1, 1, 0.055), 1.0)
	# 心（半心整数模型）：红心容器按整心槽位绘制，支持半心；魂心独立蓝心槽位，按总槽数自适应缩放。
	var cap_half := int(p["redContainers"])
	var red_half := int(p["redHp"])
	var soul_half := int(p["soulHp"])
	var max_slots := maxi(0, int(ceil(float(cap_half) * 0.5)))
	var soul_slots := maxi(0, int(ceil(float(soul_half) * 0.5)))
	var total_slots := maxi(1, max_slots + soul_slots)
	var slot_w := minf(30.0, 360.0 / float(total_slots))
	var hscale := slot_w / 30.0
	var hw := roundf(13.0 * 2.3) * hscale
	var hh := roundf(12.0 * 2.3) * hscale
	var heart_panel := Rect2(4, 4, minf(8.0 + float(total_slots) * slot_w, 372.0), 33.0)
	if _v2_hud:
		_draw_nine(SpriteFactory.tex("ui_chip"), heart_panel, 10.0, Color(1, 1, 1, 0.92))
	else:
		draw_rect(heart_panel, Color(0.035, 0.035, 0.06, 0.80))
		draw_rect(heart_panel, Color(0.62, 0.47, 0.30, 0.38), false, 1.0)
		draw_rect(Rect2(5, 5, heart_panel.size.x - 2.0, 1.0), Color(1, 1, 1, 0.06))
	if hurt_pulse > 0.0:
		draw_rect(heart_panel, Color(1.0, 0.22, 0.28, 0.22 * hurt_pulse))
	var hs := 1.0 + hurt_pulse * 0.16
	var tex_full := SpriteFactory.tex("heartFull")
	var tex_empty := SpriteFactory.tex("heartEmpty")
	for i in range(max_slots):
		var x := 10.0 + float(i) * slot_w
		var sw := hw * hs
		var sh := hh * hs
		var sx := x - (sw - hw) * 0.5
		var sy := 8.0 - (sh - hh) * 0.5
		if tex_empty != null:
			draw_texture_rect(tex_empty, Rect2(sx, sy, sw, sh), false)
		if tex_full != null:
			var left_on := i * 2 < red_half and i * 2 < cap_half
			var right_on := i * 2 + 1 < red_half and i * 2 + 1 < cap_half
			if left_on:
				_draw_heart_half(tex_full, sx, sy, sw, sh, true, Color.WHITE)
			if right_on:
				_draw_heart_half(tex_full, sx, sy, sw, sh, false, Color.WHITE)
	for k in range(soul_slots):
		var i2 := max_slots + k
		var x2 := 10.0 + float(i2) * slot_w
		var sw2 := hw * hs
		var sh2 := hh * hs
		var sx2 := x2 - (sw2 - hw) * 0.5
		var sy2 := 8.0 - (sh2 - hh) * 0.5
		if tex_empty != null:
			draw_texture_rect(tex_empty, Rect2(sx2, sy2, sw2, sh2), false, Color(0.55, 0.72, 1.0, 0.85))
		if tex_full != null:
			if k * 2 < soul_half:
				_draw_heart_half(tex_full, sx2, sy2, sw2, sh2, true, Color(0.62, 0.82, 1.0))
			if k * 2 + 1 < soul_half:
				_draw_heart_half(tex_full, sx2, sy2, sw2, sh2, false, Color(0.62, 0.82, 1.0))
	# 资源：金币 / 炸弹 / 钥匙各一块铜边小底板
	for chip in [[8.0, 52.0], [70.0, 56.0], [128.0, 58.0]]:
		var cr := Rect2(float(chip[0]), 37.0, float(chip[1]), 25.0)
		if _v2_hud:
			_draw_nine(SpriteFactory.tex("ui_chip"), cr, 8.0, Color(1, 1, 1, 0.92))
		else:
			draw_rect(cr, Color(0.035, 0.035, 0.06, 0.80))
			draw_rect(cr, Color(0.62, 0.47, 0.30, 0.30), false, 1.0)
	var cs := 1.0 + coin_pulse * 0.16
	var ic_coin := "ui_coin" if _v2_hud else "coin"
	var ic_bomb := "ui_bomb" if _v2_hud else "bombPickup"
	var ic_key := "ui_key" if _v2_hud else "key"
	_icon(ic_coin, 24.0 - 12.0 * cs, 50.0 - 12.0 * cs, 24.0 * cs, 24.0 * cs)
	_txt(str(p["coins"]), 38, 44, 1.5, Color(1, 0.84, 0.42))
	_icon(ic_bomb, 76, 38, 24, 24)
	_txt(str(p["bombs"]), 102, 44, 1.5, Color(1, 1, 1))
	_icon(ic_key, 136, 38, 24, 24)
	_txt(str(p["keys"]), 162, 44, 1.5, Color(1, 1, 1))
	_txt("B炸弹 E交互", 196, 43, 1.25, Color(0.56, 0.54, 0.68) if _v2_hud else Color(0.416, 0.416, 0.510))
	# 统计：2 列 × 3 行（行高 19px，互不重叠）；限时挑战第一行显示剩余时间。
	var _tick_limit := Modifiers.int_param("tickLimit", 0)
	var _time_text := "时间 %dS" % int(GameState.runTimer)
	var _time_col := Color(0.85, 0.85, 0.92)
	if _tick_limit > 0:
		var _remain := maxf(0.0, float(_tick_limit - GameState.tick) / float(Config.TICK_RATE))
		_time_text = "剩余 %dS" % int(ceil(_remain))
		_time_col = Color(1.0, 0.55, 0.50) if _remain <= 15.0 else Color(1.0, 0.84, 0.42)
	var _sx := 400.0
	var _cx := 486.0
	var _sy := 2.0
	var _rh := 19.0
	_txt(_time_text, _sx, _sy, 1.1, _time_col)
	_txt("楼层 %s" % Floors.code_for(GameState.floor), _sx, _sy + _rh, 1.1, Color(0.85, 0.85, 0.92))
	_txt("击杀 %d" % GameState.kills, _sx, _sy + _rh * 2.0, 1.1, Color(0.85, 0.85, 0.92))
	_txt("道具 %d" % GameState.itemsTaken, _cx, _sy, 1.1, Color(0.85, 0.85, 0.92))
	_txt("房间 %d" % GameState.roomsSeen, _cx, _sy + _rh, 1.1, Color(0.85, 0.85, 0.92))
	_txt("种子 %d" % GameState.seed, _cx, _sy + _rh * 2.0, 1.0, Color(0.72, 0.84, 1.0))
	if bool(GameState.player.get("testMode", false)):
		_txt("测试", 566, _sy + _rh * 2.0, 0.95, Color(1.0, 0.55, 0.55))
	_draw_rage_bar()
	_draw_active_slot()
	_draw_minimap()
	if GameState.state == GameState.ST_PLAY:
		_draw_player_stats_panel()

## P6：游戏画面左侧常驻属性与天使/恶魔交易概率面板（半透明，不挡操作）。
func _draw_player_stats_panel() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)):
		return
	var chance := Deals.display_angel_chance()
	var fixed_type := Deals.resolved_type_current_floor()
	var rows: Array = [
		["伤害", "%.2f" % ProjectileSystem.tear_damage_preview(p)],
		["射速", "%.2f/s" % (1.0 / ProjectileSystem.tear_interval_preview(p))],
		["移动", "%d" % int(p.get("moveSpeed", 0.0))],
		["射程", "%.2f" % float(p.get("range", 0.5))],
		["多重", "%d" % ProjectileSystem.tear_count_preview(p)],
		["暴击", "%.0f%%×%.1f" % [float(p.get("critChance", 0.0)) * 100.0, float(p.get("critMul", 2.0))]],
		["幸运", "%.1f" % float(p.get("luck", 0.0))],
		["折扣", "%.0f%%" % (Economy.shop_discount(float(p.get("luck", 0.0)), BuildResolver.price_coupon(p)) * 100.0)],
		["魂心", "%d/%d 半格" % [int(p.get("soulHp", 0)), Economy.soul_cap(p)]],
	]
	var x := 6.0
	var y := 68.0
	var w := 136.0
	var h := 28.0 + float(rows.size()) * 14.0 + 48.0
	draw_rect(Rect2(x, y, w, h), Color(0.025, 0.024, 0.042, 0.62))
	draw_rect(Rect2(x, y, w, h), Color(0.62, 0.47, 0.30, 0.32), false, 1.0)
	draw_rect(Rect2(x, y, 3.0, h), Color(0.62, 0.47, 0.30, 0.55))
	var ly := y + 6.0
	_txt("角色属性", x + 9.0, ly, 0.82, Color(1.0, 0.84, 0.42))
	ly += 15.0
	for row in rows:
		_txt(String(row[0]), x + 9.0, ly, 0.76, Color(0.72, 0.78, 0.92))
		var vs := String(row[1])
		var vw := BitmapFont.text_width(vs, 0.8)
		_txt(vs, x + w - vw - 8.0, ly, 0.8, Color(0.95, 0.95, 1.0))
		ly += 14.0
	draw_rect(Rect2(x + 6.0, ly + 1.0, w - 12.0, 1.0), Color(0.62, 0.47, 0.30, 0.35))
	ly += 6.0
	_txt("交易概率" + ("（已定）" if not fixed_type.is_empty() else ""), x + 9.0, ly, 0.76, Color(1.0, 0.84, 0.42))
	ly += 15.0
	var angel_pct := int(round(chance * 100.0))
	var devil_pct := 100 - angel_pct
	_txt("天使房", x + 9.0, ly, 0.76, Color(0.72, 0.9, 1.0))
	var asx := "%d%%" % angel_pct
	_txt(asx, x + w - BitmapFont.text_width(asx, 0.82) - 8.0, ly, 0.82, Color(0.62, 0.9, 1.0))
	ly += 14.0
	_txt("恶魔房", x + 9.0, ly, 0.76, Color(0.95, 0.66, 0.82))
	var dsx := "%d%%" % devil_pct
	_txt(dsx, x + w - BitmapFont.text_width(dsx, 0.82) - 8.0, ly, 0.82, Color(1.0, 0.58, 0.78))
	ly += 14.0
	_txt("无伤清房 %d · 受击 %d" % [GameState.floorNoHitRooms, GameState.floorHits], x + 9.0, ly, 0.7,
		Color(0.72, 0.76, 0.9))

func _draw_screen_fx() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var now := GameState.time
	if bool(p.get("dead", false)):
		_hud_edge(Color(0.55, 0.05, 0.08), 0.20 + 0.04 * sin(now * 8.0))
		return
	var red := 0.0
	var gold := 0.0
	if _hurt_at > 0.0 and now >= _hurt_at:
		red = maxf(red, clampf(1.0 - (now - _hurt_at) / 0.34, 0.0, 1.0) * 0.95)
	if int(p["redHp"]) + int(p["soulHp"]) <= 2:
		red = maxf(red, (0.45 + 0.35 * sin(now * 5.0)) * 0.55)
	if _boss_intro_at > 0.0 and now >= _boss_intro_at:
		red = maxf(red, clampf(1.0 - (now - _boss_intro_at) / 1.1, 0.0, 1.0) * 0.50)
	if _boss_phase_at > 0.0 and now >= _boss_phase_at:
		red = maxf(red, clampf(1.0 - (now - _boss_phase_at) / 0.9, 0.0, 1.0) * 0.80)
	if _clear_banner_at > 0.0 and now >= _clear_banner_at:
		gold = maxf(gold, clampf(1.0 - (now - _clear_banner_at) / 0.6, 0.0, 1.0) * 0.65)
	if _boss_dead_at > 0.0 and now >= _boss_dead_at:
		gold = maxf(gold, clampf(1.0 - (now - _boss_dead_at) / 1.0, 0.0, 1.0) * 0.9)
	if gold > 0.0:
		_hud_edge(Color(1.0, 0.82, 0.42), gold * 0.22)
	if red > 0.0:
		_hud_edge(Color(0.72, 0.08, 0.10), red * 0.26)

func _hud_edge(c: Color, strength: float) -> void:
	var top := float(Config.HUD_H)
	for i in range(5):
		var a := strength * (1.0 - float(i) / 5.0)
		var w := 3.0 + float(i) * 7.0
		var col := Color(c.r, c.g, c.b, a)
		draw_rect(Rect2(0, top, Config.CANVAS_W, w), col)
		draw_rect(Rect2(0, Config.CANVAS_H - w, Config.CANVAS_W, w), col)
		draw_rect(Rect2(0, top, w, Config.CANVAS_H - top), col)
		draw_rect(Rect2(Config.CANVAS_W - w, top, w, Config.CANVAS_H - top), col)

func _spawn_flyers(key: String, count: int, from_pt: Vector2, to_pt: Vector2) -> void:
	if key.is_empty() or SpriteFactory.tex(key) == null:
		return
	for i in range(count):
		if _flyers.size() >= 24:
			return
		var j := float((_flyers.size() % 5) - 2) * 4.0
		_flyers.append({
			"key": key, "from": from_pt + Vector2(j, -absf(j) * 0.4),
			"to": to_pt + Vector2(j * 0.3, 0.0),
			"t0": GameState.time, "delay": float(i) * 0.045,
		})

func _draw_flyers() -> void:
	if _flyers.is_empty():
		return
	var now := GameState.time
	var keep: Array = []
	for f in _flyers:
		var age := now - float(f["t0"]) - float(f["delay"])
		if age < 0.0:
			keep.append(f)
			continue
		var dur := 0.42
		if age >= dur:
			continue
		keep.append(f)
		var e := age / dur
		var es := 1.0 - pow(1.0 - e, 3.0)
		var from_pt: Vector2 = f["from"]
		var to_pt: Vector2 = f["to"]
		var pos := from_pt.lerp(to_pt, es) + Vector2(0.0, -46.0 * sin(PI * e) * (1.0 - e * 0.5))
		var sc := 1.2 - 0.35 * es
		var alpha := clampf((1.0 - e) / 0.15, 0.0, 1.0)
		var tex := SpriteFactory.tex(String(f["key"]))
		if tex != null:
			var w := 22.0 * sc
			var h := 22.0 * sc
			draw_texture_rect(tex, Rect2(pos.x - w * 0.5, pos.y - h * 0.5, w, h),
				false, Color(1, 1, 1, alpha))
	_flyers = keep

func _draw_banners() -> void:
	var now := GameState.time
	# 清房横幅
	if _clear_banner_at > 0.0 and now >= _clear_banner_at:
		var t := now - _clear_banner_at
		if t < 1.25:
			var slide := clampf(t / 0.18, 0.0, 1.0)
			var fade := clampf((1.25 - t) / 0.35, 0.0, 1.0)
			var y := 460.0 + (1.0 - slide) * 14.0
			draw_rect(Rect2(382, y, 196, 34), Color(0.05, 0.05, 0.08, 0.86 * fade))
			draw_rect(Rect2(382, y, 196, 2), Color(1.0, 0.84, 0.42, 0.9 * fade))
			draw_rect(Rect2(382, y + 32, 196, 2), Color(1.0, 0.84, 0.42, 0.45 * fade))
			_outline("房 间 肃 清", 480, y + 6, 1.8 + 0.2 * (1.0 - slide),
				Color(1.0, 0.90, 0.56, fade), true)
	# Boss 入场名条
	if _boss_intro_at > 0.0 and now >= _boss_intro_at:
		var t := now - _boss_intro_at
		if t < 2.1:
			var fade := clampf(t / 0.22, 0.0, 1.0) * clampf((2.1 - t) / 0.45, 0.0, 1.0)
			var slide := clampf(t / 0.28, 0.0, 1.0)
			var y := 104.0
			draw_rect(Rect2(0, y - 6, Config.CANVAS_W, 58), Color(0.04, 0.03, 0.05, 0.62 * fade))
			draw_rect(Rect2(250, y - 6, 460, 2), Color(0.92, 0.38, 0.32, 0.85 * fade))
			draw_rect(Rect2(250, y + 46, 460, 2), Color(0.92, 0.38, 0.32, 0.50 * fade))
			_txt("地 牢 守 卫", 480, y, 1.2, Color(0.92, 0.60, 0.48, fade), true)
			_outline(_boss_name, 480, y + 13 + (1.0 - slide) * 6.0, 2.7,
				Color(1.0, 0.86, 0.62, fade), true)
	# 阶段转换
	if _boss_phase_at > 0.0 and now >= _boss_phase_at:
		var t := now - _boss_phase_at
		if t < 1.3:
			var fade := clampf(t / 0.15, 0.0, 1.0) * clampf((1.3 - t) / 0.35, 0.0, 1.0)
			var y := 92.0
			draw_rect(Rect2(300, y - 4, 360, 40), Color(0.10, 0.02, 0.03, 0.58 * fade))
			draw_rect(Rect2(300, y - 4, 360, 2), Color(1.0, 0.42, 0.32, 0.9 * fade))
			draw_rect(Rect2(300, y + 34, 360, 2), Color(1.0, 0.42, 0.32, 0.55 * fade))
			_outline("狂 怒 阶 段", 480, y + 3, 2.2,
				Color(1.0, 0.56, 0.42, fade), true)
	# Boss 击破
	if _boss_dead_at > 0.0 and now >= _boss_dead_at:
		var t := now - _boss_dead_at
		if t < 1.6:
			var fade := clampf(t / 0.15, 0.0, 1.0) * clampf((1.6 - t) / 0.4, 0.0, 1.0)
			var y := 92.0
			draw_rect(Rect2(320, y - 4, 320, 40), Color(0.06, 0.05, 0.04, 0.62 * fade))
			draw_rect(Rect2(320, y - 4, 320, 2), Color(1.0, 0.86, 0.48, 0.9 * fade))
			draw_rect(Rect2(320, y + 34, 320, 2), Color(1.0, 0.86, 0.48, 0.55 * fade))
			_outline("Boss 击 破", 480, y + 3, 2.3,
				Color(1.0, 0.92, 0.64, fade), true)
	# 怒气已满提示条（一次充满只触发一次，显示 2 秒）
	if _rage_full_at > 0.0 and now >= _rage_full_at:
		var t := now - _rage_full_at
		if t < 2.2:
			var fade := clampf(t / 0.15, 0.0, 1.0) * clampf((2.2 - t) / 0.4, 0.0, 1.0)
			var slide := clampf(t / 0.2, 0.0, 1.0)
			var y := 408.0 + (1.0 - slide) * 12.0
			var p := GameState.player
			var accent: Color = Config.HERO_ACCENTS.get(String(p.get("id", "duoduo")),
				Color(1.0, 0.84, 0.42))
			draw_rect(Rect2(326, y, 308, 32), Color(0.05, 0.045, 0.07, 0.84 * fade))
			draw_rect(Rect2(326, y, 308, 2), Color(accent.r, accent.g, accent.b, 0.92 * fade))
			draw_rect(Rect2(326, y + 30, 308, 2), Color(accent.r, accent.g, accent.b, 0.45 * fade))
			_txt("怒气已满 · 按 R 释放「%s」" % String(p.get("rageName", "大招")),
				480, y + 7, 1.35, Color(1.0, 0.92, 0.66, fade), true)

func _draw_rage_bar() -> void:
	var frac := clampf(GameState.rage / Config.RAGE_MAX, 0.0, 1.0)
	# 铜边外框 + 内槽 + 刻度 + 顶部高光
	if SpriteFactory.has_v2("ui_chip"):
		_draw_nine(SpriteFactory.tex("ui_chip"), Rect2(264, 38, 132, 25), 8.0, Color(1, 1, 1, 0.95))
	else:
		draw_rect(Rect2(266, 40, 128, 22), Color(0.035, 0.033, 0.055, 0.86))
		draw_rect(Rect2(266, 40, 128, 22), Color(0.62, 0.47, 0.30, 0.48), false, 1.0)
	draw_rect(Rect2(270, 44, 120, 16), Color(0.095, 0.09, 0.135))
	var col := Color(1.0, 0.55, 0.25) if frac < 1.0 else Color(1.0, 0.83, 0.30)
	if frac >= 1.0 and int(floor(GameState.time * 6.0)) % 2 == 0:
		col = Color.WHITE
	if frac > 0.0:
		draw_rect(Rect2(270, 44, 120.0 * frac, 16.0), col)
		draw_rect(Rect2(270, 44, 120.0 * frac, 4.0), Color(1, 1, 1, 0.28))
		draw_rect(Rect2(270, 56, 120.0 * frac, 4.0), Color(0.35, 0.10, 0.16, 0.32))
		draw_rect(Rect2(272, 46, 116.0 * frac, 2.0), Color(1, 0.86, 0.6, 0.35))
	for k in range(1, 4):
		var tx := 270.0 + float(k) * 30.0
		draw_line(Vector2(tx, 45.0), Vector2(tx, 59.0), Color(0, 0, 0, 0.30), 1.0)
	var p: Dictionary = GameState.player
	if frac >= 1.0:
		_txt("R " + String(p.get("rageName", "")), 330, 48, 1.2, Color(0.1, 0.08, 0.12), true)
	else:
		_txt("R %d%%" % int(GameState.rage), 330, 48, 1.2, Color(1, 1, 1), true)

func _draw_heart_half(tex: Texture2D, sx: float, sy: float, sw: float, sh: float,
		left: bool, tint: Color) -> void:
	var half_w := tex.get_width() * 0.5
	var src := Rect2(0.0 if left else half_w, 0.0, half_w, tex.get_height())
	var dst := Rect2(sx if left else sx + sw * 0.5, sy, sw * 0.5, sh)
	draw_texture_rect_region(tex, dst, src, tint)

func _hud_item_def(id: String) -> Dictionary:
	if Items.has_id(id):
		return Items.by_id(id)
	for c in Characters.DEFS:
		var sp: Variant = (c as Dictionary).get("startPassive", null)
		if sp is Dictionary and String((sp as Dictionary).get("id", "")) == id:
			var d: Dictionary = (sp as Dictionary).duplicate(true)
			d["kind"] = "passive"
			return d
	return {}

func _hud_owned_defs() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	var p: Dictionary = GameState.player
	if p.is_empty():
		return out
	var owned: Dictionary = p.get("owned", {})
	for id in owned.keys():
		var sid := String(id)
		if bool(owned[id]) and not seen.has(sid):
			seen[sid] = true
			var d := _hud_item_def(sid)
			if not d.is_empty():
				out.append(d)
	var act: Dictionary = p.get("active", {})
	if not act.is_empty():
		var ad: Dictionary = act.get("def", {})
		var aid := String(ad.get("id", ""))
		if not aid.is_empty() and not seen.has(aid):
			seen[aid] = true
			out.append(ad)
	return out

func _wrap_text(text: String, scale: float, max_w: float) -> Array:
	var lines: Array = []
	var cur := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		if ch == "\n":
			lines.append(cur)
			cur = ""
			continue
		var trial := cur + ch
		if not cur.is_empty() and BitmapFont.text_width(trial, scale) > max_w:
			lines.append(cur)
			cur = ch
		else:
			cur = trial
	if not cur.is_empty() or lines.is_empty():
		lines.append(cur)
	return lines

func _draw_item_icon(id: String, x: float, y: float, size: float, alpha: float = 1.0) -> void:
	var key := "itemIcons_" + id
	if SpriteFactory.tex(key) != null:
		_icon(key, x, y, size, size, Color(1, 1, 1, alpha))
	else:
		var d := _hud_item_def(id)
		draw_rect(Rect2(x, y, size, size), Color(0.14, 0.13, 0.2, 0.9 * alpha))
		draw_rect(Rect2(x, y, size, size), Color(0.62, 0.47, 0.30, 0.7 * alpha), false, 1.0)
		var ch := String(d.get("cn", "?")).substr(0, 1)
		_txt(ch, x + size * 0.5, y + size * 0.22, size / 14.0, Color(1.0, 0.9, 0.72, alpha), true)

func _draw_active_slot() -> void:
	var p: Dictionary = GameState.player
	var active: Dictionary = p.get("active", {})
	var x0 := 584.0
	# 主动槽：左侧 42×42，右侧文字区 636..796（不与小地图/统计重叠）
	if SpriteFactory.has_v2("ui_chip"):
		_draw_nine(SpriteFactory.tex("ui_chip"), Rect2(x0 - 2, 3, 46, 46), 12.0, Color(1, 1, 1, 0.95))
	else:
		draw_rect(Rect2(x0, 4, 42, 42), Color(0.035, 0.035, 0.06, 0.80))
	if active.is_empty():
		if not SpriteFactory.has_v2("ui_chip"):
			draw_rect(Rect2(x0, 4, 42, 42), Color(0.62, 0.47, 0.30, 0.30), false, 1.0)
		_txt("无", x0 + 21.0, 14, 1.2, Color(0.5, 0.5, 0.6), true)
		_txt("空", x0 + 21.0, 30, 1.1, Color(0.45, 0.45, 0.55), true)
		_txt("无主动", 636, 4, 1.05, Color(0.62, 0.62, 0.72))
	else:
		var def: Dictionary = active["def"]
		var charge := clampf(float(p.get("activeCharge", 0.0)), 0.0, 1.0)
		var ready := charge >= 1.0
		var frame_pulse := 0.5 + 0.5 * sin(GameState.time * 6.0) if ready else 0.0
		if SpriteFactory.has_v2("ui_btn_hover"):
			if ready:
				_draw_nine(SpriteFactory.tex("ui_btn_hover"), Rect2(x0 - 2, 3, 46, 46), 12.0, Color(1, 1, 1, 0.55 + 0.45 * frame_pulse))
		else:
			draw_rect(Rect2(x0, 4, 42, 42), Color(0.62, 0.47, 0.30, 0.35 + 0.40 * frame_pulse), false, 1.0)
		_icon("itemIcons_" + String(def["id"]), x0 + 6, 8, 30, 30)
		draw_rect(Rect2(x0 + 6, 41, 30, 3), Color(0.10, 0.10, 0.15))
		draw_rect(Rect2(x0 + 6, 41, 30.0 * charge, 3),
			Color(0.37, 0.69, 1.0) if ready else Color(0.55, 0.55, 0.7))
		_txt("空格", x0 + 21.0, 51, 0.9, Color(0.62, 0.62, 0.74), true)
		_txt(String(active["name"]), 636, 4, 1.05, Color(1, 0.92, 0.72) if ready else Color(0.75, 0.75, 0.85))
	# 协同/套装摘要
	_txt("协同 %d · 套装 %d/%d" % [Depth.synergy_count(), Sets.count(p), Sets.DEFS.size()],
		636, 21, 1.0, Color(0.86, 0.80, 0.96))
	var best_set: Dictionary = {}
	for sp in Sets.progress(p):
		if bool(sp.get("active", false)):
			best_set = sp
			break
		if int(sp.get("have", 0)) > 0 and (best_set.is_empty() or int(sp["have"]) > int(best_set["have"])):
			best_set = sp
	var set_line := "套装：未成形"
	if not best_set.is_empty():
		set_line = "套装：%s %d/%d" % [String(best_set["cn"]), int(best_set["have"]), int(best_set["need"])]
	_txt(set_line, 636, 36, 0.95, Color(0.72, 0.84, 1.0))
	if float(p.get("shield", 0.0)) > 0.0:
		_txt("护盾 %.1f" % float(p["shield"]), 636, 50, 0.95, Color(0.37, 0.69, 1.0))

func _draw_minimap() -> void:
	if GameState.world.is_empty() or GameState.room.is_empty():
		return
	var view: Dictionary = MinimapView.build(GameState.world, GameState.room)
	var cells: Array = view.get("cells", [])
	if cells.is_empty():
		return
	var pr := MinimapView.panel_rect()
	# art_v2：九宫格石质面板；旧包回落矩形拼接底板
	if SpriteFactory.has_v2("ui_panel"):
		_draw_nine(SpriteFactory.tex("ui_panel"), pr, 16.0, Color(1, 1, 1, 0.98))
	else:
		draw_rect(pr, Color(0.024, 0.024, 0.042, 0.82))
		draw_rect(Rect2(pr.position.x + 2, pr.position.y + 2, pr.size.x - 4, pr.size.y - 4),
			Color(0.62, 0.47, 0.30, 0.20), false, 1.0)
		draw_rect(pr, Color(0.68, 0.52, 0.33, 0.62), false, 1.0)
		for cx in [pr.position.x, pr.end.x - 6.0]:
			for cy in [pr.position.y, pr.end.y - 6.0]:
				draw_rect(Rect2(cx, cy, 6, 2), Color(1.0, 0.84, 0.56, 0.85))
				draw_rect(Rect2(cx, cy, 2, 6), Color(1.0, 0.84, 0.56, 0.85))
	# 标题：楼层 + 已探索房间数
	_txt("%s 地图" % Floors.code_for(GameState.floor), pr.position.x + 9,
		pr.position.y + 5, 0.95, Color(0.94, 0.82, 0.60))
	var seen_txt := "已探 %d" % int(view["visited"])
	_txt(seen_txt, pr.end.x - 9.0 - BitmapFont.text_width(seen_txt, 0.86),
		pr.position.y + 6, 0.86, Color(0.72, 0.86, 0.98))
	draw_rect(Rect2(pr.position.x + 7, pr.position.y + 19, pr.size.x - 14, 1),
		Color(0.62, 0.47, 0.30, 0.35))
	var cell := float(view["cell"])
	var cols := int(view["cols"])
	var rows := int(view["rows"])
	var mw := float(cols) * cell
	var mh := float(rows) * cell
	var map_x := pr.position.x + (pr.size.x - mw) * 0.5
	var map_y := pr.position.y + MinimapView.HEADER_H \
		+ (pr.size.y - MinimapView.HEADER_H - MinimapView.PAD_BOTTOM - mh) * 0.5
	var min_x := int(view["min_x"])
	var min_y := int(view["min_y"])
	# 可见房间之间的门连廊
	for lk in MinimapView.links(GameState.world, view):
		var x1 := map_x + (float(int(lk[0]) - min_x) + 0.5) * cell
		var y1 := map_y + (float(int(lk[1]) - min_y) + 0.5) * cell
		var x2 := map_x + (float(int(lk[2]) - min_x) + 0.5) * cell
		var y2 := map_y + (float(int(lk[3]) - min_y) + 0.5) * cell
		draw_line(Vector2(x1, y1), Vector2(x2, y2), Color(0.80, 0.61, 0.36, 0.78), 2.0)
		draw_circle(Vector2((x1 + x2) * 0.5, (y1 + y2) * 0.5), 1.3,
			Color(0.98, 0.84, 0.56, 0.80))
	# 房间格：未探明轮廓在下，已访问在上，当前房最上
	var now := GameState.time
	for c in cells:
		var gx := int(c["gx"])
		var gy := int(c["gy"])
		var px := map_x + float(gx - min_x) * cell
		var py := map_y + float(gy - min_y) * cell
		var rect := Rect2(px + 1.5, py + 1.5, cell - 3.0, cell - 3.0)
		var room: Dictionary = c["room"]
		var col: Color = Config.MINIMAP_COLORS.get(String(room.get("type", "")),
			Color(0.47, 0.47, 0.60))
		var is_vis := bool(c["visited"])
		var is_cur := bool(c["current"])
		var kind := String(c["icon"])
		if is_vis:
			# 已探索房间：暗色底 + 房型色描边 + 高亮图标；已清房加绿点
			draw_rect(rect, Color(col.r * 0.34 + 0.02, col.g * 0.34 + 0.02,
				col.b * 0.38 + 0.03, 0.95))
			draw_rect(rect, Color(minf(1.0, col.r * 0.88 + 0.10),
				minf(1.0, col.g * 0.88 + 0.10), minf(1.0, col.b * 0.88 + 0.12), 0.92),
				false, 1.0)
			if cell >= 13.0:
				draw_rect(Rect2(rect.position.x + 1, rect.position.y + 1,
					rect.size.x - 2, maxf(1.0, cell * 0.07)), Color(1, 1, 1, 0.10))
			if bool(room.get("cleared", false)) and not is_cur:
				draw_circle(Vector2(rect.end.x - 2.4, rect.position.y + 2.4), 1.0,
					Color(0.68, 1.0, 0.74, 0.85))
			_draw_map_icon(kind, rect.get_center().x, rect.get_center().y, cell,
				Color(1.0, 0.95, 0.82, 0.96), false)
		else:
			# 相邻未探明房间：暗底 + 房型色四角轮廓 + 淡房型图标
			draw_rect(rect, Color(0.055, 0.058, 0.086, 0.80))
			var bc := Color(col.r, col.g, col.b, 0.62)
			if cell >= 13.0:
				var bl := minf(4.5, rect.size.x * 0.32)
				for sx in [rect.position.x, rect.end.x]:
					for sy in [rect.position.y, rect.end.y]:
						var dx := 1.0 if sx == rect.position.x else -1.0
						var dy := 1.0 if sy == rect.position.y else -1.0
						draw_line(Vector2(sx, sy), Vector2(sx + dx * bl, sy), bc, 1.2)
						draw_line(Vector2(sx, sy), Vector2(sx, sy + dy * bl), bc, 1.2)
			else:
				draw_rect(rect, bc, false, 1.0)
			_draw_map_icon(kind, rect.get_center().x, rect.get_center().y, cell,
				Color(minf(1.0, col.r * 0.85 + 0.16), minf(1.0, col.g * 0.85 + 0.16),
					minf(1.0, col.b * 0.85 + 0.16), 0.84), true)
		if is_cur:
			var pulse := 0.55 + 0.45 * sin(now * 5.5)
			draw_rect(Rect2(px, py, cell, cell),
				Color(1.0, 0.95, 0.72, 0.70 + 0.30 * pulse), false, 1.6)
			draw_rect(Rect2(px + 1.0, py + 1.0, cell - 2.0, cell - 2.0),
				Color(1.0, 1.0, 1.0, 0.16 + 0.22 * pulse), false, 0.8)

## 小地图房型图标（纯矢量像素小图形）：chest/skull/coin/key/... 便于一眼辨认特殊房。
func _draw_map_icon(kind: String, cx: float, cy: float, cell: float, tint: Color, _ghost: bool) -> void:
	var r := cell * 0.28
	var lw := maxf(1.0, cell * 0.072)
	var ink := Color(0.055, 0.050, 0.085, 0.95)
	if kind == "question":
		var qs := clampf(cell * 0.058, 0.78, 1.18)
		_txt("?", cx, cy - cell * 0.33, qs, tint, true)
		return
	match kind:
		"flag":
			draw_line(Vector2(cx - r * 0.55, cy - r), Vector2(cx - r * 0.55, cy + r), tint, lw)
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - r * 0.45, cy - r), Vector2(cx + r * 0.85, cy - r * 0.45),
				Vector2(cx - r * 0.45, cy + r * 0.10)]), tint)
		"skull":
			draw_circle(Vector2(cx, cy - r * 0.12), r * 0.78, tint)
			draw_rect(Rect2(cx - r * 0.45, cy + r * 0.35, r * 0.9, r * 0.55), tint)
			draw_circle(Vector2(cx - r * 0.32, cy - r * 0.18), maxf(1.0, r * 0.22), ink)
			draw_circle(Vector2(cx + r * 0.32, cy - r * 0.18), maxf(1.0, r * 0.22), ink)
			if cell >= 14.0:
				draw_line(Vector2(cx - r * 0.2, cy + r * 0.55), Vector2(cx - r * 0.2, cy + r * 0.85), ink, lw * 0.8)
				draw_line(Vector2(cx + r * 0.2, cy + r * 0.55), Vector2(cx + r * 0.2, cy + r * 0.88), ink, lw * 0.8)
		"chest":
			draw_rect(Rect2(cx - r * 0.95, cy - r * 0.15, r * 1.9, r * 0.98), tint)
			draw_rect(Rect2(cx - r * 0.95, cy - r * 0.68, r * 1.9, r * 0.48), tint)
			draw_line(Vector2(cx - r * 0.95, cy - r * 0.16), Vector2(cx + r * 0.95, cy - r * 0.16),
				ink, maxf(1.0, lw * 0.9))
			draw_rect(Rect2(cx - r * 0.18, cy - r * 0.30, r * 0.36, r * 0.42), ink)
			draw_rect(Rect2(cx - r * 0.07, cy - r * 0.20, r * 0.14, r * 0.22),
				Color(1.0, 0.85, 0.46, 0.95))
		"pedestal":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, cy - r * 0.95), Vector2(cx + r * 0.68, cy - r * 0.15),
				Vector2(cx, cy + r * 0.55), Vector2(cx - r * 0.68, cy - r * 0.15)]), tint)
			draw_rect(Rect2(cx - r * 0.55, cy + r * 0.62, r * 1.1, maxf(1.2, lw)), tint)
		"coin":
			draw_circle(Vector2(cx, cy), r * 0.82, tint)
			draw_arc(Vector2(cx, cy), r * 0.45, 0.0, TAU, 10, ink, maxf(1.0, lw * 0.8))
		"swords":
			draw_line(Vector2(cx - r, cy + r), Vector2(cx + r, cy - r), tint, lw)
			draw_line(Vector2(cx - r, cy - r), Vector2(cx + r, cy + r), tint, lw)
			draw_line(Vector2(cx - r * 0.95, cy + r * 0.45), Vector2(cx - r * 0.45, cy + r * 0.95),
				tint, lw * 0.8)
			draw_line(Vector2(cx + r * 0.95, cy + r * 0.45), Vector2(cx + r * 0.45, cy + r * 0.95),
				tint, lw * 0.8)
		"eye":
			draw_arc(Vector2(cx, cy), r * 0.82, 0.0, TAU, 12, tint, lw)
			draw_circle(Vector2(cx, cy), r * 0.32, tint)
		"flame":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, cy - r), Vector2(cx + r * 0.62, cy - r * 0.02),
				Vector2(cx + r * 0.40, cy + r * 0.62), Vector2(cx, cy + r * 0.86),
				Vector2(cx - r * 0.42, cy + r * 0.62), Vector2(cx - r * 0.62, cy - r * 0.08)]), tint)
			draw_line(Vector2(cx - r * 0.85, cy + r * 0.95), Vector2(cx + r * 0.85, cy + r * 0.95),
				tint, lw * 1.1)
		"angel":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, cy - r * 1.05), Vector2(cx + r * 0.32, cy - r * 0.22),
				Vector2(cx + r * 1.0, cy), Vector2(cx + r * 0.32, cy + r * 0.22),
				Vector2(cx, cy + r * 1.0), Vector2(cx - r * 0.32, cy + r * 0.22),
				Vector2(cx - r * 1.0, cy), Vector2(cx - r * 0.32, cy - r * 0.22)]), tint)
		"devil":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - r * 0.78, cy - r * 0.35), Vector2(cx + r * 0.78, cy - r * 0.35),
				Vector2(cx, cy + r * 0.92)]), tint)
			draw_line(Vector2(cx - r * 0.78, cy - r * 0.35), Vector2(cx - r * 1.0, cy - r * 1.0), tint, lw)
			draw_line(Vector2(cx + r * 0.78, cy - r * 0.35), Vector2(cx + r * 1.0, cy - r * 1.0), tint, lw)
			draw_circle(Vector2(cx - r * 0.28, cy - r * 0.05), maxf(0.9, r * 0.16), ink)
			draw_circle(Vector2(cx + r * 0.28, cy - r * 0.05), maxf(0.9, r * 0.16), ink)
		"key":
			draw_arc(Vector2(cx - r * 0.30, cy - r * 0.30), r * 0.42, 0.0, TAU, 10, tint, lw * 1.15)
			draw_line(Vector2(cx, cy), Vector2(cx + r * 0.86, cy + r * 0.86), tint, lw)
			draw_line(Vector2(cx + r * 0.52, cy + r * 0.86), Vector2(cx + r * 0.86, cy + r * 0.52), tint, lw)
		"crown":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - r, cy + r * 0.48), Vector2(cx - r * 0.95, cy - r * 0.42),
				Vector2(cx - r * 0.34, cy + r * 0.02), Vector2(cx, cy - r * 0.76),
				Vector2(cx + r * 0.34, cy + r * 0.02), Vector2(cx + r * 0.95, cy - r * 0.42),
				Vector2(cx + r, cy + r * 0.48)]), tint)
			draw_rect(Rect2(cx - r * 0.95, cy + r * 0.58, r * 1.9, maxf(1.0, lw)), tint)
		"cleared":
			draw_line(Vector2(cx - r * 0.72, cy), Vector2(cx - r * 0.12, cy + r * 0.56), tint, lw * 1.15)
			draw_line(Vector2(cx - r * 0.12, cy + r * 0.56), Vector2(cx + r * 0.78, cy - r * 0.55),
				tint, lw * 1.15)
		"crack":
			# 真隐藏房线索：墙上的裂纹
			draw_line(Vector2(cx - r * 0.85, cy - r * 0.75), Vector2(cx - r * 0.12, cy - r * 0.10), tint, lw * 1.15)
			draw_line(Vector2(cx - r * 0.12, cy - r * 0.10), Vector2(cx + r * 0.28, cy + r * 0.22), tint, lw)
			draw_line(Vector2(cx - r * 0.12, cy - r * 0.10), Vector2(cx - r * 0.32, cy + r * 0.52), tint, lw)
			draw_line(Vector2(cx + r * 0.28, cy + r * 0.22), Vector2(cx + r * 0.88, cy + r * 0.78), tint, lw * 1.15)
			draw_line(Vector2(cx + r * 0.28, cy + r * 0.22), Vector2(cx + r * 0.82, cy + r * 0.02), tint, lw)
		"battle":
			# 普通战斗房：小怪物头像（双角 + 圆脸 + 双眼 + 嘴）
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - r * 0.66, cy - r * 0.38), Vector2(cx - r * 0.92, cy - r * 1.05),
				Vector2(cx - r * 0.22, cy - r * 0.62)]), tint)
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx + r * 0.66, cy - r * 0.38), Vector2(cx + r * 0.92, cy - r * 1.05),
				Vector2(cx + r * 0.22, cy - r * 0.62)]), tint)
			draw_circle(Vector2(cx, cy + r * 0.02), maxf(1.6, r * 0.78), tint)
			draw_circle(Vector2(cx - r * 0.3, cy - r * 0.08), maxf(0.8, r * 0.19), ink)
			draw_circle(Vector2(cx + r * 0.3, cy - r * 0.08), maxf(0.8, r * 0.19), ink)
			draw_line(Vector2(cx - r * 0.32, cy + r * 0.42), Vector2(cx + r * 0.32, cy + r * 0.42),
				ink, maxf(1.0, lw * 0.8))
		_:
			draw_circle(Vector2(cx, cy), maxf(1.2, r * 0.28), tint)

func _draw_toast() -> void:
	if GameState.itemToast.is_empty():
		return
	var t := float(GameState.itemToast["t"])
	var a := clampf(t / 0.4, 0.0, 1.0)
	var slide := clampf((2.5 - t) / 0.18, 0.0, 1.0)
	var y := 88.0 - (1.0 - slide) * 12.0
	var title := String(GameState.itemToast["name"])
	var desc := String(GameState.itemToast["desc"])
	var has_icon := not _toast_icon.is_empty() and SpriteFactory.tex("itemIcons_" + _toast_icon) != null
	var icon_w := 40.0 if has_icon else 0.0
	var tw := maxf(BitmapFont.text_width(title, 1.5), maxf(BitmapFont.text_width(desc, 1.0), 150.0))
	var panel_w := clampf(tw + 32.0 + icon_w, 200.0, 760.0)
	var x := 480.0 - panel_w * 0.5
	draw_rect(Rect2(x, y, panel_w, 56), Color(0.055, 0.05, 0.085, 0.92 * a))
	draw_rect(Rect2(x, y, panel_w, 2), Color(1.0, 0.82, 0.42, 0.85 * a))
	draw_rect(Rect2(x, y + 54, panel_w, 2), Color(1.0, 0.82, 0.42, 0.35 * a))
	for sx in [x, x + panel_w - 6.0]:
		draw_rect(Rect2(sx, y - 2, 6, 4), Color(1.0, 0.90, 0.60, 0.85 * a))
	var tx := 480.0 + icon_w * 0.5
	if has_icon:
		_icon("itemIcons_" + _toast_icon, x + 10, y + 12, 30, 30, Color(1, 1, 1, a))
	_txt(title, tx, y + 7, 1.5, Color(1, 0.91, 0.55, a), true)
	_txt(desc, tx, y + 29, 1.0, Color(0.9, 0.9, 0.95, a), true)

func _draw_room_toast() -> void:
	if GameState.roomToast.is_empty():
		return
	var a := clampf(float(GameState.roomToast["t"]) / 0.4, 0.0, 1.0)
	var txt := String(GameState.roomToast.get("text", ""))
	var w := clampf(BitmapFont.text_width(txt, 1.4) + 36.0, 152.0, 700.0)
	var x0 := 480.0 - w * 0.5
	draw_rect(Rect2(x0, 504, w, 26), Color(0.05, 0.06, 0.10, 0.80 * a))
	draw_rect(Rect2(x0, 504, w, 2), Color(0.42, 0.72, 1.0, 0.85 * a))
	draw_rect(Rect2(x0, 528, w, 2), Color(0.42, 0.72, 1.0, 0.35 * a))
	_outline(txt, 480, 509, 1.4, Color(0.82, 0.92, 1.0, a), true)

## 统一结算/菜单面板框：深底 + 外框 + 内描边 + 四角铜饰。
func _panel_frame(rect: Rect2, border: Color, fill: Color) -> void:
	if SpriteFactory.has_v2("ui_panel"):
		_draw_nine(SpriteFactory.tex("ui_panel"), rect, 16.0)
		draw_rect(Rect2(rect.position.x + 9, rect.position.y + 9, rect.size.x - 18, rect.size.y - 18),
			Color(border.r, border.g, border.b, 0.20), false, 1.0)
		return
	draw_rect(rect, fill)
	draw_rect(rect, border, false, 2.0)
	draw_rect(Rect2(rect.position.x + 5, rect.position.y + 5,
		rect.size.x - 10, rect.size.y - 10),
		Color(border.r, border.g, border.b, border.a * 0.30), false, 1.0)
	var cap := Color(1.0, 0.84, 0.56, minf(1.0, border.a + 0.15))
	for cx in [rect.position.x, rect.end.x - 8.0]:
		for cy in [rect.position.y, rect.end.y - 8.0]:
			draw_rect(Rect2(cx, cy, 8, 2), cap)
			draw_rect(Rect2(cx, cy, 2, 8), cap)

func _draw_floor_banner() -> void:
	var t := GameState.floorT + 1.8
	if t < -0.3:
		return
	var a := clampf((t + 0.3) / 0.5, 0.0, 1.0)
	var slide := clampf(t / 0.8, 0.0, 1.0)
	var fd := Floors.def(GameState.floor)
	var theme := int(fd.get("theme", 1))
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.01, 0.01, 0.025, 0.62 * a))
	draw_rect(Rect2(0, 196, Config.CANVAS_W, 168), Color(0.02, 0.018, 0.04, 0.55 * a))
	var tint: Color = Config.FLOOR_TINTS.get(theme, Color(1.0, 0.84, 0.42))
	var ty := 252.0 + (1.0 - slide) * 36.0
	var half := 150.0 * slide
	draw_rect(Rect2(480.0 - half, ty - 14.0, half * 2.0, 2.0), Color(tint.r, tint.g, tint.b, 0.55 * a))
	draw_rect(Rect2(480.0 - half, ty + 86.0, half * 2.0, 2.0), Color(tint.r, tint.g, tint.b, 0.42 * a))
	draw_rect(Rect2(476.0, ty - 20.0, 8, 8), Color(tint.r, tint.g, tint.b, 0.85 * a))
	draw_rect(Rect2(477.0, ty + 82.0, 6, 6), Color(tint.r, tint.g, tint.b, 0.75 * a))
	var chapter_line := String(fd.get("chapterTitle", "章节"))
	if Floors.is_chapter_start(GameState.floor):
		chapter_line = "新章节 · " + chapter_line
	_outline(chapter_line, 480, ty, 2.8, Color(tint.r, tint.g, tint.b, a), true)
	_outline("%s · %s" % [String(fd.get("code", "")), String(fd.get("themeName", "地牢"))],
		480, ty + 34, 4.4, Color(1, 1, 1, a), true)

func _draw_pause() -> void:
	if GameState.pausePage == 1:
		_draw_pause_build()
		return
	if GameState.pausePage == 2:
		_draw_pause_manual()
		return
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.02, 0.02, 0.04, 0.72))
	_panel_frame(Rect2(260, 112, 440, 368), Color(0.62, 0.47, 0.30, 0.78),
		Color(0.045, 0.042, 0.075, 0.94))
	_outline("已暂停", 480, 130, 4.2, Color(1, 1, 1), true)
	draw_rect(Rect2(420, 190, 120, 2), Color(0.62, 0.47, 0.30, 0.6))
	_txt("种子 %s (%d)" % [SeedCodec.encode(GameState.seed), GameState.seed], 480, 202, 1.5, Color(0.72, 0.84, 1.0), true)
	var pause_meta := "标准模式"
	if not String(GameState.run_config.get("dailyDate", "")).is_empty():
		pause_meta = "每日 " + String(GameState.run_config.get("dailyDate", ""))
	elif not String(GameState.run_config.get("challenge", "")).is_empty():
		var _ch_id := String(GameState.run_config.get("challenge", ""))
		pause_meta = "挑战 " + String(Challenges.def(_ch_id).get("cn", _ch_id))
	elif not (GameState.run_config.get("contracts", []) as Array).is_empty():
		pause_meta = "契约 " + ",".join(GameState.run_config.get("contracts", []))
	if bool(GameState.run_config.get("deep", false)):
		pause_meta += " · 深层"
	var _pause_limit := Modifiers.int_param("tickLimit", 0)
	if _pause_limit > 0:
		var _pause_remain := maxf(0.0, float(_pause_limit - GameState.tick) / float(Config.TICK_RATE))
		pause_meta += " · 剩余 %dS" % int(ceil(_pause_remain))
	_txt(pause_meta, 480, 222, 1.15, Color(0.9, 0.8, 0.62), true)
	_txt("P / ESC 继续", 480, 240, 1.7, Color(0.9, 0.9, 0.96), true)
	_txt("Q 返回主菜单", 480, 272, 1.5, Color(1, 0.84, 0.42), true)
	_txt("C 复制种子文本", 480, 300, 1.35, Color(0.75, 0.85, 1.0), true)
	_txt("M 静音 · T 音乐", 480, 324, 1.2, Color(0.62, 0.62, 0.72), true)
	draw_rect(Rect2(300, 344, 360, 1), Color(0.62, 0.47, 0.30, 0.35))
	_txt("小地图图例", 480, 352, 1.2, Color(0.82, 0.86, 0.94), true)
	_draw_minimap_legend(288, 372)
	_txt("Tab 构筑/手册 · 6 设置 · 空格 主动 · E 交互", 480, 456, 1.05, Color(1.0, 0.84, 0.42), true)

func _stat_rows() -> Array:
	var p: Dictionary = GameState.player
	var dmg := ProjectileSystem.tear_damage_preview(p)
	var shots := ProjectileSystem.tear_count_preview(p)
	var cd := ProjectileSystem.tear_interval_preview(p)
	var dps := dmg * float(shots) / cd
	var crit := float(p.get("critChance", 0.0))
	var crit_mul := float(p.get("critMul", 2.0))
	var luck := float(p.get("luck", 0.0))
	var disc := Economy.shop_discount(luck, BuildResolver.price_coupon(p))
	var soul_cap_h := Economy.soul_cap(p)
	var angel_ch := Deals.display_angel_chance()
	var deal_fixed := Deals.resolved_type_current_floor()
	return [
		["单发伤害", "%.2f" % dmg, "每秒伤害", "%.1f" % dps, "射击间隔", "%.2fs" % cd, "多重射击", "%d" % shots],
		["移动速度", "%d" % int(p.get("moveSpeed", 0.0)), "射程", "%.2f" % float(p.get("range", 0.5)),
			"弹速", "%d" % int(p.get("shotSpeed", 0.0)), "暴击", "%.0f%%×%.1f" % [crit * 100.0, crit_mul]],
		["幸运", "%.1f" % luck, "商店折扣", "%.0f%%" % (disc * 100.0), "魂心上限", "%.1f 颗" % (float(soul_cap_h) * 0.5),
			"魂心", "%d/%d 半格" % [int(p.get("soulHp", 0)), soul_cap_h]],
		["天使概率", "%.0f%%" % (angel_ch * 100.0), "恶魔概率", "%.0f%%" % ((1.0 - angel_ch) * 100.0),
			"本层无伤清房", "%d" % GameState.floorNoHitRooms, "本层受击", "%d%s" % [GameState.floorHits, "（已定）" if not deal_fixed.is_empty() else ""]],
	]

func _draw_pause_build() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.02, 0.02, 0.04, 0.80))
	_panel_frame(Rect2(64, 22, 832, 496), Color(0.62, 0.47, 0.30, 0.80),
		Color(0.04, 0.038, 0.068, 0.96))
	_outline("构筑 / 物品栏", 480, 34, 2.4, Color(1, 0.84, 0.42), true)
	var defs := _hud_owned_defs()
	var per_page := UiLayout.PAUSE_ITEMS_PER_PAGE
	var pages := maxi(1, int(ceil(float(defs.size()) / float(per_page))))
	var page := clampi(GameState.pauseItemPage, 0, pages - 1)
	_txt("道具 %d · 协同 %d/%d · 套装 %d/%d · 第 %d/%d 页" % [
		defs.size(), Depth.synergy_count(), Synergies.DEFS.size(),
		Sets.count(GameState.player), Sets.DEFS.size(), page + 1, pages],
		480, 66, 1.15, Color(0.86, 0.9, 1.0), true)
	var x0 := 82.0
	var y0 := 82.0
	var cw := 190.0
	var chh := 84.0
	for slot in range(per_page):
		var idx := page * per_page + slot
		if idx >= defs.size():
			break
		var def: Dictionary = defs[idx]
		var col := slot % 4
		var row := int(slot / 4)
		var cx := x0 + float(col) * (cw + 8.0)
		var cy := y0 + float(row) * (chh + 6.0)
		draw_rect(Rect2(cx, cy, cw, chh), Color(0.07, 0.065, 0.11, 0.92))
		draw_rect(Rect2(cx, cy, cw, chh), Color(0.62, 0.47, 0.30, 0.42), false, 1.0)
		var iid := String(def.get("id", ""))
		_draw_item_icon(iid, cx + 7.0, cy + 7.0, 26.0)
		var nm := String(def.get("cn", iid))
		var st_n := int((GameState.player.get("itemStacks", {}) as Dictionary).get(iid, 1))
		if st_n > 1:
			nm += " ×%d" % st_n
		_txt(nm, cx + 38.0, cy + 7.0, 1.0, Color(1.0, 0.92, 0.72))
		var kind := String(def.get("kind", "passive"))
		var kind_cn := "被动" if kind == "passive" else ("主动" if kind == "active" else "道具")
		if String(def.get("set", "")) != "":
			kind_cn += " · 套装件"
		_txt(kind_cn, cx + 38.0, cy + 21.0, 0.78, Color(0.62, 0.72, 0.9))
		var lines := _wrap_text(String(def.get("desc", "")), 0.78, cw - 16.0)
		var ly := cy + 38.0
		for li in range(mini(lines.size(), 3)):
			_txt(String(lines[li]), cx + 8.0, ly, 0.78, Color(0.84, 0.86, 0.94))
			ly += 13.0
	if defs.is_empty():
		_txt("尚未获得任何道具", 480, 170, 1.4, Color(0.65, 0.68, 0.8), true)
	# 属性面板
	var box := Rect2(78, 256, 788, 100)
	draw_rect(box, Color(0.055, 0.05, 0.088, 0.92))
	draw_rect(box, Color(0.62, 0.47, 0.30, 0.35), false, 1.0)
	_txt("角色属性", 88, 262, 0.9, Color(1.0, 0.84, 0.42))
	var rows := _stat_rows()
	for ri in range(rows.size()):
		var row: Array = rows[ri]
		for ci in range(4):
			var tx := 88.0 + float(ci) * 194.0
			var ty := 280.0 + float(ri) * 17.0
			_txt(String(row[ci * 2]), tx, ty, 0.76, Color(0.68, 0.74, 0.9))
			_txt(String(row[ci * 2 + 1]), tx + 68.0, ty, 0.82, Color(0.95, 0.95, 1.0))
	# 协同列表
	var syn_names: Array = []
	var syn: Dictionary = GameState.player.get("synergies", {})
	for k in syn.keys():
		var sd: Dictionary = Synergies.by_key(String(k))
		if not sd.is_empty():
			syn_names.append(String(sd.get("cn", k)))
	syn_names.sort()
	draw_rect(Rect2(92, 360, 776, 1), Color(0.62, 0.47, 0.30, 0.35))
	var syn_line := "协同：无" if syn_names.is_empty() else "协同：" + " ｜ ".join(syn_names)
	var syn_lines := _wrap_text(syn_line, 0.86, 760.0)
	for i in range(mini(syn_lines.size(), 2)):
		_txt(String(syn_lines[i]), 100, 366 + i * 13, 0.86, Color(0.95, 0.85, 0.62))
	# 套装进度
	var set_parts: Array = []
	for sp in Sets.progress(GameState.player):
		set_parts.append("%s %d/%d%s" % [String(sp["cn"]), int(sp["have"]), int(sp["need"]),
			"已成形" if bool(sp["active"]) else ""])
	_txt("套装：" + "  ".join(set_parts), 100, 396, 0.86, Color(0.72, 0.9, 0.78))
	_txt("魂心规则：魂心先扣、红心掉落/药水不回魂心；玻璃心额外半格仅在红心受损时生效",
		100, 414, 0.8, Color(0.66, 0.76, 0.92))
	_txt("Tab 下一页 · A/D 翻页 · 6/O 设置 · P/ESC 继续", 480, 466, 1.05, Color(1.0, 0.84, 0.42), true)

func _draw_manual_column(title: String, lines: Array, x: float, y: float, w: float) -> void:
	_txt(title, x, y, 1.0, Color(1.0, 0.84, 0.42))
	var ly := y + 18.0
	for raw in lines:
		for wl in _wrap_text(String(raw), 0.82, w):
			_txt(String(wl), x, ly, 0.82, Color(0.86, 0.88, 0.96))
			ly += 13.0
		ly += 3.0

func _draw_pause_manual() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.02, 0.02, 0.04, 0.80))
	_panel_frame(Rect2(64, 22, 832, 496), Color(0.62, 0.47, 0.30, 0.80),
		Color(0.04, 0.038, 0.068, 0.96))
	_outline("机制手册", 480, 34, 2.4, Color(1, 0.84, 0.42), true)
	_draw_manual_column("操作", [
		"WASD 移动",
		"方向键 / 鼠标左键 瞄准射击",
		"R 怒气 · 空格 主动 · B 炸弹 · E 交互",
		"P/ESC 暂停 · Tab 切换 信息/构筑/手册",
		"C 复制种子 · M 静音 · T 音乐 · 6 设置",
		"手柄：左摇杆移动，右摇杆瞄准，A 确认，X 主动，B 炸弹，Y 交互，RB 怒气，Start 暂停，Back 返回",
	], 84.0, 68.0, 248.0)
	_draw_manual_column("核心规则", [
		"生命按半心计：红心容器决定红心上限；魂心先扣，红心掉落/药水只回红心。",
		"敌人基础伤害 1 半格，第 3 章起 +1 半格；受伤后 2 秒无敌。",
		"魂心优先扣除；红心掉落/药水只回红心。",
		"怒气由造成伤害积累，按 R 释放角色大招；伤害随角色成长。",
		"Boss 护核：核心激活时减伤，打破核心进入 3 秒虚弱（双倍伤害），8 秒后重建。",
		"交易：清 Boss 后开启。天使免费二选一并附赠 1 颗魂心；恶魔支付红心容器换强力道具。",
		"交易概率随本层无伤清房提升、随受击/已买恶魔降低；跳过交易也会累积天使倾向。",
	], 356.0, 68.0, 248.0)
	_draw_manual_column("房间与成长", [
		"每层必出：起点 / 战斗 / Boss / 道具 / 宝藏 / 商店 / 隐藏。",
		"第 2 层起可能出：挑战 / 诅咒 / 牺牲 / 精英 / 宝库。",
		"挑战：两波清完得风险道具。诅咒房进门付 1 半心换风险道具与宝箱。",
		"牺牲房最多献祭 4 次（每次 1 半心），第 4 次大奖。宝库用 1 把钥匙换 2 件道具。",
		"隐藏房需贴邻两间普通房：清完相邻房后地图显示裂纹线索，在对应墙体裂纹处放炸弹炸开。",
		"靠近商店老板按 E 花 5 金币刷新未购买商品；靠近商店/基座会提示协同与套装进度。",
		"暂停构筑页可查看完整属性、协同与套装；每局从 80 件池中抽 36 件本局池。",
	], 628.0, 68.0, 248.0)
	_txt("Tab 下一页 · 6/O 设置 · P/ESC 继续", 480, 466, 1.05, Color(1.0, 0.84, 0.42), true)

func _draw_minimap_legend(x0: float, y0: float) -> void:
	# P6：战斗房（怪物头像）与已清战斗（对勾）分开列出；交易房区分天使/恶魔。
	var entries: Array = [
		["start", "起点"], ["boss", "Boss"], ["item", "道具"], ["treasure", "宝藏"], ["shop", "商店"],
		["secret", "隐藏(?)"], ["challenge", "挑战"], ["curse", "诅咒"], ["sacrifice", "牺牲"], ["vault", "宝库"],
		["elite", "精英"], ["deal", "天使"], ["deal", "恶魔"],
		["combat", "战斗（怪物）"], ["combat", "已清战斗"], ["clue", "裂纹线索"],
	]
	for i in range(entries.size()):
		var ex := x0 + float(i % 5) * 80.0
		var ey := y0 + float(int(i / 5)) * 18.0
		var rtype := String(entries[i][0])
		var cleared := i == 14
		var stub := {"type": rtype, "visited": true, "cleared": cleared,
			"dealType": "angel" if i == 11 else "devil"}
		var col: Color = Config.MINIMAP_COLORS.get("secret" if rtype == "clue" else rtype,
			Config.MINIMAP_COLORS["combat"])
		draw_rect(Rect2(ex, ey, 13, 13), Color(col.r * 0.36 + 0.02, col.g * 0.36 + 0.02,
			col.b * 0.40 + 0.03, 0.95))
		draw_rect(Rect2(ex, ey, 13, 13), Color(minf(1.0, col.r * 0.88 + 0.10),
			minf(1.0, col.g * 0.88 + 0.10), minf(1.0, col.b * 0.88 + 0.12), 0.90),
			false, 1.0)
		var lkind := "crack" if rtype == "clue" else String(MinimapView.icon_for(stub))
		_draw_map_icon(lkind, ex + 6.5, ey + 6.5, 15.0,
			Color(1.0, 0.95, 0.82, 0.96), false)
		_txt(String(entries[i][1]), ex + 17.0, ey, 0.92, Color(0.82, 0.86, 0.94))

func _draw_death() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.055, 0.018, 0.03, 0.84))
	draw_rect(Rect2(0, 0, Config.CANVAS_W, 120), Color(0.12, 0.02, 0.04, 0.35))
	draw_rect(Rect2(0, 420, Config.CANVAS_W, 120), Color(0.02, 0.0, 0.01, 0.45))
	_panel_frame(Rect2(236, 92, 488, 384), Color(0.74, 0.30, 0.36, 0.82),
		Color(0.07, 0.032, 0.048, 0.94))
	_outline("啊哦！", 480, 112, 5.2, Color(1.0, 0.55, 0.62), true)
	var p: Dictionary = GameState.player
	_txt("%s没能逃出诅咒地牢" % String(p.get("name", "")), 480, 178, 1.8, Color(1, 1, 1), true)
	draw_rect(Rect2(410, 210, 140, 2), Color(0.74, 0.30, 0.36, 0.55))
	draw_rect(Rect2(306, 232, 348, 104), Color(0.03, 0.02, 0.03, 0.55))
	draw_rect(Rect2(306, 232, 348, 104), Color(0.74, 0.30, 0.36, 0.22), false, 1.0)
	_txt("楼层 %s      击杀 %d" % [Floors.code_for(GameState.floor), GameState.kills], 480, 248, 1.8, Color(1, 1, 1), true)
	_txt("道具 %d" % GameState.itemsTaken, 480, 282, 1.7, Color(0.9, 0.9, 0.94), true)
	_txt("种子 %s" % SeedCodec.encode(GameState.seed), 480, 310, 1.5, Color(0.72, 0.84, 1.0), true)
	if int(floor(GameState.time * 2.0)) % 2 == 0:
		_txt("按回车再来一局", 480, 372, 1.8, Color(1, 0.84, 0.42), true)
	_txt("C 复制种子 · Q 返回主菜单", 480, 424, 1.35, Color(0.8, 0.8, 0.9), true)

func _draw_win() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.022, 0.045, 0.032, 0.84))
	draw_rect(Rect2(0, 0, Config.CANVAS_W, 120), Color(0.10, 0.22, 0.08, 0.22))
	_panel_frame(Rect2(236, 88, 488, 392), Color(0.62, 0.84, 0.44, 0.78),
		Color(0.035, 0.065, 0.045, 0.94))
	_outline("通 关 ！", 480, 108, 5.6, Color(0.62, 0.94, 0.42), true)
	var p: Dictionary = GameState.player
	_txt("%s · 结局「%s」" % [String(p.get("name", "")), GameState.ending], 480, 176, 1.7, Color(1, 1, 1), true)
	draw_rect(Rect2(410, 208, 140, 2), Color(0.62, 0.84, 0.44, 0.55))
	draw_rect(Rect2(306, 230, 348, 140), Color(0.02, 0.035, 0.03, 0.55))
	draw_rect(Rect2(306, 230, 348, 140), Color(0.62, 0.84, 0.44, 0.22), false, 1.0)
	_txt("抵达楼层 %s      用时 %d 秒" % [Floors.code_for(GameState.floor), int(GameState.runTimer)],
		480, 246, 1.7, Color(1, 1, 1), true)
	_txt("击杀数 %d" % GameState.kills, 480, 278, 1.7, Color(0.9, 0.95, 0.9), true)
	_txt("获得道具 %d" % GameState.itemsTaken, 480, 306, 1.7, Color(0.9, 0.95, 0.9), true)
	_txt("种子 %s" % SeedCodec.encode(GameState.seed), 480, 336, 1.45, Color(0.72, 0.84, 1.0), true)
	_txt(Endings.desc(GameState.ending), 480, 358, 1.2, Color(0.8, 0.9, 0.78), true)
	if int(floor(GameState.time * 2.0)) % 2 == 0:
		_txt("按 回车 / R / 空格 再来一局", 480, 398, 1.7, Color(1, 0.84, 0.42), true)
	_txt("C 复制种子 · Q 返回主菜单", 480, 444, 1.35, Color(0.8, 0.8, 0.9), true)

func _draw_title_backdrop() -> void:
	if _title_bg == null:
		_build_title_assets()
	if SpriteFactory.has_v2("ui_title_bg"):
		_draw_title_backdrop_v2()
		return
	if _title_bg != null:
		draw_texture_rect(_title_bg, Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H),
			false, Color(0.58, 0.56, 0.66))
	draw_rect(Rect2(0, 0, Config.CANVAS_W, 148), Color(0.02, 0.02, 0.045, 0.30))
	draw_rect(Rect2(0, 144, Config.CANVAS_W, 3), Color(0.02, 0.015, 0.03, 0.90))
	draw_rect(Rect2(0, 147, Config.CANVAS_W, 7), Color(0.0, 0.0, 0.0, 0.36))
	for i in range(8):
		draw_rect(Rect2(0, 372 + i * 21, Config.CANVAS_W, 21),
			Color(0.03, 0.025, 0.05, 0.06 + float(i) * 0.055))
	if _title_glow != null:
		draw_texture_rect(_title_glow, Rect2(480.0 - 210.0, 220.0 - 130.0, 420.0, 260.0),
			false, Color(1.0, 0.78, 0.50, 0.10))
	_draw_torch(92.0, 122.0)
	_draw_torch(868.0, 122.0)
	for i in range(18):
		var dx := fposmod(float(i) * 137.0 + GameState.time * (5.0 + float(i % 3) * 2.0), 960.0)
		var dy := 160.0 + fposmod(float(i) * 83.0, 330.0) 			+ sin(GameState.time * 0.8 + float(i)) * 10.0
		var da := 0.10 + 0.12 * (0.5 + 0.5 * sin(GameState.time * 1.7 + float(i) * 1.3))
		draw_rect(Rect2(dx, dy, 2, 2), Color(1.0, 0.86, 0.62, da))
	if _title_vignette != null:
		draw_texture_rect(_title_vignette, Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), false)

## art_v2 标题背景：预烘焙地窖大厅 + 动态壁炉火把 + 上升火星 + 暗角。
func _draw_title_backdrop_v2() -> void:
	# 场景 v3 定稿（青苔遗迹）标题背景：与对局场景同配色；缺失时回落旧标题背景。
	var v3p := "res://assets/scene_v3/c/title_bg.png"
	if _title_bg_v3 == null and ResourceLoader.exists(v3p):
		var r3 := load(v3p)
		if r3 is Texture2D:
			_title_bg_v3 = r3
	var bg: Texture2D = _title_bg_v3 if _title_bg_v3 != null else SpriteFactory.tex("ui_title_bg")
	if bg != null:
		draw_texture_rect(bg, Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), false)
	var tm := GameState.time
	# 两侧壁灯（新火把帧 + 暖光呼吸）
	for i in range(2):
		var tx := 104.0 if i == 0 else 856.0
		var top_y := 52.0
		var f := int(floor(tm * 9.0 + float(i) * 1.9)) & 3
		var tex := SpriteFactory.tex("torch_%d" % f)
		if _title_glow != null:
			var fl := 1.0 + 0.07 * sin(tm * 9.0 + float(i) * 2.1) + 0.03 * sin(tm * 17.0 + float(i))
			var gr := 118.0 * fl
			draw_texture_rect(_title_glow, Rect2(tx - gr, top_y + 28.0 - gr, gr * 2.0, gr * 2.0),
				false, Color(1.0, 0.56, 0.24, 0.30))
		if tex != null:
			draw_texture_rect(tex, Rect2(tx - 36.0, top_y, 72.0, 108.0), false)
	# 飘浮火星
	for i in range(26):
		var seed := float(i)
		var dx := fposmod(seed * 137.0 + sin(tm * 0.5 + seed) * 24.0, 960.0)
		var dy := 170.0 + fposmod(seed * 83.0 - tm * (9.0 + float(i % 3) * 4.0), 330.0)
		var da := 0.16 + 0.24 * (0.5 + 0.5 * sin(tm * 1.9 + seed * 1.3))
		draw_rect(Rect2(roundf(dx), roundf(dy), 2.0, 2.0), Color(1.0, 0.72, 0.36, da))
	if _title_vignette != null:
		draw_texture_rect(_title_vignette, Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), false, Color(1, 1, 1, 0.85))

func _draw_title() -> void:
	_draw_title_backdrop()
	var _v2_logo := SpriteFactory.has_v2("logo_title")
	if _v2_logo:
		var logo := SpriteFactory.tex("logo_title")
		# 标题呼吸微光（纯表现）
		var glow_pulse := 0.86 + 0.14 * sin(GameState.time * 1.6)
		if _title_glow != null:
			draw_texture_rect(_title_glow, Rect2(480.0 - 260.0, 8.0 - 20.0, 520.0, 150.0),
				false, Color(1.0, 0.62, 0.72, 0.10 * glow_pulse))
		draw_texture_rect(logo, Rect2(210, 2, 540, 132), false)
		_draw_nine(SpriteFactory.tex("ui_panel"), Rect2(300, 134, 360, 274), 16.0)
	else:
		_outline("朵朵的结合", 480, 34, 6.2, Color(1, 0.62, 0.70), true)
		_txt("主菜单", 480, 108, 2.0, Color(0.85, 0.85, 0.92), true)
		draw_rect(Rect2(396, 128, 168, 2), Color(1.0, 0.62, 0.70, 0.50))
		draw_rect(Rect2(388, 126, 6, 6), Color(1.0, 0.78, 0.52, 0.85))
		draw_rect(Rect2(566, 126, 6, 6), Color(1.0, 0.78, 0.52, 0.85))
		# Main menu panel: no character selection here; selection is the next screen.
		draw_rect(Rect2(300, 136, 360, 270), Color(0.045, 0.04, 0.075, 0.94))
		draw_rect(Rect2(300, 136, 360, 270), Color(0.80, 0.60, 0.36, 0.78), false, 2.0)
		draw_rect(Rect2(305, 141, 350, 260), Color(0.80, 0.60, 0.36, 0.26), false, 1.0)
		for cx in [300.0, 660.0]:
			for cy in [136.0, 406.0]:
				draw_rect(Rect2(cx, cy - 2, 10, 2), Color(1.0, 0.82, 0.52, 0.85))
				draw_rect(Rect2(cx, cy - 2, 2, 10), Color(1.0, 0.82, 0.52, 0.85))
	_txt("主菜单", 480, 148, 1.7, Color(1, 0.84, 0.42), true)
	var start_rect := UiLayout.TITLE_START
	var start_hover := GameState.titleHover == 7
	if _v2_logo:
		var _bpulse := 0.5 + 0.5 * sin(GameState.time * 3.0)
		if _title_glow != null:
			# 主按钮常亮暖光，悬停时更亮（纯表现）
			draw_texture_rect(_title_glow, Rect2(480.0 - 170.0, 166.0, 340.0, 140.0),
				false, Color(1.0, 0.70, 0.40, (0.20 if start_hover else 0.11) + 0.05 * _bpulse))
		_draw_nine(SpriteFactory.tex("ui_btn_active"), start_rect, 12.0, Color(1.0, 1.0, 1.0, 1.0 if start_hover else 0.94))
		_txt("开始游戏", 480, 189, 2.2, Color(1.0, 1.0, 0.94) if start_hover else Color(1.0, 0.95, 0.84), true)
	else:
		draw_rect(start_rect, Color(0.38, 0.20, 0.30, 0.95) if start_hover else Color(0.30, 0.16, 0.24, 0.92))
		draw_rect(start_rect, Color(1.0, 0.92, 0.62, 1.0) if start_hover else Color(1.0, 0.82, 0.52, 0.90), false, 2.0 if start_hover else 2.0)
		if start_hover:
			draw_rect(Rect2(start_rect.position.x + 4, start_rect.position.y + 4, start_rect.size.x - 8, 2), Color(1, 1, 1, 0.22))
		_txt("开始游戏", 480, 188, 2.3, Color(1.0, 1.0, 0.9) if start_hover else Color(1.0, 0.94, 0.80), true)
	var _tprof: Dictionary = MetaStore.load_profile()
	var _deep_unlocked := int(_tprof.get("wins", 0)) >= 1
	var _deep_label := "7 深层（通关解锁）"
	if _deep_unlocked:
		_deep_label = "7 深层：开" if GameState.titleDeep else "7 深层：关"
	var items := ["1 契约", "2 挑战", "3 每日", "4 档案", "5 种子码", "6 设置", _deep_label]
	for i in range(items.size()):
		var mr := UiLayout.title_menu_rect(i)
		var mhover := GameState.titleHover == i
		if mhover:
			if _v2_logo:
				_draw_nine(SpriteFactory.tex("ui_btn_hover"), mr, 8.0)
				var dx := mr.position.x + 12.0
				var dy := mr.position.y + 10.0
				draw_colored_polygon(PackedVector2Array([Vector2(dx, dy - 4.0), Vector2(dx + 4.0, dy), Vector2(dx, dy + 4.0), Vector2(dx - 4.0, dy)]), Color(1.0, 0.9, 0.6, 0.95))
			else:
				draw_rect(mr, Color(0.24, 0.19, 0.32, 0.92))
				draw_rect(mr, Color(1.0, 0.84, 0.52, 0.75), false, 1.0)
				draw_rect(Rect2(mr.position.x + 2, mr.position.y + 4, 3, mr.size.y - 8), Color(1.0, 0.84, 0.52, 0.9))
		var mcol := Color(1.0, 0.92, 0.62) if mhover else (Color(1.0, 0.84, 0.42) if (i == 6 and GameState.titleDeep) else Color(0.85, 0.85, 0.92))
		_txt(items[i], 480, 238 + i * 21, 1.2, mcol, true)
	_txt("开始游戏后选择角色（每日/挑战固定角色）", 480, 384, 0.9, Color(0.66, 0.66, 0.76), true)
	# Meta mode summary
	var meta_parts: Array = []
	var contract_detail := ""
	if not GameState.titleChallenge.is_empty():
		var chd: Dictionary = Challenges.def(GameState.titleChallenge)
		meta_parts.append("挑战 · " + String(chd.get("cn", GameState.titleChallenge)))
		contract_detail = "规则：" + String(chd.get("desc", ""))
	elif not GameState.titleContracts.is_empty():
		var cnames: Array = []
		for cid in GameState.titleContracts:
			var cdef: Dictionary = Contracts.def(String(cid))
			cnames.append("%s(%d)" % [String(cdef.get("cn", cid)), int(cdef.get("points", 0))])
		meta_parts.append("契约 · " + " + ".join(cnames))
		meta_parts.append("契约点 %d" % Contracts.total_points(GameState.titleContracts))
		var cm: Dictionary = Modifiers.resolve(GameState.titleContracts, GameState.titleChallenge)
		var cbits: Array = []
		if not is_equal_approx(float(cm.get("enemyHpMul", 1.0)), 1.0):
			cbits.append("敌HP×%.2f" % float(cm["enemyHpMul"]))
		if int(cm.get("enemyDmgAdd", 0)) != 0:
			cbits.append("敌伤+%d半格" % int(cm["enemyDmgAdd"]))
		if not is_equal_approx(float(cm.get("coinDropMul", 1.0)), 1.0):
			cbits.append("金币×%.2f" % float(cm["coinDropMul"]))
		if int(cm.get("startBombsDelta", 0)) != 0:
			cbits.append("炸弹%+d" % int(cm["startBombsDelta"]))
		if int(cm.get("redContainersDelta", 0)) != 0:
			cbits.append("红心容器%+d半格" % int(cm["redContainersDelta"]))
		if not is_equal_approx(float(cm.get("damageMul", 1.0)), 1.0):
			cbits.append("伤害×%.2f" % float(cm["damageMul"]))
		if bool(cm.get("curseFromFloor1", false)):
			cbits.append("首层诅咒")
		if int(cm.get("eliteExtra", 0)) != 0:
			cbits.append("精英+%d" % int(cm["eliteExtra"]))
		if not is_equal_approx(float(cm.get("eliteHpMul", 1.0)), 1.0):
			cbits.append("精英HP×%.2f" % float(cm["eliteHpMul"]))
		contract_detail = "效果：" + "  ".join(cbits)
	if not GameState.titleDaily.is_empty():
		meta_parts.append("每日 · " + GameState.titleDaily)
	if GameState.titleSeedOverride >= 0:
		meta_parts.append("种子码 · " + SeedCodec.encode(GameState.titleSeedOverride))
	if GameState.titleDeep:
		meta_parts.append("深层模式 · 最多 12 层")
	var meta_line := "标准模式"
	if not meta_parts.is_empty():
		meta_line = "  ".join(meta_parts)
	_txt(meta_line, 480, 414, 1.15, Color(1, 0.84, 0.42), true)
	if not contract_detail.is_empty():
		_txt(contract_detail, 480, 430, 0.95, Color(0.78, 0.86, 1.0), true)
	_txt("鼠标点击选项，或：回车/空格 开始 · 1 契约 · 2 挑战 · 3 每日 · 4 档案 · 5 种子码 · 6 设置 · 7 深层", 480, 452, 0.78, Color(0.72, 0.76, 0.9), true)
	if GameState.titleArchiveOpen:
		_draw_meta_archive()
	if Controls.text_mode:
		_draw_seed_input()

func _draw_select() -> void:
	_draw_title_backdrop()
	var _v2_ui := SpriteFactory.has_v2("ui_panel")
	var _forced := ""
	if not GameState.titleDaily.is_empty():
		_forced = "每日模式固定角色"
	elif not GameState.titleChallenge.is_empty():
		_forced = "挑战模式固定角色"
	if _v2_ui:
		if _title_glow != null:
			draw_texture_rect(_title_glow, Rect2(480.0 - 210.0, 4.0, 420.0, 100.0), false, Color(1.0, 0.62, 0.72, 0.12))
		_outline("选择你的角色", 480, 22, 4.8, Color(1.0, 0.86, 0.60), true)
		draw_rect(Rect2(396, 70, 168, 2), Color(1.0, 0.78, 0.52, 0.55))
		draw_rect(Rect2(388, 68, 6, 6), Color(1.0, 0.84, 0.56, 0.9))
		draw_rect(Rect2(566, 68, 6, 6), Color(1.0, 0.84, 0.56, 0.9))
		_txt("选择后按回车开始冒险", 480, 78, 1.6, Color(0.92, 0.88, 0.9), true)
		if not _forced.is_empty():
			_txt(_forced + " · 自动选择", 480, 104, 1.25, Color(1.0, 0.84, 0.42), true)
	else:
		_outline("选择你的角色", 480, 30, 5.2, Color(1, 0.62, 0.70), true)
		_txt("选择后按回车开始冒险", 480, 104, 1.8, Color(0.85, 0.85, 0.92), true)
		if not _forced.is_empty():
			_txt(_forced + " · 自动选择", 480, 148, 1.25, Color(1.0, 0.84, 0.42), true)
		draw_rect(Rect2(396, 128, 168, 2), Color(1.0, 0.62, 0.70, 0.50))
		draw_rect(Rect2(388, 126, 6, 6), Color(1.0, 0.78, 0.52, 0.85))
		draw_rect(Rect2(566, 126, 6, 6), Color(1.0, 0.78, 0.52, 0.85))
	var sel_indices: Array = Characters.selectable_indices(GameState.unlocked_characters)
	if sel_indices.is_empty():
		sel_indices = [0]
	var center := GameState.selChar
	var center_pos := sel_indices.find(center)
	if center_pos < 0:
		center_pos = 0
		center = int(sel_indices[0])
	var order: Array = []
	for k in range(-1, 2):
		var idx := int(sel_indices[int(posmod(center_pos + k, sel_indices.size()))])
		order.append({"idx": idx, "d": absf(float(k)), "signed": k})
	order.sort_custom(func(a, b): return a["d"] > b["d"])
	for item in order:
		var idx: int = item["idx"]
		var d: float = item["d"]
		var c: Dictionary = Characters.by_index(idx)
		var key := Characters.hero_key(String(c["id"]))
		var tex := SpriteFactory.tex(key + "_0")
		if tex == null:
			continue
		var w := 0.0
		var h := 0.0
		var _hero_v2 := SpriteFactory.has_v2(key + "_0")
		if _hero_v2:
			# art_v2 原生高精度精灵：按美术像素展示（中心约 1.95×，两侧 1.32×）
			var psz := SpriteFactory.pixel_size_of(key + "_0")
			var ks := 1.32 + 0.62 * (1.0 - d)
			w = psz.x * ks
			h = psz.y * ks
		else:
			var sc := 2.7 + 1.5 * (1.0 - d)
			var lsz := SpriteFactory.size_of(key + "_0")
			w = lsz.x * sc
			h = lsz.y * sc
		var px := 480.0 + float(item["signed"]) * 236.0
		var alpha := (0.78 + 0.22 * (1.0 - d)) if _hero_v2 else (0.4 + 0.6 * (1.0 - d))
		var bob := sin(GameState.time * 2.2) * 2.2 if d < 0.5 else 0.0
		if d < 0.5 and _title_glow != null:
			var cc := Color(String(c["color"]))
			draw_texture_rect(_title_glow, Rect2(px - 132.0, 264.0 - 192.0, 264.0, 238.0),
				false, Color(cc.r, cc.g, cc.b, 0.26))
		draw_set_transform(Vector2(px, 264.0 + 2.0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 58.0 * (1.0 - 0.22 * d), Color(0.02, 0.015, 0.04, 0.56 * alpha))
		if d < 0.5:
			# 选中角色的地面光环（角色主色）
			var rc := Color(String(c["color"]))
			var pr := 0.6 + 0.4 * sin(GameState.time * 2.6)
			draw_arc(Vector2.ZERO, 72.0 + 3.0 * pr, 0.0, TAU, 36, Color(rc.r, rc.g, rc.b, 0.55 + 0.25 * pr), 3.0)
			draw_arc(Vector2.ZERO, 82.0 + 3.0 * pr, -0.4, 0.4, 10, Color(1.0, 0.9, 0.7, 0.55), 2.0)
			draw_arc(Vector2.ZERO, 82.0 + 3.0 * pr, PI - 0.4, PI + 0.4, 10, Color(1.0, 0.9, 0.7, 0.55), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(px - w * 0.5, 264.0 + bob - h, w, h), false,
			Color(1, 1, 1, alpha))
	var lh := GameState.selectHover == 0
	var rh := GameState.selectHover == 1
	if _v2_ui:
		if _title_glow != null:
			for side in [0, 1]:
				var hov := lh if side == 0 else rh
				var gx := 44.0 if side == 0 else 916.0
				draw_texture_rect(_title_glow, Rect2(gx - 54.0, 264.0 - 54.0, 108.0, 108.0), false,
					Color(1.0, 0.78, 0.46, 0.24 if hov else 0.07))
		_outline("<", 32, 248, 3.4, Color(1.0, 0.96, 0.74) if lh else Color(1, 0.84, 0.52, 0.85), true)
		_outline(">", 924, 248, 3.4, Color(1.0, 0.96, 0.74) if rh else Color(1, 0.84, 0.52, 0.85), true)
	else:
		draw_rect(UiLayout.SELECT_LEFT, Color(0.24, 0.19, 0.32, 0.55 if lh else 0.0))
		draw_rect(UiLayout.SELECT_RIGHT, Color(0.24, 0.19, 0.32, 0.55 if rh else 0.0))
		_outline("<", 34, 228, 4.0, Color(1.0, 0.94, 0.66) if lh else Color(1, 0.84, 0.42), true)
		_outline(">", 926, 228, 4.0, Color(1.0, 0.94, 0.66) if rh else Color(1, 0.84, 0.42), true)
	var sel: Dictionary = Characters.by_index(center)
	if _v2_ui:
		_draw_nine(SpriteFactory.tex("ui_panel"), Rect2(160, 318, 640, 108), 16.0)
		draw_rect(Rect2(192, 342, 4, 48), Color(String(sel["color"])))
		draw_rect(Rect2(788, 342, 4, 48), Color(String(sel["color"])))
	else:
		draw_rect(Rect2(170, 322, 620, 100), Color(0.045, 0.04, 0.075, 0.90))
		draw_rect(Rect2(170, 322, 620, 100), Color(0.80, 0.60, 0.36, 0.78), false, 2.0)
		draw_rect(Rect2(175, 327, 610, 90), Color(0.80, 0.60, 0.36, 0.26), false, 1.0)
		for cx in [170.0, 786.0]:
			for cy in [322.0, 422.0]:
				draw_rect(Rect2(cx, cy - 2, 10, 2), Color(1.0, 0.82, 0.52, 0.85))
				draw_rect(Rect2(cx, cy - 2, 2, 10), Color(1.0, 0.82, 0.52, 0.85))
		draw_rect(Rect2(170, 322, 620, 2), Color(1.0, 0.82, 0.52, 0.65))
	_txt(String(sel["name"]), 480, 330, 3.2, Color(String(sel["color"])), true)
	_txt("大招 · " + String(sel["rageName"]), 480, 366, 1.8, Color(1, 0.84, 0.42), true)
	_txt("生命 %d  伤害 %.1f  射速 %.2f  移速 %d" % [
		int(sel["maxHearts"]), float(sel["damage"]), float(sel["fireCd"]), int(sel["moveSpeed"])],
		480, 394, 1.4, Color(0.85, 0.85, 0.92), true)
	_txt(String(sel["rageDesc"]), 480, 428, 1.5, Color(0.75, 0.75, 0.85), true)
	var kit_parts: Array = []
	var start_passive: Variant = sel.get("startPassive", null)
	if start_passive is Dictionary:
		var pd: Dictionary = start_passive
		kit_parts.append("被动 · %s：%s" % [String(pd.get("cn", "")),
			String(pd.get("desc", "")).replace("专属初始被动：", "")])
	var start_active: Variant = sel.get("startActive", null)
	if start_active is Dictionary:
		var ad: Dictionary = start_active
		kit_parts.append("主动 · %s：%s" % [String(ad.get("cn", "")), String(ad.get("desc", ""))])
	if not kit_parts.is_empty():
		_txt("初始 · " + " ｜ ".join(kit_parts), 480, 446, 0.88, Color(0.72, 0.86, 0.98), true)
	var _nav_hint := "A/D 或点击箭头换角色" if _forced.is_empty() else "固定角色（不可切换）"
	_txt("%s · 点击角色 / 回车开始 · Esc / Q 返回主菜单" % _nav_hint, 480, 470, 1.2, Color(0.72, 0.76, 0.9), true)

func _ui_panel_btn(rect: Rect2, label: String, active: bool, hover: bool, alpha: float = 1.0) -> void:
	if SpriteFactory.has_v2("ui_btn"):
		var v2k := "ui_btn_active" if active else ("ui_btn_hover" if hover else "ui_btn")
		_draw_nine(SpriteFactory.tex(v2k), rect, 8.0, Color(1, 1, 1, alpha))
		var col2 := Color(1.0, 0.94, 0.72, alpha) if (active or hover) else Color(0.82, 0.84, 0.94, alpha)
		var ty2 := rect.position.y + maxf(3.0, (rect.size.y - 12.0) * 0.5)
		_txt(label, rect.position.x + rect.size.x * 0.5, ty2, 1.0, col2, true)
		return
	var fill := Color(0.2, 0.16, 0.28, 0.95) if active else (Color(0.16, 0.13, 0.23, 0.95) if hover else Color(0.06, 0.055, 0.09, 0.8))
	var border := Color(1.0, 0.84, 0.52, 0.95) if (active or hover) else Color(0.5, 0.42, 0.36, 0.45)
	draw_rect(rect, Color(fill.r, fill.g, fill.b, fill.a * alpha))
	draw_rect(rect, Color(border.r, border.g, border.b, border.a * alpha), false, 1.0)
	var col := Color(1.0, 0.92, 0.66, alpha) if (active or hover) else Color(0.78, 0.8, 0.92, alpha)
	var ty := rect.position.y + maxf(3.0, (rect.size.y - 12.0) * 0.5)
	_txt(label, rect.position.x + rect.size.x * 0.5, ty, 1.0, col, true)

func _draw_meta_archive() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.015, 0.012, 0.03, 0.92))
	_panel_frame(UiLayout.ARCHIVE_PANEL, Color(0.62, 0.47, 0.30, 0.85), Color(0.035, 0.03, 0.06, 0.97))
	_outline("档案 / 图鉴", 440, 33, 2.4, Color(1, 0.84, 0.42), true)
	var mp := Controls.live_mouse_pos()
	var page := int(posmod(GameState.archivePage, 3))
	var tab_names := ["历史 / 解锁", "道具图鉴", "敌人与结局"]
	for i in range(3):
		var tr: Rect2 = UiLayout.ARCHIVE_TABS[i]
		var thover := tr.has_point(mp)
		_ui_panel_btn(tr, String(tab_names[i]), i == page, thover)
	_ui_panel_btn(UiLayout.ARCHIVE_CLOSE, "关闭", false, UiLayout.ARCHIVE_CLOSE.has_point(mp))
	var prof: Dictionary = MetaStore.load_profile()
	if page == 0:
		_draw_archive_history(prof)
	elif page == 1:
		_draw_archive_items(prof)
	else:
		_draw_archive_world(prof)
	_txt("鼠标点击标签/条目/翻页 · A/D 或滚轮翻页 · C 清空历史 · Esc 关闭", 480, 490, 0.82, Color(1, 0.84, 0.42), true)

func _draw_archive_history(prof: Dictionary) -> void:
	var hist: Dictionary = MetaStore.load_history()
	_txt("局数 %d   通关 %d   解锁 %d/%d" % [int(prof.get("runs", 0)), int(prof.get("wins", 0)),
		(prof.get("unlockedItems", []) as Array).size(), Items.DEFS.size()], 480, 106, 1.15, Color(0.9, 0.92, 1.0), true)
	_txt("图鉴：道具 %d/%d（已发现）· 敌人 %d/%d · 房间 %d · 结局 %d/3" % [
		(prof.get("discoveredItems", []) as Array).size(), Items.DEFS.size(),
		(prof.get("discoveredEnemies", []) as Array).size(), Enemies.DEFS.size(),
		(prof.get("discoveredRooms", []) as Array).size(), (prof.get("endings", []) as Array).size()],
		480, 126, 0.95, Color(0.78, 0.82, 0.94), true)
	_txt("最近历史（最近 5 局）", 140, 148, 1.1, Color(1, 0.84, 0.42))
	var runs: Array = hist.get("runs", [])
	var n := mini(5, runs.size())
	if n == 0:
		_txt("暂无历史记录 · 完成一局后会记录种子/角色/模式/结果/击杀/用时", 480, 196, 0.95, Color(0.68, 0.7, 0.8), true)
	for i in range(n):
		var e: Dictionary = runs[runs.size() - 1 - i]
		var mode := String(e.get("mode", "normal"))
		var line1 := "%s · %s · %s · %s · 层%d · %s" % [
			String(e.get("seedCode", "")), String(e.get("character", "")), mode,
			String(e.get("ending", e.get("result", ""))), int(e.get("floor", 0)),
			"胜" if String(e.get("result", "")) == "victory" else "败"]
		var items_n := (e.get("items", []) as Array).size()
		var time_s := int(float(e.get("time", 0.0)))
		var line2 := "击杀 %d · 用时 %d:%02d · 道具 %d · 难度/规则 %s" % [
			int(e.get("kills", 0)), int(time_s / 60), time_s % 60, items_n,
			String(e.get("rulesetVersion", "-"))]
		var y := 168 + i * 30
		_txt(line1, 140, y, 0.95, Color(0.88, 0.9, 0.98))
		_txt(line2, 156, y + 13, 0.75, Color(0.62, 0.66, 0.78))
	_txt("解锁进度", 140, 326, 1.1, Color(1, 0.84, 0.42))
	var hints: Array = MetaStore.unlock_hints(prof)
	for i in range(hints.size()):
		var h: Dictionary = hints[i]
		var done := bool(h.get("done", false))
		var mark := "已解锁" if done else String(h.get("progress", ""))
		var col := Color(0.62, 1.0, 0.72) if done else Color(0.82, 0.86, 0.96)
		_txt("%s  [%s]  %s" % [String(h.get("name", "")), mark, String(h.get("desc", ""))],
			156, 344 + i * 18, 0.85, col)
	var hover_clear := UiLayout.ARCHIVE_CLEAR.has_point(Controls.live_mouse_pos())
	var clear_label := "确认清空历史？" if GameState.titleClearHistoryConfirm else "清空历史（二次确认）"
	draw_rect(UiLayout.ARCHIVE_CLEAR, Color(0.24, 0.09, 0.12, 0.9) if (hover_clear or GameState.titleClearHistoryConfirm) else Color(0.08, 0.06, 0.09, 0.85))
	draw_rect(UiLayout.ARCHIVE_CLEAR, Color(1.0, 0.55, 0.55, 0.9) if (hover_clear or GameState.titleClearHistoryConfirm) else Color(0.55, 0.4, 0.4, 0.5), false, 1.0)
	_txt(clear_label, UiLayout.ARCHIVE_CLEAR.position.x + UiLayout.ARCHIVE_CLEAR.size.x * 0.5,
		UiLayout.ARCHIVE_CLEAR.position.y + 6.0, 0.82, Color(1.0, 0.66, 0.66), true)

func _draw_archive_items(prof: Dictionary) -> void:
	var discovered: Dictionary = {}
	for id in (prof.get("discoveredItems", []) as Array):
		discovered[String(id)] = true
	var unlocked: Dictionary = {}
	for id in (prof.get("unlockedItems", []) as Array):
		unlocked[String(id)] = true
	var items: Array = Items.DEFS
	var pages := maxi(1, int(ceil(float(items.size()) / float(UiLayout.ARCHIVE_ITEM_PER_PAGE))))
	var page := clampi(GameState.archiveListPage, 0, pages - 1)
	var sel := clampi(GameState.archiveSelected, 0, items.size() - 1)
	var mp := Controls.live_mouse_pos()
	for slot in range(UiLayout.ARCHIVE_ITEM_PER_PAGE):
		var idx := page * UiLayout.ARCHIVE_ITEM_PER_PAGE + slot
		if idx >= items.size():
			break
		var d: Dictionary = items[idx]
		var iid := String(d.get("id", ""))
		var cell := UiLayout.archive_item_cell(slot)
		var hover := cell.has_point(mp)
		var selected := idx == sel
		var found := discovered.has(iid)
		if selected:
			draw_rect(cell, Color(0.22, 0.17, 0.30, 0.96))
			draw_rect(cell, Color(1.0, 0.84, 0.52, 0.95), false, 1.5)
		elif hover:
			draw_rect(cell, Color(0.13, 0.11, 0.2, 0.95))
			draw_rect(cell, Color(0.8, 0.62, 0.4, 0.7), false, 1.0)
		else:
			draw_rect(cell, Color(0.055, 0.05, 0.085, 0.85))
			draw_rect(cell, Color(0.3, 0.26, 0.3, 0.45), false, 1.0)
		_draw_item_icon(iid, cell.position.x + 6.0, cell.position.y + 7.0, 20.0, 1.0 if found else 0.45)
		_txt(String(d.get("cn", iid)), cell.position.x + 30.0,
			cell.position.y + 9.0, 0.9, Color(1.0, 0.9, 0.7) if found else Color(0.62, 0.64, 0.74))
		if found:
			draw_circle(Vector2(cell.position.x + 148.0, cell.position.y + 17.0), 2.5, Color(0.55, 0.95, 0.65))
	# 详情面板
	var dr := UiLayout.ARCHIVE_DETAIL
	draw_rect(dr, Color(0.05, 0.045, 0.08, 0.92))
	draw_rect(dr, Color(0.62, 0.47, 0.30, 0.5), false, 1.0)
	var dsel: Dictionary = items[sel]
	var sid := String(dsel.get("id", ""))
	var sfound := discovered.has(sid)
	var s_unlocked := unlocked.has(sid)
	var dx := dr.position.x + 10.0
	var dy := dr.position.y + 8.0
	_draw_item_icon(sid, dx, dy, 32.0, 1.0 if sfound else 0.5)
	_txt(String(dsel.get("cn", sid)), dx + 40.0, dy + 1.0, 1.15, Color(1.0, 0.92, 0.72))
	var kind := String(dsel.get("kind", "passive"))
	var kind_cn := "被动" if kind == "passive" else ("主动" if kind == "active" else "道具")
	var tier := String(dsel.get("tier", "common"))
	var tier_cn := "普通" if tier == "common" else ("稀有" if tier == "rare" else ("史诗" if tier == "epic" else tier))
	if bool(dsel.get("stack", false)):
		kind_cn += " · 可叠加"
	_txt("%s · %s" % [kind_cn, tier_cn], dx, dy + 38.0, 0.9, Color(0.72, 0.8, 0.96))
	var pool_names: Array = []
	for pid in (dsel.get("pools", []) as Array):
		match String(pid):
			"treasure": pool_names.append("宝藏")
			"shop": pool_names.append("商店")
			"boss": pool_names.append("Boss")
			"deal_devil": pool_names.append("恶魔")
			"deal_angel": pool_names.append("天使")
			"risk": pool_names.append("风险")
	var pool_txt := "池：" + ("、".join(pool_names) if not pool_names.is_empty() else "—")
	_txt(pool_txt, dx, dy + 54.0, 0.82, Color(0.78, 0.82, 0.94))
	var set_id := String(dsel.get("set", ""))
	if not set_id.is_empty():
		_txt("套装：" + Sets.cn(set_id), dx, dy + 70.0, 0.82, Color(0.7, 0.95, 0.8))
	var desc_lines := _wrap_text(String(dsel.get("desc", "")), 0.88, dr.size.x - 20.0)
	var ly := dy + 88.0
	for li in range(mini(desc_lines.size(), 4)):
		_txt(String(desc_lines[li]), dx, ly, 0.88, Color(0.9, 0.9, 0.96))
		ly += 14.0
	# 相关协同（配方 + 当前对局是否已激活）
	var syns := Synergies.involving(sid)
	if not syns.is_empty():
		_txt("相关协同", dx, ly + 3.0, 0.82, Color(1.0, 0.82, 0.5))
		ly += 17.0
		var shown := 0
		for si in range(syns.size()):
			if shown >= 3:
				break
			var sd: Dictionary = syns[si]
			var need_txt := Synergies.need_cn(sd.get("need", []))
			var on_text := "（已激活）" if Synergies.has_syn(GameState.player, String(sd["key"])) else ""
			for wl_s in _wrap_text("· %s：%s%s" % [String(sd.get("cn", "")), need_txt, on_text], 0.76, dr.size.x - 20.0):
				_txt(String(wl_s), dx, ly, 0.76, Color(0.86, 0.88, 0.98))
				ly += 12.0
			shown += 1
		if syns.size() > 3:
			_txt("…另有 %d 组" % (syns.size() - 3), dx, ly, 0.72, Color(0.72, 0.74, 0.86))
			ly += 12.0
	var status_y := maxf(ly + 6.0, dr.position.y + dr.size.y - 66.0)
	if not s_unlocked:
		_txt("未解锁", dx, status_y, 0.9, Color(1.0, 0.55, 0.55))
		var hint_txt := "查看档案页解锁条件"
		for h in MetaStore.unlock_hints(prof):
			if String(h.get("id", "")) == sid:
				hint_txt = String(h.get("desc", hint_txt))
		for wl in _wrap_text("条件：" + hint_txt, 0.78, dr.size.x - 20.0):
			status_y += 14.0
			_txt(String(wl), dx, status_y, 0.78, Color(0.9, 0.72, 0.62))
	else:
		_txt("已发现" if sfound else "未发现（在冒险中获得后记录）", dx, status_y, 0.85,
			Color(0.62, 1.0, 0.72) if sfound else Color(0.7, 0.72, 0.84))
	_txt("道具 %d/%d" % [sel + 1, items.size()], dx, dr.position.y + dr.size.y - 22.0, 0.8, Color(0.62, 0.66, 0.8))
	# 翻页
	var hover_prev := UiLayout.ARCHIVE_PREV.has_point(mp)
	var hover_next := UiLayout.ARCHIVE_NEXT.has_point(mp)
	_ui_panel_btn(UiLayout.ARCHIVE_PREV, "上一页", false, hover_prev, 1.0 if pages > 1 else 0.4)
	_ui_panel_btn(UiLayout.ARCHIVE_NEXT, "下一页", false, hover_next, 1.0 if pages > 1 else 0.4)
	_txt("第 %d / %d 页（滚轮翻页）" % [page + 1, pages], 310, 410, 0.85, Color(0.8, 0.84, 0.95), true)

func _boss_floors(name: String) -> String:
	var parts: Array = []
	for f in Floors.FLOORS:
		if String(f.get("boss", "")) == name:
			parts.append(String(f.get("code", "")))
	return "、".join(parts)

func _draw_archive_world(prof: Dictionary) -> void:
	var seen_e: Dictionary = {}
	for id in (prof.get("discoveredEnemies", []) as Array):
		seen_e[String(id)] = true
	var mp := Controls.live_mouse_pos()
	var keys: Array = []
	for k0 in Enemies.DEFS.keys():
		if not Enemies.is_boss(String(k0)):
			keys.append(String(k0))
	for b0 in Enemies.BOSS_IDS:
		keys.append(String(b0))
	var sel := clampi(GameState.archiveSelected, 0, keys.size() - 1)
	for i in range(keys.size()):
		var name := String(keys[i])
		var cell := UiLayout.archive_enemy_cell(i)
		var hover := cell.has_point(mp)
		var selected := i == sel
		var found := seen_e.has(name)
		if selected:
			draw_rect(cell, Color(0.22, 0.17, 0.30, 0.96))
			draw_rect(cell, Color(1.0, 0.84, 0.52, 0.95), false, 1.5)
		elif hover:
			draw_rect(cell, Color(0.13, 0.11, 0.2, 0.95))
			draw_rect(cell, Color(0.8, 0.62, 0.4, 0.7), false, 1.0)
		else:
			draw_rect(cell, Color(0.055, 0.05, 0.085, 0.85))
			draw_rect(cell, Color(0.3, 0.26, 0.3, 0.45), false, 1.0)
		var label := ("BOSS " if Enemies.is_boss(name) else "") + Enemies.cn(name)
		_txt(label, cell.position.x + 8.0, cell.position.y + 9.0, 0.88,
			Color(1.0, 0.82, 0.62) if found else Color(0.62, 0.64, 0.74))
		if found:
			draw_circle(Vector2(cell.position.x + 226.0, cell.position.y + 15.0), 2.5, Color(0.55, 0.95, 0.65))
	# 敌人详情
	var dr := UiLayout.ARCHIVE_DETAIL
	draw_rect(dr, Color(0.05, 0.045, 0.08, 0.92))
	draw_rect(dr, Color(0.62, 0.47, 0.30, 0.5), false, 1.0)
	var ename := String(keys[sel])
	var edef: Dictionary = Enemies.DEFS[ename]
	var efound := seen_e.has(ename)
	var is_boss := Enemies.is_boss(ename)
	var dx := dr.position.x + 10.0
	var dy := dr.position.y + 8.0
	var etex := SpriteFactory.tex(ename + "_0")
	if etex != null:
		var esz := 44.0 if is_boss else 36.0
		draw_texture_rect(etex, Rect2(dr.position.x + dr.size.x - esz - 10.0, dr.position.y + 8.0, esz, esz), false,
			Color(1, 1, 1, 1.0 if efound else 0.45))
	_txt(("BOSS · " if is_boss else "小怪 · ") + Enemies.cn(ename), dx, dy, 1.05, Color(1.0, 0.9, 0.7))
	var stats_y := dy + 22.0
	var detail_w := dr.size.x - 20.0
	if is_boss:
		for info in [
			"出现楼层：" + _boss_floors(ename),
			"血量随层数成长（%s 约 %d）" % [_boss_floors(ename).split("、")[0] if not _boss_floors(ename).is_empty() else "1-1", int(Enemies.boss_hp(ename, 1))],
			"移速 %d · 伤害 %d" % [int(edef.get("speed", 0)), int(edef.get("dmg", 0))],
			"招式 3 个 · 阶段 2 有专属弹幕/走位",
		]:
			for wl0 in _wrap_text(String(info), 0.8, detail_w):
				_txt(String(wl0), dx, stats_y, 0.8, Color(0.84, 0.88, 0.97))
				stats_y += 16.0
		stats_y += 4.0
	else:
		for info2 in [
			"生命 %d · 移速 %d · 伤害 %d" % [int(edef.get("hp", 0)), int(edef.get("speed", 0)), int(edef.get("dmg", 0))],
			"体型 %d · 权重消耗 %d" % [int(edef.get("r", 0)), int(edef.get("cost", 1))],
		]:
			for wl1 in _wrap_text(String(info2), 0.8, detail_w):
				_txt(String(wl1), dx, stats_y, 0.8, Color(0.84, 0.88, 0.97))
				stats_y += 16.0
		var tags: Array = []
		if bool(edef.get("fly", false)): tags.append("飞行")
		if bool(edef.get("leaper", false)): tags.append("跳跃")
		if bool(edef.get("erratic", false)): tags.append("无规则")
		if bool(edef.get("shooter", false)): tags.append("远程")
		for wl2 in _wrap_text("特性：" + ("/".join(tags) if not tags.is_empty() else "普通"), 0.78, detail_w):
			_txt(String(wl2), dx, stats_y, 0.78, Color(0.78, 0.82, 0.94))
			stats_y += 15.0
		stats_y += 4.0
		for wl3 in _wrap_text(Enemies.behavior_desc(String(edef.get("behavior", ename))), 0.82, detail_w):
			_txt(String(wl3), dx, stats_y, 0.82, Color(0.88, 0.88, 0.96))
			stats_y += 16.0
		stats_y += 3.0
	if is_boss:
		var bl2 := _wrap_text("Boss 拥有护盾核心：打破核心后进入虚弱期（双倍伤害），核心会重建。", 0.8, dr.size.x - 20.0)
		for wl2 in bl2:
			_txt(String(wl2), dx, stats_y, 0.8, Color(0.88, 0.88, 0.96))
			stats_y += 15.0
	_txt("已发现" if efound else "未发现（在冒险中遭遇后记录）", dx, dr.position.y + dr.size.y - 22.0, 0.85,
		Color(0.62, 1.0, 0.72) if efound else Color(0.7, 0.72, 0.84))
	# 结局三格
	var endings: Array = [Endings.UNITY, Endings.INNOCENT, Endings.ESCAPE]
	var got_list: Array = prof.get("endings", [])
	for i in range(endings.size()):
		var er := UiLayout.archive_ending_rect(i)
		var en := String(endings[i])
		var got := got_list.has(en)
		draw_rect(er, Color(0.07, 0.08, 0.07, 0.92) if got else Color(0.05, 0.05, 0.075, 0.9))
		draw_rect(er, Color(0.62, 0.95, 0.62, 0.75) if got else Color(0.4, 0.4, 0.48, 0.45), false, 1.0)
		_txt(("结局 · " + en) + ("（已达成）" if got else "（未达成）"), er.position.x + 8.0, er.position.y + 3.0, 0.85,
			Color(0.72, 1.0, 0.78) if got else Color(0.8, 0.82, 0.92))
		var dlines := _wrap_text(Endings.desc(en), 0.72, er.size.x - 16.0)
		for li in range(mini(dlines.size(), 2)):
			_txt(String(dlines[li]), er.position.x + 8.0, er.position.y + 17.0 + li * 11.0, 0.72, Color(0.72, 0.76, 0.88))

func _draw_tutorial() -> void:
	if GameState.tutorialT <= 0.0:
		return
	var a := clampf(GameState.tutorialT / 1.2, 0.0, 1.0)
	draw_rect(Rect2(90, 72, 780, 82), Color(0.03, 0.03, 0.055, 0.90 * a))
	draw_rect(Rect2(90, 72, 780, 2), Color(1.0, 0.82, 0.5, 0.8 * a))
	draw_rect(Rect2(90, 152, 780, 2), Color(1.0, 0.82, 0.5, 0.35 * a))
	_txt("新手提示（首次游玩，%dS 后关闭）" % int(ceil(GameState.tutorialT)), 108, 80, 1.0, Color(1.0, 0.86, 0.56, a))
	_txt("WASD 移动 · 方向键 或 鼠标左键 射击 · R 怒气 · 空格 主动 · B 炸弹 · E 交互",
		108, 100, 0.95, Color(0.9, 0.92, 0.98, a))
	_txt("P/Esc 暂停 · Tab 构筑页 · 6 设置 · Q 返回主菜单（暂停/结算页）", 108, 118, 0.9, Color(0.78, 0.84, 0.96, a))
	_txt("魂心先扣且红心掉落/药水不回魂心；按 R 释放角色怒气大招", 108, 136, 0.9, Color(0.72, 0.86, 0.96, a))

func _draw_settings() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.015, 0.012, 0.03, 0.86))
	_panel_frame(Rect2(230, 68, 500, 404), Color(0.62, 0.47, 0.30, 0.85), Color(0.04, 0.036, 0.066, 0.98))
	_outline("设置", 480, 82, 2.8, Color(1, 0.84, 0.42), true)
	var cur: Dictionary = SettingsStore.current()
	var labels := ["主音量", "音乐音量", "音效音量", "画质", "屏幕震动", "全屏（仅桌面）", "测试模式（X）", "返回"]
	var keys := ["master", "music", "sfx", "quality", "shake", "fullscreen", "testmode", "back"]
	var mp := Controls.live_mouse_pos()
	for i in range(keys.size()):
		var key := String(keys[i])
		var row := UiLayout.settings_row_rect(i)
		var y := row.position.y + 5.0
		var sel := i == GameState.settingsCursor
		var hover := row.has_point(mp)
		if sel or hover:
			draw_rect(row, Color(0.2, 0.16, 0.28, 0.9))
			draw_rect(Rect2(row.position.x, row.position.y, 3, row.size.y), Color(1.0, 0.82, 0.52, 0.95))
		_txt(String(labels[i]), 274, y, 1.05, Color(1.0, 0.9, 0.66) if sel else Color(0.86, 0.88, 0.96))
		if key == "back":
			continue
		if key == "master" or key == "music" or key == "sfx":
			var v := float(cur.get(key, 1.0))
			var bar := UiLayout.settings_bar_rect(i)
			draw_rect(bar, Color(0.10, 0.10, 0.16))
			draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x * v, bar.size.y), Color(0.37, 0.69, 1.0))
			_txt("%d%%" % int(round(v * 100.0)), 636, y, 1.05, Color(1, 1, 1))
		elif key == "quality":
			var q := SettingsStore.quality()
			var qcn := "高（全开）" if q == "high" else ("中（标准）" if q == "medium" else "低（基础）")
			_txt(qcn, 636, y, 0.95, Color(0.72, 1.0, 0.82) if q == "high" else (Color(0.85, 0.92, 1.0) if q == "medium" else Color(0.8, 0.72, 0.72)))
		else:
			var on := bool(cur.get(key, false))
			var vtxt := "开" if on else "关"
			if key == "fullscreen" and OS.has_feature("web"):
				vtxt = "浏览器全屏键"
			_txt(vtxt, 636, y, 1.05, Color(0.62, 1.0, 0.72) if (on or key == "fullscreen") else Color(0.82, 0.62, 0.62))
	_txt("鼠标点击音量条/画质/开关 · ↑↓ 选择 · ←→/Enter 调整 · Esc / 6 关闭", 480, 438, 0.8, Color(0.72, 0.78, 0.94), true)

func _draw_seed_input() -> void:
	draw_rect(Rect2(230, 170, 500, 190), Color(0.03, 0.025, 0.055, 0.98))
	draw_rect(Rect2(230, 170, 500, 190), Color(0.80, 0.60, 0.36, 0.85), false, 2.0)
	_outline("输入种子码", 480, 192, 2.6, Color(1, 0.84, 0.42), true)
	_txt(Controls.text_buffer, 480, 236, 2.2, Color(1, 1, 1), true)
	_txt("格式 DD-XXXX-XXXX · 只接受 A-Z / 0-9 / -", 480, 272, 1.0, Color(0.72, 0.76, 0.9), true)
	if not GameState.titleSeedError.is_empty():
		_txt(GameState.titleSeedError, 480, 298, 1.2, Color(1.0, 0.55, 0.55), true)
	_txt("Enter 确认 · ESC 取消", 480, 326, 1.1, Color(0.86, 0.9, 1.0), true)
