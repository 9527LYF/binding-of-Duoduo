# 工程架构说明

> 当前版本（P6.3，2026-12-27）：`0.8.3 / ruleset-p6-4 / content-p6-4 / snapshot-v6 / digest-v6 / replay-v6`。P6 变更：85 件池道具（17 主动/68 被动）+ 每局 36 件本局池、36 协同/6 套装（「爆破专家」）、交易概率/魂心来源/恶魔池权重、HUD 左侧属性与交易概率、暂停属性+机制手册、敌人逐层成长、新机制+8 新主动、343 资产键；P6.1：取消连击/评级/奖励、32 件可叠加被动（`itemStacks`）、门洞通行走廊、满心提示节流、战斗房怪物图标与 15 项图例、牺牲房提示；P6.2：HUD 伤害/射速/多重/DPS 实时对齐实际发射（`tear_damage_preview/tear_interval_preview/tear_count_preview`）、贪心偶像金币掉落生效、商店价格刷新、道具/协同文案校准、交易概率面板=掷出阈值；**P6.3：真隐藏房（无初始门、清相邻锚点后地图 `crack` 裂纹线索、炸弹破墙开门）、5 件炸弹道具（抛投手套/矿工帽/热熔粉/震荡引信/集束雷管）+ 炸弹开箱**。历史细节见下文与 `docs/p6-gameplay-improvement-plan.md`。

## 1. 总览

- **引擎**：Godot 4.7.2 stable（`config/features=PackedStringArray("4.7", "GL Compatibility")`），2D、GL Compatibility 渲染器。
- **显示**：窗口/视口 960×540，`canvas_items` 拉伸、`keep` 宽高比；纹理默认最近邻过滤。
- **场景入口**：`game/scenes/main.tscn`。节点树：

```text
Main (Node2D, scenes/main.gd)
├─ WorldView (Node2D, scenes/world_view.gd)      # 房间/实体/特效/光照绘制
└─ HUD (CanvasLayer, layer=10)
   └─ HUDView (Node2D, scenes/ui/hud.gd)         # 标题/选角/HUD/暂停/结算/小地图
```

- **逻辑循环**：`scenes/main.gd` 的 `_process(delta)` 只负责每渲染帧采样一次 LIVE 输入并累积真实时间，按固定 `TICK_DT = 1/60s`（每帧最多 8 步）调用 `step(TICK_DT)`；玩法只用固定 tick 与累积计时。无头/回放路径由 `res://cli/cli_main.tscn`（仅挂 `main.gd` 的轻量 Node2D，无 WorldView/HUD 子节点）启动，`main._ready` 在 CLI 参数下 `set_process(false)`，由 `game/cli/cli_runner.gd` / `run_session.gd` 逐 tick 调用 `Controls.begin_tick(GameState.tick)` + `main.step(TICK_DT)`，与 LIVE 共用同一 `step()`，不走 `_process`。`main.gd` 只在非 CLI 分支解析 `WorldView/HUD` 子节点。
- **输入**：`project.godot` 的 `[input]` 定义全部 26 个动作（含标题元信息 `meta_contract/meta_challenge/meta_daily/meta_archive/meta_seed`）；玩法与状态机只通过 `Controls` autoload 读取，`Controls` 是唯一直接调用 `Input.is_action_*` 的脚本（另用 `_input` 缓冲极短按键与种子码文本输入）。

## 2. 全局单例（autoload）

