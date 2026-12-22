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
		"sacrifice":
			room["sacrifice"] = {
				"tier": 0, "maxTier": SACRIFICE_MAX_TIER,
				"claimed": [], "available": true,
			}
