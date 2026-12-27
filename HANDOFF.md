# 接手文档（HANDOFF）

> 更新时间：2026-12-27 ｜ 当前分支：`main`（以 `git log -1` 为准）
> 当前版本：`GAME_VERSION=0.8.3`、`RULESET_VERSION=ruleset-p6-4`、`CONTENT_VERSION=content-p6-4`
> 确定性格式：`snapshot-v6` / `digest-v6` / `replay-v6`
> 阶段：**P0 + P1 + P2 + P3 完整版 + P3-L + P4 四阶段改进 + P5 视觉升级 M1–M5 + 探索式小地图 P5-M6（更大面板/房型图标/清房解锁邻房轮廓/门连廊/图标图例）已完成并本机实测**。P4 见 §10、P5 视觉见 §11 与 `docs/qa/quality-report.md` §17、小地图见 §12 与质量报告 §18；**真人试玩、实体手机触控、`nightly` 与跨平台确定性未执行**。

> **P6 当前状态（P6.3，2026-12-27，权威）**：P6 玩法/体验改进 + P6.1 试玩修复 + P6.2 数值真实性审计 + P6.3 真隐藏房与炸弹拓展已落地并本机实测——**85 件池** + 每局 36 件本局池、交易概率/恶魔不再清零/魂心来源/恶魔池权重、敌人逐层成长、角色/怒气/聚宝盆/商店刷新、24 被动+8 主动、36 协同/6 套装；HUD 左侧属性与交易概率、暂停属性+机制手册、标题/选角/图鉴信息透明、测试模式不写档；P6.1 取消连击/32 件可叠加被动（`itemStacks`）/门洞走廊/满心提示一次/战斗房怪物图标/牺牲房提示；P6.2 修复贪心偶像金币掉落+8%、HUD 射速/多重/DPS 实时化、商店折扣价格刷新、校准多组道具与协同文案、交易概率面板=掷出阈值；**P6.3 真隐藏房（无初始门，清相邻锚点后地图裂纹线索 `crack`，炸弹破墙开门）与 5 件炸弹道具（抛投手套/矿工帽/热熔粉/震荡引信/集束雷管）+ 炸弹开箱**。
> 验证（干净工作区 `5c9dcb6`）：guards **140/140**；runtime **140/140**（unit 113/scene 12/prop 5/boss 7/perf 3，0 引擎错误；含 `P6-BOMB-01/02/03`）；prop 500 种子×6 层 0 违反；smoke PASS（85 道具）；example replay-v6 PASS（final `a4cd78cc…`）；`qa:sprites` 343 张、`qa:hero-art` 96/96；Web 两套构建成功（生产 45,732,494 B / `a9cf09f0…`；QA 45,732,498 B / `af3999a1…`）；`qa:bridge` 13/13（0.8.3/p6-4）；`test:e2e` 18/18；sweep 29 局 0 错误（0 通关/11 死亡/18 超时）、balance 12 局 0 错误（0 通关/7 死亡/5 超时，Bot 代理）。
> **未重跑/未执行**：1920×1080 截图重拍、浏览器附加脚本（web_smoke/web_visual/web_char_select/web_test_x/GPU/音频/性能）、正式真人试玩、verify_p1 --web、CI nightly、跨平台。方案与未纳入项见 `docs/p6-gameplay-improvement-plan.md`。
>
> 以下 P4/P5 段落为历史记录，版本号/数量以 P6 当前状态与 `README.md` 为准。

---

## 0. 接手先看什么

1. `README.md`（当前状态、操作、命令、目录结构）。
2. `docs/adr/0006-health-economy-and-deals.md`（P3-C）、`0007-modifiers-meta-progression.md`（P3-D）、`0008-p3-b-items-synergies-sets.md`（P3-B）、`0009-p3-l-expansion.md`（P3-L）、`0010-p3-quality-gaps.md` 与 `docs/item-catalog.md`。
3. `docs/qa/quality-report.md` 的 **§14**（当前 `ruleset-p3-6` 的 P3-L 实测；§13 是 P3 完整版历史，§12 是远端 CI 修复记录）。
4. `docs/determinism.md` 的 **§16**（当前 v5 确定性规格与实测；§15 为 P3-B/C/D 历史，§14 为 Boss 扩展历史）。
5. `docs/qa/test-plan.md` / `test-cases.md` / `bug-report.md`、`docs/qa/p3-sweep-report.md`。
6. 规划参考在忽略目录 `qa/reports/朵朵的结合-测开向扩容改造计划.md`（**含旧 IP 关键词，绝不要移回根目录或 `git add -f` 提交**；`npm run test:guards` 会扫描公开文本）。只读即可。

### 0.1 P3-L 当前权威（2026-12-23）