| 名称 | 文件 | 职责 |
|---|---|---|
| `Config` | `game/autoload/config.gd` | 全局常量、平衡/视觉参数、半心/商店/挑战常量、版本基线（`GAME_VERSION=0.7.0`、`RULESET_VERSION=ruleset-p3-6`、`CONTENT_VERSION=content-p3-5`、`TICK_RATE=60`、`MAX_FLOOR=Floors.MAX_FLOOR=6`、`MAX_RED_HALF=24`、`SOUL_CAP_HALF=12`） |
| `Rng` | `game/autoload/rng.gd` | 命名流随机：`generation/combat/loot/bot/presentation`，SHA-256 域分隔派生，`reset_run(seed)`、`state_snapshot()`、`churn_presentation()` |
| `Controls` | `game/autoload/controls.gd` | 输入抽象：`LIVE/SCRIPT/REPLAY` 三来源、每 tick 一份状态与按下/松开边沿、逐 tick 动作快照行 |
| `EventBus` | `game/autoload/event_bus.gd` | 全局信号总线：状态/房间/拾取/Boss/宝箱/商店/玩家/结局信号 |
| `GameState` | `game/autoload/game_state.gd` | 整局状态、显式种子开局/清理、逻辑 ID、快照数据源、七态状态机常量 |
| `Effects` | `game/scenes/fx/effects.gd` | 表现层粒子/飘字/冲击波数据（存放于 `GameState.parts/floatingTexts`，不进逻辑快照）与 `roll_hit_impact()`（`presentation` 流） |
| `SpriteFactory` | `game/autoload/sprite_factory.gd` | 精灵取图：优先 `assets/sprites_hd`，缺失回退 `assets/sprites` |
| `AudioDirector` | `game/autoload/audio_director.gd` | 运行时合成音效/BGM（运行期噪声使用 `presentation` 流；不参与玩法摘要） |
| `QaBridge` | `game/autoload/qa_bridge.gd` | 只读 QA Bridge：仅 Web QA 构建（feature `qa`）+ 本地地址挂载 `window.__TUANZI_QA__`（`isReady/getState/getBuildInfo`，对象冻结） |

## 3. 数据与规则层

