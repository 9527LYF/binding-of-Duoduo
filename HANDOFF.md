# 接手文档（HANDOFF）

> 更新时间：2026-12-22 ｜ 当前分支：`main`（已同步 `origin/main`，最新提交 `9a40025`）
> 当前版本：`GAME_VERSION=0.3.0`、`RULESET_VERSION=ruleset-p3-2`、`CONTENT_VERSION=content-p3-1`
> 确定性格式：`snapshot-v2` / `digest-v2` / `replay-v2`
> 阶段：**P0 + P1 + P2 + P3-S 已完成并本机实测**；**P3-A～D 尚未开始**；P5 发布包装未做。

---

## 0. 接手先看什么（10 分钟）

按顺序读：

1. `README.md`（当前状态、操作、命令、目录结构）
2. `docs/qa/quality-report.md` 的 **§9**（当前 `ruleset-p3-2` 的权威实测；§3–§8 是 P1/P2 历史记录，旧版本号/旧摘要不要当现状）
3. `docs/determinism.md`（§1–§8 确定性契约；§12 为 P3-S 更新；§9 为 `ruleset-p1-2` 历史）
4. `docs/adr/0001-p3-s-item-pools-and-build.md`、`docs/adr/0002-p3-s-half-heart-shop-and-deal.md`
5. `docs/qa/bug-report.md`（BUG 状态；BUG-0004/0005 已在 P3-S 关闭）
6. 已移至忽略目录的 `qa/reports/朵朵的结合-测开向扩容改造计划.md`：本地规划参考（P3 详细范围见其 P3 章节；`qa/reports/` 被 `.gitignore` 覆盖，守卫扫描跳过）。**它含旧 IP 关键词，绝对不要从 `qa/reports/` 移回根目录或 `git add -f` 提交**，否则 `npm run test:guards` 会因为公开文本去 IP 检查失败。需要时只读。

先跑一遍最小检查（PowerShell）：

```powershell
cd D:\proj\mihoyou\binding-of-Duoduo
$env:GODOT_BIN = "D:\proj\mihoyou\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe"
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"
npm run test:guards
npm run test:unit
```

当前预期：守卫 `125/125`；unit `59/59`（约 15–20 秒）。

---

## 1. 本机环境与运行方式

- 系统：Windows / PowerShell；Node `v24.13.0`（要求 `>=24 <25`）；npm `11.6.2`。
- Godot：**必须用 console 版**
  `D:\proj\mihoyou\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe`
  （桌面版/其它副本可能无法写输出文件，导致 `FileAccess` 失败或挂起）
- Chrome：`C:\Program Files\Google\Chrome\Application\chrome.exe`（`CHROME_PATH`）
- 无头测试/构建前都需要设置 `GODOT_BIN`；浏览器/E2E/Web Bridge 需要 `CHROME_PATH`。

### 本地服务器（用户试玩）

- 当前已有一个后台服务在 **http://localhost:8080/**（PID 28400，`game/build/web` 干净构建 `fa5fadf`，`gitDirty=false`）。
- 若服务没了/端口冲突：

```powershell
Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue
Start-Process node -ArgumentList "game/web/serve.mjs","8080" -WorkingDirectory "D:\proj\mihoyou\binding-of-Duoduo" -WindowStyle Hidden
# 或前台：node game/web/serve.mjs 8080
```

- 零依赖静态服务器 `game/web/serve.mjs [port] [--dir=build/web-qa]`；`--dir` 相对 `game/` 解析；默认 `game/build/web`。
- `game/build/` 被忽略，不入库。构建后用浏览器 `Ctrl+F5` 刷新；生产构建无 QA Bridge；`WebQA` 构建（`game/build/web-qa`）仅 localhost 启用只读 Bridge。

### 常用命令

