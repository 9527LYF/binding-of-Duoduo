# ADR 0004：P3-A 章节楼层表、生成器 v2 与房间生态骨架

- 状态：Accepted（2026-12-22，P3-A 落地）
- 规则版本：`ruleset-p3-3`；内容版本：`content-p3-2`
- 快照/摘要/回放：`snapshot-v3` / `digest-v3` / `replay-v3`

## 背景

P3-S 已有 3 层、随机游走生成、安全宝藏房、2 波挑战房、固定恶魔交易房与相邻揭示的隐藏房；但楼层数、Boss 映射、主题和房型约束散落在代码与常量中。P3-A 将章节/楼层数据化，并把随机游走替换为可审计的“主干 + 岔路 + 规则化功能房”生成器。

## 决策

### 1. 楼层数据表（`game/data/floors.gd`）

- 冻结 6 层 = 3 章 × 2 层：`1-1`、`1-2`、`2-1`、`2-2`、`3-1`、`3-2`。
- 每层字段：`floorIndex / chapter / chapterName / chapterTitle / floorInChapter / code / theme / themeName / boss / bossEncounter / bossForm / bossName / roomCountTarget / branchExtraChance / branchExtraRooms`。
- `MAX_FLOOR = 6` 与表同文件维护；`Config.MAX_FLOOR := Floors.MAX_FLOOR`，配置守卫与单测校验表长与常量一致。
- （P3-A 原始决策，已被 ADR 0005 部分取代）3 个 Boss 原型映射 6 个遭遇：`mud_guardian/mud_full`、`frost_guardian/frost_full`、`magma_guardian/magma_full`。P3-A 当时仅冻结映射与 `bossForm` 元数据；Boss 扩展后 1-2/2-2/3-2 已替换为 `boss4/boss5/boss6` 三个独立 Boss（`mud_toad/frost_owl/magma_beast`，`bossForm=apex`），详见 ADR 0005。
- 渲染主题 1/2/3 按章节复用：1-1/1-2 → 泥沼，2-1/2-2 → 霜铃，3-1/3-2 → 熔核。`Enemies.pool` 按主题取小怪池；`world_view`/HUD 只通过 `Floors` 取主题，不直接拿 6 层序号当主题索引。

### 2. 生成器 v2（`game/systems/dungeon_generator.gd`）

- 只按显式边 `_link_rooms` 连接，取消“网格相邻即自动加门”；`_build_trunk` 先生成起点到主干末端的简单路径，`_add_branches` 再挂岔路。
- 基础岔路 9 间，优先挂到非叶节点/起点，保证死路数量足够容纳 `item/treasure/shop/challenge/elite`、可选的 `curse/sacrifice` 以及隐藏房的 2 个普通锚点。楼层目标 `roomCountTarget` 为 13–16；`labyrinth` 或 40% 分支加成会再增加岔路。
- 隐藏房：在空网格中找至少贴邻 2 间非起点普通房的格子，挂到其中 2 间锚点；锚点保持 `combat` 并被保护，不参与后续功能房分配。记录 `world.secretCandidate`：`from/to` 房间 key、方向、两侧门格坐标、全部锚点。若一轮布局找不到候选/最远 Boss 被锚点占满，则整轮重排（最多 64 次）；回退时写入 `world.secretFallback` 与 `generation.fallbacks`，不静默吞掉。500 种子 × 6 层实测 `secretFallback=0`、`generationFallbacks=0`。
- Boss：在所有门 BFS 距离最远的普通房中选择，优先“叶子 + 有空邻格（可挂交易房）”；交易房 `deal` 是 Boss 的旁挂 sealed 房，不参与最远距离比较。Boss 固定 17×11；其余房间保留温和尺寸变体。
- 房型分配顺序：`item/treasure/shop` 先占死路 → `challenge` 取非主干死路（1-2 起）→ 概率 `curse`（第二章起 35%）/`sacrifice`（1-2 起 35%）→ `elite`（1-2 起）→ 剩余为 `combat`。隐藏锚点不参与这些分配。
- 所有房间（含隐藏、交易、分支）加入后统一 `finalize`：`decorate_room`、词缀掷取（除 start/boss/deal）并写入 `room.finalized = true`。普通房装饰至少 1 格保底，避免空壳。旧“先取 all_rooms 快照再补分支”的流程已删除。
- 所有生成随机均走 `Rng` 的 `generation` 流；不读取真实时间或表现层状态。

