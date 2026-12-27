class_name ItemEffects
## 道具效果与主动道具的装备、使用和冷却（P3-S）。
## 被动/协同数值全部由 BuildResolver.resolve(p) 统一计算；这里只负责“获得/装备/主动使用”的有状态部分。

static func apply_item(p: Dictionary, def: Dictionary, silent: bool = false) -> void:
	var id: String = String(def.get("id", ""))
	if id == "fallback":
		p["coins"] = int(p.get("coins", 0)) + 3
		p["bombs"] = int(p.get("bombs", 0)) + 1
		if not silent:
			GameState.add_toast(String(def.get("cn", "余烬")), String(def.get("desc", "")))
			AudioDirector.pickup()
		return
	if String(def.get("kind", "")) == "consumable":
		Economy.apply_consumable(p, def)
		return
	# 真正获得（拾取/购买/开箱/交易）时才从池中移除；仅生成报价不消耗池
	GameState.mark_item_used(id)
	if not p.has("owned"):
		p["owned"] = {}
	if not p.has("itemStacks"):
		p["itemStacks"] = {}
	var owned: Dictionary = p["owned"]
	var stacks: Dictionary = p["itemStacks"]
	var is_active := String(def.get("kind", "")) == "active"
	var is_new := not owned.has(id)
	var stackable := bool(def.get("stack", false)) and not is_active
	if is_new:
		owned[id] = true
		stacks[id] = 1
		# 有状态的红心容器收益（只发一次；不在 resolve 中重算）
		if id == "heartup":
			Economy.add_red_containers(p, 2, 2)
		elif id == "glass":
			Economy.add_red_containers(p, 4, 4)
	elif stackable:
		# P6：可叠加被动重复获得时层数 +1；特殊/唯一道具不叠加。
		stacks[id] = int(stacks.get(id, 1)) + 1
	if is_active:
		GameState.equip_active(p, def)
	var info: Dictionary = BuildResolver.resolve(p)
	if is_new and (id == "soulcage" or id == "soulprism"):
		# P6：魂系道具自带 1 颗魂心，避免没有魂心来源时效果落空。
		Economy.heal_soul_half(p, 2)
	if not is_new and not stackable:
		return
	if not silent:
		GameState.itemCounts[id] = int(GameState.itemCounts.get(id, 0)) + 1
		GameState.itemsTaken += 1
		var shown_name := String(def["cn"])
		if not is_new:
			shown_name += " ×%d" % int(stacks.get(id, 1))
		GameState.add_toast(shown_name, String(def["desc"]))
		Effects.sparkle_pickup(float(p["x"]), float(p["y"]))
		AudioDirector.pickup()
		EventBus.item_picked.emit(id)
		Depth.on_item_picked(p, info)
		BuildResolver.dispatch(p, "on_pickup", {"id": id})

## 兼容旧调用：直接增加红心容器（半格单位）。heal_half 为同时回复的红心量。
static func add_max_heart(p: Dictionary, n: int) -> void:
	Economy.add_red_containers(p, n * 2, n * 2)

## 测试/调试辅助：直接临时装备指定主动并立即使用（正式流程仍走 equip_active）。
static func use_active_with(p: Dictionary, id: String) -> void:
	var def: Dictionary = Items.by_id(id)
	if def.is_empty():
		return
	p["active"] = {"def": def, "kind": id, "name": def.get("cn", ""), "cooldown": float(def.get("cooldown", 4.0))}
	p["activeReady"] = true
	p["activeCharge"] = 1.0
	use_active(p)