| 目录/文件 | 说明 |
|---|---|
| `game/data/characters.gd` | 三角色：`duoduo`（朵朵）/`landou`（蓝豆）/`juanjuan`（卷卷）属性、配色、怒气、初始主动与专属初始被动（`bond_flower`/`bond_horn`） |
| `game/data/items.gd` | 36 件池道具定义（8 主动/28 被动，含品质/权重/所属池/套装/冷却）；`potion` 为卷卷专属初始主动，`fallback`（余烬）为池空降级 |
| `game/data/item_pools.gd` | 5 主池 `treasure/shop/boss/deal(devil|angel)/risk`、池别名、成员过滤、品质×基础权重归一与纯函数 `weighted_index` |
| `game/data/sets.gd` | 4 套装定义（黏黏家族/霜星/贪吃鬼/雷暴，各 3 件共 12 个唯一套件）、`active_for(owned)` 与 `progress(p)` |
| `game/data/consumables.gd` | 商店消耗品格（红心果/魂心露/钥匙/炸弹）与基础价 |
| `game/data/floors.gd` | P3-A 3 章 6 层冻结表：`code/theme/boss/bossEncounter/bossForm/bossName/roomCountTarget/branchExtra*`；**6 层各一个独立 Boss**（boss/boss4/boss2/boss5/boss3/boss6；bossForm 为 guardian/apex）；`MAX_FLOOR` 与主题/Boss/章节辅助查询 |
| `game/data/rooms.gd` | 房间类型标签/入口提示、诅咒/牺牲房状态；`grant_curse_rewards`、`try_sacrifice` 4 档支付/奖励（P3-C 完成） |
| `game/data/room_rules.gd` | P3-A 生成约束（必选/概率上限/隐藏房邻接）、挑战房 2 波配置/刷怪/波间计时/奖励基座、诅咒/牺牲初始化函数 |
| `game/data/bosses.gd` | `BossPatterns` **6 Boss × 3 招**式表（权重/冷却/预警/弹幕参数）与 `pick/cooldown`（只走 combat 流）；新 boss4/5/6 各 3 招，`NEW_MOVES` 6 项 |
| `game/data/enemies.gd` | **19 个敌人定义（13 小怪 + 6 Boss）**：`boss` 泥沼巨像 / `boss2` 霜铃守卫 / `boss3` 熔核暴君 / **`boss4` 腐沼巨蟾 / `boss5` 霜羽雪鸮 / `boss6` 熔心炎兽**；`BOSS_IDS`/`BOSS_NAMES`、按 `Floors` 主题取小怪池、按 `Floors` 表取 Boss 遭遇与血量公式 |
| `game/data/curses.gd` | 4 种楼层诅咒（`generation` 流抽取） |
| `game/data/synergies.gd` | 24 组道具协同（定义 + `has_syn/count`；效果统一由 BuildResolver 汇总） |
| `game/data/room_affixes.gd` / `elite_traits.gd` | 6 种房间词缀、4 种精英词缀（`generation` 流） |
| `game/systems/combat.gd` | 半心伤害（`Economy.hurt_player_half`）、冰冻概率（`combat`）、掉落/炸弹金币（`loot`）、清房/挑战波次、Boss 出口与解除交易房 sealed |
| `game/systems/item_effects.gd` | 道具获得/主动装备与切换/8 个池内主动使用（mudspray/thunder/blink/purify/nova/mint/turret/lullaby）、冷却、炮台 tick、测试模式满 36 件 |
| `game/systems/build_resolver.gd` | 派生属性唯一计算点（固定 ID 序、顺序无关、幂等）、协同/套装汇总、9 类 hook 调度（每 tick 预算 24 / 深度 2） |
| `game/systems/economy.gd` | 半心伤害/回复/容器/魂心、`pay_half_heart`/`pay_containers`、商店价格/折扣、消耗品生效 |
| `game/systems/shop_system.gd` | 商店 3 格（2 道具+1 消耗品）；按 `room.dealType` 生成天使（2 选 1）或恶魔（红心容器）2 报价 |
| `game/systems/dungeon_generator.gd` | P3-A 生成器 v2（`generation` 流；显式主干+岔路、重试布局、隐藏房 2 锚点与 `secretCandidate`、最远 Boss、死路优先、统一 finalize）；P3-C 新增 `clear_rocks`、`open_secret_if_bomb`（双向门/揭示/幂等） |
| `game/systems/depth.gd` | 连击/阶段评分/连锁爆炸（`_blast_depth` 每局重置） |
| `game/systems/digest.gd` | `snapshot-v6` 逻辑快照（含 P3-B/C/D 字段与宝库 `vaultPaid`：dealPicked/curseRewardGranted/secretOpened/dealsSkipped/angelDealsTaken/ending/seenEnemies/modifiers 等）、`digest-v5` 规范化 SHA-256、字段级 `diff_snapshots` |
| `game/systems/replay.gd` | `replay-v6` 校验/读写（头部可选 `dailyDate`）、版本比较（不匹配返回 code 3） |
| `game/systems/failure_bundle.gd` | 失败现场包写出（`meta/replay/snapshot/digest/log/report`） |
| `game/systems/bitmap_font.gd` | 文本渲染（ASCII 5×7 点阵 + Fusion Pixel TTF） |
| `game/data/deals.gd` | 天使概率/交易类型掷骰（`generation` 流）与标签 |
| `game/data/contracts.gd` | 5 契约 CT-01..CT-05 与互斥对 CT-01+CT-05 |
| `game/data/challenges.gd` | 6 挑战固定种子/角色/参数 |
| `game/systems/modifiers.gd` | 契约/挑战合并为冻结 modifierSet 的唯一解析点与 query API |
| `game/systems/endings.gd` | 三结局（归一/清白者/逃出地牢）判定与说明 |
| `game/systems/seed_codec.gd` | 种子码 `DD-XXXX-XXXX` 编解码/校验 |
| `game/systems/daily.gd` | 每日日期→31 位种子/角色/解锁哈希派生 |
| `game/systems/meta_store.gd` | 档案/历史/解锁（user://，原子写、损坏备份、历史 50 条上限） |
| `game/cli/` | `cli_runner.gd`（sim/replay/smoke/audit 入口，支持 contracts/challenge/daily/seed-code）、`run_session.gd`、`bots.gd`（`ScriptedBot`、`GreedyBot`、`ExplorerBot`） |
| `qa/sim/` | `matrix.json` + `sweep.mjs`（`npm run test:p3-sweep`，ExplorerBot 小矩阵 → 报告） |

