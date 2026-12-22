class_name Rooms
## P3-A 房间类型冻结表与新房间骨架数据。
## 诅咒房/牺牲房的半心支付、奖励结算与交互在 P3-C 完整实现；A 阶段只冻结房型标签/状态容器。

const DEFS := {
	"start": {"label": "起点房"},
	"combat": {"label": "战斗房"},
	"item": {"label": "道具房"},
	"treasure": {"label": "宝藏房"},
	"shop": {"label": "商店"},
	"secret": {"label": "隐藏房"},
	"elite": {"label": "精英房"},
	"challenge": {"label": "挑战房"},
	"deal": {"label": "恶魔交易房"},
	"boss": {"label": "Boss 房"},
	"curse": {"label": "诅咒房", "desc": "半心支付入口（P3-C 开放结算）"},
	"sacrifice": {"label": "牺牲房", "desc": "中央祭坛入口（P3-C 开放结算）"},
	"vault": {"label": "宝库房", "desc": "消耗 1 把钥匙开启，高价值奖励"},
}

## 牺牲房 4 档奖励表（P3-C 结算使用；A 阶段只进状态容器与测试）。
const SACRIFICE_MAX_TIER := 4
const SACRIFICE_TIERS := [
	{"tier": 1, "costHalf": 1, "reward": "coins"},
	{"tier": 2, "costHalf": 1, "reward": "soul"},
	{"tier": 3, "costHalf": 1, "reward": "risk"},
	{"tier": 4, "costHalf": 1, "reward": "jackpot"},
]

static func def(type: String) -> Dictionary:
	return DEFS.get(type, DEFS["combat"])

static func label(type: String) -> String:
	return String(def(type).get("label", "战斗房"))

static func entry_text(type: String) -> String:
	var d := def(type)
	var hint := String(d.get("desc", ""))
	return label(type) if hint.is_empty() else "%s · %s" % [label(type), hint]

static func valid_types() -> Array:
	return DEFS.keys()

static func init_state(room: Dictionary) -> void:
	match String(room.get("type", "")):
		"curse":
			room["cursePaid"] = false
		"vault":
			room["vaultPaid"] = false
		"sacrifice":
			room["sacrifice"] = {
				"tier": 0, "maxTier": SACRIFICE_MAX_TIER,
				"claimed": [], "available": true,
			}

## 诅咒房首次进入的奖励（风险池道具基座 + 1 个上锁风险箱）。
static func grant_curse_rewards(room: Dictionary) -> void:
	if bool(room.get("curseRewardGranted", false)):
		return
	room["curseRewardGranted"] = true
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	room["pedestals"].append({"id": GameState.next_id(), "x": cx, "y": cy - 10.0,
		"item": GameState.roll_item("risk")})
	room["chests"].append({"id": GameState.next_id(), "x": cx + 44.0, "y": cy,
		"open": false, "locked": true, "item": GameState.roll_item("risk"), "room": room})

## 牺牲房祭坛：每次交互支付 1 半心（优先魂心、其次红心余量），按 4 档奖励表递增。
static func try_sacrifice(p: Dictionary, room: Dictionary) -> bool:
	var st: Dictionary = room.get("sacrifice", {})
	if st.is_empty():
		return false
	var cx := DungeonGenerator.room_w(room) * 0.5
	var cy := DungeonGenerator.room_h(room) * 0.5
	var tier := int(st.get("tier", 0))
	var max_tier := int(st.get("maxTier", SACRIFICE_MAX_TIER))
	if tier >= max_tier:
		Effects.world_text(cx, cy - 22.0, "祭坛已枯竭")
		AudioDirector.denied()
		return true
	if not Economy.pay_half_heart(p):
		Effects.world_text(cx, cy - 22.0, "生命不足")
		AudioDirector.denied()
		return true
	tier += 1
	var reward := String((SACRIFICE_TIERS[tier - 1] as Dictionary).get("reward", "coins"))
	match reward:
		"coins":
			p["coins"] = int(p.get("coins", 0)) + 8
			Effects.world_text(cx, cy - 22.0, "献祭 · +8 金币", true, Color(1.0, 0.84, 0.42))
		"soul":
			Economy.heal_soul_half(p, 2)
			Effects.world_text(cx, cy - 22.0, "献祭 · 魂心 +1", true, Color(0.62, 0.86, 1.0))
		"risk":
			var it: Dictionary = GameState.roll_item("risk")
			ItemEffects.apply_item(p, it)
			Effects.world_text(cx, cy - 22.0, "献祭 · " + String(it.get("cn", "风险道具")), true,
				Color(1.0, 0.72, 0.42))
		_:
			Economy.add_red_containers(p, 2, 2)
			Economy.heal_soul_half(p, 4)
			p["coins"] = int(p.get("coins", 0)) + 20
			Effects.world_text(cx, cy - 22.0, "献祭 · 大奖！", true, Color(1.0, 0.84, 0.42))
	st["tier"] = tier
	(st["claimed"] as Array).append(reward)
	st["available"] = tier < max_tier
	room["sacrifice"] = st
	Effects.ring_wave(cx, cy, Color(0.88, 0.25, 0.35))
	Effects.ring_wave(cx, cy, Color(1.0, 0.72, 0.42))
	AudioDirector.charge_up()
	return true
