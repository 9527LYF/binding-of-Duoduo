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
	}

static func gen_floor(floor_n: int, curse: Dictionary) -> Dictionary:
	var target: int = mini(11, 5 + floor_n)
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

	# 旧版在补分支之前取快照，后加的分支房不参与类型分配与装饰
	var all_rooms: Array = rooms.values()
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

	var dist_map := _bfs(rooms, start)
	var farthest: Dictionary = start
	var far_d := -1
	for r in all_rooms:
		var d: int = int(dist_map.get(key(r["gx"], r["gy"]), 0))
		if d > far_d:
			far_d = d
			farthest = r
	farthest["type"] = "boss"
	resize_room(farthest, Config.ROOM_COLS, Config.ROOM_ROWS)

	var candidates: Array = []
	for r in all_rooms:
		if String(r["type"]) == "combat" and int(dist_map.get(key(r["gx"], r["gy"]), 0)) >= 2:
			candidates.append(r)
	if candidates.is_empty():
		candidates = []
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
	if idx < candidates.size() and Rng.chance("generation", minf(0.9, 0.5 + floor_n * 0.12)):
		candidates[idx]["type"] = "treasure"
		idx += 1
	if idx < candidates.size():
		candidates[idx]["type"] = "shop"
		idx += 1
	if idx < candidates.size():
		candidates[idx]["type"] = "secret"
		candidates[idx]["hiddenFromMap"] = true
		idx += 1

	# 精英房：从全部 combat 房（含补分支）中分配，二层起确保每局都能遇到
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
	for r in rooms.values():
		var rtype := String(r["type"])
		if rtype != "start" and rtype != "boss":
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
	if type == "start" or type == "item":
		return
	if type == "treasure":
		room["chests"].append({
			"id": GameState.next_id(),
			"x": 3.0 * Config.TILE + 8.0, "y": 1.0 * Config.TILE + 8.0,
			"open": false, "locked": true,
			"item": GameState.roll_item("treasure"), "room": room,
		})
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
