extends Node
## 全局常量与平衡参数，集中存放玩法、视觉与画质配置。

const TILE := 16
const SCALE := 3
const CHAR_SCALE := 3.0
const ENEMY_SCALE := 4.0
const BOSS_SCALE := 3.0
const TEAR_SCALE := 4.0

const CANVAS_W := 960
const CANVAS_H := 540
const HUD_H := 64
## P5：输出渲染密度（窗口 1920×1080，逻辑画布保持 960×540）。2× 资产与 2× 缓存按此像素倍率制作。
const RENDER_DENSITY := 2
const ROOM_COLS := 17
const ROOM_ROWS := 11
const PLAY_COLS := 15
const PLAY_ROWS := 9
const ROOM_W := 272
const ROOM_H := 176
const DT := 1.0 / 60.0
## 版本与时间基线（P3-L：隐藏角色阳阴 + 宝库房 + 雷暴套装/凶暴词缀；历史见 docs/determinism.md）
const GAME_VERSION := "0.8.3"
const RULESET_VERSION := "ruleset-p6-4"
const CONTENT_VERSION := "content-p6-4"
const TICK_RATE := 60
const MAX_HEARTS := 12          # 整心上限（显示/兼容口径）；半心模型上限见 MAX_RED_HALF
const MAX_RED_HALF := 24        # 红心容器上限（半心单位 = 12 整心）
const SOUL_CAP_HALF := 12       # 魂心上限（半心单位 = 6 颗整心）

const RAGE_MAX := 100.0
const DINO_DURATION := 5.0
## 楼层总数从 Floors 数据表派生；6 层 = 3 章 × 2 层。
const MAX_FLOOR := Floors.MAX_FLOOR
const DEEP_MAX_FLOOR := 12
const PARTICLE_CAP := 460

# 画质强化（门 B 授权）：原缩放常量保持不变以维持 1:1 基线
const QUALITY_ENABLED := true
## 章节调色（post_grade shader 的 shadow/mid/high 染色 + 材质主色，纯表现）。
const THEME_GRADES := {
	1: {"shadow": Color(0.88, 0.84, 0.78), "mid": Color(1.04, 0.98, 0.88), "high": Color(1.08, 1.02, 0.86), "contrast": 1.05, "sat": 1.05, "heat": 0.0},
	2: {"shadow": Color(0.78, 0.86, 1.00), "mid": Color(0.94, 0.99, 1.06), "high": Color(0.86, 1.00, 1.12), "contrast": 1.06, "sat": 0.98, "heat": 0.0},
	3: {"shadow": Color(0.82, 0.72, 0.74), "mid": Color(1.05, 0.95, 0.88), "high": Color(1.14, 0.96, 0.78), "contrast": 1.08, "sat": 1.08, "heat": 0.65},
}
const QUALITY_HD_SPRITES := true
const QUALITY_PIXEL_SNAP := true
const QUALITY_GLOW_RES := 192
const QUALITY_TRAIL_GAP := 0.07
const QUALITY_TRAIL_CAP := 48
const QUALITY_TINT_ALPHA := 0.10
const QUALITY_HITSTOP := 0.045
const QUALITY_ACTOR_ANIM := true

# 暖石地窖视觉（纯视觉开关，关闭即回到平面路径）
const QUALITY_PSEUDO_3D := true
const DOOR_RECESS_W := 26           # 门洞宽/高（逻辑像素，跨 2 格居中）
const RECESS_SPILL := 10            # 开门暖光向房间溢出深度（逻辑像素）
const SHELL_FOOT_DARK := 0.10       # 墙脚暗缝压暗比例
const FLOOR_WARM := 0.16            # 地板中心暖光强度
const FLOOR_EDGE_DIM := 0.20        # 地板边缘压暗强度
const VIGNETTE_STRENGTH := 0.34     # 柔和暗角强度
const AMBIENT_WARM := 0.08          # 中心暖光叠加强度

# 资源决策
const LOCKED_CHEST_KEY_COST := 1
const SHOP_INTERACT_DIST := 26.0
const SHOP_ITEM_SLOTS := 2
const SHOP_CONSUMABLE_SLOTS := 1
const SHOP_LUCK_STEP := 0.04
const SHOP_DISCOUNT_CAP := 0.35
const DEAL_OFFER_COUNT := 2
const CHALLENGE_WAVES := 2
const START_RED_CONTAINERS_FLOOR := 2   # 恶魔交易后至少保留 1 颗红心容器（2 半格）