| 命令 | 说明 | 当前基线/耗时 |
|---|---|---|
| `npm run test:guards` | 静态守卫（非单元测试）；`--perf qa/reports/web_perf/perf.json` 为 126 项 | **125/125**；<1s |
| `npm run test:unit` | 无头运行时 unit 断言 | **59/59**；~15–20s |
| `npm run test:scene` / `test:boss` / `test:perf-logic` | 场景 / Boss 流程 / 逻辑性能 | 11/11、6/6、3/3 |
| `npm run test:prop` | 500 种子生成/属性数据集（Godot）再跑 `property_tests.mjs` | prop 5/5 + fast-check PASS；~45–60s |
| `npm run test:runtime` | unit+scene+prop+boss+perf 全量 | **84 条断言**；~95–120s |
| `npm run test:property` | 只跑 fast-check（需已有 `qa/reports/p2/property-seeds.jsonl`） | 与上面 property 相同 |
| `npm run test:p3-balance` | 12 局 GreedyBot 小样本并重写 `docs/qa/balance-report.md` | ~45s；会改 tracked 文档，重跑后记得提交 |
| `npm run build:web` / `build:web:qa` | 生产 / QA Web 构建（写 `build-info.json`） | 各 ~15–25s |
| `npm run qa:gpu-mobile` / `qa:audio` / `qa:perf` | 需本地服务器（`GAME_URL` 或默认 8080）与 `CHROME_PATH` | 各自 ~25–30s |
| `npm run test:e2e` | Playwright 关键路径 E2E + 失败四件套；需先 `build:web:qa` + `CHROME_PATH`；可加 `-- --repeat=3` | 12/12（3 连）~2 分钟 |
| `npm run verify:p1` / `-- --web` | P1 验收 18 项（含 200 局单进程 + 200 次独立新进程初始快照对照）；有 `CHROME_PATH` 才跑 Web Bridge 项 | ~10 分钟 |
| `npm run ci:quick` | PR 快套件（**19 步**，含远端 PR 新增 `godot-import` 先于运行时套件） | ~5–7 分钟 |
| `npm run ci:full` | Nightly 全量（**19 步**，含 verify_p1、E2E `--repeat=3`） | ~11–13 分钟 |
| `npm run assets:rebuild` | 6 帧扩展 → 图标/NPC 基线 → 重画 → HD 精修 → Godot 导入 | ~20–40s |
| `npm run assets:import` | 单独 `godot --headless --import` | ~19s |

> 命令包装器在 `scripts/cli/`、`scripts/ci/`；`qa/reports/` 全目录被忽略，随时可重建。`docs/qa/balance-report.md` 例外：生成后入库。

### 把浏览器/手工验证用到的环境变量

```powershell
$env:GODOT_BIN = "D:\proj\mihoyou\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe"
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"
# 可选：
$env:GAME_URL = "http://localhost:8080/"
$env:QA_OUT_DIR = "qa/reports/custom"
```

---

## 2. 当前状态与最近一轮修复

### 已完成（均已提交、推送、文档回填）

