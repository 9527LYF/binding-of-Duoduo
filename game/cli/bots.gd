extends RefCounted
## 无头仿真 / 场景 Bot（P1-6）。只通过 Controls.SCRIPT 注入动作，自身随机只用 Rng 的 bot 流。
## P1 实现：ScriptedBot（固定动作脚本）、GreedyBot（战斗/拾取/交互/过门）。
## P3-D 新增 ExplorerBot：按房间价值优先级选择下一个未访问房间；未知 bot 仍返回 null。

const BOT_NAMES := ["none", "scripted", "greedy", "explorer"]

static func create(bot_name: String):
	match bot_name:
		"none":
			return null
		"scripted":
			return ScriptedBot.new()
		"greedy":
			return GreedyBot.new()
		"explorer":
			return ExplorerBot.new()
		_:
			return null

static func _pulse(tick: int, period: int) -> bool:
	return period > 0 and tick % period == 0

class ScriptedBot extends RefCounted:
	## 固定动作序列：不读游戏状态，完全由 tick 决定；用于确定性/回放一致性场景。
	func decide(tick: int) -> Dictionary:
		var out: Dictionary = {}
		if tick < 120:
			return out
		var t := tick - 120
		# 移动：每 60 tick 换一个方向（右/下/左/上）
		match int(t / 60) % 4:
			0: out["move_right"] = true
			1: out["move_down"] = true
			2: out["move_left"] = true
			_: out["move_up"] = true
		# 瞄准：每 45 tick 换一个方向并持续射击
		match int(t / 45) % 4:
			0: out["aim_right"] = true
			1: out["aim_down"] = true
			2: out["aim_left"] = true
			_: out["aim_up"] = true
		if t % 90 == 0:
			out["interact"] = true
		if t % 210 == 0:
			out["use_active"] = true
		if t % 330 == 0:
			out["place_bomb"] = true
		if t % 400 == 0:
			out["rage"] = true
		return out