# 房间尺寸：ROOM_COLS/ROWS 是起点房与 Boss 房的固定基线，也是旧版逐项对照常量。
# 普通房围绕基线温和浮动；保持奇数以便门格落在整数中线。
const ROOM_COLS_VARIANTS := [15, 17, 19]
const ROOM_ROWS_VARIANTS := [9, 11, 13]
const ROOM_SIZE_BASE_CHANCE := 0.62

# 精英房

# Boss 读招与护盾核心
const BOSS_CORE_HP_RATIO := 0.25
const BOSS_CORE_DAMAGE_MULT := 0.25
const BOSS_WEAK_DURATION := 3.0
const BOSS_PHASE_INVULN := 0.6
const BOSS_CORE_RESPAWN := 8.0

const BOMB_FUSE := 1.25
const BOMB_RADIUS := 52.0
const BOMB_DMG := 6.0
const BOMB_THROW_DIST := 84.0
const BOMB_BURN_TIME := 2.5
const BOMB_BURN_DPS := 2.0
const BOMB_BURN_RADIUS := 56.0
const BOMB_STUN_TIME := 1.2
const BOMB_STUN_BOSS := 0.6
const CHEST_OPEN_DIST := 30.0
const COIN_DROP_BASE := 0.32
const HEART_DROP_BASE := 0.12
const KEY_DROP_BASE := 0.04
const BOMB_DROP_BASE := 0.05
const SOUL_DROP_ROOM_CLEAR_CHANCE := 0.08
const SOUL_DROP_ELITE_CHANCE := 0.35
const SHOP_REROLL_COST := 5
const RUN_POOL_SIZE := 36
const HURT_INVULN := 2.0

const MID_COL := 8
const MID_ROW := 5
const EDGE := 16
const DOOR_PASS_HALF := 18.0   # P6：门洞通行碰撞半宽（视觉门宽 26；避免必须对齐 1px 才能进门）
const CLEAR := 23
const INSET := 24
const SNAP := 10
const DOOR_T := 0.46           # 过门黑场：前半段掩入、后半段揭示
const DOOR_UNLOCK_T := 0.6     # 锁门解锁的门闩退场动画时长
const DOOR_HINT_DIST := 42.0   # 门前提示显示距离

# 格子枚举
const G_FLOOR := 0
const G_WALL := 1
const G_ROCK := 2
const G_MUD := 3
const G_GRASS := 4
const G_DOOR_CLOSED := 5
const G_DOOR_OPEN := 6
const G_EXIT := 7
const G_ICE := 8
const G_LAVA := 9

# 楼层主题名（旧版 SPR.floorThemes[n].name）
const FLOOR_NAMES := {1: "泥巴地窖", 2: "冰霜地窖", 3: "熔岩魔窟"}
const FLOOR_TINTS := {
	1: Color(0.792, 0.627, 0.416),
	2: Color(0.561, 0.780, 0.910),
	3: Color(1.0, 0.416, 0.235),
}
## 角色表现主色（准星、弹道光晕、怒气光效；纯表现，不参与规则）。
const HERO_ACCENTS := {
	"duoduo": Color(1.0, 0.62, 0.70),
	"landou": Color(1.0, 0.84, 0.42),
	"juanjuan": Color(0.58, 0.82, 1.0),
	"tangtang": Color(1.0, 0.79, 0.36),
}
const MINIMAP_COLORS := {
	"start": Color(0.318, 0.647, 0.247),
	"boss": Color(0.753, 0.290, 0.353),
	"item": Color(1.0, 0.839, 0.420),
	"treasure": Color(1.0, 0.541, 0.302),
	"shop": Color(0.608, 0.482, 0.847),
	"secret": Color(0.416, 0.816, 0.753),
	"challenge": Color(1.0, 0.70, 0.30),
	"deal": Color(0.85, 0.25, 0.55),
	"elite": Color(0.95, 0.55, 0.22),
	"curse": Color(0.68, 0.38, 0.88),
	"sacrifice": Color(0.88, 0.25, 0.35),
	"vault": Color(0.98, 0.76, 0.30),
	"combat": Color(0.471, 0.471, 0.604),
}
const HUD_BG := Color(0.078, 0.078, 0.118)
const OUTLINE := Color(0.227, 0.165, 0.188)
