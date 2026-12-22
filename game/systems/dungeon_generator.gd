class_name DungeonGenerator
## 地牢与房间生成：输出纯数据 Dictionary，由 main.gd 消费；每房使用独立坐标系。

const DIRS := {
	"n": Vector2i(0, -1), "s": Vector2i(0, 1),
	"e": Vector2i(1, 0), "w": Vector2i(-1, 0),
}
const OPPOSITE := {"n": "s", "s": "n", "e": "w", "w": "e"}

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
		"cursePaid": false, "sacrifice": {},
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

static func gen_floor(floor_n: int, curse: Dictionary) -> Dictionary:
	# P3-S：3 层保留；房间目标略有上调，保证宝藏/商店/隐藏/挑战等功能房可同时存在
	var target: int = mini(13, 6 + floor_n)
	if String(curse.get("id", "")) == "labyrinth":
		target += 2
	var rooms: Dictionary = {}
	var coords: Array = [Vector2i(0, 0)]
	var start: Dictionary = make_room(0, 0, "start")
	rooms[key(0, 0)] = start

	var guard := 0
	while rooms.size() < target and guard < 500:
		guard += 1
		var base: Vector2i = Rng.pick("generation", coords)
		var dname: String = Rng.pick("generation", DIRS.keys())
		var np: Vector2i = base + DIRS[dname]
		var k := key(np.x, np.y)
		if rooms.has(k):
			continue
		var room: Dictionary = make_room(np.x, np.y, "combat")
		rooms[k] = room
		coords.append(np)
		_connect(rooms, room, np)
		_ensure_connected(rooms, np)

	if Rng.chance("generation", 0.4):
		var extra_guard := 0
		while rooms.size() < target + 2 and extra_guard < 500:
			extra_guard += 1
			var base2: Vector2i = Rng.pick("generation", coords)
			var d2: String = Rng.pick("generation", DIRS.keys())
			var np2: Vector2i = base2 + DIRS[d2]
			var k2 := key(np2.x, np2.y)
			if rooms.has(k2):
				continue
			var r2: Dictionary = make_room(np2.x, np2.y, "combat")
			rooms[k2] = r2
			coords.append(np2)
			_connect(rooms, r2, np2)
			_ensure_connected(rooms, np2)

	# 修复 BUG-0005：所有分支房加入后再统一取 all_rooms，参与类型分配/装饰/词缀。
	var all_rooms: Array = rooms.values()
	var dist_map := _bfs(rooms, start)
	# Boss：最远房间中优先选择仍有空闲相邻格的一间（用于挂恶魔交易房）
	var ranked: Array = all_rooms.duplicate()
	ranked.sort_custom(func(a, b):
		var ka := key(int(a["gx"]), int(a["gy"]))
		var kb := key(int(b["gx"]), int(b["gy"]))
		var da := int(dist_map.get(ka, 0))
		var db := int(dist_map.get(kb, 0))
		if da != db:
			return da > db
		return ka < kb)
	var farthest: Dictionary = start
	var deal_dir := ""
	for r in ranked:
		if String(r["type"]) != "combat":
			continue
		var dd := _free_dir(rooms, Vector2i(int(r["gx"]), int(r["gy"])))
		if not dd.is_empty():
			farthest = r
			deal_dir = dd
			break
	if String(farthest["type"]) != "combat":
		# 极端兜底：所有房间四邻被占满时仍取最远普通房（没有交易房）
		for r in ranked:
			if String(r["type"]) == "combat":
				farthest = r
				break
	farthest["type"] = "boss"
	resize_room(farthest, Config.ROOM_COLS, Config.ROOM_ROWS)

	var candidates: Array = []
	for r in all_rooms:
		if String(r["type"]) == "combat":
			candidates.append(r)
	# 洗牌（旧版 sort(() => pick([-1,1]))）
	for i in range(candidates.size() - 1, 0, -1):
		var j := Rng.irnd("generation", 0, i)
		var tmp: Variant = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	var idx := 0
	if idx < candidates.size():
		candidates[idx]["type"] = "item"
		idx += 1
	if idx < candidates.size():
		candidates[idx]["type"] = "treasure"
		idx += 1
	if idx < candidates.size():
		candidates[idx]["type"] = "shop"
		idx += 1
	if idx < candidates.size():
		candidates[idx]["type"] = "secret"
		candidates[idx]["hiddenFromMap"] = true
		idx += 1
	# 挑战房：二层（1-2 口径）起每层 1 间，候选不足时跳过
	if floor_n >= 2 and idx < candidates.size():
		candidates[idx]["type"] = "challenge"
		idx += 1

	# 精英房：从剩余 combat 房（含补分支）中分配，二层起确保每局都能遇到
	var extra: Array = []
	for r in rooms.values():
		if String(r["type"]) == "combat":
			extra.append(r)
	for i in range(extra.size() - 1, 0, -1):
		var j := Rng.irnd("generation", 0, i)
		var tmp: Variant = extra[i]
		extra[i] = extra[j]
		extra[j] = tmp
	if not extra.is_empty() and floor_n >= 2:
		extra[0]["type"] = "elite"

	for r in all_rooms:
		decorate_room(r)

	# Boss 房旁挂恶魔交易房：初始 sealed，Boss 清场后开启（Combat.activate_boss_exit）
	if not deal_dir.is_empty():
		var bp := Vector2i(int(farthest["gx"]), int(farthest["gy"]))
		var dp: Vector2i = bp + DIRS[deal_dir]
		var dkey := key(dp.x, dp.y)
		if not rooms.has(dkey):
			var deal_room: Dictionary = make_room(dp.x, dp.y, "deal")
			deal_room["sealed"] = true
			rooms[dkey] = deal_room
			var bcell: Vector2i = door_cell(farthest, deal_dir)
			farthest["grid"][bcell.x][bcell.y] = Config.G_DOOR_OPEN
			farthest["doors"][deal_dir] = true
			var back_dir := String(OPPOSITE[deal_dir])
			var dcell: Vector2i = door_cell(deal_room, back_dir)
			deal_room["grid"][dcell.x][dcell.y] = Config.G_DOOR_OPEN
			deal_room["doors"][back_dir] = true

	for r in rooms.values():
		var rtype := String(r["type"])
		if rtype != "start" and rtype != "boss" and rtype != "deal":
			r["affix"] = RoomAffixes.roll(floor_n)
	return {"rooms": rooms, "start": start, "target": target}