- **范围**：糖糖（隐藏角色，通关任意结局解锁）、宝库房（1 钥匙开启，boss+risk 基座）、雷暴套装（thunder/coil/battery）、凶暴房间词缀；E2E-09～13、新协同/被动独立行为断言、诅咒房进入支付场景；修复霜星+暴风雪重复霜爆。
- **本机实测**：guards **135/135**；runtime **110/110**（unit 83、scene 12、prop 5、boss 7、perf 3）；prop 500 种子×6 层=3000 层 0 违反；smoke PASS（sets=4）；qa:sprites **246 张 / 27 组**；qa:hero-art **48/48**；QA Bridge **13/13**；P3-D E2E-09～13 **5/5**；example replay-v5 PASS（seed 42/360 tick，final `e33ce5009c2b9f07179fffbef3827650812958e74d9811016fe56f1cba13895f`）。
- **干净构建**：代码 commit `2f8a700a8c35b6f1b86203eb74381a4bec92889b`、`gitDirty=false`；生产 9 文件 44,563,542 B、`bundleSha256=c9548b78…`；QA 9 文件 44,563,562 B、`bundleSha256=efb4c5c6…`；干净构建上 Bridge 13/13、P3-D E2E 5/5。
- **主菜单/角色选择拆分（2026-12-23）**：`TITLE` 为主菜单（不选人）；`回车/空格` 进入 `SELECT`；`SELECT` 中 `A/D` 或方向键换角色、`回车/空格` 开局、`Esc/Q` 返回主菜单；标题元信息/种子码/档案仍在主菜单。实测 runtime **110/110**、guards **135/135**、Bridge **13/13**、E2E **17/17**（critical 12 + P3-D 5）。干净构建 commit `3f83bbeacd1ce3c02a5512e0c227d15db52d0bc0`：生产 9 文件 **44,568,614 B**、`bundleSha256=49e2918e…`；QA 9 文件 **44,568,634 B**、`bundleSha256=75a78d53…`；干净构建上 Bridge 13/13、E2E 17/17。
- **不做**：深层模式、AI 失败分诊、真人试玩/平衡、p3-sweep/p3-balance 重跑（v0.5.0 报告保留历史）。

---

## 1. 本机环境与运行方式

- 系统：Windows / PowerShell；Node `v24.13.0`；npm `11.6.2`。
- **Godot 4.7.2 console 版实际路径（HANDOFF 旧路径在本机不存在）**：
  `C:\Users\22529\Desktop\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe`
- Chrome：`C:\Program Files\Google\Chrome\Application\chrome.exe`（`CHROME_PATH`）。
- 无头测试/构建前设置：

```powershell
cd D:\proj\mihoyou\binding-of-Duoduo
$env:GODOT_BIN = "C:\Users\22529\Desktop\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe"
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"
```