## 4. 场景、更新流与确定性边界

- **状态机**：`TITLE / SELECT / FLOOR / PLAY / PAUSE / DEATH / WIN`。`TITLE` 是主菜单（不选人），按回车/空格进入 `SELECT` 角色选择页，再按回车/空格开局；角色选择页 `Esc/Q` 返回主菜单。`GameState.tick` 为已完成的逻辑 tick 数，只在活跃状态（FLOOR/PLAY/DEATH/WIN）推进；PAUSE 期间冻结，TITLE/SELECT 不计数。
- **开局**：`main.start_run_explicit(character, seed, cfg, test_mode)` → `GameState.new_run(char_id, run_seed, cfg)`：`_build_run_config` 先经 `Modifiers.resolve` 冻结契约/挑战参数、按 `unlockedItems` 计算 `unlockSetHash`、写入 `dailyDate`；显式种子（`run_seed<0` 仅在此时由 `Crypto` 生成一次）→ `Rng.reset_run(seed)` → 清理全部局内状态 → `start_floor()`；随后 `main._sync_world()` 进入起始房。LIVE 标题页确认/死亡重开走同一入口（读取 `MetaStore` 档案解锁集，应用 `titleContracts/titleChallenge/titleDaily/titleSeedOverride`，默认生成新种子）；CLI/回放/仿真使用显式种子与冻结配置。
- **玩家/敌人/弹幕/拾取**：`player.gd`、`enemy.gd`、`projectiles.gd`、`pickups.gd` 以静态函数操作 `GameState` 中的字典实体；每帧逻辑由 `main._update_world(dt)` 固定顺序驱动；所有随机调用显式传流名。
- **逻辑 ID**：敌人/泪弹/敌弹/拾取/宝箱/炸弹/心/基座/商店条目通过 `GameState.next_id()` 分配，每局从 1 开始；快照列表按 ID 排序，表现字段（`deadAt/flash/telegraph*`）不进快照。
- **快照/摘要**：`Digest.state_snapshot()` 只收集玩法状态（不含粒子/飘字/提示/相机/表现流/Bot 流/构建信息），规范化为排序键 JSON 后 SHA-256；检查点每 60 tick + 终局 tick，另有 `--trace-digest` 每 tick 摘要与 `--snapshots-dir` 全快照用于跨构建字段级 diff。
- **事件**：`EventBus` 信号由 `RunSession` 订阅并写入 `events`（`floor_enter/room_entered/room_cleared/boss_killed/boss_phase_changed/chest_opened/shop_purchased/item_picked/run_win/run_death`），不参与摘要。
- **绘制**：`world_view.gd` / `hud.gd` 只读 `GameState` 与 `Controls`；绘制缓存不进入模拟。角色与敌人使用 6 帧序列 `0..3` 行走循环 / `4` 攻击 / `5` 受击（`_player_frame` / `_enemy_frame`，纯表现；帧选择只读运行状态与 `GameState.fx`）。

## 5. 字体与文本

- 中文：Fusion Pixel 12px proportional zh_Hans（SIL OFL 1.1），由 `bitmap_font.gd` 的 `CN_FONT` 加载；ASCII 为 `assets/font/bitmap5x7.json` 位图字模。字体许可与来源见 `docs/asset-sources.md`。
- HUD 统计列显示 `时间/楼层/击杀/道具/种子`；暂停/死亡/胜利页显示种子码与 `C 复制种子` 提示；P3-D 标题页显示契约/挑战/每日/种子码并支持 `1`–`5` 元信息入口、种子码文本输入、档案/历史面板；胜利页显示 `GameState.ending` 与条件。

## 6. 构建、CLI 与回放入口

