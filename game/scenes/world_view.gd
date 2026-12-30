extends Node2D
## 世界绘制层：地板/墙体/门洞/实体/特效/光照与世界 HUD 的绘制。
## 逻辑坐标为未缩放的世界像素，world_to_screen 负责 ×SCALE 与 +HUD_H。

var _glow: ImageTexture
var _trail_glow: ImageTexture
var _dark_mask: ImageTexture
var _vignette: ImageTexture
var _vignette3d: ImageTexture
var _floor_bgs: Dictionary = {}
var _wall_bgs: Dictionary = {}
var _door_bases: Dictionary = {}
var _shell_bgs: Dictionary = {}
var _recess_bgs: Dictionary = {}
## art_v2（原生高精度美术）整房烘焙缓存与图片缓存。
var _shell_v2_bgs: Dictionary = {}
var _v2_imgs: Dictionary = {}
## 精修像素场景 v3（B 选项：精修像素 + 现代 2.5D 光影）：变体与缓存。
var _scene_variant_cache := ""
var _scene_v3_shells: Dictionary = {}
var _scene_v3_tex_cache: Dictionary = {}
var _scene_v3_active := false
## v3 低照度动态光照的光源暂存（xy=画布逻辑像素位置，z=半径px，w 未用；颜色 rgb+强度 a）。
var _lk_pos: Array = []
var _lk_col: Array = []
## 低照度房间随机判定（纯表现、按种子/楼层/房间坐标确定性哈希；不影响玩法随机）。
const LOWKEY_ROOM_PCT := 34
var _lowkey_cache_key := ""
var _lowkey_cached := false
var _qa_dark_checked := false
var _qa_dark_override := -1
## Boss 血条延迟残影（纯表现，不写玩法状态）。
var _boss_ghost_id := -1
var _boss_ghost_from := 1.0
var _boss_ghost_at := -99.0
var _boss_ghost_frac := 1.0
## 房间节奏 / Boss 演出计时（纯表现，由 EventBus 更新，不进 digest）。
var _room_at := -99.0
var _clear_at := -99.0
var _clear_center := Vector2.ZERO
var _boss_intro_at := -99.0
var _boss_phase_at := -99.0
var _boss_dead_at := -99.0
var _boss_fx_pos := Vector2.ZERO
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null
var _lava_centers: Array = []
## 大招施放演出计时（纯表现，读取 rage 从满到清空的瞬间，不写玩法状态）。
var _rage_prev := 0.0
var _rage_cast_at := -99.0

const DOOR_PAD_X := 4.0
const DOOR_PAD_TOP := 4.0
const DOOR_PAD_BOTTOM := 4.0
const DOOR_DRAW_SCALE := 1.0

func _ready() -> void:
	_setup_post()
	var res := Config.QUALITY_GLOW_RES if Config.QUALITY_ENABLED else 96
	_glow = _radial_tex(res, Color(1, 1, 1, 0.92), Color(1, 1, 1, 0.0))
	_trail_glow = _radial_tex(32, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0))
	_dark_mask = _darkness_tex(128)
	_vignette = _radial_tex(res, Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.46))
	_vignette3d = _radial_tex(res, Color(0, 0, 0, 0.0),
		Color(0, 0, 0, Config.VIGNETTE_STRENGTH))
	if not EventBus.floor_enter.is_connected(_on_floor_enter):
		EventBus.floor_enter.connect(_on_floor_enter)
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

func _setup_post() -> void:
	if _post_rect != null:
		return
	var sh: Shader = load("res://shaders/post_grade.gdshader")
	if sh == null:
		return
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = sh
	_post_rect = ColorRect.new()
	_post_rect.name = "PostGrade"
	_post_rect.position = Vector2.ZERO
	_post_rect.size = Vector2(Config.CANVAS_W, Config.CANVAS_H)
	_post_rect.color = Color(1, 1, 1, 1)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_rect.material = _post_mat
	_post_rect.z_index = 0
	add_child(_post_rect)

func _update_post() -> void:
	if _post_rect == null or _post_mat == null:
		return
	var ql := SettingsStore.quality_level()
	var show := ql >= 1 and not GameState.room.is_empty() \
		and GameState.state != GameState.ST_TITLE and GameState.state != GameState.ST_SELECT
	_post_rect.visible = show
	if not show:
		return
	var theme := Floors.theme_for(GameState.floor)
	var g: Dictionary = Config.THEME_GRADES.get(theme, Config.THEME_GRADES[1])
	_post_mat.set_shader_parameter("shadow_tint", g["shadow"])
	_post_mat.set_shader_parameter("mid_tint", g["mid"])
	_post_mat.set_shader_parameter("high_tint", g["high"])
	_post_mat.set_shader_parameter("contrast", float(g.get("contrast", 1.05)))
	_post_mat.set_shader_parameter("saturation", float(g.get("sat", 1.04)))
	_post_mat.set_shader_parameter("vignette", 0.36 if ql >= 2 else 0.24)
	_post_mat.set_shader_parameter("grain", 0.028 if ql >= 2 else 0.016)
	_post_mat.set_shader_parameter("bloom_lift", 0.10 if ql >= 2 else 0.04)
	_post_mat.set_shader_parameter("heat", float(g.get("heat", 0.0)) if ql >= 2 else 0.0)
	_post_mat.set_shader_parameter("lowkey", 0.0)
	_post_mat.set_shader_parameter("edge_dark", 0.0)
	if _scene_v3_active and ql >= 2:
		# 精修像素场景 v3：略强对比/饱和/柔光与暗角，强化「冷底暖光」的 2.5D 光影感。
		_post_mat.set_shader_parameter("contrast", float(g.get("contrast", 1.05)) + 0.05)
		_post_mat.set_shader_parameter("saturation", float(g.get("sat", 1.04)) + 0.04)
		_post_mat.set_shader_parameter("vignette", 0.42)
		_post_mat.set_shader_parameter("bloom_lift", 0.15)
		# 低照度不再每间都有：约 1/3 房间随机为暗室（同种子/楼层/房间固定，回放与每日一致）。
		if _lowkey_room_enabled():
			_update_lowkey(theme)
	var p: Dictionary = GameState.player
	var red := 0.0
	if not p.is_empty():
		var hp_half := int(p.get("redHp", 0)) + int(p.get("soulHp", 0))
		if hp_half <= 2 and GameState.state == GameState.ST_PLAY:
			red = 0.22 + 0.14 * sin(GameState.time * 5.0)
		if float(p.get("flashHit", 0.0)) > 0.0:
			red = maxf(red, clampf(float(p["flashHit"]) / 0.25, 0.0, 1.0) * 0.55)
	_post_mat.set_shader_parameter("flash_red", red)
	_post_mat.set_shader_parameter("fade_black", 0.0)

## 仅 WebQA 预览构建可用：?qaDark=1 强制低照度 / ?qaDark=0 强制正常亮度（正式构建不读取）。
func _qa_dark_param() -> int:
	if _qa_dark_checked:
		return _qa_dark_override
	_qa_dark_checked = true
	_qa_dark_override = -1
	if OS.has_feature("qa") and OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('qaDark') || ''", true)
		if q != null:
			var qs := String(q).strip_edges()
			if qs == "1":
				_qa_dark_override = 1
			elif qs == "0":
				_qa_dark_override = 0
	return _qa_dark_override

## 当前房间是否启用低照度：按 (种子, 楼层, 房间 gx/gy) 的确定性哈希，约 LOWKEY_ROOM_PCT% 概率为暗室。
## 已有的黑暗诅咒/暗房机制仍走原遮罩，不叠加低照度。
func _lowkey_room_enabled() -> bool:
	if Curses.has_flag(GameState.curse, "dark") or Depth.room_dark():
		return false
	var qo := _qa_dark_param()
	if qo >= 0:
		return qo == 1
	var room: Dictionary = GameState.room
	if room.is_empty():
		return false
	var gx := int(room.get("gx", 0))
	var gy := int(room.get("gy", 0))
	var key := "%d|%d|%d|%d" % [int(GameState.seed), int(GameState.floor), gx, gy]
	if key == _lowkey_cache_key:
		return _lowkey_cached
	_lowkey_cache_key = key
	var h: int = int(GameState.seed) & 0x7fffffff
	h = (h * 1103515245 + int(GameState.floor) * 7919 + 12345) & 0x7fffffff
	h = (h * 1103515245 + gx * 104729 + gy * 1299709 + 12345) & 0x7fffffff
	h = (h ^ (h >> 13)) & 0x7fffffff
	h = (h * 1103515245 + 12345) & 0x7fffffff
	_lowkey_cached = (h % 100) < LOWKEY_ROOM_PCT
	return _lowkey_cached

## 收集一帧的低照度光源（纯表现）：角色主光、泪弹拖光、两盏壁灯、出口、熔岩裂隙。
func _push_lowkey_light(screen_pos: Vector2, radius: float, inten: float, col: Color) -> void:
	if _lk_pos.size() >= 8 or inten <= 0.001 or radius <= 0.0:
		return
	_lk_pos.append(Vector4(screen_pos.x, screen_pos.y, radius, 0.0))
	_lk_col.append(Vector4(col.r, col.g, col.b, inten))

func _update_lowkey(theme: int) -> void:
	_lk_pos.clear()
	_lk_col.clear()
	var tm := GameState.time
	var p: Dictionary = GameState.player
	if not p.is_empty():
		var pcol := Color(1.0, 0.86, 0.68)
		if theme == 2:
			pcol = Color(0.78, 0.90, 1.0)
		elif theme == 3:
			pcol = Color(1.0, 0.78, 0.56)
		var ps := _screen(float(p["x"]), float(p["y"]) - 3.0)
		var breathe := 1.0 + 0.035 * sin(tm * 2.2)
		_push_lowkey_light(ps, 292.0 * breathe, 0.95 if GameState.state == GameState.ST_PLAY else 0.72, pcol)
		var accent := _hero_accent()
		var ti := 0
		for tt in GameState.tears:
			if ti >= 3:
				break
			_push_lowkey_light(_screen(float(tt["x"]), float(tt["y"])), 68.0, 0.58, accent)
			ti += 1
	var tpal := _torch_palette()
	var tcol: Color = tpal[0]
	var tpts := _torch_points()
	for i in range(mini(tpts.size(), 2)):
		var tp: Vector2 = tpts[i]
		var flick := 0.90 + 0.08 * sin(tm * 8.0 + float(i) * 2.1) + 0.04 * sin(tm * 15.0 + float(i))
		_push_lowkey_light(_screen(tp.x, tp.y) + Vector2(0.0, 10.0), 178.0 * flick, 0.86, tcol)
	var room: Dictionary = GameState.room
	if Config.QUALITY_ENABLED and bool(room.get("exit", false)):
		var es := _screen(float(room["exitX"]) - float(Config.TILE) * 0.5, float(room["exitY"]) + 7.0)
		_push_lowkey_light(es, 132.0, 0.65, Color(0.55, 1.0, 0.72))
	if theme == 3 and not _lava_centers.is_empty():
		for li in range(mini(_lava_centers.size(), 2)):
			var lc: Vector2 = _lava_centers[li]
			_push_lowkey_light(_screen(lc.x, lc.y), 142.0, 0.62, Color(1.0, 0.48, 0.18))
	var lp := PackedVector4Array()
	var lc2 := PackedVector4Array()
	lp.resize(8)
	lc2.resize(8)
	for i in range(8):
		if i < _lk_pos.size():
			lp[i] = _lk_pos[i]
			lc2[i] = _lk_col[i]
		else:
			lp[i] = Vector4.ZERO
			lc2[i] = Vector4.ZERO
	_post_mat.set_shader_parameter("light_pos", lp)
	_post_mat.set_shader_parameter("light_col", lc2)
	var lowkey := 0.43
	var edge_dark := 0.45
	var tint := Color(0.72, 0.86, 1.0)
	if theme == 2:
		lowkey = 0.50
		edge_dark = 0.48
		tint = Color(0.62, 0.78, 1.0)
	elif theme == 3:
		lowkey = 0.46
		edge_dark = 0.50
		tint = Color(1.0, 0.72, 0.56)
	_post_mat.set_shader_parameter("lowkey", lowkey)
	_post_mat.set_shader_parameter("edge_dark", edge_dark)
	_post_mat.set_shader_parameter("lowkey_tint", tint)

func _on_state_changed(_from: String, to: String) -> void:
	if to == GameState.ST_TITLE or to == GameState.ST_SELECT:
		_room_at = -99.0
		_clear_at = -99.0
		_boss_intro_at = -99.0
		_boss_phase_at = -99.0
		_boss_dead_at = -99.0

func _on_room_entered(room: Dictionary) -> void:
	_room_at = GameState.time
	_clear_at = -99.0
	_boss_intro_at = -99.0
	_boss_phase_at = -99.0
	_boss_dead_at = -99.0
	var from_dir := String(GameState.doorDir)
	if GameState.doorPhase == "in" and not from_dir.is_empty() \
			and bool(room.get("doors", {}).get(from_dir, false)):
		var cell: Vector2i = DungeonGenerator.door_cell(room, from_dir)
		Effects.entry_dust(float(cell.x) * Config.TILE + Config.TILE * 0.5,
			float(cell.y) * Config.TILE + Config.TILE * 0.5)
	for e in room.get("enemies", []):
		if bool(e.get("dead", false)):
			continue
		if Enemies.is_boss(String(e["name"])):
			_boss_intro_at = GameState.time
			_boss_fx_pos = Vector2(float(e["x"]), float(e["y"]))
			Effects.boss_entrance_burst(_boss_fx_pos.x, _boss_fx_pos.y)
			AudioDirector.boss_intro()
			break

func _on_room_cleared(room: Dictionary) -> void:
	if String(room.get("type", "")) == "boss":
		return
	_clear_at = GameState.time
	_clear_center = Vector2(DungeonGenerator.room_w(room) * 0.5,
		DungeonGenerator.room_h(room) * 0.5)
	Effects.room_clear_burst(_clear_center.x, _clear_center.y)

func _on_boss_phase_changed(e: Dictionary) -> void:
	_boss_phase_at = GameState.time
	_boss_fx_pos = Vector2(float(e["x"]), float(e["y"]) - 18.0)
	Effects.boss_phase_burst(float(e["x"]), float(e["y"]))
	AudioDirector.boss_rage()

func _on_boss_killed(e: Dictionary) -> void:
	_boss_phase_at = -99.0
	_boss_dead_at = GameState.time
	_boss_fx_pos = Vector2(float(e["x"]), float(e["y"]) - 12.0)
	Effects.boss_death_burst(_boss_fx_pos.x, _boss_fx_pos.y)

func _on_floor_enter(_floor_n: int) -> void:
	_floor_bgs.clear()
	_wall_bgs.clear()
	_door_bases.clear()
	_shell_bgs.clear()
	_recess_bgs.clear()

func _radial_tex(n: int, inner: Color, outer: Color) -> ImageTexture:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var c := float(n - 1) * 0.5
	for y in range(n):
		for x in range(n):
			var u: float = clampf(Vector2(x - c, y - c).length() / c, 0.0, 1.0)
			img.set_pixel(x, y, inner.lerp(outer, u))
	return ImageTexture.create_from_image(img)

func _darkness_tex(n: int) -> ImageTexture:
	# 对应 drawDarkness：0.35 处透明 / 0.7 处 α0.55 / 边缘 α0.96
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var c := float(n - 1) * 0.5
	for y in range(n):
		for x in range(n):
			var u: float = clampf(Vector2(x - c, y - c).length() / c, 0.0, 1.0)
			var a := 0.0
			if u > 0.7:
				a = lerpf(0.55, 0.96, (u - 0.7) / 0.3)
			elif u > 0.35:
				a = lerpf(0.0, 0.55, (u - 0.35) / 0.35)
			img.set_pixel(x, y, Color(0.01, 0.01, 0.03, a))
	return ImageTexture.create_from_image(img)

func _screen(wx: float, wy: float) -> Vector2:
	return GameState.world_to_screen(wx, wy)

func _blit(tex: Texture2D, wx: float, wy: float, w: float, h: float,
		color: Color = Color.WHITE, bottom: bool = true,
		pixel_snap: bool = false) -> void:
	if tex == null:
		return
	var s := _screen(wx, wy)
	var iw := w
	var ih := h
	if Config.QUALITY_ENABLED and Config.QUALITY_PIXEL_SNAP:
		if pixel_snap:
			iw = maxf(1.0, roundf(w / float(Config.SCALE)) * float(Config.SCALE))
			ih = maxf(1.0, roundf(h / float(Config.SCALE)) * float(Config.SCALE))
		else:
			iw = roundf(w)
			ih = roundf(h)
	var oy := -ih if bottom else -ih * 0.5
	draw_texture_rect(tex, Rect2(roundf(s.x - iw * 0.5), roundf(s.y + oy), iw, ih), false, color)

func _sprite(key: String, frame: int, wx: float, wy: float,
		scale: float, color: Color = Color.WHITE,
		sx: float = 1.0, sy: float = 1.0,
		ox: float = 0.0, oy: float = 0.0) -> void:
	var name := "%s_%d" % [key, frame]
	var tex := SpriteFactory.tex(name)
	if tex == null:
		return
	var sz := SpriteFactory.size_of(name)
	_blit(tex, wx + ox, wy + oy,
		sz.x * scale * sx, sz.y * scale * sy, color, true, true)

## 角色脚下的压扁阴影，让精灵看起来“站”在地上而不是贴纸。
func _draw_ground_shadow(wx: float, wy: float, r: float, a: float = 0.34) -> void:
	var s := _screen(wx, wy + 2.0)
	draw_set_transform(s, 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, r, Color(0.03, 0.02, 0.04, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _actor_bob(seed: float, moving: bool) -> float:
	if not Config.QUALITY_ACTOR_ANIM:
		return 0.0
	var speed := 7.6 if moving else 2.3
	var amp := 1.5 if moving else 0.9
	return sin(GameState.time * speed + seed) * amp

func _actor_stretch(seed: float, moving: bool) -> Vector2:
	if not Config.QUALITY_ACTOR_ANIM:
		return Vector2.ONE
	var breath := sin(GameState.time * (5.1 if moving else 2.2) + seed)
	var step := sin(GameState.time * 12.0 + seed * 1.7) if moving else 0.0
	return Vector2(1.0 + breath * 0.022 - step * 0.032,
		1.0 - breath * 0.018 + step * 0.042)

func _actor_blink(seed: float) -> bool:
	return Config.QUALITY_ACTOR_ANIM and posmod(GameState.time * 0.17 + seed, 1.0) > 0.94

func _draw_blink(key: String, frame: int, wx: float, wy: float,
		scale: float, sy: float) -> void:
	var name := "%s_%d" % [key, frame]
	var sz := SpriteFactory.size_of(name)
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var s := _screen(wx, wy - 1.0)
	var iw := sz.x * scale
	var ih := sz.y * scale * sy
	var eye_y := s.y - ih * 0.62
	var eye_w := clampf(iw * 0.16, 4.0, 11.0)
	var gap := eye_w * 0.72
	var eye_h := maxf(2.0, float(Config.SCALE))
	var col := Color(0.07, 0.05, 0.08, 0.86)
	draw_rect(Rect2(roundf(s.x - gap - eye_w * 0.5), roundf(eye_y),
		roundf(eye_w), roundf(eye_h)), col)
	draw_rect(Rect2(roundf(s.x + gap - eye_w * 0.5), roundf(eye_y),
		roundf(eye_w), roundf(eye_h)), col)

func _draw() -> void:
	if GameState.state == GameState.ST_TITLE or GameState.state == GameState.ST_SELECT \
			or GameState.room.is_empty():
		return
	_update_post()
	_lava_centers.clear()
	_scene_v3_active = false
	_draw_tiles()
	_draw_room_dressing()
	_draw_room_markings()
	_draw_ambient()
	_draw_room_props()
	_draw_wall_decor()
	_draw_room_ao()
	_draw_decals()
	_draw_trap_field()
	_draw_bomb_ember_field()
	_draw_secret_crack_hint()
	_draw_door_hints()
	_draw_wall_torches()
	_draw_pedestals()
	_draw_dropped_items()
	_draw_shop_items()
	_draw_deal_offers()
	_draw_hearts()
	_draw_exit()
	_draw_tears()
	_draw_bullets()
	_draw_boss_telegraph()
	_draw_enemies()
	_draw_boss_core()
	_draw_player()
	_draw_player_orbit()
	_draw_aim_reticle()
	_draw_bomb_landing_hint()
	_draw_chests()
	_draw_sacrifice_hint()
	_draw_shopkeeper()
	_draw_deal_keeper()
	_draw_pickups()
	_draw_bombs()
	_draw_wall_lip(GameState.room)
	_draw_foreground()
	_draw_particles()
	_draw_floating_texts()
	_draw_fade()
	_draw_lights()
	_draw_fx_overlay()
	_draw_offer_tooltips()

## 墙脚软阴影：从房间内沿向中心叠 5 层渐淡暗带，给平铺地板一点体积感。
func _draw_room_ao() -> void:
	if _scene_v3_active:
		return
	if not Config.QUALITY_ENABLED or GameState.room.is_empty():
		return
	var room := GameState.room
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	var px := float(Config.TILE * Config.SCALE)
	var o := _screen(0.0, 0.0)
	var left := o.x + px
	var top := o.y + px
	var right := o.x + float(cols) * px - px
	var bottom := o.y + float(rows) * px - px
	if right <= left or bottom <= top:
		return
	for i in range(5):
		var w := 4.0 + float(i) * 5.0
		var al := 0.105 - float(i) * 0.019
		if al <= 0.0:
			continue
		var c := Color(0.03, 0.02, 0.04, al)
		draw_rect(Rect2(left, top, right - left, w), c)
		draw_rect(Rect2(left, bottom - w, right - left, w), c)
		draw_rect(Rect2(left, top, w, bottom - top), c)
		draw_rect(Rect2(right - w, top, w, bottom - top), c)

## 壁灯主题色：[外焰, 内焰]；霜地偏冷蓝、熔岩偏橙红、泥地偏暖橙。
func _torch_palette() -> Array:
	match Floors.theme_for(GameState.floor):
		2:
			return [Color(0.52, 0.78, 1.0), Color(0.88, 0.97, 1.0)]
		3:
			return [Color(1.0, 0.36, 0.16), Color(1.0, 0.78, 0.38)]
		_:
			return [Color(1.0, 0.56, 0.22), Color(1.0, 0.86, 0.48)]

## 顶墙壁灯位置（世界坐标，贴近顶墙下沿，避免被顶部 HUD 遮住）。
func _torch_points() -> Array:
	var room := GameState.room
	if room.is_empty():
		return []
	var cols := DungeonGenerator.room_cols(room)
	var rw := float(cols * Config.TILE)
	return [Vector2(rw * 0.25, Config.TILE - 2.5), Vector2(rw * 0.75, Config.TILE - 2.5)]

func _draw_wall_torches() -> void:
	if not Config.QUALITY_ENABLED:
		return
	if _scene_v3_active:
		_draw_wall_torches_v3()
		return
	if SpriteFactory.has_v2("torch_0") and Floors.theme_for(GameState.floor) == 1:
		_draw_wall_torches_v2()
		return
	var pal := _torch_palette()
	var outer: Color = pal[0]
	var inner: Color = pal[1]
	var t := GameState.time
	for tp in _torch_points():
		var s := _screen(tp.x, tp.y)
		var cx := roundf(s.x)
		var base_y := roundf(s.y)
		# 铁托架与铆钉（贴在顶墙下沿，火焰向上窜）
		draw_rect(Rect2(cx - 6.0, base_y + 2.0, 12.0, 3.0), Color(0.16, 0.12, 0.12))
		draw_rect(Rect2(cx - 2.0, base_y + 5.0, 4.0, 8.0), Color(0.25, 0.18, 0.16))
		draw_rect(Rect2(cx - 5.0, base_y + 12.0, 10.0, 3.0), Color(0.13, 0.09, 0.10))
		draw_rect(Rect2(cx - 7.0, base_y + 1.0, 2.0, 2.0), Color(0.38, 0.30, 0.22))
		draw_rect(Rect2(cx + 5.0, base_y + 1.0, 2.0, 2.0), Color(0.38, 0.30, 0.22))
		# 火苗（两团动态多边形 + 灯芯）
		var f1 := sin(t * 10.0 + tp.x * 0.11) * 2.0
		var f2 := sin(t * 15.0 + tp.x * 0.07) * 1.6
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 6.0, base_y), Vector2(cx + 6.0, base_y),
			Vector2(cx + 3.0 + f2, base_y - 7.0), Vector2(cx + f1, base_y - 15.0),
			Vector2(cx - 2.0 + f2 * 0.5, base_y - 7.0),
		]), Color(outer.r, outer.g, outer.b, 0.92))
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 3.0, base_y), Vector2(cx + 3.0, base_y),
			Vector2(cx + 1.5 + f2 * 0.5, base_y - 4.5), Vector2(cx + f1 * 0.4, base_y - 9.0),
			Vector2(cx - 1.5, base_y - 4.0),
		]), Color(inner.r, inner.g, inner.b, 0.95))
		draw_circle(Vector2(cx, base_y - 1.5), 2.0, Color(1.0, 0.98, 0.86, 0.9))
		# 向上飘的火星
		for k in range(2):
			var life := fposmod(t * 1.3 + float(k) * 0.5 + tp.x * 0.01, 1.0)
			var ex := cx + sin(t * 3.0 + float(k) * 2.1 + tp.x) * 4.0
			var ey := base_y - 9.0 - life * 13.0
			draw_rect(Rect2(roundf(ex), roundf(ey), 2.0, 2.0),
				Color(inner.r, inner.g, inner.b, (1.0 - life) * 0.65))

