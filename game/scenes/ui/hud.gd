extends Node2D
## HUD 与全部界面：标题、角色选择、HUD、暂停、死亡/胜利结算与小地图。

## 纯表现：界面脉冲计时（不参与玩法，不进 digest）。
var _last_hp := -1.0
var _last_combo := 0
var _last_coins := -1
var _last_bombs := -1
var _last_keys := -1
var _last_items := -1
var _hurt_at := -99.0
var _combo_at := -99.0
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
	_last_combo = 0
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

func _draw() -> void:
	match GameState.state:
		GameState.ST_TITLE:
			_draw_title()
			return
		GameState.ST_SELECT:
			_draw_select()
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
	if GameState.state == GameState.ST_FLOOR:
		_draw_floor_banner()
	elif GameState.state == GameState.ST_PAUSE:
		_draw_pause()
	elif GameState.state == GameState.ST_DEATH:
		_draw_death()
	elif GameState.state == GameState.ST_WIN:
		_draw_win()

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
	if _last_combo > 0 and GameState.combo > _last_combo:
		_combo_at = now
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
				from_pt, Vector2(532, 16))
		if _last_hp >= 0.0 and hp_now > _last_hp + 0.001:
			var max_slots := maxi(1, int(ceil(float(int(p["redContainers"])) * 0.5)))
			var hint := clampi(int(ceilf(float(int(p["redHp"])) * 0.5)) - 1, 0, max_slots - 1)
			_spawn_flyers("heartFull", 1, from_pt, Vector2(25.0 + hint * 30.0, 22.0))
	_last_hp = hp_now
	_last_combo = GameState.combo
	_last_coins = coins_now
	_last_bombs = bombs_now
	_last_keys = keys_now
	_last_items = items_now
	var hurt_pulse := clampf(1.0 - (now - _hurt_at) / 0.35, 0.0, 1.0)
	var coin_pulse := clampf(1.0 - (now - _coin_at) / 0.30, 0.0, 1.0)
	var combo_pulse := clampf(1.0 - (now - _combo_at) / 0.22, 0.0, 1.0)
	# HUD 石质底 + 铜边外框（纯表现）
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
		draw_rect(cr, Color(0.035, 0.035, 0.06, 0.80))
		draw_rect(cr, Color(0.62, 0.47, 0.30, 0.30), false, 1.0)
	var cs := 1.0 + coin_pulse * 0.16
	_icon("coin", 24.0 - 12.0 * cs, 50.0 - 12.0 * cs, 24.0 * cs, 24.0 * cs)
	_txt(str(p["coins"]), 38, 44, 1.5, Color(1, 0.84, 0.42))
	_icon("bombPickup", 76, 38, 24, 24)
	_txt(str(p["bombs"]), 102, 44, 1.5, Color(1, 1, 1))
	_icon("key", 136, 38, 24, 24)
	_txt(str(p["keys"]), 162, 44, 1.5, Color(1, 1, 1))
	_txt("B炸弹 E交互", 196, 43, 1.25, Color(0.416, 0.416, 0.510))
	# 统计：多行收进 HUD 条内，不再溢出到游戏区（P1 增加种子显示）
	var _tick_limit := Modifiers.int_param("tickLimit", 0)
	var _time_text := "时间 %dS" % int(GameState.runTimer)
	var _time_col := Color(0.85, 0.85, 0.92)
	if _tick_limit > 0:
		var _remain := maxf(0.0, float(_tick_limit - GameState.tick) / float(Config.TICK_RATE))
		_time_text = "剩余 %dS" % int(ceil(_remain))
		_time_col = Color(1.0, 0.55, 0.50) if _remain <= 15.0 else Color(1.0, 0.84, 0.42)
	_txt(_time_text, 392, 1, 1.15, _time_col)
	_txt("楼层 %s" % Floors.code_for(GameState.floor), 392, 13, 1.15, Color(0.85, 0.85, 0.92))
	_txt("击杀 %d" % GameState.kills, 392, 25, 1.15, Color(0.85, 0.85, 0.92))
	_txt("道具 %d" % GameState.itemsTaken, 392, 37, 1.15, Color(0.85, 0.85, 0.92))
	_txt("种子 %d" % GameState.seed, 392, 49, 1.15, Color(0.72, 0.84, 1.0))
	_txt("连击 %d %s · 协同 %d%s" % [GameState.combo, Depth.grade(),
		Depth.synergy_count(), " · 测试" if bool(GameState.player.get("testMode", false)) else ""],
		672, 48 - combo_pulse * 2.0, 1.2 + combo_pulse * 0.35,
		Color(1.0, 0.84, 0.42).lerp(Color.WHITE, combo_pulse * 0.5))
	var best_set: Dictionary = {}
	for sp in Sets.progress(p):
		if bool(sp.get("active", false)) or int(sp.get("have", 0)) <= 0:
			continue
		if best_set.is_empty() or int(sp["have"]) > int(best_set["have"]):
			best_set = sp
	var set_text := "套装 %d/%d" % [Sets.count(p), Sets.DEFS.size()]
	if not best_set.is_empty():
		set_text += " · %s %d/%d" % [String(best_set["cn"]), int(best_set["have"]), int(best_set["need"])]
	_txt(set_text, 672, 60, 1.0, Color(0.72, 0.84, 1.0))
	_draw_rage_bar()
	_draw_item_list()
	_draw_active_slot()
	_draw_minimap()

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
	draw_rect(Rect2(266, 40, 128, 22), Color(0.035, 0.033, 0.055, 0.86))
	draw_rect(Rect2(266, 40, 128, 22), Color(0.62, 0.47, 0.30, 0.48), false, 1.0)
	draw_rect(Rect2(270, 44, 120, 16), Color(0.095, 0.09, 0.135))
	var col := Color(1.0, 0.55, 0.25) if frac < 1.0 else Color(1.0, 0.83, 0.30)
	if frac >= 1.0 and int(floor(GameState.time * 6.0)) % 2 == 0:
		col = Color.WHITE
	if frac > 0.0:
		draw_rect(Rect2(270, 44, 120.0 * frac, 16.0), col)
		draw_rect(Rect2(270, 44, 120.0 * frac, 4.0), Color(1, 1, 1, 0.22))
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