```text
Godot 4.7.2 (GODOT_BIN)
 ├─ node scripts/build_web.mjs            → 生产 Web 预设 "Web"    → game/build/web/    （无 QA Bridge，无 qa 特性）
 ├─ node scripts/build_web.mjs --qa       → QA Web 预设 "WebQA"     → game/build/web-qa/ （custom_features="qa"）
 └─ node game/web/serve.mjs [端口] [--dir=build/web-qa] → 本地静态服务（默认 game/build/web）

node scripts/cli/sim.mjs     → godot --headless --path game res://cli/cli_main.tscn -- --sim ...     （JSONL 结果 / 录制 / trace / 失败包）
node scripts/cli/replay.mjs  → godot --headless --path game -- --cli=replay （replay-v6 校验/回放；退出码 0/1/2/3）
node scripts/cli/trace_diff.mjs <traceA> <traceB> [snapsA] [snapsB]        （首个差异 tick + 字段级 diff）
node scripts/cli/verify_p1.mjs [--web]                                     （P1 验收汇总，输出 qa/reports/p1/）
godot --headless --path game -- --smoke                                    （900 tick 脚本冒烟 + 断言）
godot --headless --path game -- --audit=generation --seeds=1-40            （生成审计 JSONL）

node scripts/cli/p2_runtime_tests.mjs --suite=all                           （P2 运行时 unit/scene/prop/boss/perf 套件）
node scripts/cli/property_tests.mjs                                         （fast-check 500 种子属性检查）
node scripts/cli/e2e_playwright.mjs [--repeat=3]                            （Playwright 关键路径 E2E + 失败四件套）
node scripts/cli/p3_balance_sample.mjs --seeds=1-12 --max-ticks=2400          （小样本仿真与 docs/qa/balance-report.md）
node qa/sim/sweep.mjs                                                        （P3-D 小矩阵批量仿真 → docs/qa/p3-sweep-report.md）
node scripts/cli/godot_import.mjs                                           （新 PNG 后触发 Godot 资源导入）
node scripts/ci/quick.mjs / node scripts/ci/full.mjs                        （PR 快套件 / Nightly 全量；GitHub Actions 同源）
```

- 两个 Web 构建产物均为 9 个文件，`build-info.json` 记录 `preset/qaBuild/gitCommit/gitDirty/builtAt/artifacts/bundleSha256`（不参与玩法摘要）。
- 包装器捕获 Godot stdout/stderr，扫描未预期引擎错误；失败时自动保留失败现场包（`qa/reports/failures/`，被 `.gitignore` 忽略）。CLI 包装器使用轻量场景 `res://cli/cli_main.tscn`（无绘制层）；直接运行 `godot --headless --path game -- --smoke` 仍走 `main.tscn`，同样是 CLI 模式。
- `qa/reports/`（含 p1 验收产物、trace、失败包）与 `game/build/` 均不入库。

## 7. QA 与工具层

