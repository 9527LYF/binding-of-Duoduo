extends Node2D
## HUD 与全部界面：标题、角色选择、HUD、暂停、死亡/胜利结算与小地图。

## 纯表现：界面脉冲计时（不参与玩法，不进 digest）。
var _last_hp := -1.0
var _last_combo := 0
var _last_coins := -1
var _hurt_at := -99.0
var _combo_at := -99.0
var _coin_at := -99.0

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
		_:
			if GameState.room.is_empty():
				return
			_draw_hud()
			if GameState.state == GameState.ST_PLAY:
				_draw_low_hp()
			_draw_toast()
			_draw_room_toast()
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
	var hp_now := float(p["hearts"])
	var coins_now := int(p["coins"])
	if _last_hp >= 0.0 and hp_now < _last_hp - 0.001:
		_hurt_at = now
	if _last_combo > 0 and GameState.combo > _last_combo:
		_combo_at = now
	if _last_coins >= 0 and coins_now > _last_coins:
		_coin_at = now
	_last_hp = hp_now
	_last_combo = GameState.combo
	_last_coins = coins_now
	var hurt_pulse := clampf(1.0 - (now - _hurt_at) / 0.35, 0.0, 1.0)
	var coin_pulse := clampf(1.0 - (now - _coin_at) / 0.30, 0.0, 1.0)
	var combo_pulse := clampf(1.0 - (now - _combo_at) / 0.22, 0.0, 1.0)
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.HUD_H), Config.HUD_BG)
	draw_rect(Rect2(0, 62, Config.CANVAS_W, 2), Color(0, 0, 0))
	# 心
	var max_h := int(p["maxHearts"])
	var hp := float(p["hearts"])
	var hw := roundf(13.0 * 2.3)
	var hh := roundf(12.0 * 2.3)
	draw_rect(Rect2(4, 4, minf(8.0 + max_h * 30.0, 372.0), hh + 8),
		Color(0.04, 0.04, 0.07, 0.75))
	if hurt_pulse > 0.0:
		draw_rect(Rect2(4, 4, minf(8.0 + max_h * 30.0, 372.0), hh + 8),
			Color(1.0, 0.22, 0.28, 0.22 * hurt_pulse))
	var hs := 1.0 + hurt_pulse * 0.16
	for i in range(max_h):
		var x := 10.0 + i * 30.0
		var sw := hw * hs
		var sh := hh * hs
		var sx := x - (sw - hw) * 0.5
		var sy := 8.0 - (sh - hh) * 0.5
		_icon("heartEmpty", sx, sy, sw, sh)
		if float(i) < hp:
			var full: bool = float(i) < floorf(hp)
			var tex := SpriteFactory.tex("heartFull")
			if tex != null:
				if full:
					draw_texture_rect(tex, Rect2(sx, sy, sw, sh), false)
				else:
					var src := Rect2(0, 0, tex.get_width() * 0.5, tex.get_height())
					draw_texture_rect_region(tex, Rect2(sx, sy, sw * 0.5, sh), src)
	# 资源：图标收进 64px 条内，与怒气条分区
	var cs := 1.0 + coin_pulse * 0.30
	_icon("coin", 24.0 - 12.0 * cs, 50.0 - 12.0 * cs, 24.0 * cs, 24.0 * cs)
	_txt(str(p["coins"]), 38, 42, 1.5, Color(1, 0.84, 0.42))
	_icon("bombPickup", 76, 38, 24, 24)
	_txt(str(p["bombs"]), 102, 42, 1.5, Color(1, 1, 1))
	_icon("key", 136, 38, 24, 24)
	_txt(str(p["keys"]), 162, 42, 1.5, Color(1, 1, 1))
	_txt("B炸弹 E交互", 196, 42, 1.3, Color(0.416, 0.416, 0.510))
	# 统计：多行收进 HUD 条内，不再溢出到游戏区（P1 增加种子显示）
	_txt("时间 %dS" % int(GameState.runTimer), 392, 1, 1.15, Color(0.85, 0.85, 0.92))
	_txt("楼层 %d" % GameState.floor, 392, 13, 1.15, Color(0.85, 0.85, 0.92))
	_txt("击杀 %d" % GameState.kills, 392, 25, 1.15, Color(0.85, 0.85, 0.92))
	_txt("道具 %d" % GameState.itemsTaken, 392, 37, 1.15, Color(0.85, 0.85, 0.92))
	_txt("种子 %d" % GameState.seed, 392, 49, 1.15, Color(0.72, 0.84, 1.0))
	_txt("连击 %d %s · 协同 %d%s" % [GameState.combo, Depth.grade(),
		Depth.synergy_count(), " · 测试" if bool(GameState.player.get("testMode", false)) else ""],
		672, 48 - combo_pulse * 2.0, 1.2 + combo_pulse * 0.35,
		Color(1.0, 0.84, 0.42).lerp(Color.WHITE, combo_pulse * 0.5))
	_draw_rage_bar()
	_draw_item_list()
	_draw_active_slot()
	_draw_minimap()

