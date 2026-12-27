class_name BuildResolver
## 构筑派生属性唯一计算点 + 轻量 hook 调度（P3-S）。
## - 输入：玩家 base 基础属性 + owned 道具集合；按固定 ID 顺序重算，与拾取顺序无关。
## - 输出：玩家派生字段（damage/fireCd/multishot/…）、p["synergies"]、p["sets"]。
## - 所有协同/套装效果都在这里汇总，不靠拾取时一次性改写（避免顺序依赖与重复叠加）。
## - hook 调度每 tick 预算封顶、深度封顶；超限只增加计数，不崩溃、不无限连锁。
## - 血量容器（redContainers/heartup/glass）与主动道具装备属于有状态数据，不在 resolve 中重置。

const HOOKS := ["on_run_start", "on_room_enter", "on_shoot", "on_hit_enemy", "on_kill", "on_hurt", "on_pickup", "on_price", "on_room_clear"]
const MAX_CHAIN_PER_TICK := 24
const MAX_HOOK_DEPTH := 2

static var _depth := 0
static var _budget_tick := -1
static var _budget_used := 0

static func reset_run() -> void:
	_depth = 0
	_budget_tick = -1
	_budget_used = 0

static func _sorted_keys(d: Dictionary) -> Array:
	var keys: Array = []
	for k in d.keys():
		keys.append(str(k))
	keys.sort()
	return keys