- **P0**：去旧 IP 改名、三角色新原创像素、Fusion Pixel 字体、Web 构建、静态守卫。
- **P1**：命名流 RNG（`generation/combat/loot/bot/presentation`）+ 显式种子；`Controls` 抽象（LIVE/SCRIPT/REPLAY）；固定 60Hz tick 累积器；`snapshot-v2/digest-v2`；`replay-v2` 录制/回放/变异检测/版本拒绝/trace 字段 diff/失败现场包；`sim.mjs/replay.mjs`；只读 QA Bridge（仅 WebQA 本地）。
- **P2**：6 帧角色/敌人序列帧（22 组 × 6 帧，精灵 204 张含 24 个道具图标 + 契约商人）；无头运行时测试套件（`game/qa_tests/qa_test_runner.gd`，**自研轻量 GDScript 断言**，未引 GdUnit/GUT）；500 种子属性（fast-check 替代 Python+Hypothesis；原因：本机 pip 构建失败）；Playwright E2E（`playwright-core`，失败四件套 `screenshot.png/console.log/meta.json/trace.zip`）；真实 D3D11 GPU/375×667 触屏视口 QA；WebAudio 输出端 RMS 自动化（非人耳）；Web/逻辑性能门禁；CI：`.github/workflows/ci.yml` + `scripts/ci/{quick,full,lib}.mjs`。
- **P3-S（最小玩法切片，已落地）**：
  - 24 件池道具（原 18 + 主动 `blink/purify/nova` + 被动 `sprout/orbit/souljar`；池内主动 5）；5 主池 `treasure/shop/boss/deal(devil|angel)/risk`；权重 = 池品质权重 × 道具权重；`Rng` 的 `loot` 流。
  - **`ruleset-p3-2` 池规则**：`GameState.roll_item(where="", exclude=[])` **抽到不消耗**；真正获得时 `ItemEffects.apply_item` → `GameState.mark_item_used(id)` 标记 `_used`（全局不放回）；商店/交易同批报价用 `exclude` 内部去重；子池（deal/risk）用完先回退“全部未用道具”通用池；**24 件全部获得后**才返回 `Items.FALLBACK`「余烬」（+3 金币 +1 炸弹，`poolExhausted += 1`，文案“全部池道具已获得：补偿 3 金币与 1 炸弹”）。
  - `BuildResolver`（`systems/build_resolver.gd`）：固定 ID 序重算派生属性，顺序无关/幂等；16 组协同（旧 8+新 8）；1 套装「黏黏家族」（`mudspray+bounce+sprout`，弹射 +1/伤害 +15%/击杀溅泥减速）；9 类 hook（`on_run_start/on_room_enter/on_shoot/on_hit_enemy/on_kill/on_hurt/on_pickup/on_price/on_room_clear`），每 tick 预算 24、深度 2，超限累加 `chainBudgetHits`。实际 handler 只在 on_kill/on_room_clear/on_room_enter/on_hurt。
  - 半心整数模型：`redContainers/redHp/soulHp`（半格单位，1 整心=2 半格；上限 24/12），伤害先魂心后红心，红心 0 判死；红心/魂心掉落满值不消耗留地；Boss 掉魂心；`glass` 额外 +1 半格；`pay_half_heart` / `pay_containers`（恶魔交易后至少保留 1 整心容器）。HUD 半心/蓝魂心自适应槽位。
  - 经济/房间：商店 3 格（2 道具 + 1 消耗品），价格公式 `max(1, round(base*(1-clamp(luck*0.04+coupon,0,0.35))))`，一次生成进快照、重进不重 roll；消耗品 红心果/魂心露/钥匙/炸弹；安全宝藏房（无怪、不锁门、基座+上锁箱）；挑战房（第 2 层起、2 波、波间 `betweenT` 锁门、清完发 `risk` 池奖励基座）；Boss 旁 `deal` 房（sealed，Boss 清场解封，2 个 `deal_devil` 报价、红心容器 1–2 颗、可买多件但必须留 1 整心）；隐藏房沿用相邻揭示（爆破隐藏门属 P3-C，未做）。
  - Boss：`data/bosses.gd` 为 3 个 Boss 各 3 招（原行为数据化 + 新 `mire`/`shards`/`pulse`），权重/冷却/预警数据表，`pick()` 只消费 `combat` 流，阶段 2 冷却 ×0.82；核心/破核/虚弱/重建保留。
  - 快照/摘要/回放：`ruleset-p3-2`、`snapshot-v2`、`digest-v2`、`replay-v2`；`qa/replay/example-replay-v2.json`（seed 42/朵朵/ScriptedBot/360 tick，当前 final `b628ddf28fde8560…`）。
  - 资产：`qa/tools/extend_item_icons.mjs`（补 6 个道具图标 + 16×20 契约商人 `dealKeeper` 基线；现 204 键）；`redraw_icons.mjs` 重画 72 键；`refine_sprites.mjs` 204 键（189 精修）；`.import` 入库。
- **用户试玩后的最近修复（都已在 main）**：
  1. 恶魔交易房新增 NPC「契约商人」(`dealKeeper`，`world_view._draw_deal_keeper`，位置由 `ShopSystem.populate_deal` 写入 `room["dealKeeper"]`；**故意不加入快照/摘要**，纯表现)。
  2. 描述浮窗 `world_view._draw_offer_tooltips()`：靠近商店/交易房未售道具（`SHOP_INTERACT_DIST+10`）或基座/脱落主动（56px）时显示 名称·类型 / 描述 / 价格或拾取提示 / E 交互；纯读取。
  3. 掉落物落点收拢：`DungeonGenerator.safe_point(room,x,y,margin=24)` 收进可到达内圈并避开实心格；所有游戏内掉落改走 `Combat.spawn_pickup` / `Combat.spawn_draw`（含连击里程碑、精英/Boss 宝箱、`GameState.drop_active`），修复贴墙金币/岩石里掉落捡不到。回归断言 `P3-DROP-01`。
  4. 池改为“获得才消耗 / 子池借用全局 / 全获得后余烬”（见上，`ruleset-p3-2`），修复试玩中 11 个道具就提前出现余烬的问题。
  5. E2E 过门随机失败修复：`qa_bridge.getState` 的 `room` 增加只读 `doors` 方向列表；`e2e_playwright.mjs` 的 `door_transition` 先按真实门方向走（修复仅东西门起始房的失败）。