```text
qa/tools/
├─ env.mjs                 统一路径（REPO_ROOT/GAME_DIR/REPORTS_DIR）、outDir、browserEnv（CHROME_PATH 必填校验）
├─ config-guards.mjs       静态配置守卫（135 项：P0/P1 + P2 6 帧覆盖/播放接线 + P3-S 池/构筑/半心/房间/Boss + P3-A/P3-A+ 楼层/生成器/摘要 + **P3-B/C/D 36 道具/24 协同/3 套装/交易/爆破/契约/挑战/结局/档案/ExplorerBot/UI** + **P3-L 糖糖/宝库/雷暴/凶暴** + 246 资产；--perf 环境项见质量报告 §13）
├─ extend_bosses.mjs        **Boss 扩展新增**：程序化绘制 boss4 腐沼巨蟾 / boss5 霜羽雪鸮 / boss6 熔心炎兽 32×32 基线帧 0/1
├─ extend_actor_frames.mjs 角色 0..5 帧（新角色从 icon_art 重绘，旧角色沿用基线）与 27 组角色/敌人/Boss 2..5 帧（基线 0/1 确定性位移/倾斜/镜像）
├─ icon_art.mjs / redraw_icons.mjs / refine_sprites.mjs / art_qa.mjs / hero_art_qa.mjs   像素资产脚本与 QA
├─ hero_seed.mjs / seed_preview.mjs / fetch_web_template.mjs / record_demo.mjs
├─ web_smoke.mjs / web_test_x.mjs / web_char_select.mjs / web_visual_qa.mjs / web_perf.mjs   P0 浏览器回归 + 性能基线/门禁
├─ extend_item_icons.mjs   P3：补齐 36 件池道具 14×14 基线图标（P3-B 新增 12 个）与 16×20 契约商人 `dealKeeper`
├─ web_bridge_check.mjs    P1：生产无 Bridge / QA 只读 Bridge / 暂停 tick 冻结（版本字段已更新 P4 0.7.0/ruleset-p4-1/content-p3-5/digest-v5）
├─ web_gpu_mobile_qa.mjs   P2：D3D11 真实 GPU 检查、桌面/375×667 触屏视口截图与帧率
└─ audio_qa.mjs            P2：WebAudio 输出端 Analyser 采样（音乐/射击 RMS；点击与纯键盘两条路径）
game/qa_tests/
├─ qa_test_runner.tscn / qa_test_runner.gd   运行时 unit/scene/prop/boss/perf 套件（无头 Godot）
qa/replay/
├─ replay-v6.schema.json   replay-v6 JSON Schema
└─ example-replay-v6.json  可回放示例（seed 42，朵朵，ScriptedBot，360 tick，ruleset-p4-1）
scripts/cli/
├─ common.mjs / sim.mjs / replay.mjs / trace_diff.mjs / verify_p1.mjs
├─ p2_runtime_tests.mjs / property_tests.mjs / e2e_playwright.mjs / smoke_run.mjs / p3_balance_sample.mjs / godot_import.mjs
qa/sim/
├─ matrix.json / sweep.mjs    P3-D 小矩阵与报告流水线
scripts/ci/
├─ lib.mjs / quick.mjs / full.mjs
.github/workflows/ci.yml    PR quick + nightly 全量（已配置，远端未实际执行）
```

- 浏览器脚本统一通过 `CHROME_PATH` 指定浏览器（缺失清晰报错 `exit 1`），`GAME_URL` 或位置参数指定 URL，`QA_OUT_DIR` 覆盖输出目录。
- `web_bridge_check.mjs` 失败时在 `qa/reports/failures/` 写平台失败包；Playwright E2E 失败/探针包写 `qa/reports/p2/e2e-failures/<case>-<时间>/`（`screenshot.png/console.log/meta.json/trace.zip`）。

## 8. 已知限制与后续阶段

1. P2 已落地：无头运行时 unit/scene/boss/perf 套件、500 种子属性（fast-check 数据驱动）、Playwright E2E 3 连与失败四件套、真实 GPU/移动视口、WebAudio RMS 自动化、性能基线与门禁、CI 工作流（远端未实际运行）。实现选择：未引入 GdUnit4/GUT 外部插件，改用项目内轻量 GDScript 断言运行器；未采用 Python+Hypothesis（本机 pip 构建依赖失败），改用 Node fast-check。
   P3-S 已落地：24 件池道具/5 池/16 协同/1 套装/BuildResolver/9 类 hook 预算、半心红心/魂心、商店 3 格与折扣、安全宝藏/2 波挑战/恶魔交易房、3 Boss 各 1 个新招式；快照/摘要/回放 v2（历史）。
   P3-A 已落地：3 章 6 层 `Floors` 表、生成器 v2（主干+岔路/死路优先/最远 Boss/隐藏房 2 锚点+爆破候选/统一 finalize）、安全宝藏/挑战/诅咒/牺牲房骨架、章节横幅与小地图图例；`snapshot-v3`/`digest-v3`/`replay-v3`；500 种子 × 6 层 = 3000 层审计 0 违反；见 ADR 0004。
   Boss 阵容扩展已落地：3 个原创 Boss（boss4/5/6）与 6 层独立 Boss 映射、6 Boss × 3 招式/AI/phase2/预警/召唤、3 套 32×32 6 帧像素资产、`ruleset-p3-4`/`content-p3-3`；运行时 90/90（boss 7/7）、sprites 222/25 组、回放重录；见 ADR 0005（历史）。
   P3-B/C/D 已落地：36 道具/8 主动/24 协同/3 套装/角色初始被动；天使/恶魔、炸弹破岩/隐藏门、诅咒/牺牲；5 契约/6 挑战/3 结局/种子码/每日/档案解锁/ExplorerBot/UI/批量仿真；`snapshot-v4`/`digest-v4`/`replay-v4`；见 ADR 0006/0007/0008 与 `docs/item-catalog.md`。