## Boss 房地面警示法阵（纯表现，画在地板之上、实体之下）。
func _draw_room_markings() -> void:
	var room := GameState.room
	if room.is_empty() or not Config.QUALITY_ENABLED:
		return
	if String(room.get("type", "")) != "boss":
		return
	var s := _screen(DungeonGenerator.room_w(room) * 0.5, DungeonGenerator.room_h(room) * 0.5)
	var pulse := 0.5 + 0.5 * sin(GameState.time * 1.7)
	if _glow != null:
		draw_texture_rect(_glow, Rect2(s.x - 150.0, s.y - 150.0, 300.0, 300.0),
			false, Color(0.72, 0.22, 0.18, 0.09 + 0.05 * pulse))
	var col := Color(0.80, 0.26, 0.22, 0.16 + 0.08 * pulse)
	draw_arc(s, 118.0, 0.0, TAU, 48, col, 3.0)
	draw_arc(s, 96.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, col.a * 0.75), 2.0)
	for k in range(8):
		var aa := TAU * float(k) / 8.0 + GameState.time * 0.10
		var dir := Vector2(cos(aa), sin(aa))
		draw_line(s + dir * 100.0, s + dir * 114.0, Color(col.r, col.g, col.b, col.a * 1.2), 4.0)
		draw_circle(s + dir * 118.0, 2.5, Color(col.r, col.g, col.b, col.a * 1.4))

## 房间清场 / Boss 入场与阶段转换 / 低血受击的屏幕边缘脉冲（纯表现）。
func _draw_fx_overlay() -> void:
	var now := GameState.time
	var red := 0.0
	var gold := 0.0
	if _boss_intro_at > 0.0 and now >= _boss_intro_at:
		red = maxf(red, clampf(1.0 - (now - _boss_intro_at) / 1.1, 0.0, 1.0) * 0.60)
	if _boss_phase_at > 0.0 and now >= _boss_phase_at:
		red = maxf(red, clampf(1.0 - (now - _boss_phase_at) / 0.9, 0.0, 1.0) * 0.90)
	if _boss_dead_at > 0.0 and now >= _boss_dead_at:
		gold = maxf(gold, clampf(1.0 - (now - _boss_dead_at) / 1.0, 0.0, 1.0) * 0.95)
	if _clear_at > 0.0 and now >= _clear_at:
		gold = maxf(gold, clampf(1.0 - (now - _clear_at) / 0.65, 0.0, 1.0) * 0.75)
	var top := float(Config.HUD_H)
	if red > 0.0:
		_edge_glow(Color(0.72, 0.08, 0.10), red * 0.26, top)
	if gold > 0.0:
		_edge_glow(Color(1.0, 0.82, 0.42), gold * 0.20, top)

func _edge_glow(c: Color, strength: float, top: float) -> void:
	for i in range(5):
		var a := strength * (1.0 - float(i) / 5.0)
		var w := 3.0 + float(i) * 7.0
		var col := Color(c.r, c.g, c.b, a)
		draw_rect(Rect2(0, top, Config.CANVAS_W, w), col)
		draw_rect(Rect2(0, Config.CANVAS_H - w, Config.CANVAS_W, w), col)
		draw_rect(Rect2(0, top, w, Config.CANVAS_H - top), col)
		draw_rect(Rect2(Config.CANVAS_W - w, top, w, Config.CANVAS_H - top), col)

## 地板材质细节使用的确定性伪随机数（区间 [a, b]）；不触碰任何 RNG 流。
func _decor_rand(state: Array, a: float, b: float) -> float:
	state[0] = (int(state[0]) * 1103515245 + 12345) & 0x7fffffff
	return a + (b - a) * float(state[0]) / 2147483647.0

func _img_plot(img: Image, x: int, y: int, c: Color, a: float) -> void:
	var m := 24 * Config.RENDER_DENSITY
	if x < m or y < m or x >= img.get_width() - m or y >= img.get_height() - m:
		return
	var base := img.get_pixel(x, y)
	img.set_pixel(x, y, base.lerp(c, a))

func _img_line(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color, a: float) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var guard := 0
	while guard < 64:
		guard += 1
		_img_plot(img, x0, y0, c, a)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy

## 按楼层主题烘焙地面细节（P5：按 RENDER_DENSITY 放大坐标/半径/点密度，保持视觉比例并提升 2× 细节）。
func _bake_floor_decor(img: Image, floor_n: int, dv: int, cols: int, rows: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if w < 80 or h < 80:
		return
	var B := float(Config.RENDER_DENSITY)
	var Bi := Config.RENDER_DENSITY
	var state := [(dv * 7919 + floor_n * 104729 + cols * 31 + rows * 17 + 12345) & 0x7fffffff]
	var dark := Color(0.12, 0.09, 0.08)
	var light := Color(0.80, 0.72, 0.56)
	var m_in := int(36.0 * B)
	# 裂纹 / 熔岩裂隙
	var cracks := 3 * Bi
	for k in range(cracks):
		var x := int(_decor_rand(state, float(m_in), float(w - m_in)))
		var y := int(_decor_rand(state, float(m_in), float(h - m_in)))
		var ang := _decor_rand(state, 0.0, TAU)
		var segs := 3 + int(_decor_rand(state, 0.0, 2.99))
		for seg in range(segs):
			var step_len := _decor_rand(state, 4.0, 9.0) * B
			var nx := clampi(x + int(cos(ang) * step_len), int(28.0 * B), w - int(29.0 * B))
			var ny := clampi(y + int(sin(ang) * step_len), int(28.0 * B), h - int(29.0 * B))
			_img_line(img, x + Bi, y + Bi, nx + Bi, ny + Bi, dark, 0.40)
			if floor_n == 3:
				_img_line(img, x, y, nx, ny, Color(1.0, 0.42, 0.14), 0.65)
			else:
				_img_line(img, x, y, nx, ny, light, 0.12)
			x = nx
			y = ny
			ang += _decor_rand(state, -0.7, 0.7)
	# 苔藓 / 霜斑 / 灰烬
	for p in range(3):
		var pad := 38.0 * B
		var cx := int(_decor_rand(state, pad, float(w) - pad))
		var cy := int(_decor_rand(state, pad, float(h) - pad))
		var rad := _decor_rand(state, 6.0, 13.0) * B
		var puff_dots := 34 * Bi * Bi
		for j in range(puff_dots):
			var a2 := _decor_rand(state, 0.0, TAU)
			var r2 := _decor_rand(state, 0.0, rad)
			var px := clampi(int(float(cx) + cos(a2) * r2), int(28.0 * B), w - int(28.0 * B) - 1)
			var py := clampi(int(float(cy) + sin(a2) * r2 * 0.65), int(28.0 * B), h - int(28.0 * B) - 1)
			var pc := Color(0.26, 0.38, 0.24)
			var pa := 0.50
			if floor_n == 2:
				pc = Color(0.62, 0.80, 0.90)
				pa = 0.40
			elif floor_n == 3:
				pc = Color(0.20, 0.14, 0.13)
				pa = 0.55
			_img_plot(img, px, py, pc, pa)
	# 水洼（1 层泥水 / 2 层薄冰）
	if floor_n != 3:
		for p in range(2):
			var pad2 := 42.0 * B
			var cx2 := int(_decor_rand(state, pad2, float(w) - pad2))
			var cy2 := int(_decor_rand(state, pad2, float(h) - pad2))
			var rx := _decor_rand(state, 7.0, 13.0) * B
			var ry := _decor_rand(state, 3.0, 5.5) * B
			var water := Color(0.17, 0.24, 0.31) if floor_n != 2 else Color(0.58, 0.76, 0.86)
			var wa := 0.44 if floor_n != 2 else 0.34
			var irx := int(ceil(rx + 0.5))
			var iry := int(ceil(ry + 0.5))
			for yy in range(-iry, iry + 1):
				for xx in range(-irx, irx + 1):
					var u := float(xx) / maxf(1.0, rx)
					var v := float(yy) / maxf(1.0, ry)
					if u * u + v * v <= 1.0:
						_img_plot(img, cx2 + xx, cy2 + yy, water, wa)
			for k in range(2):
				var hx := cx2 - int(rx * 0.45) + k * int(3.0 * B)
				var hy := cy2 - int(ry * 0.4)
				for kk in range(Bi):
					_img_plot(img, hx, hy + kk, Color(0.86, 0.94, 1.0), 0.30)
	# 细碎砂砾
	for k in range(24 * Bi * Bi):
		var sx := int(_decor_rand(state, 30.0 * B, float(w) - 30.0 * B))
		var sy := int(_decor_rand(state, 30.0 * B, float(h) - 30.0 * B))
		_img_plot(img, sx, sy, light if k % 2 == 0 else dark, 0.26)

## 房间地板是静态的：按楼层 + 装饰相位 + 本房尺寸预合成底图（P5 在 2× 缓存分辨率上绘制 2× 地砖）。
func _floor_bg(floor_n: int, dv: int, cols: int, rows: int) -> ImageTexture:
	var phase := int(posmod(dv, 4))
	var B := Config.RENDER_DENSITY
	var key := "%d_%d_%dx%d_b%d" % [floor_n, phase, cols, rows, B]
	if _floor_bgs.has(key):
		return _floor_bgs[key]
	var tpx := Config.TILE * B
	var w := cols * tpx
	var h := rows * tpx
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# 2×2 砖组共用一个 variant（消除 1 格一换色的棋盘感），每格地砖 1:1 使用 2× 纹理。
	for gy in range(0, rows, 2):
		for gx in range(0, cols, 2):
			var base: Texture2D = SpriteFactory.floor_tile(floor_n,
				(gx * 7 + gy * 13 + phase) % 4)
			if base == null:
				continue
			var src: Image = base.get_image()
			if src == null:
				continue
			if src.get_format() != Image.FORMAT_RGBA8:
				src.convert(Image.FORMAT_RGBA8)
			if src.get_width() != tpx or src.get_height() != tpx:
				src.resize(tpx, tpx, Image.INTERPOLATE_NEAREST)
			for suby in range(2):
				for subx in range(2):
					var cx := gx + subx
					var cy := gy + suby
					if cx >= cols or cy >= rows:
						continue
					img.blit_rect(src, Rect2i(0, 0, tpx, tpx), Vector2i(cx * tpx, cy * tpx))
	# 2×2 砖组边界弱缝
	for gy in range(0, rows, 2):
		for gx in range(0, cols, 2):
			var x0 := gx * tpx
			var y0 := gy * tpx
			var gw := mini(2, cols - gx) * tpx
			var gh := mini(2, rows - gy) * tpx
			for i in range(gw):
				var p := img.get_pixel(x0 + i, y0)
				img.set_pixel(x0 + i, y0, p.lightened(0.06))
				p = img.get_pixel(x0 + i, y0 + gh - 1)
				img.set_pixel(x0 + i, y0 + gh - 1, p.darkened(0.12))
			for i in range(gh):
				var pv := img.get_pixel(x0, y0 + i)
				img.set_pixel(x0, y0 + i, pv.lightened(0.05))
				pv = img.get_pixel(x0 + gw - 1, y0 + i)
				img.set_pixel(x0 + gw - 1, y0 + i, pv.darkened(0.10))
	# 确定性磨损斑点
	for i in range(64 * B * B):
		var wx := int(posmod(i * 73 + 19, w))
		var wy := int(posmod(i * 47 + 11, h))
		img.set_pixel(wx, wy, img.get_pixel(wx, wy).darkened(0.10))
	_bake_floor_decor(img, floor_n, dv, cols, rows)
	# 中心暖光/边缘压暗改由 post_grade 着色器与 _draw_room_ao 完成，避免 2× 逐像素 GDScript 循环造成 Web 卡顿。
	var tex := ImageTexture.create_from_image(img)
	_floor_bgs[key] = tex
	return tex

## 墙砖倒角预合成，避免每格墙每帧多画四条高光/阴影。
func _wall_beveled(floor_n: int) -> ImageTexture:
	if _wall_bgs.has(floor_n):
		return _wall_bgs[floor_n]
	var src_tex := SpriteFactory.floor_wall(floor_n)
	if src_tex == null:
		return null
	var src: Image = src_tex.get_image().duplicate()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	for x in range(w):
		var p := src.get_pixel(x, 0)
		src.set_pixel(x, 0, p.lightened(0.20))
		p = src.get_pixel(x, h - 1)
		src.set_pixel(x, h - 1, p.darkened(0.26))
	for y in range(h):
		var pv := src.get_pixel(0, y)
		src.set_pixel(0, y, pv.lightened(0.14))
		pv = src.get_pixel(w - 1, y)
		src.set_pixel(w - 1, y, pv.darkened(0.22))
	var out := ImageTexture.create_from_image(src)
	_wall_bgs[floor_n] = out
	return out

func _shell_key(floor_n: int, dv: int, cols: int, rows: int, door_mask: int) -> String:
	return "%d_%d_%dx%d_%d" % [floor_n, int(posmod(dv, 4)), cols, rows, door_mask]

func _in_spans(v: int, spans: Array) -> bool:
	for s in spans:
		if v >= int(s[0]) and v < int(s[1]):
			return true
	return false

## 地板 + 等厚砖墙带 + 墙脚转折合成一张图（P5：2× 缓存分辨率）；门洞只挖暗底，动态门效另画。
func _room_shell(floor_n: int, dv: int, cols: int, rows: int, door_mask: int) -> ImageTexture:
	var key := _shell_key(floor_n, dv, cols, rows, door_mask)
	if _shell_bgs.has(key):
		return _shell_bgs[key]
	var floor_tex := _floor_bg(floor_n, dv, cols, rows)
	if floor_tex == null:
		return null
	var img: Image = floor_tex.get_image().duplicate()
	var wall_tex := _wall_beveled(floor_n)
	var B := Config.RENDER_DENSITY
	var tpx := Config.TILE * B
	var w := cols * tpx
	var h := rows * tpx
	var midc := (cols - 1) / 2
	var midr := (rows - 1) / 2
	var ow := int(round(float(Config.DOOR_RECESS_W) * B))
	var hspan := int(round(float(Config.TILE - Config.DOOR_RECESS_W) * 0.5 * B))
	var opens := {}
	if door_mask & 1:
		opens["n"] = Rect2i(midc * tpx + hspan, 0, ow, tpx)
	if door_mask & 4:
		opens["s"] = Rect2i(midc * tpx + hspan, h - tpx, ow, tpx)
	if door_mask & 8:
		opens["w"] = Rect2i(0, midr * tpx + hspan, tpx, ow)
	if door_mask & 2:
		opens["e"] = Rect2i(w - tpx, midr * tpx + hspan, tpx, ow)
	if wall_tex != null:
		var wi := wall_tex.get_image()
		var cw := mini(wi.get_width(), tpx)
		var chh := mini(wi.get_height(), tpx)
		for c in range(cols):
			for r in range(rows):
				if c != 0 and r != 0 and c != cols - 1 and r != rows - 1:
					continue
				var cell := Rect2i(c * tpx, r * tpx, tpx, tpx)
				var covered := false
				for k in opens:
					if cell.intersects(opens[k]):
						covered = true
						break
				if covered:
					continue
				img.blend_rect(wi, Rect2i(0, 0, cw, chh), cell.position)
	# 门洞暗底 + 洞口描边
	var recess := Color(0.11, 0.09, 0.12, 1.0)
	var outline := Color(0.07, 0.05, 0.07, 1.0)
	for k in opens:
		var o: Rect2i = opens[k]
		img.fill_rect(o, recess)
		img.fill_rect(Rect2i(o.position.x, o.position.y, o.size.x, 1), outline)
		img.fill_rect(Rect2i(o.position.x, o.position.y + o.size.y - 1, o.size.x, 1), outline)
		img.fill_rect(Rect2i(o.position.x, o.position.y, 1, o.size.y), outline)
		img.fill_rect(Rect2i(o.position.x + o.size.x - 1, o.position.y, 1, o.size.y), outline)
	# 墙脚转折：暗缝贴墙、暖高光贴地（四边一致，跳过门洞）
	var hs := []
	var vs := []
	if door_mask & 1:
		hs.append([midc * tpx + hspan, midc * tpx + hspan + ow])
	if door_mask & 4:
		hs.append([midc * tpx + hspan, midc * tpx + hspan + ow])
	if door_mask & 8:
		vs.append([midr * tpx + hspan, midr * tpx + hspan + ow])
	if door_mask & 2:
		vs.append([midr * tpx + hspan, midr * tpx + hspan + ow])
	var warm := Color(0.62, 0.50, 0.38, 1.0)
	for x in range(tpx, w - tpx):
		if not _in_spans(x, hs):
			img.set_pixel(x, tpx - 1, img.get_pixel(x, tpx - 1).darkened(0.30))
			img.set_pixel(x, tpx, img.get_pixel(x, tpx).lerp(warm, 0.5))
			img.set_pixel(x, h - tpx, img.get_pixel(x, h - tpx).darkened(0.30))
			img.set_pixel(x, h - tpx - 1,
				img.get_pixel(x, h - tpx - 1).lerp(warm, 0.4))
	for y in range(tpx, h - tpx):
		if not _in_spans(y, vs):
			img.set_pixel(tpx - 1, y, img.get_pixel(tpx - 1, y).darkened(0.30))
			img.set_pixel(tpx, y, img.get_pixel(tpx, y).lerp(warm, 0.5))
			img.set_pixel(w - tpx, y, img.get_pixel(w - tpx, y).darkened(0.30))
			img.set_pixel(w - tpx - 1, y,
				img.get_pixel(w - tpx - 1, y).lerp(warm, 0.4))
	# 四角 L 形角石（2× 尺寸）
	var stone := Color(0.38, 0.33, 0.30, 1.0)
	var stone_hi := Color(0.51, 0.45, 0.39, 1.0)
	var stone_dk := Color(0.23, 0.20, 0.19, 1.0)
	var bv := 2 * B
	for corner in [Vector2i(0, 0), Vector2i(w - tpx, 0),
			Vector2i(0, h - tpx), Vector2i(w - tpx, h - tpx)]:
		img.fill_rect(Rect2i(corner.x, corner.y, tpx, tpx), stone)
		img.fill_rect(Rect2i(corner.x + B, corner.y + B, tpx - 2 * B, bv), stone_hi)
		img.fill_rect(Rect2i(corner.x + B, corner.y + B, bv, tpx - 2 * B), stone_hi)
		img.fill_rect(Rect2i(corner.x + B, corner.y + tpx - bv - B, tpx - 2 * B, bv), stone_dk)
		img.fill_rect(Rect2i(corner.x + tpx - bv - B, corner.y + B, bv, tpx - 2 * B), stone_dk)
	var out := ImageTexture.create_from_image(img)
	_shell_bgs[key] = out
	return out

func _recess_key(dir: String, locked: bool, floor_n: int) -> String:
	return "%s_%d_%d" % [dir, 1 if locked else 0, floor_n]

func _fill_frame(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, 1), c)
	img.fill_rect(Rect2i(x, y + h - 1, w, 1), c)
	img.fill_rect(Rect2i(x, y, 1, h), c)
	img.fill_rect(Rect2i(x + w - 1, y, 1, h), c)

