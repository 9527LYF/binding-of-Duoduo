class_name DungeonGenerator
## 地牢与房间生成：输出纯数据 Dictionary，由 main.gd 消费；每房使用独立坐标系。

const DIRS := {
	"n": Vector2i(0, -1), "s": Vector2i(0, 1),
	"e": Vector2i(1, 0), "w": Vector2i(-1, 0),
}
const OPPOSITE := {"n": "s", "s": "n", "e": "w", "w": "e"}
const DIR_ORDER := ["n", "e", "s", "w"]

static func key(gx: int, gy: int) -> String:
	return "%d,%d" % [gx, gy]

## 起点房 / Boss 房使用固定基线；普通房只在奇数档位内温和浮动，门格始终落在整数中线。
static func room_cols(room: Dictionary) -> int:
	return int(room.get("cols", Config.ROOM_COLS))

static func room_rows(room: Dictionary) -> int:
	return int(room.get("rows", Config.ROOM_ROWS))

static func room_w(room: Dictionary) -> float:
	return float(room_cols(room) * Config.TILE)

static func room_h(room: Dictionary) -> float:
	return float(room_rows(room) * Config.TILE)

static func mid_col(room: Dictionary) -> int:
	return (room_cols(room) - 1) / 2

static func mid_row(room: Dictionary) -> int:
	return (room_rows(room) - 1) / 2

static func door_cell(room: Dictionary, dname: String) -> Vector2i:
	var c := mid_col(room)
	var r := mid_row(room)
	match dname:
		"n": return Vector2i(c, 0)
		"s": return Vector2i(c, room_rows(room) - 1)
		"e": return Vector2i(room_cols(room) - 1, r)
		"w": return Vector2i(0, r)
	return Vector2i(c, r)

static func _gentle_dimension(base: int, variants: Array) -> int:
	if Rng.chance("generation", Config.ROOM_SIZE_BASE_CHANCE):
		return base
	return int(Rng.pick("generation", variants))

## Boss 是生成后才从普通房晋级的，因此要把它的网格恢复成固定基线尺寸。
static func resize_room(room: Dictionary, cols: int, rows: int) -> void:
	var old_cols := room_cols(room)
	var old_rows := room_rows(room)
	if old_cols == cols and old_rows == rows:
		return
	var grid: Array = []
	for c in range(cols):
		var col: Array = []
		for r in range(rows):
			var border := c == 0 or r == 0 or c == cols - 1 or r == rows - 1
			col.append(Config.G_WALL if border else Config.G_FLOOR)
		grid.append(col)
	room["cols"] = cols
	room["rows"] = rows
	room["grid"] = grid
	for dname in DIRS.keys():
		if not bool(room["doors"].get(dname, false)):
			continue
		var cell: Vector2i = door_cell(room, dname)
		grid[cell.x][cell.y] = Config.G_DOOR_OPEN

static func make_room(gx: int, gy: int, type: String) -> Dictionary:
	var fixed := type == "start" or type == "boss"
	var cols := Config.ROOM_COLS if fixed else _gentle_dimension(Config.ROOM_COLS, Config.ROOM_COLS_VARIANTS)
	var rows := Config.ROOM_ROWS if fixed else _gentle_dimension(Config.ROOM_ROWS, Config.ROOM_ROWS_VARIANTS)
	var grid: Array = []
	for c in range(cols):
		var col: Array = []
		for r in range(rows):
			var border := c == 0 or r == 0 or c == cols - 1 or r == rows - 1
			col.append(Config.G_WALL if border else Config.G_FLOOR)
		grid.append(col)
	return {
		"gx": gx, "gy": gy, "type": type, "cols": cols, "rows": rows, "grid": grid,
		"doors": {}, "locked": false, "visited": false, "cleared": false,
		"enemies": [], "chests": [], "pedestals": [], "shopItems": [],
		"droppedItems": [], "draws": [], "pickups": [], "bombs": [],
		"hiddenFromMap": false, "exit": false, "victory": false,
		"exitX": 0.0, "exitY": 0.0, "exitMag": 0.0,
		"bossId": -1, "shopkeep": {}, "unlockT": 0.0,
		"decorVariant": Rng.irnd("generation", 0, 99), "affix": "",
		"sealed": false, "challenge": {}, "dealOffers": [], "dealType": "",
		"cursePaid": false, "sacrifice": {}, "vaultPaid": false, "finalized": false,
	}

