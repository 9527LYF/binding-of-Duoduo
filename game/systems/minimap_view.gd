class_name MinimapView
## 小地图表现层状态（不改 GameState / 摘要 / 回放）：
## - 已访问房间：完整显示房型与图标
## - 相邻未访问房间：仅当相邻房间已「完成探索」且门连通时显示轮廓与房型提示
##   （起点房 / 安全事件房 / 已清房算已完成；仍在战斗中的锁门房不提前揭示下一间）
## - 隐藏房（hiddenFromMap）在未被发现前不显示

const PANEL_X := 762.0
const PANEL_Y := 54.0
const PANEL_W := 188.0
const PANEL_H := 142.0
const PAD_X := 9.0
const HEADER_H := 21.0
const PAD_BOTTOM := 9.0

const DIRS := {
	"n": Vector2i(0, -1), "s": Vector2i(0, 1),
	"e": Vector2i(1, 0), "w": Vector2i(-1, 0),
}
const DIR_ORDER := ["n", "e", "s", "w"]
## 进入后即可继续揭示邻房的非战斗房型（起点房亦同）。
const SAFE_TYPES := ["start", "item", "treasure", "shop", "vault", "deal", "secret", "curse", "sacrifice"]

static func key(gx: int, gy: int) -> String:
	return "%d,%d" % [gx, gy]

static func is_anchor(room: Dictionary) -> bool:
	if not bool(room.get("visited", false)):
		return false
	if bool(room.get("cleared", false)):
		return true
	return SAFE_TYPES.has(String(room.get("type", "")))

## 房型 → 图标种类（未访问轮廓也显示房型提示，但绘制时更暗）。
static func icon_for(room: Dictionary) -> String:
	var t := String(room.get("type", ""))
	match t:
		"start": return "flag"
		"boss": return "skull"
		"treasure": return "chest"
		"item": return "pedestal"
		"shop": return "coin"
		"secret": return "question"
		"challenge": return "swords"
		"curse": return "eye"
		"sacrifice": return "flame"
		"deal": return "angel" if String(room.get("dealType", "devil")) == "angel" else "devil"
		"vault": return "key"
		"elite": return "crown"
		"combat":
			# P6：普通战斗房使用怪物头像图标（未探明轮廓也用淡图标），不再与隐藏房共用 "?"。
			if bool(room.get("visited", false)) and bool(room.get("cleared", false)):
				return "cleared"
			return "battle"
		_:
			if not bool(room.get("visited", false)):
				return "question"
			return "cleared"

static func panel_rect() -> Rect2:
	return Rect2(PANEL_X, PANEL_Y, PANEL_W, PANEL_H)

