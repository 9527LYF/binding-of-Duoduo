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

	for id in _sorted_keys(owned):
		if not bool(owned.get(id, false)):
			continue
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
			_:
				pass

	var shots := 1 + (2 if has_triple else 0) + (1 if has_sprout else 0)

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
			_:
				pass

	# 套装：集齐 3 件，幂等
	var sets := Sets.active_for(owned)
	var sticky_set := sets.has("sticky_family")
	if sticky_set:
		syn_dmg_mult *= 1.15

	var orbit_count := (2 if has_orbit else 0) + (1 if syn.has("twinorbit") else 0)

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
	p["synergies"] = syn
	p["sets"] = sets
	if not p.has("orbitAngle"):
		p["orbitAngle"] = 0.0
	if not p.has("orbitCd"):
		p["orbitCd"] = {}
	if not p.has("novaHasteT"):
		p["novaHasteT"] = 0.0
	if not p.has("speedBoostT"):
		p["speedBoostT"] = 0.0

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
		"on_room_enter":
			if key == "syn:soulbond" and bool(ctx.get("hasEnemies", false)):
				p["shield"] = maxf(float(p.get("shield", 0.0)), 1.5)
				Effects.ring_wave(float(p.get("x", 0.0)), float(p.get("y", 0.0)), Color(0.55, 0.82, 1.0))
				return true
		"on_kill":
			if key == "lifesteal":
				Economy.heal_red_half(p, 1 + int(p.get("synHeal", 0)))
				return true
			if key == "souljar":
				Economy.heal_soul_half(p, 1)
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

static func price_coupon(p: Dictionary) -> float:
	var out := dispatch(p, "on_price", {})
	return float(out.get("discount", 0.0))
