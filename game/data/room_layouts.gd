class_name RoomLayouts
## 房间布局模板（P4）：按章节主题提供 7×11 的装饰/地形母版，生成器居中盖印并跳过门区/中央安全区。
## 字符：. 空 / # 岩石 / ~ 泥沼 / , 草 / i 冰面 / l 熔岩。
## 只在模板字符非空且未被 blocked 时写入；保证不阻断门到中央的通道。

const TEMPLATES := {
	1: [
		["##.......##", "#.........#", "....~.~....", "..#.....#..", "....~.~....", "#.........#", "##.......##"],
		["...#...#...", ".#.......#.", "...........", "..~~...~~..", "...........", ".#.......#.", "...#...#..."],
		["#..........","..~.....#..", "....#.#....", "...........", "....#.#....", "..~.....#..", "#.........#"],
		["#...#...#..", "...........", ".~..~.~..~.", "...........", ".~..~.~..~.", "...........", "..#...#...#"],
	],
	2: [
		["ii.......ii", "i.#.....#.i", "...........", "..#.i.i.#..", "...........", "i.#.....#.i", "ii.......ii"],
		["....###....", "..i.....#i.", "....#.#....", "i..#...#..i", "....#.#....", ".i#.....i..", "....###...."],
		["i.i..i..i.i", "...........", "..#..i..#..", "i..i...i..i", "..#..i..#..", "...........", "i.i..i..i.i"],
		["#i.......i#", "...........", "..i.#.#.i..", "...........", "..i.#.#.i..", "...........", "#i.......i#"],
	],
	3: [
		["ll.......ll", "l.#.....#.l", "...........", "..#.l.l.#..", "...........", "l.#.....#.l", "ll.......ll"],
		["....###....", "..#......#.", ".l..l...l..", "..#......#.", ".l..l...l..", "..#......#.", "....###...."],
		["l.l..l..l.l", "...........", "..#..l..#..", "l..l...l..l", "..#..l..#..", "...........", "l.l..l..l.l"],
		["#l.......l#", "...........", "..l.#.#.l..", "...........", "..l.#.#.l..", "...........", "#l.......l#"],
	],
}

const TILE_BY_CHAR := {
	"#": Config.G_ROCK, "~": Config.G_MUD, ",": Config.G_GRASS,
	"i": Config.G_ICE, "l": Config.G_LAVA,
}

const BOSS_TEMPLATES := {
	1: ["#.........#", "...........", "....~......", "...........", "#.........#"],
	2: ["i.........#", "...........", "....i.i....", "...........", "#.........i"],
	3: ["l.........#", "...........", "....l.l....", "...........", "#.........l"],
}

static func template_count(theme: int) -> int:
	return (TEMPLATES.get(theme, TEMPLATES[1]) as Array).size()

static func stamp_rows(grid: Array, room: Dictionary, rows: Array, blocked: Dictionary, theme: int, budget: int = 99) -> int:
	var cols := DungeonGenerator.room_cols(room)
	var nrows := DungeonGenerator.room_rows(room)
	var th := rows.size()
	var tw := 0
	for row in rows:
		tw = maxi(tw, String(row).length())
	var c0 := int((cols - tw) / 2)
	var r0 := int((nrows - th) / 2)
	var placed := 0
	for ry in range(th):
		var line := String(rows[ry])
		for rx in range(line.length()):
			var ch := line.substr(rx, 1)
			if ch == "." or ch == " ":
				continue
			var c := c0 + rx
			var r := r0 + ry
			if c < 1 or r < 1 or c > cols - 2 or r > nrows - 2:
				continue
			if blocked.has(DungeonGenerator.key(c, r)):
				continue
			var tile := int(TILE_BY_CHAR.get(ch, -1))
			if tile < 0:
				continue
			# 只覆盖空地板，保留已有门/装饰
			if int(grid[c][r]) != Config.G_FLOOR:
				continue
			grid[c][r] = tile
			placed += 1
			if placed >= budget:
				return placed
	return placed

## 按主题给普通房落一个模板；返回模板 id。
static func apply_template(grid: Array, room: Dictionary, blocked: Dictionary, theme: int, floor_n: int) -> String:
	var list: Array = TEMPLATES.get(theme, TEMPLATES[1])
	if list.is_empty():
		return ""
	var idx := Rng.irnd("generation", 0, list.size() - 1)
	var placed := stamp_rows(grid, room, list[idx], blocked, theme)
	if placed == 0:
		# 兜底：随机少量本主题地形
		placed = _scatter(grid, room, blocked, theme)
	return "%s_%d" % ["tpl", idx] if placed > 0 else ""

static func apply_boss(grid: Array, room: Dictionary, blocked: Dictionary, theme: int) -> String:
	var rows: Array = BOSS_TEMPLATES.get(theme, BOSS_TEMPLATES[1])
	var placed := stamp_rows(grid, room, rows, blocked, theme)
	return "boss_%d" % theme if placed > 0 else ""

static func _scatter(grid: Array, room: Dictionary, blocked: Dictionary, theme: int) -> int:
	var cols := DungeonGenerator.room_cols(room)
	var nrows := DungeonGenerator.room_rows(room)
	var placed := 0
	for i in range(4):
		var c := Rng.irnd("generation", 1, cols - 2)
		var r := Rng.irnd("generation", 1, nrows - 2)
		if blocked.has(DungeonGenerator.key(c, r)) or int(grid[c][r]) != Config.G_FLOOR:
			continue
		match int(Rng.irnd("generation", 0, 2)):
			0:
				grid[c][r] = Config.G_ROCK
			1:
				grid[c][r] = Config.G_ICE if theme == 2 else (Config.G_LAVA if theme == 3 else Config.G_MUD)
			_:
				grid[c][r] = Config.G_GRASS
		placed += 1
	return placed
