# 接手文档（HANDOFF）

> 更新时间：2026-12-22 ｜ 当前分支：`main`（Boss 阵容扩展完成后以 `git log -1` 为准）
> 当前版本：`GAME_VERSION=0.4.1`、`RULESET_VERSION=ruleset-p3-4`、`CONTENT_VERSION=content-p3-3`
> 确定性格式：`snapshot-v3` / `digest-v3` / `replay-v3`
> 阶段：**P0 + P1 + P2 + P3-S + P3-A + Boss 阵容扩展（3 个新 Boss）已完成并本机实测**；**P3-B～D 尚未开始**；P5 发布包装未做。

---

## 0. 接手先看什么

1. `README.md`（当前状态、操作、命令、目录结构）。
2. `docs/adr/0004-map-generation-rules.md`（P3-A 设计/约束）与 `docs/adr/0005-p3-a-extra-bosses.md`（3 个新 Boss 的映射/招式/资产/测试）。
3. `docs/qa/quality-report.md` 的 **§11**（当前 `ruleset-p3-4` 的 Boss 扩展实测；§10 是 P3-A 历史，§9 是 P3-S 历史，§3–§8 是 P1/P2 历史）。
4. `docs/determinism.md` 的 **§14**（当前 Boss 扩展确定性规格与实测；§13 为 P3-A 历史，§12 为 P3-S 历史，§9 为 P1 历史）。
5. `docs/qa/test-plan.md` / `test-cases.md` / `bug-report.md`（已回填 P3-A 与 Boss 扩展）。
6. 规划参考在忽略目录 `qa/reports/朵朵的结合-测开向扩容改造计划.md`（**含旧 IP 关键词，绝不要移回根目录或 `git add -f` 提交**；`npm run test:guards` 会扫描公开文本）。只读即可。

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
- 当前 Boss 扩展（`ruleset-p3-4`）实测基线：
  - `npm run test:guards`：**132/132**（静态检查，非单元测试；`--perf` 追加第 133 项当前环境 web-perf 未通过，见质量报告 §10.3）。
  - `npm run test:runtime`：**90/90**（unit 64、scene 11、prop 5、boss **7**、perf 3），0 引擎错误。
  - `npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true、`branchFloors=1420`；fast-check 500 runs PASS。
  - `npm run test:smoke`：PASS；50 种子 × 900 tick GreedyBot 快扫 0 error（50 局 timeout@900、floor 1，仅健壮性）。
  - `node scripts/cli/replay.mjs qa/replay/example-replay-v3.json`：PASS（seed 42/朵朵/ScriptedBot/360 tick，initial `c07ad2ba8489f34e…`，final `cc6fa2fc0ec612b6…`）。
  - `npm run qa:sprites`：**222 张 / 25 组 × 6 帧 PASS**；`npm run qa:hero-art`：PASS（36/36）。
  - `npm run build:web` / `build:web:qa`：通过（干净提交 `8598ec4`、`gitDirty=false`；生产 44,246,226 B、`bundleSha256=12bd062a…`；QA 44,246,230 B、`bundleSha256=8b3f9809…`）；`npm run qa:bridge`：**13/13**（版本字段 `0.4.1/ruleset-p3-4/content-p3-3/digest-v3`，见质量报告 §11）。
  - `npm run test:p3-balance`：12 局 GreedyBot，0 error（timeout 9 / death 3，均停在 floor1；仅健壮性，不代表人类难度）。

---

## 2. P3-A 已完成内容（当前权威）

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

### P3-A+ Boss 阵容扩展（当前）

- **新 Boss**：`boss4 腐沼巨蟾`（1-2）、`boss5 霜羽雪鸮`（2-2）、`boss6 熔心炎兽`（3-2）；`Enemies.DEFS/BOSS_IDS/BOSS_NAMES` 扩到 6 个 Boss，`is_boss` 覆盖全部；血量 `boss4=50+floor*10`、`boss5=60+floor*14`、`boss6=90+floor*18`；boss5 `fly=true`。
- **招式**（`game/data/bosses.gd`）：每只 3 招、共 18 处 `cdMin`；`NEW_MOVES` 新增 `boss4: spawn`、`boss5: dive`、`boss6: charge`。boss4=舌击/沼泡/孵卵；boss5=冰羽扇/霜风环/俯冲；boss6=熔火冲锋/爆炎新星/熔火召来。新 Boss 均半血阶段 2（冷却/弹数/追加弹幕），保留核心/破核/重建。
- **AI**（`game/scenes/entities/enemy.gd`）：新增 `_update_boss4/5/6`、`_spawn_boss_minions`；`_update_boss` 对 `name != "boss"` 触发 phase2；`_update_boss_telegraph` 为新状态映射 line/circle/summon；`world_view._enemy_frame` 新攻击状态映射帧 4。
- **资产**：新增 `qa/tools/extend_bosses.mjs`（3 只 32×32 原创 Boss 的基线帧 0/1）→ `assets:extend`（25 组 6 帧）→ `assets:refine`（222 HD）→ `assets:import`；`assets:rebuild` 顺序已包含 `assets:bosses`；`qa:sprites` 222 张/25 组 PASS。
- **测试**：`P3-BOSS-01` 扩为 6 Boss × 3 招式；`P3A-FLOORS-01` 断言 6 层 Boss ID 唯一且包含 boss4/5/6；`_suite_boss` 新增 `BOSS-07`：2/4 层实际击败 boss4/boss5 并观测 phase2/telegraph；6 层 BOSS-01..06 击败 boss6 通关。
- **版本/回放**：`0.4.1` / `ruleset-p3-4` / `content-p3-3`；`snapshot-v3`/`digest-v3`/`replay-v3` 结构不变；示例回放重录（initial `c07ad2ba…`，final `cc6fa2fc…`）；`p3_balance_sample` 已按 `ruleset-p3-4` 重跑。
- **文档**：ADR 0005、README、quality-report §11、determinism §14、test-plan/test-cases、asset-sources、ai-usage 同步更新。

---

## 3. 代码地图（P3-A 更新）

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

## 4. 常用复跑命令（P3-A）

```powershell
$env:GODOT_BIN = "C:\Users\22529\Desktop\Game\game-godot\_setup\editor\Godot_v4.7.2-stable_win64_console.exe"
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"