## 北向门洞底稿：暗洞 + 门框石 + 门板/半开门扇 + 开门暖光；其余方向由变换导出。
func _build_recess_img(locked: bool) -> Image:
	var ow := int(Config.DOOR_RECESS_W)
	var band := int(Config.TILE)
	var spill := int(Config.RECESS_SPILL)
	var cw := ow + 10
	var ch := band + spill
	var img := Image.create_empty(cw, ch, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var stone := Color(0.38, 0.33, 0.30, 1.0)
	var stone_hi := Color(0.51, 0.45, 0.39, 1.0)
	var stone_dk := Color(0.23, 0.20, 0.19, 1.0)
	var outline := Color(0.09, 0.06, 0.09, 1.0)
	var wood := Color(0.42, 0.25, 0.21, 1.0)
	var wood_hi := Color(0.61, 0.42, 0.31, 1.0)
	var wood_dk := Color(0.24, 0.15, 0.13, 1.0)
	var panel := Color(0.50, 0.31, 0.24, 1.0)
	var iron := Color(0.36, 0.38, 0.42, 1.0)
	var gold := Color(0.91, 0.72, 0.35, 1.0)
	var gold_hi := Color(1.0, 0.93, 0.69, 1.0)
	var red := Color(0.88, 0.27, 0.31, 1.0)
	var recess := Color(0.11, 0.09, 0.12, 1.0)
	var recess_dk := Color(0.07, 0.05, 0.08, 1.0)
	var warm_th := Color(0.85, 0.67, 0.39, 1.0)
	# 洞内 + 洞口描边
	img.fill_rect(Rect2i(5, 0, ow, band), recess_dk if not locked else recess)
	_fill_frame(img, 5, 0, ow, band, outline)
	# 侧框石
	img.fill_rect(Rect2i(0, 0, 5, band), stone)
	img.fill_rect(Rect2i(0, 0, 1, band), stone_hi)
	img.fill_rect(Rect2i(ow + 5, 0, 5, band), stone)
	img.fill_rect(Rect2i(ow + 9, 0, 1, band), stone_dk)
	# 外侧门楣
	img.fill_rect(Rect2i(1, 0, cw - 2, 2), stone_hi)
	img.fill_rect(Rect2i(1, 0, cw - 2, 1), outline)
	var lh := band - 4
	if not locked:
		# 半开门扇（左）+ 门槛暖光 + 暖光溢出
		img.fill_rect(Rect2i(6, 2, 6, lh), wood_dk)
		_fill_frame(img, 6, 2, 6, lh, outline)
		img.fill_rect(Rect2i(7, 3, 4, 4), panel)
		img.fill_rect(Rect2i(7, 8, 4, 4), panel)
		img.fill_rect(Rect2i(7, 3, 4, 1), wood_hi)
		img.fill_rect(Rect2i(7, 8, 4, 1), wood_hi)
		img.fill_rect(Rect2i(10, 8, 1, 1), gold)
		img.fill_rect(Rect2i(6, band - 1, ow - 2, 1), warm_th)
		for i in range(spill):
			var t := float(i) / float(spill)
			var hw := 10 + int(float(i) * 0.9)
			var a := 0.20 * (1.0 - t) + 0.03
			img.fill_rect(Rect2i(cw / 2 - hw, band + i, hw * 2, 1),
				Color(1.0, 0.82, 0.55, a))
	else:
		# 关门门板：板缝 + 合页 + 把手
		var lx := 7
		var lw := ow - 4
		img.fill_rect(Rect2i(lx, 2, lw, lh), wood)
		_fill_frame(img, lx, 2, lw, lh, outline)
		img.fill_rect(Rect2i(lx + 1, 3, lw - 2, 1), wood_hi)
		img.fill_rect(Rect2i(lx + 8, 3, 1, lh - 2), wood_dk)
		img.fill_rect(Rect2i(lx + 14, 3, 1, lh - 2), wood_dk)
		img.fill_rect(Rect2i(lx + 1, 4, 2, 3), iron)
		img.fill_rect(Rect2i(lx + 1, lh - 4, 2, 3), iron)
		img.fill_rect(Rect2i(lx + lw - 3, 2 + lh / 2 - 1, 2, 2), gold)
		# 小号红锁徽记
		var cx := lx + lw / 2
		var cy := 2 + lh / 2
		img.fill_rect(Rect2i(cx - 2, cy - 5, 5, 2), gold)
		img.fill_rect(Rect2i(cx - 3, cy - 3, 7, 6), red)
		_fill_frame(img, cx - 3, cy - 3, 7, 6, outline)
		img.fill_rect(Rect2i(cx, cy - 1, 1, 2), gold_hi)
	return img

## 嵌入式门洞动态层：n 为底稿，s/e/w 由翻转与旋转导出。
## 像素级 2× 提升（EPX/Scale2x）：保留调色板与硬边，补全对角细像素，用于门洞等程序化小图层。
func _epx_upscale_img(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.create_empty(w * 2, h * 2, false, Image.FORMAT_RGBA8)
	var getp := func(x: int, y: int) -> Color:
		if x < 0 or y < 0 or x >= w or y >= h:
			return Color(0, 0, 0, 0)
		return src.get_pixel(x, y)
	for y in range(h):
		for x in range(w):
			var e: Color = getp.call(x, y)
			var a: Color = getp.call(x, y - 1)
			var b: Color = getp.call(x + 1, y)
			var c: Color = getp.call(x - 1, y)
			var d: Color = getp.call(x, y + 1)
			var e0 := e
			var e1 := e
			var e2 := e
			var e3 := e
			if c == a and c != d and a != b:
				e0 = a
			if a == b and a != c and b != d:
				e1 = b
			if d == c and d != b and c != a:
				e2 = c
			if b == d and b != a and d != c:
				e3 = d
			out.set_pixel(x * 2, y * 2, e0)
			out.set_pixel(x * 2 + 1, y * 2, e1)
			out.set_pixel(x * 2, y * 2 + 1, e2)
			out.set_pixel(x * 2 + 1, y * 2 + 1, e3)
	return out

func _door_recess(dir: String, locked: bool, floor_n: int) -> ImageTexture:
	var key := _recess_key(dir, locked, floor_n)
	if _recess_bgs.has(key):
		return _recess_bgs[key]
	var img := _build_recess_img(locked)
	if Config.RENDER_DENSITY > 1:
		img = _epx_upscale_img(img)
	if dir == "s":
		img.flip_y()
	elif dir == "e":
		img.rotate_90(CLOCKWISE)
	elif dir == "w":
		img.rotate_90(CLOCKWISE)
		img.flip_x()
	var out := ImageTexture.create_from_image(img)
	_recess_bgs[key] = out
	return out

## 门框 + 门板是静态的，预合成为一张底图；脉冲、门闩与箭头再按帧叠加。
func _door_base(key: String) -> ImageTexture:
	if _door_bases.has(key):
		return _door_bases[key]
	var tex := SpriteFactory.tex(key)
	if tex == null:
		return null
	var B := Config.RENDER_DENSITY
	var lsz := SpriteFactory.size_of(key)
	var dw := lsz.x * float(Config.SCALE) * DOOR_DRAW_SCALE
	var dh := lsz.y * float(Config.SCALE) * DOOR_DRAW_SCALE
	# 缓存按画布像素 × B 创建；绘制时按 base.width / B 使用。
	var iw := int(ceilf((dw + DOOR_PAD_X * 2.0) * B))
	var ih := int(ceilf((dh + DOOR_PAD_TOP + DOOR_PAD_BOTTOM) * B))
	var img := Image.create_empty(iw, ih, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lx := DOOR_PAD_X * B
	var tx := DOOR_PAD_TOP * B
	var cw := int(dw * B)
	var ch := int(dh * B)
	img.fill_rect(Rect2i(lx + 3 * B, tx + 3 * B, cw, ch),
		Color(0.05, 0.04, 0.06, 0.55))
	var src: Image = tex.get_image().duplicate()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	src.resize(cw, ch, Image.INTERPOLATE_NEAREST)
	img.blend_rect(src, Rect2i(0, 0, cw, ch), Vector2i(int(lx), int(tx)))
	var out := ImageTexture.create_from_image(img)
	_door_bases[key] = out
	return out

func _draw_tiles() -> void:
	var room: Dictionary = GameState.room
	var grid: Array = room["grid"]
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	var rw := float(cols * Config.TILE)
	var rh := float(rows * Config.TILE)
	var floor_n := Floors.theme_for(GameState.floor)
	var dv := int(room.get("decorVariant", 0))
	var tile_px := Config.TILE * Config.SCALE
	var origin := _screen(0.0, 0.0)
	var pseudo := Config.QUALITY_ENABLED and Config.QUALITY_PSEUDO_3D
	# 精修像素场景 v3：三章主题（青苔遗迹 c / 霜铃回廊 frost / 熔核深渊 magma）对应尺寸底图存在时优先生效。
	if pseudo and _scene_shell(cols, rows, floor_n) != null:
		_draw_tiles_v3(room, grid, cols, rows, rw, rh, floor_n, dv)
		return
	# art_v2：泥沼地窖（第 1 章）走原生高精度烘焙路径；其余章节仍走旧管线（后续阶段推广）。
	if pseudo and floor_n == 1 and SpriteFactory.has_v2("tile_floor_0"):
		_draw_tiles_v2(room, grid, cols, rows, rw, rh, floor_n, dv)
		return
	if pseudo:
		var mask := 0
		if bool(room["doors"].get("n", false)):
			mask |= 1
		if bool(room["doors"].get("e", false)):
			mask |= 2
		if bool(room["doors"].get("s", false)):
			mask |= 4
		if bool(room["doors"].get("w", false)):
			mask |= 8
		var shell := _room_shell(floor_n, dv, cols, rows, mask)
		if shell != null:
			draw_texture_rect(shell, Rect2(origin.x, origin.y,
				rw * Config.SCALE, rh * Config.SCALE), false)
		for c in range(cols):
			for r in range(rows):
				var t := int(grid[c][r])
				if t != Config.G_ROCK and t != Config.G_MUD and t != Config.G_GRASS and t != Config.G_ICE and t != Config.G_LAVA:
					continue
				var s := _screen(c * Config.TILE, r * Config.TILE)
				var overlay: Texture2D = null
				match t:
					Config.G_ROCK: overlay = SpriteFactory.tex("rock" if (c + r) % 2 == 0 else "rock2")
					Config.G_MUD: overlay = SpriteFactory.tex("mud")
					Config.G_GRASS: overlay = SpriteFactory.tex("grass")
				if overlay != null:
					draw_texture_rect(overlay, Rect2(s.x, s.y, tile_px, tile_px), false)
				elif t == Config.G_ICE or t == Config.G_LAVA:
					_draw_special_tile(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
				if t == Config.G_LAVA:
					_lava_centers.append(Vector2(c * Config.TILE + Config.TILE * 0.5, r * Config.TILE + Config.TILE * 0.5))
				if t == Config.G_MUD or t == Config.G_ICE or t == Config.G_LAVA:
					_draw_hazard_anim(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
	else:
		var bg := _floor_bg(floor_n, dv, cols, rows)
		if bg != null:
			draw_texture_rect(bg, Rect2(origin.x, origin.y,
				rw * Config.SCALE, rh * Config.SCALE), false)
		for c in range(cols):
			for r in range(rows):
				var s := _screen(c * Config.TILE, r * Config.TILE)
				var t := int(grid[c][r])
				if t == Config.G_DOOR_OPEN:
					continue
				var overlay: Texture2D = null
				match t:
					Config.G_WALL: overlay = _wall_beveled(floor_n)
					Config.G_ROCK: overlay = SpriteFactory.tex("rock" if (c + r) % 2 == 0 else "rock2")
					Config.G_MUD: overlay = SpriteFactory.tex("mud")
					Config.G_GRASS: overlay = SpriteFactory.tex("grass")
				if overlay != null:
					draw_texture_rect(overlay, Rect2(s.x, s.y, tile_px, tile_px), false)
				elif t == Config.G_ICE or t == Config.G_LAVA:
					_draw_special_tile(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
				if t == Config.G_LAVA:
					_lava_centers.append(Vector2(c * Config.TILE + Config.TILE * 0.5, r * Config.TILE + Config.TILE * 0.5))
				if t == Config.G_MUD or t == Config.G_ICE or t == Config.G_LAVA:
					_draw_hazard_anim(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
	_draw_doors()

## ---------- P5 M3：房间语义装饰 / 章节道具 / 墙面装饰 / 前景遮挡 ----------

func _prand(seed: int) -> float:
	var x := (seed * 1103515245 + 12345) & 0x7fffffff
	x = (x * 1103515245 + 12345) & 0x7fffffff
	return float(x % 10000) / 10000.0

func _type_seed(t: String) -> int:
	var h := 7
	for i in range(t.length()):
		h = (h * 31 + t.unicode_at(i)) & 0x7fffffff
	return h

func _room_center_logical() -> Vector2:
	var r := GameState.room
	return Vector2(DungeonGenerator.room_w(r) * 0.5, DungeonGenerator.room_h(r) * 0.5)

## 房型地面纹章：只在地面层绘制低透明度符文/光环，不影响碰撞与可读性。
func _draw_room_dressing() -> void:
	if SettingsStore.quality_level() <= 0 or GameState.room.is_empty():
		return
	var room: Dictionary = GameState.room
	var typ := String(room.get("type", ""))
	var rw := DungeonGenerator.room_w(room)
	var rh := DungeonGenerator.room_h(room)
	var c := _screen(rw * 0.5, rh * 0.5)
	var u := float(Config.TILE * Config.SCALE)
	var tm := GameState.time
	var main_col := Color(0, 0, 0, 0)
	var soft_col := Color(0, 0, 0, 0)
	var kind := ""
	match typ:
		"boss":
			main_col = Color(1.0, 0.36, 0.28, 0.24); soft_col = Color(1.0, 0.55, 0.3, 0.12); kind = "boss"
		"challenge":
			main_col = Color(1.0, 0.66, 0.26, 0.22); soft_col = Color(1.0, 0.8, 0.4, 0.1); kind = "challenge"
		"curse":
			main_col = Color(0.68, 0.38, 0.94, 0.22); soft_col = Color(0.55, 0.3, 0.8, 0.1); kind = "rune"
		"sacrifice":
			main_col = Color(0.88, 0.24, 0.34, 0.22); soft_col = Color(0.65, 0.16, 0.24, 0.1); kind = "altar"
		"deal":
			if String(room.get("dealType", "devil")) == "angel":
				main_col = Color(0.72, 0.9, 1.0, 0.24); soft_col = Color(1.0, 0.94, 0.68, 0.12); kind = "angel"
			else:
				main_col = Color(0.9, 0.36, 0.42, 0.22); soft_col = Color(0.62, 0.22, 0.55, 0.12); kind = "devil"
		"vault", "treasure":
			main_col = Color(1.0, 0.8, 0.34, 0.20); soft_col = Color(1.0, 0.9, 0.55, 0.1); kind = "coin"
		"shop":
			main_col = Color(0.62, 0.84, 0.62, 0.16); soft_col = Color(0.9, 0.8, 0.5, 0.1); kind = "shop"
		"secret":
			main_col = Color(0.42, 0.84, 0.78, 0.20); soft_col = Color(0.7, 1.0, 0.92, 0.1); kind = "rune"
		"elite":
			main_col = Color(0.95, 0.62, 0.26, 0.14); soft_col = Color(1.0, 0.8, 0.4, 0.06); kind = "ring"
	if kind.is_empty():
		return
	var pulse := 0.82 + 0.18 * sin(tm * 2.2 + float(int(room.get("gx", 0)) + int(room.get("gy", 0))) * 1.3)
	if kind == "shop":
		# 商店：顶部条纹遮阳棚 + 中央铜币地毯
		var top_y := _screen(0.0, Config.TILE * 0.98).y
		var x0 := _screen(Config.TILE * 2.0, 0.0).x
		var x1 := _screen(rw - Config.TILE * 2.0, 0.0).x
		for i in range(10):
			var xx := lerpf(x0, x1, float(i) / 10.0)
			var w := (x1 - x0) / 10.0
			var col := Color(0.82, 0.34, 0.32, 0.55) if i % 2 == 0 else Color(0.92, 0.86, 0.72, 0.5)
			draw_rect(Rect2(xx, top_y - 14.0, w + 1.0, 14.0), col)
			draw_rect(Rect2(xx, top_y - 14.0, w + 1.0, 2.0), Color(1, 1, 1, 0.18))
		draw_arc(c, u * 1.1, 0.0, TAU, 28, Color(main_col.r, main_col.g, main_col.b, main_col.a * pulse), 3.0)
		draw_circle(c, u * 0.32, Color(soft_col.r, soft_col.g, soft_col.b, soft_col.a * pulse))
		return
	# 大环 + 细环 + 刻度
	var rad := u * (1.55 if kind == "boss" else (1.2 if kind == "altar" else 1.05))
	draw_circle(c, rad, Color(soft_col.r, soft_col.g, soft_col.b, soft_col.a * pulse))
	draw_arc(c, rad, 0.0, TAU, 36, Color(main_col.r, main_col.g, main_col.b, main_col.a * pulse), 3.5)
	draw_arc(c, rad * 0.78, 0.0, TAU, 32, Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.75), 1.8)
	var spokes := 8 if kind != "angel" else 12
	for i in range(spokes):
		var a := TAU * float(i) / float(spokes) + tm * (0.08 if kind == "boss" else 0.035)
		var r0 := rad * 0.78
		var r1 := rad * (1.0 if kind != "rune" else 0.9)
		draw_line(c + Vector2(cos(a), sin(a)) * r0, c + Vector2(cos(a), sin(a)) * r1,
			Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.95), 2.2)
		if kind == "rune" or kind == "altar":
			var dp := c + Vector2(cos(a), sin(a)) * (rad * 0.88)
			draw_rect(Rect2(dp.x - 3.0, dp.y - 3.0, 6.0, 6.0), Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.9))
	if kind == "boss":
		for i in range(3):
			var rr := rad * (0.28 + 0.2 * float(i))
			draw_arc(c, rr, tm * 0.4 * (1 if i % 2 == 0 else -1), tm * 0.4 * (1 if i % 2 == 0 else -1) + PI * 1.25, 18,
				Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.65), 2.0)
	elif kind == "devil":
		var tri_r := rad * 0.55
		for i in range(5):
			var a2 := -PI * 0.5 + TAU * float(i) / 5.0 + tm * 0.12
			var p1 := c + Vector2(cos(a2), sin(a2)) * tri_r
			var a3 := -PI * 0.5 + TAU * float(i + 2) / 5.0 + tm * 0.12
			var p2 := c + Vector2(cos(a3), sin(a3)) * tri_r
			draw_line(p1, p2, Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.8), 2.0)
	elif kind == "angel":
		for sgn in [-1.0, 1.0]:
			for w in range(3):
				var a4 := -0.25 + float(w) * 0.22
				var p0 := c + Vector2(sgn * rad * (0.18 + 0.18 * float(w)), -rad * 0.1)
				var p1b := c + Vector2(sgn * rad * (0.75 + 0.12 * float(w)), -rad * 0.42 + sin(a4) * rad * 0.1)
				draw_line(p0, p1b, Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.85), 3.0)
	elif kind == "altar":
		for i in range(4):
			var a5 := TAU * float(i) / 4.0 + PI * 0.25
			var pp := c + Vector2(cos(a5), sin(a5)) * rad * 0.52
			draw_rect(Rect2(pp.x - 4.0, pp.y - 4.0, 8.0, 8.0), Color(1.0, 0.4, 0.36, 0.5 + 0.25 * sin(tm * 5.0 + float(i))))
	elif kind == "challenge":
		draw_line(c + Vector2(-rad * 0.55, 0), c + Vector2(rad * 0.55, 0),
			Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.8), 3.0)
		draw_line(c + Vector2(0, -rad * 0.55), c + Vector2(0, rad * 0.55),
			Color(main_col.r, main_col.g, main_col.b, main_col.a * 0.8), 3.0)

## 章节场景道具：沿墙边/角落确定性摆放，只读房间类型/坐标，不消费 RNG。
func _prop_layout() -> Array:
	var room: Dictionary = GameState.room
	if room.is_empty():
		return []
	var theme := Floors.theme_for(GameState.floor)
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	var gx := int(room.get("gx", 0))
	var gy := int(room.get("gy", 0))
	var midc := int((cols - 1) / 2)
	var midr := int((rows - 1) / 2)
	var slots := [
		Vector2i(2, 1), Vector2i(cols - 3, 1), Vector2i(2, rows - 2), Vector2i(cols - 3, rows - 2),
		Vector2i(1, 2), Vector2i(cols - 2, rows - 3), Vector2i(4, 1), Vector2i(cols - 5, rows - 2),
	]
	var kinds_by_theme := {
		1: ["crate", "bones", "mushroom", "root"],
		2: ["crystal", "urn", "snowpile", "crystal"],
		3: ["obsidian", "brazier", "charred", "lavarock"],
	}
	var kinds: Array = kinds_by_theme.get(theme, kinds_by_theme[1])
	var out: Array = []
	for i in range(slots.size()):
		var cell: Vector2i = slots[i]
		if absi(cell.x - midc) <= 1 or absi(cell.y - midr) <= 1:
			continue
		if cell.x < 1 or cell.y < 1 or cell.x > cols - 2 or cell.y > rows - 2:
			continue
		var tile := int((room["grid"] as Array)[cell.x][cell.y])
		if tile != Config.G_FLOOR and tile != Config.G_GRASS:
			continue
		var h := gx * 7919 + gy * 104729 + i * 37 + theme * 131
		if _prand(h) < 0.18:
			continue
		var kind := String(kinds[int(_prand(h + 3) * float(kinds.size())) % kinds.size()])
		out.append({
			"kind": kind, "theme": theme,
			"x": (float(cell.x) + 0.5) * Config.TILE + (_prand(h + 5) - 0.5) * 5.0,
			"y": (float(cell.y) + 0.86) * Config.TILE,
			"seed": h,
		})
	return out

func _draw_room_props() -> void:
	if _scene_v3_active:
		return
	if SpriteFactory.has_v2("prop_crate") and Floors.theme_for(GameState.floor) == 1:
		_draw_props_v2()
		return
	if SettingsStore.quality_level() <= 0:
		return
	var u := float(Config.SCALE)
	for pr in _prop_layout():
		var sp := _screen(float(pr["x"]), float(pr["y"]))
		var x := roundf(sp.x)
		var y := roundf(sp.y)
		# 投影
		draw_set_transform(Vector2(x, y + 1.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 13.0 * u * 0.55, Color(0.02, 0.015, 0.03, 0.36))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		match String(pr["kind"]):
			"crate":
				draw_rect(Rect2(x - 6 * u, y - 9 * u, 12 * u, 9 * u), Color(0.40, 0.28, 0.20))
				draw_rect(Rect2(x - 6 * u, y - 9 * u, 12 * u, 2 * u), Color(0.60, 0.44, 0.30))
				draw_rect(Rect2(x - 6 * u, y - 1 * u, 12 * u, 2 * u), Color(0.22, 0.15, 0.13))
				draw_rect(Rect2(x - 1 * u, y - 9 * u, 2 * u, 9 * u), Color(0.28, 0.19, 0.15))
				draw_rect(Rect2(x - 5 * u, y - 7 * u, 2 * u, 2 * u), Color(0.74, 0.62, 0.44))
			"bones":
				draw_line(Vector2(x - 6 * u, y - 2 * u), Vector2(x + 3 * u, y - 5 * u), Color(0.84, 0.80, 0.70), 2.0)
				draw_line(Vector2(x - 4 * u, y - 5 * u), Vector2(x + 5 * u, y - 2 * u), Color(0.72, 0.68, 0.60), 2.0)
				draw_circle(Vector2(x + 5 * u, y - 6 * u), 2.4 * u * 0.55, Color(0.88, 0.84, 0.74))
				draw_circle(Vector2(x + 4.5 * u, y - 6.4 * u), 1.0, Color(0.14, 0.11, 0.12))
			"mushroom":
				draw_rect(Rect2(x - 1.5, y - 7.0, 3.0, 7.0), Color(0.82, 0.78, 0.66))
				draw_set_transform(Vector2(x, y - 7.0), 0.0, Vector2(1.0, 0.55))
				draw_circle(Vector2.ZERO, 8.0, Color(0.70, 0.34, 0.28))
				draw_circle(Vector2(-2.5, -2.0), 1.8, Color(0.94, 0.82, 0.66))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				draw_rect(Rect2(x + 7.0, y - 4.0, 2.0, 4.0), Color(0.78, 0.72, 0.60))
				draw_circle(Vector2(x + 8.0, y - 5.0), 4.0, Color(0.58, 0.26, 0.24))
			"root":
				for k in range(3):
					var ox := float(k - 1) * 5.0
					draw_line(Vector2(x + ox, y - 10.0), Vector2(x + ox * 0.4, y + 1.0), Color(0.30, 0.22, 0.18), 2.2)
					draw_line(Vector2(x + ox * 0.4, y - 3.0), Vector2(x + ox * 0.4 + 5.0, y - 1.0), Color(0.24, 0.36, 0.24), 1.6)
			"crystal":
				var shimmer := 0.5 + 0.5 * sin(GameState.time * 2.4 + float(int(pr["seed"]) % 7))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 3 * u, y), Vector2(x - 4 * u, y - 9 * u), Vector2(x, y - 15 * u), Vector2(x + 4 * u, y - 8 * u), Vector2(x + 3 * u, y)]), Color(0.46, 0.74, 0.92))
				draw_colored_polygon(PackedVector2Array([Vector2(x, y - 15 * u), Vector2(x + 4 * u, y - 8 * u), Vector2(x + 3 * u, y), Vector2(x, y - 4 * u)]), Color(0.32, 0.56, 0.78))
				draw_line(Vector2(x - 1 * u, y - 13 * u), Vector2(x - 2 * u, y - 3 * u), Color(0.88, 0.97, 1.0, 0.7 + 0.3 * shimmer), 1.4)
				draw_line(Vector2(x + 5 * u, y), Vector2(x + 6 * u, y - 6 * u), Color(0.6, 0.84, 0.96), 2.4)
			"urn":
				draw_circle(Vector2(x, y - 6 * u), 5 * u * 0.8, Color(0.42, 0.46, 0.54))
				draw_rect(Rect2(x - 2 * u, y - 12 * u, 4 * u, 3 * u), Color(0.34, 0.38, 0.46))
				draw_rect(Rect2(x - 1.5 * u, y - 13 * u, 3 * u, 1.4 * u), Color(0.8, 0.9, 0.98))
				draw_arc(Vector2(x, y - 6 * u), 5 * u * 0.7, PI * 1.05, PI * 1.55, 8, Color(0.76, 0.88, 0.96, 0.6), 2.0)
			"snowpile":
				draw_set_transform(Vector2(x, y), 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 9.0, Color(0.80, 0.90, 0.97, 0.8))
				draw_circle(Vector2(-3.0, -2.0), 5.0, Color(0.94, 0.98, 1.0, 0.8))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"obsidian":
				draw_colored_polygon(PackedVector2Array([Vector2(x - 4 * u, y), Vector2(x - 5 * u, y - 8 * u), Vector2(x - 1 * u, y - 14 * u), Vector2(x + 3 * u, y - 9 * u), Vector2(x + 4 * u, y)]), Color(0.16, 0.13, 0.18))
				draw_line(Vector2(x - 1 * u, y - 12 * u), Vector2(x + 1 * u, y - 4 * u), Color(0.95, 0.42, 0.18, 0.85), 1.8)
				draw_line(Vector2(x - 2 * u, y - 8 * u), Vector2(x - 3 * u, y - 2 * u), Color(0.72, 0.30, 0.16, 0.7), 1.4)
			"brazier":
				draw_rect(Rect2(x - 6 * u, y - 5 * u, 12 * u, 3 * u), Color(0.20, 0.17, 0.18))
				draw_rect(Rect2(x - 4 * u, y - 2 * u, 8 * u, 3 * u), Color(0.30, 0.24, 0.22))
				var fl := 0.7 + 0.3 * sin(GameState.time * 8.0 + float(int(pr["seed"]) % 5))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 4 * u, y - 5 * u), Vector2(x + 4 * u, y - 5 * u), Vector2(x, y - (9.0 + 5.0 * fl) * u)]), Color(1.0, 0.48, 0.16, 0.9))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 2 * u, y - 5 * u), Vector2(x + 2 * u, y - 5 * u), Vector2(x, y - (7.0 + 3.0 * fl) * u)]), Color(1.0, 0.86, 0.42, 0.95))
			"charred":
				draw_line(Vector2(x - 5 * u, y - 2 * u), Vector2(x + 3 * u, y - 4 * u), Color(0.30, 0.24, 0.22), 2.0)
				draw_line(Vector2(x - 3 * u, y - 4 * u), Vector2(x + 4 * u, y - 1 * u), Color(0.22, 0.18, 0.18), 2.0)
				draw_circle(Vector2(x, y - 6 * u), 3.2, Color(0.34, 0.28, 0.26))
				draw_circle(Vector2(x - 1.4, y - 6 * u), 0.8, Color(1.0, 0.52, 0.2, 0.8))
			"lavarock":
				draw_circle(Vector2(x, y - 3 * u), 7.0, Color(0.18, 0.14, 0.16))
				draw_arc(Vector2(x, y - 3 * u), 5.0, 0.2, 2.4, 12, Color(1.0, 0.45, 0.18, 0.8), 2.0)
				draw_arc(Vector2(x, y - 3 * u), 5.0, 3.2, 5.6, 12, Color(1.0, 0.58, 0.24, 0.7), 1.6)