- 如果新增了带 `class_name` 的 `.gd` 文件，先运行 `npm run assets:import`（或 `godot --headless --path game --import`）刷新 `.godot/global_script_class_cache.cfg`；否则会出现 `Identifier "Floors" not declared in the current scope` 的假性解析错误。
- P3 完整版历史基线（v0.5.0 / `ruleset-p3-5`）：
  - `npm run test:guards`：**135/135**（静态检查，非单元测试；`--perf` 环境项见质量报告 §13）。
  - `npm run test:runtime`：**101/101**（unit 75、scene 11、prop 5、boss 7、perf 3），0 引擎错误。
  - `npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true；fast-check 500 runs PASS。
  - `npm run test:smoke`：PASS（测试模式 36 道具/24 协同；900 tick）。
  - `node scripts/cli/replay.mjs qa/replay/example-replay-v4.json`：PASS（seed 42/朵朵/ScriptedBot/360 tick，final `00938ae02a4379946e31bba43c409d67f4b80b881c3043fd105709ed59c72001`）。
  - `npm run qa:sprites`：**234 张 / 25 组 × 6 帧 PASS**；`npm run qa:hero-art`：PASS（36/36）。
  - `npm run build:web` / `build:web:qa` / `qa:bridge`：干净 commit `609e643`、`gitDirty=false`；生产 44,458,734 B、`bundleSha256=faf91b99…`；QA 44,458,770 B、`bundleSha256=7749aed8…`；Bridge **13/13**（`0.5.0/ruleset-p3-5/content-p3-4/digest-v4/snapshot-v4`）；见质量报告 §13（构建产物不入库）。
  - `npm run test:p3-balance` 与 `npm run test:p3-sweep`：真实仿真报告见 `docs/qa/balance-report.md`、`docs/qa/p3-sweep-report.md`（小矩阵 26 局 0 通关 / 16 死亡 / 10 超时 / 0 错误，4 局到第 2 层；Bot 是规则代理）。

---

## 1.1 P3-B/C/D 完成（历史）

- **P3-B**：36 件池道具（8 主动）、24 协同、3 套装（9 个唯一套件）、朵朵 `bond_flower` / 蓝豆 `bond_horn` 专属初始被动；12 个新道具图标（基线+HD）；`BuildResolver` 新派生字段与 `guard/spike/coil/snowbloom/...` 行为；`P3B-ITEMS-01`、`P3B-ACTIVE-01`。目录见 `docs/item-catalog.md`，决策见 ADR 0008。
- **P3-C**：`Deals.angel_chance`（0.5 + 0.2×skipped，封顶 0.9，恶魔后 0）、`dealType` 入房、天使免费 2 选 1、离层跳过计数；炸弹半径 `G_ROCK→G_FLOOR` 与 `open_secret_if_bomb` 双向门/揭示/幂等；诅咒房首次支付半心 + 风险基座/上锁箱；牺牲房 4 档支付/奖励。`P3C-DEAL-01`、`P3C-BOMB-01`、`P3C-SACRIFICE-01`、`P3C-CURSE-01`，决策见 ADR 0006。
- **P3-D**：`Modifiers` 管线、5 契约（CT-01..CT-05，CT-01+CT-05 互斥）、6 挑战（barehand/glasscannon/chainreaction/notrade/timed/eliterush）、3 结局（归一/清白者/逃出地牢）、`SeedCodec`、`Daily`、`MetaStore` 档案/历史/解锁（LIVE 写入，历史上限 50，原子写/损坏备份）、`ExplorerBot`；`P3D-MOD-01`、`P3D-ENDING-01`、`P3D-SEED-01`、`P3D-META-01`、`P3D-BOT-01`。
- **UI / CLI**：标题页 `1` 契约、`2` 挑战、`3` 每日、`4` 档案/历史、`5` 种子码输入（`Controls` 唯一文本输入入口）；HUD 显示种子码/模式/结局；CLI 支持 `--contracts/--challenge/--daily/--seed-code/--bot=explorer`；`--bot=random` 仍拒绝。`npm run test:p3-sweep` 生成小矩阵报告（26 局）。
- **版本/格式**：`0.5.0` / `ruleset-p3-5` / `content-p3-4`；`snapshot-v4` / `digest-v4` / `replay-v4`；`qa/replay/example-replay-v4.json` 重录并通过；旧规则回放退出码 3。
- **本轮实测**：guards 135/135；runtime 101/101；prop 3000 层 0 违反；smoke PASS；sprites 234 张/25 组；hero-art PASS；回放 PASS；小矩阵 26 局报告已生成（0 通关 / 16 死亡 / 10 超时 / 0 错误，4 局到第 2 层）。浏览器 E2E-09～13 未执行，部分新协同只有组合断言，详见质量报告 §13。

---

## 2. P3-A 已完成内容（历史）

- **A1 楼层数据化**：新增 `game/data/floors.gd`：6 层 = 3 章 × 2 层，编码 `1-1..3-2`，主题 1/2/3 按章节复用；**Boss 扩展后 6 层映射 6 个独立 Boss**：1-1 `boss` 泥沼巨像 / 1-2 `boss4` 腐沼巨蟾 / 2-1 `boss2` 霜铃守卫 / 2-2 `boss5` 霜羽雪鸮 / 3-1 `boss3` 熔核暴君 / 3-2 `boss6` 熔心炎兽；`bossEncounter` 为 `mud_guardian/mud_toad/frost_guardian/frost_owl/magma_guardian/magma_beast`；`bossForm` 仅表示 `guardian/apex`；`Config.MAX_FLOOR := Floors.MAX_FLOOR = 6`；`Enemies.pool/boss_for_floor`、`world_view`、HUD 均走 `Floors` 表。
- **A2 生成器 v2**（`game/systems/dungeon_generator.gd`）：
  - 显式边树状生成：`_build_trunk` 生成主干，`_add_branches` 挂岔路（基础 9 条，楼层目标 13–16 房；labyrinth/40% 分支加成再 +2 岔路），最多重试布局 64 次；取消“网格相邻自动加门”的旧 `_connect/_ensure_connected`。
  - 隐藏房：选至少贴邻 2 间非起点普通房的空格，挂到 2 个普通锚点（锚点保持 combat 并保护）；记录 `world.secretCandidate`（from/to/方向/两侧门格/anchors）；失败回退记录 `secretFallback`/`generation.fallbacks`。500 种子实测两者均为 0。
  - Boss：所有门 BFS 最远房，优先叶子+有空邻格；`deal` 房是 Boss 旁挂 sealed 房，不参与最远距离比较；`resize_room(farthest, Config.ROOM_COLS, Config.ROOM_ROWS)`。
  - 分配：`item/treasure/shop` 先占死路；`challenge` 1-2 起且不在起点→Boss 主干；`curse` 第二章起 35%、`sacrifice` 1-2 起 35%（≤1/层，未命中保持 combat）；`elite` 1-2 起；隐藏锚点不参与功能房分配。
  - 所有房间（含分支/隐藏/交易）加入后统一 `finalize`：`decorate_room`、词缀（除 start/boss/deal）、写 `room.finalized=true`；普通房装饰至少 1 格保底。
- **A3 新房间骨架**：`game/data/rooms.gd` 冻结 12 类标签/入口提示/牺牲 4 档表 `SACRIFICE_TIERS`；`room_rules.gd` 冻结约束表与概率函数；`curse` 写 `cursePaid=false`，`sacrifice` 写 `{"tier":0,"maxTier":4,"claimed":[],"available":true}`。**P3-A 不执行半心支付、领奖或隐藏门爆破（P3-C）**。
- **A4 可读性**：HUD 显示楼层码；章节横幅（章首层“新章节”前缀）；暂停页 11 项小地图图例；`Config.MINIMAP_COLORS` 新增 `curse/sacrifice/elite`；隐藏房初始 `hiddenFromMap=true`，进入相邻房按原 `_reveal_secret_neighbors` 揭示；`GameState.goto_next_floor` 限定 1..MAX_FLOOR，第 6 层 Boss 出口触发 WIN。
- **A5 格式/测试**：`snapshot-v3` 房间新增 `finalized`，`world` 新增 `floorIndex/chapter/code/bossKey/bossEncounter/mainPath/secretFallback/secretCandidate/generation`；`digest-v3`/`replay-v3`；`qa/replay/example-replay-v3.json` 重录，schema 改名 `replay-v3.schema.json`，旧 v2 回放退出码 3。
- **测试/文档**：`qa_test_runner.gd` 新增 `P3A-FLOORS-01 / P3A-GEN-01 / P3A-SECRET-01 / P3A-ROOM-01 / P3A-DIGEST-01`；`CliRunner._audit_floor` 增加房型约束/最远 Boss/死路/隐藏候选/finalize/回退字段审计；`property_tests.mjs` 改为 6 层/3000 层；守卫新增 7 项 P3-A 检查；ADR 0004 与 README/docs 回填。BUG-0015 记录生成器 v2 开发期死路/候选不足（已在提交前关闭）。

### P3-A+ Boss 阵容扩展（历史）

- **新 Boss**：`boss4 腐沼巨蟾`（1-2）、`boss5 霜羽雪鸮`（2-2）、`boss6 熔心炎兽`（3-2）；`Enemies.DEFS/BOSS_IDS/BOSS_NAMES` 扩到 6 个 Boss，`is_boss` 覆盖全部；血量 `boss4=50+floor*10`、`boss5=60+floor*14`、`boss6=90+floor*18`；boss5 `fly=true`。
- **招式**（`game/data/bosses.gd`）：每只 3 招、共 18 处 `cdMin`；`NEW_MOVES` 新增 `boss4: spawn`、`boss5: dive`、`boss6: charge`。boss4=舌击/沼泡/孵卵；boss5=冰羽扇/霜风环/俯冲；boss6=熔火冲锋/爆炎新星/熔火召来。新 Boss 均半血阶段 2（冷却/弹数/追加弹幕），保留核心/破核/重建。
- **AI**（`game/scenes/entities/enemy.gd`）：新增 `_update_boss4/5/6`、`_spawn_boss_minions`；`_update_boss` 对 `name != "boss"` 触发 phase2；`_update_boss_telegraph` 为新状态映射 line/circle/summon；`world_view._enemy_frame` 新攻击状态映射帧 4。
- **资产**：新增 `qa/tools/extend_bosses.mjs`（3 只 32×32 原创 Boss 的基线帧 0/1）→ `assets:extend`（25 组 6 帧）→ `assets:refine`（222 HD）→ `assets:import`；`assets:rebuild` 顺序已包含 `assets:bosses`；`qa:sprites` 222 张/25 组 PASS。
- **测试**：`P3-BOSS-01` 扩为 6 Boss × 3 招式；`P3A-FLOORS-01` 断言 6 层 Boss ID 唯一且包含 boss4/5/6；`_suite_boss` 新增 `BOSS-07`：2/4 层实际击败 boss4/boss5 并观测 phase2/telegraph；6 层 BOSS-01..06 击败 boss6 通关。
- **版本/回放**：`0.4.1` / `ruleset-p3-4` / `content-p3-3`；`snapshot-v3`/`digest-v3`/`replay-v3` 结构不变；示例回放重录（initial `c07ad2ba…`，final `cc6fa2fc…`）；`p3_balance_sample` 已按 `ruleset-p3-4` 重跑。
- **文档**：ADR 0005、README、quality-report §11、determinism §14、test-plan/test-cases、asset-sources、ai-usage 同步更新。

---

## 3. 代码地图（P3-A 历史；P3-B/C/D 新增见 §1.1 与 ADR 0006–0008）

| 位置 | 作用 |
|---|---|
| `game/data/floors.gd` | **新增**：3 章 6 层冻结表、编码/主题/Boss 遭遇/房间目标/分支加成；`def/chapter_for/theme_for/code_for/boss_for/encounter_for/is_chapter_start/all_codes` |
| `game/data/rooms.gd` | **新增**：12 类房间标签/入口提示、牺牲 4 档表、`init_state(room)`（curse/sacrifice 骨架） |
| `game/data/room_rules.gd` | 生成约束常量、`should_spawn_curse/sacrifice`、`init_curse_room/init_sacrifice_room`、挑战房 2 波逻辑 |
| `game/systems/dungeon_generator.gd` | 生成器 v2：`_build_trunk/_add_branches/_secret_pockets/_select_boss/_path_keys/_combat_candidates/_link_rooms`、统一 finalize；`make_room` 增加 `finalized` 字段 |
| `game/systems/digest.gd` | `snapshot-v3`/`digest-v3`；`ROOM_KEYS` 增加 `finalized`；`world` 新字段 |
| `game/systems/replay.gd` / `game/cli/run_session.gd` | `replay-v3`；expect digest/snapshot v3 |
| `game/cli/cli_runner.gd` | `_audit_floor` P3-A 约束审计；sim 结果新增 `floorCode/chapter`；digest 输出 schema v3 |
| `game/autoload/config.gd` | 版本 `0.4.1/ruleset-p3-4/content-p3-3`；`MAX_FLOOR := Floors.MAX_FLOOR`；小地图新颜色 |
| `game/autoload/game_state.gd` | `start_floor` clamp 1..MAX_FLOOR；`goto_next_floor` 到顶不再推进 |
| `game/data/enemies.gd` | `pool` 按 `Floors.theme_for`；`boss_for_floor` 走 `Floors.boss_for` |
| `game/scenes/main.gd` | `_room_label` 用 `Rooms.entry_text`；`_populate_room` 新增 `curse/sacrifice` 骨架分支 |
| `game/scenes/ui/hud.gd` | 楼层码、章节横幅、小地图图例 `_draw_minimap_legend`、新颜色 |
| `game/scenes/world_view.gd` | 主题相关渲染改用 `Floors.theme_for(GameState.floor)` |
| `game/autoload/qa_bridge.gd` | `getState` 增加只读 `floorCode/chapter`（版本字段已 v3） |
| `qa/tools/config-guards.mjs` | 132 项（--perf 133）；P3-A 段在 P3-S 段后 |
| `qa/replay/replay-v3.schema.json` / `example-replay-v3.json` | v3 schema 与示例（seed 42/360 tick） |
| `docs/adr/0004-map-generation-rules.md` | P3-A 决策/验证/未实现边界 |
| `game/qa_tests/qa_test_runner.gd` | unit 64（新增 5 条 P3A-*）；prop 行新增 code/finalized/secretFallback/generationFallbacks |
| `scripts/cli/property_tests.mjs` | 500 种子 × 6 层 = 3000 层断言；检查 finalized/无回退/code |
| `scripts/cli/p3_balance_sample.mjs` | 标题/口径更新为 P3-A；规则版本 `ruleset-p3-4`；默认 max-ticks=1800 |
| `game/data/enemies.gd` / `bosses.gd` | 6 Boss 定义/名称/血量/ID 列表；6 Boss × 3 招式与 `NEW_MOVES` |
| `game/scenes/entities/enemy.gd` | boss4/5/6 AI、半血 phase2、预警映射、召唤 helper |
| `qa/tools/extend_bosses.mjs` | **新增**：3 个新 Boss 32×32 基线帧 0/1 程序化绘制 |
| `docs/adr/0005-p3-a-extra-bosses.md` | **新增**：6 层独立 Boss 映射/招式/资产/测试决策 |

---

## 4. 常用复跑命令（当前 P3 完整版）

```powershell
$env:GODOT_BIN = "C:\Users\22529\Desktop\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe"
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"

