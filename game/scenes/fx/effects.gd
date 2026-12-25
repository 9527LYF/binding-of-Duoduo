extends Node
## 粒子 / 飘字 / 冲击波 / 震屏；数据存放在 GameState，由 WorldView 绘制。
## 数据直接存放在 GameState 的 parts / floatingTexts 中，由 WorldView 绘制。

func _particle_cap() -> int:
	match SettingsStore.quality_level():
		0:
			return mini(Config.PARTICLE_CAP, 150)
		1:
			return mini(Config.PARTICLE_CAP, 300)
	return Config.PARTICLE_CAP

func spawn_particle(x: float, y: float, vx: float, vy: float, life: float,
		color: Color, size: float, grav: float = 0.0) -> void:
	var parts: Array = GameState.parts
	if parts.size() >= _particle_cap():
		return
	parts.append({
		"x": x, "y": y, "vx": vx, "vy": vy,
		"life": life, "max": life, "color": color,
		"size": size, "grav": grav, "glow": _is_glow(color), "kind": "box",
	})

func _is_glow(c: Color) -> bool:
	return c.r * 0.3 + c.g * 0.6 + c.b * 0.1 > 0.647

func burst(x: float, y: float, color: Color, count: int, speed: float) -> void:
	for i in range(count):
		var a := TAU * float(i) / float(count)
		spawn_particle(x, y, cos(a) * speed, sin(a) * speed,
			0.36, color, 2.0, 0.0)

func blood_splash(x: float, y: float, color: Color = Color(0.949, 0.553, 0.690),
		count: int = 6, speed: float = 60.0) -> void:
	for i in range(count):
		var a := Rng.randf("presentation") * TAU
		var s := speed * (0.4 + Rng.randf("presentation") * 0.8)
		spawn_particle(x, y, cos(a) * s, sin(a) * s,
			0.42, color, 2.0, 60.0)

func spark_hit(x: float, y: float) -> void:
	for i in range(5):
		var a := Rng.randf("presentation") * TAU
		var s := 40.0 + Rng.randf("presentation") * 70.0
		spawn_particle(x, y, cos(a) * s, sin(a) * s, 0.22,
			Color(1.0, 0.94, 0.72), 1.6, 0.0)

func mud_splash(x: float, y: float) -> void:
	for i in range(8):
		var a := Rng.randf("presentation") * TAU
		var s := 30.0 + Rng.randf("presentation") * 60.0
		spawn_particle(x, y, cos(a) * s, sin(a) * s - 40.0,
			0.5, Color(0.55, 0.40, 0.24), 2.0, 260.0)

func sparkle_pickup(x: float, y: float) -> void:
	var n := 12 if SettingsStore.quality_level() <= 0 else 16
	for i in range(n):
		var a := TAU * float(i) / float(n) + 0.2
		var sp := 44.0 + float(i % 3) * 14.0
		var col := Color(1.0, 0.84, 0.42) if i % 2 == 0 else Color(1.0, 0.96, 0.78)
		spawn_particle(x, y, cos(a) * sp, sin(a) * sp - 8.0,
			0.38 + float(i % 2) * 0.08, col, 1.5 + float(i % 2) * 0.5, 0.0)
	ring_wave(x, y, Color(1.0, 0.88, 0.52, 0.6))

func puff(x: float, y: float) -> void:
	for i in range(5):
		var a := Rng.randf("presentation") * TAU
		spawn_particle(x, y, cos(a) * 34.0, sin(a) * 34.0,
			0.34, Color(0.85, 0.85, 0.9), 2.2, 0.0)

func tear_trail(x: float, y: float, color: Color = Color(0.6, 0.85, 1.0)) -> void:
	if not Config.QUALITY_ENABLED:
		return
	if GameState.trail_count >= Config.QUALITY_TRAIL_CAP:
		return
	GameState.parts.append({
		"x": x, "y": y, "vx": 0.0, "vy": 0.0,
		"life": 0.14, "max": 0.14, "color": color,
		"size": 2.4, "grav": 0.0, "glow": true, "kind": "glow",
	})
	GameState.trail_count += 1