func _draw_item_list() -> void:
	# 最多 24 件道具：8 列 × 3 行紧凑排布（18px 图标 + 22px 列距），全部收在 64px HUD 内。
	var x0 := 522.0
	var y0 := 6.0
	var i := 0
	for id in GameState.itemCounts.keys():
		var count := int(GameState.itemCounts[id])
		var x := x0 + float(i % 8) * 21.0
		var y := y0 + float(int(i / 8)) * 18.0
		draw_rect(Rect2(x, y, 19, 18), Color(0.03, 0.03, 0.055, 0.55))
		_icon("itemIcons_" + String(id), x + 1, y, 18, 18)
		if count > 1:
			_txt("x%d" % count, x + 9, y + 8, 0.8, Color(1, 0.91, 0.55))
		i += 1
		if i >= 24:
			break

func _draw_active_slot() -> void:
	var p: Dictionary = GameState.player
	var active: Dictionary = p.get("active", {})
	if active.is_empty():
		_txt("无道具", 880, 30, 1.2, Color(0.5, 0.5, 0.6))
		return
	var def: Dictionary = active["def"]
	var charge := clampf(float(p.get("activeCharge", 0.0)), 0.0, 1.0)
	var ready := charge >= 1.0
	var frame_pulse := 0.5 + 0.5 * sin(GameState.time * 6.0) if ready else 0.0
	draw_rect(Rect2(888, 2, 42, 45), Color(0.035, 0.035, 0.06, 0.80))
	draw_rect(Rect2(888, 2, 42, 45), Color(0.62, 0.47, 0.30, 0.35 + 0.40 * frame_pulse), false, 1.0)
	_icon("itemIcons_" + String(def["id"]), 894, 6, 33.6, 33.6)
	_txt(String(active["name"]), 880, 30, 1.2, Color(1, 1, 1), true)
	draw_rect(Rect2(894, 42, 34, 3), Color(0.10, 0.10, 0.15))
	draw_rect(Rect2(894, 42, 34.0 * charge, 3),
		Color(0.37, 0.69, 1.0) if ready else Color(0.55, 0.55, 0.7))
	_txt("空格使用", 884, 52, 1.1, Color(0.6, 0.6, 0.7))
	if float(p.get("shield", 0.0)) > 0.0:
		_txt("护盾 %.1f" % float(p["shield"]), 876, 74, 1.2, Color(0.37, 0.69, 1.0))