static func use_active(p: Dictionary) -> void:
	if p["active"].is_empty() or not bool(p.get("activeReady", false)):
		return
	var def: Dictionary = p["active"]["def"]
	var id: String = String(def["id"])
	var px := float(p["x"])
	var py := float(p["y"])
	match id:
		"mudspray":
			for e in GameState.enemies:
				if not e.get("dead", false):
					e["slow"] = maxf(float(e.get("slow", 0.0)), 2.0)
					Effects.mud_splash(float(e["x"]), float(e["y"]))
			AudioDirector.charge()
		"thunder":
			var targets: Array = []
			var count := 3 if Synergies.has_syn(p, "gale") else 1
			if bool(p.get("setStorm", false)):
				count += 1
			if Synergies.has_syn(p, "gale"):
				targets = _nearest_enemies(p, count)
			else:
				var one := _nearest_enemies(p, count)
				targets = one
			for best in targets:
				Effects.lightning_strike(float(best["x"]), float(best["y"]))
				Combat.hit_enemy(best, 12.0 + float(p.get("plusDmg", 0.0)), -PI / 2.0, false)
				AudioDirector.thunder()
			if Synergies.has_syn(p, "gale"):
				p["invincible"] = maxf(float(p.get("invincible", 0.0)), 0.6)
				Effects.ring_wave(px, py, Color(0.72, 0.86, 1.0))
		"potion":
			if not Economy.full_heart_heal(p):
				Effects.world_text(px, py - 20.0, "生命已满")
				AudioDirector.denied()
				return
			AudioDirector.pickup()
		"blink":
			var ang := float(p.get("aimAngle", -PI * 0.5))
			var moved := 0.0
			var step := 4.0
			while moved + step <= 56.0:
				var nx := px + cos(ang) * (moved + step)
				var ny := py + sin(ang) * (moved + step)
				if PlayerSystem._can_be_at(nx, ny, float(p["r"]), bool(p.get("fly", false))):
					moved += step
				else:
					break
			p["x"] = px + cos(ang) * moved
			p["y"] = py + sin(ang) * moved
			p["invincible"] = maxf(float(p.get("invincible", 0.0)), 0.5)
			Effects.ring_wave(px, py, Color(0.72, 0.86, 1.0))
			Effects.ring_wave(float(p["x"]), float(p["y"]), Color(0.72, 0.86, 1.0))
			AudioDirector.bounce()
			if Synergies.has_syn(p, "zephyr"):
				p["speedBoostT"] = 1.2
				var zx := float(p["x"])
				var zy := float(p["y"])
				for e in GameState.enemies:
					if bool(e.get("dead", false)):
						continue
					if Rng.dist(zx, zy, float(e["x"]), float(e["y"])) < 48.0 + float(e["r"]):
						Combat.hit_enemy(e, 6.0 + float(p.get("plusDmg", 0.0)) * 0.5,
							Rng.ang_to(zx, zy, float(e["x"]), float(e["y"])), false)
						if not bool(e.get("dead", false)):
							e["slow"] = maxf(float(e.get("slow", 0.0)), 1.0)
				Effects.ring_wave(zx, zy, Color(0.55, 0.95, 0.72))
		"purify":
			var to_shard := Synergies.has_syn(p, "shardstorm")
			var pts: Array = []
			if to_shard:
				for b in GameState.bullets:
					if pts.size() >= 6:
						break
					pts.append(Vector2(float(b["x"]), float(b["y"])))
			var cleared := GameState.bullets.size()
			GameState.bullets.clear()
			var dur := 0.8
			if Synergies.has_syn(p, "clarity"):
				dur += 0.5
				Economy.heal_soul_half(p, 1)
			p["shield"] = maxf(float(p.get("shield", 0.0)), dur)
			p["shieldFlash"] = 0.3
			for pt in pts:
				_spawn_shard_tear(p, pt.x, pt.y)
			Effects.ring_wave(px, py, Color(0.62, 0.86, 1.0))
			Effects.ring_wave(px, py, Color(0.86, 0.94, 1.0))
			AudioDirector.charge_up()
			if cleared > 0:
				Effects.world_text(px, py - 22.0, "净化 %d 发敌弹" % cleared)
		"nova":
			var radius := 96.0
			for e in GameState.enemies:
				if bool(e.get("dead", false)):
					continue
				var d := Rng.dist(px, py, float(e["x"]), float(e["y"]))
				if d < radius + float(e["r"]):
					var a := Rng.ang_to(px, py, float(e["x"]), float(e["y"]))
					e["kbx"] = float(e.get("kbx", 0.0)) + cos(a) * 150.0
					e["kby"] = float(e.get("kby", 0.0)) + sin(a) * 150.0
					Combat.hit_enemy(e, 8.0 + float(p.get("plusDmg", 0.0)) * 0.8, a, false)
			if Synergies.has_syn(p, "supernova"):
				p["novaHasteT"] = 2.0
			Effects.ring_wave(px, py, Color(1.0, 0.78, 0.38))
			Effects.ring_wave(px, py, Color(1.0, 0.94, 0.72))
			Effects.burst(px, py, Color(1.0, 0.78, 0.38), 18, 140.0)
			GameState.add_shake(6.0)
			AudioDirector.boom()
		"mint":
			if int(p.get("mintFloor", -1)) == GameState.floor:
				Effects.world_text(px, py - 20.0, "本层已使用过聚宝盆")
				AudioDirector.denied()
				return
			p["mintFloor"] = GameState.floor
			var mint_gain := 6 + (2 if Synergies.has_syn(p, "mint_charge") else 0)
			p["coins"] = int(p.get("coins", 0)) + mint_gain
			Effects.world_text(px, py - 22.0, "聚宝盆 +%d 金币" % mint_gain, true, Color(1.0, 0.84, 0.42))
			AudioDirector.coin()
		"turret":
			p["turretT"] = 6.0 + (2.0 if Synergies.has_syn(p, "turretlink") else 0.0)
			p["turretCd"] = 0.0
			Effects.ring_wave(px, py, Color(0.62, 0.86, 1.0))
			Effects.world_text(px, py - 22.0, "泡塔展开", true, Color(0.62, 0.86, 1.0))
			AudioDirector.charge_up()
		"frenzy":
			p["frenzyT"] = 3.0 + float(p.get("frenzyBonusT", 0.0))
			Effects.ring_wave(px, py, Color(1.0, 0.55, 0.34))
			Effects.world_text(px, py - 22.0, "狂暴！", true, Color(1.0, 0.62, 0.36))
			AudioDirector.charge_up()
		"lullaby":
			for e in GameState.enemies:
				if bool(e.get("dead", false)):
					continue
				e["slow"] = maxf(float(e.get("slow", 0.0)), 2.0)
				e["frozen"] = maxf(float(e.get("frozen", 0.0)), 1.4 if Synergies.has_syn(p, "snowstorm") else 1.0)
			Effects.ring_wave(px, py, Color(0.62, 0.86, 1.0))
			Effects.ring_wave(px, py, Color(0.86, 0.94, 1.0))
			AudioDirector.charge_up()
		"sprayfan":
			var fan_dmg := float(p["damage"]) * float(p.get("synDmgMult", 1.0)) * 0.6
			for fi in range(8):
				var fa := TAU * float(fi) / 8.0 + Rng.frnd("combat", -0.06, 0.06)
				GameState.tears.append({
					"id": GameState.next_id(), "x": px + cos(fa) * 10.0, "y": py + sin(fa) * 10.0,
					"vx": cos(fa) * 250.0, "vy": sin(fa) * 250.0, "r": 5.0,
					"dmg": fan_dmg, "life": 0.6,
					"homing": bool(p.get("homing", false)), "pierce": false,
					"hit": {}, "dead": false, "spark": false, "bounce": false, "bounces": 0,
					"explosive": false, "splitOnBounce": false, "splitDone": true, "trailT": 0.0,
				})
			Effects.ring_wave(px, py, Color(0.78, 0.62, 0.44))
			AudioDirector.shoot()
		"syrupspeed":
			p["speedBoostT"] = maxf(float(p.get("speedBoostT", 0.0)), 3.0)
			p["hasteT"] = maxf(float(p.get("hasteT", 0.0)), 3.0)
			Effects.ring_wave(px, py, Color(1.0, 0.82, 0.46))
			Effects.world_text(px, py - 22.0, "疾风糖！", true, Color(1.0, 0.86, 0.48))
			AudioDirector.charge_up()
		"mudtrap":
			p["trapT"] = 4.0
			p["trapX"] = px
			p["trapY"] = py
			p["trapTick"] = 0.0
			Effects.ring_wave(px, py, Color(0.62, 0.5, 0.32))
			Effects.world_text(px, py - 22.0, "泥沼领域", true, Color(0.82, 0.68, 0.42))
			AudioDirector.charge_up()
		"holywater":
			var healed := Economy.heal_red_half(p, 1)
			var cleared2 := GameState.bullets.size()
			GameState.bullets.clear()
			Effects.ring_wave(px, py, Color(0.72, 0.92, 1.0))
			Effects.ring_wave(px, py, Color(1.0, 1.0, 0.88))
			var holy_msg := "圣水 · " + ("回复半格红心" if healed > 0 else "红心已满")
			if cleared2 > 0:
				holy_msg += " · 净化 %d 发" % cleared2
			Effects.world_text(px, py - 22.0, holy_msg, true, Color(0.78, 0.94, 1.0))
			AudioDirector.charge_up()
		"ironhide":
			p["shield"] = maxf(float(p.get("shield", 0.0)), 2.0)
			p["shieldFlash"] = 0.3
			for e in GameState.enemies:
				if bool(e.get("dead", false)):
					continue
				var ihd := Rng.dist(px, py, float(e["x"]), float(e["y"]))
				if ihd < 96.0 + float(e["r"]):
					var iha := Rng.ang_to(px, py, float(e["x"]), float(e["y"]))
					e["kbx"] = float(e.get("kbx", 0.0)) + cos(iha) * 160.0
					e["kby"] = float(e.get("kby", 0.0)) + sin(iha) * 160.0
			Effects.ring_wave(px, py, Color(0.62, 0.82, 1.0))
			Effects.world_text(px, py - 22.0, "铁皮护盾", true, Color(0.72, 0.86, 1.0))
			AudioDirector.charge_up()
		"goldmagnet":
			var gained_coins := 0
			for gi in range(GameState.pickups.size() - 1, -1, -1):
				var pk: Dictionary = GameState.pickups[gi]
				match String(pk.get("kind", "")):
					"coin":
						var gain := 1
						if (p.get("owned", {}) as Dictionary).has("jackpot") and Rng.chance("loot", 0.15):
							gain += 2
						if Synergies.has_syn(p, "goldrush"):
							gain *= 2
						gained_coins += gain
					"key":
						p["keys"] = int(p.get("keys", 0)) + 1
					"bomb":
						p["bombs"] = int(p.get("bombs", 0)) + 1
				Effects.sparkle_pickup(float(pk["x"]), float(pk["y"]))
				GameState.pickups.remove_at(gi)
			p["coins"] = int(p.get("coins", 0)) + gained_coins
			Effects.ring_wave(px, py, Color(1.0, 0.84, 0.42))
			Effects.world_text(px, py - 22.0, "招财铃 +%d 金币" % gained_coins, true, Color(1.0, 0.86, 0.46))
			AudioDirector.coin()
		"bombfruit":
			p["invincible"] = maxf(float(p.get("invincible", 0.0)), 0.4)
			Effects.world_text(px, py - 22.0, "炸弹果！", true, Color(1.0, 0.62, 0.32))
			Combat.explode_bomb({"x": px, "y": py, "blasted": false})
		"soulpact":
			if int(p.get("redHp", 0)) <= 0:
				Effects.world_text(px, py - 22.0, "红心不足")
				AudioDirector.denied()
				return
			if int(p.get("soulHp", 0)) >= Economy.soul_cap(p):
				Effects.world_text(px, py - 22.0, "魂心已满")
				AudioDirector.denied()
				return
			p["redHp"] = int(p["redHp"]) - 1
			Economy.heal_soul_half(p, 2)
			p["shield"] = maxf(float(p.get("shield", 0.0)), 1.0)
			Effects.ring_wave(px, py, Color(0.62, 0.86, 1.0))
			Effects.world_text(px, py - 22.0, "魂契 · 红心 → 魂心", true, Color(0.68, 0.88, 1.0))
			AudioDirector.charge_up()
	p["activeReady"] = false
	p["activeCharge"] = 0.0