## 墙面装饰：章节藤蔓/冰棱/锁链 + 房型旗帜（画在墙带下沿）。
func _draw_wall_decor() -> void:
	if _scene_v3_active:
		return
	if SpriteFactory.has_v2("cobweb") and Floors.theme_for(GameState.floor) == 1:
		_draw_wall_decor_v2()
		return
	if SettingsStore.quality_level() <= 0:
		return
	var room: Dictionary = GameState.room
	if room.is_empty():
		return
	var theme := Floors.theme_for(GameState.floor)
	var rw := DungeonGenerator.room_w(room)
	var cols := DungeonGenerator.room_cols(room)
	var gx := int(room.get("gx", 0))
	var gy := int(room.get("gy", 0))
	var u := float(Config.SCALE)
	var midx := rw * 0.5
	var top_y := _screen(0.0, Config.TILE * 0.72).y
	var tm := GameState.time
	var positions: Array = [0.16, 0.34, 0.66, 0.84]
	for i in range(positions.size()):
		var wx := rw * float(positions[i])
		if absf(wx - midx) < Config.TILE * 1.6 and bool((room.get("doors", {}) as Dictionary).get("n", false)):
			continue
		var h := gx * 733 + gy * 977 + i * 53 + theme * 11
		if _prand(h) < 0.25:
			continue
		var sx := _screen(wx, 0.0).x
		if theme == 1:
			var len := (7.0 + _prand(h + 2) * 12.0) * u
			draw_line(Vector2(sx, top_y - 6.0), Vector2(sx + sin(tm * 1.2 + float(i)) * 2.0, top_y - 6.0 + len), Color(0.22, 0.34, 0.20), 2.4)
			for k in range(3):
				var yy := top_y - 2.0 + float(k) * len * 0.3
				draw_circle(Vector2(sx + (4.0 if k % 2 == 0 else -4.0), yy), 2.6 * u * 0.35, Color(0.30, 0.44, 0.24))
		elif theme == 2:
			var n := 2 + int(_prand(h + 2) * 3.0)
			for k in range(n):
				var ixx := sx + float(k - 1) * 5.0
				var len2 := (5.0 + _prand(h + 4 + k) * 9.0) * u
				draw_colored_polygon(PackedVector2Array([Vector2(ixx - 3.0, top_y - 6.0), Vector2(ixx + 3.0, top_y - 6.0), Vector2(ixx, top_y - 6.0 + len2)]), Color(0.76, 0.90, 0.98, 0.8))
				draw_line(Vector2(ixx - 1.0, top_y - 4.0), Vector2(ixx, top_y - 6.0 + len2 * 0.7), Color(1, 1, 1, 0.55), 1.2)
		else:
			var sway := sin(tm * 0.8 + float(i) * 1.3) * 1.5
			for k in range(3):
				draw_rect(Rect2(sx + sway * float(k) * 0.4 - 1.5, top_y - 6.0 + float(k) * 5.5 * u, 3.0, 5.5 * u), Color(0.26, 0.21, 0.22))
			draw_rect(Rect2(sx + sway - 3.0, top_y - 6.0 + 16.0 * u, 6.0, 5.0), Color(0.38, 0.30, 0.28))
			draw_circle(Vector2(sx + sway, top_y - 6.0 + 17.0 * u), 2.0, Color(1.0, 0.5, 0.2, 0.7 + 0.25 * sin(tm * 4.0 + float(i))))
	# 顶部墙带的房型挂旗/符印
	var typ := String(room.get("type", ""))
	if typ == "boss" or typ == "challenge" or typ == "deal" or typ == "vault" or typ == "treasure":
		var col2 := Color(0.75, 0.24, 0.28, 0.8)
		var col3 := Color(0.92, 0.74, 0.36, 0.85)
		if typ == "deal":
			col2 = Color(0.86, 0.9, 1.0, 0.8) if String(room.get("dealType", "devil")) == "angel" else Color(0.72, 0.22, 0.32, 0.85)
		elif typ == "vault" or typ == "treasure" or typ == "challenge":
			col2 = Color(0.82, 0.66, 0.28, 0.82); col3 = Color(1.0, 0.92, 0.62, 0.85)
		var br := _screen(rw * 0.5, 0.0)
		for sgn in [-1.0, 1.0]:
			var bx: float = br.x + float(sgn) * Config.TILE * 1.9 * Config.SCALE
			draw_rect(Rect2(bx - 10.0, top_y - 8.0, 20.0, 26.0), col2)
			draw_colored_polygon(PackedVector2Array([Vector2(bx - 10.0, top_y + 18.0), Vector2(bx + 10.0, top_y + 18.0), Vector2(bx, top_y + 27.0)]), col2)
			draw_rect(Rect2(bx - 10.0, top_y - 8.0, 20.0, 3.0), col3)
			draw_rect(Rect2(bx - 6.0, top_y - 6.0, 12.0, 1.5), Color(1, 1, 1, 0.18))

## 前景遮挡层：挂在顶部的藤蔓/冰棱/锁链压住角色与敌人上沿，制造纵深。
func _draw_foreground() -> void:
	if _scene_v3_active:
		_draw_foreground_v3()
		return
	if SpriteFactory.has_v2("fg_vine_0") and Floors.theme_for(GameState.floor) == 1:
		_draw_foreground_v2()
		return
	if SettingsStore.quality_level() <= 0:
		return
	var room: Dictionary = GameState.room
	if room.is_empty():
		return
	var theme := Floors.theme_for(GameState.floor)
	var cols := DungeonGenerator.room_cols(room)
	var gx := int(room.get("gx", 0))
	var gy := int(room.get("gy", 0))
	var u := float(Config.SCALE)
	var tm := GameState.time
	var base_y := _screen(0.0, Config.TILE * 1.02).y
	var slots := [0.24, 0.42, 0.58, 0.76]
	for i in range(slots.size()):
		var h := gx * 811 + gy * 613 + i * 47 + theme * 23
		if _prand(h) < 0.30:
			continue
		var sx := _screen(float(cols) * Config.TILE * float(slots[i]), 0.0).x
		var sway := sin(tm * 1.1 + float(i) * 1.4 + float(gx)) * 2.2
		if theme == 1:
			var len := (5.0 + _prand(h + 1) * 8.0) * u
			draw_line(Vector2(sx, base_y - 8.0), Vector2(sx + sway, base_y + len), Color(0.18, 0.28, 0.17, 0.92), 2.8)
			for k in range(3):
				var t := float(k + 1) / 4.0
				draw_circle(Vector2(sx + sway * t + (3.0 if k % 2 == 0 else -3.0), base_y - 8.0 + len * t), 2.4, Color(0.26, 0.40, 0.22, 0.92))
		elif theme == 2:
			for k in range(2):
				var lx := sx + float(k) * 7.0 - 3.0
				var len2 := (5.0 + _prand(h + 2 + k) * 7.0) * u
				draw_colored_polygon(PackedVector2Array([Vector2(lx - 3.0, base_y - 9.0), Vector2(lx + 3.0, base_y - 9.0), Vector2(lx + sway * 0.3, base_y + len2)]), Color(0.78, 0.91, 0.99, 0.9))
				draw_line(Vector2(lx - 0.8, base_y - 7.0), Vector2(lx + sway * 0.2, base_y + len2 * 0.7), Color(1, 1, 1, 0.7), 1.2)
		else:
			var len3 := (9.0 + _prand(h + 2) * 7.0) * u
			var xx := sx + sway
			for k in range(5):
				draw_rect(Rect2(xx - 1.6, base_y - 9.0 + float(k) * 3.6, 3.2, 2.4), Color(0.24, 0.20, 0.22, 0.94))
			draw_rect(Rect2(xx - 2.4, base_y - 9.0 + 18.0, 4.8, 5.0), Color(0.42, 0.32, 0.28, 0.95))
			draw_circle(Vector2(xx, base_y - 6.0 + 18.0), 1.8, Color(1.0, 0.52, 0.2, 0.7 + 0.25 * sin(tm * 5.0 + float(i))))

## 危险地形动态层（泥泡/冰闪/熔岩脉动），纯表现，低画质跳过。
func _draw_hazard_anim(t: int, rect: Rect2, c: int, r: int) -> void:
	if SettingsStore.quality_level() <= 0:
		return
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var tm := GameState.time
	var ql := SettingsStore.quality_level()
	if t == Config.G_MUD:
		if (c * 3 + r * 5) % 3 == 0:
			var ph := fposmod(tm * 0.55 + float((c * 17 + r * 31) % 10) * 0.12, 1.6)
			if ph < 0.9:
				var rr := 2.0 + ph * 5.0
				var a := (1.0 - ph / 0.9) * 0.55
				draw_arc(Vector2(x + w * 0.5, y + h * 0.55), rr, 0.0, TAU, 12,
					Color(0.85, 0.72, 0.48, a), 1.5)
				draw_circle(Vector2(x + w * 0.5, y + h * 0.55), 1.6, Color(1.0, 0.92, 0.7, a * 0.8))
	elif t == Config.G_ICE:
		var shimmer := 0.5 + 0.5 * sin(tm * 2.2 + float(c) * 0.8 + float(r) * 1.3)
		draw_line(Vector2(x + w * 0.18, y + h * 0.32), Vector2(x + w * 0.56, y + h * 0.18),
			Color(1.0, 1.0, 1.0, 0.08 + 0.20 * shimmer), 1.5)
		if ql >= 2 and (c + r) % 2 == 0:
			var tw := 0.5 + 0.5 * sin(tm * 3.7 + float(c * 3 + r))
			var sp := Vector2(x + w * (0.25 + 0.5 * float((c * 7 + r * 3) % 5) / 4.0),
				y + h * (0.25 + 0.5 * float((c + r * 5) % 4) / 3.0))
			_draw_sparkle(sp, 4.5 + 2.0 * tw, Color(0.9, 0.98, 1.0, 0.55 * tw))
	elif t == Config.G_LAVA:
		var pulse := 0.5 + 0.5 * sin(tm * 2.6 + float(c) * 0.9 + float(r) * 1.1)
		draw_rect(Rect2(x + w * 0.16, y + h * 0.16, w * 0.68, h * 0.68),
			Color(1.0, 0.48, 0.16, 0.06 + 0.10 * pulse))
		for bi in range(2 if ql >= 2 else 1):
			var ph2 := fposmod(tm * (0.55 + 0.2 * float(bi)) + float((c * 5 + r * 7 + bi * 3) % 9) * 0.17, 1.3)
			if ph2 < 0.8:
				var bx := x + w * (0.3 + 0.4 * float((c + bi * 2 + r) % 3) / 2.0)
				var by := y + h * 0.75 - ph2 * h * 0.55
				var ba := (1.0 - ph2 / 0.8) * 0.85
				draw_circle(Vector2(bx, by), 1.5 + ph2 * 2.6, Color(1.0, 0.62, 0.22, ba))
				draw_circle(Vector2(bx - 0.8, by - 0.8), 1.0, Color(1.0, 0.9, 0.55, ba * 0.8))

func _draw_sparkle(sp: Vector2, size: float, col: Color) -> void:
	draw_rect(Rect2(sp.x - size * 0.5, sp.y - 1.0, size, 2.0), col)
	draw_rect(Rect2(sp.x - 1.0, sp.y - size * 0.5, 2.0, size), col)

## 章节环境粒子：泥沼浮尘 / 霜铃飘雪 / 熔核余烬（屏幕空间、纯时间函数，低画质关闭/减半）。
func _draw_ambient() -> void:
	var ql := SettingsStore.quality_level()
	if ql <= 0 or GameState.state != GameState.ST_PLAY:
		return
	var theme := Floors.theme_for(GameState.floor)
	var base_n := 20 if theme == 1 else (34 if theme == 2 else 28)
	var n := base_n if ql >= 2 else int(base_n * 0.5)
	var top := float(Config.HUD_H)
	var h := float(Config.CANVAS_H) - top - 6.0
	var tm := GameState.time
	for i in range(n):
		var seed := float(i) * 91.71
		var dir := -1.0 if theme == 2 else 1.0
		var spd := (7.0 + float(i % 5) * 2.4) if theme != 3 else (14.0 + float(i % 4) * 4.0)
		var x := fposmod(seed * 1.37 + tm * spd * dir + sin(tm * 0.7 + seed) * 8.0, float(Config.CANVAS_W) + 8.0) - 4.0
		var y := top + fposmod(seed * 0.79 + tm * spd * (1.0 if theme != 3 else -1.1), h)
		var tw := 0.5 + 0.5 * sin(tm * 1.9 + seed * 0.13)
		if theme == 1:
			draw_rect(Rect2(roundf(x), roundf(y), 2.0, 2.0),
				Color(1.0, 0.86, 0.56, (0.08 + 0.16 * tw) * (1.0 if ql >= 2 else 0.7)))
		elif theme == 2:
			var a2 := 0.28 + 0.34 * tw
			draw_rect(Rect2(roundf(x), roundf(y), 2.5, 2.5), Color(0.86, 0.95, 1.0, a2))
			if i % 4 == 0:
				draw_rect(Rect2(roundf(x + 3.0), roundf(y - 2.0), 1.5, 1.5), Color(1.0, 1.0, 1.0, a2 * 0.7))
		else:
			var a3 := 0.25 + 0.5 * tw
			draw_rect(Rect2(roundf(x), roundf(y), 2.2, 2.2), Color(1.0, 0.55 + 0.2 * tw, 0.18, a3))
			if ql >= 2 and i % 3 == 0:
				draw_rect(Rect2(roundf(x - 2.0), roundf(y + 2.0), 1.5, 1.5), Color(1.0, 0.82, 0.4, a3 * 0.55))

## 冰面 / 熔岩的程序化地块覆盖（无外部贴图，纯 draw 调用；位置由格子决定，纯表现）。
func _draw_special_tile(t: int, rect: Rect2, c: int, r: int) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	if t == Config.G_ICE:
		draw_rect(rect, Color(0.62, 0.82, 0.98, 0.30))
		draw_rect(Rect2(x + w * 0.08, y + h * 0.08, w * 0.84, h * 0.84), Color(0.82, 0.94, 1.0, 0.22))
		var flip := (c + r) % 2
		if flip == 0:
			draw_line(Vector2(x + w * 0.16, y + h * 0.62), Vector2(x + w * 0.48, y + h * 0.28), Color(1, 1, 1, 0.55), 2.0)
			draw_line(Vector2(x + w * 0.48, y + h * 0.28), Vector2(x + w * 0.74, y + h * 0.42), Color(0.8, 0.93, 1.0, 0.45), 2.0)
			draw_line(Vector2(x + w * 0.48, y + h * 0.28), Vector2(x + w * 0.52, y + h * 0.66), Color(0.8, 0.93, 1.0, 0.35), 1.5)
		else:
			draw_line(Vector2(x + w * 0.24, y + h * 0.34), Vector2(x + w * 0.54, y + h * 0.64), Color(1, 1, 1, 0.50), 2.0)
			draw_line(Vector2(x + w * 0.54, y + h * 0.64), Vector2(x + w * 0.82, y + h * 0.52), Color(0.8, 0.93, 1.0, 0.42), 2.0)
			draw_line(Vector2(x + w * 0.54, y + h * 0.64), Vector2(x + w * 0.42, y + h * 0.86), Color(0.8, 0.93, 1.0, 0.32), 1.5)
	elif t == Config.G_LAVA:
		draw_rect(rect, Color(0.72, 0.20, 0.10, 0.34))
		draw_rect(Rect2(x + w * 0.12, y + h * 0.12, w * 0.76, h * 0.76), Color(0.96, 0.42, 0.12, 0.42))
		var ox := w * (0.28 + 0.2 * float((c * 3 + r * 5) % 3))
		var oy := h * 0.5
		draw_rect(Rect2(x + w * 0.24, oy - h * 0.06, w * 0.5, h * 0.12), Color(1.0, 0.72, 0.24, 0.62))
		draw_rect(Rect2(ox, y + h * 0.22, w * 0.10, h * 0.56), Color(1.0, 0.86, 0.42, 0.55))
		draw_rect(Rect2(x + w * 0.30, y + h * 0.26, w * 0.16, h * 0.1), Color(1.0, 0.9, 0.55, 0.42))

## 门框在局部坐标里统一朝北绘制，再按门所在的边旋转；门本地 -Y 是房间外侧。
## 门始终以正面竖向展示（与参考图一致），不随所在墙边旋转。
const DOOR_ANGLES := {"n": 0.0, "s": 0.0, "e": 0.0, "w": 0.0}

func _draw_doors() -> void:
	var room: Dictionary = GameState.room
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	for dname in DungeonGenerator.DIRS.keys():
		if not bool(room["doors"].get(dname, false)):
			continue
		var cell: Vector2i = DungeonGenerator.door_cell(room, dname)
		if cell.x >= cols or cell.y >= rows:
			continue
		if int(room["grid"][cell.x][cell.y]) != Config.G_DOOR_OPEN:
			continue
		var wx := float(cell.x) * Config.TILE + Config.TILE * 0.5
		var wy := float(cell.y) * Config.TILE + Config.TILE * 0.5
		var center := _screen(wx, wy)
		var p: Dictionary = GameState.player
		var near := false
		if not p.is_empty():
			near = Vector2(float(p["x"]) - wx, float(p["y"]) - wy).length() < 140.0
		draw_set_transform(center, float(DOOR_ANGLES.get(dname, 0.0)), Vector2.ONE)
		_draw_one_door(room, near, dname)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_one_door(room: Dictionary, near: bool, dir: String) -> void:
	var locked := bool(room.get("locked", false))
	var unlock_t := maxf(0.0, float(room.get("unlockT", 0.0)))
	var half := float(Config.TILE * Config.SCALE) * 0.5
	var pulse := 0.5 + 0.5 * sin(GameState.time * (5.2 if locked else 2.6))
	var deny := clampf(GameState.doorDenyT / 0.45, 0.0, 1.0)
	if _scene_v3_active:
		var ptex := _scene_tex("door_%s_%s" % [dir, "locked" if locked else "open"], Floors.theme_for(GameState.floor))
		if ptex != null:
			_draw_one_door_v3(ptex, near, locked, unlock_t, deny, pulse)
			return
	var v2key := "doorway_%s_%s" % [dir, "locked" if locked else "open"]
	if SpriteFactory.has_v2(v2key):
		_draw_one_door_v2(v2key, dir, near, locked, unlock_t, deny, pulse)
		return
	var dw := half * 2.0
	var dh := half * 2.0
	var top := 0.0
	var bottom := 0.0
	var pseudo := Config.QUALITY_ENABLED and Config.QUALITY_PSEUDO_3D
	var sc := float(Config.SCALE)
	var open_rect := Rect2(Vector2(-half, -half), Vector2(half * 2.0, half * 2.0))
	if pseudo:
		var rec := _door_recess(dir, locked, Floors.theme_for(GameState.floor))
		if rec != null:
			var off := Vector2.ZERO
			if dir == "n":
				off = Vector2(-18.0, -8.0) * sc
			elif dir == "s":
				off = Vector2(-18.0, -18.0) * sc
			elif dir == "w":
				off = Vector2(-8.0, -18.0) * sc
			else:
				off = Vector2(-18.0, -18.0) * sc
			var rdiv := float(Config.RENDER_DENSITY)
			draw_texture_rect(rec, Rect2(off,
				Vector2(float(rec.get_width()) / rdiv, float(rec.get_height()) / rdiv) * sc), false)
		if dir == "n" or dir == "s":
			open_rect = Rect2(Vector2(-13.0, -8.0) * sc, Vector2(26.0, 16.0) * sc)
		else:
			open_rect = Rect2(Vector2(-8.0, -13.0) * sc, Vector2(16.0, 26.0) * sc)
	else:
		var tex := SpriteFactory.tex("doorClosed" if locked else "doorOpen")
		if tex != null:
			var dkey := "doorClosed" if locked else "doorOpen"
			var dlsz := SpriteFactory.size_of(dkey)
			dw = dlsz.x * float(Config.SCALE)
			dh = dlsz.y * float(Config.SCALE)
		bottom = half - 2.0
		top = bottom - dh
		open_rect = Rect2(Vector2(-dw * 0.5, top), Vector2(dw, dh))
	var left := -dw * 0.5
	var right := dw * 0.5
	if near and _glow != null:
		var gc: Color = Color(1.0, 0.24, 0.28, 0.16 + 0.10 * pulse) if locked \
			else Color(0.45, 0.62, 0.78, 0.08 + 0.05 * pulse)
		draw_texture_rect(_glow, Rect2(open_rect.position - Vector2(10.0, 10.0),
			open_rect.size + Vector2(20.0, 20.0)), false, gc)
	if not pseudo:
		var base := _door_base("doorClosed" if locked else "doorOpen")
		if base != null:
			var bdiv := float(Config.RENDER_DENSITY)
			draw_texture_rect(base, Rect2(left - DOOR_PAD_X, top - DOOR_PAD_TOP,
				float(base.get_width()) / bdiv, float(base.get_height()) / bdiv), false)
	var oc := open_rect.get_center()
	if locked:
		_draw_lock_glyph(oc.x, oc.y + 2.0, Color(1.0, 0.62, 0.62))
	elif unlock_t > 0.0:
		var k := clampf(unlock_t / maxf(0.001, Config.DOOR_UNLOCK_T), 0.0, 1.0)
		_draw_lock_glyph(oc.x - k * 8.0, oc.y - (1.0 - k) * 26.0,
			Color(1.0, 0.78, 0.42, k))
		if near:
			for i in range(6):
				var a := TAU * float(i) / 6.0 + GameState.time * 3.0
				var rr := 12.0 + (1.0 - k) * 20.0
				draw_rect(Rect2(oc.x + cos(a) * rr - 2.0, oc.y + sin(a) * rr - 2.0, 4, 4),
					Color(1.0, 0.86, 0.42, k * 0.9))
	if deny > 0.0:
		draw_rect(Rect2(open_rect.position - Vector2(3.0, 3.0),
			open_rect.size + Vector2(6.0, 6.0)),
			Color(1.0, 0.18, 0.22, 0.30 * deny))