- **最新实测（当前 `ruleset-p3-2`）**：
  - 守卫 **125/125**（`--perf` 126/126）；`qa:hero-art` PASS；`qa:sprites` PASS（204 张、22 组×6 帧、HUD 0 失败）。
  - 运行时 **84/84**：unit 59、scene 11、prop 5（500 种子 ×3 层 =1500 层，0 违反，branchFloors 589）、boss 6、perf 3。
  - `verify_p1` **18/18**：DET-01 final `335ed39e5822c324…`、DET-03 `85d56a87b34740c4…`（timeout@2500）、REPLAY-01 `313b7dcfe4c2334f…`、200/200 独立进程初始快照一致、Boss 贴墙、Web Bridge 13/13。
  - `ci:full` **19/19 PASS**（全量轮在 rebase 前的 `dcc1299`，代码等价；见下方“哈希口径”）；`ci:quick` 在 rebase 后最终 HEAD 前置提交 `fa5fadf` 上 **19/19 PASS**（含 `godot-import` 步），两套干净 Web 构建 `gitDirty=false`。
  - Web 性能干净 quick 轮 idle 60.0 / play 59.0 / testmode 59.3 fps（门禁 50）；GPU D3D11 RTX 4060 游玩 60.4fps；音频两路径 RMS 非零 0 静音；E2E 4×3=12/12 + 失败探针。
  - 小样本：`test:p3-balance` 12 局 GreedyBot，0 错误（timeout 11 / death 1，仅健壮性，不代表人类难度）；50 种子 ×900 tick 运行快扫 50 行 0 错误（timeout 49 / death 1）。
  - 更细数字/日志见 `docs/qa/quality-report.md` §9。

### 哈希口径（重要，避免困惑）

- 远端在 `68dfdc3` 之后被用户通过 PR 合入了 3 个 CI 修复（`godot-import` 步、`web_smoke` waitUntil、守卫检查；PR #1/#2），本地已 `rebase` 到 `origin/main`（`430acb7`）。
- 质量报告 §9.3 记录的 `ci:full` 19/19 跑在 rebase 前的 `dcc1299`（当前历史中已不存在该哈希）；其游戏/数据代码与 rebase 后一致，差异只有上述 3 个 CI/测试文件。rebase 后的代码提交是 `4d7a09c`、`8f76407`、`bc20157` 等；最终提交 `fa5fadf` 上重新跑过 `ci:quick` 19/19，当前 `main` HEAD `9a40025` 仅文档。
- 如果后续再合并/rebuild，记得更新 `build-info.json` 对应提交哈希与质量报告里的构建指纹，**不要改写已推送的共享历史**。

---

## 3. 代码地图（优先阅读顺序）

