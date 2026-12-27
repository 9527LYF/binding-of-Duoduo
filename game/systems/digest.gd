extends RefCounted
## 规范化逻辑快照（snapshot-v6）与 SHA-256 摘要（digest-v6）。
## 只收集玩法状态：不含渲染/音频节点、粒子、飘字、相机、提示、构建时间。
## 浮点统一四舍五入到 4 位小数；字典键按字典序（JSON sort_keys），数组按逻辑 ID 排序。

const SNAPSHOT_VERSION := "snapshot-v6"
const DIGEST_VERSION := "digest-v6"
const FLOAT_DIGITS := 4

const ROOM_KEYS := [
	"gx", "gy", "type", "cols", "rows", "grid", "doors",
	"locked", "visited", "cleared", "hiddenFromMap",
	"exit", "victory", "exitX", "exitY", "exitMag", "bossId",
	"unlockT", "decorVariant", "affix", "affixShown", "shopkeep",
	"sealed", "challenge", "dealType", "dealPicked", "cursePaid", "curseRewardGranted", "vaultPaid",
	"sacrifice", "finalized", "layout",
]
const ROOM_LISTS := ["enemies", "chests", "pedestals", "shopItems", "dealOffers",
	"droppedItems", "draws", "pickups", "bombs"]

static func _round(v: float) -> float:
	if is_nan(v) or is_inf(v):
		return v
	var x := roundf(v * 10000.0) / 10000.0
	return 0.0 if x == 0.0 else x

## 把任意 Variant 转成可稳定序列化的结构：仅保留 JSON 基础类型。
static func canonicalize(v: Variant) -> Variant:
	var t := typeof(v)
	match t:
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return v
		TYPE_FLOAT:
			if is_nan(v) or is_inf(v):
				return "__nonfinite__"
			return _round(float(v))
		TYPE_STRING_NAME:
			return str(v)
		TYPE_VECTOR2:
			return [_round(v.x), _round(v.y)]
		TYPE_VECTOR2I:
			return [int(v.x), int(v.y)]
		TYPE_COLOR:
			return [_round(v.r), _round(v.g), _round(v.b), _round(v.a)]
		TYPE_ARRAY:
			var arr: Array = []
			for item in v:
				arr.append(canonicalize(item))
			return arr
		TYPE_DICTIONARY:
			var keys: Array = []
			for k in (v as Dictionary).keys():
				keys.append(str(k))
			keys.sort()
			var out: Dictionary = {}
			for k in keys:
				var raw: Variant = null
				if (v as Dictionary).has(k):
					raw = (v as Dictionary)[k]
				else:
					for rk in (v as Dictionary).keys():
						if str(rk) == k:
							raw = (v as Dictionary)[rk]
							break
				out[k] = canonicalize(raw)
			return out
		_:
			return str(v)

static func _room_key(room: Dictionary) -> String:
	if room.is_empty() or not room.has("gx") or not room.has("gy"):
		return ""
	return "%d,%d" % [int(room["gx"]), int(room["gy"])]

