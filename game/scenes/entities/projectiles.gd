class_name ProjectileSystem
## 玩家泪弹与敌方弹幕的移动、碰撞与生命周期。

## 单发泪弹伤害预览（不含暴击/随机）：与 fire_tear 使用同一公式，
## 供 HUD 左侧属性面板与暂停构筑页显示实时伤害（含魂棱镜/守财奴/血怒/狂暴/套装/动态倍率）。
static func tear_damage_preview(p: Dictionary) -> float:
	var dino := bool(p.get("dino", false))
	var glutton := float(p.get("gluttonT", 0.0)) > 0.0
	var frenzy := float(p.get("frenzyT", 0.0)) > 0.0
	var soul_bonus := minf(6.0, floor(float(p.get("soulHp", 0)) / 2.0)) * float(p.get("soulDmgPerHeart", 0.0))
	var dmg_mul := (1.25 if frenzy else 1.0) * (1.0 + soul_bonus)
	var dyn_add := 0.0
	if (p.get("owned", {}) as Dictionary).has("miser") and float(p.get("coinDmgCap", 0.0)) > 0.0:
		dyn_add = minf(floorf(float(p.get("coins", 0)) / 10.0) * 0.12, float(p.get("coinDmgCap", 0.0)))
	var dyn_mul := 1.0
	if (p.get("owned", {}) as Dictionary).has("berserk") and int(p.get("redHp", 0)) < int(p.get("redContainers", 0)):
		dyn_mul = float(p.get("lowHpDmgMul", 1.25))
	var base_dmg := maxf(0.0, float(p.get("damage", 1.0)) + dyn_add) * dyn_mul
	return base_dmg * (2.0 if dino else 1.0) * dmg_mul 		* (1.2 if glutton else 1.0) * float(p.get("synDmgMult", 1.0))

static func tear_count_preview(p: Dictionary) -> int:
	var dino := bool(p.get("dino", false))
	var haste := Synergies.has_syn(p, "supernova") and float(p.get("novaHasteT", 0.0)) > 0.0
	return int(p.get("multishot", 1)) + (1 if dino else 0) + (1 if haste else 0)

## 当前实际射击间隔（秒）：基础 fireCd × 恐龙/超新星/暴食/狂暴/疾风糖等动态倍率。
static func tear_interval_preview(p: Dictionary) -> float:
	var dino := bool(p.get("dino", false))
	var haste := Synergies.has_syn(p, "supernova") and float(p.get("novaHasteT", 0.0)) > 0.0
	var glutton := float(p.get("gluttonT", 0.0)) > 0.0
	var frenzy := float(p.get("frenzyT", 0.0)) > 0.0
	var iv := float(p.get("fireCd", 0.42)) * (0.5 if dino else (0.5 if haste else 1.0)) * (0.8 if glutton else 1.0) \
		* (0.5 if frenzy else 1.0) * (0.74 if float(p.get("hasteT", 0.0)) > 0.0 else 1.0)
	return maxf(0.01, iv)

static func fire_tear(p: Dictionary) -> void:
	var dino := bool(p.get("dino", false))
	var count: int = tear_count_preview(p)
	var spread := 0.16 * float(p.get("spreadMul", 1.0))
	var spd := float(p["shotSpeed"]) * (1.0 + Rng.frnd("combat", -0.03, 0.03))
	var base_ang := float(p["aimAngle"])
	var extra_bounces := (1 if bool(p.get("setSticky", false)) else 0)
	var size_bonus := float(p.get("tearSizeBonus", 0.0))
	var shot_dmg := tear_damage_preview(p)
	for i in range(count):
		var off := (float(i) - float(count - 1) * 0.5) * spread
		var ang := base_ang + off
		GameState.tears.append({
			"id": GameState.next_id(),
			"x": float(p["x"]) + cos(base_ang) * 12.0,
			"y": float(p["y"]) + sin(base_ang) * 12.0,
			"vx": cos(ang) * spd, "vy": sin(ang) * spd,
			"r": (8.0 if dino else 5.0) + size_bonus,
			"dmg": shot_dmg,
			"life": float(p["range"]),
			"homing": bool(p["homing"]), "pierce": bool(p["pierce"]),
			"hit": {}, "dead": false, "spark": false,
			"bounce": bool(p["bounce"]),
			"bounces": (3 if bool(p["bounce"]) else 0) + int(p.get("synBounces", 0)) + extra_bounces + int(p.get("startBounces", 0)),
			"explosive": bool(p["explosive"]),
			"splitOnBounce": Synergies.has_syn(p, "mirror"), "splitDone": false,
			"trailT": 0.0,
		})
	p["fireT"] = tear_interval_preview(p)
	var tint: Color = Config.HERO_ACCENTS.get(String(p["id"]), Color(1.0, 0.94, 0.72))
	Effects.shot_kick(float(p["x"]), float(p["y"]), base_ang, tint)
	GameState.add_shake(0.8)
	AudioDirector.shoot()
	BuildResolver.dispatch(p, "on_shoot", {"count": count})