| 位置 | 作用 |
|---|---|
| `game/autoload/config.gd` | 全部常量/版本/上限（`RULESET_VERSION`、`MAX_RED_HALF=24`、`SOUL_CAP_HALF=12`、`SHOP_*`、`DEAL_OFFER_COUNT=2`、`CHALLENGE_WAVES=2`、`MAX_FLOOR=3` 仍为 3 层） |
| `game/autoload/game_state.gd` | 整局状态/清理、`roll_item(where, exclude)`、`mark_item_used`、`make_player`（半心）、`drop_active`（safe_point）、`unleash_rage`、相机 |
| `game/autoload/rng.gd` | 命名流 RNG（`generation/combat/loot/bot/presentation`），`frnd/frnd("...")` 等；确定性根基 |
| `game/autoload/controls.gd` | 唯一允许直接读 `Input` 的文件；LIVE/SCRIPT/REPLAY；事件缓冲 |
| `game/autoload/qa_bridge.gd` | 仅 WebQA 本地启用的只读 Bridge；`getState` 新增 `room.doors` 与半心字段；`buildInfo` |
| `game/data/items.gd` | 24 件池道具、`POTION`、`FALLBACK`、冷却 |
| `game/data/item_pools.gd` | 5 池、别名、成员、`tierWeights`、`weighted_index`、`weight_of` |
| `game/data/sets.gd` / `synergies.gd` | 套装/16 协同定义（只读 owned 判定） |
| `game/data/consumables.gd` | 商店消耗品格与基础价 |
| `game/data/bosses.gd` | `BossPatterns` 招式数据与 `pick/cooldown` |
| `game/data/room_rules.gd` | 挑战房 2 波配置、`init_challenge/tick_between/advance_wave_or_finish/grant_challenge_reward` |
| `game/systems/build_resolver.gd` | 派生/协同/套装/hook 调度（核心数值唯一来源） |
| `game/systems/item_effects.gd` | 获得/装备/主动使用/冷却/满配测试模式；`apply_item` 调 `mark_item_used` 与 `BuildResolver.resolve` |
| `game/systems/economy.gd` | 半心扣血/回血/容器/魂心、`pay_half_heart`、`pay_containers`、`shop_price`、`apply_consumable` |
| `game/systems/shop_system.gd` | `populate_shop`（3 格/价格/`reserved` 去重）、`populate_deal`（`dealKeeper` + 2 报价） |
| `game/systems/combat.gd` | 伤害、击杀、掉落（`spawn_pickup`/`spawn_draw` safe_point）、炸弹、清房/挑战波次、Boss 出口解封 deal |
| `game/systems/dungeon_generator.gd` | `safe_point`、`gen_floor`、房间类型分配、装饰、词缀、Boss 旁 deal 房；15×9 等变体 |
| `game/systems/depth.gd` | 连击/评级/里程碑（调 `Combat.spawn_*`）/连锁爆炸 |
| `game/systems/digest.gd` / `replay.gd` | `snapshot-v2`/`digest-v2`；`replay-v2` 校验（版本不匹配 code 3） |
| `game/scenes/main.gd` | 固定 tick、房间进入/填充、门/过门、`RoomRules.tick_between`、`_populate_room`（item/treasure/shop/deal/challenge/secret/boss/combat/elite） |
| `game/scenes/world_view.gd` | 绘制；`_draw_deal_keeper`、`_draw_offer_tooltips`、`_draw_shop_items`、`_draw_shopkeeper` 等 |
| `game/scenes/ui/hud.gd` | HUD：半心/魂心槽位、8×3 道具栏、小地图、toast、横幅 |
| `game/scenes/entities/*.gd` | `player.gd`（移动/轨道星屑）、`projectiles.gd`（弹道/`novaHasteT`）、`enemy.gd`（AI/Boss 新招/预警）、`pickups.gd`（拾取/商店/交易/宝箱/炸弹） |
| `game/cli/cli_runner.gd` / `run_session.gd` / `bots.gd` | 无头 CLI（sim/replay/smoke/audit/boss-wall）、检查点/trace/事件、Bot（`ScriptedBot/GreedyBot`；`ExplorerBot` 未实现） |
| `game/qa_tests/qa_test_runner.gd` | 运行时断言：`unit/scene/prop/boss/perf`，当前 84 条（新增断言优先加在这里） |
| `qa/tools/config-guards.mjs` | 静态守卫 125 项（125/126 计数、资产 204、数据 24、协同 16、池 5、套装 1、版本/契约、NPC/浮窗/掉落收拢接线、文档存在等） |
| `qa/tools/icon_art.mjs` | 像素绘制函数（`ITEM`/`HERO`/`ROOM.dealKeeper`/`ROOM.shopKeeper` 等）、`REDRAW_KEYS` |
| `qa/tools/extend_actor_frames.mjs` / `extend_item_icons.mjs` / `redraw_icons.mjs` / `refine_sprites.mjs` | 资产生成/重画/精修流水线 |
| `qa/tools/web_*.mjs`、`audio_qa.mjs`、`web_gpu_mobile_qa.mjs`、`web_perf.mjs`、`web_bridge_check.mjs` | 浏览器/GPU/音频/性能/Bridge QA |
| `scripts/cli/*` | `sim/replay/trace_diff/verify_p1/p2_runtime_tests/property_tests/e2e_playwright/smoke_run/godot_import/p3_balance_sample` 等 Node 包装 |
| `scripts/ci/{lib,quick,full}.mjs` | CI 编排；**quick 19 步**（含 `godot-import`）、**full 19 步** |
| `.github/workflows/ci.yml` | PR quick / Nightly full（远端已由用户合并过 PR #1/#2 的修复；新改动请以本机 `ci:quick/full` 先验证） |

### 测试/报告口径

- `docs/qa/quality-report.md`：§9 是当前权威；历史段落保留旧版本数据。
- `docs/qa/test-plan.md` / `test-cases.md` / `bug-report.md` / `balance-report.md`：已回填 P3-S 与 `ruleset-p3-2`。
- `qa/reports/` 被忽略：`p1/verify-summary.json`、`p2/{ci-full,ci-quick,runtime-summary,property,e2e,logic-perf}.json`、`web_perf/perf.json`、`web_gpu_mobile/gpu_mobile.json`、`audio_qa/audio.json`、`p3/balance-sample-summary.json` 等，都可重跑得到。
- 手工探针截图在 `qa/reports/npc_qa/`（交易房 NPC/商店/基座浮窗），已忽略不入库。

---

## 4. 必须遵守的工程约束 / 踩坑清单