func _draw_low_hp() -> void:
	var p: Dictionary = GameState.player
	if p.is_empty() or bool(p.get("dead", false)):
		return
	if float(p["hearts"]) > 1.0:
		return
	var pulse := 0.55 + 0.45 * sin(GameState.time * 5.0)
	var top := float(Config.HUD_H)
	for i in range(5):
		var a := 0.075 * pulse * (1.0 - float(i) / 5.0)
		var w := 3.0 + float(i) * 7.0
		var c := Color(0.62, 0.06, 0.10, a)
		draw_rect(Rect2(0, top, Config.CANVAS_W, w), c)
		draw_rect(Rect2(0, Config.CANVAS_H - w, Config.CANVAS_W, w), c)
		draw_rect(Rect2(0, top, w, Config.CANVAS_H - top), c)
		draw_rect(Rect2(Config.CANVAS_W - w, top, w, Config.CANVAS_H - top), c)

func _draw_rage_bar() -> void:
	var frac := clampf(GameState.rage / Config.RAGE_MAX, 0.0, 1.0)
	draw_rect(Rect2(268, 42, 124, 20), Color(0.45, 0.45, 0.53))
	draw_rect(Rect2(270, 44, 120, 16), Color(0.18, 0.18, 0.24))
	var col := Color(1.0, 0.55, 0.25) if frac < 1.0 else Color(1.0, 0.83, 0.30)
	if frac >= 1.0 and int(floor(GameState.time * 6.0)) % 2 == 0:
		col = Color.WHITE
	draw_rect(Rect2(270, 44, 120 * frac, 16), col)
	var p: Dictionary = GameState.player
	if frac >= 1.0:
		_txt("R " + String(p.get("rageName", "")), 330, 48, 1.2, Color(0.1, 0.08, 0.12), true)
	else:
		_txt("R %d%%" % int(GameState.rage), 330, 48, 1.2, Color(1, 1, 1), true)

func _draw_item_list() -> void:
	var x0 := 522.0
	var y0 := 8.0
	var i := 0
	for id in GameState.itemCounts.keys():
		var count := int(GameState.itemCounts[id])
		var x := x0 + (i % 6) * 22.0
		var y := y0 + int(i / 6) * 22.0
		_icon("itemIcons_" + String(id), x, y, 33, 33)
		if count > 1:
			_txt("x%d" % count, x + 16, y + 14, 1.0, Color(1, 0.91, 0.55))
		i += 1
		if i >= 18:
			break

func _draw_active_slot() -> void:
	var p: Dictionary = GameState.player
	var active: Dictionary = p.get("active", {})
	if active.is_empty():
		_txt("无道具", 880, 30, 1.2, Color(0.5, 0.5, 0.6))
		return
	var def: Dictionary = active["def"]
	_icon("itemIcons_" + String(def["id"]), 894, 6, 33.6, 33.6)
	_txt(String(active["name"]), 880, 30, 1.2, Color(1, 1, 1), true)
	var charge := clampf(float(p.get("activeCharge", 0.0)), 0.0, 1.0)
	draw_rect(Rect2(894, 42, 34, 4), Color(0.15, 0.15, 0.2))
	draw_rect(Rect2(894, 42, 34 * charge, 4),
		Color(0.37, 0.69, 1.0) if charge >= 1.0 else Color(0.55, 0.55, 0.7))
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
	var a := clampf(float(GameState.itemToast["t"]) / 0.5, 0.0, 1.0)
	draw_rect(Rect2(392, 92, 182, 44), Color(0.06, 0.06, 0.10, 0.9 * a))
	_txt(String(GameState.itemToast["name"]), 483, 98, 1.8, Color(1, 0.91, 0.55, a), true)
	_txt(String(GameState.itemToast["desc"]), 483, 118, 1.1, Color(0.9, 0.9, 0.95, a), true)