## 纯表现判定也走独立 presentation 流，不消耗任何玩法流。
func roll_hit_impact() -> bool:
	return Rng.randf("presentation") < 0.12

func hit_impact(x: float, y: float, color: Color = Color(1.0, 0.94, 0.72)) -> void:
	if not Config.QUALITY_ENABLED:
		return
	ring_wave(x, y, color)
	burst(x, y, color, 5, 95.0)

## ---- 手感包：纯表现反馈（只走 presentation 流，不写玩家字典、不进 digest） ----

func _append_fx(part: Dictionary) -> bool:
	if GameState.parts.size() >= Config.PARTICLE_CAP:
		return false
	GameState.parts.append(part)
	return true

## 射击瞬间：枪口星芒 + 少量烟雾 + 角色后坐。后坐只存在 GameState.fx，由 WorldView 读取。
## tint 为角色主色，用于区分三名角色的枪口光；纯表现。
func shot_kick(x: float, y: float, ang: float, tint: Color = Color(1.0, 0.94, 0.72)) -> void:
	if not Config.QUALITY_ENABLED:
		return
	GameState.fx["recoil"] = 1.0
	GameState.fx["recoilAng"] = ang
	var mx := x + cos(ang) * 13.0
	var my := y - 3.0 + sin(ang) * 13.0
	_append_fx({
		"x": mx, "y": my, "vx": 0.0, "vy": 0.0,
		"life": 0.065, "max": 0.065, "color": tint,
		"size": 6.0, "grav": 0.0, "glow": true, "kind": "muzzle", "ang": ang,
	})
	for i in range(2):
		var a := ang + Rng.frnd("presentation", -0.5, 0.5)
		var s := Rng.frnd("presentation", 12.0, 26.0)
		spawn_particle(mx, my, cos(a) * s, sin(a) * s - 8.0,
			0.24, Color(0.72, 0.70, 0.66), 1.4, -18.0)