func _draw_lock_glyph(x: float, y: float, col: Color) -> void:
	draw_arc(Vector2(x, y - 3.0), 4.0, PI, TAU, 10, col, 2.0)
	draw_rect(Rect2(x - 6.0, y - 2.0, 12.0, 9.0), col)
	draw_rect(Rect2(x - 1.0, y + 1.0, 2.0, 3.0), Color(0.10, 0.08, 0.12, col.a))

## 墙脚前景遮挡：实体之后画一圈 4px 暗唇边，靠近墙的敌人被墙脚压住（跳过门洞）。
func _draw_wall_lip(room: Dictionary) -> void:
	if _scene_v3_active:
		return
	if not (Config.QUALITY_ENABLED and Config.QUALITY_PSEUDO_3D):
		return
	if SpriteFactory.has_v2("corner_tl") and Floors.theme_for(GameState.floor) == 1:
		return
	var cols := DungeonGenerator.room_cols(room)
	var rows := DungeonGenerator.room_rows(room)
	var origin := _screen(0.0, 0.0)
	var px := float(Config.TILE * Config.SCALE)
	var rw := float(cols) * px
	var rh := float(rows) * px
	var lip := 4.0
	var ow := float(Config.DOOR_RECESS_W) * float(Config.SCALE)
	var dark := Color(0.10, 0.08, 0.10, 1.0)
	var nx := float((cols - 1) / 2) * px + (px - ow) * 0.5
	var ny := float((rows - 1) / 2) * px + (px - ow) * 0.5
	var inner_w := rw - px * 2.0
	var inner_h := rh - px * 2.0
	if bool(room["doors"].get("n", false)):
		draw_rect(Rect2(origin.x + px, origin.y + px - lip, nx - px, lip), dark)
		draw_rect(Rect2(origin.x + nx + ow, origin.y + px - lip,
			rw - px - nx - ow, lip), dark)
	else:
		draw_rect(Rect2(origin.x + px, origin.y + px - lip, inner_w, lip), dark)
	if bool(room["doors"].get("s", false)):
		draw_rect(Rect2(origin.x + px, origin.y + rh - px, nx - px, lip), dark)
		draw_rect(Rect2(origin.x + nx + ow, origin.y + rh - px,
			rw - px - nx - ow, lip), dark)
	else:
		draw_rect(Rect2(origin.x + px, origin.y + rh - px, inner_w, lip), dark)
	if bool(room["doors"].get("w", false)):
		draw_rect(Rect2(origin.x + px - lip, origin.y + px, lip, ny - px), dark)
		draw_rect(Rect2(origin.x + px - lip, origin.y + ny + ow, lip,
			rh - px - ny - ow), dark)
	else:
		draw_rect(Rect2(origin.x + px - lip, origin.y + px, lip, inner_h), dark)
	if bool(room["doors"].get("e", false)):
		draw_rect(Rect2(origin.x + rw - px, origin.y + px, lip, ny - px), dark)
		draw_rect(Rect2(origin.x + rw - px, origin.y + ny + ow, lip,
			rh - px - ny - ow), dark)
	else:
		draw_rect(Rect2(origin.x + rw - px, origin.y + px, lip, inner_h), dark)

func _draw_door_hints() -> void:
	var room: Dictionary = GameState.room
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var best_d := Config.DOOR_HINT_DIST
	var best := Vector2.ZERO
	var found := false
	for dname in DungeonGenerator.DIRS.keys():
		if not bool(room["doors"].get(dname, false)):
			continue
		var cell: Vector2i = DungeonGenerator.door_cell(room, dname)
		var wx := float(cell.x) * Config.TILE + Config.TILE * 0.5
		var wy := float(cell.y) * Config.TILE + Config.TILE * 0.5
		var d := Vector2(float(p["x"]) - wx, float(p["y"]) - wy).length()
		if d < best_d:
			best_d = d
			best = Vector2(wx, wy)
			found = true
	if not found:
		return
	if not bool(room.get("locked", false)):
		return
	var s := _screen(best.x, best.y)
	BitmapFont.draw_outline(self, "锁", s.x, s.y - 34.0, 1.15,
		Color(1.0, 0.58, 0.62), true)

func _item_tex(item: Dictionary) -> Texture2D:
	var id := String(item.get("id", ""))
	var tex := SpriteFactory.item_icon(id)
	if tex != null:
		return tex
	match id:
		"cons_heart":
			return SpriteFactory.tex("heartItem")
		"cons_soul":
			return SpriteFactory.tex("heartFull")
		"cons_key":
			return SpriteFactory.tex("key")
		"cons_bomb":
			return SpriteFactory.tex("bombPickup")
	return SpriteFactory.tex("coin")

func _item_tint(item: Dictionary) -> Color:
	if String(item.get("id", "")) == "cons_soul":
		return Color(0.62, 0.82, 1.0)
	return Color.WHITE

func _draw_pedestals() -> void:
	for pe in GameState.room.get("pedestals", []):
		_blit(SpriteFactory.tex("pedestal"), pe["x"] - Config.TILE * 0.5, pe["y"],
			Config.TILE * Config.SCALE, 12 * Config.SCALE, Color.WHITE, false)
		var item: Dictionary = pe["item"]
		var icon := _item_tex(item)
		var bob := sin(GameState.time * 4.0) * 3.0
		_blit(icon, pe["x"], pe["y"] - 8.0 + bob, 14 * Config.SCALE, 14 * Config.SCALE,
			_item_tint(item))
		BitmapFont.draw_outline(self, String(item["cn"]),
			_screen(pe["x"], pe["y"] + Config.TILE * 0.55).x,
			_screen(pe["x"], pe["y"] + Config.TILE * 0.55).y,
			1.2, Color(1, 0.91, 0.55), true)

func _draw_dropped_items() -> void:
	for di in GameState.room.get("droppedItems", []):
		_blit(SpriteFactory.tex("pedestal"), di["x"] - Config.TILE * 0.5, di["y"],
			Config.TILE * Config.SCALE, 12 * Config.SCALE, Color.WHITE, false)
		var icon := _item_tex(di["def"])
		_blit(icon, di["x"], di["y"] - 8.0, 14 * Config.SCALE, 14 * Config.SCALE,
			_item_tint(di["def"]))

func _draw_shop_items() -> void:
	for it in GameState.room.get("shopItems", []):
		if bool(it.get("bought", false)):
			continue
		_blit(SpriteFactory.tex("pedestal"), it["x"] - Config.TILE * 0.5, it["y"],
			Config.TILE * Config.SCALE, 12 * Config.SCALE, Color.WHITE, false)
		var icon := _item_tex(it["item"])
		_blit(icon, it["x"], it["y"] - 8.0, 14 * Config.SCALE, 14 * Config.SCALE,
			_item_tint(it["item"]))
		var s := _screen(it["x"], it["y"] + 22.0)
		BitmapFont.draw_outline(self, "%d 金币" % int(it["price"]), s.x, s.y, 1.2,
			Color(1, 0.84, 0.42), true)
		var p: Dictionary = GameState.player
		if not p.is_empty() and Rng.dist(p["x"], p["y"], it["x"], it["y"]) < Config.SHOP_INTERACT_DIST:
			var es := _screen(it["x"], it["y"] + 34.0)
			BitmapFont.draw_outline(self, "E 购买", es.x, es.y, 1.1,
				Color(0.62, 1.0, 0.62), true)

func _draw_deal_offers() -> void:
	for offer in GameState.room.get("dealOffers", []):
		if bool(offer.get("bought", false)):
			continue
		_blit(SpriteFactory.tex("pedestal"), offer["x"] - Config.TILE * 0.5, offer["y"],
			Config.TILE * Config.SCALE, 12 * Config.SCALE, Color.WHITE, false)
		var icon := _item_tex(offer["item"])
		var bob := sin(GameState.time * 4.0 + float(offer["x"])) * 2.0
		_blit(icon, offer["x"], offer["y"] - 8.0 + bob, 14 * Config.SCALE, 14 * Config.SCALE,
			_item_tint(offer["item"]))
		var s := _screen(offer["x"], offer["y"] + 22.0)
		BitmapFont.draw_outline(self, "%d 颗红心容器" % int(offer.get("containers", 1)),
			s.x, s.y, 1.15, Color(1.0, 0.56, 0.66), true)
		var p: Dictionary = GameState.player
		if not p.is_empty() and Rng.dist(p["x"], p["y"], offer["x"], offer["y"]) < Config.SHOP_INTERACT_DIST:
			var es := _screen(offer["x"], offer["y"] + 34.0)
			BitmapFont.draw_outline(self, "E 交易（至少留 1 颗红心）", es.x, es.y, 1.05,
				Color(1.0, 0.72, 0.82), true)

func _draw_hearts() -> void:
	for d in GameState.draws:
		var bob := sin(GameState.time * 4.0 + float(d.get("t", 0.0)) * 10.0) * 3.0
		var tint := Color(0.62, 0.82, 1.0) if String(d.get("kind", "red")) == "soul" else Color.WHITE
		_blit(SpriteFactory.tex("heartItem"), d["x"], d["y"] - 6.0 + bob,
			12 * Config.SCALE, 11 * Config.SCALE, tint)

func _draw_exit() -> void:
	var room: Dictionary = GameState.room
	if not bool(room.get("exit", false)):
		return
	var a := 0.7 + 0.3 * sin(GameState.time * 6.0)
	_blit(SpriteFactory.tex("exit"), room["exitX"] - Config.TILE * 0.5, room["exitY"],
		Config.TILE * Config.SCALE, 14 * Config.SCALE, Color(1, 1, 1, a), false)

func _draw_decals() -> void:
	# 泪弹撞墙留下的湿痕：先于角色/特效绘制，贴在场景层。
	for pt in GameState.parts:
		if String(pt.get("kind", "")) != "decal":
			continue
		var a := clampf(float(pt["life"]) / maxf(0.001, float(pt["max"])), 0.0, 1.0)
		var s := _screen(pt["x"], pt["y"])
		var size := float(pt["size"]) * Config.SCALE
		var seed := float(pt.get("seed", 0.5))
		var c: Color = pt["color"]
		c.a = a * 0.30
		draw_circle(s, size, c)
		draw_circle(s + Vector2((seed - 0.5) * size * 1.5, (seed - 0.2) * size),
			size * 0.55, c)
		draw_circle(s + Vector2((0.3 - seed) * size * 1.3, (0.7 - seed) * size),
			size * 0.38, c)

func _hero_accent() -> Color:
	var p: Dictionary = GameState.player
	return Config.HERO_ACCENTS.get(String(p.get("id", "duoduo")), Color(1.0, 0.66, 0.74))

func _draw_tears() -> void:
	var tint := _hero_accent()
	for t in GameState.tears:
		var s := _screen(t["x"], t["y"])
		var size := float(t["r"]) * 2.0 * Config.TEAR_SCALE
		var vel := Vector2(float(t["vx"]), float(t["vy"]))
		if vel.length() > 1.0:
			var dir := vel.normalized()
			var tail := s - dir * size * 1.6
			draw_line(tail, s, Color(tint.r, tint.g, tint.b, 0.26), 3.0)
			draw_line(tail + dir * size * 0.6, s, Color(1.0, 0.96, 1.0, 0.36), 1.5)
		if _glow != null:
			draw_texture_rect(_glow, Rect2(s.x - size * 0.8, s.y - size * 0.8,
				size * 1.6, size * 1.6), false, Color(tint.r, tint.g, tint.b, 0.28))
		_blit(SpriteFactory.tex("tear"), t["x"], t["y"], size, size, Color.WHITE, false, true)

func _draw_bullets() -> void:
	for b in GameState.bullets:
		var size := 8.0 * Config.TEAR_SCALE
		var key := "bulletPink"
		if int(b["kind"]) == 2:
			key = "tear"
		elif int(b["kind"]) == 1:
			key = "bullet"
		_blit(SpriteFactory.tex(key), b["x"], b["y"], size, size, Color.WHITE, false, true)

func _draw_boss_telegraph() -> void:
	for e in GameState.enemies:
		if bool(e["dead"]) or not bool(e.get("telegraph", false)):
			continue
		var s := _screen(e["x"], e["y"])
		var kind := String(e.get("telegraphKind", ""))
		var stt := maxf(0.0, float(e.get("stateT", 0.0)))
		var a := clampf(1.0 - stt / 0.6, 0.28, 0.75)
		var pulse := 0.5 + 0.5 * sin(GameState.time * 16.0)
		var col := Color(1.0, 0.36, 0.30, a + 0.15 * pulse)
		match kind:
			"line":
				var aim := float(e.get("telegraphAim", 0.0))
				var dir := Vector2(cos(aim), sin(aim))
				var perp := Vector2(-dir.y, dir.x)
				var tip := s + dir * 150.0
				# 深色外描边 + 亮芯 + 行进箭头
				draw_line(s, tip, Color(0.16, 0.03, 0.04, 0.55), 11.0)
				draw_line(s, tip, Color(1.0, 0.36, 0.30, col.a * 0.55), 8.0)
				draw_line(s, tip, Color(1.0, 0.72, 0.52, col.a), 3.0)
				for k in range(3):
					var f := fposmod(GameState.time * 1.6 + float(k) / 3.0, 1.0)
					var c := s + dir * (18.0 + f * 118.0)
					draw_colored_polygon(PackedVector2Array([
						c + dir * 7.0, c - dir * 5.0 + perp * 7.0, c - dir * 5.0 - perp * 7.0,
					]), Color(1.0, 0.86, 0.66, (1.0 - f) * col.a))
				draw_circle(tip, 12.0, Color(0.16, 0.03, 0.04, 0.55))
				draw_circle(tip, 8.0, Color(1.0, 0.42, 0.32, 0.55 + 0.35 * pulse))
				draw_circle(tip, 3.5, Color(1.0, 0.94, 0.80, 0.9))
			"circle", "slam", "summon":
				var rad := 96.0 if kind == "slam" else 84.0
				draw_circle(s, rad, Color(1.0, 0.30, 0.24, 0.07 + 0.05 * pulse))
				var inner := rad * (0.88 + 0.04 * pulse)
				draw_arc(s, inner, 0.0, TAU, 32, Color(1.0, 0.42, 0.32, col.a * 0.45), 2.0)
				draw_arc(s, rad, 0.0, TAU, 32, Color(0.16, 0.03, 0.04, 0.55), 8.0)
				draw_arc(s, rad, 0.0, TAU, 32, col, 4.0)
				for k in range(8):
					var aa := TAU * float(k) / 8.0 + GameState.time * 0.5
					var p0 := s + Vector2(cos(aa), sin(aa)) * (rad - 9.0)
					var p1 := s + Vector2(cos(aa), sin(aa)) * (rad + 9.0)
					draw_line(p0, p1, Color(1.0, 0.62, 0.42, col.a), 2.0)
				draw_circle(s, rad * 0.25, Color(1.0, 0.36, 0.30, (0.30 + 0.14 * pulse) * (0.5 + a)))

func _draw_boss_core() -> void:
	for e in GameState.enemies:
		if bool(e["dead"]) or float(e.get("coreMaxHp", 0.0)) <= 0.0:
			continue
		var s := _screen(e["x"], float(e["y"]) - 18.0)
		if bool(e.get("coreActive", false)):
			var frac := clampf(float(e["coreHp"]) / float(e["coreMaxHp"]), 0.0, 1.0)
			if _glow != null:
				draw_texture_rect(_glow, Rect2(s.x - 18.0, s.y - 18.0, 36.0, 36.0),
					false, Color(0.42, 0.82, 1.0, 0.35))
			draw_circle(s, 11.0, Color(0.08, 0.12, 0.20, 0.92))
			draw_arc(s, 11.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 20,
				Color(0.44, 0.84, 1.0), 3.0)
		elif float(e.get("weakT", 0.0)) > 0.0:
			BitmapFont.draw_outline(self, "虚弱!", s.x, s.y - 14.0, 1.3,
				Color(1.0, 0.78, 0.35), true)

## 敌人 6 帧映射：0..3 四帧行走循环，4 攻击/蓄力，5 受击/死亡。
func _enemy_frame(e: Dictionary, dead_f: float, flash: float) -> int:
	var v2name := String(e["name"])
	if SpriteFactory.has_v2(v2name + "_0"):
		# art_v2：12 帧（0-3 待机 / 4-7 移动 / 8-9 蓄力 / 10 特殊 / 11 受击消亡）
		if dead_f > 0.0 or flash > 0.35:
			return 11
		var v2state := String(e.get("state", "idle"))
		if v2state == "charge" or v2state == "wind" or v2state == "leap" \
				or v2state == "lunge" or v2state == "burst" or v2state == "windup" or v2state == "summon" \
				or v2state == "bubbles" or v2state == "spawn" or v2state == "feathers" \
				or v2state == "gale" or v2state == "dive" or v2state == "nova":
			return 8 + int(floor(float(e.get("t", 0.0)) * 7.0)) % 2
		var v2moving := Vector2(float(e.get("dirX", 0.0)), float(e.get("dirY", 0.0))).length() > 0.15
		if v2moving:
			return 4 + int(floor(float(e["t"]) * 9.0 + float(int(e.get("id", 1))) * 0.37)) % 4
		return int(floor(float(e.get("t", 0.0)) * 2.6 + float(int(e.get("id", 1))) * 0.21)) % 4
	if dead_f > 0.0 or flash > 0.35:
		return 5
	var name := String(e["name"])
	var state := String(e.get("state", "idle"))
	var boss := Enemies.is_boss(name)
	if state == "charge" or state == "wind" or state == "leap" \
			or state == "lunge" or state == "burst" or state == "windup" or state == "summon" \
			or state == "bubbles" or state == "spawn" or state == "feathers" \
			or state == "gale" or state == "dive" or state == "nova":
		return 4
	if boss and name == "boss2":
		var cd := float(e.get("cd", 0.0))
		if cd > 0.0 and cd <= 0.45:
			return 4
	var moving := Vector2(float(e.get("dirX", 0.0)), float(e.get("dirY", 0.0))).length() > 0.15
	if moving:
		return int(floor(float(e["t"]) * 8.0 + float(int(e.get("id", 1))) * 0.37)) % 4
	if boss and name == "boss2" and bool(e.get("phase2", false)):
		return 2 if int(floor(float(e.get("t", 0.0)) * 2.0)) % 2 == 0 else 0
	return 0

## 玩家 6 帧映射：0..3 行走，4 射击攻击，5 受击/倒地（纯表现，不写规则状态）。
func _player_frame(p: Dictionary, moving: bool, hurt: float, die_f: float, recoil: float) -> int:
	var v2key := Characters.hero_key(String(p["id"]))
	if SpriteFactory.has_v2(v2key + "_0"):
		# art_v2：24 帧（0-3 待机含眨眼 / 4-11 行走 8 / 12-14 射击后坐 / 15 受击 / 16-19 倒地 / 20-23 施放）
		if die_f > 0.0:
			return 16 + clampi(int(floor(die_f * 4.0)), 0, 3)
		if hurt > 0.35:
			return 15
		if recoil > 0.06:
			if recoil > 0.42:
				return 12
			return 13 if recoil > 0.22 else 14
		var cast_age := GameState.time - _rage_cast_at
		if cast_age >= 0.0 and cast_age < 0.5:
			return 20 + clampi(int(floor(cast_age * 8.0)), 0, 3)
		if moving and float(p["anim"]) > 0.0:
			return 4 + int(floor(float(p["anim"]))) % 8
		return int(floor(GameState.time * 3.0)) % 4
	if die_f > 0.0:
		return 10 if die_f < 0.5 else 11
	if hurt > 0.35:
		return 5
	if recoil > 0.55:
		return 4
	if recoil > 0.06:
		return 8
	if moving and float(p["anim"]) > 0.0:
		return int(floor(float(p["anim"]))) % 4
	return 6 + int(floor(GameState.time * 2.4)) % 2

func _draw_elite_crown(cx: float, cy: float, col: Color, seed: float) -> void:
	var bob := sin(GameState.time * 3.2 + seed) * 1.2
	var y := cy + bob
	var pts := PackedVector2Array([
		Vector2(cx - 9.0, y + 5.0), Vector2(cx - 10.0, y - 3.0), Vector2(cx - 5.0, y + 1.0),
		Vector2(cx, y - 5.0), Vector2(cx + 5.0, y + 1.0), Vector2(cx + 10.0, y - 3.0),
		Vector2(cx + 9.0, y + 5.0),
	])
	draw_colored_polygon(pts, Color(0.12, 0.08, 0.10, 0.85))
	var inner := PackedVector2Array([
		Vector2(cx - 7.5, y + 4.5), Vector2(cx - 8.2, y - 1.2), Vector2(cx - 4.0, y + 1.8),
		Vector2(cx, y - 3.6), Vector2(cx + 4.0, y + 1.8), Vector2(cx + 8.2, y - 1.2),
		Vector2(cx + 7.5, y + 4.5),
	])
	draw_colored_polygon(inner, col)
	draw_circle(Vector2(cx, y + 1.0), 1.8, Color(1.0, 0.94, 0.68, 0.95))
	draw_circle(Vector2(cx - 6.0, y + 2.4), 1.2, Color(1.0, 0.88, 0.6, 0.85))
	draw_circle(Vector2(cx + 6.0, y + 2.4), 1.2, Color(1.0, 0.88, 0.6, 0.85))