2. 当前限制：浏览器 E2E-09～13 未在本轮执行；部分新协同/被动仅有组合断言或静态接线；小矩阵/平衡报告为 Bot 规则代理样本，不代表人类；跨平台确定性与远端 CI 执行未验证。
4. GreedyBot 只作确定性/健壮性冒烟，不代表人类难度或通关率；P3-S 平衡报告仅 12 局小样本。`roll_item` 逆序固定发牌与 BUG-0005 分支房漏 finalize 已在 P3-S 修复。
5. 真实手机、人耳听感评审与真人盲测未执行；仓库暂无整体开源许可证（`package.json` 标为 `UNLICENSED`）；名称与商标未完成公开查重。

## P4 新增/变更模块（2026-12-25）

| 位置 | 作用 |
|---|---|
| `game/systems/settings_store.gd` | `SettingsStore`：`user://settings.json` 原子读写（音量/震动/全屏/测试模式/新手提示），即时应用到 `AudioDirector`/`GameState.add_shake`/桌面全屏；不进入快照与回放 |
| `game/data/room_layouts.gd` | `RoomLayouts`：按主题的 7×11 房间模板与 Boss 房模板，生成器 `decorate_room` 居中盖章并跳过门区/中央安全区；模板 id 写入 `room.layout` |
| `game/autoload/controls.gd` | 新增 `pause_page/meta_settings/meta_deep`（界面动作，不在 GAMEPLAY_ACTIONS）；鼠标瞄准/左键（仅 LIVE）；运行时注入手柄默认映射（不影响 SCRIPT/REPLAY 输入快照） |
| `game/autoload/audio_director.gd` | `set_volumes`/`set_zone`、3 章 + Boss 音乐和弦表 `MUSIC_THEMES`；仍只用默认 Master 单总线（Web 兼容） |
| `game/data/items.gd` / `sets.gd` / `synergies.gd` | 48 件池道具（9 主动）/30 协同/5 套装；新套装 `soul_weave`（soulbloom+soulprism+soulcage） |
| `game/systems/build_resolver.gd` / `projectiles.gd` / `item_effects.gd` | 新增回声道具/溅射/弹射增伤/大泪滴/魂心上限与按魂心增伤/狂暴/招财/苔藓/凝霜/贪心；新增 `soul_fortress` 等协同 hook |
| `game/scenes/entities/enemy.gd` / `combat.gd` | 6 种普通敌人行为（orbiter/phaser/slammer/bomber/shielded/charger）、Boss 1-1 二阶段补齐与 6 Boss 二阶段专属招式层、深层敌人成长 |
| `game/data/floors.gd` / `game/autoload/game_state.gd` | 深层模式：`Floors.def` 对 >6 层取模复用、`code_for` 返回 `深N`、`DEEP_MAX_FLOOR=12`、`run_config.deep`/`GameState.deep_mode` 入摘要 |
| `game/scenes/ui/hud.gd` / `game/scenes/main.gd` | HUD 重排、暂停构筑页、设置页、新手提示、选角锁定、限时倒计时、档案 3 页图鉴、音频分区/UI 音效接线 |
| `qa/replay/replay-v6.schema.json` / `example-replay-v6.json` | v6 格式 schema 与重录示例（v5 示例保留为拒收样本） |
| `qa/tools/config-guards.mjs` / `qa_tools` | 守卫 143 项；运行时 124 项（含 P4 断言）；`qa_bridge.gd` 只读状态增加 `player` 与 `room.grid/cols/rows/tile` 供 E2E BFS 导航 |
