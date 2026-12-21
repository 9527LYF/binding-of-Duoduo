class_name Items
## 18 件道具定义（id/类型/名称/描述/品质/权重等）。
## 当前发牌行为仍是原型逻辑：GameState.roll_item() 按列表逆序取用未用道具，
## 池化与权重发牌将在后续阶段改造，P0 不改动玩法逻辑。

const DEFS := [
	{"id": "dmg", "kind": "passive", "name": "Fork", "cn": "叉子", "desc": "伤害 +1.2", "weight": 6, "tier": "common"},
	{"id": "speed", "kind": "passive", "name": "Boot", "cn": "靴子", "desc": "移动速度 +22", "weight": 6, "tier": "common"},
	{"id": "rate", "kind": "passive", "name": "Bubbles", "cn": "泡泡", "desc": "射速提升", "weight": 6, "tier": "common"},
	{"id": "range", "kind": "passive", "name": "Telescope", "cn": "望远镜", "desc": "射程 +0.25", "weight": 5, "tier": "common"},
	{"id": "heartup", "kind": "passive", "name": "Jam Heart", "cn": "果酱心", "desc": "生命上限 +1", "weight": 5, "tier": "common"},
	{"id": "homing", "kind": "passive", "name": "Sunflower", "cn": "向日葵", "desc": "泪弹自动追踪", "weight": 4, "tier": "rare"},
	{"id": "triple", "kind": "passive", "name": "Clover", "cn": "三叶草", "desc": "三向齐射", "weight": 3, "tier": "rare"},
	{"id": "pierce", "kind": "passive", "name": "Needle", "cn": "针", "desc": "泪弹穿透", "weight": 3, "tier": "rare"},
	{"id": "mudspray", "kind": "active", "name": "Mud Spray", "cn": "泥巴喷射", "desc": "主动·减速全场敌人", "weight": 5, "tier": "rare"},
	{"id": "explosive", "kind": "passive", "name": "Pop Bomb", "cn": "爆爆弹", "desc": "泪弹命中爆炸", "weight": 3, "tier": "rare"},
	{"id": "lifesteal", "kind": "passive", "name": "Blood Jam", "cn": "吸血酱", "desc": "击杀回复半心", "weight": 3, "tier": "rare"},
	{"id": "freeze", "kind": "passive", "name": "Ice Lolly", "cn": "冰棒", "desc": "概率冰冻敌人", "weight": 4, "tier": "rare"},
	{"id": "lucky", "kind": "passive", "name": "Gold Clover", "cn": "黄金四叶草", "desc": "幸运 +1（更多掉落/折扣）", "weight": 4, "tier": "rare"},
	{"id": "thunder", "kind": "active", "name": "Thunder", "cn": "雷击", "desc": "主动·召唤闪电劈最近的敌人", "weight": 4, "tier": "rare"},
	{"id": "wings", "kind": "passive", "name": "Wings", "cn": "羽翼", "desc": "飞越泥沼，移速+22", "weight": 6, "tier": "rare"},
	{"id": "glass", "kind": "passive", "name": "Glass Heart", "cn": "玻璃心", "desc": "生命上限+2，但受伤更重", "weight": 4, "tier": "rare"},
	{"id": "bounce", "kind": "passive", "name": "Bouncy Tear", "cn": "弹弹泪", "desc": "泪弹可在墙面弹射3次", "weight": 6, "tier": "rare"},
	{"id": "farsight", "kind": "passive", "name": "Spyglass", "cn": "远视镜", "desc": "射程+0.2，伤害+0.3", "weight": 5, "tier": "rare"},
]

const ACTIVE_COOLDOWN := {"mudspray": 4.0, "thunder": 3.0, "potion": 6.0}
const POTION := {
	"id": "potion", "kind": "active", "name": "Milk", "cn": "药瓶",
	"desc": "主动·喝一口立刻回复 1 颗心", "cooldown": 6.0, "weight": 0, "tier": "common",
}

static func all_ids() -> Array:
	var out: Array = []
	for d in DEFS:
		out.append(d["id"])
	return out

static func by_id(id: String) -> Dictionary:
	if id == "potion":
		return POTION
	for d in DEFS:
		if d["id"] == id:
			return d
	return DEFS[0]