class GreedyBot extends RefCounted:
	## 贪心 Bot：清房（靠近并 8 向瞄准射击）、残血用回复、交互开箱/购买、拾取、走门/出口。
	var _goal_dir: String = ""
	var _goal_room_key: String = ""

	func decide(tick: int) -> Dictionary:
		var out: Dictionary = {}
		var p: Dictionary = GameState.player
		if p.is_empty() or GameState.state != GameState.ST_PLAY or bool(p.get("dead", false)):
			return out
		var room: Dictionary = GameState.room
		if room.is_empty():
			return out
		var alive: Array = []
		for e in GameState.enemies:
			if not bool(e.get("dead", false)):
				alive.append(e)
		if not alive.is_empty():
			_combat(tick, p, room, alive, out)
		else:
			_explore(tick, p, room, out)
		return out

	func _is_pulse(tick: int, period: int) -> bool:
		return period > 0 and tick % period == 0

	func _max_hearts(p: Dictionary) -> float:
		return float(p.get("redContainers", 2))

	func _hp_ratio(p: Dictionary) -> float:
		return (float(p.get("redHp", 0)) + float(p.get("soulHp", 0))) / maxf(1.0, _max_hearts(p))

	func _active_id(p: Dictionary) -> String:
		var a: Dictionary = p.get("active", {})
		if a.is_empty() or not bool(p.get("activeReady", false)):
			return ""
		var def: Dictionary = a.get("def", {})
		return str(def.get("id", ""))

	func _aim_at(p: Dictionary, tx: float, ty: float, out: Dictionary) -> void:
		var dx := tx - float(p["x"])
		var dy := ty - float(p["y"])
		var any := false
		if dx > 4.0:
			out["aim_right"] = true
			any = true
		elif dx < -4.0:
			out["aim_left"] = true
			any = true
		if dy > 4.0:
			out["aim_down"] = true
			any = true
		elif dy < -4.0:
			out["aim_up"] = true
			any = true
		if not any:
			out["aim_right"] = true

	func _combat(tick: int, p: Dictionary, room: Dictionary, alive: Array, out: Dictionary) -> void:
		var px := float(p["x"])
		var py := float(p["y"])
		var best: Dictionary = alive[0]
		var best_d := 1e9
		for e in alive:
			var d := Vector2(float(e["x"]) - px, float(e["y"]) - py).length()
			# 距离并列时用 bot 流打破平局（仅影响 Bot 决策，不触碰玩法流）
			if absf(d - best_d) < 0.001 and d < 1e8:
				if Rng.randf("bot") < 0.5:
					best = e
					best_d = d
			elif d < best_d:
				best = e
				best_d = d
		_aim_at(p, float(best["x"]), float(best["y"]), out)

		var act := _active_id(p)
		if act == "potion":
			if _hp_ratio(p) < 0.6 and _is_pulse(tick, 10):
				out["use_active"] = true
		elif act == "thunder":
			if _is_pulse(tick, 10):
				out["use_active"] = true
		elif act == "mudspray":
			if best_d < 130.0 and _is_pulse(tick, 12):
				out["use_active"] = true
		elif act == "lullaby":
			if alive.size() >= 2 and _is_pulse(tick, 20):
				out["use_active"] = true
		elif act == "purify":
			if GameState.bullets.size() >= 4 and _is_pulse(tick, 8):
				out["use_active"] = true
		elif act == "nova":
			if best_d < 70.0 and _is_pulse(tick, 12):
				out["use_active"] = true
		elif act == "frenzy":
			if alive.size() >= 2 and _is_pulse(tick, 16):
				out["use_active"] = true
		elif act == "blink":
			if _hp_ratio(p) < 0.4 and best_d < 60.0 and _is_pulse(tick, 12):
				out["use_active"] = true
		elif act == "turret":
			if alive.size() >= 2 and _is_pulse(tick, 24):
				out["use_active"] = true
		if float(GameState.rage) >= Config.RAGE_MAX and best_d < 150.0 and _is_pulse(tick, 12):
			out["rage"] = true
		# 保持在舒适距离：太近后撤、太远靠近、中距离绕圈
		var dx := px - float(best["x"])
		var dy := py - float(best["y"])
		var dist := maxf(0.001, sqrt(dx * dx + dy * dy))
		var want := 78.0
		if _hp_ratio(p) < 0.4:
			want = 112.0
		var dest_x := px
		var dest_y := py
		if dist < want - 18.0:
			dest_x = px + dx / dist * 46.0
			dest_y = py + dy / dist * 46.0
		elif dist > want + 30.0:
			dest_x = px - dx / dist * 40.0
			dest_y = py - dy / dist * 40.0
		else:
			var sign := 1.0 if int(tick / 50) % 2 == 0 else -1.0
			dest_x = px + (-dy) / dist * 34.0 * sign
			dest_y = py + dx / dist * 34.0 * sign
		# 弹幕/预警规避：对预测弹道与 Boss 预警区做方向性排斥（确定性，不消费随机流）
		var rep_x := 0.0
		var rep_y := 0.0
		for bl in GameState.bullets:
			var bb: Dictionary = bl
			var bx := float(bb["x"]) + float(bb["vx"]) * 0.22
			var by := float(bb["y"]) + float(bb["vy"]) * 0.22
			var bdx := px - bx
			var bdy := py - by
			var bd := maxf(1.0, sqrt(bdx * bdx + bdy * bdy))
			if bd < 52.0:
				var wgt := (52.0 - bd) * 2.6
				rep_x += bdx / bd * wgt
				rep_y += bdy / bd * wgt
		for en in alive:
			if not bool(en.get("telegraph", false)):
				continue
			var kind := String(en.get("telegraphKind", ""))
			var ex := float(en["x"])
			var ey := float(en["y"])
			if kind == "circle" or kind == "slam" or kind == "summon":
				var tdx := px - ex
				var tdy := py - ey
				var td := maxf(1.0, sqrt(tdx * tdx + tdy * tdy))
				var danger_r := 108.0 if kind == "slam" else 92.0
				if td < danger_r:
					var wgt2 := (danger_r - td) * 3.2
					rep_x += tdx / td * wgt2
					rep_y += tdy / td * wgt2
			elif kind == "line":
				var aim := float(en.get("telegraphAim", 0.0))
				var lx := cos(aim)
				var ly := sin(aim)
				var rx := px - ex
				var ry := py - ey
				var along := rx * lx + ry * ly
				var perp := -rx * ly + ry * lx
				if along > -8.0 and along < 175.0 and absf(perp) < 30.0:
					var side := 1.0 if perp >= 0.0 else -1.0
					var wgt3 := (30.0 - absf(perp)) * 2.8 + 20.0
					rep_x += -ly * side * wgt3
					rep_y += lx * side * wgt3
		dest_x += rep_x
		dest_y += rep_y
		dest_x = clampf(dest_x, Config.TILE * 1.5, DungeonGenerator.room_w(room) - Config.TILE * 1.5)
		dest_y = clampf(dest_y, Config.TILE * 1.5, DungeonGenerator.room_h(room) - Config.TILE * 1.5)
		_steer_to(p, room, dest_x, dest_y, 6.0, out)

	func _explore(tick: int, p: Dictionary, room: Dictionary, out: Dictionary) -> void:
		var px := float(p["x"])
		var py := float(p["y"])
		# Boss 出口
		if bool(room.get("exit", false)) and Combat.room_cleared():
			_steer_to(p, room, float(room.get("exitX", px)), float(room.get("exitY", py)), 2.0, out)
			return
		# 残血先吃地上的心
		if _hp_ratio(p) < 0.85:
			var h := _nearest_point(px, py, GameState.draws)
			if not h.is_empty():
				_steer_to(p, room, float(h["x"]), float(h["y"]), 6.0, out)
				return
		# 基座道具（自动拾取）
		var pe := _nearest_point(px, py, room.get("pedestals", []))
		if not pe.is_empty():
			_steer_to(p, room, float(pe["x"]), float(pe["y"]), 10.0, out)
			return
		# 宝箱：普通箱直接开；上锁箱需要钥匙
		var chest: Dictionary = {}
		var chest_d := 1e9
		for c in GameState.chests:
			if bool(c.get("open", false)):
				continue
			if bool(c.get("locked", false)) and int(p.get("keys", 0)) < Config.LOCKED_CHEST_KEY_COST:
				continue
			var d := Vector2(float(c["x"]) - px, float(c["y"]) - py).length()
			if d < chest_d:
				chest_d = d
				chest = c
		if not chest.is_empty():
			if _steer_to(p, room, float(chest["x"]), float(chest["y"]), 18.0, out):
				if _is_pulse(tick, 4):
					out["interact"] = true
			return
		# 商店：只买买得起的
		var shop_item: Dictionary = {}
		var shop_d := 1e9
		for it in room.get("shopItems", []):
			if bool(it.get("bought", false)):
				continue
			if int(p.get("coins", 0)) < int(it.get("price", 0)):
				continue
			var d2 := Vector2(float(it["x"]) - px, float(it["y"]) - py).length()
			if d2 < shop_d:
				shop_d = d2
				shop_item = it
		if not shop_item.is_empty():
			if _steer_to(p, room, float(shop_item["x"]), float(shop_item["y"]), 18.0, out):
				if _is_pulse(tick, 4):
					out["interact"] = true
			return
		# 地上的资源
		var pk := _nearest_point(px, py, GameState.pickups)
		if not pk.is_empty():
			_steer_to(p, room, float(pk["x"]), float(pk["y"]), 4.0, out)
			return
		# 能走门即走门：优先未访问房间，其次 Boss 房；同一房间内保持已选方向，避免每 tick 换门
		var rk := _room_key(room)
		if _goal_room_key != rk or _goal_dir.is_empty() or not bool((room.get("doors", {}) as Dictionary).get(_goal_dir, false)):
			_goal_dir = _choose_exit_dir(room)
			_goal_room_key = rk
		if not _goal_dir.is_empty():
			var cell := DungeonGenerator.door_cell(room, _goal_dir)
			var tx := float(cell.x * Config.TILE) + Config.TILE * 0.5
			var ty := float(cell.y * Config.TILE) + Config.TILE * 0.5
			_steer_to(p, room, tx, ty, 2.0, out)

	func _nearest_point(px: float, py: float, arr: Array) -> Dictionary:
		var best: Dictionary = {}
		var best_d := 1e9
		for o in arr:
			if not (o is Dictionary):
				continue
			var d := Vector2(float(o["x"]) - px, float(o["y"]) - py).length()
			if d < best_d:
				best_d = d
				best = o
		return best

	func _room_key(room: Dictionary) -> String:
		return DungeonGenerator.key(int(room["gx"]), int(room["gy"]))

	func _choose_exit_dir(room: Dictionary) -> String:
		var rooms: Dictionary = GameState.world.get("rooms", {})
		if rooms.is_empty():
			return ""
		var start_key := _room_key(room)
		var n_order: Array = ["n", "e", "s", "w"]
		var rot := int(Rng.randf("bot") * 4.0) % 4
		for i in range(rot):
			n_order.append(n_order.pop_front())
		var parent: Dictionary = {start_key: ""}
		var first_dir: Dictionary = {}
		var queue: Array = [start_key]
		var goal_key := ""
		var boss_key := ""
		var head := 0
		while head < queue.size():
			var cur_key := str(queue[head])
			head += 1
			var cur: Dictionary = rooms[cur_key]
			for d in n_order:
				var dd := str(d)
				if not bool((cur.get("doors", {}) as Dictionary).get(dd, false)):
					continue
				var np: Vector2i = Vector2i(int(cur["gx"]), int(cur["gy"])) + DungeonGenerator.DIRS[dd]
				var nk := DungeonGenerator.key(np.x, np.y)
				if not rooms.has(nk) or parent.has(nk):
					continue
				var nb: Dictionary = rooms[nk]
				if bool(nb.get("locked", false)) or bool(nb.get("sealed", false)):
					continue
				parent[nk] = cur_key
				first_dir[nk] = dd if cur_key == start_key else str(first_dir[cur_key])
				if str(nb.get("type", "")) == "boss":
					boss_key = nk
				if not bool(nb.get("visited", false)):
					goal_key = nk
					break
				queue.append(nk)
			if not goal_key.is_empty():
				break
		if goal_key.is_empty():
			goal_key = boss_key
		if goal_key.is_empty() or not first_dir.has(goal_key):
			return ""
		return str(first_dir[goal_key])

	func _cell_blocked(room: Dictionary, c: int, r: int, fly: bool) -> bool:
		var cols := DungeonGenerator.room_cols(room)
		var rows := DungeonGenerator.room_rows(room)
		if c < 0 or r < 0 or c >= cols or r >= rows:
			return true
		var t := int(room["grid"][c][r])
		if t == Config.G_WALL:
			return true
		if t == Config.G_ROCK and not fly:
			return true
		if t == Config.G_DOOR_OPEN and bool(room.get("locked", false)):
			return true
		return false

	func _resolve_target_cell(room: Dictionary, p: Dictionary, tx: float, ty: float, fly: bool) -> Vector2i:
		var cols := DungeonGenerator.room_cols(room)
		var rows := DungeonGenerator.room_rows(room)
		var c := clampi(int(floor(tx / float(Config.TILE))), 0, cols - 1)
		var r := clampi(int(floor(ty / float(Config.TILE))), 0, rows - 1)
		if not _cell_blocked(room, c, r, fly):
			return Vector2i(c, r)
		var pc := clampi(int(floor(float(p["x"]) / float(Config.TILE))), 0, cols - 1)
		var pr := clampi(int(floor(float(p["y"]) / float(Config.TILE))), 0, rows - 1)
		var best := Vector2i(pc, pr)
		var best_d := 1e9
		for dc in range(-2, 3):
			for dr in range(-2, 3):
				var nc := c + dc
				var nr := r + dr
				if _cell_blocked(room, nc, nr, fly):
					continue
				var d := Vector2(nc - pc, nr - pr).length()
				if d < best_d:
					best_d = d
					best = Vector2i(nc, nr)
		return best

	## 返回 true 表示已到达（距目标 <= stop_dist）；否则把本 tick 的移动动作写入 out。
	func _steer_to(p: Dictionary, room: Dictionary, tx: float, ty: float, stop_dist: float, out: Dictionary) -> bool:
		var px := float(p["x"])
		var py := float(p["y"])
		var dx := tx - px
		var dy := ty - py
		var dist := sqrt(dx * dx + dy * dy)
		if dist <= stop_dist:
			return true
		var cols := DungeonGenerator.room_cols(room)
		var rows := DungeonGenerator.room_rows(room)
		var fly := bool(p.get("fly", false))
		var pc := clampi(int(floor(px / float(Config.TILE))), 0, cols - 1)
		var pr := clampi(int(floor(py / float(Config.TILE))), 0, rows - 1)
		var target := _resolve_target_cell(room, p, tx, ty, fly)
		if target == Vector2i(pc, pr):
			# 目标格与玩家同格：按像素差直接微调，不再回溯路径
			if absf(dx) > 1.0:
				out["move_right" if dx > 0.0 else "move_left"] = true
			if absf(dy) > 1.0:
				out["move_down" if dy > 0.0 else "move_up"] = true
			return false
		var n_order: Array = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
		var queue: Array = [Vector2i(pc, pr)]
		var prev: Dictionary = {Vector2i(pc, pr): Vector2i(-99, -99)}
		var head := 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			if cur == target:
				break
			for step in n_order:
				var nb: Vector2i = cur + step
				if prev.has(nb) or _cell_blocked(room, nb.x, nb.y, fly):
					continue
				prev[nb] = cur
				queue.append(nb)
		var nxt := target
		if not prev.has(target):
			# 无路可走：朝目标方向尝试直接移动（由碰撞滑动决定）
			if absf(dx) > 2.0:
				out["move_right" if dx > 0.0 else "move_left"] = true
			if absf(dy) > 2.0:
				out["move_down" if dy > 0.0 else "move_up"] = true
			return false
		while prev[nxt] != Vector2i(pc, pr):
			nxt = prev[nxt]
		var delta: Vector2i = nxt - Vector2i(pc, pr)
		var center_x := float(pc * Config.TILE) + Config.TILE * 0.5
		var center_y := float(pr * Config.TILE) + Config.TILE * 0.5
		if delta.x > 0:
			out["move_right"] = true
			if py < center_y - 0.4:
				out["move_down"] = true
			elif py > center_y + 0.4:
				out["move_up"] = true
		elif delta.x < 0:
			out["move_left"] = true
			if py < center_y - 0.4:
				out["move_down"] = true
			elif py > center_y + 0.4:
				out["move_up"] = true
		elif delta.y > 0:
			out["move_down"] = true
			if px < center_x - 0.4:
				out["move_right"] = true
			elif px > center_x + 0.4:
				out["move_left"] = true
		elif delta.y < 0:
			out["move_up"] = true
			if px < center_x - 0.4:
				out["move_right"] = true
			elif px > center_x + 0.4:
				out["move_left"] = true
		else:
			if absf(dx) > 2.0:
				out["move_right" if dx > 0.0 else "move_left"] = true
			if absf(dy) > 2.0:
				out["move_down" if dy > 0.0 else "move_up"] = true
		return false