static func fire_enemy_bullet(x: float, y: float, ang: float, spd: float, kind: int = 0) -> void:
	GameState.bullets.append({
		"id": GameState.next_id(), "x": x, "y": y, "r": 4.0,
		"vx": cos(ang) * spd, "vy": sin(ang) * spd,
		"life": 3.2, "dead": false, "kind": kind,
	})

static func update(dt: float) -> void:
	_update_tears(dt)
	_update_bullets(dt)

static func _update_tears(dt: float) -> void:
	var room: Dictionary = GameState.room
	var tears: Array = GameState.tears
	for i in range(tears.size() - 1, -1, -1):
		var t: Dictionary = tears[i]
		if bool(t["dead"]):
			tears.remove_at(i)
			continue
		if bool(t["homing"]):
			var best: Dictionary = {}
			var best_d := 200.0
			for e in GameState.enemies:
				if e.get("dead", false):
					continue
				var d := Rng.dist(t["x"], t["y"], e["x"], e["y"])
				if d < best_d:
					best_d = d
					best = e
			if not best.is_empty():
				var want := Rng.ang_to(t["x"], t["y"], best["x"], best["y"])
				var cur := atan2(float(t["vy"]), float(t["vx"]))
				var diff := wrapf(want - cur, -PI, PI)
				cur += clampf(diff, -4.0 * dt, 4.0 * dt)
				var spd := Vector2(t["vx"], t["vy"]).length()
				t["vx"] = cos(cur) * spd
				t["vy"] = sin(cur) * spd
		t["life"] = float(t["life"]) - dt
		if float(t["life"]) <= 0.0:
			t["dead"] = true
			continue
		var nx := float(t["x"]) + float(t["vx"]) * dt
		var ny := float(t["y"]) + float(t["vy"]) * dt
		var probe := float(t["r"]) + 2.0
		var solid_x := DungeonGenerator.point_hits_solid(room, nx + probe * signf(float(t["vx"])), float(t["y"]))
		var solid_y := DungeonGenerator.point_hits_solid(room, float(t["x"]), ny + probe * signf(float(t["vy"])))
		var solid_here := DungeonGenerator.point_hits_solid(room, nx, ny)
		if solid_here or solid_x or solid_y:
			if int(t["bounces"]) > 0:
				if solid_x:
					t["vx"] = -float(t["vx"])
				if solid_y:
					t["vy"] = -float(t["vy"])
				if not solid_x and not solid_y:
					t["vx"] = -float(t["vx"])
					t["vy"] = -float(t["vy"])
				t["bounces"] = int(t["bounces"]) - 1
				t["dmg"] = float(t["dmg"]) * float(GameState.player.get("ricochetMul", 1.0))
				t["life"] = float(t["life"]) - 0.04
				t["x"] = float(t["x"]) + float(t["vx"]) * dt * 2.0
				t["y"] = float(t["y"]) + float(t["vy"]) * dt * 2.0
				Effects.spark_hit(t["x"], t["y"])
				AudioDirector.bounce()
				if bool(t.get("splitOnBounce", false)) and not bool(t.get("splitDone", false)):
					t["splitDone"] = true
					var spd2 := Vector2(t["vx"], t["vy"]).length()
					var a0 := atan2(float(t["vy"]), float(t["vx"]))
					for so in [-0.6, 0.6]:
						var a2 := a0 + float(so)
						tears.append({
							"id": GameState.next_id(), "x": t["x"], "y": t["y"],
							"vx": cos(a2) * spd2, "vy": sin(a2) * spd2,
							"r": float(t["r"]) * 0.8, "dmg": float(t["dmg"]) * 0.55,
							"life": 0.6, "homing": false, "pierce": false,
							"hit": {}, "dead": false, "spark": false,
							"bounce": false, "bounces": 0, "explosive": false,
							"splitOnBounce": false, "splitDone": true, "trailT": 0.0,
						})
				continue
			t["dead"] = true
			t["spark"] = true
			var wall_ang := atan2(float(t["vy"]), float(t["vx"]))
			Effects.wall_splat(float(t["x"]), float(t["y"]), wall_ang)
			AudioDirector.wall_splat()
			continue
		t["x"] = nx
		t["y"] = ny
		if Config.QUALITY_ENABLED:
			t["trailT"] = float(t.get("trailT", 0.0)) - dt
			if float(t["trailT"]) <= 0.0:
				t["trailT"] = Config.QUALITY_TRAIL_GAP
				Effects.tear_trail(nx, ny)
		for e in GameState.enemies:
			if e.get("dead", false):
				continue
			if t["hit"].has(int(e["id"])):
				continue
			if Rng.dist(t["x"], t["y"], e["x"], e["y"]) - float(e["r"]) < float(t["r"]):
				t["hit"][int(e["id"])] = true
				var ang := atan2(float(t["vy"]), float(t["vx"]))
				var pl: Dictionary = GameState.player
				var hit_dmg := float(t["dmg"])
				var crit_chance := float(pl.get("critChance", 0.0))
				if crit_chance > 0.0 and Rng.chance("combat", crit_chance):
					hit_dmg *= float(pl.get("critMul", 2.0))
					Effects.world_text(float(e["x"]), float(e["y"]) - float(e.get("r", 0.0)) - 12.0,
						"暴击", true, Color(1.0, 0.86, 0.36))
				Combat.hit_enemy(e, hit_dmg, ang, bool(t["pierce"]))
				if not bool(e.get("dead", false)):
					var slow_t := float(pl.get("tearSlow", 0.0))
					if slow_t > 0.0:
						e["slow"] = maxf(float(e.get("slow", 0.0)), slow_t)
					var burn_t := float(pl.get("burnTime", 0.0))
					if burn_t > 0.0:
						e["burnT"] = maxf(float(e.get("burnT", 0.0)), burn_t)
						e["burnRate"] = maxf(float(e.get("burnRate", 0.0)), 4.0 / 3.0)
				var gild := float(pl.get("gildChance", 0.0))
				if gild > 0.0 and Rng.chance("loot", gild):
					Combat.spawn_pickup("coin", float(e["x"]) + Rng.rnd("loot", -6.0, 6.0),
						float(e["y"]) + Rng.rnd("loot", -6.0, 6.0))
				if bool(t["explosive"]):
					AudioDirector.boom()
					Effects.burst(t["x"], t["y"], Color(1.0, 0.72, 0.30), 10, 90.0)
					var blast_r := 42.0 * float(pl.get("blastRadiusMul", 1.0))
					var blast_mul := 0.7 * float(pl.get("blastDmgMul", 1.0))
					for o in GameState.enemies:
						if o.get("dead", false) or int(o["id"]) == int(e["id"]):
							continue
						if Rng.dist(t["x"], t["y"], o["x"], o["y"]) < blast_r + float(o["r"]):
							Combat.hit_enemy(o, hit_dmg * blast_mul, ang, false)
				# 溅射水珠：命中时对周围敌人溅射
				if float(pl.get("splashRadius", 0.0)) > 0.0 and not bool(t.get("splashChild", false)):
					var sr := float(pl["splashRadius"])
					var sm := float(pl.get("splashMul", 0.3))
					for o2 in GameState.enemies:
						if o2.get("dead", false) or int(o2["id"]) == int(e["id"]):
							continue
						if Rng.dist(t["x"], t["y"], o2["x"], o2["y"]) < sr + float(o2["r"]):
							Combat.hit_enemy(o2, hit_dmg * sm, ang, false)
				# 回声铃：概率弹出一发追踪回声泪弹
				if float(pl.get("echoChance", 0.0)) > 0.0 and not bool(t.get("echoChild", false)):
					if Rng.chance("combat", float(pl["echoChance"])):
						var tgt: Dictionary = {}
						var best_d2 := 99999.0
						for o3 in GameState.enemies:
							if o3.get("dead", false) or int(o3["id"]) == int(e["id"]):
								continue
							var d3 := Rng.dist(t["x"], t["y"], o3["x"], o3["y"])
							if d3 < best_d2:
								best_d2 = d3
								tgt = o3
						var ea := ang + 0.9
						if not tgt.is_empty():
							ea = Rng.ang_to(t["x"], t["y"], tgt["x"], tgt["y"])
						var espd := 240.0
						tears.append({
							"id": GameState.next_id(), "x": t["x"], "y": t["y"],
							"vx": cos(ea) * espd, "vy": sin(ea) * espd, "r": 4.2,
							"dmg": hit_dmg * float(pl.get("echoDmg", 0.5)),
							"life": 0.55, "homing": not tgt.is_empty(), "pierce": false,
							"hit": {}, "dead": false, "spark": false, "bounce": false, "bounces": 0,
							"explosive": false, "splitOnBounce": false, "splitDone": true,
							"trailT": 0.0, "echoChild": true, "splashChild": true,
						})
				if not bool(t["pierce"]):
					t["dead"] = true
					break
		# 清理已标记死亡的泪弹
		if bool(t["dead"]):
			tears.remove_at(i)

static func _update_bullets(dt: float) -> void:
	var room: Dictionary = GameState.room
	var p: Dictionary = GameState.player
	var bullets: Array = GameState.bullets
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		if bool(b["dead"]):
			bullets.remove_at(i)
			continue
		b["life"] = float(b["life"]) - dt
		if float(b["life"]) <= 0.0:
			b["dead"] = true
			continue
		b["x"] = float(b["x"]) + float(b["vx"]) * dt
		b["y"] = float(b["y"]) + float(b["vy"]) * dt
		if DungeonGenerator.point_hits_solid(room, b["x"], b["y"]):
			b["dead"] = true
			continue
		if float(p.get("invincible", 0.0)) > 0.0:
			continue
		if Rng.dist(b["x"], b["y"], p["x"], p["y"]) < float(b["r"]) + float(p["r"]):
			Combat.hurt_player(1, atan2(float(b["vy"]), float(b["vx"])))
			b["dead"] = true