## 返回 { cells, cols, rows, min_x, min_y, cell, w, h, visited, total? }。
## cells 中每项：{key, room, visited, current, icon, gx, gy, outline}。
static func build(world: Dictionary, current_room: Dictionary) -> Dictionary:
	var rooms: Dictionary = world.get("rooms", {})
	if rooms.is_empty():
		return {"cells": [], "cols": 0, "rows": 0, "min_x": 0, "min_y": 0,
			"cell": 12, "w": 0.0, "h": 0.0, "visited": 0}
	var state: Dictionary = {}       # key -> true=visited / false=outline
	var anchors: Array = []
	for rk in rooms.keys():
		var r: Dictionary = rooms[rk]
		if bool(r.get("visited", false)):
			state[String(rk)] = true
		if is_anchor(r):
			anchors.append(String(rk))
	anchors.sort()
	for ak in anchors:
		var a: Dictionary = rooms[ak]
		var doors: Dictionary = a.get("doors", {})
		for d in DIR_ORDER:
			if not bool(doors.get(d, false)):
				continue
			var dv: Vector2i = DIRS[d]
			var np := Vector2i(int(a.get("gx", 0)) + dv.x, int(a.get("gy", 0)) + dv.y)
			var nk := key(np.x, np.y)
			if state.has(nk) or not rooms.has(nk):
				continue
			var nb: Dictionary = rooms[nk]
			if bool(nb.get("hiddenFromMap", false)):
				continue
			state[nk] = false
	# P6.2 真隐藏房：未爆破时，已完成的相邻锚点旁显示裂纹线索（crack），仍不可进入。
	var clue: Dictionary = {}
	if not bool(world.get("secretOpened", false)):
		var cand: Dictionary = world.get("secretCandidate", {})
		var anchor_whitelist: Dictionary = {}
		for raw_a in (cand.get("anchors", []) as Array):
			anchor_whitelist[String(raw_a)] = true
		for ak in anchors:
			var aks := String(ak)
			if not anchor_whitelist.is_empty() and not anchor_whitelist.has(aks):
				continue
			var ar: Dictionary = rooms[aks]
			for d in DIR_ORDER:
				var dv: Vector2i = DIRS[d]
				var np2 := Vector2i(int(ar.get("gx", 0)) + dv.x, int(ar.get("gy", 0)) + dv.y)
				var nk2 := key(np2.x, np2.y)
				if not rooms.has(nk2) or state.has(nk2) or clue.has(nk2):
					continue
				var nb2: Dictionary = rooms[nk2]
				if String(nb2.get("type", "")) != "secret":
					continue
				if not bool(nb2.get("hiddenFromMap", false)):
					continue
				clue[nk2] = true
	var cur_x := int(current_room.get("gx", 0))
	var cur_y := int(current_room.get("gy", 0))
	var has_cur := not current_room.is_empty()
	var min_x := 999
	var max_x := -999
	var min_y := 999
	var max_y := -999
	var cells: Array = []
	var visited_n := 0
	for rk in rooms.keys():
		var sk := String(rk)
		var is_clue := clue.has(sk)
		if not state.has(sk) and not is_clue:
			continue
		var r2: Dictionary = rooms[rk]
		var gx := int(r2.get("gx", 0))
		var gy := int(r2.get("gy", 0))
		min_x = mini(min_x, gx)
		max_x = maxi(max_x, gx)
		min_y = mini(min_y, gy)
		max_y = maxi(max_y, gy)
		var vis := bool(state.get(sk, false))
		if vis:
			visited_n += 1
		cells.append({
			"key": sk, "room": r2, "visited": vis, "outline": not vis, "clue": is_clue,
			"current": has_cur and gx == cur_x and gy == cur_y,
			"icon": ("crack" if is_clue else icon_for(r2)), "gx": gx, "gy": gy,
		})
	cells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["visited"]) != bool(b["visited"]):
			return not bool(a["visited"])
		if bool(a["current"]) != bool(b["current"]):
			return not bool(a["current"])
		return String(a["key"]) < String(b["key"]))
	if cells.is_empty():
		return {"cells": [], "cols": 0, "rows": 0, "min_x": 0, "min_y": 0,
			"cell": 12, "w": 0.0, "h": 0.0, "visited": 0}
	var cols := max_x - min_x + 1
	var rows := max_y - min_y + 1
	var avail_w := PANEL_W - PAD_X * 2.0
	var avail_h := PANEL_H - HEADER_H - PAD_BOTTOM
	var cell := clampi(int(minf(floorf(avail_w / float(cols)), floorf(avail_h / float(rows)))), 8, 34)
	return {
		"cells": cells, "cols": cols, "rows": rows, "min_x": min_x, "min_y": min_y,
		"cell": cell, "w": float(cols * cell), "h": float(rows * cell), "visited": visited_n,
	}

## 已显示房间的连通门（只画两端都可见的走廊），返回 [[gx,gy,gx2,gy2], ...]。
static func links(world: Dictionary, view: Dictionary) -> Array:
	var rooms: Dictionary = world.get("rooms", {})
	var shown: Dictionary = {}
	for c in view.get("cells", []):
		shown[String(c["key"])] = true
	var out: Array = []
	for c in view.get("cells", []):
		var r: Dictionary = c["room"]
		var doors: Dictionary = r.get("doors", {})
		for d in DIR_ORDER:
			if not bool(doors.get(d, false)):
				continue
			var dv: Vector2i = DIRS[d]
			var np := Vector2i(int(c["gx"]) + dv.x, int(c["gy"]) + dv.y)
			var nk := key(np.x, np.y)
			if not shown.has(nk) or nk <= String(c["key"]):
				continue
			if not rooms.has(nk):
				continue
			out.append([int(c["gx"]), int(c["gy"]), np.x, np.y])
	return out