func _draw_room_toast() -> void:
	if GameState.roomToast.is_empty():
		return
	var a := clampf(float(GameState.roomToast["t"]) / 0.4, 0.0, 1.0)
	draw_rect(Rect2(404, 504, 152, 26), Color(0.05, 0.06, 0.10, 0.80 * a))
	draw_rect(Rect2(404, 504, 152, 2), Color(0.42, 0.72, 1.0, 0.85 * a))
	_outline(String(GameState.roomToast.get("text", "")), 480, 509, 1.4,
		Color(0.82, 0.92, 1.0, a), true)

func _draw_floor_banner() -> void:
	var t := GameState.floorT + 1.8
	if t < -0.3:
		return
	var a := clampf((t + 0.3) / 0.5, 0.0, 1.0)
	var slide := clampf(t / 0.8, 0.0, 1.0)
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0, 0, 0, 0.55 * a))
	var ty := 270.0 + (1.0 - slide) * 40.0
	var theme := String(Config.FLOOR_NAMES.get(GameState.floor, "地牢"))
	_outline(theme, 480, ty - 44, 3.0, Color(1, 0.84, 0.42, a), true)
	_outline("第 %d 层" % GameState.floor, 480, ty, 5.0, Color(1, 1, 1, a), true)

func _draw_pause() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.031, 0.031, 0.055, 0.7))
	_outline("已暂停", 480, 210, 5.0, Color(1, 1, 1), true)
	_txt("种子 %d" % GameState.seed, 480, 266, 1.8, Color(0.72, 0.84, 1.0), true)
	_txt("P/ESC 继续", 480, 300, 2.0, Color(0.8, 0.8, 0.9), true)
	_txt("Q 返回角色选择", 480, 334, 1.8, Color(1, 0.84, 0.42), true)
	_txt("C 复制种子文本", 480, 364, 1.6, Color(0.75, 0.85, 1.0), true)

func _draw_death() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.078, 0.024, 0.039, 0.86))
	_outline("啊哦！", 480, 150, 6.0, Color(1, 0.55, 0.62), true)
	var p: Dictionary = GameState.player
	_txt("%s没能逃出诅咒地牢" % String(p.get("name", "")), 480, 220, 2.0, Color(1, 1, 1), true)
	_outline("楼层 %d" % GameState.floor, 480, 372, 2.0, Color(1, 1, 1), true)
	_txt("击杀 %d" % GameState.kills, 480, 396, 2.0, Color(1, 1, 1), true)
	_txt("道具 %d" % GameState.itemsTaken, 480, 420, 2.0, Color(1, 1, 1), true)
	_txt("种子 %d" % GameState.seed, 480, 444, 1.8, Color(0.72, 0.84, 1.0), true)
	if int(floor(GameState.time * 2.0)) % 2 == 0:
		_txt("按回车再来一局", 480, 480, 1.8, Color(1, 0.84, 0.42), true)
	_txt("C 复制种子 · Q 返回角色选择", 480, 508, 1.4, Color(0.8, 0.8, 0.9), true)