### 3. 房间约束与骨架（`game/data/room_rules.gd`、`game/data/rooms.gd`）

- 必选一次：`start / boss / item / treasure / shop / secret`。
- 每层至多一次：`challenge / curse / sacrifice / elite / deal`；1-2 起 `challenge=1`、`elite=1`，第二章起才可掷 `curse`，1-2 起才可掷 `sacrifice`。
- 概率房未命中时保持 `combat`，不额外占位；命中的诅咒/牺牲房只建立骨架：
  - `curse`：`cursePaid=false`，不生成怪物/宝箱，不锁门；支付入口与半心扣除留 P3-C。
  - `sacrifice`：写入 `{"tier":0,"maxTier":4,"claimed":[],"available":true}`；4 档表 `SACRIFICE_TIERS` 冻结在 `Rooms`，实际支付/领奖留 P3-C。
- `Rooms.DEFS` 统一房间标签/入口提示，`main._room_label` 与小地图色只读该数据；新增 `curse/sacrifice/elite` 小地图颜色。

### 4. 可读性与流程

- HUD 显示楼层码（如 `2-1`）；楼层横幅显示章节名与主题名，章首层带“新章节”前缀；暂停页新增小地图图例（起点/Boss/道具/宝藏/商店/隐藏/挑战/诅咒/牺牲/交易/精英）。
- 隐藏房初始 `hiddenFromMap=true`；进入相邻房时按现有 `_reveal_secret_neighbors` 揭示；P3-A 不实现爆破判定、岩石格转换与门格事务（P3-C C3 统一实现）。
- `GameState.goto_next_floor` 限定在 1..MAX_FLOOR；第 6 层最终 Boss 出口仍由 `Combat.activate_boss_exit` 设置 `victory=true`，结局判定留 P3-D。

### 5. 确定性格式

- `snapshot-v3`：房间快照新增 `finalized`；`world` 新增 `floorIndex/chapter/code/bossKey/bossEncounter/mainPath/secretCandidate/secretFallback/generation`。
- `digest-v3` 与 `replay-v3` 同步升级；示例回放重录为 `qa/replay/example-replay-v3.json`（seed 42/朵朵/ScriptedBot/360 tick）。
- 旧 `snapshot-v2/digest-v2/replay-v2` 文件由回放器以版本不匹配退出码 3 拒绝。

## 验证

- 配置守卫：新增 P3-A 楼层表/生成器 v2/房间骨架/摘要字段/可读性/ADR 检查；基线守卫总数为 132（`--perf` 追加第 133 项；当前环境 web-perf 未过，见质量报告 §10.3）。
- 运行时 unit：新增 `P3A-FLOORS-01 / P3A-GEN-01 / P3A-SECRET-01 / P3A-ROOM-01 / P3A-DIGEST-01`；`CFG-01/BUILD-01/P3-DIGEST-01` 迁移到新版本。
- 属性：500 种子 × 6 层 = 3000 层，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全为 true。
- 场景/Boss：`test:scene 11/11`、`test:boss 6/6`（第 6 层 Boss 3 仍能通关）。

## 未在 P3-A 实现（后续切片）

- P3-B：36 件池道具/24 协同/3 套装等（Boss 阵容已在 ADR 0005 扩展为 6 个独立 Boss；后续可做 Boss 池奖励/独立第二形态美术）。
- P3-C：炸弹破岩与隐藏门爆破事务、诅咒/牺牲完整半心支付与奖励、天使房概率状态机、商店 4 格。
- P3-D：3 结局、6 挑战、契约/修正器、每日/种子码/历史、档案/解锁、`ExplorerBot` 与批量矩阵。
- 真人试玩与平衡评审未执行；P3-A 生成与场景测试仅代表自动化规则验证。