npm run test:guards
npm run test:runtime
npm run test:prop
node scripts/cli/sim.mjs --seeds=1-500 --audit=generation --out=qa/reports/p3a-audit-500.jsonl
node scripts/cli/replay.mjs qa/replay/example-replay-v3.json --out=qa/reports/replays/result-v3.json
npm run test:smoke
npm run test:p3-balance
npm run build:web
npm run build:web:qa
npm run qa:bridge
```

重录示例回放（仅当规则/内容/格式再次变化）：

```powershell
New-Item -ItemType Directory -Force qa/reports/p2/_ex | Out-Null
node scripts/cli/sim.mjs --seed=42 --character=duoduo --bot=scripted --max-ticks=360 --record-dir=qa/reports/p2/_ex --out=qa/reports/p2/_ex/out.jsonl --quiet
Copy-Item qa/reports/p2/_ex/run0000-seed42-duoduo-scripted.json qa/replay/example-replay-v3.json -Force
node scripts/cli/replay.mjs qa/replay/example-replay-v3.json --out=qa/reports/p2/_ex/check.json
```

---

## 5. 必须遵守的工程约束 / 踩坑

1. **旧 IP 卫生**：守卫扫描公开文本/文件名；规划文档在忽略目录，绝不移回根目录或 `git add -f`。提交时显式列文件，避免带入 `qa/reports/`。
2. **确定性**：玩法随机只走 `Rng` 命名流（`generation/combat/loot/bot`）；表现随机只走 `presentation`。表现字段（toast、相机、粒子、章节横幅动画）不进快照。P3-A 生成全部只消费 `generation`。
3. **版本联动**：任何规则/内容/字段改动必须升 `RULESET_VERSION`/`CONTENT_VERSION`/快照摘要回放版本，重录示例回放，更新 `config-guards.mjs`、`web_bridge_check.mjs`、`qa_test_runner.gd` 与文档。当前为 `ruleset-p3-4` / `content-p3-3` / v3（本次 Boss 扩展只改规则/内容，未改快照结构）。
4. **新 `class_name` 文件**：先 `npm run assets:import` 刷新全局类缓存，否则 Godot 解析不到新类名。
5. **生成器不变量**（P3-A 起）：
   - 所有房间必须统一 finalize（含隐藏/交易/分支），`finalized=true`；新增房型要补 `_audit_floor` 约束。
   - 隐藏房锚点必须保持 `combat` 且被保护，不能分配给 item/treasure/shop/challenge/elite/curse/sacrifice；`secretCandidate` 两侧门格/方向/锚点要同步。
   - Boss 最远比较必须排除 `deal` 旁挂房；`challenge` 必须在 mainPath 之外；`treasure/shop` 必须是死路；概率房未命中回落 combat、命中≤1/层。
   - 增加新房间/状态字段时同步 `Digest.ROOM_KEYS`/world 字段、`_audit_floor`、`property_tests.mjs`、`qa_test_runner.gd` 与文档。
6. **测试口径**：守卫是静态检查，不能代替运行时。当前权威：guards 132/132（`--perf` 第 133 项 web-perf 未稳定通过）、runtime **90/90**（boss 7/7）、prop 3000 层 0 违反、Bridge 13/13、E2E 单次 4/4+探针。`ci:quick` 两次均前 16 步 PASS、随后 web-perf FAIL（testmode 28.2 / 27.8<50；单独 `qa:perf` 曾 PASS 60.0/59.7/60.0，连续浏览器回归后波动；旧提交负载时 testmode 25.3 也失败；见质量报告 §10.3）。**Boss 扩展后尚未重跑** `ci:quick`、E2E、GPU/音频、Web 构建/Bridge 与 `verify_p1` 200 局；P1 `verify_p1` 200 局重验收、`ci:full`、E2E 3 连、GPU/音频在 P3-A 轮也未复跑，不要写成已通过。
7. **已知观察项**：无头退出偶发 `WARNING: N ObjectDB instances were leaked at exit`（BUG-0011，不判失败）；标题页 headless D3D11 rAF 低帧率 BUG-0014 未定位（非门禁）；BUG-0010 心形基线半透明像素待确认。

---

## 6. 下一步：P3-B 建议起点

P3-A 与 3 个新 Boss 已完成，可继续 P3-B「构筑与角色」：

- 冻结 36 件池道具目录（24 现有 + 12 新增 = 18 件新增：6 主动 + 12 被动）、5 池成员/权重、24 协同、3 套装（「黏黏家族」+ 2 新套）；当前仍是 24/16/1，不要提前写文档成 36/24/3。
- 角色初始物、Boss 池奖励、旧道具对照与 `docs/item-catalog.md` / ADR 0006。
- P3-C 再做：天使房/概率状态机、炸弹破岩/隐藏门爆破事务（使用 P3-A `secretCandidate`）、诅咒/牺牲完整支付与 4 档奖励、商店 4 格。
- P3-D 再做：3 结局、6 挑战、契约/修正器、每日/种子码/历史、档案/解锁、`ExplorerBot`、批量矩阵报告。

> 时间盒：先保持“数据→实现→单测/场景/属性→回放/快照/文档→提交”闭环；未实测项不得写成已通过。