1. **旧 IP 卫生（硬性）**
   - 守卫会扫描公开文本/文件名里的旧 IP 关键词（中文和英文都有），README 仅允许唯一一句 `inspired by …` 致敬句；其它任何文件（含 `HANDOFF.md`、提交信息、文档）都不要写旧 IP 名/关键词。
   - 规划文档在忽略目录 `qa/reports/朵朵的结合-测开向扩容改造计划.md`，含旧 IP 词，**保持在忽略目录**，不要移回根目录/不要 `git add -f`；提交时显式列文件，不要盲目 `git add -A` 把报告或临时文件带进去。

2. **确定性契约**
   - 玩法随机只能通过 `Rng` 的显式命名流（`generation/combat/loot/bot`），表现随机只能 `presentation`；业务 `.gd` 禁止直接 `randomize()/randf()/RandomNumberGenerator`。
   - `presentation` 随机/纯表现字段（`shake`、`fx`、粒子、飘字、`dealKeeper`、tooltip 等）不得写入 `GameState` 玩法字段、`Digest.state_snapshot()` 或改变摘要。
   - 固定 60Hz tick；LIVE/SCRIPT/REPLAY 共用 `main.step()`；回放只能按录制输入驱动。
   - **任何规则/数值/池行为改动**：升 `RULESET_VERSION`（当前 `ruleset-p3-2`；内容表改动考虑 `CONTENT_VERSION`），重录 `qa/replay/example-replay-v2.json`，并更新 `qa/tools/config-guards.mjs`、`qa/tools/web_bridge_check.mjs`、`game/qa_tests/qa_test_runner.gd` CFG-01、README/docs。
   - 重录示例回放：
     ```powershell
     $env:GODOT_BIN = "...\Godot_v4.7.2-stable_win64_console.exe"
     New-Item -ItemType Directory -Force qa/reports/p2/_ex | Out-Null
     node scripts/cli/sim.mjs --seed=42 --character=duoduo --bot=scripted --max-ticks=360 --record-dir=qa/reports/p2/_ex --out=qa/reports/p2/_ex/out.jsonl --quiet
     Copy-Item qa/reports/p2/_ex/run0000-seed42-duoduo-scripted.json qa/replay/example-replay-v2.json -Force
     node scripts/cli/replay.mjs qa/replay/example-replay-v2.json --out=qa/reports/p2/_ex/check.json
     ```
   - **快照/字段结构变化**：`Digest.ROOM_KEYS/ROOM_LISTS` 要同步；若改变字段/格式，升 `snapshot-v2/digest-v2` / replay 版本并同步 schema 示例、守卫、文档；新增纯表现字段不要塞进 ROOM_KEYS（`dealKeeper` 就是故意不进的先例）。

3. **资产与导入**
   - 新增/重生成任何 PNG 后必须 `node scripts/cli/godot_import.mjs`（或 `npm run assets:import`）生成/更新 `.import` 并入库，否则运行时 `No loader found for resource: res://assets/...`。
   - 精灵索引现 204 键，由守卫/文档硬编码；新增道具要同步 `icon_art.mjs` 的 `ITEM` 绘制 + `extend_item_icons.mjs`（基线）→ `redraw_icons` → `refine_sprites` → import，并更新守卫计数（`baseKeys.length===204`、redraw≥72、新键清单）与 README/asset-sources/ai-usage/quality-report/test-cases/test-plan 的 204/72/189 等数字。
   - `art_qa.mjs` 动态测量；`hero_art_qa.mjs` 检查角色 6 帧互异/24×26。

4. **新增掉落/道具/房间的接线规范**
   - 游戏内生成金币/钥匙/炸弹/红心/魂心/宝箱/脱落主动 → 用 `Combat.spawn_pickup` / `Combat.spawn_draw`（内部 `DungeonGenerator.safe_point` 收拢），不要直接 `GameState.pickups.append`（会绕过落点收拢）；`GameState.drop_active` 已用 safe_point。
   - 新道具：在 `Items.DEFS` 声明 `id/kind/cn/desc/tier/weight/pools`（可选 `deal/set/cooldown`）；池成员资格、权重、图鉴/叠加逻辑在 `BuildResolver.resolve` 内按固定键序处理，避免拾取瞬间直接改属性（顺序依赖）。获得有状态收益（容器/主动）放 `ItemEffects.apply_item`，派生数值放 `BuildResolver`；`apply_item` 已自动 `mark_item_used`。
   - `roll_item(where, exclude)` 抽到不消耗；同一批商店/交易报价要传 `exclude` 去重；新批次调用记得只在语义是“获得”时 `ItemEffects.apply_item`/`mark_item_used`。
   - 新增商店/交易/挑战奖励池成员：更新 `ItemPools` 相关及单测 `P3-POOL-*`、`P3-SET-*`；当前 `items` 24 件、套装 1 套 3 件、协同 16 组，扩展时同步守卫/文档。
   - 新房间/状态字段：考虑 `Digest.ROOM_KEYS/ROOM_LISTS`、`_audit_room_positions`、`_audit_floor`、`qa_test_runner`、生成器 `decorate_room`（`deal`/`treasure` 不预放物品，首次进房在 `_populate_room` 生成）、Bot（`GreedyBot` 的 `_choose_exit_dir` 跳过 `sealed` 房）。