## 命中：沿弹道反方向喷出方向性火花，替代原先四散的圆点。
func hit_spark(x: float, y: float, ang: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	for i in range(7):
		var a := ang + PI + Rng.frnd("presentation", -0.85, 0.85)
		var s := Rng.frnd("presentation", 90.0, 190.0)
		spawn_particle(x, y, cos(a) * s, sin(a) * s,
			0.18, Color(1.0, 0.92, 0.62), 1.5, 120.0)
	for i in range(3):
		var a := ang + PI + Rng.frnd("presentation", -0.35, 0.35)
		spawn_particle(x, y, cos(a) * 210.0, sin(a) * 210.0,
			0.12, Color(1.0, 1.0, 0.95), 1.0, 0.0)

## 击杀：碎片 + 冲击环 + 短促烟尘；死亡动画由 WorldView 按 deadAt 播放。
func death_burst(x: float, y: float, color: Color = Color(0.95, 0.60, 0.72)) -> void:
	if not Config.QUALITY_ENABLED:
		return
	ring_wave(x, y, Color(1.0, 0.82, 0.42))
	var ql := SettingsStore.quality_level()
	if ql >= 1:
		ring_wave(x, y, Color(color.r, color.g, color.b, 0.75))
	var n := 9 if ql <= 0 else (13 if ql == 1 else 18)
	for i in range(n):
		var a := Rng.randf("presentation") * TAU
		var s := Rng.frnd("presentation", 40.0, 145.0)
		var pc := color if i % 3 != 0 else Color(1.0, 0.94, 0.78)
		spawn_particle(x, y, cos(a) * s, sin(a) * s - 20.0,
			0.32 + float(i % 3) * 0.05, pc, 1.8 + float(i % 2) * 0.7, 220.0)
	# 中心爆点光
	_append_fx({
		"x": x, "y": y, "vx": 0.0, "vy": 0.0, "life": 0.16, "max": 0.16,
		"color": color, "size": 7.0 if ql >= 1 else 5.0, "grav": 0.0,
		"glow": true, "kind": "glow",
	})
	puff(x, y)

## 泪弹撞墙：留下 2 秒左右的湿痕，并溅出几滴反方向水珠。
func wall_splat(x: float, y: float, ang: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	_append_fx({
		"x": x, "y": y, "vx": 0.0, "vy": 0.0,
		"life": 2.4, "max": 2.4, "color": Color(0.52, 0.76, 1.0),
		"size": Rng.frnd("presentation", 3.0, 5.0), "grav": 0.0,
		"glow": false, "kind": "decal", "seed": Rng.frnd("presentation", 0.0, 1.0),
	})
	for i in range(4):
		var a := ang + PI + Rng.frnd("presentation", -0.7, 0.7)
		var s := Rng.frnd("presentation", 30.0, 80.0)
		spawn_particle(x, y, cos(a) * s, sin(a) * s,
			0.26, Color(0.60, 0.82, 1.0), 1.4, 160.0)

## 脚步：移动时在脚下扬起很淡的尘土，让位移有“接触感”。
func step_dust(x: float, y: float, dir_x: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	var theme := Floors.theme_for(GameState.floor)
	var dust_col := Color(0.62, 0.58, 0.52)
	if theme == 2:
		dust_col = Color(0.80, 0.90, 0.98)
	elif theme == 3:
		dust_col = Color(0.95, 0.55, 0.28)
	for i in range(2 if SettingsStore.quality_level() >= 1 else 1):
		var a := Rng.frnd("presentation", -0.6, 0.6)
		_append_fx({
			"x": x - dir_x * 3.0, "y": y + 1.0,
			"vx": -dir_x * Rng.frnd("presentation", 8.0, 22.0) + cos(a) * 6.0,
			"vy": -6.0 - Rng.frnd("presentation", 0.0, 8.0),
			"life": 0.30, "max": 0.30, "color": dust_col,
			"size": 1.6, "grav": 20.0, "glow": theme == 3, "kind": "dust",
		})


## ---- 房间节奏 / Boss 演出（由 WorldView 在事件回调里触发，仍只走 presentation 流） ----

## 进入房间时门口扬起一圈尘土。
func entry_dust(x: float, y: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	for i in range(6):
		var a := Rng.frnd("presentation", 0.0, TAU)
		var s := Rng.frnd("presentation", 10.0, 34.0)
		_append_fx({
			"x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s * 0.5 - 6.0,
			"life": 0.42, "max": 0.42, "color": Color(0.66, 0.62, 0.56),
			"size": 1.8, "grav": -8.0, "glow": false, "kind": "dust",
		})

## 清房：两道扩散环 + 金色微粒从房间中央散开。
func room_clear_burst(cx: float, cy: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	_wide_ring(cx, cy, Color(0.96, 0.84, 0.46), 24.0, 0.62)
	_wide_ring(cx, cy, Color(0.58, 1.0, 0.74), 14.0, 0.48)
	for i in range(18):
		var a := Rng.frnd("presentation", 0.0, TAU)
		var r := Rng.frnd("presentation", 20.0, 150.0)
		_append_fx({
			"x": cx + cos(a) * r, "y": cy + sin(a) * r * 0.55,
			"vx": cos(a) * 10.0, "vy": -Rng.frnd("presentation", 16.0, 46.0),
			"life": Rng.frnd("presentation", 0.55, 0.95),
			"max": 0.95, "color": Color(1.0, 0.88, 0.50),
			"size": 1.6, "grav": -10.0, "glow": true, "kind": "box",
		})

## Boss 入场：地面震环 + 红金火花。
func boss_entrance_burst(x: float, y: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	_wide_ring(x, y, Color(1.0, 0.42, 0.34), 30.0, 0.78)
	for i in range(16):
		var a := Rng.frnd("presentation", 0.0, TAU)
		var s := Rng.frnd("presentation", 40.0, 120.0)
		spawn_particle(x, y, cos(a) * s, sin(a) * s * 0.6 - 20.0,
			0.5, Color(1.0, 0.58, 0.36), 2.0, 80.0)

## Boss 阶段转换：双层红金冲击环 + 更多火花。
func boss_phase_burst(x: float, y: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	_wide_ring(x, y, Color(1.0, 0.36, 0.30), 26.0, 0.7)
	_wide_ring(x, y, Color(1.0, 0.82, 0.42), 14.0, 0.5)
	for i in range(20):
		var a := Rng.frnd("presentation", 0.0, TAU)
		var s := Rng.frnd("presentation", 50.0, 150.0)
		spawn_particle(x, y, cos(a) * s, sin(a) * s - 18.0,
			0.52, Color(1.0, 0.66, 0.34), 2.2, 140.0)

## Boss 击破：多层爆裂 + 金色碎片 + 烟尘。
func boss_death_burst(x: float, y: float) -> void:
	if not Config.QUALITY_ENABLED:
		return
	_wide_ring(x, y, Color(1.0, 0.86, 0.44), 34.0, 0.9)
	_wide_ring(x, y, Color(1.0, 0.44, 0.36), 20.0, 0.7)
	_wide_ring(x, y, Color(0.62, 0.88, 1.0), 12.0, 0.55)
	for i in range(28):
		var a := Rng.frnd("presentation", 0.0, TAU)
		var s := Rng.frnd("presentation", 50.0, 190.0)
		var col := Color(1.0, 0.88, 0.52) if i % 3 != 0 else Color(1.0, 0.56, 0.50)
		spawn_particle(x, y, cos(a) * s, sin(a) * s - 30.0,
			0.75, col, 2.4, 180.0)
	for i in range(8):
		var a := Rng.frnd("presentation", 0.0, TAU)
		var s := Rng.frnd("presentation", 20.0, 90.0)
		spawn_particle(x, y, cos(a) * s, sin(a) * s - 10.0,
			0.9, Color(0.34, 0.28, 0.30), 3.0, -14.0)

func _wide_ring(x: float, y: float, color: Color, size: float, life: float) -> void:
	_append_fx({
		"x": x, "y": y, "vx": 0.0, "vy": 0.0,
		"life": life, "max": life, "color": color,
		"size": size, "grav": 0.0, "glow": true, "kind": "ring_wide",
	})


func ring_wave(x: float, y: float, color: Color = Color(1.0, 0.83, 0.30)) -> void:
	GameState.parts.append({
		"x": x, "y": y, "vx": 0.0, "vy": 0.0,
		"life": 0.4, "max": 0.4, "color": color,
		"size": 14.0, "grav": 0.0, "glow": true, "kind": "ring",
	})

func lightning_strike(x: float, y: float) -> void:
	GameState.parts.append({
		"x": x, "y": y - 80.0, "vx": 0.0, "vy": 0.0,
		"life": 0.3, "max": 0.3, "color": Color(0.63, 0.82, 1.0),
		"size": 80.0, "grav": 0.0, "glow": true, "kind": "bolt",
	})
	burst(x, y, Color(1.0, 0.95, 0.6), 14, 90.0)
	ring_wave(x, y)

func world_text(x: float, y: float, text: String, big: bool = false,
		color: Color = Color(1.0, 1.0, 1.0)) -> void:
	GameState.floatingTexts.append({
		"x": x, "y": y, "text": text, "t": 0.0, "big": big, "color": color,
	})

func update(dt: float) -> void:
	# 纯表现后坐衰减：不参与玩法，也不写玩家字典。
	if GameState.fx.has("recoil"):
		var recoil := maxf(0.0, float(GameState.fx["recoil"]) - dt * 14.0)
		if recoil <= 0.0:
			GameState.fx.erase("recoil")
			GameState.fx.erase("recoilAng")
		else:
			GameState.fx["recoil"] = recoil
	var parts: Array = GameState.parts
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		p["life"] = float(p["life"]) - dt
		if float(p["life"]) <= 0.0:
			if String(p.get("kind", "")) == "glow":
				GameState.trail_count = maxi(0, GameState.trail_count - 1)
			parts.remove_at(i)
			continue
		p["x"] = float(p["x"]) + float(p["vx"]) * dt
		p["y"] = float(p["y"]) + float(p["vy"]) * dt
		p["vy"] = float(p["vy"]) + float(p["grav"]) * dt
	var texts: Array = GameState.floatingTexts
	for i in range(texts.size() - 1, -1, -1):
		var f: Dictionary = texts[i]
		f["t"] = float(f["t"]) + dt
		f["y"] = float(f["y"]) - 18.0 * dt
		if float(f["t"]) > 1.1:
			texts.remove_at(i)
