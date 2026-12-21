extends Node
## 粒子 / 飘字 / 冲击波 / 震屏；数据存放在 GameState，由 WorldView 绘制。
## 数据直接存放在 GameState 的 parts / floatingTexts 中，由 WorldView 绘制。

func spawn_particle(x: float, y: float, vx: float, vy: float, life: float,
		color: Color, size: float, grav: float = 0.0) -> void:
	var parts: Array = GameState.parts
	if parts.size() >= Config.PARTICLE_CAP:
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
	for i in range(12):
		var a := TAU * float(i) / 12.0
		spawn_particle(x, y, cos(a) * 55.0, sin(a) * 55.0,
			0.4, Color(1.0, 0.84, 0.42), 1.6, 0.0)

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