5. **测试/守卫相关**
   - 守卫是静态检查，**不能**代替运行时测试；新增 UI/逻辑契约时优先补 `qa_test_runner.gd` 的真实断言或 E2E，再在 `config-guards.mjs` 加静态接线检查。
   - 守卫/文档里的计数是强耦合的：当前 guards 125（`--perf` 126）、unit 59、runtime-all 84、精灵 204、重画 72、精修 189、quick/full 各 19 步、README 字数引用（100 多个数字）等。改数后全局搜一遍文档；`docs/qa/quality-report.md` 的 §9.2/§9.3、README、test-plan、test-cases、determinism 都要同步。
   - 属性数据集：`test:prop` 会先生成 `qa/reports/p2/property-seeds.jsonl`，再跑 `test:property`；单独 `test:property` 前需先生成数据。
   - `smoke` 是断言冒烟（exit 0/1），不是单测。
   - E2E 过门依赖只读 Bridge `room.doors`；如果改房间统计/门数据，保持该只读字段。Bridge 只读安全约束（不能加写方法/传送/改血接口），`web_bridge_check` 会检查版本字段和无写接口。
   - 真实 GPU 标题页 headless idleFps 偶发 21–25（观察项，不作门禁）；游玩帧率门禁 ≥50fps。标题页低帧率不要当已定位 bug。
   - 实体手机、人耳听感、真人盲测/新系统试玩、GitHub 远端 Nightly 全量未由本机验证；报告中不得写成已通过。`docs/qa/balance-report.md` 仅是 GreedyBot 小样本代理数据，不代表人类难度/通关率。
   - 已知无害警告：无头退出偶发 `WARNING: N ObjectDB instances were leaked at exit`（BUG-0011，观察项）；BUG-0010 心形基线半透明像素待确认；BUG-0014 标题 GPU headless rAF 观察项。BUG-0001–0009（除观察项）已关闭；BUG-0004/0005 在 P3-S 关闭。

6. **Git 与提交流程**
   - 提交信息用中文，拆分逻辑（feat/fix/test/docs）。
   - 远端 main 会被用户/其它 PR 推进；push 前先 `git fetch origin`，如被拒用 `git rebase origin/main`（不要强推共享历史）。rebase 改变了 commit 哈希后，记得文档/构建记录里的哈希口径要说明或重建最终构建。
   - 用户通常在本机 `http://localhost:8080/` 直接试玩；修完可玩/可见问题后：
     1. `npm run build:web`（更新服务目录）
     2. 提醒用户 `Ctrl+F5` 刷新（当前用户会话/构建通常是更新后的 `game/build/web`）
     3. 需要验证 Bridge 时同步 `npm run build:web:qa`。

---

## 5. 下一步：P3-A～D 建议路线

规划细节见 `qa/reports/朵朵的结合-测开向扩容改造计划.md`（P3 章节；忽略目录，不提交），已实现 P3-S 后，按 A → B → C → D 推进，每片保持“冻结数据→实现→单测/场景/属性→回放/快照/文档→提交”闭环：

- **P3-A 章节路线与房间生态**
  - `data/floors.gd`：6 层 = 3 章 × 2 层（1-1～3-2）；`MAX_FLOOR` 从表派生；现有 3 Boss/主题与新遭遇映射；章节切换横幅。
  - 生成器 v2：房间约束表（start/boss/treasure/shop/secret 各 1；1-2 起 challenge、curse/sacrifice 概率/上限；Boss 最远；宝藏/商店优先死路；挑战不在主路径；隐藏房邻接 ≥2 普通房 + 可爆破隐藏门候选）；当前已有安全宝藏/挑战/deal/隐藏（相邻揭示）与 BUG-0005 分支修复，可在其上扩展。注意 `MAX_FLOOR`、`Enemies.pool(floor)`、`Floors` 映射、`DungeonGenerator`、`_audit_floor`、属性测试全套更新。
  - 隐藏门爆破、诅咒/牺牲房完整支付在 P3-C 做；A 只建骨架/候选表/揭示与测试。