func _draw_enemies() -> void:
	if not Config.QUALITY_ACTOR_ANIM:
		_draw_enemies_plain()
		return
	for e in GameState.enemies:
		var dead_f := 0.0
		if bool(e["dead"]):
			var dead_age := GameState.time - float(e.get("deadAt", -99.0))
			if dead_age < 0.0 or dead_age > 0.24:
				continue
			dead_f = clampf(dead_age / 0.24, 0.0, 1.0)
		var name := String(e["name"])
		var boss := Enemies.is_boss(name)
		var flash := clampf(float(e["flash"]) / 0.09, 0.0, 1.0)
		var frame := _enemy_frame(e, dead_f, flash)
		var scale := Config.BOSS_SCALE if boss else Config.ENEMY_SCALE
		if bool(e.get("crown", false)):
			scale *= 1.3
		var col := Color.WHITE
		if bool(e.get("phase2", false)) and boss:
			col = Color(1.0, 0.72, 0.68)
		if flash > 0.0:
			col = Color(1.0, 0.82 + 0.14 * (1.0 - flash), 0.78)
		var seed := float(int(e.get("id", 1))) * 0.371 + float(e["y"]) * 0.013
		var moving := Vector2(float(e.get("dirX", 0.0)), float(e.get("dirY", 0.0))).length() > 0.15
		var stretch := _actor_stretch(seed, moving and dead_f <= 0.0)
		var bob := _actor_bob(seed, moving and dead_f <= 0.0)
		var ox := sin(GameState.time * 7.4 + seed) * (0.8 if moving else 0.35)
		if flash > 0.0:
			stretch.x += flash * 0.07
			stretch.y -= flash * 0.05
		if dead_f > 0.0:
			stretch = Vector2(1.0 + dead_f * 0.2, 1.0 - dead_f * 0.14)
			bob = -dead_f * 3.0
			ox = sin(dead_f * PI) * 2.2
			col.a *= 1.0 - dead_f
		# 进房入场：敌人从地面浮现并伴随生成环（只影响绘制）。
		if dead_f <= 0.0 and _room_at > -50.0 and _room_at <= GameState.time + 0.001:
			var sdelay := 0.0 if boss else fposmod(float(int(e.get("id", 1))) * 0.137, 0.32)
			var sdur := 0.9 if boss else 0.42
			var sspawn := clampf((GameState.time - (_room_at + Config.DOOR_T + 0.05 + sdelay)) / sdur, 0.0, 1.0)
			if sspawn < 1.0:
				var se := 1.0 - pow(1.0 - sspawn, 2.0)
				col.a *= 0.35 + 0.65 * se
				stretch.x *= 1.10 - 0.10 * se
				stretch.y *= 0.74 + 0.26 * se
				bob += (1.0 - se) * 10.0
				var sg := _screen(e["x"], e["y"])
				var sr := maxf(8.0, float(e["r"]) * Config.SCALE * 1.5 * (0.45 + 0.55 * se))
				var sc2 := Color(1.0, 0.42, 0.32, (1.0 - sspawn) * 0.85) if boss \
					else Color(1.0, 0.86, 0.48, (1.0 - sspawn) * 0.75)
				draw_set_transform(sg, 0.0, Vector2(1.0, 0.42))
				draw_arc(Vector2.ZERO, sr, 0.0, TAU, 24, sc2, 3.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var wy := float(e["y"]) + bob
		var tr := String(e.get("trait", ""))
		if dead_f <= 0.0 and not tr.is_empty():
			var sa := _screen(e["x"], e["y"])
			if Config.QUALITY_ENABLED and _glow != null:
				var ec: Color = EliteTraits.color(tr)
				var er := 34.0 + 3.0 * sin(GameState.time * 3.0)
				draw_texture_rect(_glow, Rect2(sa.x - er, sa.y - er, er * 2.0, er * 2.0),
					false, Color(ec.r, ec.g, ec.b, 0.40))
			draw_arc(sa, float(e["r"]) * Config.SCALE * 1.5, 0.0, TAU, 24,
				EliteTraits.color(tr), 3.0)
		if dead_f <= 0.0 and bool(e.get("phase2", false)):
			var sp2 := _screen(e["x"], e["y"])
			var pr2 := float(e["r"]) * Config.SCALE * 1.25 + 3.0 * sin(GameState.time * 5.0)
			draw_arc(sp2, pr2, 0.0, TAU, 28, Color(1.0, 0.42, 0.30, 0.72), 3.0)
			if Config.QUALITY_ENABLED and _glow != null:
				var er2 := 44.0 + 4.0 * sin(GameState.time * 4.0)
				draw_texture_rect(_glow, Rect2(sp2.x - er2, sp2.y - er2, er2 * 2.0, er2 * 2.0),
					false, Color(1.0, 0.36, 0.24, 0.35))
		if dead_f <= 0.0 and int(e.get("ward", 0)) > 0:
			var sw2 := _screen(e["x"], e["y"])
			draw_arc(sw2, float(e["r"]) * Config.SCALE * 1.35, 0.0, TAU, 20, Color(0.45, 0.75, 1.0, 0.65), 2.5)
		_draw_ground_shadow(float(e["x"]), float(e["y"]),
			float(e["r"]) * Config.SCALE * 1.15, 0.26)
		_sprite(name, frame, float(e["x"]), wy, scale, col, stretch.x, stretch.y, ox)
		if dead_f <= 0.0:
			if _actor_blink(seed * 0.31) and flash <= 0.0 and not SpriteFactory.has_v2("%s_%d" % [name, frame]):
				_draw_blink(name, frame, float(e["x"]) + ox, wy, scale, stretch.y)
			if bool(e.get("crown", false)):
				var cs := _screen(e["x"], wy - 24.0)
				_draw_elite_crown(cs.x, cs.y - 4.0, EliteTraits.color(tr), seed)
			if float(e["frozen"]) > 0.0:
				var sf := _screen(e["x"], wy)
				draw_circle(sf, float(e["r"]) * Config.SCALE, Color(0.5, 0.85, 1.0, 0.28))
			if boss:
				_draw_boss_bar(e)

func _draw_enemies_plain() -> void:
	for e in GameState.enemies:
		if bool(e["dead"]):
			continue
		var name := String(e["name"])
		var boss := Enemies.is_boss(name)
		var flash := clampf(float(e["flash"]) / 0.09, 0.0, 1.0)
		var frame := _enemy_frame(e, 0.0, flash)
		var scale := Config.BOSS_SCALE if boss else Config.ENEMY_SCALE
		if bool(e.get("crown", false)):
			scale *= 1.3
		var col := Color.WHITE
		if float(e["flash"]) > 0.0:
			col = Color(1.0, 0.85, 0.80)
		var tr := String(e.get("trait", ""))
		if not tr.is_empty():
			var sa := _screen(e["x"], e["y"])
			if Config.QUALITY_ENABLED and _glow != null:
				var ec: Color = EliteTraits.color(tr)
				var er := 34.0 + 3.0 * sin(GameState.time * 3.0)
				draw_texture_rect(_glow, Rect2(sa.x - er, sa.y - er, er * 2.0, er * 2.0),
					false, Color(ec.r, ec.g, ec.b, 0.40))
			draw_arc(sa, float(e["r"]) * Config.SCALE * 1.5, 0.0, TAU, 24,
				EliteTraits.color(tr), 3.0)
		_draw_ground_shadow(float(e["x"]), float(e["y"]),
			float(e["r"]) * Config.SCALE * 1.15, 0.26)
		_sprite(name, frame, e["x"], e["y"], scale, col)
		if bool(e.get("crown", false)):
			var s := _screen(e["x"], e["y"] - 24.0)
			draw_rect(Rect2(s.x - 9, s.y - 6, 18, 5), EliteTraits.color(tr))
		if float(e["frozen"]) > 0.0:
			var sf := _screen(e["x"], e["y"])
			draw_circle(sf, float(e["r"]) * Config.SCALE, Color(0.5, 0.85, 1.0, 0.28))
		if Enemies.is_boss(name):
			_draw_boss_bar(e)

func _draw_boss_bar(e: Dictionary) -> void:
	var id := int(e.get("id", -1))
	var frac := clampf(float(e["hp"]) / maxf(1.0, float(e["maxHp"])), 0.0, 1.0)
	var now := GameState.time
	if id != _boss_ghost_id:
		_boss_ghost_id = id
		_boss_ghost_from = frac
		_boss_ghost_at = now
		_boss_ghost_frac = frac
	if frac < _boss_ghost_frac - 0.0001:
		_boss_ghost_from = _boss_ghost_frac
		_boss_ghost_at = now
	_boss_ghost_frac = frac
	var ghost := lerpf(_boss_ghost_from, frac, clampf((now - _boss_ghost_at) / 0.32, 0.0, 1.0))
	# 外框 + 内槽
	draw_rect(Rect2(314, Config.HUD_H + 4, 332, 18), Color(0.04, 0.04, 0.07, 0.90))
	draw_rect(Rect2(314, Config.HUD_H + 4, 332, 18), Color(0.56, 0.49, 0.38, 0.55), false, 1.0)
	draw_rect(Rect2(320, Config.HUD_H + 10, 320, 8), Color(0.13, 0.11, 0.13))
	# 延迟残影：先掉白再掉红，读数更清楚
	if ghost > frac:
		draw_rect(Rect2(320, Config.HUD_H + 10, 320 * ghost, 8),
			Color(0.94, 0.88, 0.72, 0.50))
	var col := Color(0.624, 0.886, 0.424) if frac > 0.35 else Color(0.910, 0.353, 0.431)
	draw_rect(Rect2(320, Config.HUD_H + 10, 320 * frac, 8), col)
	# 受击瞬间白闪
	var flash := clampf(1.0 - (now - _boss_ghost_at) / 0.10, 0.0, 1.0)
	if flash > 0.0 and ghost > frac + 0.0001:
		draw_rect(Rect2(320, Config.HUD_H + 10, 320 * frac, 8),
			Color(1.0, 1.0, 1.0, 0.55 * flash))
	# 阶段刻度
	for px in [1.0 / 3.0, 2.0 / 3.0]:
		var nx := 320.0 + 320.0 * float(px)
		draw_line(Vector2(nx, Config.HUD_H + 9), Vector2(nx, Config.HUD_H + 19),
			Color(0.04, 0.04, 0.07, 0.95), 2.0)
	BitmapFont.draw_text(self, Enemies.BOSS_NAMES.get(String(e["name"]), "Boss"),
		480, Config.HUD_H - 2, 1.5, Color(1, 0.84, 0.42), true)
	if float(e.get("coreMaxHp", 0.0)) > 0.0:
		var label := "核心" if bool(e.get("coreActive", false)) else (
			"虚弱" if float(e.get("weakT", 0.0)) > 0.0 else "重建中")
		var ccol := Color(0.55, 0.84, 1.0) if bool(e.get("coreActive", false)) \
			else Color(1.0, 0.72, 0.38)
		BitmapFont.draw_text(self, label, 480, Config.HUD_H - 14, 1.0, ccol, true)

func _draw_hero_motes(p: Dictionary, wy: float) -> void:
	if SettingsStore.quality_level() <= 0 or bool(p.get("dead", false)):
		return
	var id := String(p.get("id", "duoduo"))
	var accent := _hero_accent()
	var px := float(p["x"])
	var tm := GameState.time
	for i in range(2 if SettingsStore.quality_level() >= 2 else 1):
		var a := tm * (1.55 + 0.35 * float(i)) + float(i) * PI + (0.6 if id == "landou" else 0.0)
		var rad := 15.0 + 2.2 * sin(tm * 2.1 + float(i) * 1.7)
		var sp := _screen(px + cos(a) * rad, wy - 14.0 + sin(a) * rad * 0.55)
		match id:
			"duoduo":
				var col := Color(1.0, 0.82, 0.58, 0.72) if i == 0 else Color(1.0, 0.62, 0.72, 0.64)
				draw_rect(Rect2(sp.x - 2.0, sp.y - 2.0, 4.0, 2.0), col)
				draw_rect(Rect2(sp.x - 1.0, sp.y, 2.0, 2.0), col)
			"landou":
				draw_circle(sp, 2.2, Color(1.0, 0.82, 0.42, 0.7))
				draw_rect(Rect2(sp.x - 1.0, sp.y - 4.0, 2.0, 3.0), Color(1.0, 0.9, 0.62, 0.55))
			"juanjuan":
				draw_circle(sp, 2.6, Color(0.82, 0.76, 1.0, 0.58))
				draw_circle(sp + Vector2(3.0, 1.5), 1.8, Color(1.0, 0.96, 1.0, 0.45))
			_:
				var c2 := Color(1.0, 0.84, 0.34, 0.74) if i == 0 else Color(1.0, 0.6, 0.72, 0.66)
				draw_rect(Rect2(sp.x - 2.0, sp.y - 1.5, 4.0, 3.0), c2)
				draw_rect(Rect2(sp.x - 0.8, sp.y - 3.0, 1.6, 2.0), c2)
		# 柔光点缀
		if _trail_glow != null:
			draw_texture_rect(_trail_glow, Rect2(sp.x - 9.0, sp.y - 9.0, 18.0, 18.0),
				false, Color(accent.r, accent.g, accent.b, 0.22))

func _draw_player() -> void:
	if not Config.QUALITY_ACTOR_ANIM:
		_draw_player_plain()
		return
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var rg_now := float(GameState.rage)
	if _rage_prev >= Config.RAGE_MAX - 0.5 and rg_now < 5.0:
		_rage_cast_at = GameState.time
	_rage_prev = rg_now
	var key := Characters.hero_key(String(p["id"]))
	if int(p["facedir"]) < 0:
		key += "F"
	var fly := bool(p.get("fly", false))
	var moving := bool(p.get("moving", false))
	var dead := bool(p.get("dead", false))
	var die_f := 0.0
	if dead:
		die_f = clampf(1.0 - float(p.get("dieT", 0.0)) / 1.6, 0.0, 1.0)
	var hurt := clampf(float(p.get("flashHit", 0.0)) / 0.25, 0.0, 1.0)
	var seed := 0.83
	var stretch := _actor_stretch(seed, moving and not fly and not dead)
	var bob := _actor_bob(seed, moving and not dead) - (2.0 if fly else 0.0)
	var ox := sin(GameState.time * 7.4 + seed) * (0.7 if moving else 0.3)
	ox += float(p.get("moveX", 0.0)) * 1.1 + sin(GameState.time * 52.0) * hurt * 1.2
	if hurt > 0.0:
		stretch.x += hurt * 0.07
		stretch.y -= hurt * 0.06
		bob -= hurt * 1.5
	# 走路时朝移动方向轻微前倾（横向拉伸 + 纵向压扁）。
	if absf(float(p.get("moveX", 0.0))) > 0.1 and not dead:
		stretch.x += absf(float(p.get("moveX", 0.0))) * 0.035
		stretch.y -= absf(float(p.get("moveX", 0.0))) * 0.018
	# 射击后坐：只读取表现计时器，不修改玩家状态。
	var recoil := float(GameState.fx.get("recoil", 0.0))
	if recoil > 0.0 and not dead:
		var ra := float(GameState.fx.get("recoilAng", 0.0))
		ox -= cos(ra) * recoil * 2.8
		bob -= sin(ra) * recoil * 2.0
	# 倒地：横向摊开、下沉、渐隐（dieT 1.6 秒，仅视觉）。
	if die_f > 0.0:
		var de := 1.0 - pow(1.0 - die_f, 2.0)
		stretch.x = 1.0 + de * 0.34
		stretch.y = 1.0 - de * 0.62
		bob += de * 5.0
	var wy := float(p["y"]) + bob
	# 怒气满：角色主色光晕 + 上升火星（纯表现）。
	if not dead and GameState.rage >= Config.RAGE_MAX - 0.001:
		var tint := _hero_accent()
		var ps := _screen(float(p["x"]), wy - 4.0)
		var aura := 62.0 + 6.0 * sin(GameState.time * 4.0)
		if _glow != null:
			draw_texture_rect(_glow, Rect2(ps.x - aura, ps.y - aura, aura * 2.0, aura * 2.0),
				false, Color(tint.r, tint.g, tint.b, 0.22))
		for k in range(4):
			var life := fposmod(GameState.time * 0.9 + float(k) * 0.25, 1.0)
			var ex := ps.x + sin(GameState.time * 2.4 + float(k) * 1.7) * 16.0
			var ey := ps.y + 22.0 - life * 46.0
			draw_rect(Rect2(roundf(ex), roundf(ey), 2.0, 2.0),
				Color(tint.r, tint.g, tint.b, (1.0 - life) * 0.7))
	var frame := _player_frame(p, moving, hurt, die_f, recoil)
	# P5：角色主色残影（闪现加速/狂暴时）与签名浮游微粒
	var moving_fx := float(p.get("frenzyT", 0.0)) > 0.0 or float(p.get("speedBoostT", 0.0)) > 0.0
	if moving_fx and not dead and SettingsStore.quality_level() >= 1:
		var tint := _hero_accent()
		for gi in range(2):
			var back := float(gi + 1) * 6.0 * (-float(p.get("moveX", 1.0)))
			_sprite(key, frame, float(p["x"]) + ox + back, wy, Config.CHAR_SCALE,
				Color(tint.r, tint.g, tint.b, 0.20 - 0.06 * float(gi)), stretch.x, stretch.y)
	_draw_hero_motes(p, wy)
	if fly:
		var wing := SpriteFactory.tex("wingUp" if int(floor(p["anim"])) % 2 == 0 else "wingDn")
		_blit(wing, float(p["x"]) + ox - 12.0, wy - 10.0,
			10 * Config.SCALE, 10 * Config.SCALE)
	var col := Color.WHITE
	if float(p["invincible"]) > 0.0 and int(floor(GameState.time * 12.0)) % 2 == 0 and not dead:
		col = Color(1, 1, 1, 0.45)
	if hurt > 0.0:
		col = Color(1.0, 0.58 + 0.22 * (1.0 - hurt), 0.58 + 0.22 * (1.0 - hurt), col.a)
	if die_f > 0.0:
		col = Color(1.0, 0.70, 0.72, col.a * (1.0 - die_f * 0.72))
	_draw_ground_shadow(float(p["x"]) + ox, wy, Config.CHAR_SCALE * 9.0,
		(0.20 if fly else 0.34) * (1.0 - die_f * 0.6))
	_sprite(key, frame, float(p["x"]) + ox, wy, Config.CHAR_SCALE,
		col, stretch.x, stretch.y)
	if not dead:
		if hurt <= 0.0 and _actor_blink(0.17) and not SpriteFactory.has_v2("%s_%d" % [key, frame]):
			_draw_blink(key, frame, float(p["x"]) + ox, wy, Config.CHAR_SCALE, stretch.y)
		if float(p["shield"]) > 0.0 or float(p["shieldFlash"]) > 0.0:
			var s := _screen(float(p["x"]), wy - 10.0)
			var sr := 18.0 * Config.SCALE * 0.4
			draw_circle(s, sr * 0.88, Color(0.37, 0.69, 1.0, 0.07))
			draw_arc(s, sr, 0.0, TAU, 32, Color(0.37, 0.69, 1.0, 0.75), 3.0)
			draw_arc(s, sr * 0.78, PI * 1.08, PI * 1.55, 12, Color(0.86, 0.95, 1.0, 0.65), 2.0)
			if SettingsStore.quality_level() >= 2:
				for hi in range(3):
					var ha := GameState.time * 1.8 + float(hi) * TAU / 3.0
					draw_circle(s + Vector2(cos(ha), sin(ha)) * sr * 0.92, 2.2,
						Color(0.62, 0.86, 1.0, 0.75))

## 靠近商店/恶魔交易报价时显示道具描述浮窗（名称/类型/描述/价格/交互提示）。
## 只读取逻辑状态与固定价格字段，不写玩家状态、不消费随机数。
func _draw_offer_tooltips() -> void:
	if GameState.state != GameState.ST_PLAY:
		return
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)):
		return
	var room: Dictionary = GameState.room
	var best: Dictionary = {}
	var best_item: Dictionary = {}
	var best_mode := ""
	var best_d := 1e9
	for it in room.get("shopItems", []):
		if bool(it.get("bought", false)):
			continue
		var d := Rng.dist(float(p["x"]), float(p["y"]), float(it["x"]), float(it["y"]))
		if d < best_d:
			best_d = d
			best = it
			best_item = it["item"]
			best_mode = "shop"
	for offer in room.get("dealOffers", []):
		if bool(offer.get("bought", false)):
			continue
		var d2 := Rng.dist(float(p["x"]), float(p["y"]), float(offer["x"]), float(offer["y"]))
		if d2 < best_d:
			best_d = d2
			best = offer
			best_item = offer["item"]
			best_mode = "deal"
	for pe in room.get("pedestals", []):
		if not pe.has("item"):
			continue
		var d3 := Rng.dist(float(p["x"]), float(p["y"]), float(pe["x"]), float(pe["y"]))
		if d3 < best_d:
			best_d = d3
			best = pe
			best_item = pe["item"]
			best_mode = "pedestal"
	for di in room.get("droppedItems", []):
		var ddi: Dictionary = di.get("def", {})
		if ddi.is_empty():
			continue
		var d4 := Rng.dist(float(p["x"]), float(p["y"]), float(di["x"]), float(di["y"]))
		if d4 < best_d:
			best_d = d4
			best = di
			best_item = ddi
			best_mode = "dropped"
	var max_d := Config.SHOP_INTERACT_DIST + 10.0
	if best_mode == "pedestal" or best_mode == "dropped":
		max_d = 56.0
	if best.is_empty() or best_d >= max_d:
		return
	var item: Dictionary = best_item
	var kind := String(item.get("kind", ""))
	var kind_cn := "道具"
	if kind == "active":
		kind_cn = "主动"
	elif kind == "passive":
		kind_cn = "被动"
	elif kind == "consumable":
		kind_cn = "消耗品"
	var title_txt := "%s · %s" % [String(item.get("cn", "?")), kind_cn]
	var desc := String(item.get("desc", ""))
	var price_txt := ""
	var action_txt := ""
	var accent := Color(1.0, 0.84, 0.42)
	match best_mode:
		"deal":
			price_txt = "%d 颗红心容器" % int(best.get("containers", 1))
			action_txt = "E 交易 · 至少留 1 颗红心"
			accent = Color(1.0, 0.50, 0.64)
		"shop":
			price_txt = "%d 金币" % int(best.get("price", 0))
			action_txt = "E 购买"
		"pedestal":
			price_txt = "基座道具"
			action_txt = "走近自动拾取"
			accent = Color(0.66, 0.84, 1.0)
		_:
			price_txt = "脱落的主动道具"
			action_txt = "走近拾取切换"
			accent = Color(0.78, 0.72, 1.0)
	var w_title := BitmapFont.text_width(title_txt, 1.35)
	var w_desc := BitmapFont.text_width(desc, 1.0)
	var w_foot := BitmapFont.text_width(price_txt, 1.05) + 18.0 + BitmapFont.text_width(action_txt, 1.05)
	var preview_txt := Synergies.preview_for(GameState.player, String(item.get("id", "")))
	var w_preview := BitmapFont.text_width(preview_txt, 0.92) if not preview_txt.is_empty() else 0.0
	var panel_w := clampf(maxf(maxf(w_title, w_desc), maxf(w_foot, w_preview)) + 26.0, 170.0, 480.0)
	var panel_h := 60.0 + (18.0 if not preview_txt.is_empty() else 0.0)
	var s := _screen(float(best["x"]), float(best["y"]))
	var px := clampf(s.x - panel_w * 0.5, 8.0, float(Config.CANVAS_W) - panel_w - 8.0)
	var py := s.y - 50.0 - panel_h
	if py < 74.0:
		py = clampf(s.y + 42.0, 74.0, float(Config.CANVAS_H) - panel_h - 8.0)
	var panel := Rect2(px, py, panel_w, panel_h)
	draw_rect(panel, Color(0.035, 0.03, 0.055, 0.94))
	draw_rect(panel, Color(accent.r, accent.g, accent.b, 0.82), false, 2.0)
	draw_rect(Rect2(px + 5.0, py + 5.0, panel_w - 10.0, 1.0), Color(1, 1, 1, 0.10))
	draw_rect(Rect2(px, py, 4.0, panel_h), Color(accent.r, accent.g, accent.b, 0.92))
	for corner in [[px + 4.0, py + 4.0], [px + panel_w - 8.0, py + panel_h - 8.0]]:
		draw_rect(Rect2(float(corner[0]), float(corner[1]), 4.0, 2.0),
			Color(1.0, 0.90, 0.66, 0.55))
		draw_rect(Rect2(float(corner[0]), float(corner[1]), 2.0, 4.0),
			Color(1.0, 0.90, 0.66, 0.55))
	var tx := px + 14.0
	BitmapFont.draw_outline(self, title_txt, tx, py + 6.0, 1.35,
		Color(1.0, 0.94, 0.78), false)
	BitmapFont.draw_outline(self, desc, tx, py + 24.0, 1.0,
		Color(0.90, 0.90, 0.96), false)
	BitmapFont.draw_outline(self, price_txt, tx, py + 42.0, 1.05, accent, false)
	var aw := BitmapFont.text_width(action_txt, 1.05)
	BitmapFont.draw_outline(self, action_txt, px + panel_w - aw - 12.0, py + 42.0, 1.05,
		Color(0.62, 1.0, 0.62), false)
	if not preview_txt.is_empty():
		BitmapFont.draw_outline(self, preview_txt, tx, py + 58.0, 0.92,
			Color(0.68, 1.0, 0.76), false)

## 抛投手套落点圆环（纯表现，位置由 PickupSystem.bomb_landing_point 同一函数计算）。
func _draw_bomb_landing_hint() -> void:
	if GameState.state != GameState.ST_PLAY:
		return
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)) or int(p.get("bombs", 0)) <= 0:
		return
	if not (p.get("owned", {}) as Dictionary).has("tossglove"):
		return
	var land := PickupSystem.bomb_landing_point(p)
	var s := _screen(land.x, land.y)
	var pulse := 0.6 + 0.4 * sin(GameState.time * 6.0)
	var rad := 9.0 * Config.SCALE
	draw_arc(s, rad, 0.0, TAU, 20, Color(1.0, 0.84, 0.46, 0.35 + 0.35 * pulse), 2.0)
	draw_circle(s, 2.0, Color(1.0, 0.9, 0.6, 0.75))
	for k in range(4):
		var a := float(k) * PI * 0.5 + PI * 0.25
		draw_line(s + Vector2(cos(a), sin(a)) * (rad + 2.0), s + Vector2(cos(a), sin(a)) * (rad + 7.0),
			Color(1.0, 0.84, 0.46, 0.65), 2.0)

