class_name Modifiers
## P3-D 统一修正器管线：契约/挑战只通过本模块解析为冻结参数，玩法各处按参数查询。

const DEFAULT := {
	"enemyHpMul": 1.0, "enemyDmgAdd": 0, "coinDropMul": 1.0,
	"startBombsDelta": 0, "redContainersDelta": 0, "damageMul": 1.0,
	"curseFromFloor1": false, "eliteExtra": 0, "eliteHpMul": 1.0,
	"itemDrawDisabled": false, "startRedHalf": 0, "startItems": [],
	"dealsDisabled": false, "tickLimit": 0,
}

static func resolve(contract_ids: Array, challenge_id: String) -> Dictionary:
	var errors: Array = []
	var ids: Array = []
	for raw in contract_ids:
		var id := str(raw).strip_edges()
		if id.is_empty():
			continue
		if not Contracts.DEFS.has(id):
			errors.append("未知契约: %s" % id)
			continue
		if not ids.has(id):
			ids.append(id)
	ids.sort()
	for pair in Contracts.EXCLUSIVE:
		if ids.has(pair[0]) and ids.has(pair[1]):
			errors.append("互斥契约: %s + %s" % [pair[0], pair[1]])
	var ch := challenge_id.strip_edges()
	if not ch.is_empty() and not Challenges.DEFS.has(ch):
		errors.append("未知挑战: %s" % ch)
	var out: Dictionary = {"contracts": ids, "challenge": ch, "valid": errors.is_empty(), "errors": errors}
	for k in DEFAULT.keys():
		out[k] = DEFAULT[k]
	for id in ids:
		_merge(out, Contracts.DEFS[id].get("params", {}) as Dictionary)
	if not ch.is_empty() and Challenges.DEFS.has(ch):
		_merge(out, Challenges.DEFS[ch].get("params", {}) as Dictionary)
	return out

static func _merge(out: Dictionary, params: Dictionary) -> void:
	for k in params.keys():
		var key := str(k)
		var v: Variant = params[k]
		if key.ends_with("Mul"):
			out[key] = float(out.get(key, 1.0)) * float(v)
		elif key in ["startBombsDelta", "redContainersDelta", "enemyDmgAdd", "eliteExtra"]:
			out[key] = int(out.get(key, 0)) + int(v)
		elif key == "startItems":
			var arr: Array = (out.get(key, []) as Array).duplicate()
			for x in (v as Array):
				if not arr.has(x):
					arr.append(x)
			out[key] = arr
		elif key in ["startRedHalf", "tickLimit"]:
			out[key] = int(v)
		else:
			out[key] = v

static func active() -> Dictionary:
	return GameState.run_config.get("modifiers", {}) as Dictionary

static func flag(key: String) -> bool:
	return bool(active().get(key, false))

static func num(key: String, fallback: float = 1.0) -> float:
	return float(active().get(key, fallback))

static func int_param(key: String, fallback: int = 0) -> int:
	return int(active().get(key, fallback))

static func array_param(key: String) -> Array:
	return (active().get(key, []) as Array).duplicate()