- **P3-B 构筑扩容**
  - 36 件/5 池/24 协同/3 套装（当前 24/16/1）；新增 18 件（6 主动+12 被动）走 `Items.DEFS` + `BuildResolver` 通用积木（发射数/弹道/命中/击杀/受伤/场地/环绕/召唤）；3 套 9 件；旧 18 对照表与 ADR 0005/item-catalog.md；Boss 2 形态 6 场遭遇（`bosses.gd`/`enemy.gd`）。
  - 注意：当前 `MAX_FLOOR=3` 与 3 Boss 守卫/测试仍是 P3-S 口径，扩到 6 层会动大量测试/文档，按片提交。
- **P3-C 生命/经济/交易完整化**
  - 天使房与概率状态机（当前固定 devil；`deal` 子池已有 angel 成员）；容器/魂心边界完善；炸弹破岩与隐藏门事务；诅咒/牺牲房支付（`pay_half_heart` 已有）与档位奖励；商店 3–4 格可按层扩展；新增 `docs/adr/0006-*` 等。
- **P3-D 重玩/局外/批量**
  - `Modifiers` 统一修正器；4–6 契约、6 挑战；3 结局判定；种子码/每日种子；历史/档案/图鉴/原子写；`ExplorerBot`；`qa/sim` 批量矩阵报告（替换/扩展现有 `p3_balance_sample.mjs` 与 `docs/qa/balance-report.md`）；回放头固化 `contracts/challenge/modifiers/unlockSetHash`（目前非空在 CLI 中报错退出 2，要一起放开并更新 schema/守卫/测试）。
  - `--bot=random|explorer`、`--contracts`/`--challenge` 非空、`--unlock-profile` 目前明确退出 2 / 只支持 none|fixture。

建议开始 P3-A 前先做一次基线复跑：`npm run test:guards` + `npm run test:runtime` + `npm run ci:quick`，确认仍为 `125/125`、`84/84`、`19/19`。

---

## 6. 快速排障

| 现象 | 处理 |
|---|---|
| `No loader found for resource: res://...png` | 新 PNG 未导入：设 `GODOT_BIN` 后 `node scripts/cli/godot_import.mjs`；确认 `.import` 已提交 |
| 浏览器/Playwright `CHROME_PATH` 缺失退出 1 | 设置 `CHROME_PATH` 为 Chrome 可执行文件 |
| `node scripts/cli/*` 找不到 Godot / 输出文件异常 | 用 console 版 Godot 设置 `GODOT_BIN`；不要用桌面 GUI 副本 |
| 守卫失败在 README 致敬句/旧 IP | 仅在 README 保留唯一 `inspired by …` 句子，其它文件删掉旧 IP 中英文词；规划文档保持在忽略目录 `qa/reports/` 不要移回根目录 |
| 守卫失败在精灵数量/重画/精修数字 | 重跑资产流水线后同步 `config-guards.mjs` 计数与 README/docs 的 204/72/189 等 |
| 回放报版本不匹配（退出码 3） | 规则/内容/Godot 版本变了：用当前构建重录 `example-replay-v2.json` 并同步守卫/文档 |
| `verify_p1` 某项因未设 CHROME_PATH 失败（P1-WEB-01） | 设置 `CHROME_PATH` 后重跑；或先跑 `npm run qa:bridge` 单独验证 |
| E2E 过门失败 | 确认 QA 构建是当前版本且 Bridge 暴露 `room.doors`；检查是否手动改了 `qa_bridge.gd`/`e2e_playwright.mjs` |
| 8080 被占用 | `Get-NetTCPConnection -LocalPort 8080 -State Listen` 查看 PID；本地服务可能已在跑（当前 PID 28400） |
| 需要重启服务 | `Stop-Process -Id <pid>` 后 `node game/web/serve.mjs 8080`（工作目录 `binding-of-Duoduo`） |

---

## 7. 接手时的工作区清单（`git status` 应有）

- 已跟踪基线干净（`main == origin/main == 9a40025`）。
- 工作区干净；规划文档在忽略目录 `qa/reports/朵朵的结合-测开向扩容改造计划.md`（保留不提交，不要移回根目录或 `git add -f`）。
- `game/build/`、`qa/reports/`、`node_modules/` 均被忽略。
- 本地 8080 服务（PID 28400）可能仍在运行；若环境重开则需要重新启动。