## 热熔粉灼烧区（余烬地面）：2.5 秒残留火焰（纯表现）。
func _draw_bomb_ember_field() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var et := float(p.get("emberT", 0.0))
	if et <= 0.0:
		return
	var s := _screen(float(p.get("emberX", 0.0)), float(p.get("emberY", 0.0)))
	var a := clampf(et / Config.BOMB_BURN_TIME, 0.0, 1.0)
	draw_circle(s, Config.BOMB_BURN_RADIUS * Config.SCALE, Color(1.0, 0.42, 0.16, 0.06 + 0.12 * a))
	draw_arc(s, Config.BOMB_BURN_RADIUS * Config.SCALE, 0.0, TAU, 32, Color(1.0, 0.62, 0.26, 0.18 + 0.42 * a), 2.0)
	for i in range(5):
		var ang := float(i) * TAU / 5.0 + GameState.time * 1.4
		var rad := (20.0 + 14.0 * sin(GameState.time * 3.0 + float(i))) * Config.SCALE * 0.5
		draw_circle(s + Vector2(cos(ang), sin(ang)) * rad, 3.0,
			Color(1.0, 0.66, 0.28, 0.18 + 0.5 * a))

## P6.2 真隐藏房：在候选锚点房间的墙体门格上绘制裂纹；靠近时提示用炸弹炸开。
func _draw_secret_crack_hint() -> void:
	var room: Dictionary = GameState.room
	if room.is_empty() or bool(GameState.world.get("secretOpened", false)):
		return
	var cand: Dictionary = GameState.world.get("secretCandidate", {})
	if cand.is_empty():
		return
	var entries: Array = cand.get("entries", [])
	if entries.is_empty():
		entries = [{"from": cand.get("from", ""), "fromCell": cand.get("fromCell", [])}]
	var here := DungeonGenerator.key(int(room.get("gx", 0)), int(room.get("gy", 0)))
	var p: Dictionary = GameState.player
	for raw_e in entries:
		var e: Dictionary = raw_e
		if String(e.get("from", "")) != here:
			continue
		var fc: Array = e.get("fromCell", [])
		if fc.size() < 2:
			continue
		var fx := (float(fc[0]) + 0.5) * Config.TILE
		var fy := (float(fc[1]) + 0.5) * Config.TILE
		var s := _screen(fx, fy)
		var pulse := 0.55 + 0.35 * sin(GameState.time * 4.5)
		var ccol := Color(1.0, 0.86, 0.52, 0.45 + 0.35 * pulse)
		var rr := 9.0 * Config.SCALE * 0.5
		draw_line(s + Vector2(-rr, -rr * 0.8), s + Vector2(-rr * 0.2, -rr * 0.15), ccol, 2.4)
		draw_line(s + Vector2(-rr * 0.2, -rr * 0.15), s + Vector2(rr * 0.25, rr * 0.2), ccol, 2.0)
		draw_line(s + Vector2(-rr * 0.2, -rr * 0.15), s + Vector2(-rr * 0.35, rr * 0.6), ccol, 2.0)
		draw_line(s + Vector2(rr * 0.25, rr * 0.2), s + Vector2(rr * 0.9, rr * 0.85), ccol, 2.4)
		if GameState.state == GameState.ST_PLAY and not p.is_empty() and not bool(p.get("dead", false)):
			if Rng.dist(float(p["x"]), float(p["y"]), fx, fy) < 48.0:
				var label := "裂纹 · 用炸弹（B）炸开隐藏门"
				var lw := BitmapFont.text_width(label, 0.92)
				var box := Rect2(s.x - lw * 0.5 - 7.0, s.y - 30.0, lw + 14.0, 19.0)
				box.position.x = clampf(box.position.x, 8.0, float(Config.CANVAS_W) - box.size.x - 8.0)
				box.position.y = clampf(box.position.y, float(Config.HUD_H) + 6.0, float(Config.CANVAS_H) - 24.0)
				draw_rect(box, Color(0.035, 0.03, 0.055, 0.86))
				draw_rect(box, Color(0.62, 0.47, 0.30, 0.7), false, 1.0)
				BitmapFont.draw_outline(self, label, box.position.x + 7.0, box.position.y + 4.0, 0.92,
					Color(1.0, 0.86, 0.52), false)

## 泥沼陷阱（P6 主动）领域：位置/剩余时间来自玩家逻辑字段，纯表现。
func _draw_trap_field() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var tt := float(p.get("trapT", 0.0))
	if tt <= 0.0:
		return
	var s := _screen(float(p.get("trapX", 0.0)), float(p.get("trapY", 0.0)))
	var a := clampf(tt / 4.0, 0.0, 1.0)
	draw_circle(s, 60.0 * Config.SCALE, Color(0.36, 0.28, 0.16, 0.06 + 0.14 * a))
	draw_arc(s, 60.0 * Config.SCALE, 0.0, TAU, 40, Color(0.86, 0.7, 0.42, 0.16 + 0.48 * a), 2.0)
	for i in range(6):
		var ang := float(i) * TAU / 6.0 + GameState.time * 0.8
		var rad := 26.0 + 12.0 * sin(GameState.time * 2.0 + float(i))
		draw_circle(s + Vector2(cos(ang), sin(ang)) * rad * Config.SCALE * 0.55, 3.0,
			Color(0.6, 0.48, 0.28, 0.14 + 0.42 * a))

## 星轨环表现：位置完全由玩家的 orbitAngle 逻辑字段推导，不在绘制层自转。
func _draw_player_orbit() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)):
		return
	var n := int(p.get("orbitCount", 0))
	if n <= 0:
		return
	var ang0 := float(p.get("orbitAngle", 0.0))
	var px := float(p["x"])
	var py := float(p["y"])
	var tint := _hero_accent()
	var tex := SpriteFactory.tex("tear")
	for i in range(n):
		var a := ang0 + TAU * float(i) / float(n)
		var ox := px + cos(a) * 30.0
		var oy := py + sin(a) * 30.0
		var s := _screen(ox, oy)
		draw_circle(s, 12.0, Color(tint.r, tint.g, tint.b, 0.16))
		draw_arc(s, 10.0, 0.0, TAU, 16, Color(tint.r, tint.g, tint.b, 0.55), 1.5)
		if tex != null:
			_blit(tex, ox, oy, 9.0 * Config.SCALE, 9.0 * Config.SCALE, Color(1.0, 0.95, 0.82), false, true)

## 按住方向键瞄准时，在角色前方显示角色主色准星与瞄准虚线（纯表现）。
func _draw_aim_reticle() -> void:
	if not Config.QUALITY_ENABLED:
		return
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)):
		return
	if not bool(GameState.fx.get("aiming", false)):
		return
	var ang := float(p.get("aimAngle", 0.0))
	var dir := Vector2(cos(ang), sin(ang))
	var perp := Vector2(-dir.y, dir.x)
	var origin := _screen(float(p["x"]), float(p["y"]) - 4.0)
	var tint := _hero_accent()
	for k in range(4):
		var a := origin + dir * (32.0 + float(k) * 13.0)
		draw_line(a, a + dir * 7.0, Color(tint.r, tint.g, tint.b, 0.26), 2.0)
	var center := origin + dir * 88.0
	var pulse := 0.5 + 0.5 * sin(GameState.time * 8.0)
	var rad := 8.0 + pulse * 1.5
	draw_arc(center, rad, 0.0, TAU, 20, Color(tint.r, tint.g, tint.b, 0.85), 2.0)
	for d in [dir, -dir, perp, -perp]:
		draw_line(center + d * (rad + 2.0), center + d * (rad + 7.0),
			Color(1, 1, 1, 0.85), 2.0)
	draw_circle(center, 2.0, Color(1, 1, 1, 0.95))

func _draw_player_plain() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var key := Characters.hero_key(String(p["id"]))
	if int(p["facedir"]) < 0:
		key += "F"
	if bool(p.get("fly", false)):
		var wing := SpriteFactory.tex("wingUp" if int(floor(p["anim"])) % 2 == 0 else "wingDn")
		_blit(wing, p["x"] - 12.0, p["y"] - 10.0, 10 * Config.SCALE, 10 * Config.SCALE)
	var dead := bool(p.get("dead", false))
	var die_f := clampf(1.0 - float(p.get("dieT", 0.0)) / 1.6, 0.0, 1.0) if dead else 0.0
	var hurt := clampf(float(p.get("flashHit", 0.0)) / 0.25, 0.0, 1.0)
	var recoil := float(GameState.fx.get("recoil", 0.0))
	var frame := _player_frame(p, bool(p.get("moving", false)), hurt, die_f, recoil)
	var col := Color.WHITE
	if float(p["invincible"]) > 0.0 and int(floor(GameState.time * 12.0)) % 2 == 0 and not dead:
		col = Color(1, 1, 1, 0.45)
	if die_f > 0.0:
		col = Color(1.0, 0.70, 0.72, col.a * (1.0 - die_f * 0.72))
	_draw_ground_shadow(float(p["x"]), float(p["y"]), Config.CHAR_SCALE * 9.0,
		(0.20 if bool(p.get("fly", false)) else 0.34) * (1.0 - die_f * 0.6))
	_sprite(key, frame, p["x"], p["y"], Config.CHAR_SCALE, col,
		1.0 + die_f * 0.34, 1.0 - die_f * 0.62)
	if not dead and (float(p["shield"]) > 0.0 or float(p["shieldFlash"]) > 0.0):
		var s := _screen(p["x"], p["y"] - 10.0)
		draw_arc(s, 18.0 * Config.SCALE * 0.4, 0.0, TAU, 32,
			Color(0.37, 0.69, 1.0, 0.75), 3.0)

func _draw_chests() -> void:
	for c in GameState.chests:
		var is_open := bool(c.get("open", false))
		var locked := bool(c.get("locked", false))
		var tex := SpriteFactory.tex("chestOpen" if is_open else "chest")
		_blit(tex, c["x"], c["y"], 16 * Config.SCALE, 14 * Config.SCALE)
		if not is_open:
			var s := _screen(c["x"], c["y"] - 24.0)
			var hint := "E·钥匙" if locked else "E"
			var hint_col := Color(0.62, 0.80, 1.0) if locked else Color(1, 0.91, 0.55)
			BitmapFont.draw_outline(self, hint, s.x, s.y, 1.4, hint_col, true)

## 恶魔交易房 NPC「契约商人」：纯表现，位置由 populate_deal 写入房间（不进逻辑快照）。
func _draw_deal_keeper() -> void:
	var dk: Dictionary = GameState.room.get("dealKeeper", {})
	if dk.is_empty():
		return
	var x := float(dk.get("x", 0.0))
	var y := float(dk.get("y", 0.0))
	var bob := sin(GameState.time * 2.2) * 1.2
	_draw_ground_shadow(x, y, 11.0, 0.34)
	var s := _screen(x, y - 12.0)
	if _glow != null:
		var pulse := 0.72 + 0.28 * sin(GameState.time * 3.1)
		var r := 22.0 + 2.5 * sin(GameState.time * 2.3)
		draw_texture_rect(_glow, Rect2(s.x - r, s.y - r * 0.95, r * 2.0, r * 1.9),
			false, Color(0.82, 0.24, 0.46, 0.22 * pulse))
	# 兜帽上方两缕魂火（每帧从固定相位上升，纯表现）
	for k in range(2):
		var life := fposmod(GameState.time * 0.6 + float(k) * 0.5, 1.0)
		var fx := s.x + (float(k) * 2.0 - 1.0) * 7.0 + sin(GameState.time * 3.6 + float(k) * 1.7) * 2.5
		var fy := s.y - 20.0 - life * 16.0
		draw_rect(Rect2(roundf(fx), roundf(fy), 2.0, 2.0),
			Color(1.0, 0.48, 0.62, (1.0 - life) * 0.75))
	_blit(SpriteFactory.tex("dealKeeper"), x, y + bob, 16 * Config.SCALE, 20 * Config.SCALE)
	var ns := _screen(x, y - 24.0 + bob * 0.4)
	BitmapFont.draw_outline(self, "契约商人", ns.x, ns.y, 1.0, Color(1.0, 0.64, 0.76), true)

## 牺牲房祭坛靠近提示（P6）：靠近中央祭坛时显示可献祭档位/生命不足/已枯竭。
func _draw_sacrifice_hint() -> void:
	if GameState.state != GameState.ST_PLAY:
		return
	var room: Dictionary = GameState.room
	if String(room.get("type", "")) != "sacrifice":
		return
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)):
		return
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	if Rng.dist(float(p["x"]), float(p["y"]), cx, cy) >= 46.0:
		return
	var st: Dictionary = room.get("sacrifice", {})
	var tier := int(st.get("tier", 0))
	var max_tier := int(st.get("maxTier", Rooms.SACRIFICE_MAX_TIER))
	var label := "E 献祭 · -半格生命（%d/%d）" % [tier, max_tier]
	var col := Color(1.0, 0.76, 0.42)
	if tier >= max_tier:
		label = "祭坛已枯竭（%d/%d）" % [max_tier, max_tier]
		col = Color(0.78, 0.78, 0.88)
	elif not Economy.can_pay_half_heart(p):
		label = "E 献祭 · 生命不足（至少保留半心）"
		col = Color(1.0, 0.58, 0.58)
	var s := _screen(cx, cy - 18.0)
	var lw := BitmapFont.text_width(label, 0.95)
	var box := Rect2(s.x - lw * 0.5 - 7.0, s.y - 16.0, lw + 14.0, 19.0)
	draw_rect(box, Color(0.035, 0.03, 0.055, 0.84))
	draw_rect(box, Color(0.62, 0.47, 0.30, 0.65), false, 1.0)
	BitmapFont.draw_outline(self, label, s.x - lw * 0.5, s.y - 12.0, 0.95, col, false)

func _draw_shopkeeper() -> void:
	var sk: Dictionary = GameState.room.get("shopkeep", {})
	if not sk.is_empty():
		_blit(SpriteFactory.tex("shopKeeper"), sk["x"], sk["y"],
			16 * Config.SCALE, 20 * Config.SCALE)
		var p: Dictionary = GameState.player
		if GameState.state == GameState.ST_PLAY and not p.is_empty():
			var any_open := false
			for it in GameState.room.get("shopItems", []):
				if not bool(it.get("bought", false)):
					any_open = true
			if any_open and Rng.dist(float(p["x"]), float(p["y"]), float(sk["x"]), float(sk["y"])) < 34.0:
				var sc := _screen(float(sk["x"]), float(sk["y"]) - 16.0)
				var label := "E 刷新 -%d 金币" % int(Config.SHOP_REROLL_COST)
				var lw := BitmapFont.text_width(label, 0.9)
				BitmapFont.draw_outline(self, label, sc.x - lw * 0.5, sc.y - 14.0, 0.9,
					Color(1.0, 0.84, 0.42), false)

func _draw_pickups() -> void:
	var keys := {"coin": "coin", "key": "key", "bomb": "bombPickup"}
	for pk in GameState.pickups:
		var bob := sin(GameState.time * 5.0 + float(pk.get("t", 0.0)) * 8.0) * 2.0
		var s := _screen(pk["x"], pk["y"])
		if _glow != null:
			var gp := 0.72 + 0.28 * sin(GameState.time * 6.0 + float(pk["x"]) * 0.23)
			var gr := 20.0 + 3.0 * gp
			draw_texture_rect(_glow, Rect2(s.x - gr, s.y - gr - 2.0, gr * 2.0, gr * 2.0),
				false, Color(1.0, 0.82, 0.42, 0.24 * gp))
		var tex := SpriteFactory.tex(String(keys.get(String(pk["kind"]), "coin")))
		_blit(tex, pk["x"], pk["y"] - 5.0 + bob, 12 * Config.SCALE, 12 * Config.SCALE)

func _draw_bombs() -> void:
	for b in GameState.bombs:
		if bool(b["blasted"]):
			continue
		var pulse := 1.0 + 0.12 * sin(GameState.time * 18.0)
		_blit(SpriteFactory.tex("bombPickup"), b["x"], b["y"],
			12 * Config.SCALE * pulse, 12 * Config.SCALE * pulse)

func _draw_particles() -> void:
	for pt in GameState.parts:
		var s := _screen(pt["x"], pt["y"])
		var a := clampf(float(pt["life"]) / maxf(0.001, float(pt["max"])), 0.0, 1.0)
		var c: Color = pt["color"]
		c.a = a
		var size := float(pt["size"]) * Config.SCALE
		match String(pt["kind"]):
			"glow":
				if _trail_glow != null:
					var gr := size * 3.0
					draw_texture_rect(_trail_glow,
						Rect2(s.x - gr * 0.5, s.y - gr * 0.5, gr, gr), false, c)
			"ring":
				var progress := 1.0 - a
				draw_arc(s, 14.0 + progress * 90.0, 0.0, TAU, 20, c, 3.0)
			"ring_wide":
				var progress := 1.0 - a
				var base := float(pt["size"])
				draw_arc(s, base + progress * base * 4.6, 0.0, TAU, 40,
					Color(c.r, c.g, c.b, a * 0.9), 5.0 - 3.0 * progress)
			"bolt":
				draw_line(Vector2(s.x, s.y), Vector2(s.x + 4.0, s.y + size), c, 3.0)
			"muzzle":
				var ang := float(pt.get("ang", 0.0))
				var dir := Vector2(cos(ang), sin(ang))
				var perp := Vector2(-dir.y, dir.x)
				draw_line(s - dir * size * 0.5, s + dir * size * 2.8, c, 3.0)
				draw_line(s + perp * size * 0.8, s - perp * size * 0.8, c, 2.0)
				draw_circle(s, size * 0.85, Color(1, 1, 1, a))
			"dust":
				var dc := c
				dc.a = a * 0.42
				draw_rect(Rect2(s.x - size * 0.5, s.y - size * 0.5, size, size), dc)
			"decal":
				pass
			_:
				draw_rect(Rect2(s.x - size * 0.5, s.y - size * 0.5, size, size), c)

func _draw_floating_texts() -> void:
	for f in GameState.floatingTexts:
		var s := _screen(f["x"], f["y"])
		var a := clampf(1.0 - float(f["t"]) / 1.1, 0.0, 1.0)
		var c: Color = f["color"]
		c.a = a
		BitmapFont.draw_outline(self, String(f["text"]), s.x, s.y,
			2.0 if bool(f["big"]) else 1.3, c, true)

func _draw_fade() -> void:
	var half := maxf(0.001, Config.DOOR_T * 0.5)
	var a := 0.0
	if GameState.doorPhase == "out":
		a = clampf(1.0 - GameState.doorT / half, 0.0, 1.0)
	elif GameState.doorPhase == "in":
		a = clampf(GameState.doorT / half, 0.0, 1.0)
	if a > 0.0:
		var area := Rect2(0, Config.HUD_H, Config.CANVAS_W, Config.CANVAS_H - Config.HUD_H)
		draw_rect(area, Color(0, 0, 0, a))
		_draw_door_wipe(a)
	if GameState.doorDenyT > 0.0:
		var da := clampf(GameState.doorDenyT / 0.45, 0.0, 1.0)
		draw_rect(Rect2(0, Config.HUD_H, Config.CANVAS_W, Config.CANVAS_H - Config.HUD_H),
			Color(0.55, 0.08, 0.12, 0.20 * da))

## 黑场里再叠一条按过门方向推进的亮边，让「从哪扇门走」有连续感。
func _draw_door_wipe(a: float) -> void:
	var w := float(Config.CANVAS_W)
	var h := float(Config.CANVAS_H - Config.HUD_H)
	var y0 := float(Config.HUD_H)
	var col := Color(0.42, 0.72, 1.0, 0.32 * a)
	var dir := GameState.doorDir
	if dir == "w" or dir == "e":
		var bw := w * a * 0.45 + 4.0
		var bx := 0.0 if dir == "w" else w - bw
		draw_rect(Rect2(bx, y0, bw, h), Color(0, 0, 0, 0.45 * a))
		draw_rect(Rect2(bx if dir == "w" else bx - 2.0, y0, 2.0, h), col)
	else:
		var bh := h * a * 0.45 + 4.0
		var by := y0 if dir == "n" else y0 + h - bh
		draw_rect(Rect2(0, by, w, bh), Color(0, 0, 0, 0.45 * a))
		draw_rect(Rect2(0, by if dir == "n" else by - 2.0, w, 2.0), col)

func _draw_lights() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty():
		return
	var pseudo := Config.QUALITY_ENABLED and Config.QUALITY_PSEUDO_3D
	if _glow != null and pseudo:
		var theme_n := Floors.theme_for(GameState.floor)
		var amb: Color = Config.FLOOR_TINTS.get(theme_n, Color(1.0, 0.70, 0.40))
		var amb_a := Config.AMBIENT_WARM
		if theme_n == 2:
			amb_a *= 0.70
		elif theme_n == 3:
			amb_a *= 0.65
		draw_texture_rect(_glow, Rect2(0, Config.HUD_H, Config.CANVAS_W,
			Config.CANVAS_H - Config.HUD_H), false,
			Color(amb.r, amb.g, amb.b, amb_a))
	if _glow != null:
		var s := _screen(p["x"], p["y"])
		var breathe := 1.0 + 0.07 * sin(GameState.time * 2.4)
		var rad := 230.0 * breathe
		draw_texture_rect(_glow, Rect2(s.x - rad, s.y - rad, rad * 2.0, rad * 2.0),
			false, Color(1.0, 0.72, 0.42, 0.15 if pseudo else 0.18))
		# 顶墙两盏壁灯的暖/冷光池（带轻微火焰呼吸）
		var pal := _torch_palette()
		var gc: Color = pal[0]
		var gi: Color = pal[1]
		for tp in _torch_points():
			var ts := _screen(tp.x, tp.y)
			var fl := 1.0 + 0.07 * sin(GameState.time * 9.0 + tp.x * 0.09) \
				+ 0.03 * sin(GameState.time * 17.0 + tp.x * 0.3)
			var trad := 100.0 * fl
			draw_texture_rect(_glow, Rect2(ts.x - trad, ts.y - trad + 20.0, trad * 2.0, trad * 2.0),
				false, Color(gc.r, gc.g, gc.b, 0.30))
			if _trail_glow != null:
				draw_texture_rect(_trail_glow, Rect2(ts.x - 24.0, ts.y - 18.0, 48.0, 48.0),
					false, Color(gi.r, gi.g, gi.b, 0.32))
	if pseudo:
		if _vignette3d != null:
			draw_texture_rect(_vignette3d, Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), false)
	elif _vignette != null:
		draw_texture_rect(_vignette, Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), false)
	var room: Dictionary = GameState.room
	if Config.QUALITY_ENABLED and bool(room.get("exit", false)) and _glow != null:
		var es := _screen(float(room["exitX"]) - float(Config.TILE) * 0.5,
			float(room["exitY"]) + 7.0)
		var pulse := 1.0 + 0.18 * sin(GameState.time * 4.0)
		var er := 54.0 * pulse
		draw_texture_rect(_glow, Rect2(es.x - er, es.y - er, er * 2.0, er * 2.0),
			false, Color(0.55, 1.0, 0.72, 0.30))
	if (Curses.has_flag(GameState.curse, "dark") or Depth.room_dark()) and _dark_mask != null:
		var ps := _screen(p["x"], p["y"])
		var rad := (120.0 if Curses.has_flag(GameState.curse, "dark") else 190.0) * Config.SCALE
		var rect := Rect2(ps.x - rad, ps.y - rad, rad * 2.0, rad * 2.0)
		var black := Color(0.01, 0.01, 0.03, 0.96)
		# 光圈矩形之外全部涂黑，光圈内由径向遮罩（中心透明）接管
		var top := maxf(0.0, rect.position.y)
		var bottom := maxf(0.0, float(Config.CANVAS_H) - rect.end.y)
		var left := maxf(0.0, rect.position.x)
		var right := maxf(0.0, float(Config.CANVAS_W) - rect.end.x)
		if top > 0.0:
			draw_rect(Rect2(0, 0, Config.CANVAS_W, top), black)
		if bottom > 0.0:
			draw_rect(Rect2(0, rect.end.y, Config.CANVAS_W, bottom), black)
		if left > 0.0:
			draw_rect(Rect2(0, top, left, rect.size.y), black)
		if right > 0.0:
			draw_rect(Rect2(rect.end.x, top, right, rect.size.y), black)
		draw_texture_rect(_dark_mask, rect, false)
	# ---- P5 动态光：熔岩脉动 / 泪弹拖光 / 角色主色晕（按画质分级） ----
	var ql := SettingsStore.quality_level()
	if ql >= 1 and _glow != null:
		var qf := 1.0 if ql >= 2 else 0.55
		if not _lava_centers.is_empty():
			var lim := mini(_lava_centers.size(), 12 if ql >= 2 else 5)
			for li in range(lim):
				var lc := _screen(float(_lava_centers[li].x), float(_lava_centers[li].y))
				var lr := 54.0 + 8.0 * sin(GameState.time * 3.2 + float(li) * 1.7)
				draw_circle(Vector2(lc.x, lc.y), lr * 0.16, Color(1.0, 0.5, 0.18, 0.10 * qf))
				draw_texture_rect(_glow, Rect2(lc.x - lr, lc.y - lr, lr * 2.0, lr * 2.0),
					false, Color(1.0, 0.45, 0.16, 0.26 * qf))
		if ql >= 2:
			var accent := _hero_accent()
			var pt := 0
			for tt in GameState.tears:
				if pt >= 10:
					break
				var ts := _screen(float(tt["x"]), float(tt["y"]))
				draw_texture_rect(_trail_glow, Rect2(ts.x - 22.0, ts.y - 22.0, 44.0, 44.0),
					false, Color(accent.r, accent.g, accent.b, 0.18))
				pt += 1
			var ps2 := _screen(float(p["x"]), float(p["y"]) - 4.0)
			draw_texture_rect(_glow, Rect2(ps2.x - 78.0, ps2.y - 78.0, 156.0, 156.0),
				false, Color(accent.r, accent.g, accent.b, 0.10))