func _draw_minimap() -> void:
	if GameState.world.is_empty():
		return
	var rooms: Dictionary = GameState.world["rooms"]
	if rooms.is_empty():
		return
	var min_x := 999
	var max_x := -999
	var min_y := 999
	var max_y := -999
	for r in rooms.values():
		min_x = mini(min_x, int(r["gx"]))
		max_x = maxi(max_x, int(r["gx"]))
		min_y = mini(min_y, int(r["gy"]))
		max_y = maxi(max_y, int(r["gy"]))
	var cols := max_x - min_x + 1
	var rows := max_y - min_y + 1
	var cell := clampi(mini(int(670.0 / cols), int(56.0 / rows)), 7, 22)
	var w := cols * cell
	var h := rows * cell
	var ox := 886.0 - w
	var oy := 56.0 - h
	# 小地图底板（深色半透明 + 铜边）
	var bx := maxf(0.0, ox - 2.0)
	var by := maxf(0.0, oy - 2.0)
	var bw := minf(888.0 - bx, w + 4.0)
	var bh := minf(60.0 - by, h + 4.0)
	if bw > 0.0 and bh > 0.0:
		draw_rect(Rect2(bx, by, bw, bh), Color(0.02, 0.02, 0.035, 0.55))
		draw_rect(Rect2(bx, by, bw, bh), Color(0.62, 0.47, 0.30, 0.26), false, 1.0)
	for r in rooms.values():
		if bool(r.get("hiddenFromMap", false)) and not bool(r.get("visited", false)):
			continue
		var px := ox + (int(r["gx"]) - min_x) * cell
		var py := oy + (int(r["gy"]) - min_y) * cell
		var col: Color = Config.MINIMAP_COLORS.get(String(r["type"]), Color(0.47, 0.47, 0.60))
		if not bool(r.get("visited", false)):
			col.a = 0.4
		draw_rect(Rect2(px + 1, py + 1, cell - 2, cell - 2), col)
		if r == GameState.room:
			draw_rect(Rect2(px, py, cell, cell), Color.WHITE, false, 1.5)
			draw_circle(Vector2(px + cell * 0.5, py + cell * 0.5), 2.0, Color.WHITE)

func _draw_toast() -> void:
	if GameState.itemToast.is_empty():
		return
	var t := float(GameState.itemToast["t"])
	var a := clampf(t / 0.4, 0.0, 1.0)
	var slide := clampf((2.5 - t) / 0.18, 0.0, 1.0)
	var y := 88.0 - (1.0 - slide) * 12.0
	var x := 354.0
	draw_rect(Rect2(x, y, 252, 52), Color(0.055, 0.05, 0.085, 0.92 * a))
	draw_rect(Rect2(x, y, 252, 2), Color(1.0, 0.82, 0.42, 0.85 * a))
	draw_rect(Rect2(x, y + 50, 252, 2), Color(1.0, 0.82, 0.42, 0.35 * a))
	for sx in [x, x + 246.0]:
		draw_rect(Rect2(sx, y - 2, 6, 4), Color(1.0, 0.90, 0.60, 0.85 * a))
	var tx := 520.0
	if not _toast_icon.is_empty() and SpriteFactory.tex("itemIcons_" + _toast_icon) != null:
		_icon("itemIcons_" + _toast_icon, x + 10, y + 11, 30, 30, Color(1, 1, 1, a))
		tx = 526.0
	_txt(String(GameState.itemToast["name"]), tx, y + 7, 1.7, Color(1, 0.91, 0.55, a), true)
	_txt(String(GameState.itemToast["desc"]), tx, y + 28, 1.05, Color(0.9, 0.9, 0.95, a), true)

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
	draw_rect(Rect2(300, 350, 360, 1), Color(0.62, 0.47, 0.30, 0.35))
	_txt("小地图图例", 480, 360, 1.25, Color(0.82, 0.86, 0.94), true)
	_draw_minimap_legend(288, 384)