static func _nearest_enemies(p: Dictionary, n: int) -> Array:
	var scored: Array = []
	for e in GameState.enemies:
		if bool(e.get("dead", false)):
			continue
		var d := Rng.dist(float(p["x"]), float(p["y"]), float(e["x"]), float(e["y"]))
		scored.append({"e": e, "d": d, "id": int(e["id"])})
	scored.sort_custom(func(a, b):
		if not is_equal_approx(float(a["d"]), float(b["d"])):
			return float(a["d"]) < float(b["d"])
		return int(a["id"]) < int(b["id"]))
	var out: Array = []
	for i in range(mini(n, scored.size())):
		out.append(scored[i]["e"])
	return out

static func _spawn_shard_tear(p: Dictionary, x: float, y: float) -> void:
	var target: Dictionary = {}
	var best_d := 1e9
	for e in GameState.enemies:
		if bool(e.get("dead", false)):
			continue
		var d := Rng.dist(x, y, float(e["x"]), float(e["y"]))
		if d < best_d:
			best_d = d
			target = e
	var ang := -PI * 0.5
	if not target.is_empty():
		ang = Rng.ang_to(x, y, float(target["x"]), float(target["y"]))
	var spd := 230.0
	GameState.tears.append({
		"id": GameState.next_id(), "x": x, "y": y,
		"vx": cos(ang) * spd, "vy": sin(ang) * spd,
		"r": 4.5,
		"dmg": float(p["damage"]) * 0.6 * float(p.get("synDmgMult", 1.0)),
		"life": 0.8, "homing": not target.is_empty(), "pierce": false,
		"hit": {}, "dead": false, "spark": false, "bounce": false, "bounces": 0,
		"explosive": false, "splitOnBounce": false, "splitDone": true, "trailT": 0.0,
	})