static func _connect(rooms: Dictionary, room: Dictionary, np: Vector2i) -> void:
	for dname in DIRS.keys():
		var nb_pos: Vector2i = np + DIRS[dname]
		var nk := key(nb_pos.x, nb_pos.y)
		if rooms.has(nk):
			room["doors"][dname] = true
			var nb: Dictionary = rooms[nk]
			nb["doors"][OPPOSITE[dname]] = true
			var cell: Vector2i = door_cell(room, dname)
			room["grid"][cell.x][cell.y] = Config.G_DOOR_OPEN
			var ncell: Vector2i = door_cell(nb, OPPOSITE[dname])
			nb["grid"][ncell.x][ncell.y] = Config.G_DOOR_OPEN

static func _ensure_connected(rooms: Dictionary, np: Vector2i) -> void:
	var room: Dictionary = rooms[key(np.x, np.y)]
	for dname in DIRS.keys():
		var nb_pos: Vector2i = np + DIRS[dname]
		var nk := key(nb_pos.x, nb_pos.y)
		if not rooms.has(nk):
			continue
		room["doors"][dname] = true
		var nb: Dictionary = rooms[nk]
		nb["doors"][OPPOSITE[dname]] = true
		var cell: Vector2i = door_cell(room, dname)
		room["grid"][cell.x][cell.y] = Config.G_DOOR_OPEN
		var ncell: Vector2i = door_cell(nb, OPPOSITE[dname])
		nb["grid"][ncell.x][ncell.y] = Config.G_DOOR_OPEN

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

static func decorate_room(room: Dictionary) -> void:
	var grid: Array = room["grid"]
	var cols := room_cols(room)
	var rows := room_rows(room)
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
	if type == "start" or type == "item" or type == "deal" or type == "shop" or type == "challenge":
		if type == "shop" or type == "challenge":
			# 商店/挑战房只放少量装饰，保证中央交互区与出怪区干净
			var n2 := Rng.irnd("generation", 2, 4)
			for i in range(n2):
				var c2 := Rng.irnd("generation", 1, cols - 2)
				var r2 := Rng.irnd("generation", 1, rows - 2)
				if blocked.has(key(c2, r2)):
					continue
				grid[c2][r2] = Config.G_ROCK
		return
	if type == "treasure":
		# 安全宝藏房：装饰只放少量岩石，基座/上锁箱由 main._populate_room 生成
		return
	if type == "boss":
		grid[2][1] = Config.G_ROCK
		return
	var rocks := Rng.irnd("generation", 4, 8)
	var muds := Rng.irnd("generation", 1, 3)
	var grass := Rng.irnd("generation", 0, 3)
	for i in range(rocks + muds + grass):
		var c := Rng.irnd("generation", 1, cols - 2)
		var r := Rng.irnd("generation", 1, rows - 2)
		if blocked.has(key(c, r)):
			continue
		if i < rocks:
			grid[c][r] = Config.G_ROCK
		elif i < rocks + muds:
			grid[c][r] = Config.G_MUD
		else:
			grid[c][r] = Config.G_GRASS

## 世界坐标 -> 格子值；越界视为墙
static func tile_at(room: Dictionary, wx: float, wy: float) -> int:
	var c := int(floor(wx / Config.TILE))
	var r := int(floor(wy / Config.TILE))
	if c < 0 or r < 0 or c >= room_cols(room) or r >= room_rows(room):
		return Config.G_WALL
	return int(room["grid"][c][r])

static func point_hits_solid(room: Dictionary, wx: float, wy: float, fly: bool = false) -> bool:
	var t := tile_at(room, wx, wy)
	if t == Config.G_WALL:
		return true
	if t == Config.G_DOOR_OPEN and bool(room.get("locked", false)):
		return true
	if t == Config.G_ROCK and not fly:
		return true
	return false

static func is_mud(room: Dictionary, wx: float, wy: float, fly: bool = false) -> bool:
	return not fly and tile_at(room, wx, wy) == Config.G_MUD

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