func _draw_minimap_legend(x0: float, y0: float) -> void:
	var entries := [
		["start", "起点"], ["boss", "Boss"], ["item", "道具"], ["treasure", "宝藏"], ["shop", "商店"],
		["secret", "隐藏"], ["challenge", "挑战"], ["curse", "诅咒"], ["sacrifice", "牺牲"], ["deal", "交易"], ["vault", "宝库"],
		["elite", "精英"],
	]
	for i in range(entries.size()):
		var ex := x0 + float(i % 5) * 80.0
		var ey := y0 + float(int(i / 5)) * 19.0
		var col: Color = Config.MINIMAP_COLORS.get(String(entries[i][0]), Color(0.47, 0.47, 0.60))
		draw_rect(Rect2(ex, ey, 9, 9), col)
		draw_rect(Rect2(ex, ey, 9, 9), Color(1, 1, 1, 0.25), false, 1.0)
		_txt(String(entries[i][1]), ex + 13.0, ey - 1.0, 1.0, Color(0.82, 0.86, 0.94))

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

func _draw_title() -> void:
	_draw_title_backdrop()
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
	draw_rect(Rect2(344, 176, 272, 54), Color(0.30, 0.16, 0.24, 0.92))
	draw_rect(Rect2(344, 176, 272, 54), Color(1.0, 0.82, 0.52, 0.90), false, 2.0)
	_txt("开始游戏", 480, 188, 2.3, Color(1.0, 0.94, 0.80), true)
	var items := ["1 契约", "2 挑战", "3 每日", "4 档案", "5 种子码"]
	for i in range(items.size()):
		_txt(items[i], 480, 244 + i * 26, 1.5, Color(0.85, 0.85, 0.92), true)
	_txt("开始游戏后选择角色", 480, 376, 1.1, Color(0.66, 0.66, 0.76), true)
	# Meta mode summary
	var meta_parts: Array = []
	var contract_detail := ""
	if not GameState.titleChallenge.is_empty():
		meta_parts.append("挑战 · " + String(Challenges.def(GameState.titleChallenge).get("cn", GameState.titleChallenge)))
	elif not GameState.titleContracts.is_empty():
		meta_parts.append("契约 · " + ",".join(GameState.titleContracts))
		meta_parts.append("契约点 %d" % Contracts.total_points(GameState.titleContracts))
		var cm: Dictionary = Modifiers.resolve(GameState.titleContracts, GameState.titleChallenge)
		var cbits: Array = []
		if not is_equal_approx(float(cm.get("enemyHpMul", 1.0)), 1.0):
			cbits.append("敌HP×%.2f" % float(cm["enemyHpMul"]))
		if int(cm.get("enemyDmgAdd", 0)) != 0:
			cbits.append("敌伤+%d" % int(cm["enemyDmgAdd"]))
		if not is_equal_approx(float(cm.get("coinDropMul", 1.0)), 1.0):
			cbits.append("金币×%.2f" % float(cm["coinDropMul"]))
		if int(cm.get("startBombsDelta", 0)) != 0:
			cbits.append("炸弹%+d" % int(cm["startBombsDelta"]))
		if int(cm.get("redContainersDelta", 0)) != 0:
			cbits.append("红心容器%+d" % int(cm["redContainersDelta"]))
		if not is_equal_approx(float(cm.get("damageMul", 1.0)), 1.0):
			cbits.append("伤害×%.2f" % float(cm["damageMul"]))
		if bool(cm.get("curseFromFloor1", false)):
			cbits.append("首层诅咒")
		if int(cm.get("eliteExtra", 0)) != 0:
			cbits.append("精英+%d" % int(cm["eliteExtra"]))
		if not is_equal_approx(float(cm.get("eliteHpMul", 1.0)), 1.0):
			cbits.append("精英HP×%.2f" % float(cm["eliteHpMul"]))
		contract_detail = "  ".join(cbits)
	if not GameState.titleDaily.is_empty():
		meta_parts.append("每日 · " + GameState.titleDaily)
	if GameState.titleSeedOverride >= 0:
		meta_parts.append("种子码 · " + SeedCodec.encode(GameState.titleSeedOverride))
	var meta_line := "标准模式"
	if not meta_parts.is_empty():
		meta_line = "  ".join(meta_parts)
	_txt(meta_line, 480, 414, 1.15, Color(1, 0.84, 0.42), true)
	if not contract_detail.is_empty():
		_txt(contract_detail, 480, 430, 0.95, Color(0.78, 0.86, 1.0), true)
	_txt("回车 / 空格 开始 · 1 契约 · 2 挑战 · 3 每日 · 4 档案 · 5 种子码", 480, 452, 1.0, Color(0.72, 0.76, 0.9), true)
	if GameState.titleArchiveOpen:
		_draw_meta_archive()
	if Controls.text_mode:
		_draw_seed_input()