static func tick_active(p: Dictionary, dt: float) -> void:
	if p["active"].is_empty() or bool(p.get("activeReady", false)):
		return
	var cd := maxf(0.1, float(p["active"].get("cooldown", 1.0)))
	p["activeCharge"] = minf(1.0, float(p["activeCharge"]) + dt / (cd * maxf(0.1, float(p.get("activeCdMul", 1.0)))))
	if float(p["activeCharge"]) >= 1.0:
		p["activeReady"] = true

## 泡塔主动的持续炮台：每 0.32 秒从玩家位置向最近敌人发射星屑泪弹。
static func tick_turret(p: Dictionary, dt: float) -> void:
	if float(p.get("turretT", 0.0)) <= 0.0:
		return
	p["turretT"] = maxf(0.0, float(p["turretT"]) - dt)
	p["turretCd"] = float(p.get("turretCd", 0.0)) - dt
	if float(p["turretCd"]) > 0.0:
		return
	p["turretCd"] = 0.32
	var shots := 2 if Synergies.has_syn(p, "turretlink") else 1
	for i in range(shots):
		_spawn_shard_tear(p, float(p["x"]), float(p["y"]))

static func max_out_player(p: Dictionary) -> void:
	# 测试模式 KeyX：满 24 件道具 + 全协同 + 套装。幂等，游戏内反复按 X 不会无限叠数值。
	if bool(p.get("testMode", false)):
		GameState.add_toast("测试模式", "已开启 · 全道具 + 全协同")
		print("[test] 测试模式已开启（就地刷新）: 道具=%d 协同=%d" % [
			GameState.itemsTaken, Synergies.count(p)])
		return
	p["testMode"] = true
	if not p.has("owned"):
		p["owned"] = {}
	var last_active: Dictionary = {}
	for d in Items.DEFS:
		if String(d["kind"]) == "active":
			p["owned"][String(d["id"])] = true
			GameState.itemCounts[String(d["id"])] = 1
			last_active = d
		else:
			apply_item(p, d, true)
			GameState.itemCounts[String(d["id"])] = 1
	GameState.itemsTaken = Items.DEFS.size()
	for d in Items.DEFS:
		GameState.mark_item_used(String(d["id"]))
	if not last_active.is_empty():
		GameState.equip_active(p, last_active)
	BuildResolver.resolve(p)
	p["redHp"] = int(p["redContainers"])
	p["rageMult"] = 1.0
	GameState.add_toast("测试模式", "已开启 · 全道具 + 全协同")
	Effects.ring_wave(p["x"], p["y"], Color(0.62, 0.94, 0.42))
	print("[test] 测试模式开启: 道具=%d 协同=%d 伤害=%.2f 多重射击=%d" % [
		GameState.itemsTaken, Synergies.count(p), float(p["damage"]), int(p["multishot"])])