## 重算派生属性；返回本次新激活的协同/套装（用于提示与测试）。
static func resolve(p: Dictionary) -> Dictionary:
	if p.is_empty():
		return {"newSynergies": [], "newSets": []}
	var prev_syn: Dictionary = p.get("synergies", {})
	var prev_sets: Dictionary = p.get("sets", {})
	var owned: Dictionary = p.get("owned", {})
	var base: Dictionary = p.get("base", {})

	var damage := float(base.get("damage", 1.5))
	var shot_speed := float(base.get("shotSpeed", 300.0))
	var fire_cd := float(base.get("fireCd", 0.42))
	var move_speed := float(base.get("moveSpeed", 150.0))
	var shot_range := float(base.get("range", 0.55))
	var plus_dmg := 0.0
	var freeze_chance := 0.0
	var luck := 0.0
	var syn_dmg_mult := 1.0
	var syn_heal := 0.0
	var syn_bounces := 0
	var homing := false
	var pierce := false
	var explosive := false
	var lifesteal := false
	var fly := false
	var glass := false
	var bounce := false
	var has_triple := false
	var has_sprout := false
	var has_orbit := false
	var kb_mult := 1.0
	var active_cd_mult := 1.0
	var pickup_radius_mult := 1.0
	var coin_drop_bonus := 0.0
	var start_bounces := 0
	var tear_size_bonus := 0.0
	var slowfield := false
	var soul_dmg_per_heart := 0.0
	var soul_cap_bonus := 0
	var blast_radius_mul := 1.0
	var blast_dmg_mul := 1.0
	var echo_chance := 0.0
	var echo_dmg := 0.5
	var splash_radius := 0.0
	var splash_mul := 0.3
	var ricochet_mul := 1.0
	var frenzy_bonus_t := 0.0
	# P6 新机制字段
	var crit_chance := 0.0
	var crit_mul := 2.0
	var tear_slow := 0.0
	var burn_time := 0.0
	var spread_mul := 1.0
	var freeze_dur_mul := 1.0
	var bomb_dmg_mul := 1.0
	var bomb_radius_mul := 1.0
	var key_drop_bonus := 0.0
	var bomb_drop_bonus := 0.0
	var red_drop_bonus := 0.0
	var gild_chance := 0.0
	var low_hp_dmg_mul := 1.0
	var coin_dmg_cap := 0.0
	var extra_shot := 0
	var extra_orbit := 0

	var stack_counts: Dictionary = p.get("itemStacks", {})
	for id in _sorted_keys(owned):
		if not bool(owned.get(id, false)):
			continue
		var reps := 1
		if Items.has_id(id) and bool(Items.by_id(id).get("stack", false)):
			reps = maxi(1, int(stack_counts.get(id, 1)))
		for _rep in range(reps):
			match id:
				"dmg":
					damage += 1.2
					plus_dmg += 1.2
				"speed":
					move_speed += 22.0
				"rate":
					fire_cd *= 0.75
				"range":
					shot_range += 0.25
				"homing":
					homing = true
				"triple":
					has_triple = true
				"pierce":
					pierce = true
				"explosive":
					explosive = true
				"lifesteal":
					lifesteal = true
				"freeze":
					freeze_chance += 0.16
				"lucky":
					luck += 1.0
				"wings":
					fly = true
					move_speed += 22.0
				"glass":
					glass = true
				"bounce":
					bounce = true
				"farsight":
					shot_range += 0.2
					damage += 0.3
					plus_dmg += 0.3
				"sprout":
					has_sprout = true
				"orbit":
					has_orbit = true
				"knockback":
					kb_mult *= 1.5
				"battery":
					active_cd_mult *= 0.75
				"magnet":
					pickup_radius_mult *= 1.6
				"luckycat":
					luck += 0.5
					coin_drop_bonus += 0.08
				"snowbloom":
					freeze_chance += 0.08
				"bond_flower":
					start_bounces += 1
					move_speed += 8.0
				"bond_horn":
					kb_mult *= 1.5
					damage += 0.2
					plus_dmg += 0.2
				"bond_candy":
					move_speed += 12.0
				"bigtear":
					damage += 0.8
					plus_dmg += 0.8
					fire_cd *= 1.15
					tear_size_bonus += 3.0
				"echo":
					echo_chance = maxf(echo_chance, 0.25)
				"splash":
					splash_radius = 36.0
				"ricochet":
					ricochet_mul = 1.35
				"slowfield":
					slowfield = true
				"soulprism":
					soul_dmg_per_heart += 0.04
				"soulcage":
					soul_cap_bonus += 4
				"slingshot":
					shot_speed += 90.0
					shot_range += 0.12
				"luckyboot":
					move_speed += 16.0
					luck += 0.6
				"soulamber":
					soul_cap_bonus += 2
				"crit":
					crit_chance += 0.15
				"claw":
					crit_chance += 0.10
					crit_mul += 0.5
				"syrup":
					tear_slow = maxf(tear_slow, 0.8)
				"pepper":
					burn_time = maxf(burn_time, 3.0)
				"frostskin":
					freeze_dur_mul *= 1.4
				"blastpowder":
					bomb_dmg_mul *= 1.5
					bomb_radius_mul *= 1.2
				"keyring":
					key_drop_bonus += 0.08
				"scrapmetal":
					bomb_drop_bonus += 0.10
				"meat":
					red_drop_bonus += 0.06
				"greedy":
					coin_drop_bonus += 0.08
				"miser":
					coin_dmg_cap = maxf(coin_dmg_cap, 1.2)
				"berserk":
					low_hp_dmg_mul = maxf(low_hp_dmg_mul, 1.25)
				"focus":
					spread_mul *= 0.45
					shot_range += 0.15
				"fan":
					extra_shot += 1
					spread_mul *= 1.6
				"spikeball":
					extra_orbit += 1
				"boulder":
					damage += 0.7
					plus_dmg += 0.7
					tear_size_bonus += 2.0
					kb_mult *= 1.3
				"magnetite":
					pickup_radius_mult *= 1.4
					coin_drop_bonus += 0.04
				"gilded":
					gild_chance = maxf(gild_chance, 0.10)
				"capacitor":
					active_cd_mult *= 0.82
				_:
					pass

	var shots := 1 + (2 if has_triple else 0) + (1 if has_sprout else 0) + extra_shot

	# 协同：只读 owned，按 Synergies.DEFS 固定顺序汇总
	var syn: Dictionary = {}
	for d in Synergies.DEFS:
		var key := String(d["key"])
		var need: Array = d["need"]
		var ok := true
		for nid in need:
			if not owned.has(String(nid)):
				ok = false
				break
		if not ok:
			continue
		syn[key] = true
		match key:
			"shred":
				pierce = true
				syn_dmg_mult *= 1.2
			"frostbite":
				freeze_chance += 0.2
			"volley":
				shots = maxi(shots, 5)
				syn_bounces += 2
			"bloodpact":
				syn_heal = 1.0
			"overclock":
				fire_cd *= 0.8
				shot_speed *= 1.2
				move_speed += 10.0
			"glasscannon":
				damage *= 1.5
				plus_dmg *= 1.5
			"snowstorm":
				freeze_chance += 0.12
			"goldrush":
				pickup_radius_mult *= 1.4
			"bulwark":
				kb_mult *= 1.5
			"mint_charge":
				active_cd_mult *= 0.8
			"echoes":
				echo_chance += 0.15
				echo_dmg = 0.8
			"bigbang":
				blast_radius_mul *= 1.5
				blast_dmg_mul *= 1.3
			"slippery":
				freeze_chance += 0.14
			"bloodgreed":
				coin_drop_bonus += 0.08
			"overdrive":
				active_cd_mult *= 0.8
				frenzy_bonus_t += 1.5
			"triggerhappy":
				crit_chance += 0.08
				crit_mul += 0.25
			"caramel":
				tear_slow += 0.4
				burn_time += 2.0
			"sharpshooter":
				spread_mul *= 0.6
				shot_speed *= 1.15
			"soulwell":
				soul_cap_bonus += 2
			"blastcore":
				bomb_dmg_mul *= 1.25
				if owned.has("berserk"):
					low_hp_dmg_mul = maxf(low_hp_dmg_mul, 1.40)
			"miserly":
				coin_dmg_cap += 0.6
				gild_chance += 0.06
			_:
				pass

	# 套装：集齐 3 件，幂等
	var sets := Sets.active_for(owned)
	var sticky_set := sets.has("sticky_family")
	var froststar_set := sets.has("froststar")
	var glutton_set := sets.has("glutton")
	var storm_set := sets.has("storm")
	var soul_weave_set := sets.has("soul_weave")
	var blast_expert_set := sets.has("blast_expert")
	if sticky_set:
		syn_dmg_mult *= 1.15
	if soul_weave_set:
		soul_cap_bonus += 4
		soul_dmg_per_heart += 0.02
	if blast_expert_set:
		bomb_dmg_mul *= 1.3
		bomb_radius_mul *= 1.25

	var orbit_count := (2 if has_orbit else 0) + extra_orbit + (1 if syn.has("twinorbit") else 0)

	p["damage"] = damage
	p["shotSpeed"] = shot_speed
	p["fireCd"] = maxf(0.08, fire_cd)
	p["moveSpeed"] = move_speed
	p["range"] = shot_range
	p["plusDmg"] = plus_dmg
	p["multishot"] = maxi(1, shots)
	p["homing"] = homing
	p["pierce"] = pierce
	p["explosive"] = explosive
	p["lifesteal"] = lifesteal
	p["freezeChance"] = freeze_chance
	p["luck"] = luck
	p["fly"] = fly
	p["glass"] = glass
	p["bounce"] = bounce
	p["synDmgMult"] = syn_dmg_mult
	p["synHeal"] = syn_heal
	p["synBounces"] = syn_bounces
	p["orbitCount"] = orbit_count
	p["setSticky"] = sticky_set
	p["setFroststar"] = froststar_set
	p["setGlutton"] = glutton_set
	p["setStorm"] = storm_set
	p["kbMul"] = kb_mult
	p["activeCdMul"] = active_cd_mult
	p["pickupRadiusMul"] = pickup_radius_mult
	p["coinDropBonus"] = coin_drop_bonus
	p["startBounces"] = start_bounces
	p["tearSizeBonus"] = tear_size_bonus
	p["slowfield"] = slowfield
	p["soulDmgPerHeart"] = soul_dmg_per_heart
	p["soulCapBonus"] = soul_cap_bonus
	p["blastRadiusMul"] = blast_radius_mul
	p["blastDmgMul"] = blast_dmg_mul
	p["echoChance"] = echo_chance
	p["echoDmg"] = echo_dmg
	p["splashRadius"] = splash_radius
	p["splashMul"] = splash_mul
	p["ricochetMul"] = ricochet_mul
	p["frenzyBonusT"] = frenzy_bonus_t
	p["setSoulweave"] = soul_weave_set
	p["setBlastExpert"] = blast_expert_set
	p["critChance"] = crit_chance
	p["critMul"] = crit_mul
	p["tearSlow"] = tear_slow
	p["burnTime"] = burn_time
	p["spreadMul"] = spread_mul
	p["freezeDurMul"] = freeze_dur_mul
	p["bombDmgMul"] = bomb_dmg_mul
	p["bombRadiusMul"] = bomb_radius_mul
	p["keyDropBonus"] = key_drop_bonus
	p["bombDropBonus"] = bomb_drop_bonus
	p["redDropBonus"] = red_drop_bonus
	p["gildChance"] = gild_chance
	p["lowHpDmgMul"] = low_hp_dmg_mul
	p["coinDmgCap"] = coin_dmg_cap
	p["synergies"] = syn
	p["sets"] = sets
	if not p.has("frenzyT"):
		p["frenzyT"] = 0.0
	if not p.has("orbitAngle"):
		p["orbitAngle"] = 0.0
	if not p.has("orbitCd"):
		p["orbitCd"] = {}
	if not p.has("novaHasteT"):
		p["novaHasteT"] = 0.0
	if not p.has("speedBoostT"):
		p["speedBoostT"] = 0.0
	if not p.has("gluttonT"):
		p["gluttonT"] = 0.0
	if not p.has("turretT"):
		p["turretT"] = 0.0
	if not p.has("turretCd"):
		p["turretCd"] = 0.0
	if not p.has("hasteT"):
		p["hasteT"] = 0.0
	if not p.has("trapT"):
		p["trapT"] = 0.0
	if not p.has("trapTick"):
		p["trapTick"] = 0.0
	if not p.has("trapX"):
		p["trapX"] = 0.0
	if not p.has("trapY"):
		p["trapY"] = 0.0

	var new_syn: Array = []
	for k in _sorted_keys(syn):
		if not prev_syn.has(k):
			new_syn.append(k)
	var new_sets: Array = []
	for k in _sorted_keys(sets):
		if not prev_sets.has(k):
			new_sets.append(k)
	return {"newSynergies": new_syn, "newSets": new_sets}