func _draw_select() -> void:
	_draw_title_backdrop()
	_outline("选择你的角色", 480, 30, 5.2, Color(1, 0.62, 0.70), true)
	_txt("选择后按回车开始冒险", 480, 104, 1.8, Color(0.85, 0.85, 0.92), true)
	var _forced := ""
	if not GameState.titleDaily.is_empty():
		_forced = "每日模式固定角色"
	elif not GameState.titleChallenge.is_empty():
		_forced = "挑战模式固定角色"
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
		var sc := 2.7 + 1.5 * (1.0 - d)
		var w := tex.get_width() * sc
		var h := tex.get_height() * sc
		var px := 480.0 + float(item["signed"]) * 236.0
		var alpha := 0.4 + 0.6 * (1.0 - d)
		var bob := sin(GameState.time * 2.2) * 2.2 if d < 0.5 else 0.0
		if d < 0.5 and _title_glow != null:
			var cc := Color(String(c["color"]))
			draw_texture_rect(_title_glow, Rect2(px - 100.0, 242.0 - 150.0, 200.0, 190.0),
				false, Color(cc.r, cc.g, cc.b, 0.18))
		draw_set_transform(Vector2(px, 242.0 + 2.0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 54.0 * (1.0 - 0.22 * d), Color(0.02, 0.015, 0.04, 0.52 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(px - w * 0.5, 242.0 + bob - h, w, h), false,
			Color(1, 1, 1, alpha))
	_outline("<", 34, 228, 4.0, Color(1, 0.84, 0.42), true)
	_outline(">", 926, 228, 4.0, Color(1, 0.84, 0.42), true)
	var sel: Dictionary = Characters.by_index(center)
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
	var _nav_hint := "A/D 换角色" if _forced.is_empty() else "固定角色（不可切换）"
	_txt("%s · 回车 / 空格 开始 · Esc / Q 返回主菜单" % _nav_hint, 480, 470, 1.25, Color(0.72, 0.76, 0.9), true)

func _draw_meta_archive() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.015, 0.012, 0.03, 0.88))
	_panel_frame(Rect2(150, 58, 660, 424), Color(0.62, 0.47, 0.30, 0.85), Color(0.035, 0.03, 0.06, 0.97))
	_outline("档案 / 历史", 480, 78, 3.0, Color(1, 0.84, 0.42), true)
	var prof: Dictionary = MetaStore.load_profile()
	var hist: Dictionary = MetaStore.load_history()
	_txt("局数 %d   通关 %d   解锁 %d/%d" % [int(prof.get("runs", 0)), int(prof.get("wins", 0)),
		(prof.get("unlockedItems", []) as Array).size(), Items.DEFS.size()], 480, 110, 1.3, Color(0.9, 0.92, 1.0), true)
	_txt("图鉴：道具 %d/%d · 敌人 %d · 房间 %d · 结局 %d/3" % [
		(prof.get("discoveredItems", []) as Array).size(), Items.DEFS.size(),
		(prof.get("discoveredEnemies", []) as Array).size(), (prof.get("discoveredRooms", []) as Array).size(),
		(prof.get("endings", []) as Array).size()], 480, 132, 1.15, Color(0.78, 0.82, 0.94), true)
	_txt("最近历史", 480, 164, 1.4, Color(1, 0.84, 0.42), true)
	var runs: Array = hist.get("runs", [])
	var n := mini(6, runs.size())
	if n == 0:
		_txt("暂无历史记录", 480, 206, 1.3, Color(0.7, 0.72, 0.82), true)
	for i in range(n):
		var e: Dictionary = runs[runs.size() - 1 - i]
		var mode := String(e.get("mode", "normal"))
		var line := "%s · %s · %s · %s · 层%d · %s" % [
			String(e.get("seedCode", "")), String(e.get("character", "")), mode,
			String(e.get("ending", e.get("result", ""))), int(e.get("floor", 0)),
			"胜" if String(e.get("result", "")) == "victory" else "败"]
		_txt(line, 480, 194 + i * 24, 1.05, Color(0.82, 0.86, 0.96), true)
	var hints: Array = MetaStore.unlock_hints(prof)
	var hint_parts: Array = []
	for h in hints:
		var mark := "已解锁" if bool(h.get("done", false)) else String(h.get("progress", ""))
		hint_parts.append("%s[%s]" % [String(h.get("name", "")), mark])
	_txt("解锁：%s" % "  ".join(hint_parts), 480, 344, 0.95, Color(0.78, 0.88, 0.98), true)
	var pending_hints: Array = []
	for h2 in hints:
		if not bool(h2.get("done", false)):
			pending_hints.append("%s：%s" % [String(h2.get("name", "")), String(h2.get("desc", ""))])
	if not pending_hints.is_empty():
		_txt("未达成：" + " ｜ ".join(pending_hints), 480, 360, 0.85, Color(0.72, 0.76, 0.86), true)
	_txt("契约: %s" % " ".join(Contracts.ids()), 480, 378, 1.0, Color(0.72, 0.76, 0.9), true)
	_txt("挑战: %s" % " ".join(Challenges.ids()), 480, 394, 1.0, Color(0.72, 0.76, 0.9), true)
	if GameState.titleClearHistoryConfirm:
		_txt("确认清空历史？再次按 Enter 确认 · ESC 取消", 480, 420, 1.25, Color(1.0, 0.55, 0.55), true)
	else:
		_txt("C 清空历史（需二次确认） · Enter / 4 / ESC 关闭", 480, 424, 1.1, Color(1, 0.84, 0.42), true)

func _draw_seed_input() -> void:
	draw_rect(Rect2(230, 170, 500, 190), Color(0.03, 0.025, 0.055, 0.98))
	draw_rect(Rect2(230, 170, 500, 190), Color(0.80, 0.60, 0.36, 0.85), false, 2.0)
	_outline("输入种子码", 480, 192, 2.6, Color(1, 0.84, 0.42), true)
	_txt(Controls.text_buffer, 480, 236, 2.2, Color(1, 1, 1), true)
	_txt("格式 DD-XXXX-XXXX · 只接受 A-Z / 0-9 / -", 480, 272, 1.0, Color(0.72, 0.76, 0.9), true)
	if not GameState.titleSeedError.is_empty():
		_txt(GameState.titleSeedError, 480, 298, 1.2, Color(1.0, 0.55, 0.55), true)
	_txt("Enter 确认 · ESC 取消", 480, 326, 1.1, Color(0.86, 0.9, 1.0), true)
