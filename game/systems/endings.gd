class_name Endings
## P3-D 三结局优先级：归一（任意三件套）→ 清白者（无套装且未买恶魔交易）→ 逃出地牢。

const UNITY := "归一"
const INNOCENT := "清白者"
const ESCAPE := "逃出地牢"

static func resolve(p: Dictionary) -> String:
	if not (p.get("sets", {}) as Dictionary).is_empty():
		return UNITY
	if int(GameState.devilDealsTaken) == 0:
		return INNOCENT
	return ESCAPE

static func desc(ending: String) -> String:
	match ending:
		UNITY:
			return "集齐任意一套三件套后击败最终 Boss"
		INNOCENT:
			return "未集齐套装且未买过恶魔交易"
		ESCAPE:
			return "买过恶魔交易但未集齐套装"
	return "尚未结算"