# ============================================================================
# art_v2 原生高精度美术路径（第 1 章泥沼地窖垂直切片；纯表现，不写玩法状态）
# ============================================================================

func _v2_img(key: String) -> Image:
	if _v2_imgs.has(key):
		return _v2_imgs[key]
	var tex := SpriteFactory.tex(key)
	if tex == null:
		_v2_imgs[key] = null
		return null
	var img: Image = tex.get_image()
	if img == null:
		_v2_imgs[key] = null
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	_v2_imgs[key] = img
	return img

func _v2_dim_px(img: Image, x: int, y: int, mul: float) -> void:
	var c := img.get_pixel(x, y)
	img.set_pixel(x, y, Color(c.r * mul, c.g * mul, c.b * mul, c.a))

## 地面贴花烘焙（裂纹/水洼/苔藓/碎石/骸骨/蘑菇/铁栅）：只读 dv 与房间尺寸，确定性摆放，中心留空。
func _v2_bake_decals(img: Image, dv: int, cols: int, rows: int, t: int) -> void:
	var w := cols * t
	var h := rows * t
	var state := [(dv * 7919 + cols * 104729 + rows * 15485863 + 424242) & 0x7fffffff]
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var plan := [
		["decal_crack_", 3, 72.0, 14.0],
		["decal_puddle_", 2, 84.0, 22.0],
		["decal_moss_", 3, 88.0, 26.0],
		["decal_rubble_", 2, 62.0, 30.0],
		["decal_bones_0", 1, 94.0, 34.0],
		["decal_mushroom_0", 1, 112.0, 0.0],
		["decal_grate_0", 1, 0.0, -10.0],
	]
	for item in plan:
		var prefix := String(item[0])
		var count := int(item[1])
		var safe := float(item[2])
		var margin := int(item[3])
		var multi := prefix.ends_with("_")
		for k in range(count):
			for attempt in range(16):
				var src: Image = null
				if multi:
					src = _v2_img("%s%d" % [prefix, int(_decor_rand(state, 0.0, 1.999))])
				else:
					src = _v2_img(prefix)
				if src == null:
					break
				var sw := src.get_width()
				var sh := src.get_height()
				var x0 := t + margin
				var x1 := w - t - sw - margin
				var y0 := t + margin
				var y1 := h - t - sh - margin
				if x1 <= x0 or y1 <= y0:
					break
				var px := int(_decor_rand(state, float(x0), float(x1)))
				var py := int(_decor_rand(state, float(y0), float(y1)))
				var dc := Vector2(float(px) + float(sw) * 0.5 - cx, float(py) + float(sh) * 0.5 - cy).length()
				if dc < safe:
					continue
				img.blend_rect(src, Rect2i(0, 0, sw, sh), Vector2i(px, py))
				break

## art_v2 整房烘焙：48px 逻辑地砖/砖墙/压边/角柱/贴花/AO 合成为一张 1:1 像素图（按房间缓存）。
func _room_shell_v2(floor_n: int, dv: int, cols: int, rows: int, door_mask: int) -> ImageTexture:
	var key := "v2_%d_%d_%dx%d_%d" % [floor_n, int(posmod(dv, 4)), cols, rows, door_mask]
	if _shell_v2_bgs.has(key):
		return _shell_v2_bgs[key]
	var t := Config.TILE * Config.SCALE
	var w := cols * t
	var h := rows * t
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.02, 0.04, 1.0))
	for r in range(1, rows - 1):
		for c in range(1, cols - 1):
			var hv := ((c / 2) * 5 + (r / 2) * 11 + dv * 3) % 8
			if (c + r) % 5 == 0:
				hv = (hv + 3) % 8
			var src := _v2_img("tile_floor_%d" % hv)
			if src != null:
				img.blit_rect(src, Rect2i(0, 0, t, t), Vector2i(c * t, r * t))
	_v2_bake_decals(img, dv, cols, rows, t)
	for r in range(rows):
		for c in range(cols):
			if c == 0 or r == 0 or c == cols - 1 or r == rows - 1:
				var hv2 := (c * 7 + r * 17 + dv * 5 + (c * 3 + r * 5) % 4) % 6
				var wsrc := _v2_img("tile_wall_%d" % hv2)
				if wsrc != null:
					img.blit_rect(wsrc, Rect2i(0, 0, t, t), Vector2i(c * t, r * t))
	var tt := _v2_img("trim_top")
	var tb := _v2_img("trim_bottom")
	var tl := _v2_img("trim_left")
	var tr := _v2_img("trim_right")
	for c in range(1, cols - 1):
		if tt != null:
			img.blit_rect(tt, Rect2i(0, 0, t, tt.get_height()), Vector2i(c * t, t - tt.get_height()))
		if tb != null:
			img.blit_rect(tb, Rect2i(0, 0, t, tb.get_height()), Vector2i(c * t, (rows - 1) * t))
	for r in range(1, rows - 1):
		if tl != null:
			img.blit_rect(tl, Rect2i(0, 0, tl.get_width(), t), Vector2i(t - tl.get_width(), r * t))
		if tr != null:
			img.blit_rect(tr, Rect2i(0, 0, tr.get_width(), t), Vector2i((cols - 1) * t, r * t))
	var corners := {"tl": Vector2i(0, 0), "tr": Vector2i((cols - 1) * t, 0),
		"bl": Vector2i(0, (rows - 1) * t), "br": Vector2i((cols - 1) * t, (rows - 1) * t)}
	for ck in corners.keys():
		var ci := _v2_img("corner_" + String(ck))
		if ci != null:
			img.blit_rect(ci, Rect2i(0, 0, t, t), corners[ck])
	# 地板内沿接触阴影（AO，8 层渐变）
	for i in range(8):
		var mul := 1.0 - 0.30 * pow(1.0 - float(i) / 8.0, 2.0)
		for x in range(t, w - t):
			_v2_dim_px(img, x, t + i, mul)
			_v2_dim_px(img, x, h - t - 1 - i, mul)
		for y in range(t, h - t):
			_v2_dim_px(img, t + i, y, mul)
			_v2_dim_px(img, w - t - 1 - i, y, mul)
	var out := ImageTexture.create_from_image(img)
	_shell_v2_bgs[key] = out
	return out

func _draw_tiles_v2(room: Dictionary, grid: Array, cols: int, rows: int, rw: float, rh: float, floor_n: int, dv: int) -> void:
	var tile_px := Config.TILE * Config.SCALE
	var origin := _screen(0.0, 0.0)
	# 房间外的暗色底（避免两侧留出大片灰绿空场）
	draw_rect(Rect2(0.0, 0.0, Config.CANVAS_W, Config.CANVAS_H), Color(0.035, 0.028, 0.055, 1.0))
	var mask := 0
	if bool(room["doors"].get("n", false)):
		mask |= 1
	if bool(room["doors"].get("e", false)):
		mask |= 2
	if bool(room["doors"].get("s", false)):
		mask |= 4
	if bool(room["doors"].get("w", false)):
		mask |= 8
	var shell := _room_shell_v2(floor_n, dv, cols, rows, mask)
	if shell != null:
		draw_texture_rect(shell, Rect2(origin.x, origin.y, rw * Config.SCALE, rh * Config.SCALE), false)
	for c in range(cols):
		for r in range(rows):
			var t := int(grid[c][r])
			if t != Config.G_ROCK and t != Config.G_MUD and t != Config.G_GRASS and t != Config.G_ICE and t != Config.G_LAVA:
				continue
			var s := _screen(c * Config.TILE, r * Config.TILE)
			var overlay: Texture2D = null
			match t:
				Config.G_ROCK: overlay = SpriteFactory.tex("rock" if (c + r) % 2 == 0 else "rock2")
				Config.G_MUD: overlay = SpriteFactory.tex("mud")
				Config.G_GRASS: overlay = SpriteFactory.tex("grass")
			if overlay != null:
				draw_texture_rect(overlay, Rect2(s.x, s.y, tile_px, tile_px), false)
			elif t == Config.G_ICE or t == Config.G_LAVA:
				_draw_special_tile(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
			if t == Config.G_LAVA:
				_lava_centers.append(Vector2(c * Config.TILE + Config.TILE * 0.5, r * Config.TILE + Config.TILE * 0.5))
			if t == Config.G_MUD or t == Config.G_ICE or t == Config.G_LAVA:
				_draw_hazard_anim(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
	_draw_doors()

func _draw_wall_torches_v2() -> void:
	var room := GameState.room
	if room.is_empty():
		return
	var floor_y := _screen(0.0, Config.TILE).y
	var tm := GameState.time
	var idx := 0
	for tp in _torch_points():
		var s := _screen(tp.x, tp.y)
		var f := int(floor(tm * 10.0 + float(idx) * 1.7)) & 3
		var tex := SpriteFactory.tex("torch_%d" % f)
		if tex != null:
			var w := float(tex.get_width())
			var h := float(tex.get_height())
			draw_texture_rect(tex, Rect2(roundf(s.x - w * 0.5), roundf(floor_y - 28.0), w, h), false)
		idx += 1

func _draw_props_v2() -> void:
	for pr in _prop_layout():
		var tex := SpriteFactory.tex("prop_" + String(pr["kind"]))
		if tex == null:
			continue
		var sp := _screen(float(pr["x"]), float(pr["y"]))
		var w := float(tex.get_width())
		var h := float(tex.get_height())
		var x := roundf(sp.x)
		var y := roundf(sp.y)
		draw_set_transform(Vector2(x, y + 1.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, w * 0.38, Color(0.02, 0.015, 0.03, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(roundf(x - w * 0.5), roundf(y - h + 2.0), w, h), false)

func _draw_wall_decor_v2() -> void:
	var web := SpriteFactory.tex("cobweb")
	if web != null:
		var cols := DungeonGenerator.room_cols(GameState.room)
		var tl := _screen(0.0, Config.TILE)
		draw_texture_rect(web, Rect2(tl.x - 16.0, tl.y - 12.0, 72.0, 72.0), false, Color(1, 1, 1, 0.85))
		draw_texture_rect(web, Rect2(tl.x + float((cols - 2) * Config.TILE * Config.SCALE) - 56.0, tl.y - 12.0, 72.0, 72.0), false, Color(1, 1, 1, 0.85))

func _draw_foreground_v2() -> void:
	var room: Dictionary = GameState.room
	var cols := DungeonGenerator.room_cols(room)
	var gx := int(room.get("gx", 0))
	var gy := int(room.get("gy", 0))
	var tm := GameState.time
	var floor_y := _screen(0.0, Config.TILE).y
	var slots := [0.26, 0.42, 0.60, 0.78]
	for i in range(slots.size()):
		var h := gx * 811 + gy * 613 + i * 47 + 23
		if _prand(h) < 0.45:
			continue
		var sx := _screen(float(cols) * Config.TILE * float(slots[i]), 0.0).x
		var sway := sin(tm * 1.0 + float(i) * 1.4 + float(gx)) * 1.6
		var tex := SpriteFactory.tex("fg_vine_%d" % (i % 4))
		if tex != null:
			draw_texture_rect(tex, Rect2(roundf(sx - 20.0 + sway), roundf(floor_y - 18.0), 40.0, 86.0), false)

func _draw_one_door_v2(tex_key: String, dir: String, near: bool, locked: bool, unlock_t: float, deny: float, pulse: float) -> void:
	var tex := SpriteFactory.tex(tex_key)
	if tex == null:
		return
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	if near and _glow != null:
		var gc: Color = Color(1.0, 0.32, 0.36, 0.16 + 0.10 * pulse) if locked else Color(1.0, 0.72, 0.40, 0.10 + 0.06 * pulse)
		draw_texture_rect(_glow, Rect2(-74.0, -74.0, 148.0, 148.0), false, gc)
	var oy := 16.0 if dir == "n" else 0.0
	draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5 + oy, w, h), false)
	if locked:
		if _glow != null:
			var r := 26.0 + 4.0 * pulse
			var lc := Vector2(0.0, oy)
			draw_texture_rect(_glow, Rect2(lc.x - r, lc.y - r, r * 2.0, r * 2.0), false, Color(1.0, 0.28, 0.36, 0.22 + 0.18 * pulse))
	elif unlock_t > 0.0:
		var k := clampf(unlock_t / maxf(0.001, Config.DOOR_UNLOCK_T), 0.0, 1.0)
		_draw_lock_glyph(-k * 8.0, 2.0 - (1.0 - k) * 26.0, Color(1.0, 0.78, 0.42, k))
		if near:
			for i in range(6):
				var a := TAU * float(i) / 6.0 + GameState.time * 3.0
				var rr := 12.0 + (1.0 - k) * 20.0
				draw_rect(Rect2(cos(a) * rr - 2.0, sin(a) * rr - 2.0, 4, 4), Color(1.0, 0.86, 0.42, k * 0.9))
	if deny > 0.0:
		draw_rect(Rect2(-34.0, -34.0 + oy, 68.0, 68.0), Color(1.0, 0.18, 0.22, 0.30 * deny))

# ============================================================================
# 精修像素场景 v3（B 选项：精修像素 + 现代 2.5D 光影；纯表现，不写玩法状态）
# ============================================================================

func _scene_variant() -> String:
	if not _scene_variant_cache.is_empty():
		return _scene_variant_cache
	var v := ""
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('scene') || ''", true)
		if q != null:
			v = String(q)
	if v.is_empty():
		v = OS.get_environment("DUODUO_SCENE_VARIANT")
	v = v.strip_edges().to_lower()
	if v != "a" and v != "b" and v != "c":
		v = "c"
	_scene_variant_cache = v
	return v

## 主题 -> scene_v3 资产目录：第 1 章用对比选定的变体（默认 c 青苔遗迹，?scene=a|b|c 可覆盖），
## 第 2 章 frost（霜铃回廊）、第 3 章 magma（熔核深渊）。深层模式循环复用同一映射。
func _scene_theme_key(theme_n: int) -> String:
	if theme_n == 2:
		return "frost"
	if theme_n == 3:
		return "magma"
	return _scene_variant()

func _scene_tex(tname: String, theme_n: int = 1) -> Texture2D:
	var v := _scene_theme_key(theme_n)
	var key := v + "/" + tname
	if _scene_v3_tex_cache.has(key):
		return _scene_v3_tex_cache[key]
	var path := "res://assets/scene_v3/%s/%s.png" % [v, tname]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			tex = res
	_scene_v3_tex_cache[key] = tex
	return tex

func _scene_shell(cols: int, rows: int, theme_n: int = 1) -> Texture2D:
	var v := _scene_theme_key(theme_n)
	var key := "%s/%dx%d" % [v, cols, rows]
	if _scene_v3_shells.has(key):
		return _scene_v3_shells[key]
	var path := "res://assets/scene_v3/%s/shell_%dx%d.png" % [v, cols, rows]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			tex = res
	_scene_v3_shells[key] = tex
	return tex

func _draw_tiles_v3(room: Dictionary, grid: Array, cols: int, rows: int, rw: float, rh: float, floor_n: int, dv: int) -> void:
	var shell := _scene_shell(cols, rows, floor_n)
	if shell == null:
		return
	_scene_v3_active = true
	var tile_px := Config.TILE * Config.SCALE
	var origin := _screen(0.0, 0.0)
	draw_texture_rect(shell, Rect2(origin.x, origin.y, rw * Config.SCALE, rh * Config.SCALE), false)
	for c in range(cols):
		for r in range(rows):
			var t := int(grid[c][r])
			if t != Config.G_ROCK and t != Config.G_MUD and t != Config.G_GRASS and t != Config.G_ICE and t != Config.G_LAVA:
				continue
			var s := _screen(c * Config.TILE, r * Config.TILE)
			var overlay: Texture2D = null
			match t:
				Config.G_ROCK:
					overlay = _scene_tex("ov_rock" if (c + r) % 2 == 0 else "ov_rock2", floor_n)
					if overlay == null:
						overlay = SpriteFactory.tex("rock" if (c + r) % 2 == 0 else "rock2")
				Config.G_MUD:
					overlay = _scene_tex("ov_mud", floor_n)
					if overlay == null:
						overlay = SpriteFactory.tex("mud")
				Config.G_GRASS:
					overlay = _scene_tex("ov_grass", floor_n)
					if overlay == null:
						overlay = SpriteFactory.tex("grass")
			if overlay != null:
				draw_texture_rect(overlay, Rect2(s.x, s.y, tile_px, tile_px), false)
			elif t == Config.G_ICE or t == Config.G_LAVA:
				_draw_special_tile(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
			if t == Config.G_LAVA:
				_lava_centers.append(Vector2(c * Config.TILE + Config.TILE * 0.5, r * Config.TILE + Config.TILE * 0.5))
			if t == Config.G_MUD or t == Config.G_ICE or t == Config.G_LAVA:
				_draw_hazard_anim(t, Rect2(s.x, s.y, tile_px, tile_px), c, r)
	_draw_doors()

func _draw_wall_torches_v3() -> void:
	var room := GameState.room
	if room.is_empty():
		return
	var floor_y := _screen(0.0, Config.TILE).y
	var tm := GameState.time
	var theme_n := Floors.theme_for(GameState.floor)
	var flame_tint := Color(1.0, 1.0, 1.0)
	var spark_col := Color(1.0, 0.82, 0.52)
	if theme_n == 2:
		# 霜铃：冷蓝白霜火 + 冰蓝火星
		flame_tint = Color(0.52, 0.76, 1.0)
		spark_col = Color(0.74, 0.92, 1.0)
	elif theme_n == 3:
		# 熔核：炽红火焰 + 橙金余烬
		flame_tint = Color(1.0, 0.82, 0.72)
		spark_col = Color(1.0, 0.62, 0.28)
	var idx := 0
	for tp in _torch_points():
		var s := _screen(tp.x, tp.y)
		var f := int(floor(tm * 10.0 + float(idx) * 1.7)) & 3
		var tex := SpriteFactory.tex("torch_%d" % f)
		if tex != null:
			draw_texture_rect(tex, Rect2(roundf(s.x - 18.0), roundf(floor_y - 44.0), 36.0, 54.0), false, flame_tint)
		# 壁灯火星（暖色像素上升，2.5D 氛围）
		for k in range(3 if theme_n != 3 else 4):
			var life := fposmod(tm * (0.55 + 0.12 * float(k)) + float(k) * 0.37 + float(idx) * 0.5, 1.0)
			var ex := s.x + sin(tm * 2.6 + float(k) * 2.1 + float(idx)) * 9.0
			var ey := floor_y - 26.0 - life * 42.0
			var sc := spark_col
			if theme_n == 1:
				sc = Color(1.0, 0.72 + 0.2 * (1.0 - life), 0.36)
			draw_rect(Rect2(roundf(ex), roundf(ey), 2.0, 2.0), Color(sc.r, sc.g, sc.b, (1.0 - life) * 0.85))
			if theme_n == 2 and (k + idx) % 2 == 0:
				# 霜铃：飘落的细雪粒
				var sy := floor_y - 6.0 + fposmod(tm * 14.0 + float(k) * 19.0 + float(idx) * 11.0, 34.0)
				draw_rect(Rect2(roundf(s.x + float(k - 1) * 13.0 + sin(tm + float(k)) * 3.0), roundf(sy), 1.0, 1.0),
					Color(0.86, 0.95, 1.0, 0.55))
		idx += 1

func _draw_foreground_v3() -> void:
	var room: Dictionary = GameState.room
	var cols := DungeonGenerator.room_cols(room)
	var theme_n := Floors.theme_for(GameState.floor)
	var gx := int(room.get("gx", 0))
	var gy := int(room.get("gy", 0))
	var tm := GameState.time
	var floor_y := _screen(0.0, Config.TILE).y
	var slots := [0.26, 0.42, 0.60, 0.78]
	for i in range(slots.size()):
		var h := gx * 811 + gy * 613 + i * 47 + 23
		if _prand(h) < 0.45:
			continue
		var sx := _screen(float(cols) * Config.TILE * float(slots[i]), 0.0).x
		var sway := sin(tm * 1.0 + float(i) * 1.4 + float(gx)) * 1.6
		var tex: Texture2D = _scene_tex("fg_%d" % (i % 4), theme_n)
		if tex == null:
			tex = SpriteFactory.tex("fg_vine_%d" % (i % 4))
		if tex != null:
			var fy := floor_y - 16.0
			if theme_n == 2:
				fy = floor_y - 22.0
			draw_texture_rect(tex, Rect2(roundf(sx - 20.0 + sway), roundf(fy), 40.0, 86.0), false)

func _draw_one_door_v3(tex: Texture2D, near: bool, locked: bool, unlock_t: float, deny: float, pulse: float) -> void:
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	if near and _glow != null:
		var gc: Color = Color(1.0, 0.32, 0.36, 0.16 + 0.10 * pulse) if locked else Color(1.0, 0.72, 0.40, 0.10 + 0.06 * pulse)
		draw_texture_rect(_glow, Rect2(-74.0, -74.0, 148.0, 148.0), false, gc)
	draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false)
	if locked:
		if _glow != null:
			var r := 26.0 + 4.0 * pulse
			draw_texture_rect(_glow, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(1.0, 0.28, 0.36, 0.22 + 0.18 * pulse))
	elif unlock_t > 0.0:
		var k := clampf(unlock_t / maxf(0.001, Config.DOOR_UNLOCK_T), 0.0, 1.0)
		_draw_lock_glyph(-k * 8.0, 2.0 - (1.0 - k) * 26.0, Color(1.0, 0.78, 0.42, k))
		if near:
			for i in range(6):
				var a := TAU * float(i) / 6.0 + GameState.time * 3.0
				var rr := 12.0 + (1.0 - k) * 20.0
				draw_rect(Rect2(cos(a) * rr - 2.0, sin(a) * rr - 2.0, 4, 4), Color(1.0, 0.86, 0.42, k * 0.9))
	if deny > 0.0:
		draw_rect(Rect2(-34.0, -34.0, 68.0, 68.0), Color(1.0, 0.18, 0.22, 0.30 * deny))