## 空闲相邻格方向（优先随机一个可用方向）；用于 Boss 房旁挂恶魔交易房。
static func _free_dir(rooms: Dictionary, pos: Vector2i) -> String:
	var free: Array = []
	for dname in ["n", "e", "s", "w"]:
		var np: Vector2i = pos + DIRS[dname]
		if not rooms.has(key(np.x, np.y)):
			free.append(dname)
	if free.is_empty():
		return ""
	return String(Rng.pick("generation", free))

static func _sorted_keys(d: Dictionary) -> Array:
	var ks: Array = d.keys()
	ks.sort()
	return ks

static func _degree(room: Dictionary) -> int:
	var n := 0
	for dname in DIR_ORDER:
		if bool((room.get("doors", {}) as Dictionary).get(dname, false)):
			n += 1
	return n

static func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := Rng.irnd("generation", 0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

static func _dir_between(a: Dictionary, b: Dictionary) -> String:
	var dx := int(b["gx"]) - int(a["gx"])
	var dy := int(b["gy"]) - int(a["gy"])
	for dname in DIR_ORDER:
		if DIRS[dname].x == dx and DIRS[dname].y == dy:
			return String(dname)
	return ""

## 生成器 v2 只按显式边连接房间：树状主干/岔路不会被网格上“碰巧相邻”自动加门。
static func _link_rooms(rooms: Dictionary, a: Dictionary, b: Dictionary, dname: String) -> void:
	a["doors"][dname] = true
	b["doors"][OPPOSITE[dname]] = true
	var ac: Vector2i = door_cell(a, dname)
	var bc: Vector2i = door_cell(b, String(OPPOSITE[dname]))
	a["grid"][ac.x][ac.y] = Config.G_DOOR_OPEN
	b["grid"][bc.x][bc.y] = Config.G_DOOR_OPEN

static func _unlink_rooms(a: Dictionary, b: Dictionary, dname: String) -> void:
	a["doors"].erase(dname)
	b["doors"].erase(OPPOSITE[dname])
	var ac: Vector2i = door_cell(a, dname)
	if ac.x > 0 and ac.y > 0 and ac.x < room_cols(a) - 1 and ac.y < room_rows(a) - 1:
		a["grid"][ac.x][ac.y] = Config.G_WALL

static func _free_dir_choices(rooms: Dictionary, pos: Vector2i) -> Array:
	var free: Array = []
	for dname in DIR_ORDER:
		var np: Vector2i = pos + DIRS[dname]
		if not rooms.has(key(np.x, np.y)):
			free.append(dname)
	return free

static func _build_trunk(rooms: Dictionary, start: Dictionary, steps: int) -> void:
	var cur: Dictionary = start
	for _i in range(steps):
		var choices: Array = _free_dir_choices(rooms, Vector2i(int(cur["gx"]), int(cur["gy"])))
		if choices.is_empty():
			break
		_shuffle(choices)
		var dname := String(choices[0])
		var np: Vector2i = Vector2i(int(cur["gx"]), int(cur["gy"])) + DIRS[dname]
		var nr: Dictionary = make_room(np.x, np.y, "combat")
		rooms[key(np.x, np.y)] = nr
		_link_rooms(rooms, cur, nr, dname)
		cur = nr

static func _add_branches(rooms: Dictionary, count: int, start_key: String) -> void:
	for _i in range(count):
		var preferred: Array = []
		var fallback_edges: Array = []
		for rk in _sorted_keys(rooms):
			var r: Dictionary = rooms[rk]
			for dname in _free_dir_choices(rooms, Vector2i(int(r["gx"]), int(r["gy"]))):
				var np: Vector2i = Vector2i(int(r["gx"]), int(r["gy"])) + DIRS[dname]
				var e := {"from": rk, "dir": dname, "x": np.x, "y": np.y}
				fallback_edges.append(e)
				# 优先把岔路接到非叶节点（主干内点/起点），保证每次新增岔路都增加死路数量。
				if _degree(r) >= 2 or String(rk) == start_key:
					preferred.append(e)
		var edges: Array = preferred if not preferred.is_empty() else fallback_edges
		if edges.is_empty():
			break
		var e: Dictionary = edges[Rng.irnd("generation", 0, edges.size() - 1)]
		var nr2: Dictionary = make_room(int(e["x"]), int(e["y"]), "combat")
		rooms[key(int(e["x"]), int(e["y"]))] = nr2
		_link_rooms(rooms, rooms[String(e["from"])], nr2, String(e["dir"]))

## 可容纳隐藏房的空格：必须至少贴邻 2 间非起点房间，且不能贴邻起点（避免开局即被揭示）。
static func _secret_pockets(rooms: Dictionary, start_key: String) -> Array:
	var seen: Dictionary = {}
	var out: Array = []
	for rk in _sorted_keys(rooms):
		var r: Dictionary = rooms[rk]
		var pos := Vector2i(int(r["gx"]), int(r["gy"]))
		for dname in DIR_ORDER:
			var np: Vector2i = pos + DIRS[dname]
			var nk := key(np.x, np.y)
			if rooms.has(nk) or seen.has(nk):
				continue
			seen[nk] = true
			var adj: Array = []
			var touches_start := false
			for d2 in DIR_ORDER:
				var np2: Vector2i = np + DIRS[d2]
				var nk2 := key(np2.x, np2.y)
				if not rooms.has(nk2):
					continue
				if nk2 == start_key:
					touches_start = true
				else:
					adj.append(nk2)
			if touches_start or adj.size() < RoomRules.SECRET_MIN_NORMAL_NEIGHBORS:
				continue
			var leaf_count := 0
			for ak in adj:
				if _degree(rooms[ak]) == 1:
					leaf_count += 1
			out.append({"x": np.x, "y": np.y, "anchors": adj, "leafCount": leaf_count})
	out.sort_custom(func(a, b):
		if int(a["leafCount"]) != int(b["leafCount"]):
			return int(a["leafCount"]) < int(b["leafCount"])
		return key(int(a["x"]), int(a["y"])) < key(int(b["x"]), int(b["y"])))
	return out

static func _select_boss(rooms: Dictionary, start: Dictionary, protected: Array, secret_key: String) -> Dictionary:
	var start_key := key(int(start["gx"]), int(start["gy"]))
	var dist_map := _bfs(rooms, start)
	var max_dist := -1
	for rk in _sorted_keys(rooms):
		if rk == start_key or rk == secret_key:
			continue
		max_dist = maxi(max_dist, int(dist_map.get(rk, -1)))
	if max_dist < 0:
		return {}
	if not secret_key.is_empty() and int(dist_map.get(secret_key, -1)) > max_dist:
		return {}
	# 优先“最远 + 叶子 + 有空邻格（可挂交易房）”，其次“最远 + 叶子”，最后任意最远房。
	var tiers: Array = [[], [], []]
	for rk in _sorted_keys(rooms):
		if rk == start_key or rk == secret_key or protected.has(rk):
			continue
		var r: Dictionary = rooms[rk]
		if String(r["type"]) != "combat":
			continue
		if int(dist_map.get(rk, -1)) != max_dist:
			continue
		var leaf := _degree(r) == 1
		var has_free := not _free_dir_choices(rooms, Vector2i(int(r["gx"]), int(r["gy"]))).is_empty()
		var tier := 0 if (leaf and has_free) else (1 if leaf else 2)
		tiers[tier].append(rk)
	for t in tiers:
		if not (t as Array).is_empty():
			return {"key": String(t[0]), "dist": max_dist}
	return {}

static func _path_keys(rooms: Dictionary, start_key: String, goal_key: String) -> Array:
	var parent: Dictionary = {start_key: ""}
	var queue: Array = [start_key]
	var head := 0
	while head < queue.size():
		var ck := String(queue[head])
		head += 1
		if ck == goal_key:
			break
		var cr: Dictionary = rooms[ck]
		for dname in DIR_ORDER:
			if not bool((cr.get("doors", {}) as Dictionary).get(dname, false)):
				continue
			var np: Vector2i = Vector2i(int(cr["gx"]), int(cr["gy"])) + DIRS[dname]
			var nk := key(np.x, np.y)
			if not rooms.has(nk) or parent.has(nk):
				continue
			parent[nk] = ck
			queue.append(nk)
	if not parent.has(goal_key):
		return []
	var rev: Array = []
	var cur := goal_key
	while not cur.is_empty():
		rev.append(cur)
		cur = String(parent[cur])
	rev.reverse()
	return rev

static func _combat_candidates(rooms: Dictionary, protected: Dictionary, main_path: Array,
		off_main_only: bool, dead_only: bool) -> Array:
	var out: Array = []
	for rk in _sorted_keys(rooms):
		if protected.has(rk):
			continue
		var r: Dictionary = rooms[rk]
		if String(r["type"]) != "combat":
			continue
		if off_main_only and main_path.has(rk):
			continue
		if dead_only and _degree(r) != 1:
			continue
		out.append(rk)
	return out

static func _secret_candidate_record(rooms: Dictionary, anchors: Array, sec: Dictionary, skey: String) -> Dictionary:
	# P6.2：隐藏房初始不连通任何门；为每个锚点记录可炸开的裂纹门格（entries）。
	var entries: Array = []
	for raw_ak in anchors:
		var ak := String(raw_ak)
		if not rooms.has(ak):
			continue
		var ar: Dictionary = rooms[ak]
		var dname := _dir_between(ar, sec)
		if dname.is_empty():
			continue
		var from_cell: Vector2i = door_cell(ar, dname)
		var back := String(OPPOSITE[dname])
		var to_cell: Vector2i = door_cell(sec, back)
		entries.append({
			"from": ak, "dir": dname, "fromCell": [from_cell.x, from_cell.y],
			"toDir": back, "toCell": [to_cell.x, to_cell.y],
		})
	var first: Dictionary = entries[0] if not entries.is_empty() else {}
	return {
		"from": String(first.get("from", anchors[0] if not anchors.is_empty() else "")), "to": skey,
		"dir": String(first.get("dir", "")), "fromCell": first.get("fromCell", []),
		"toDir": String(first.get("toDir", "")), "toCell": first.get("toCell", []),
		"anchors": anchors.duplicate(), "entries": entries,
	}

static func gen_floor(floor_n: int, curse: Dictionary) -> Dictionary:
	var fdef := Floors.def(floor_n)
	var base_target := int(fdef.get("roomCountTarget", 10))
	var extra_branches := 0
	if String(curse.get("id", "")) == "labyrinth":
		extra_branches += 2
	if Rng.chance("generation", float(fdef.get("branchExtraChance", 0.4))):
		extra_branches += int(fdef.get("branchExtraRooms", 2))
	var target := base_target + extra_branches
	# 9 个基础岔路死路：足够 item/treasure/shop/challenge/elite、诅咒/牺牲与隐藏房 2 锚点。
	var main_rooms := maxi(3, base_target - 10)
	var branch_count := maxi(4, target - 1 - main_rooms)
	var rooms: Dictionary = {}
	var start_key := key(0, 0)
	var start: Dictionary = {}
	var secret_key := ""
	var secret_anchors: Array = []
	var secret_candidate: Dictionary = {}
	var secret_fallback := ""
	var boss_info: Dictionary = {}
	# 布局重试：随机主干/岔路可能把网格填得没有“贴邻两间普通房”的空格；重排直到约束可满足。
	for _attempt in range(64):
		rooms = {}
		start = make_room(0, 0, "start")
		rooms[start_key] = start
		_build_trunk(rooms, start, main_rooms - 1)
		_add_branches(rooms, branch_count, start_key)
		secret_key = ""
		secret_anchors = []
		secret_candidate = {}
		boss_info = {}
		# 隐藏房：先找一个可贴邻 ≥2 间普通房的空格，再把该空格挂到两个锚点。
		for pocket in _secret_pockets(rooms, start_key):
			var sp := Vector2i(int(pocket["x"]), int(pocket["y"]))
			var sk := key(sp.x, sp.y)
			var adj: Array = (pocket["anchors"] as Array).duplicate()
			var non_leaf: Array = []
			var leaves: Array = []
			for ak in adj:
				if _degree(rooms[ak]) == 1:
					leaves.append(ak)
				else:
					non_leaf.append(ak)
			non_leaf.sort()
			leaves.sort()
			var ordered: Array = non_leaf + leaves
			var anchors: Array = [ordered[0], ordered[1]]
			var sec: Dictionary = make_room(sp.x, sp.y, "secret")
			sec["hiddenFromMap"] = true
			rooms[sk] = sec
			# P6.2：真隐藏房——初始保持墙体（不 _link_rooms），必须炸弹命中锚点门格裂纹才开门。
			var bi := _select_boss(rooms, start, anchors, sk)
			if bi.is_empty():
				rooms.erase(sk)
				continue
			secret_key = sk
			secret_anchors = anchors
			secret_candidate = _secret_candidate_record(rooms, anchors, sec, sk)
			boss_info = bi
			break
		if not secret_key.is_empty():
			break

	if secret_key.is_empty():
		# 约束回退（结果写入 world.secretFallback 供审计/测试）：贴一个单门隐藏房。
		secret_fallback = "no_two_anchor_pocket"
		for rk in _sorted_keys(rooms):
			var rr: Dictionary = rooms[rk]
			var fd := _free_dir(rooms, Vector2i(int(rr["gx"]), int(rr["gy"])))
			if fd.is_empty():
				continue
			var np3: Vector2i = Vector2i(int(rr["gx"]), int(rr["gy"])) + DIRS[fd]
			var sk3 := key(np3.x, np3.y)
			var sec3: Dictionary = make_room(np3.x, np3.y, "secret")
			sec3["hiddenFromMap"] = true
			rooms[sk3] = sec3
			secret_key = sk3
			secret_anchors = [rk]
			secret_candidate = _secret_candidate_record(rooms, secret_anchors, sec3, sk3)
			break
		boss_info = _select_boss(rooms, start, secret_anchors, secret_key)
		if boss_info.is_empty():
			boss_info = _select_boss(rooms, start, [], secret_key)

	if secret_key.is_empty() or boss_info.is_empty():
		# 极端兜底：数据表下不应触发；保持返回结构可审计而不崩溃。
		secret_fallback = "generation_failed"
		return {"rooms": rooms, "start": start, "target": target, "floorIndex": floor_n,
			"chapter": Floors.chapter_for(floor_n), "code": Floors.code_for(floor_n),
			"bossKey": "", "bossEncounter": Floors.encounter_for(floor_n), "mainPath": [],
			"secretCandidate": {}, "secretFallback": secret_fallback,
			"generation": {"baseTarget": base_target, "target": target, "extraBranches": extra_branches,
				"rolls": {"curse": false, "sacrifice": false, "vault": false}, "fallbacks": ["generation_failed"]}}

	var boss_key := String(boss_info["key"])
	var farthest: Dictionary = rooms[boss_key]
	farthest["type"] = "boss"
	resize_room(farthest, Config.ROOM_COLS, Config.ROOM_ROWS)
	var main_path := _path_keys(rooms, start_key, boss_key)
	var protected: Dictionary = {secret_key: true}
	for ak in secret_anchors:
		protected[String(ak)] = true
	var fallbacks: Array = []
	if not secret_fallback.is_empty():
		fallbacks.append(secret_fallback)

	# 死路优先：item / treasure / shop 先占死路，再按优先级分配其余房型。
	for rt in ["item", "treasure", "shop"]:
		var cands: Array = _combat_candidates(rooms, protected, main_path, false, true)
		if cands.is_empty():
			cands = _combat_candidates(rooms, protected, main_path, false, false)
			fallbacks.append("%s_not_dead_end" % rt)
		if cands.is_empty():
			fallbacks.append("%s_missing" % rt)
			continue
		_shuffle(cands)
		rooms[cands[0]]["type"] = rt

	if floor_n >= RoomRules.CHALLENGE_MIN_FLOOR:
		var ch_cands: Array = _combat_candidates(rooms, protected, main_path, true, true)
		if ch_cands.is_empty():
			ch_cands = _combat_candidates(rooms, protected, main_path, true, false)
			if not ch_cands.is_empty():
				fallbacks.append("challenge_not_dead_end")
		if ch_cands.is_empty():
			ch_cands = _combat_candidates(rooms, protected, main_path, false, true)
			if not ch_cands.is_empty():
				fallbacks.append("challenge_on_main")
		if ch_cands.is_empty():
			fallbacks.append("challenge_missing")
		else:
			_shuffle(ch_cands)
			rooms[ch_cands[0]]["type"] = "challenge"

	var vault_roll := RoomRules.should_spawn_vault(floor_n)
	var vault_placed := false
	if vault_roll:
		var vc: Array = _combat_candidates(rooms, protected, main_path, true, true)
		if not vc.is_empty():
			_shuffle(vc)
			rooms[vc[0]]["type"] = "vault"
			vault_placed = true

	var rolls := {"curse": false, "sacrifice": false, "vault": vault_placed}
	for special in ["curse", "sacrifice"]:
		var hit := false
		if special == "curse":
			hit = RoomRules.should_spawn_curse(floor_n)
		else:
			hit = RoomRules.should_spawn_sacrifice(floor_n)
		rolls[special] = hit
		if not hit:
			continue
		var sc: Array = _combat_candidates(rooms, protected, main_path, true, true)
		if sc.is_empty():
			sc = _combat_candidates(rooms, protected, main_path, false, true)
		if sc.is_empty():
			sc = _combat_candidates(rooms, protected, main_path, false, false)
		if sc.is_empty():
			fallbacks.append("%s_missing" % special)
			continue
		_shuffle(sc)
		rooms[sc[0]]["type"] = special

	if floor_n >= RoomRules.ELITE_MIN_FLOOR:
		var el: Array = _combat_candidates(rooms, protected, main_path, false, true)
		if el.is_empty():
			el = _combat_candidates(rooms, protected, main_path, false, false)
		if el.is_empty():
			fallbacks.append("elite_missing")
		else:
			_shuffle(el)
			rooms[el[0]]["type"] = "elite"

	# 新房间骨架状态先写入（P3-C 再执行支付/领奖）。
	for rk2 in _sorted_keys(rooms):
		var r2: Dictionary = rooms[rk2]
		if String(r2["type"]) == "curse" or String(r2["type"]) == "sacrifice" or String(r2["type"]) == "vault":
			Rooms.init_state(r2)

	# Boss 房旁挂恶魔交易房：初始 sealed，Boss 清场后开启（Combat.activate_boss_exit）。
	var deal_dir := _free_dir(rooms, Vector2i(int(farthest["gx"]), int(farthest["gy"])))
	if not deal_dir.is_empty():
		var bp := Vector2i(int(farthest["gx"]), int(farthest["gy"]))
		var dp: Vector2i = bp + DIRS[deal_dir]
		var dkey := key(dp.x, dp.y)
		if not rooms.has(dkey):
			var deal_room: Dictionary = make_room(dp.x, dp.y, "deal")
			deal_room["sealed"] = true
			rooms[dkey] = deal_room
			_link_rooms(rooms, farthest, deal_room, deal_dir)

	# 所有房间（含分支/隐藏/交易）都加入后统一 finalize：装饰、词缀、标记。
	for rk3 in _sorted_keys(rooms):
		var r3: Dictionary = rooms[rk3]
		decorate_room(r3, floor_n)
		var rt3 := String(r3["type"])
		if rt3 != "start" and rt3 != "boss" and rt3 != "deal":
			r3["affix"] = RoomAffixes.roll(floor_n)
		r3["finalized"] = true

	var generation := {
		"baseTarget": base_target, "target": target, "extraBranches": extra_branches,
		"mainRooms": main_rooms, "branchCount": branch_count,
		"rolls": rolls, "fallbacks": fallbacks,
	}
	return {
		"rooms": rooms, "start": start, "target": target,
		"floorIndex": floor_n, "chapter": Floors.chapter_for(floor_n),
		"code": Floors.code_for(floor_n), "bossKey": boss_key,
		"bossEncounter": Floors.encounter_for(floor_n),
		"mainPath": main_path, "secretCandidate": secret_candidate,
		"secretFallback": secret_fallback, "generation": generation,
	}

static func _bfs(rooms: Dictionary, start: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var queue: Array = [start]
	out[key(start["gx"], start["gy"])] = 0
	var head := 0
	while head < queue.size():
		var r: Dictionary = queue[head]
		head += 1
		var d: int = int(out[key(r["gx"], r["gy"])])
		for dname in DIRS.keys():
			if not bool(r["doors"].get(dname, false)):
				continue
			var np: Vector2i = Vector2i(int(r["gx"]), int(r["gy"])) + DIRS[dname]
			var k := key(np.x, np.y)
			if not rooms.has(k) or out.has(k):
				continue
			out[k] = d + 1
			queue.append(rooms[k])
	return out

static func decorate_room(room: Dictionary, floor_n: int = 1) -> void:
	var grid: Array = room["grid"]
	var cols := room_cols(room)
	var rows := room_rows(room)
	var theme := Floors.theme_for(floor_n)
	var blocked: Dictionary = {}
	for dname in room["doors"].keys():
		var c: Vector2i = door_cell(room, dname)
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				blocked[key(c.x + dx, c.y + dy)] = true
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			blocked[key(mid_col(room) + dx, mid_row(room) + dy)] = true
	var type: String = room["type"]
	if type == "start" or type == "item" or type == "deal":
		room["layout"] = "open"
		return
	if type == "shop" or type == "challenge" or type == "treasure":
		# 商店/挑战/宝藏房保持中央交互区干净，只在边角放 1-3 个主题装饰（可被模板跳过则退回空）。
		room["layout"] = "clean"
		return
	if type == "boss":
		var bid := RoomLayouts.apply_boss(grid, room, blocked, theme)
		if bid.is_empty():
			grid[2][1] = Config.G_ROCK
		room["layout"] = bid if not bid.is_empty() else "boss_default"
		return
	var placed := 0
	if type == "curse" or type == "sacrifice" or type == "vault" or type == "secret" or type == "combat" or type == "elite":
		room["layout"] = RoomLayouts.apply_template(grid, room, blocked, theme, floor_n)
		placed = 1 if not String(room["layout"]).is_empty() else 0
		if placed == 0:
			room["layout"] = "random"
	else:
		room["layout"] = "random"
	if placed == 0:
		# 回退：按主题随机少量装饰
		var rocks := Rng.irnd("generation", 4, 8)
		var extra := Rng.irnd("generation", 1, 3)
		var grass := Rng.irnd("generation", 0, 3)
		for i in range(rocks + extra + grass):
			var c := Rng.irnd("generation", 1, cols - 2)
			var r := Rng.irnd("generation", 1, rows - 2)
			if blocked.has(key(c, r)):
				continue
			if i < rocks:
				grid[c][r] = Config.G_ROCK
			elif i < rocks + extra:
				grid[c][r] = Config.G_ICE if theme == 2 else (Config.G_LAVA if theme == 3 else Config.G_MUD)
			else:
				grid[c][r] = Config.G_GRASS
			placed += 1
	if placed == 0:
		# finalize 保底：至少放 1 个装饰格（普通房不出现“空壳”）。
		for c2 in range(1, cols - 1):
			for r2 in range(1, rows - 1):
				if not blocked.has(key(c2, r2)):
					grid[c2][r2] = Config.G_ROCK
					placed = 1
					break
			if placed > 0:
				break

## 世界坐标 -> 格子值；越界视为墙
static func tile_at(room: Dictionary, wx: float, wy: float) -> int:
	var c := int(floor(wx / Config.TILE))
	var r := int(floor(wy / Config.TILE))
	if c < 0 or r < 0 or c >= room_cols(room) or r >= room_rows(room):
		return Config.G_WALL
	return int(room["grid"][c][r])

## P6：开放门洞的通行走廊（只对玩家碰撞生效；锁定房间不走走廊）。
## 视觉门洞只有 1 格宽（16px），而玩家半径 7px，原本需要上下对齐在 2px 内才能进门；
## 这里把门洞两侧的墙在门中心 ±DOOR_PASS_HALF 的范围内视作可通行，消除反复卡门。
static func in_open_door_corridor(room: Dictionary, wx: float, wy: float) -> bool:
	if room.is_empty() or bool(room.get("locked", false)):
		return false
	var doors: Dictionary = room.get("doors", {})
	if doors.is_empty():
		return false
	for dname in DIRS.keys():
		if not bool(doors.get(dname, false)):
			continue
		var dc: Vector2i = door_cell(room, dname)
		var cx := (float(dc.x) + 0.5) * float(Config.TILE)
		var cy := (float(dc.y) + 0.5) * float(Config.TILE)
		if dname == "e" or dname == "w":
			if absf(wy - cy) <= Config.DOOR_PASS_HALF and absf(wx - cx) <= float(Config.TILE) * 1.5:
				return true
		else:
			if absf(wx - cx) <= Config.DOOR_PASS_HALF and absf(wy - cy) <= float(Config.TILE) * 1.5:
				return true
	return false

static func point_hits_solid(room: Dictionary, wx: float, wy: float, fly: bool = false,
		door_grace: bool = false) -> bool:
	var t := tile_at(room, wx, wy)
	if t == Config.G_WALL:
		if door_grace and in_open_door_corridor(room, wx, wy):
			return false
		return true
	if t == Config.G_DOOR_OPEN and bool(room.get("locked", false)):
		return true
	if t == Config.G_ROCK and not fly:
		return true
	return false

## 炸弹清岩：仅把爆炸半径内的 G_ROCK 变成 G_FLOOR，不伤墙/门/其他实体。
## 返回被清除岩石的中心坐标数组（矿工帽资源掉落用；顺序固定：列升序、行升序）。
static func clear_rocks_at(room: Dictionary, bx: float, by: float, radius: float) -> Array:
	var grid: Array = room.get("grid", [])
	if grid.is_empty():
		return []
	var cols := room_cols(room)
	var rows := room_rows(room)
	var out: Array = []
	for c in range(1, cols - 1):
		for r in range(1, rows - 1):
			if int(grid[c][r]) != Config.G_ROCK:
				continue
			var dx := (float(c) + 0.5) * Config.TILE - bx
			var dy := (float(r) + 0.5) * Config.TILE - by
			if dx * dx + dy * dy <= radius * radius:
				grid[c][r] = Config.G_FLOOR
				out.append(Vector2((float(c) + 0.5) * Config.TILE, (float(r) + 0.5) * Config.TILE))
	return out

static func clear_rocks(room: Dictionary, bx: float, by: float, radius: float) -> int:
	return clear_rocks_at(room, bx, by, radius).size()

## 热熔粉：把爆炸范围内泥沼/冰面/熔岩变为普通地板，返回转换格数。
static func convert_hazards_at(room: Dictionary, bx: float, by: float, radius: float) -> int:
	var grid: Array = room.get("grid", [])
	if grid.is_empty():
		return 0
	var cols := room_cols(room)
	var rows := room_rows(room)
	var changed := 0
	for c in range(1, cols - 1):
		for r in range(1, rows - 1):
			var t := int(grid[c][r])
			if t != Config.G_MUD and t != Config.G_ICE and t != Config.G_LAVA:
				continue
			var dx := (float(c) + 0.5) * Config.TILE - bx
			var dy := (float(r) + 0.5) * Config.TILE - by
			if dx * dx + dy * dy <= radius * radius:
				grid[c][r] = Config.G_FLOOR
				changed += 1
	return changed

## 隐藏门爆破：只有候选 from 房内的炸弹命中 fromCell 半径时才打通，且双向门/网格/隐藏状态一起更新。
static func open_secret_if_bomb(room: Dictionary, bx: float, by: float) -> bool:
	var cand: Dictionary = GameState.world.get("secretCandidate", {})
	if cand.is_empty():
		return false
	if bool(GameState.world.get("secretOpened", false)):
		return false
	var entries: Array = cand.get("entries", [])
	if entries.is_empty():
		entries = [{
			"from": cand.get("from", ""), "dir": cand.get("dir", ""),
			"fromCell": cand.get("fromCell", []), "toDir": cand.get("toDir", ""), "toCell": cand.get("toCell", []),
		}]
	var here := key(int(room.get("gx", 0)), int(room.get("gy", 0)))
	var hit_entry: Dictionary = {}
	for raw_e in entries:
		var e: Dictionary = raw_e
		if String(e.get("from", "")) != here:
			continue
		var fc: Array = e.get("fromCell", [])
		if fc.size() < 2:
			continue
		var cx := (float(fc[0]) + 0.5) * Config.TILE
		var cy := (float(fc[1]) + 0.5) * Config.TILE
		if Vector2(bx - cx, by - cy).length() <= Config.BOMB_RADIUS:
			hit_entry = e
			break
	if hit_entry.is_empty():
		return false
	var rooms: Dictionary = GameState.world.get("rooms", {})
	var to_room: Dictionary = rooms.get(String(cand.get("to", "")), {})
	if to_room.is_empty():
		return false
	var opened_any := false
	for raw_e2 in entries:
		var e2: Dictionary = raw_e2
		var from_room: Dictionary = rooms.get(String(e2.get("from", "")), {})
		var d1 := String(e2.get("dir", ""))
		var d2 := String(e2.get("toDir", ""))
		if from_room.is_empty() or d1.is_empty() or d2.is_empty():
			continue
		from_room["doors"][d1] = true
		to_room["doors"][d2] = true
		var fc2: Array = e2.get("fromCell", [])
		if fc2.size() >= 2:
			from_room["grid"][int(fc2[0])][int(fc2[1])] = Config.G_DOOR_OPEN
		var tc2: Array = e2.get("toCell", [])
		if tc2.size() >= 2:
			to_room["grid"][int(tc2[0])][int(tc2[1])] = Config.G_DOOR_OPEN
		opened_any = true
	if not opened_any:
		return false
	to_room["hiddenFromMap"] = false
	GameState.world["secretOpened"] = true
	return true

static func is_mud(room: Dictionary, wx: float, wy: float, fly: bool = false) -> bool:
	return not fly and tile_at(room, wx, wy) == Config.G_MUD

static func is_ice(room: Dictionary, wx: float, wy: float, fly: bool = false) -> bool:
	return not fly and tile_at(room, wx, wy) == Config.G_ICE

static func is_lava(room: Dictionary, wx: float, wy: float, fly: bool = false) -> bool:
	return not fly and tile_at(room, wx, wy) == Config.G_LAVA

## 把掉落物/心/脱落主动等落点收进可到达的房间内圈（避开墙体/岩石等实心格）。
## 纯函数（不消费随机数、不依赖表现层）：边缘取 margin 内缩；若落点实心则按固定 8px 环搜索最近可站立点。
static func safe_point(room: Dictionary, x: float, y: float, margin: float = 24.0) -> Vector2:
	if room.is_empty():
		return Vector2(x, y)
	var rw := room_w(room)
	var rh := room_h(room)
	var lo_x := minf(margin, rw * 0.5)
	var lo_y := minf(margin, rh * 0.5)
	var hi_x := maxf(lo_x, rw - margin)
	var hi_y := maxf(lo_y, rh - margin)
	var cx := clampf(x, lo_x, hi_x)
	var cy := clampf(y, lo_y, hi_y)
	if not point_hits_solid(room, cx, cy):
		return Vector2(cx, cy)
	for ring in range(1, 9):
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var nx := clampf(cx + float(dx) * 8.0, lo_x, hi_x)
				var ny := clampf(cy + float(dy) * 8.0, lo_y, hi_y)
				if not point_hits_solid(room, nx, ny):
					return Vector2(nx, ny)
	return Vector2(rw * 0.5, rh * 0.5)
