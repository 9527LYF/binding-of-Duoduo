class_name UiLayout
## 界面布局与鼠标命中区域：HUD 绘制与 main 输入共用同一套矩形，保证“看到的就是能点的”。
## 纯只读布局函数，不进入快照/摘要；SCRIPT/REPLAY 下鼠标位置恒为 (-1,-1)，不会误触。

# ---------------- 主菜单 ----------------
const TITLE_START := Rect2(344, 176, 272, 54)
const TITLE_MENU_X := 330.0
const TITLE_MENU_Y0 := 238.0
const TITLE_MENU_STEP := 21.0
const TITLE_MENU_H := 20.0
const TITLE_MENU_W := 300.0
const TITLE_MENU_COUNT := 7

static func title_menu_rect(i: int) -> Rect2:
	return Rect2(TITLE_MENU_X, TITLE_MENU_Y0 + float(i) * TITLE_MENU_STEP - 3.0, TITLE_MENU_W, TITLE_MENU_H)

## 返回命中项：0..6 为菜单项（契约/挑战/每日/档案/种子码/设置/深层），7 为“开始游戏”，-1 未命中。
static func title_hit(pos: Vector2) -> int:
	if TITLE_START.has_point(pos):
		return 7
	for i in range(TITLE_MENU_COUNT):
		if title_menu_rect(i).has_point(pos):
			return i
	return -1

# ---------------- 角色选择 ----------------
const SELECT_LEFT := Rect2(8, 190, 64, 110)
const SELECT_RIGHT := Rect2(888, 190, 64, 110)
const SELECT_CENTER := Rect2(300, 150, 360, 170)

## 0 左箭头 / 1 右箭头 / 2 中间角色区 / -1 未命中
static func select_hit(pos: Vector2) -> int:
	if SELECT_LEFT.has_point(pos):
		return 0
	if SELECT_RIGHT.has_point(pos):
		return 1
	if SELECT_CENTER.has_point(pos):
		return 2
	return -1

# ---------------- 档案 / 图鉴 ----------------
const ARCHIVE_PANEL := Rect2(100, 24, 760, 492)
const ARCHIVE_TABS := [Rect2(200, 68, 180, 26), Rect2(390, 68, 180, 26), Rect2(580, 68, 180, 26)]
const ARCHIVE_CLOSE := Rect2(774, 34, 62, 24)
const ARCHIVE_DETAIL := Rect2(612, 104, 232, 326)
const ARCHIVE_PREV := Rect2(116, 404, 90, 26)
const ARCHIVE_NEXT := Rect2(414, 404, 90, 26)
const ARCHIVE_CLEAR := Rect2(640, 440, 160, 26)
const ARCHIVE_ITEM_COLS := 3
const ARCHIVE_ITEM_ROWS := 8
const ARCHIVE_ITEM_PER_PAGE := 24
const ARCHIVE_ENEMY_COLS := 2
const ARCHIVE_ENEMY_COUNT := 20

static func archive_tab_at(pos: Vector2) -> int:
	for i in range(ARCHIVE_TABS.size()):
		if (ARCHIVE_TABS[i] as Rect2).has_point(pos):
			return i
	return -1

static func archive_item_cell(slot: int) -> Rect2:
	var col := slot % ARCHIVE_ITEM_COLS
	var row := int(slot / ARCHIVE_ITEM_COLS)
	return Rect2(116.0 + float(col) * 160.0, 108.0 + float(row) * 36.0, 156.0, 34.0)

static func archive_item_slot_at(pos: Vector2) -> int:
	for s in range(ARCHIVE_ITEM_PER_PAGE):
		if archive_item_cell(s).has_point(pos):
			return s
	return -1

static func archive_enemy_cell(slot: int) -> Rect2:
	var col := slot % ARCHIVE_ENEMY_COLS
	var row := int(slot / ARCHIVE_ENEMY_COLS)
	return Rect2(116.0 + float(col) * 242.0, 108.0 + float(row) * 32.0, 236.0, 30.0)

static func archive_enemy_slot_at(pos: Vector2) -> int:
	for s in range(ARCHIVE_ENEMY_COUNT):
		if archive_enemy_cell(s).has_point(pos):
			return s
	return -1

static func archive_ending_rect(i: int) -> Rect2:
	return Rect2(116.0 + float(i) * 242.0, 432.0, 236.0, 44.0)

# ---------------- 暂停 / 构筑 ----------------
const PAUSE_PAGES := 3
const PAUSE_ITEMS_PER_PAGE := 8

# ---------------- 设置 ----------------
const SETTINGS_ROW_COUNT := 8

static func settings_row_rect(i: int) -> Rect2:
	return Rect2(254.0, 120.0 + float(i) * 34.0 - 5.0, 452.0, 28.0)

static func settings_bar_rect(i: int) -> Rect2:
	return Rect2(470.0, 120.0 + float(i) * 34.0 + 2.0, 150.0, 12.0)

static func settings_row_at(pos: Vector2) -> int:
	for i in range(SETTINGS_ROW_COUNT):
		if settings_row_rect(i).has_point(pos):
			return i
	return -1