npm run test:guards
npm run test:runtime
npm run test:prop
node scripts/cli/sim.mjs --seeds=1-500 --audit=generation --out=qa/reports/p3a-audit-500.jsonl
node scripts/cli/replay.mjs qa/replay/example-replay-v5.json --out=qa/reports/replays/result-v5.json
npm run test:smoke
npm run test:p3-balance
npm run test:p3-sweep
npm run build:web
npm run build:web:qa
npm run qa:bridge
```

重录示例回放（仅当规则/内容/格式再次变化）：

```powershell
New-Item -ItemType Directory -Force qa/reports/p2/_ex | Out-Null
node scripts/cli/sim.mjs --seed=42 --character=duoduo --bot=scripted --max-ticks=360 --record-dir=qa/reports/p2/_ex --out=qa/reports/p2/_ex/out.jsonl --quiet
Copy-Item qa/reports/p2/_ex/run0000-seed42-duoduo-scripted.json qa/replay/example-replay-v5.json -Force
node scripts/cli/replay.mjs qa/replay/example-replay-v5.json --out=qa/reports/p2/_ex/check.json
```

---

## 5. 必须遵守的工程约束 / 踩坑

1. **旧 IP 卫生**：守卫扫描公开文本/文件名；规划文档在忽略目录，绝不移回根目录或 `git add -f`。提交时显式列文件，避免带入 `qa/reports/`。
2. **确定性**：玩法随机只走 `Rng` 命名流（`generation/combat/loot/bot`）；表现随机只走 `presentation`。表现字段（toast、相机、粒子、章节横幅动画）不进快照。P3-A 生成全部只消费 `generation`。
3. **版本联动**：任何规则/内容/字段改动必须升 `RULESET_VERSION`/`CONTENT_VERSION`/快照摘要回放版本，重录示例回放，更新 `config-guards.mjs`、`web_bridge_check.mjs`、`qa_test_runner.gd` 与文档。当前为 `ruleset-p3-6` / `content-p3-5` / v5。
4. **新 `class_name` 文件**：先 `npm run assets:import` 刷新全局类缓存，否则 Godot 解析不到新类名。
5. **生成器不变量**（P3-A 起）：
   - 所有房间必须统一 finalize（含隐藏/交易/分支），`finalized=true`；新增房型要补 `_audit_floor` 约束。
   - 隐藏房锚点必须保持 `combat` 且被保护，不能分配给 item/treasure/shop/challenge/elite/curse/sacrifice；`secretCandidate` 两侧门格/方向/锚点要同步。
   - Boss 最远比较必须排除 `deal` 旁挂房；`challenge` 必须在 mainPath 之外；`treasure/shop` 必须是死路；概率房未命中回落 combat、命中≤1/层。
   - 增加新房间/状态字段时同步 `Digest.ROOM_KEYS`/world 字段、`_audit_floor`、`property_tests.mjs`、`qa_test_runner.gd` 与文档。
6. **测试口径**：守卫是静态检查，不能代替运行时。当前权威：guards **135/135**、runtime **110/110**（unit 83、scene 12、prop 5、boss 7、perf 3）、prop 3000 层 0 违反、sprites 246 张/27 组、hero-art 48/48、smoke PASS、example replay-v5 PASS、P3-D E2E-09～13 5/5。**本轮未重跑** p3-sweep/p3-balance、`ci:quick`/`ci:full`、GPU/音频、`verify_p1` 200 局；Web 构建/只读 Bridge 见质量报告 §14，不要写成旧版数字或全部通过。
7. **已知观察项**：无头退出偶发 `WARNING: N ObjectDB instances were leaked at exit`（BUG-0011，不判失败）；标题页 headless D3D11 rAF 低帧率 BUG-0014 未定位（非门禁）；BUG-0010 心形基线半透明像素待确认。

---

## 6. 后续可选工作（P3 完成后的边界）

- 浏览器 E2E-09～13（标题契约/挑战/每日/种子码输入、刷新后历史/档案持久化、清空历史二次确认）尚未执行；需要先做 Web 构建并跑真实浏览器回归，再更新 test-cases/quality-report。
- 新协同的独立行为场景/属性测试（stormchain、thornburst、turretlink、frostsoul 等目前主要是组合断言或静态接线）；旧 18 件逐件对照与全部 24 协同逐分支断言可继续补强。
- 数值平衡：当前只有 GreedyBot 12 局与小矩阵 26 局规则代理样本，不代表人类通关率；扩大矩阵/调参需以报告数据为依据。
- P5 发布包装、跨平台确定性、`ci:full` 与 GPU/音频复跑仍未做；历史 P1/P3-A 文档中的旧版本数字是历史记录，不要当当前结果。

> 时间盒：保持“数据→实现→单测/场景/属性→回放/快照/文档→提交”闭环；未实测项不得写成已通过。

## 10. P4 四阶段改进（当前权威，0.7.0 / ruleset-p4-1 / content-p4-1，2026-12-25）

- **范围**：阶段一缺陷修复、阶段二可玩性外壳、阶段三内容加厚、阶段四 Bot/仿真/文档交付；详见 `IMPROVEMENT-PLAN.md` 与质量报告 §16；确定性规格 §17。
- **版本**：`0.7.0 / ruleset-p4-1 / content-p4-1`；`snapshot-v6 / digest-v6 / replay-v6`；旧 `example-replay-v5.json` 保留为版本不匹配拒绝样本。
- **当前实测（含鼠标 UI 追加）**：guards **144/144**；runtime **125/125**（unit 98、scene 12、prop 5、boss 7、perf 3）；prop 500 种子×6 层 3000 层 0 违反；smoke PASS（48 道具/30 协同/5 套装）；sprites **258 张/27 组**；hero-art **48/48**；example replay-v6 PASS（final `f9bd149cd33e176f1729611567b310cbd5be0e60c3995e87e02b9ad1423d4551`）；E2E **18/18**（新增 `p4_mouse_ui`）；bridge **13/13**；sweep 29 局 0 通关 / 14 死亡 / 15 超时 / 0 错误；balance 12 局 0 通关 / 5 死亡 / 7 超时 / 0 错误（Bot 代理，不代表人类）。
- **鼠标 UI 追加（commit `b4fb1f8`）**：`game/systems/ui_layout.gd`；主菜单/选角/档案三页/道具 24 件×2 页详情/敌人 19 条详情/设置音量条均可鼠标操作；修复 48 项道具图鉴溢出；E2E 新增 `p4_mouse_ui`，总数 **18/18**；guards **144/144**、runtime **125/125**（unit 98）/ 0 引擎错误。
- **干净构建（commit `b4fb1f8`，`gitDirty=false`）**：生产 `Web` 9 产物 **44,870,814 B**、`bundleSha256=9d3f1063284d9d15…`；QA `WebQA` 9 产物 **44,870,850 B**、`bundleSha256=9d1ea49edf7730c1…`；`qa:bridge` 13/13、`web_char_select` PASS、`web_smoke`/`web_test_x` 0 错误；干净工作区 sweep/balance 结果保持（29 局 0/14/15/0、12 局 0/5/7/0）。
- **鼠标 UI 追加**：`game/systems/ui_layout.gd`、`main.gd::_title_activate/_update_archive_input`、`hud.gd::_draw_meta_archive/_draw_archive_items/_draw_archive_world/_draw_settings`；主菜单/选角/档案三页/道具 24 件每页详情/敌人详情/设置音量条均为鼠标可选；`Controls.live_mouse_clicked()` 使用计数队列避免同帧双击丢失；截图更新至 `docs/art/screenshots/`（09 道具图鉴、10 敌人图鉴）。
- **关键入口**：`game/systems/settings_store.gd`、`game/data/room_layouts.gd`、`game/data/items.gd`（48 件）、`game/data/synergies.gd`（30 组）、`game/data/sets.gd`（5 套）、`qa/replay/example-replay-v6.json`、`docs/qa/playtest-plan.md`、`docs/art/screenshots/`。
- **已知未验证/未做**：真人试玩（仅计划/模板）、移动端触控（按决策不做）、`verify:p1 --web` 200 局重验收、真实 GPU/音频 RMS 复跑、nightly 远端 CI、跨平台确定性、实体手机。Bot 29 局 0 通关说明代理仍未通关；未据此下人类难度/平衡结论。

## 11. P5 视觉升级 M1–M5（当前，2026-12-25，仅表现层/资产，规则与版本不变）

- **变更**：整数缩放（ENEMY/TEAR 4.0）；`shaders/post_grade.gdshader` 章节调色/暗角/颗粒/热浪 + `SettingsStore.quality` 高/中/低（设置页可点击/键盘，持久化）；危险地形动态 + 环境粒子 + 动态光；角色 8 朝向 × 12 帧（新增待机/攻击蓄力/倒地，`HERO_EXTRA` 派生）、签名微粒/残影/护盾、精英金冠、Boss 二阶段染色；房型地面纹章、章节道具（木箱/骨堆/蘑菇/树根/冰晶/霜罐/雪堆/黑曜石/火盆/焦骨/熔岩块）、墙面挂饰、前景遮挡层；`Effects` 死亡/拾取/脚步 VFX 分级；`assets/sprites_2x` 306 键（EPX 2× + 角色边缘补光）、`SpriteFactory` 2× 加载与逻辑尺寸、`world_view` 2× 地板/墙体/门洞缓存与 1920×1080 窗口覆盖。
- **实测**：`test:guards` **146/146**；`test:runtime` **125/125**；`test:prop` 3000 层 0 违反；`qa:hero-art` **96/96 PASS**；`qa:sprites` **306 张 / 角色 12 帧 / 敌人 6 帧 PASS**；`qa:bridge` **13/13**；`web_smoke`/`web_test_x`/`web_char_select` 0 错误；1920×1080 与 960×540 真实 Chromium 截图 0 错误；`docs/art/screenshots/` 已更新为 1920×1080 实机图。
- **不变/未做边界**：规则 `ruleset-p4-1`、内容 `content-p4-1`、快照 `snapshot-v6`/回放 `replay-v6` 与示例回放摘要不变；2× 角色/敌人由 EPX 合成（角色额外 6 帧为派生帧），敌人/Boss 仍 6 帧；`verify:p1 --web`、真实 GPU/音频 RMS、nightly、跨平台、真人试玩、实体手机未执行。

### 11.1 收尾修复与最终干净构建（commit `7e99a4f`）

- **Web 进房性能修复**：移除 `_floor_bg` 中 2× 分辨率逐像素暖光/边缘压暗循环（改由 post 着色器 + `_draw_room_ao`），解决软渲染下 `p3d_daily_history` 过门导航 25s 超时回归；修复后 E2E **18/18 PASS**。
- **干净构建（`7e99a4f`，`gitDirty=false`）**：生产 `Web` 9 产物 **45,362,078 B**、`bundleSha256=5bcda8ce43ec96cd6b06d91c85fb001f754eec09b7e6161d8d2cc4285a5570cf`；QA `WebQA` 9 产物 **45,362,082 B**、`bundleSha256=a968c15943b5640c5896a03902974e1824ae2dadd4a45a559049f71637de3391`。
- **最终复跑**：guards **146/146**；runtime **125/125**；prop PASS（3000 层）；smoke PASS；示例回放 PASS（`f9bd149c…`）；`qa:hero-art` PASS（96/96）；`qa:sprites` PASS（306 张、12/6 帧）；`qa:bridge` 13/13；`web_smoke`/`web_test_x`/`web_char_select` 0 错误；E2E **18/18**；1920×1080 截图已重录并更新 `docs/art/screenshots/`（`git` 仅跟踪资产与文档，构建产物仍不入库）。

## 12. 探索式小地图 P5-M6（2026-12-26，纯表现层 HUD，commit `1b06068`）

- **新增/修改**：`game/systems/minimap_view.gd`（纯只读视图：可见集合、锚点揭示、图标映射、包围盒/格子尺寸、连廊）；`game/scenes/ui/hud.gd`（重写 `_draw_minimap` 面板 188×142 逻辑 / 376×284@1920、新增 `_draw_map_icon` 14 种小图标、13 项图标图例 `_draw_minimap_legend`）；`qa_test_runner.gd` +3 单测；`config-guards.mjs` +P5-M6 守卫。
- **规则**：已访问全显；门连通邻房在锚点（`visited && (cleared || SAFE_TYPES)`）旁显示轮廓与淡图标；战斗中锁门房不揭示下一圈；`hiddenFromMap` 未发现不显示；当前房脉动框、已清房绿点、已探计数、门连廊；开局仅起点+邻房轮廓。
- **图标**：起点旗、Boss 骷髅、宝藏宝箱、道具基座、商店金币、隐藏问号、挑战交叉剑、诅咒眼、牺牲火焰、天使星/恶魔角、宝库钥匙、精英王冠、战斗进行中圆点/已清对勾。
- **不变**：不改 `GameState`、快照/摘要/回放、规则/内容版本；版本仍 `0.7.0 / ruleset-p4-1 / content-p4-1 / snapshot-v6 / digest-v6 / replay-v6`。
- **实测**：guards **147/147**；runtime **128/128**（unit 101 / scene 12 / prop 5 / boss 7 / perf 3）；E2E **18/18**；`qa:bridge` **13/13**；1920×1080 实机截图重录并新增 `docs/art/screenshots/12_map_initial.png`（开局仅邻房轮廓）、`13_map_full.png`（QA 强制全探索核对图标）；暂停图例无溢出。
- **干净构建（`1b06068`，`gitDirty=false`）**：生产 `Web` **45,417,334 B** / `bundleSha256=1065d9db5a378759e760aa2c7ded694e587eaa6669fac0737879b2bd2183dda9`；QA `WebQA` **45,417,354 B** / `bundleSha256=08bd1aff262e5fb6d2dbb452b913ed9d53992c6c880311bcf400bb5cc8f44b37`。
- **未验证**：沿用前文（真人试玩、实体手机、真实 GPU/音频 RMS、`verify:p1 --web`、nightly、跨平台、低端机小地图绘制帧率专项）。