func _draw_win() -> void:
	draw_rect(Rect2(0, 0, Config.CANVAS_W, Config.CANVAS_H), Color(0.031, 0.055, 0.039, 0.82))
	_outline("通 关 ！", 480, 130, 7.0, Color(0.62, 0.94, 0.42), true)
	var p: Dictionary = GameState.player
	_txt("%s逃出了诅咒地牢" % String(p.get("name", "")), 480, 200, 2.0, Color(1, 1, 1), true)
	_txt("抵达楼层 %d" % GameState.floor, 480, 280, 2.0, Color(1, 1, 1), true)
	_txt("击杀数 %d" % GameState.kills, 480, 312, 2.0, Color(1, 1, 1), true)
	_txt("获得道具 %d" % GameState.itemsTaken, 480, 344, 2.0, Color(1, 1, 1), true)
	_txt("用时 %d 秒" % int(GameState.runTimer), 480, 376, 2.0, Color(1, 1, 1), true)
	_txt("种子 %d" % GameState.seed, 480, 404, 1.8, Color(0.72, 0.84, 1.0), true)
	if int(floor(GameState.time * 2.0)) % 2 == 0:
		_txt("按 回车 / R / 空格 再来一局", 480, 460, 1.8, Color(1, 0.84, 0.42), true)
	_txt("C 复制种子 · Q 返回角色选择", 480, 498, 1.5, Color(0.8, 0.8, 0.9), true)

func _draw_title() -> void:
	# 棋盘背景
	for y in range(0, Config.CANVAS_H, 48):
		for x in range(0, Config.CANVAS_W, 48):
			var c := Color(0.09, 0.09, 0.14) if (int(x / 48) + int(y / 48)) % 2 == 0 else Color(0.07, 0.07, 0.11)
			draw_rect(Rect2(x, y, 48, 48), c)
	_outline("朵朵的结合", 480, 58, 7.0, Color(1, 0.62, 0.70), true)
	_txt("选择你的角色", 480, 108, 2.0, Color(0.85, 0.85, 0.92), true)
	# 角色轮播：中心最大，两侧缩小并半透明
	var center := GameState.selChar
	var order: Array = []
	for k in range(-1, 2):
		var idx := int(posmod(center + k, Characters.count()))
		order.append({"idx": idx, "d": absf(float(k)), "signed": k})
	order.sort_custom(func(a, b): return a["d"] > b["d"])
	for item in order:
		var idx: int = item["idx"]
		var d: float = item["d"]
		var c: Dictionary = Characters.by_index(idx)
		var key := "heroDuoduo"
		if String(c["id"]) == "landou":
			key = "heroLandou"
		elif String(c["id"]) == "juanjuan":
			key = "heroJuanjuan"
		var tex := SpriteFactory.tex(key + "_0")
		if tex == null:
			continue
		var sc := 3.2 + 1.8 * (1.0 - d)
		var w := tex.get_width() * sc
		var h := tex.get_height() * sc
		var px := 480.0 + float(item["signed"]) * 236.0
		var alpha := 0.4 + 0.6 * (1.0 - d)
		draw_texture_rect(tex, Rect2(px - w * 0.5, 226.0 - h, w, h), false,
			Color(1, 1, 1, alpha))
	_outline("<", 34, 216, 4.0, Color(1, 0.84, 0.42), true)
	_outline(">", 926, 216, 4.0, Color(1, 0.84, 0.42), true)
	# 详情面板
	var sel: Dictionary = Characters.by_index(center)
	draw_rect(Rect2(170, 322, 620, 100), Color(0.05, 0.05, 0.09, 0.85))
	_txt(String(sel["name"]), 480, 330, 3.2, Color(String(sel["color"])), true)
	_txt("大招 · " + String(sel["rageName"]), 480, 366, 1.8, Color(1, 0.84, 0.42), true)
	_txt("生命 %d  伤害 %.1f  射速 %.2f  移速 %d" % [
		int(sel["maxHearts"]), float(sel["damage"]), float(sel["fireCd"]), int(sel["moveSpeed"])],
		480, 394, 1.4, Color(0.85, 0.85, 0.92), true)
	_txt(String(sel["rageDesc"]), 480, 428, 1.5, Color(0.75, 0.75, 0.85), true)
	var lines := [
		"WASD 移动 · 方向键 8 向射击",
		"R 怒气大招 · 空格 主动道具",
		"B 放炸弹 · E 开箱 · P/ESC 暂停 · Q 换角色",
		"M 静音 · T 音乐 · X 测试模式",
		"回车 / 空格 开始游戏",
	]
	for i in range(lines.size()):
		_txt(lines[i], 480, Config.CANVAS_H - 86 + i * 17, 1.3,
			Color(0.65, 0.65, 0.75), true)