# ---------------------------------------------------------------- hooks
## 统一调度入口：对当前 owned 道具 / 生效协同 / 生效套装按固定顺序执行对应 hook。
## 返回 hook 输出字典（如 on_price 的 discount）；预算或深度超限时安全停止。
static func dispatch(p: Dictionary, hook: String, ctx: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	if p.is_empty() or not HOOKS.has(hook):
		return out
	if _depth >= MAX_HOOK_DEPTH:
		GameState.chainBudgetHits += 1
		return out
	var tick := GameState.tick
	if tick != _budget_tick:
		_budget_tick = tick
		_budget_used = 0
	_depth += 1
	var owned: Dictionary = p.get("owned", {})
	var ids := _sorted_keys(owned)
	for id in ids:
		if not bool(owned.get(id, false)):
			continue
		if _budget_used >= MAX_CHAIN_PER_TICK:
			GameState.chainBudgetHits += 1
			break
		if _run_handler(hook, id, p, ctx, out):
			_budget_used += 1
	var syn_keys := _sorted_keys(p.get("synergies", {}))
	for k in syn_keys:
		if _budget_used >= MAX_CHAIN_PER_TICK:
			GameState.chainBudgetHits += 1
			break
		if _run_handler(hook, "syn:" + str(k), p, ctx, out):
			_budget_used += 1
	var set_keys := _sorted_keys(p.get("sets", {}))
	for k in set_keys:
		if _budget_used >= MAX_CHAIN_PER_TICK:
			GameState.chainBudgetHits += 1
			break
		if _run_handler(hook, "set:" + str(k), p, ctx, out):
			_budget_used += 1
	_depth -= 1
	return out

static func _run_handler(hook: String, key: String, p: Dictionary, ctx: Dictionary, out: Dictionary) -> bool:
	match hook:
		"on_room_clear":
			if key == "souljar":
				Economy.heal_soul_half(p, 1)
				return true
			if key == "soulbloom":
				p["soulbloomCount"] = int(p.get("soulbloomCount", 0)) + 1
				if int(p["soulbloomCount"]) % 2 == 0:
					Economy.heal_soul_half(p, 1)
				return true
			if key == "moss":
				p["mossCount"] = int(p.get("mossCount", 0)) + 1
				if int(p["mossCount"]) % 4 == 0:
					Economy.heal_red_half(p, 1)
				return true
			if key == "bandage":
				p["bandageCount"] = int(p.get("bandageCount", 0)) + 1
				if int(p["bandageCount"]) % 2 == 0:
					Economy.heal_red_half(p, 1)
				return true
		"on_room_enter":
			if key == "syn:soulbond" and bool(ctx.get("hasEnemies", false)):
				p["shield"] = maxf(float(p.get("shield", 0.0)), 1.5)
				Effects.ring_wave(float(p.get("x", 0.0)), float(p.get("y", 0.0)), Color(0.55, 0.82, 1.0))
				return true
			if key == "guard":
				p["shield"] = maxf(float(p.get("shield", 0.0)), 1.2)
				return true
			if key == "syn:bulwark":
				p["shield"] = maxf(float(p.get("shield", 0.0)), 2.2)
				return true
			if key == "aegis":
				p["shield"] = maxf(float(p.get("shield", 0.0)), 0.6)
				return true
			if key == "bond_candy":
				p["shield"] = maxf(float(p.get("shield", 0.0)), 0.8)
				return true
			if key == "soulcage" and int(p.get("soulHp", 0)) > 0:
				p["shield"] = maxf(float(p.get("shield", 0.0)), 0.5)
				return true
		"on_kill":
			if key == "lifesteal":
				Economy.heal_red_half(p, 1 + int(p.get("synHeal", 0)))
				return true
			if key == "leech":
				if Rng.chance("combat", 0.06):
					Economy.heal_soul_half(p, 1)
				return true
			if key == "coil":
				return _chain_lightning(p, ctx.get("enemy", {}), 1, 5.0)
			if key == "syn:stormchain":
				return _chain_lightning(p, ctx.get("enemy", {}), 2, 5.0)
			if key == "syn:frostsoul":
				var fe: Dictionary = ctx.get("enemy", {})
				if float(fe.get("frozen", 0.0)) > 0.0:
					Economy.heal_soul_half(p, 1)
					return true
			if key == "set:froststar" or (key == "syn:snowstorm" and not bool(p.get("setFroststar", false))):
				var we: Dictionary = ctx.get("enemy", {})
				if float(we.get("frozen", 0.0)) > 0.0:
					_frost_explosion(p, we)
					return true
			if key == "set:sticky_family":
				var e: Dictionary = ctx.get("enemy", {})
				if e.is_empty():
					return false
				var ex := float(e.get("x", 0.0))
				var ey := float(e.get("y", 0.0))
				for o in GameState.enemies:
					if bool(o.get("dead", false)) or int(o.get("id", 0)) == int(e.get("id", 0)):
						continue
					if Rng.dist(ex, ey, float(o["x"]), float(o["y"])) < 48.0 + float(o.get("r", 0.0)):
						o["slow"] = maxf(float(o.get("slow", 0.0)), 1.0)
						Effects.mud_splash(float(o["x"]), float(o["y"]))
				return true
		"on_hurt":
			if key == "soulshard":
				var sh_dur := 0.6 + (0.5 if Synergies.has_syn(p, "soul_fortress") else 0.0)
				p["shield"] = maxf(float(p.get("shield", 0.0)), sh_dur)
				return true
			if key == "syn:soul_fortress":
				if int(p.get("soulHp", 0)) < Economy.soul_cap(p):
					Economy.heal_soul_half(p, 1)
					return true
			if key == "syn:soulwell":
				if int(p.get("soulHp", 0)) < Economy.soul_cap(p):
					Economy.heal_soul_half(p, 1)
					return true
			if key == "spike":
				return _spike_burst(p, 52.0, 4.0)
			if key == "syn:thornburst":
				return _spike_burst(p, 72.0, 8.0)
			if key == "syn:thornheart":
				var px := float(p.get("x", 0.0))
				var py := float(p.get("y", 0.0))
				var dmg := 6.0 + float(p.get("plusDmg", 0.0)) * 0.5
				var targets: Array = []
				for o in GameState.enemies:
					if bool(o.get("dead", false)):
						continue
					if Rng.dist(px, py, float(o["x"]), float(o["y"])) < 64.0 + float(o.get("r", 0.0)):
						targets.append(o)
				Effects.ring_wave(px, py, Color(0.62, 0.82, 1.0))
				AudioDirector.boom()
				for o in targets:
					var ang := Rng.ang_to(px, py, float(o["x"]), float(o["y"]))
					Combat.hit_enemy(o, dmg, ang, false)
					if not bool(o.get("dead", false)):
						o["slow"] = maxf(float(o.get("slow", 0.0)), 0.8)
				return not targets.is_empty()
		"on_price":
			return false
		"on_hit_enemy":
			return false
		"on_shoot":
			return false
		"on_pickup":
			return false
		"on_run_start":
			return false
		"on_room_enter_extra":
			return false
	return false

static func _chain_lightning(p: Dictionary, source: Dictionary, max_targets: int, dmg: float) -> bool:
	if source.is_empty():
		return false
	var candidates: Array = []
	for o in GameState.enemies:
		if bool(o.get("dead", false)) or int(o.get("id", 0)) == int(source.get("id", 0)):
			continue
		var d := Rng.dist(float(source.get("x", 0.0)), float(source.get("y", 0.0)), float(o["x"]), float(o["y"]))
		candidates.append({"e": o, "d": d, "id": int(o.get("id", 0))})
	candidates.sort_custom(func(a, b):
		if not is_equal_approx(float(a["d"]), float(b["d"])):
			return float(a["d"]) < float(b["d"])
		return int(a["id"]) < int(b["id"]))
	var hit_any := false
	var limit := max_targets + (1 if bool(p.get("setStorm", false)) else 0)
	for i in range(mini(limit, candidates.size())):
		var o2: Dictionary = candidates[i]["e"]
		var ang := Rng.ang_to(float(source.get("x", 0.0)), float(source.get("y", 0.0)), float(o2["x"]), float(o2["y"]))
		Effects.lightning_strike(float(o2["x"]), float(o2["y"]))
		Combat.hit_enemy(o2, dmg + float(p.get("plusDmg", 0.0)) * 0.2, ang, false)
		hit_any = true
	return hit_any

static func _frost_explosion(p: Dictionary, source: Dictionary) -> void:
	var sx := float(source.get("x", 0.0))
	var sy := float(source.get("y", 0.0))
	Effects.ring_wave(sx, sy, Color(0.62, 0.86, 1.0))
	AudioDirector.charge()
	for o in GameState.enemies:
		if bool(o.get("dead", false)) or int(o.get("id", 0)) == int(source.get("id", 0)):
			continue
		if Rng.dist(sx, sy, float(o["x"]), float(o["y"])) < 58.0 + float(o.get("r", 0.0)):
			Combat.hit_enemy(o, 5.0 + float(p.get("plusDmg", 0.0)) * 0.3,
				Rng.ang_to(sx, sy, float(o["x"]), float(o["y"])), false)
			if not bool(o.get("dead", false)):
				o["slow"] = maxf(float(o.get("slow", 0.0)), 1.2)

static func _spike_burst(p: Dictionary, radius: float, base_dmg: float) -> bool:
	var px := float(p.get("x", 0.0))
	var py := float(p.get("y", 0.0))
	var any := false
	for o in GameState.enemies:
		if bool(o.get("dead", false)):
			continue
		if Rng.dist(px, py, float(o["x"]), float(o["y"])) < radius + float(o.get("r", 0.0)):
			Combat.hit_enemy(o, base_dmg + float(p.get("plusDmg", 0.0)) * 0.2,
				Rng.ang_to(px, py, float(o["x"]), float(o["y"])), false)
			any = true
	if any:
		Effects.burst(px, py, Color(1.0, 0.55, 0.55), 10, 90.0)
		AudioDirector.hit()
	return any

static func price_coupon(p: Dictionary) -> float:
	var owned: Dictionary = p.get("owned", {})
	var bonus := 0.0
	if owned.has("greedy"):
		bonus += 0.10
	if Synergies.has_syn(p, "bloodgreed"):
		bonus += 0.05
	return bonus