static func _room_snapshot(room: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in ROOM_KEYS:
		if room.has(k):
			out[k] = room[k]
	out["doors"] = (room.get("doors", {}) as Dictionary).duplicate()
	out["grid"] = (room.get("grid", []) as Array).duplicate(true)
	for list_key in ROOM_LISTS:
		var arr: Array = []
		for raw_e in (room.get(list_key, []) as Array):
			if not (raw_e is Dictionary):
				continue
			var e: Dictionary = (raw_e as Dictionary).duplicate()
			e.erase("room")
			if list_key == "enemies":
				# 表现字段（受击闪白 / 死亡淡出 / 读招绘制标记）不进逻辑快照
				for pk in ["deadAt", "flash", "telegraph", "telegraphKind", "telegraphAim"]:
					e.erase(pk)
			arr.append(e)
		arr.sort_custom(func(a, b): return int(a.get("id", 0)) < int(b.get("id", 0)))
		out[list_key] = arr
	return out

static func state_snapshot() -> Dictionary:
	var rooms: Dictionary = GameState.world.get("rooms", {})
	var room_keys: Array = rooms.keys()
	room_keys.sort()
	var rooms_out: Dictionary = {}
	for rk in room_keys:
		rooms_out[str(rk)] = _room_snapshot(rooms[rk])
	var pool: Array = []
	for it in GameState.items:
		if it is Dictionary:
			pool.append({"id": str(it.get("id", "")), "used": bool(it.get("_used", false))})
	var pending: Dictionary = {}
	if not GameState.nextRoomEnter.is_empty():
		pending = {
			"dir": str(GameState.nextRoomEnter.get("dir", "")),
			"fromDir": str(GameState.nextRoomEnter.get("from_dir", "")),
			"target": _room_key(GameState.nextRoomEnter.get("room", {})),
		}
	var snap: Dictionary = {
		"schemaVersion": SNAPSHOT_VERSION,
		"digestVersion": DIGEST_VERSION,
		"gameVersion": Config.GAME_VERSION,
		"rulesetVersion": Config.RULESET_VERSION,
		"contentVersion": Config.CONTENT_VERSION,
		"tickRate": Config.TICK_RATE,
		"tick": GameState.tick,
		"seed": GameState.seed,
		"runStatus": GameState.state,
		"floor": GameState.floor,
		"runConfig": GameState.run_config.duplicate(true),
		"run": {
			"kills": GameState.kills,
			"combo": GameState.combo,
			"comboT": GameState.comboT,
			"bestCombo": GameState.bestCombo,
			"damageDealt": GameState.damageDealt,
			"itemsTaken": GameState.itemsTaken,
			"itemCounts": GameState.itemCounts.duplicate(),
			"roomsSeen": GameState.roomsSeen,
			"time": GameState.time,
			"runTimer": GameState.runTimer,
			"floorT": GameState.floorT,
			"rage": GameState.rage,
			"curse": GameState.curse.duplicate(true),
			"doorT": GameState.doorT,
			"doorPhase": GameState.doorPhase,
			"doorDir": GameState.doorDir,
			"doorDenyT": GameState.doorDenyT,
			"bossBarT": GameState.bossBarT,
			"hitstop": GameState.hitstop,
			"devilDealsTaken": GameState.devilDealsTaken,
			"dealsSkipped": GameState.dealsSkipped,
			"angelDealsTaken": GameState.angelDealsTaken,
			"floorDealBought": GameState.floorDealBought,
			"floorNoHitRooms": GameState.floorNoHitRooms,
			"floorHits": GameState.floorHits,
			"roomHits": GameState.roomHits,
			"runPool": GameState.run_pool.duplicate(),
			"ending": GameState.ending,
			"deepMode": GameState.deep_mode,
			"poolExhausted": GameState.poolExhausted,
			"chainBudgetHits": GameState.chainBudgetHits,
			"seenEnemies": GameState.seenEnemies.duplicate(),
		},
		"player": GameState.player.duplicate(true),
		"world": {
			"rooms": rooms_out,
			"start": _room_key(GameState.world.get("start", {})),
			"target": int(GameState.world.get("target", 0)),
			"floorIndex": int(GameState.world.get("floorIndex", GameState.floor)),
			"chapter": int(GameState.world.get("chapter", Floors.chapter_for(GameState.floor))),
			"code": str(GameState.world.get("code", Floors.code_for(GameState.floor))),
			"bossKey": str(GameState.world.get("bossKey", "")),
			"bossEncounter": str(GameState.world.get("bossEncounter", "")),
			"mainPath": (GameState.world.get("mainPath", []) as Array).duplicate(),
			"secretCandidate": (GameState.world.get("secretCandidate", {}) as Dictionary).duplicate(true),
			"secretFallback": str(GameState.world.get("secretFallback", "")),
			"secretOpened": bool(GameState.world.get("secretOpened", false)),
			"generation": (GameState.world.get("generation", {}) as Dictionary).duplicate(true),
		},
		"currentRoom": _room_key(GameState.room),
		"pendingTransition": pending,
		"tears": GameState.tears.duplicate(true),
		"bullets": GameState.bullets.duplicate(true),
		"itemPool": pool,
		"nextId": GameState.next_id_counter,
		"rng": Rng.state_snapshot(),
	}
	return canonicalize(snap) as Dictionary

static func canonical_json(data: Variant) -> String:
	return JSON.stringify(canonicalize(data), "", true, true)

static func digest_of_snapshot(snap: Dictionary) -> String:
	return canonical_json(snap).sha256_text()

static func state_digest() -> String:
	return digest_of_snapshot(state_snapshot())

## 递归生成字段级 diff：返回 [{path, expected, actual}]，最多 limit 条。
static func diff_snapshots(expected: Variant, actual: Variant, max_items: int = 80) -> Array:
	var out: Array = []
	_diff(canonicalize(expected), canonicalize(actual), "", out, max_items)
	return out

static func _diff(exp: Variant, act: Variant, path: String, out: Array, max_items: int) -> void:
	if out.size() >= max_items:
		return
	if typeof(exp) != typeof(act):
		out.append({"path": path if not path.is_empty() else "$", "expected": exp, "actual": act})
		return
	if exp is Dictionary:
		var e: Dictionary = exp
		var a: Dictionary = act
		var keys: Array = []
		for k in e.keys():
			keys.append(str(k))
		for k in a.keys():
			if not keys.has(str(k)):
				keys.append(str(k))
		keys.sort()
		for k in keys:
			if out.size() >= max_items:
				return
			var child: String = str(k) if path.is_empty() else path + "." + str(k)
			if not e.has(k):
				out.append({"path": child, "expected": null, "actual": a.get(k)})
			elif not a.has(k):
				out.append({"path": child, "expected": e.get(k), "actual": null})
			else:
				_diff(e.get(k), a.get(k), child, out, max_items)
		return
	if exp is Array:
		var ea: Array = exp
		var aa: Array = act
		var n := maxi(ea.size(), aa.size())
		if ea.size() != aa.size():
			out.append({"path": (path if not path.is_empty() else "$") + ".length", "expected": ea.size(), "actual": aa.size()})
		for i in range(n):
			if out.size() >= max_items:
				return
			var child := "%s[%d]" % [path, i]
			if out.size() >= max_items:
				return
			if i >= ea.size():
				out.append({"path": child, "expected": null, "actual": aa[i]})
			elif i >= aa.size():
				out.append({"path": child, "expected": ea[i], "actual": null})
			else:
				_diff(ea[i], aa[i], child, out, max_items)
		return
	if exp != act:
		out.append({"path": path if not path.is_empty() else "$", "expected": exp, "actual": act})