class ExplorerBot extends GreedyBot:
	## 探索型 Bot：复用 GreedyBot 的战斗/交互/寻路，只把“下一个未访问房间”改为按房型价值排序。
	const ROOM_PRIORITY := {
		"treasure": 0, "shop": 1, "challenge": 2, "secret": 3, "curse": 4,
		"sacrifice": 5, "elite": 6, "item": 7, "combat": 8, "deal": 9, "boss": 10,
	}

	func _choose_exit_dir(room: Dictionary) -> String:
		var rooms: Dictionary = GameState.world.get("rooms", {})
		if rooms.is_empty():
			return ""
		var start_key := _room_key(room)
		var n_order: Array = ["n", "e", "s", "w"]
		var rot := int(Rng.randf("bot") * 4.0) % 4
		for i in range(rot):
			n_order.append(n_order.pop_front())
		var parent: Dictionary = {start_key: ""}
		var first_dir: Dictionary = {}
		var dist: Dictionary = {start_key: 0}
		var queue: Array = [start_key]
		var head := 0
		while head < queue.size():
			var cur_key := str(queue[head])
			head += 1
			var cur: Dictionary = rooms[cur_key]
			for d in n_order:
				var dd := str(d)
				if not bool((cur.get("doors", {}) as Dictionary).get(dd, false)):
					continue
				var np: Vector2i = Vector2i(int(cur["gx"]), int(cur["gy"])) + DungeonGenerator.DIRS[dd]
				var nk := DungeonGenerator.key(np.x, np.y)
				if not rooms.has(nk) or parent.has(nk):
					continue
				var nb: Dictionary = rooms[nk]
				if bool(nb.get("locked", false)) or bool(nb.get("sealed", false)):
					continue
				parent[nk] = cur_key
				first_dir[nk] = dd if cur_key == start_key else str(first_dir[cur_key])
				dist[nk] = int(dist[cur_key]) + 1
				queue.append(nk)
		var best_key := ""
		var best_score := 1e9
		for nk in parent.keys():
			if str(nk) == start_key:
				continue
			var nb2: Dictionary = rooms[nk]
			if bool(nb2.get("visited", false)):
				continue
			var typ := String(nb2.get("type", "combat"))
			var priority := int(ROOM_PRIORITY.get(typ, 9))
			var score := float(priority) * 1000.0 + float(dist.get(nk, 0))
			if score < best_score:
				best_score = score
				best_key = str(nk)
		if best_key.is_empty() or not first_dir.has(best_key):
			return super._choose_exit_dir(room)
		return str(first_dir[best_key])
