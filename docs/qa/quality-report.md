# 质量报告（P1 确定性核心 + P2 测试金字塔/CI + P3-S + P3-A + Boss 阵容扩展 + P3-B/C/D + P3-L + P4 四阶段改进 + P5 视觉升级 M1–M5 + 探索式小地图 P5-M6）

> 报告日期：2026-12-25 ｜ 阶段：P1/P2 + P3-S + P3-A + Boss 阵容扩展 + P3-B/C/D + P3-L + P4 四阶段改进 + **P5 视觉升级 M1–M5** ｜ 当前版本 `0.7.0` / `ruleset-p4-1` / `content-p4-1` / `snapshot-v6` / `digest-v6` / `replay-v6`（P5 仅表现层/资产，规则与格式未变）。**当前权威实测见 §18（P5-M6 探索式小地图）与 §17（P5 视觉 M1–M5）、§16（P4）；§14 为 P3-L 历史；§13 为 P3 完整版历史（`ruleset-p3-5`），§12 为 GitHub Actions 远端 CI 修复记录，§11 为 Boss 阵容扩展历史（`ruleset-p3-4`），§10 为 P3-A 历史（`ruleset-p3-3`），§9 为 P3-S 历史（`ruleset-p3-2`），§3–§8 为 P1/P2 历史。** P3-L 新增隐藏角色糖糖、宝库房、雷暴套装、凶暴房间词缀，并补齐 E2E-09～13、独立协同/被动断言与诅咒房进入支付场景；本轮 guards 135/135、runtime 110/110、sprites 246 张/27 组、hero-art 48/48、只读 Bridge 13/13。深层模式、AI 失败分诊、真人试玩/平衡与批量仿真重跑本轮未做，明确列为未验证。

## 1. 被测对象与环境

| 项 | 值 |
|---|---|
| 仓库 | `binding-of-Duoduo`（P1/P2/P3-S/P3-A/Boss 扩展/P3-B/C/D 累计提交见 git 历史；`ruleset-p3-5` 当前；P3 完整版干净构建记录见 §13；远端 CI 修复记录见 §12） |
| 工程 | Godot 4.7.2 工程 `game/`，游戏版本 `0.5.0`，规则版本 `ruleset-p3-5`，内容版本 `content-p3-4`（§3–§8 历史轮次为 `0.2.0`/`ruleset-p1-2`/`content-p1-1`，§9 为 `0.3.0`/`ruleset-p3-2`/`content-p3-1`，§10 为 `0.4.0`/`ruleset-p3-3`/`content-p3-2`，§11 为 `0.4.1`/`ruleset-p3-4`/`content-p3-3`） |
| Web 预设 | `Web` → `game/build/web/index.html`（`custom_features=""`，无 QA Bridge）；`WebQA` → `game/build/web-qa/index.html`（`custom_features="qa"`） |
| 操作系统 | Windows（win32，32 逻辑核） |
| Node.js / npm | v24.13.0 / 11.6.2（`engines: >=24 <25`） |
| Godot | `4.7.2.stable.official.ed1daf0bf` |
| 导出模板 | `4.7.2.stable`，`web_nothreads_release.zip` |
| 浏览器 | Chrome `156.0.8078.80`：P0/P1 回归用 puppeteer-core `25.6.0`（headless SwiftShader）；P2 E2E/GPU/音频/性能用 playwright-core `1.66.1`（SwiftShader 或 D3D11 NVIDIA GeForce RTX 4060 Laptop GPU） |
| 视口 | 桌面 960×540；`web_visual_qa` 与 GPU QA 另有 375×667 触屏视口（模拟，非实体手机） |

> 说明：`verify_p1 --web` 本轮 **18/18** 通过（`buildId=cf4dc83-dirty`，复核于 2026-12-22），覆盖新增 `P1-REG-01` Boss 贴墙回归。P1 验收期间发现并修复 BUG-0012（Boss 击退进墙后卡死、无法命中），规则版本升至 `ruleset-p1-2`，示例回放已重录；本表两套 Web 构建均为修复后产物。随后完成四轮纯表现打磨：手感包 P0（音频分层重做 + 射击/命中/死亡/墙面反馈 + Boss 血条残影与 HUD 脉冲）、房间节奏/Boss 演出/标题重做（进房生成环、清房横幅、Boss 入场/阶段/击破、拾取飞入 HUD、标题场景背景与壁灯）、美术样板（HUD 石质/铜边外框与资源底板、按楼层主题烘焙的地面裂纹/苔藓/水洼、墙脚软阴影、顶墙壁灯与火焰光池、Boss 房地面法阵）、以及界面与角色体验收尾（暂停/死亡/通关/楼层面板统一外框、紧凑道具栏、小地图底板、怒气满提示与光晕、角色主色准星/弹道/枪口光、受击/倒地动画、主动道具就绪脉冲）。用户试玩反馈 Web 端无声后定位并修复 BUG-0013：原增益过低，且 Godot 4.7.2 单线程 Web 导出在存在额外总线/总线效果时 AudioWorklet 输出恒为 0；现改为单 Master 总线、整体重新增益并让 BGM 音符交叠（见 §5.6）。全部不改规则，`RULESET_VERSION` 仍为 `ruleset-p1-2`，核心摘要 `6437133abd88f976` / `20e77f5672777ca6` 与改动前一致，详见 §5.4/§5.6/§5.7/§5.8。本机 Godot 编辑器版无头进程启动/退出单次约 4–9 秒（空工程 0.15 秒，原因未定位），因此 P1 验收的 200 局同进程仿真与 200 次独立新进程基线耗时较长；这是测试环境启动开销，不是游戏逻辑耗时，未据此给出性能结论。

## 2. 结果汇总

> 本节至 §11 保留 P3-A/Boss 扩展及更早的历史实测记录；**P3 完整版（当前 `ruleset-p3-5`）的权威实测见 §13**，§12 是 GitHub Actions 远端 CI 修复记录；不要把历史数字当作当前复跑结果。

| 检查 | 命令 | 结果 |
|---|---|---|
| 静态配置守卫（P3-A） | `npm run test:guards` | **132 OK / 0 FAIL**（退出码 0；P1/P2/P3-S + P3-A 楼层/生成器 v2/骨架/摘要/可读性/ADR；`--perf` 追加的第 133 项在当前环境未通过，见 §10.3） |
| 角色 HD 像素 QA | `npm run qa:hero-art` | PASS，退出码 0；36/36 帧（3 角色 × 2 朝向 × 6 帧），每组 6 帧互异（P3-S 未改角色帧） |
| 精灵与 HUD 像素 QA | `npm run qa:sprites` | 退出码 0；204 张精灵（含 6 个新池道具图标；>32 色 0 张）、22 组 × 6 帧 PASS、HUD 非整数缩放失败 0 |
| 无头 `--smoke`（P3-A） | `npm run test:smoke` | 退出码 0，`smoke: PASS`；无 `SCRIPT ERROR/ERROR`；测试模式 24 道具/16 协同/1 套装 |
| 生产/QA Web 构建（P3-A） | `npm run build:web` / `build:web:qa` | 均退出码 0；各 9 个产物；`qaBuild=false/true`；版本字段为 P3-A；最终干净构建指纹见 §10.2 |
| P1 验收汇总（历史） | `node scripts/cli/verify_p1.mjs --web` | P3-S 轮 **18/18**（`ruleset-p3-2`，详见 §9.3）；P3-A 后尚未重跑 200 局重验收，不当作 P3-A 复跑结果 |
| QA Bridge 浏览器验收（P3-A） | `npm run qa:bridge` | **PASS（13/13）**：生产无 `__TUANZI_QA__`、QA 只读冻结 3 方法、`getBuildInfo` 版本 `0.4.0/ruleset-p3-3/content-p3-2/digest-v3`、真实键盘开局与 P 暂停 tick 冻结/恢复、0 控制台错误 |
| P0 浏览器回归（Web 冒烟/五态视觉/角色选择/X 模式） | `web_smoke.mjs` / `web_visual_qa.mjs` / `web_char_select.mjs` / `web_test_x.mjs` | 全部通过（4 个脚本退出码 0，0 控制台/页面/请求错误；详见 §5.2） |
| 生成审计（P3-A） | `node scripts/cli/sim.mjs --seeds=1-500 --audit=generation --out=...`；`npm run test:prop` | 500 种子 × 6 层 = **3000 层** `violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true、`branchFloors=1420`；fast-check 500 runs PASS（§10.2） |
| 运行时套件（P3-A） | `npm run test:runtime` | unit **64/64**、scene 11/11、prop 5/5、boss 6/6、perf 3/3，共 **89/89** 断言，0 引擎错误；新增 P3-A 5 项（§10.2） |
| P2/P3 E2E / GPU / 音频 / 性能 / CI（历史） | `npm run test:e2e` / `qa:gpu-mobile` / `qa:audio` / `qa:perf` / `ci:quick|full` | P3-S 轮本机通过（E2E 12/12、GPU 60.4fps、音频 RMS、性能门禁、`ci:full` 19/19，见 §9.3）；P3-A 后尚未重跑这些套件，GitHub 远端 CI 未实际运行 |
| P3-S 规则与数据（历史） | `npm run test:guards` + `test:unit` + `test:p3-balance` | 5 池/24 池道具/16 协同/1 套 3 件/半心/3 格商店/安全宝藏/2 波挑战/恶魔交易/Boss 新招全部有断言（§9） |
| P3-A 规则与数据 | `npm run test:guards` + `test:unit` + `test:prop` + `replay` | 3 章 6 层、生成器 v2、隐藏门候选、诅咒/牺牲骨架、v3 摘要/回放均有断言；`example-replay-v3.json` 回放 PASS；详见 §10 |

## 3. P1 实测明细

### 3.1 无头 `--smoke`（断言版）

`godot --headless --path game -- --smoke` 退出码 0：

```text
[test] 测试模式开启: 道具=18 协同=8 伤害=4.35 多重射击=5
[smoke] room types: { "start": 1, "combat": 3, "boss": 1, "item": 1 }
[smoke] room sizes: { "17x11": 5, "19x9": 1 }
[smoke] fixed sizes: start=17x11 boss=17x11
[smoke] start: floor=1 rooms=6 affixed=1 enemies=3 items=18 state=FLOOR seed=12345
[smoke] end: state=PLAY floor=1 kills=5 bestCombo=3 synergies=8 grade=D enemies=7 maxBullets=6 hp=6.0 tears=27 bullets=2 parts=320
smoke: PASS
```

- `--smoke` 用 `cli/cli_main.tscn`（无绘制层）复用 `RunSession` 与 `ScriptedBot` 驱动真实 `main.step()`；断言项：楼层=1、击杀≥1、场景中出现敌弹（`maxBullets≥1`）、生成粒子特效、玩家字典非空且坐标有限、结束状态为 PLAY/DEATH/WIN 之一。失败会打印 `smoke: FAIL (原因)` 并退出 1。手感包 P0 加入枪口/命中/墙面/尘土表现后，同场景粒子峰值 `parts` 由 238 变为 320，仍低于 `PARTICLE_CAP=460`。
- P0 阶段 smoke 的 stderr 无 `ERROR/WARNING`；本轮（标题/演出改动后）smoke 仍为 `smoke: PASS`、退出码 0，但 stderr 出现 `WARNING: 21 ObjectDB instances were leaked at exit`（见 §6 观察项 BUG-0011）；无 `ERROR/SCRIPT ERROR`，不影响验收与退出码。

### 3.2 确定性 / 回放 / 变异 / trace / Boss 回归（`verify_p1.mjs` 实际输出）

```text
PASS P1-DET-01 同种子+同脚本连续 3 次摘要一致   runs=3 initial相同=true final相同=true final=6437133abd88f976 ticks=600
PASS P1-DET-02 每 tick 额外消耗 100 次 presentation 随机后玩法摘要不变   base=6437133abd88f976 churn=6437133abd88f976
PASS P1-DET-03 GreedyBot 同种子连续 3 次摘要一致   runs=3 final相同=true result=death ticks=1186 final=20e77f5672777ca6
PASS P1-CAP-01 sim 录制产出 replay-v1 与事件日志   replay=run0000-seed777-landou-scripted.json events=2
PASS P1-REPLAY-01 录制的 ScriptedBot 回放 3 次全部通过且摘要一致   3/3 ok=true final=0c2a3cc0d2be2677
PASS P1-IN-01 SCRIPT 与 REPLAY 逐 tick 动作快照文件完全一致   actions-sim.txt 66130 bytes
PASS P1-FAIL-00 正常通过用例不产生失败包   bundleDirs=0
PASS P1-REPLAY-02 录制 GreedyBot 回放通过（bot 流不进摘要）   status=0 final=20e77f5672777ca6 result=death
PASS P1-MUT-01 改种子后回放被检测（退出码 1 + 首错 tick 0）   exit=1 kind=initial_digest tick=0
PASS P1-FAIL-01 失败自动生成现场包且六类文件齐全非空   dir=replay-initial_digest-778-p1-verify-20261222-034214-995 files=6/6
PASS P1-FAIL-02 失败包 report.md 的一行命令可复现同一失败   target=qa/reports/p1/failures/replay-initial_digest-778-p1-verify-20261222-034214-995/replay.json exists=true exit=1 kind=initial_digest
PASS P1-MUT-02 改 1 个输入事件后回放被检测并定位首个受影响检查点   exit=1 kind=checkpoint_digest tick=180 interval=[120,180]
PASS P1-MUT-03 版本不匹配回放被明确拒绝（退出码 3，不产生虚假摘要不一致）   exit=3 bundles=2 (before=2, seed=1)
PASS P1-TRACE-01 trace-digest 定位首个差异 tick 并输出字段级 diff   diffExit=1 firstDiffTick=146 fieldDiffs=5 e.g. - player.anim: A=0.1333 B=0
PASS P1-SIM-01 无头单进程连跑 200 局（none+greedy 混合/角色轮换）无错误   runs=200 exit=0 bots=greedy+none results={"timeout":200} peakKills=3 maxFloor=1
PASS P1-DET-04 200 局每局初始快照 == 独立全新进程同种子/同角色初始快照   compared=200/200 freshFailures=0 mismatches=0
PASS P1-REG-01 Boss 贴墙：击退不进入实心格且异常进墙可脱困   exit=0 [boss-wall] boss_x=17.07 min_x=16.00 solid_max_run=0 hits=15 damage=28.13 escaped_tick=10
PASS P1-WEB-01 Web QA Bridge 验收（生产无 Bridge / QA 构建只读 Bridge + 暂停冻结 tick）   exit=0 web bridge check: PASS (13/13)
[verify_p1] 18/18 通过（buildId=cf4dc83-dirty，界面与角色体验收尾后复核）
```

### 3.3 失败现场包

- 变异回放（seed +1）自动生成：`qa/reports/p1/failures/replay-initial_digest-<seed>-p1-verify-<时间>/`，含 `meta.json / replay.json / snapshot.json / digest.json / log.txt / report.md` 六件，全部非空。
- `report.md` 的一行复现命令（`node scripts/cli/replay.mjs qa/reports/p1/failures/.../replay.json`）已按原文执行：退出码 1，复现同一 `initial_digest` 不一致；`digest.json` 同时记录期望/实际摘要与不一致数组。
- 改 1 个输入事件（tick 120 的 `move_right` 按下改为松开）：回放在检查点 tick 180 检测到 `checkpoint_digest` 不一致，区间 `[120,180]`，最早受影响 tick 位于区间内；失败包同样包含六类文件。
- 版本不匹配（`rulesetVersion` 改为 `ruleset-old`）：退出码 3，打印 `rulesetVersion: 期望 ruleset-p1-2，回放中为 ruleset-old`，不创建新失败包。
- 正常通过用例（录制回放 3 次、GreedyBot 回放）在指定 `--failure-dir` 下产生的包目录数 = 0。
- Web Bridge 验收失败时写 `screenshot.png / console.log / log.txt / meta.json / digest.json / report.md` 到 `qa/reports/failures/`；本轮 Bridge 验收通过，未产生包。未包含 `trace.zip`（Playwright 属 P2）。

### 3.4 trace-digest 首个差异 tick 与字段级 diff

- 工具自检（`verify_p1` P1-TRACE-01）：同回放基线 trace（481 行，tick 0–480 + 快照 481 个）vs 改 1 个输入事件的回放 trace：`firstDiffTick=146`，字段差异 5 条：`player.anim`、`player.moveX`、`player.moving`、`player.x`、`tears[0].x`（`A/B` 值见 `qa/reports/p1/trace-diff.txt`）。
- 跨构建流程实测（临时注入差异后回退）：临时把 `player.gd` 移动速度乘以 1.01（`# TEMP_TRACE_INJECT`），用同一示例回放 `qa/replay/example-replay-v1.json` 生成 trace B / 快照 B 与 `--build-id=p1-trace-injected`；`trace_diff.mjs` 输出 `DIFFERENT firstDiffTick=146`、字段 `player.x: A=138.5 B=138.525`、`tears[0].x: A=155.5343 B=155.5593`（2 条）；注入版回放在检查点 tick 180 报 `checkpoint_digest` 失败（退出码 1）并写失败包。恢复 `player.gd`（SHA-256 与备份一致）后重跑：回放 PASS、最终摘要与注入前基线一致（该次实测使用修复前示例，当时 final `d75460f2…`；P1 收尾因规则版本升级已重录为 `1e745482…`），trace A/C 对比 `IDENTICAL ticksA=361 ticksB=361`。源码中未保留注入改动（已按注入前备份恢复并校验 SHA-256 一致）。

### 3.5 连续 200 局与重开清理

- 单进程 `sim.mjs --seeds=1000-1199 --character=rotate --bots=none,greedy --max-ticks=600`：200/200 行 JSONL，退出码 0；`none` 100 局 + `greedy` 100 局，角色轮换 duoduo/landou/juanjuan=67/67/66；600 tick 上限内结果全部为 `timeout`，0 error，0 失败包；greedy 中 100 局均离开起始房（`roomsSeen>1`）、71 局有击杀、3 局拾取道具；最大击杀 3、最大 roomsSeen 4、峰值实体数 17；200 个 `initialDigest` 与 200 个 `finalDigest` 均互不相同（种子/角色/输入不同）。
- 每局初始快照 vs 独立全新进程同种子/同角色 `--max-ticks=0`：200/200 一致（`compared=200/200 freshFailures=0 mismatches=0`，`qa/reports/p1/fresh-compare.json`）；每个对照都是独立启动的新 Godot 进程，以相同 `seed`/`character`、`--bot=none --max-ticks=0` 取初始快照。
- 说明：600 tick 上限内所有对局以 `timeout` 结束（`none` 不发输入；`greedy` 在 600 tick 内最多击杀 3 只、到达楼层 1，尚未打完首层或死亡）；更长的 GreedyBot 对局在 §3.2（seed 42：death @1186 tick）与录制回放中覆盖。该检查用于无崩溃/无未预期错误/无状态泄漏，不作为通关率或难度数据。

### 3.6 生成审计（追加分支房与 15×9 边界）

- `sim.mjs --audit=generation --seeds=1-40`：40 种子 × 3 层 = 120 层；`branchFloors=49`，`branchAnomalies=83`，`tiny15x9=16`，`minSize=15x9`，`violations=0`。
- 追加分支房（每层 2 间）实测全部 `decorationTiles=0`，其中 83 间保持 `type=combat`，其余被后续精英分配改为 `elite`；全部仍连通、可进入。该行为已由源码与运行时共同确认，登记为 BUG-0005（已知原型行为，P3-A 修复），P1 不改玩法。
- 15×9 房间（16 间）的门格/回门/边界/装饰格/宝箱/基座/商店与商店主坐标全部通过审计，**未复现越界**，不登记为缺陷。

### 3.7 Boss 贴墙回归（P1-REG-01）

- 缺陷 BUG-0012：修复前探针 420 tick 输出 `boss_x=-5.49 min_x=-5.49 tile=16 solid_now=true solid_ticks=416 max_depth_ticks=416 stuck_ticks=228 hits=2 damage=3.75`；Boss 中心被泪弹击退推入墙体后两轴移动都被判实心，永久冻结，泪弹在墙前销毁，无法继续造成伤害。
- 修复：`EnemySystem._tick` 的击退改为复用 `_move` 的逐轴碰撞检查；新增 `_unstick` / `_nearest_open_tile` 安全网，中心已在实心格时 BFS 找最近可行走格并脱困；未扩大 Boss 碰撞半径，未改泪弹销毁距离。
- 回归：同一探针输出 `boss_x=17.07 min_x=16.00 solid_max_run=0 hits=15 damage=28.13 escaped_tick=10`，`boss-wall: PASS`；人为把中心置入 `x=-6.0` 后 10 tick 内回到可行走区域。`verify_p1.mjs` 的 `P1-REG-01` 在最终构建上通过，`stderr` 无 `ERROR/SCRIPT ERROR`。

## 4. 静态守卫明细（P2 时点 112 项；P3-S 后 125 项，见 §9）

- P0/P1 组 110 项：数据集合与常量、深潜系统接线、玩法机制静态断言、资产覆盖包与重画、去 IP 文本/文件名/索引键、README 致敬句唯一、Fusion Pixel 字体与许可、必需文档/入口；P1 随机流/显式种子/`roll_item`/Controls 三模式/固定 60Hz tick/Config 版本/Digest 排除字段/关键事件/replay-v1/CLI 与失败包/QA Bridge 双保险/Web 预设隔离等。
- P2 时点：22 个角色/敌人基础组 × 6 帧序列帧资产覆盖与 HD 互异；`world_view.gd` 的 `_enemy_frame`/`_player_frame` 行走 0..3 / 攻击 4 / 受击 5 播放接线；`--perf` 时新增帧率阈值检查共 113 项。
- 重要口径：静态守卫只是源码/契约检查，**不是单元测试**，不能证明玩法规则正确；玩法正确性证据来自运行时验收、回放、运行时测试、属性测试与生成审计。

## 5. P0 回归（P1 代码改动后复跑）

### 5.1 资产与构建

- `qa:hero-art` / `qa:sprites`：PASS（P1 未改资产与画质配置）。
- `build:web` / `build:web:qa`：均退出码 0，产物 9 个；`build-info.json` 中 `preset/qaBuild/gitCommit/gitDirty/builtAt/artifacts/bundleSha256` 字段存在且 `qaBuild` 分别为 false/true。Web 构建哈希范围仍仅声明“同一构建流程可重复”，不声明跨机器/跨平台一致。
- 构建产物位于被忽略的 `game/build/web`、`game/build/web-qa`。

### 5.2 浏览器回归（真实 Chrome headless + SwiftShader）

- `web_smoke.mjs`（生产构建 `Web`，本机随机端口）：退出码 0；`canvas: {"w":960,"h":540,"visible":true}`；`errors: 0`；截图 `web_title.png` 91,647 B、`web_play.png` 87,553 B、`web_action.png` 90,714 B（开局/动作截图与标题不同）。
- `web_visual_qa.mjs`：退出码 0；`visual QA: PASS`；6 张截图 86,509 / 87,011 / 86,872 / 89,538 / 113,908 / 46,316 B 均 >1000 B；`console errors: 0`。
- `web_char_select.mjs`：退出码 0；`title variants (of 4): 4`；`returned to title: true | reselectable: true (title pink px inGame=0, afterReturn=923)`；`console lines: 10 errors: 0`。说明：标题改为场景背景并带火光/浮尘动画后，原脚本“截图 < 40 KB 即视为回到标题”的字节数判据失效（标题截图约 91 KB，且每帧动画不同）；已将判据改为用页面内 2D canvas 读取标题区粉色像素数（游戏内 0、回到标题后 923），不再依赖旧版纯色背景的体积特征。
- `web_test_x.mjs`：退出码 0；`title -> after X@TITLE : DIFFERENT`；`after X@TITLE -> X@PLAY: DIFFERENT`；`test-mode prints: 2`；`errors: 0`。
- `web_perf.mjs`（本机 headless Chrome + SwiftShader，非真实 GPU，界面/角色收尾后复跑两次）：`errors: 0`；第一次 `idle` 181 帧 / 60.0fps / slow=0、`play` 177 帧 / 58.7fps / slow=3、`testmode` 167 帧 / 55.7fps / slow=13；第二次 `idle` 181 帧 / 60.0fps / slow=0、`play` 178 帧 avg 16.9ms / 59.0fps / slow=1、`testmode` 175 帧 avg 17.1ms / 58.3fps / slow=5（记录第二次）。只作本机烟测，不作为性能门禁或跨机结论；`play`/`testmode` 慢帧在两次连续运行间波动明显，原因未定位（本机同时有用户 Chrome 进程运行）。
- 人工目视 `qa/reports/web_smoke/web_play.png`（被忽略）：HUD 统计列正常显示第五行 `种子 <数字>`，与时间/楼层/击杀/道具同列不重叠，中文像素字体无缺字；标题/三角色新造型与 P0 一致。
- 说明：以上为 P1 收尾修复 BUG-0012 后、重建最终两套 Web 产物上的生产构建回归；`web_bridge_check.mjs` 在 18/18 验收中 13/13 通过，Boss 贴墙定向回归 `P1-REG-01` 亦通过。手感包两轮改动后两套 Web 均已重建，并复跑上述全部脚本与 `web_bridge_check.mjs`（13/13）通过。

### 5.4 手感包 P0（纯表现层，第一轮）

- 改动范围：`audio_director.gd`（SFX 多层合成 + 音高/音量变体 + 64 步 BGM + 分帧预热缓存；原动态分总线/混响/限幅已在 BUG-0013 中移除，最终为单 Master 总线与重新调整的增益，见 §5.6）、`effects.gd`（枪口闪光、方向性命中火花、死亡碎片、墙面泪渍、脚步尘土、后坐计时器）、`world_view.gd`（泪弹尾迹、泪渍/枪口/尘土绘制、Boss 血条延迟残影与阶段刻度）、`hud.gd`（低血屏边脉冲、受击心形脉冲、金币/连击脉冲）、`projectiles.gd`/`combat.gd`/`player.gd`（仅追加表现调用）。
- 确定性：新增表现随机全部走 `presentation` 流；后坐/脉冲缓存放在 `GameState.fx` 或视图节点自身变量，不进入 `Digest.state_snapshot()`；`RULESET_VERSION` 保持 `ruleset-p1-2`，未改移动/碰撞/伤害/命中停顿规则。`verify_p1` 关键摘要复跑保持 `P1-DET-01=6437133abd88f976`、`P1-DET-03=20e77f5672777ca6`，与改动前相同。
- 复跑：`config-guards` 110/110；`qa:hero-art` / `qa:sprites` PASS；`--smoke` PASS（`parts=320`）；`verify_p1` 18/18；`web_bridge_check` 13/13 与 P0 浏览器四项全过，0 控制台错误。
- 未做/未验证：真实 GPU 听感与帧率、人工盲测偏好、录屏对比、BGM 听感评估均未执行；本机 `web_perf` 仅为 SwiftShader 烟测。

### 5.5 房间节奏 / Boss 演出 / 拾取与标题表现层（纯表现层，第二轮）

- 改动范围：`effects.gd`（进房尘土、清房扩散环+金色微粒、Boss 入场/阶段/击破爆发、宽环粒子绘制）；`world_view.gd`（监听 `room_entered/room_cleared/boss_phase_changed/boss_killed` 事件，敌人进房生成环与浮现、Boss 预警强化、拾取物光晕、清房/Boss 屏幕边缘脉冲，计时与绘制均在视图节点内，不写存档/摘要）；`hud.gd`（拾取图标飞入 HUD、受击/清房/Boss 边缘脉冲、清房与 Boss 入场/阶段/击破横幅、物品提示条重做、标题界面地砖墙面背景+壁灯+浮尘+角色底光与带框面板）；`audio_director.gd`（新增 `boss_intro` 合成音）；`qa/tools/web_char_select.mjs`（回标题判据改为标题区粉色像素计数，见 §5.2）。
- 确定性：`EventBus` 监听只更新视图变量与 `presentation` 流粒子；未改 `GameState` 玩法字段、`digest.gd` 或规则常量；`RULESET_VERSION` 仍为 `ruleset-p1-2`。`verify_p1` 18/18，`P1-DET-01=6437133abd88f976`、`P1-DET-03=20e77f5672777ca6` 与两轮前一致。
- 复跑：`config-guards` 110/110；`qa:hero-art` / `qa:sprites` PASS；`--smoke` PASS（`parts=320`）；`verify_p1` 18/18；两套 Web 重建；`web_smoke` / `web_visual_qa` / `web_char_select` / `web_test_x` 全过，0 控制台错误；`web_bridge_check` 13/13；`web_perf` 最终复跑见 §5.2。
- 人工走查：用临时窗口化探针场景（已删除，未提交）在 960×540 下截取并目视了标题、拾取飞入、受击、进房生成环、清房横幅、Boss 入场/阶段/击破 8 张截图，确认画面无报错、文字与横幅不重叠（曾发现阶段/击破横幅与旧横幅重叠并已修正）。
- 未做/未验证：真实 GPU 下的观感/听感、真人盲测与录屏对比、完整 Boss 战实机流程、BGM 听感评估、浏览器端 Boss 房 E2E（P2）均未执行。

### 5.6 音频修复（BUG-0013，纯表现层）

- 问题与根因：详见 `docs/qa/bug-report.md` BUG-0013。两处叠加：
  1. 增益过低：`MASTER=0.22` 再压 13 dB，音乐 pad/arp/bass 峰值仅 -45.0 / -41.4 / -35.1 dBFS，RMS -54.6 / -52.7 / -44.7；`shoot` 峰值 -25.3 dBFS；实际等同无声。
  2. Web 单线程导出（Godot 4.7.2 `web_nothreads_release.zip`）音频输出全 0：浏览器注入 AudioWorklet 输出 analyser 读到 `rms=0`，即使 AudioContext 为 running、播放位置正常前进；同一环境最小工程（单 Master 总线）`rms≈0.25`。实测运行时 `add_bus`+效果、静态 `default_bus_layout.tres`（3 总线，带或不带效果）都让本工程输出为 0；改回单 Master 总线后恢复。
- 修复：
  - 删除运行时总线/效果与 `default_bus_layout.tres`，所有播放器统一 `Master`；`toggle_mute` 仍作用于 Master；
  - `MASTER` 0.22 → 1.0；SFX 各层上调（离线峰值：`shoot` -11.0 dBFS、`hit` -12.5、`kill` -13.8、`clear` -16.6、`pickup` -14.3、`coin` -17.5、`hurt` -13.2、`boss_intro` -12.4、`boss_dead` -12.7、`step` -27.6）；音乐层上调（pad 峰值 -21.1 / RMS -30.7 dBFS、bass -14.5 / -24.1、arp -22.1 / -33.4、noise -29.5 / -41.1），并以播放器 `volume_db=-1.0` 承担原 Music 总线 -1 dB；
  - BGM 交叠延长（pad 3.8s、arp 0.30s、和弦根音 0.52s、低频 0.22s），消除小节后半静音空洞；预热队列时长/音量同步更新。
- Web 实测（Chrome headless + SwiftShader，未覆盖自动播放策略；输出端 analyser 采样）：
  - 点击后再按 Enter：音乐 3 秒 30 次采样 avg RMS 0.0922、max 0.1797、静音采样 0；按住左方向键射击 1.8 秒 avg RMS 0.1174、max 0.2945、静音采样 0。
  - 纯键盘流程（不点击，直接按 Enter）：AudioContext 由 suspended → running；音乐 avg RMS 0.0873、max 0.1694、静音采样 0；射击 avg RMS 0.1192、max 0.2902、静音采样 0；0 控制台错误。
  - 原生窗口最小测试（Master 单总线循环正弦，`AudioEffectCapture`）：peak=0.169。
- 回归：`verify_p1` 18/18（摘要不变）；`config-guards` 110/110；`qa:hero-art`/`qa:sprites` PASS；`--smoke` PASS；浏览器四项 + `web_bridge_check` 13/13 通过。
- 未验证：物理扬声器/耳机的人耳听感与音量平衡（自动化为音频图 RMS 测量，不是听感评审）；真实 GPU/移动端浏览器；引擎侧多总线输出为 0 的根因未继续定位。

### 5.7 美术样板：HUD 外框 / 地面材质 / 光照与 Boss 房法阵（纯表现层，第三轮）

- 改动范围（仅 `world_view.gd` 与 `hud.gd`）：
  - **地面材质**：在 `_floor_bg` 缓存里新增确定性烘焙（不占每帧 draw call）——每层 3 条裂纹线段、3 处苔藓/霜斑/灰烬斑、2 处水洼/薄冰（三层为发光裂隙与灰烬）、24 粒砂砾；颜色与形状随楼层主题变化（泥地/霜地/熔岩）。
  - **光照层次**：新增墙脚软阴影（5 层渐淡内投影）；`_draw_lights` 的全局环境光改为按楼层 `FLOOR_TINTS` 着色（泥地暖橙、霜地冷蓝、熔岩橙红）；顶墙新增两盏壁灯（铁托架 + 动态火焰 + 火星 + 光池），位置随顶墙下沿避免被 HUD 遮挡。
  - **Boss 房**：地面新增双环符文法阵（脉动红环 + 刻度 + 中心微光），绘于地板层、实体之下。
  - **HUD 外框**：顶栏改三层石质渐变底 + 铜色上下边线 + 四角铆钉 + 分区竖线；心形区加铜边底板；金币/炸弹/钥匙各加铜边小底板；怒气条加外框、内槽、25% 刻度与顶部高光；主动道具槽加底板（HUD 布局坐标基本不变，仅资源图标 24→22px、文字 y 42→44）。
- 确定性：全部改动只在绘制层与地板纹理缓存；地面细节使用局部 LCG 生成，不调用 `Rng` 命名流、不写 `GameState` 玩法字段；`RULESET_VERSION` 仍为 `ruleset-p1-2`，摘要 `P1-DET-01=6437133abd88f976`、`P1-DET-03=20e77f5672777ca6` 不变。
- 验证：`config-guards` 110/110；`qa:hero-art`/`qa:sprites` PASS；`--smoke` PASS（`parts=320`）；两套 Web 重建；`verify_p1` 18/18；`web_smoke` / `web_visual_qa` / `web_char_select` / `web_test_x` / `web_bridge_check` 13/13 全过、0 控制台错误；`web_perf` 见 §5.2（idle 60.0fps，play/testmode 58.7fps，1–2 个慢帧）。
- 人工走查：临时窗口化探针（已删除，未提交）截取并目视 5 张 960×540 截图：泥地起点/战斗/Boss 房、霜地起点、熔岩起点；确认壁灯火焰/光池、墙脚阴影、地面细节、Boss 法阵、HUD 外框均正常渲染且无脚本错误。期间修正壁灯被顶部 HUD 遮挡、水洼高光像“眼睛”、裂纹过长等问题。
- 后续补全：本节的“4–6 帧角色/敌人序列帧未实现”已在 P2 完成（见 §8.1：22 组 × 6 帧，角色/敌人播放映射接入）；墙体独立贴图重绘与真人观感评审仍未做。

### 5.8 界面与角色体验收尾（纯表现层，第四轮）

- 角色体验（`world_view.gd`、`player.gd`、`projectiles.gd`、`effects.gd`、`config.gd`）：
  - 按住方向键瞄准时显示角色主色准星（圆环 + 四向刻度 + 中心点 + 瞄准虚线），位置在角色前方约 88px；瞄准状态只写 `GameState.fx["aiming"]`，不写玩家字典、不进摘要。
  - 新增 `Config.HERO_ACCENTS`：朵朵粉 `(1.0,0.62,0.70)`、蓝豆黄 `(1.0,0.84,0.42)`、卷卷蓝 `(0.58,0.82,1.0)`；准星、泪弹拖尾/光晕、枪口星芒使用对应主色（`Effects.shot_kick` 增加 `tint` 参数）。
  - 怒气满（`rage >= RAGE_MAX`）时角色脚下出现主色呼吸光晕与 4 颗上升火星；`EventBus.rage_full` 触发 HUD 底部 2.2 秒提示条“怒气已满 · 按 R 释放「大招名」”。
  - 玩家死亡后的 1.6 秒待机时间新增倒地动画（横向摊开、下沉、渐隐、影子缩小）与屏幕红色边缘脉冲；`_draw_player_plain` 同步简化处理。
  - 角色移动时按 `moveX` 增加轻微前倾挤压；此前的后坐、受击闪色、脚步尘土保留。
- 界面收尾（`hud.gd`）：
  - 楼层横幅重做：暗场分层 + 楼层主色主题字 + “第 N 层”+ 主色装饰线与菱形节点。
  - 暂停/死亡/通关页面统一使用 `_panel_frame`（深底 + 外框 + 内描边 + 四角铜饰），各自配色（暂停棕金、死亡暗红、通关绿金），统计信息放入内嵌小面板；提示键位与种子复制说明保留。
  - 18 件道具列表改为 6 列 × 3 行紧凑格（18px 图标 + 18px 行距），全部收进 64px HUD，不再溢出到游戏区；每格有暗底。测试模式下 18 图标 3 行完整显示。
  - 小地图增加半透明深色底板与铜边；主动道具槽充能满时边框呼吸高亮；资源图标脉冲幅度从 0.30 降到 0.16，避免越出 HUD。
  - 连接 `EventBus.rage_full` 并在切换标题/楼层时清理横幅计时，避免旧时间戳在新一局误触发。
- 确定性：全部为绘制层/表现状态（`GameState.fx` 与 HUD 成员变量）；未改 `digest.gd`、未改玩法数值/碰撞/输入；`RULESET_VERSION` 仍为 `ruleset-p1-2`，摘要保持不变。
- 验证：
  - `config-guards` 110/110；`qa:hero-art`/`qa:sprites` PASS；`--smoke` PASS（`parts=320`）；`verify_p1` 18/18。
  - 临时窗口化探针（已删除，未提交）截取并目视 6 张 960×540 画面：战斗房（准星/怒气/道具格）、倒地、暂停、死亡、通关、楼层横幅；确认面板不重叠、道具格不溢出。另用 Puppeteer 真实按键按住 `ArrowLeft` 截图确认瞄准准星、粉色虚线与泪弹拖尾可见，0 控制台错误。
  - Web 两套构建重建；P0 浏览器四项 + `web_bridge_check` 13/13 + `web_perf` 见 §5.2。
- 当时的未验证项：真实 GPU/移动端观感、人耳听感与盲测、完整流程实机按键走查；其中真实 GPU 与移动视口在 P2 由 `qa:gpu-mobile` 补测、4–6 帧序列帧由 §8.1 补全；人耳听感/真人盲测/实体手机仍未执行。

## 6. 未测 / 未实现 / 已知限制（不得写成已验证）

| 项 | 状态 |
|---|---|
| 运行时单元/场景/Boss 测试 | 已实现项目内轻量 GDScript 断言运行器（**GdUnit4/GUT 外部插件未引入**）：unit 37 / scene 11 / boss 6 / perf 3 项断言，本机全部通过（§8.2） |
| 属性测试（500 种子） | 已实现：Godot 生成 500 种子数据 + Node fast-check 500 次抽样与全量扫描，0 违反（§8.2）；Python+Hypothesis 因本机 pip 构建依赖失败未采用 |
| Playwright E2E | 已实现 4 条关键路径 + 连续 3 次 + 失败四件套（§8.3）；拾取/结算由运行时 PICK/SCENE/BOSS 套件覆盖，未做浏览器全流程 E2E |
| GitHub Actions CI / Nightly | 工作流 `.github/workflows/ci.yml` 已配置（PR quick / nightly full + artifact 上传）；本地同源 `ci:quick` 19 步通过、`ci:full` 见 §8.3；**远端 GitHub 未实际运行** |
| 性能基线（逻辑/Web）与门禁 | 已采集并设门禁：逻辑三指标阈值 <8000ms；Web `perf.json` 三模式阈值 ≥50fps + 环境指纹；均为本机数据，不是跨机/真实 GPU 性能保证 |
| 真实 GPU / 移动端 | 真实 GPU 在本机 D3D11（RTX 4060）验证渲染器/截图/游玩 60.4fps（§8.3）；标题 headless GPU rAF 采样 20.6–34.7fps（最终轮 22.5fps）为观察项；移动端仅 375×667 触屏视口模拟，**实体手机未测** |
| 人耳听感 / 真人盲测 | **未执行**：`audio_qa.mjs` 仅测 WebAudio 输出端音乐/射击 RMS 与静音空洞，不能替代人耳听感评审；无真人盲测数据 |
| 契约/挑战/每日/种子码输入/局外解锁/3 结局/天使交易与概率/诅咒/牺牲/隐藏门爆破/`ExplorerBot` | 仍属 P3-A～D，未实现；CLI 非空参数明确退出 2。**P3-S 已实现** 24 件池道具/5 池权重不放回/16 协同/1 套装/BuildResolver、半心红心与魂心、商店 3 格与折扣、安全宝藏/2 波挑战/固定恶魔交易房、3 Boss 各 1 个新招式、v2 快照/摘要/回放 |
| 游戏内手存最近一局回放入口/热键 | 未实现；仅 CLI `--record-dir` 录制（发布构建不自动写回放） |
| 跨机器/跨平台（Linux/macOS）确定性 | 未验证；回放版本头部绑定 `godotVersion` 并以退出码 3 拒绝不同版本 |
| 非 localhost 的 QA Web 部署禁用 Bridge | 代码路径存在（`location.hostname` 检查）但本轮只实测 localhost；生产构建无 Bridge 已实测 |
| Web E2E 失败包 | 已实现：Playwright 失败/探针包含 `screenshot.png + console.log + meta.json + trace.zip`（§8.3）；`web_bridge_check` 平台包仍无 trace |
| `record_demo.mjs` 录屏、`fetch_web_template.mjs` 下载模板 | 本轮未执行 |
| 4–6 帧角色/敌人序列帧 | 已实现 22 组 × 6 帧并接入播放（§8.1）：角色 0..3 行走 / 4 攻击 / 5 受击；敌人 2..5 帧由 0/1 帧确定性位移/倾斜/镜像算法合成（非逐帧手绘），真人观感未评审 |
| P3-S 新系统真人试玩/平衡 | **未执行**：只有无头规则断言与 GreedyBot 12 局小样本（`docs/qa/balance-report.md`），没有真人试玩、手感/难度或平衡结论；`ExplorerBot` 与批量矩阵属 P3-D |
| ObjectDB 退出警告 BUG-0011 | 观察项，偶发 WARNING（无头 CLI 实测出现 12/18/21/25/27/42 个实例）；退出码仍 0，未影响验收；根因未定位 |
| Godot 编辑器版无头进程启动偏慢 | 观察项：本机单次 4–9 秒；轻量 CLI 场景已跳过绘制层但基础启动仍慢；原因未定位，不影响逻辑计时 |
| Boss 战与贴墙覆盖 | 贴墙回归 `P1-REG-01`（定向）；完整 Boss 流程 `BOSS-001`（第 3 层 boss3，无头真实逻辑 108 tick 击杀 + 阶段/预警/出口/WIN，满配脚本输入）；**真人实机完整 Boss 战未由人试玩确认** |

## 7. 结论与下一步

- P1 目标「同一构建 + 同种子 + 同初始配置 + 同输入脚本 → 同一逻辑状态」已在本机通过可重复实测：命名流 RNG + Controls 输入抽象 + 固定 60Hz tick + 规范化快照/摘要 + 回放/变异/失败包 + 无头仿真 + 只读 QA Bridge 全部落地，并有 `verify_p1.mjs --web` 统一验收入口与真实输出记录。P1 期间修复 BUG-0012（Boss 击退进墙卡死），规则版本升至 `ruleset-p1-2`；P2 复跑核心摘要保持 `6437133abd88f976` / `20e77f5672777ca6`。
- P2 已落地：6 帧角色/敌人序列帧与资产 QA、无头运行时 unit/scene/boss/perf 套件、500 种子属性（fast-check）、Playwright E2E 3 连与失败四件套、真实 D3D11 GPU 与触屏视口 QA、WebAudio RMS 自动化、Web/逻辑性能基线与 50fps 门禁、PR/Nightly CI 工作流（远端未运行）。详见 §8。
- **未完成/不得宣称**：P3 玩法扩容未做；跨平台确定性、实体手机、人耳听感评审、真人盲测、GitHub 远端 Actions 实际执行、真人完整 Boss 战试玩仍未验证；标题页 headless 真实 GPU rAF 采样低帧率原因未定位。`roll_item` 逆序固定发牌与 BUG-0005 分支房未 finalize 仍为 P3 修复项。
- 下一步：进入 P3 内容扩容前，建议先确定 P3-A 的生成器管线修复（BUG-0005）与 BUG-0004 发牌池重做范围；并将 P2 属性/场景测试扩展为新规则的首批回归。

## 8. P2 实现与实测（测试金字塔 / 6 帧序列帧 / 真实 GPU / 音频 / CI）

### 8.1 6 帧角色与敌人序列帧（行走 0..3 / 攻击 4 / 受击 5）

- 资产规模：基线 109 → 197 张 PNG，HD 109 → 197 张（`.import` 已生成并随资产提交）。
  - 角色：6 个朝向基础组（3 角色 × 正/反）× 新增 4 帧 = +24 基线与 +24 HD 帧；`icon_art.mjs` 绘制 24×26 HD（帧 0..3 四帧行走含抬脚/摆臂/前倾与不同眼神，帧 4 攻击前伸+张口，帧 5 受击闭眼/张口/压低），基线 16×21 由最近邻下采样。共 36 张 HD 帧。
  - 敌人/Boss：16 个基础组（13 小怪 + 3 Boss；piglet/ducky/bird/wolf/snail/frog/spider/bat/wraith/golem/cinder/imp/magma/boss/boss2/boss3）× 4 帧 = +64 帧；`extend_actor_frames.mjs` 由基线 0/1 帧做确定性整体位移（bob）、上半身倾斜（attack/hurt）或水平镜像，不使用新颜色、不改既有 0/1 帧，6 帧保证互异（`art_qa.mjs` 断言）。
  - 管线：`qa/tools/extend_actor_frames.mjs` → `redraw_icons.mjs`（65 键）→ `refine_sprites.mjs`（197 键，182 精修）→ `scripts/cli/godot_import.mjs`（Godot `--headless --import` 生成 `.import`）。
- QA：
  - `qa:hero-art`：36/36 通过（24×26、颜色 10–14、semi=0、四角透明、剪影差异 0.192/0.268/0.296、6 个角色朝向组各 6 帧互异）。
  - `qa:sprites`：197 张样本（与前 P1 的 109 张相比新增 88 张）、元数据不匹配 0、>32 色 0/197、半透明仍仅 2 张心形（112 像素，与 BUG-0010 同）、HUD 整数/等比缩放失败 0、22 组 × 6 帧 PASS，退出码 0。
  - 配置守卫：112/112（含 6 帧资产覆盖与 HD 互异、`world_view.gd` `_enemy_frame/_player_frame` 接入 0..3/4/5 的静态检查）。
- 运行时播放映射（纯表现）：
  - 玩家 `_player_frame`：死亡或受击 `flashHit` 高 → 帧 5；后坐 `GameState.fx["recoil"]>0.35` → 帧 4；移动时 `anim % 4` → 帧 0..3；否则帧 0。`_draw_player` 保留 2 帧精灵之外的后坐/受击/倒地/怒气光效。
  - 敌人 `_enemy_frame`：死亡或 flash>0.35 → 帧 5；state 为 charge/wind/leap/lunge/burst/windup/summon 或 boss2 蓄力 cd≤0.45 → 帧 4；移动时 `t*8+id*0.37 % 4` → 帧 0..3；否则帧 0（boss2 二阶段空闲在 0/2 间交替）。
  - 枚举验证：UI/角色表现收尾时临时探针截图了英雄 6 帧 contact sheet、`qa/reports/actor-frames/` 的 heroes/enemies 预览（被忽略），并由 `tests` 与浏览器运行时加载验证（新增 PNG 最初缺少 `.import` 导致 `No loader found`，导入后 boss 套件 6/6 通过）。
- **限制（不得夸大）**：敌人/Boss 的 2..5 帧是算法位移/倾斜/镜像，不是逐帧手绘重画；角色 4/5 帧为同一造型的姿态变体，不是骨骼/逐帧动画。未做真人观感评分。

### 8.2 运行时单元/场景/Boss 测试与属性测试

- 运行器选型：未引入 GdUnit4/GUT 外部插件，采用项目内轻量 `game/qa_tests/qa_test_runner.gd`（继承 Node，真实自动加载 + `main.tscn` + `RunSession`，不 mock 核心逻辑），Node 包装 `scripts/cli/p2_runtime_tests.mjs` 逐套件运行并写 `qa/reports/p2/runtime-*.json`；任一断言 FAIL 或引擎 `ERROR/SCRIPT ERROR` 退出 1。
- `unit` 37/37（`--qa-suite=unit`）：
  - RNG 4：同种子同流一致、流间独立、presentation 不改变摘要、state_snapshot 仅 3 个玩法流；
  - GEN 5：同种子楼层签名一致、异种子不同、每层含 start+boss、审计（连通/边界/门/位置）0 违反、3 层均有 Boss 房；
  - CMB 8：伤害/击退/闪色、护甲 ward 减半、死亡忽略、hit_enemy 触发击杀、玩家受伤 iframe、无敌帧免疫、护盾格挡、致死置 dead；
  - HP/ITEM 5：加最大心、上限 12、药水治疗消耗、满血不消耗、主动道具蓄满；
  - PICK 8：金币/钥匙+炸弹/心拾取、基座道具、锁定箱需钥匙/用钥匙、商店金币不足/购买扣费；
  - CFG/CHAR/BUILD/FLOW 7：版本常量（`ruleset-p1-2`/60Hz）、3 角色、规范化舍入稳定、`roll_item` 逆序发牌与池空回退 `dmg`、`new_run` 清理、`goto_next_floor`。
- `scene` 11/11：进房入座、战斗房 locks、`unlock_room` 解锁+door timer、连击评级（4 连 → grade ≠ D）、Boss 核心激活、破核（weakT=3.0/respawnT=8.0）、虚弱双倍伤害（4.0）、核心重建满血、过门两段 159 tick 到邻房、死亡后确认重开清空、第 3 层 Boss 房出口→WIN。
- `boss` 6/6（`--qa-suite=boss`）：以 `test_mode` 满配角色（真实道具/协同数值）在 20261222 种子的第 3 层实际 `main.step` 驱动，按 Boss 坐标逐 tick 发送 8 向瞄准与走位键；结果：`boss=boss3 killed ticks=108 kills=3 pdead=false php=6.0`；`phase2 observed=true`、`telegraph observed=true`、`kills` 增加、`exit=true cleared=true`、踏上出口 4 tick 后 `state=WIN ticks=112`。**说明**：这是无头真实逻辑流程 + 脚本输入（满配测试模式），不是真人手玩或浏览器完整 Boss 战。
- `perf` 3/3（`--qa-suite=perf`）：见 §8.4。
- 属性测试（500 种子）：
  - `--qa-suite=prop` 对 seed 1..500 每种子生成 1..3 层（共 1500 层），逐层跑增强版 `CliRunner._audit_floor`（含新增“从起始房沿门 BFS 是否覆盖全部房间”连通性断言），并检查玩家数值 finite/非负、资源非负、`Digest` 快照 JSON 无 `__nonfinite__/nan/inf`、道具池数量=18 且 id 合法不重复；结果 `seeds=500 floors=1500 violations=0 nonfinite=0 negative=0 poolBad=0`（约 35.7 秒含启动）。
  - `scripts/cli/property_tests.mjs`（fast-check 5.0.1）：读 `qa/reports/p2/property-seeds.jsonl`，对随机种子索引做 500 次属性运行 + 全量 500 行扫描 + 聚合不变量（1500 层；分支层 627）；结果 `PASS seeds=500 floors=1500 branchFloors=627 fast-check-runs=500`，报告 `qa/reports/p2/property.json`。
  - 选型偏差：原计划 Python + Hypothesis；本机 Python 3.12 受 PEP 668 / pip 构建依赖失败无法安装 hypothesis，改用 Node fast-check 实现同等属性抽样；实际 500 种子生成与检查由 Godot 运行时完成。

### 8.3 E2E / ?? GPU / ???? / ?? / CI????? efe09c5 ???? + ?????

- ?????????????????`gitDirty=false`?`gitCommit=efe09c5?`???? `Web` 9 ??? 43,846,042 B?`bundleSha256=828b6bea?`?19,846 ms?builtAt 2026-12-22T08:12:23Z??QA `WebQA` 9 ??? 43,846,046 B?`bundleSha256=c118de16?`?21,660 ms?08:12:45Z??????????????????/GPU/??/E2E ?? 16 ??????`qa/reports/p2/ci-final-clean.json`???????? `ci:full`?19/19 ???? runtime/property/verify_p1????? `3d9bf93-dirty`????/??????????????
- Playwright E2E?`scripts/cli/e2e_playwright.mjs`?playwright-core 1.66.1 + ?? Chrome 156.0.8078.80?headless SwiftShader?QA Web ????
  - 4 ????? ? 3 ??? = **12/12 PASS**?`repeat=3`??????`start_and_character_switch`?????????Enter?PLAY?3 ? 9.1?9.5s??`pause_resume_tick_freeze`?P ?? tick ??????????3 ? 10.2?10.3s??`door_transition`?X ????????? WASD ????????room.key ???? PLAY?3 ? 10.6?10.8s??`test_mode_shoot_move`?X ?? testMode=true?[test] ????????? PLAY?0 ???3 ? 8.1?8.3s??
  - ???????????????? `expected_failure_bundle-*`??? `screenshot.png / console.log / meta.json / trace.zip` ???????????? `qa/reports/p2/e2e-failures/`??
  - ???????????/??/?? Boss ? E2E????? PICK/SCENE/BOSS ??????
- ?? GPU + ?????`qa/tools/web_gpu_mobile_qa.mjs`?Chrome headless + `--use-angle=d3d11 --enable-gpu`?????????
  - WebGL renderer = `ANGLE (NVIDIA, NVIDIA GeForce RTX 4060 Laptop GPU (0x000028E0) Direct3D11 vs_5_0 ps_5_0, D3D11)`?`hardwareGpu=true`?? SwiftShader???? 960?540 ?? `gpu_title.png` 90,807 B?`gpu_play.png` 90,868 B?
  - 375?667 ?????isMobile+hasTouch ????? `gpu_mobile.png` 48,912 B?`gpu_mobile_tap.png` 49,132 B?`errors=[]`?`ok=true`?
  - ?????`playFps=60.4`?121 ?/2004ms??? ?50 ????
  - ??????? rAF ?? `idleFps=22.5`?34 ?/1514ms????? 20.6?34.7??p90 ???????/???? 60fps?????? headless D3D11 ?????????BUG-0014??
  - ?????????/???Safari/Firefox????????????????
- ??????`qa/tools/audio_qa.mjs`?WebAudio ??? Analyser ???48kHz / FFT 2048?????????
  - `click_then_enter`?ctx=running??? avg RMS 0.1021 / max 0.1656 / zeros 0??? avg 0.1082 / max 0.2439 / zeros 0?
  - `keyboard_only_enter`?????? Enter??ctx=running??? avg 0.1077 / max 0.1720 / zeros 0??? avg 0.1083 / max 0.3038 / zeros 0????? 0 ???`audio QA: PASS`?
  - ??????????????**????????**????????/???
- ?????`--qa-suite=perf`????? `Time.get_ticks_usec` ????? Godot ?
  - `generate_100_ms=645.1`?`sim_600_ms=370.8`?`newrun_50_ms=275.6`???? <8000ms?????????????`qa/reports/p2/logic-perf.json`??
- Web ???`qa/tools/web_perf.mjs` ? `qa/reports/web_perf/perf.json`?`config-guards --perf` ???????????
  - ?????win32 x64?Node v24.13.0?Chrome/156.0.8078.80?headless SwiftShader???? GPU??
  - ?? idle/play/testmode ?50fps?????????idle 60.0fps?181 ??slowFrames 0??play 58.3fps?176 ??slowFrames 3??testmode 56.7fps?170 ??slowFrames 10??errors=0??? PASS??????? 60.0 / 59.7 / 59.3????????????????????? Chrome ???????????
  - ???SwiftShader ????? GPU ?????? GPU ?? 60.4fps ????
- CI?`.github/workflows/ci.yml` + `scripts/ci/`??
  - ?? `npm run ci:quick`?18 ??? PASS?guards?hero-art?sprites?unit?scene?boss?perf-logic?build?2?smoke?web_smoke?web_visual_qa?web_char_select?web_test_x?web_perf?guards --perf?web_bridge?E2E repeat=1 + ???????? `qa/reports/p2/ci-quick.json`????? `0297d53-dirty`??????????? efe09c5 ????
  - ?? `npm run ci:full`?**19/19 ??? PASS**?guards 703ms?hero-art 441ms?sprites 624ms?build-web 20.1s?build-web-qa 21.6s?smoke 17.0s?verify-p1 587.5s?runtime-all 106.4s?property 0.3s?web_smoke 20.6s?web_visual_qa 26.7s?web_char_select 23.7s?web_test_x 19.2s?web_perf 27.1s?gpu-mobile-qa 21.3s?audio-qa 29.5s?guards-perf 0.7s?web-bridge 26.8s?e2e-critical-x3 127.8s???? `qa/reports/p2/ci-full.json`??? `verify-p1` 18/18?runtime-all 62/62?
  - GitHub workflow?`quick`?push/PR?? `nightly`?schedule/workflow_dispatch?????? `scripts/ci/quick.mjs` / `full.mjs`??? setup-node 24?setup-godot 4.7.2 + templates??? Chrome??? `qa/reports/p2` ? artifact?**?? GitHub ??????**????????? Node ???

### 8.4 本阶段交付物与未执行清单

- 代码/资产：`game/qa_tests/*`、`qa/tools/extend_actor_frames.mjs`、`qa/tools/web_gpu_mobile_qa.mjs`、`qa/tools/audio_qa.mjs`、`qa/tools/icon_art.mjs` 6 帧扩展、`qa/tools/hero_art_qa.mjs`/`art_qa.mjs`/`config-guards.mjs`、`scripts/cli/{p2_runtime_tests,property_tests,e2e_playwright,smoke_run,godot_import}.mjs`、`scripts/ci/*`、`.github/workflows/ci.yml`、197×2 PNG 与索引/.import、`world_view.gd` 帧映射、`hud.gd` 资源图标 24px 回归等。
- 未执行/需人工：
  1. 实体手机真机、Safari/Firefox 兼容性；
  2. 人耳听感评审、BGM 音量/情绪偏好、真人盲测（无受试者）；
  3. 真人完整 Boss 战试玩与完整浏览器实机流程（仅无头 108 tick 满配脚本流程 + E2E 4 条关键路径）；
  4. GitHub Actions 远端实际运行；
  5. 录屏/演示视频（`record_demo.mjs`）；
  6. 真实 GPU 标题页 headless rAF 低帧率（20.6–34.7fps）根因；
  7. P3 玩法扩容全部内容。

## 9. P3-S 实现与实测（ruleset-p3-2，本机 2026-12-22）

> 本节为当前规则版本的最终实测；历史 §3–§8 中旧版本号/摘要（如 `6437133abd88f976`、`20e77f5672777ca6`）仅代表 `ruleset-p1-2` 当轮结果，不再对应当前版本。

### 9.1 实现清单与设计取舍

- **权重池/24 件道具**：`game/data/items.gd` 24 件池道具（原 18 迁移 + `blink/purify/nova` 3 主动 + `sprout/orbit/souljar` 3 被动；池内主动 5、被动 19）；角色专属 `potion` 不入池；`Items.FALLBACK` 余烬仅在「全部池道具均已获得」后作为池空补偿。`data/item_pools.gd` 定义 5 主池 `treasure/shop/boss/deal(devil|angel)/risk` 与别名、成员过滤、归一化权重和纯函数 `weighted_index`。`GameState.roll_item(where, exclude)` 只消费 `loot` 流：在未获得（`_used=false`）的池成员中加权抽取；**抽到不消耗**，真正获得（`ItemEffects.apply_item` → `GameState.mark_item_used`）才标记 `_used`（全局不放回）；同一批商店/交易报价用 `exclude` 去重；小池成员全被拿完时借用全局未用道具通用池，只有 24 件全部获得后才 `poolExhausted += 1` 返回余烬（+3 金币 +1 炸弹）。`ruleset-p3-2` 修订（修复「余烬过早出现」）。`damage/rate...` 旧数值与权重保持迁移。
- **BuildResolver / 协同 / 套装**：`systems/build_resolver.gd` 以固定键序重算派生属性（顺序无关/幂等），16 组协同（旧 8 + 新 8）与 1 个三件套「黏黏家族」（mudspray+bounce+sprout：弹射 +1、伤害 +15%、击杀范围减速）汇总进 `p["synergies"]`/`p["sets"]`；`item_effects.gd` 只负责有状态部分（红心容器收益、主动切换/使用/冷却）。9 类 hook（on_run_start/on_room_enter/on_shoot/on_hit_enemy/on_kill/on_hurt/on_pickup/on_price/on_room_clear）经 `dispatch()` 固定键序执行，每 tick 预算 24、深度上限 2，超限只累加 `chainBudgetHits`。当前实际 handler：on_kill（吸血/拾魂罐/黏黏家族）、on_room_clear（拾魂罐）、on_room_enter（魂之契约护盾）、on_hurt（荆棘之心反击），其余 hook 已接线无默认 handler。
- **半心模型**：`Economy` 纯函数；玩家 `redContainers/redHp/soulHp` 为半格整数（上限 24/12）；伤害先魂心后红心、红心 0 判死；`glass` 每次 +1 半格；红心/魂心掉落只回对应池，满值不消耗留地；`pay_half_heart`（优先魂心）与 `pay_containers`（至少保留 1 颗红心容器）。HUD 红心半格/蓝色魂心自适应缩放；机器人/QA Bridge 同步新字段；旧 `hearts/maxHearts` 从玩家字典移除。
- **商店 3 格与消耗品**：`ShopSystem.populate_shop` 生成 2 件 `shop` 池道具 + 1 件消耗品；唯一价格公式 `Economy.shop_price(base, luck, coupon) = max(1, round(base*(1-clamp(luck*0.04+coupon,0,0.35))))`；库存/价格/bought 一次确定并进快照，UI 与扣费共用 price；金币不足/已售/消耗品满值时只提示不扣费；重进不重 roll。
- **房间规则**：`RoomRules` 2 波挑战房（wave/betweenT/done/reward/rewardGranted 进快照；`Combat.room_cleared` 在波间返回 false，主循环保险解锁跳过 pending；最终清空在中央放 `risk` 池奖励基座）；安全宝藏房无怪、不锁门、1 基座 + 1 上锁箱；`gen_floor` 修复 BUG-0005（分支补完后统一 `all_rooms`），类型分配包含 item/treasure/shop/secret/elite 与 floor≥2 的 challenge；Boss 旁挂 `deal` 房（`sealed=true`），Boss 清场 `activate_boss_exit` 解除并在首次进入时生成 2 个 `deal_devil` 报价（容器 1–2，奇物 2；可买多件直到不够保留 1 颗容器），`devilDealsTaken` 进快照。
- **Boss 新招式**：`BossPatterns` 为 3 个 Boss 各定义 3 个数据表招式（原行为数据化 + 新 `mire`/`shards`/`pulse`），`pick()` 权重轮盘只走 `combat` 流、`cooldown()` 二阶段 ×0.82；预警 kind 扩展 circle；核心/破核/虚弱/重建不变。
- **快照/摘要/回放 v2**：`snapshot-v2`/`digest-v2`/`replay-v2`；`qa/replay` 旧 v1 文件替换为 `replay-v2.schema.json` + `example-replay-v2.json`（seed 42/朵朵/ScriptedBot/360 tick）；旧规则回放退出码 3。版本常量 `0.3.0`/`ruleset-p3-2`/`content-p3-1`。
- **掉落物落点收拢（ruleset-p3-2）**：`DungeonGenerator.safe_point(room, x, y, 24)` 把掉落点收进可到达内圈（24px）并在实心格上按固定 8px 环找最近可站立点；`Combat.spawn_pickup` / `Combat.spawn_draw` 为金币/钥匙/炸弹/红心/魂心统一入口；`GameState.drop_active` 脱落主动、精英/Boss 宝箱也用该收拢。修复贴墙击杀/爆破宝箱时金币掉进墙里或岩石里捡不到的问题（`ruleset-p3-2`）。
- **资产与表现增补**：`qa/tools/extend_item_icons.mjs` 为 6 个新道具生成 14×14 基线图标并新增 16×20 契约商人 `dealKeeper`（PD-16 画法）；`redraw_icons` 重画 72 键、`refine_sprites` 覆盖 204 键（189 精修）；`godot_import` 生成 .import。恶魔交易房首次进入时在报价上方生成契约商人 NPC（`dealKeeper` 位置由 `ShopSystem.populate_deal` 写入，仅表现字段不进快照/摘要）；玩家靠近商店/交易房任一未售道具（`SHOP_INTERACT_DIST + 10` 内）或基座道具/脱落的主动道具（56px 内）时，`world_view._draw_offer_tooltips()` 绘制名称/类型/描述/价格或拾取提示浮窗（纯读取，不写状态、不消费随机数）。窗口化探针截图目视确认：交易房 NPC + 玻璃心描述浮窗（`deal_npc_tooltip.png`）、商店双叶芽描述浮窗（`shop_tooltip.png`）、基座道具靴子描述浮窗（`pedestal_tooltip.png`）（`qa/reports/npc_qa/*.png`，被忽略不提交）。回归与说明见 `docs/adr/0001-*`、`docs/adr/0002-*`。

### 9.2 实测结果（当前规则版本）

| 检查 | 命令 | 实测 |
|---|---|---|
| 静态配置/契约守卫 | `npm run test:guards` | **125/125 OK**（P3-S 12 项 + 远端 PR 的 quick 导入顺序检查共 125 项；带 `--perf` 126/126；静态检查非单元测试） |
| 运行时 unit | `npm run test:unit` | **59/59**（P3-S 新增 24 项：P3-POOL-01..03、SYN-01..02、SET-01、BUILD-01、HOOK-01、HP-01..04、SHOP-01..03、TREASURE-01、CHALLENGE-01..02、DEAL-01、BOSS-01、DIGEST-01、DROP-01；原 35 项保留/迁移） |
| 运行时 scene / boss / perf | `test:scene` / `test:boss` / `test:perf-logic` | scene **11/11**、boss **6/6**（第 3 层 boss3 清场→出口→WIN）、perf **3/3**（逻辑毫秒见日志/最终全量输出） |
| 属性 + 生成审计 | `npm run test:prop` / `property_tests.mjs` | 500 种子 × 3 层 = **1500 层**，violations=0、nonfinite=0、negative=0、poolBad=0（prop 5/5，全量轮 29.3s）；fast-check 5.0.1 500 次抽样 + 全量扫描 PASS（branchFloors=589） |
| 静态守卫（带 perf） | `config-guards.mjs --perf qa/reports/web_perf/perf.json` | 126/126 PASS（Web 性能门禁由最终全量套件重新生成后复核） |
| P1 验收（当前规则重跑） | `verify_p1.mjs (--web)` | **18/18**（P1-DET-01 `335ed39e5822c324…`、P1-DET-03 `85d56a87b34740c4…`、P1-REPLAY-01 `313b7dcfe4c2334f…`、200 局/200 独立进程初始快照一致、Boss 贴墙、Web Bridge 13/13；详见 §9.3） |
| 回放示例 | `replay.mjs qa/replay/example-replay-v2.json` | PASS（seed 42，360 tick，final `b628ddf28fde8560…`） |
| 50 种子运行快扫 | `sim.mjs --seeds=1-50 --character=rotate --bot=greedy --max-ticks=900 --out=qa/reports/p3/quick50.jsonl --quiet` | 50 行 JSONL、0 error、0 崩溃；结果 timeout 49 / death 1（900 tick 内均停在 1 层，属 Bot 移动/清房节奏局限，不作难度结论） |
| 小样本仿真 | `npm run test:p3-balance` | 12 局（seeds 1–12，max 2400 tick，GreedyBot，角色轮换）：errors=0，timeout=11，death=1，wins=0；详见 `docs/qa/balance-report.md`（仅健壮性，不代表人类难度/通关率） |
| 像素 QA | `qa:hero-art` / `qa:sprites` | 36/36 角色帧、204 张精灵、22 组×6 帧、HUD 整数缩放 0 失败 |
| Web 浏览器（P3-S 后） | 分项脚本 / 最终 `ci:quick`/`ci:full` | smoke/visual/char_select/test_x 0 错误；bridge 13/13；E2E 4 用例×3 连 12/12 + 失败四件套；GPU D3D11 RTX 4060 play 60.4fps；音频双路径 RMS 非零 0 静音；性能门禁通过（详见 §9.3） |

### 9.3 最终全量套件与干净构建（ci:full 实跑，2026-12-22）

- 运行命令：`node scripts/ci/full.mjs`（干净工作区，HEAD `dcc1299`，`ruleset-p3-2`）；报告 `qa/reports/p2/ci-full.json`：**19/19 步全部 PASS**（`pass=true`）：
  - guards 780ms；qa-hero-art 473ms；qa-sprites 532ms；build-web 19,274ms；build-web-qa 21,030ms；smoke 17,859ms；**verify-p1 618,850ms**；**runtime-all 94,985ms**；property 219ms；web-smoke 20,839ms；web-visual-qa 26,812ms；web-char-select 22,991ms；web-test-x 19,135ms；web-perf 27,663ms；gpu-mobile-qa 21,736ms；audio-qa 30,048ms；guards-perf 842ms；web-bridge 27,026ms；e2e-critical-x3 125,748ms。
- `verify_p1` **18/18**（`qa/reports/p1/verify-summary.json`，buildId `dcc1299`）：P1-DET-01 final `335ed39e5822c324…`（seed 20261222，600 tick，3/3 一致）；P1-DET-02 churn 后仍 `335ed39e5822c324…`；P1-DET-03 GreedyBot 3/3 一致（timeout@2500 tick，final `85d56a87b34740c4…`）；P1-CAP-01 replay 录制；P1-REPLAY-01 回放 3/3 一致（final `313b7dcfe4c2334f…`）；P1-IN-01 动作快照 66,130 bytes 一致；P1-MUT-01/02/03 退出码 1/1/3；P1-TRACE-01 firstDiffTick=146、fieldDiffs=5；P1-SIM-01 200 局 0 error（timeout=200，peakKills=3，maxFloor=1）；P1-DET-04 200/200 独立进程初始快照一致；P1-REG-01 `solid_max_run=0`、hits=12、damage=22.50、escaped_tick=10；P1-WEB-01 **13/13**。
- 运行时 `runtime-all`（`qa/reports/p2/runtime-summary.json`）：共 **84 条断言全部通过 / 0 失败**：unit 59（14,661ms）、scene 11（15,365ms）、prop 5（29,254ms，500 种子 × 3 层 = 1500 层 0 违反）、boss 6（13,378ms）、perf 3（20,314ms）。逻辑性能 `logic-perf.json`：generate_100=846.8ms、sim_600=456.7ms、newrun_50=387.7ms（阈值各 <8000ms，仅本机同构建数据）。
- 属性 `property.json`：fast-check 5.0.1，500 行数据集全量扫描 + 500 次抽样 PASS；`seeds=500, floors=1500, branchFloors=589`。
- Web 性能 `qa/reports/web_perf/perf.json`（headless Chrome 156 + SwiftShader，环境指纹 win32 x64 / Node v24.13.0）：idle 60.0fps（slowFrames 0）、play 58.3fps（slowFrames 3）、testmode 58.3fps（slowFrames 5），errors=0，三模式阈值 50 PASS。
- 真实 GPU `qa/reports/web_gpu_mobile/gpu_mobile.json`：ANGLE D3D11 NVIDIA GeForce RTX 4060 Laptop GPU（`hardwareGpu=true`）；playFps=60.4（121 帧/2005ms）；标题 headless idleFps=21.2（观察项，不作门禁）；截图 gpu_title 90,821 / gpu_play 92,992 / gpu_mobile 49,025 / gpu_mobile_tap 49,102 bytes；errors=0。
- 音频 `qa/reports/audio_qa/audio.json`：click_then_enter 音乐 avg RMS 0.1083 / max 0.1717、射击 avg 0.1010 / max 0.2292；keyboard_only_enter 音乐 avg 0.1016 / max 0.1794、射击 avg 0.1056 / max 0.2263；两路径 zeros=0、errors=0（输出端 RMS 自动化，非人耳听感）。
- E2E `qa/reports/p2/e2e.json`：repeat=3，**12/12 通过**；失败探针 `screenshot.png/console.log/meta.json/trace.zip` 四件套 PASS。过门用例本轮修复为读取只读 Bridge 暴露的 `room.doors` 方向直线走向真实门（修复仅东西门起始房时旧 W→S→A→D 顺序贴墙错过侧门的随机失败，`dcc1299`）。
- 两套 Web 构建（全量轮即干净构建，`gitCommit=dcc1299`、`gitDirty=false`）：生产 `Web` 9 产物 **44,100,158 B**、`bundleSha256=2209a08c182e497c…`（builtAt 13:16:41Z，18,848ms）；QA `WebQA` 9 产物 **44,092,718 B**、`bundleSha256=80a1a4833d8066c9…`（builtAt 13:17:02Z，20,596ms）。
- 远端合并后最终 HEAD（`fa5fadf`）复验：合并的 GitHub PR 仅改 `qa/tools/config-guards.mjs`（新增 quick 导入顺序检查，守卫 124→125）、`scripts/ci/quick.mjs`（运行时套件前增加 `godot-import` 步，quick 18→19 步）与 `qa/tools/web_smoke.mjs`（`networkidle2`→`load`），未改游戏逻辑/数据。在 `fa5fadf` 干净工作区执行 `node scripts/ci/quick.mjs`：**19/19 步全部 PASS**（guards 709ms、hero-art 344ms、sprites 457ms、godot-import 19,000ms、unit 18,360ms、scene 14,533ms、boss 9,834ms、perf 18,508ms、build-web 13,093ms、build-web-qa 14,300ms、smoke 18,184ms、web-smoke 15,696ms、web-visual-qa 26,423ms、web-char-select 23,011ms、web-test-x 18,321ms、web-perf 27,677ms、guards-perf 785ms、web-bridge 26,878ms、e2e-critical 50,158ms）；两套最终干净构建 `gitCommit=fa5fadf`、`gitDirty=false`：生产 `Web` 9 产物 **44,092,698 B**、`bundleSha256=c8b528650f736fee…`（builtAt 13:39:54Z），QA `WebQA` 9 产物 **44,092,718 B**、`bundleSha256=af6ad2110e524bbf…`（builtAt 13:40:08Z）；该轮 perf `idle 60.0 / play 59.0 / testmode 59.3`（slowFrames 0/1/2，errors=0，门禁 PASS）、GPU 60.4fps、音频两路径 RMS 非零 0 静音、E2E 4/4+探针通过、web_bridge 13/13。
- 暴露并修复的问题（P3-S 试玩反馈）：①掉落物落点贴墙/入岩导致捡不到 → `DungeonGenerator.safe_point` 收拢全部掉落/宝箱落点（P3-DROP-01）；②未拾取的商店/宝箱/报价也消耗池导致提前出现「余烬」 → 改为获得时才 `mark_item_used`，子池空借用全局未用池，只有 24 件全部获得后才余烬补偿（+3 金币 +1 炸弹，文案已解释）；③描述浮窗扩展到基座/脱落主动道具；④契约商人 NPC 与近距浮窗为纯表现，不进快照/摘要。规则版本因此升为 `ruleset-p3-2`，`example-replay-v2.json` 重录（final `b628ddf28fde8560…`）。
- 局限：GitHub Actions 远端未实际执行；实物手机/人耳听感/真人盲测/新系统真人试玩未执行；GreedyBot 200 局与 12 局样本仅健壮性数据，不代表人类通关率或难度。

### 9.4 限制（不得写成已验证）

- P3-A～D 全部未实现：6 层 3 章、36 件/5 池/24 协同/3 套装、Boss 2 形态 6 场、天使房/概率、隐蔽门爆破、诅咒/牺牲房、3 结局、6 挑战、4–6 契约与修正器、每日、种子码、历史、档案/解锁、`ExplorerBot` 与批量矩阵报告。
- P3-S 平衡报告仅 12 局 GreedyBot 小样本；无真人试玩、平衡结论、人耳听感、真人盲测或实体手机验证；标题页 headless D3D11 rAF 低帧率（BUG-0014）仍未定位（非门禁）。
- GitHub Actions 工作流仍只在本机用同源脚本验证，远端未实际运行；跨平台确定性未验证。
- 新协同/hook 仍有未用 handler 的 hook；`lucky` 的 `on_price` hook 当前无 handler（折扣仅来自 luck 数值公式）。

## 10. P3-A 实现与实测（ruleset-p3-3，本机 2026-12-22）

> 本节为当前权威实测。§9 的 P3-S 数字（`ruleset-p3-2`）仅作历史对照，不代表 P3-A 复跑结果。

### 10.1 实现清单与设计取舍

- **楼层数据化**：新增 `game/data/floors.gd`：6 层 = 3 章 × 2 层，编码 `1-1..3-2`，每层 `theme/themeName/boss/bossEncounter/bossForm/bossName/roomCountTarget/branchExtra*`；`Config.MAX_FLOOR := Floors.MAX_FLOOR`，3 个 Boss 原型映射 6 个唯一遭遇（`mud_guardian/mud_full/frost_guardian/frost_full/magma_guardian/magma_full`）。主题 1/2/3 按章节复用；`Enemies.pool` 按主题取小怪池，`world_view`/HUD 用 `Floors` 查询主题/编码/章节。
- **生成器 v2**：`dungeon_generator.gd` 改为显式边树状生成（`_build_trunk` + `_add_branches`，取消网格相邻自动加门）：基础 9 条岔路、楼层目标 13–16 房（labyrinth 或 40% 分支加成再 +2 岔路），重试布局最多 64 次。隐藏房选至少贴邻 2 间非起点普通房的空格并挂到 2 个普通锚点（锚点保持 combat 并受保护），记录 `world.secretCandidate`（from/to/方向/两侧门格/anchors）；`secretFallback`/`generation.fallbacks` 记录回退。Boss 选最远房（优先叶子+有空邻格）；交易房是 Boss 旁挂 sealed 房，不参与最远比较。`item/treasure/shop` 死路优先；`challenge` 1-2 起且不在起点→Boss 主干；`curse` 第二章起 35%、`sacrifice` 1-2 起 35%（≤1/层，未命中保持 combat）；`elite` 1-2 起。所有房间（含分支/隐藏/交易）加入后统一 `finalize`：装饰/词缀并写 `finalized=true`；普通房装饰至少 1 格保底。
- **房间约束与骨架**：`room_rules.gd` 冻结必选一次/每层至多一次/门槛/概率/隐藏邻接；`rooms.gd` 冻结 12 类房间标签/入口提示、小地图新颜色与牺牲房 4 档表 `SACRIFICE_TIERS`。诅咒房 `cursePaid=false`、牺牲房 `sacrifice={tier:0,maxTier:4,claimed:[],available:true}` 进入快照；P3-A **不执行**半心支付、领奖、隐藏门爆破（留 P3-C）。
- **可读性与流程**：HUD 显示楼层码；楼层横幅显示章节名/主题名（章首层带“新章节”）；暂停页增加 11 项小地图图例（起点/Boss/道具/宝藏/商店/隐藏/挑战/诅咒/牺牲/交易/精英）；隐藏房初始 `hiddenFromMap=true`，进入相邻房按原 `_reveal_secret_neighbors` 揭示；`goto_next_floor` 限定 1..MAX_FLOOR，第 6 层最终 Boss 出口仍触发 WIN。
- **确定性格式**：`snapshot-v3` 新增房间 `finalized` 与 `world.floorIndex/chapter/code/bossKey/bossEncounter/mainPath/secretFallback/secretCandidate/generation`；`digest-v3`/`replay-v3` 同步；示例重录为 `qa/replay/example-replay-v3.json`（seed 42/朵朵/ScriptedBot/360 tick）。旧 v2 回放退出码 3。设计详见 `docs/adr/0004-map-generation-rules.md`。
- **文档**：README/architecture/determinism/test-plan/test-cases/quality-report/balance-report/HANDOFF 与 ADR 0004 已按 P3-A 更新；历史 P1/P2/P3-S 段落保留但标明历史版本。

### 10.2 实测结果（当前规则版本）

| 检查 | 命令 | 实测 |
|---|---|---|
| 静态配置/契约守卫 | `npm run test:guards` | **132/132 OK**（P3-A 新增 7 项：楼层表/生成器 v2/约束骨架/摘要 v3/可读性/ADR 等；`--perf` 追加第 133 项为 web 性能门禁，当前环境未通过，见 §10.3；静态检查非单元测试） |
| 运行时 unit | `npm run test:unit` | **64/64**（P3-S 59 项保留 + P3-A 5 项：`P3A-FLOORS-01`、`P3A-GEN-01`、`P3A-SECRET-01`、`P3A-ROOM-01`、`P3A-DIGEST-01`；CFG-01/BUILD-01/P3-DIGEST-01 迁移 v3） |
| 运行时 scene / boss / perf | `npm run test:runtime` | unit **64/64**、scene **11/11**（第 6 层出口→WIN）、prop **5/5**、boss **6/6**（第 6 层 boss3 满配脚本流程击败）、perf **3/3**；合计 **89/89**，0 引擎错误 |
| 500 种子属性 + 生成审计 | `npm run test:prop` / `sim.mjs --seeds=1-500 --audit=generation` | 500 种子 × 6 层 = **3000 层**：`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true、`branchFloors=1420`；fast-check 5.0.1 500 次抽样 + 全量扫描 PASS（prop 5/5） |
| 回放示例 | `node scripts/cli/replay.mjs qa/replay/example-replay-v3.json` | PASS（seed 42，360 tick，ruleset-p3-3，final `b7e8e88586061e8108d4a439b42c4a33ab4da3aa4da3caaade88e30e725bca5a`，initial `a0e0840c4cc31af921d6f60c14fe94bbe146de710eacc7b91086262de53a0ae0`，6 checkpoints） |
| smoke / 50 种子快扫 | `npm run test:smoke`；`sim.mjs --seeds=1-50 --bot=greedy --character=rotate --max-ticks=900` | smoke PASS；50 行 JSONL、0 error、0 崩溃（50 局均 timeout@900，floor 1；仅健壮性，不作难度/通关率结论） |
| P3-A Web 构建（最终干净） | `npm run build:web` / `npm run build:web:qa` | 均退出码 0；各 9 个产物；`gitCommit=00f3aaf`、`gitDirty=false`；生产 **44,176,722 B**、`bundleSha256=1de9963d4f6f214b…`；QA **44,176,742 B**、`bundleSha256=872c0477e31678a0…`（详见 §10.3） |
| QA Bridge（干净构建） | `npm run qa:bridge` | **13/13 PASS**：生产加载/开局后无 `__TUANZI_QA__`；QA 只读冻结 3 方法；`getBuildInfo` = `0.4.0/ruleset-p3-3/content-p3-2/digest-v3`；真实键盘开局 PLAY、P 暂停后 tick 冻结且恢复继续增长；0 控制台错误 |
| 小样本仿真 | `npm run test:p3-balance` | 见 `docs/qa/balance-report.md`（P3-A 规则版本；GreedyBot 小样本仅健壮性，不代表人类难度/通关率） |

### 10.3 最终干净构建、ci:quick 尝试与限制（不得写成已验证）

- 最终干净构建（干净工作区，HEAD `00f3aafd954391d402254370e2a66ce991231804`，`gitDirty=false`）：
  - 生产 `Web`：9 个产物，**44,176,722 B**，`bundleSha256=1de9963d4f6f214b255ef4bf4ee4ff71bf642b37e4f41fda0e922d95d7f70b53`，`builtAt=2026-12-22T15:17:40.161Z`。
  - QA `WebQA`：9 个产物，**44,176,742 B**，`bundleSha256=872c0477e31678a03b602eac6b5d53b7614f6b1733130037d53577c979f8d53c`，`builtAt=2026-12-22T15:17:44.810Z`。
- **`npm run ci:quick` 两次尝试均未全绿：两次都是前 16 步 PASS，随后 `web-perf` FAIL（后 3 步未由该次 quick 执行）**。`guards`、`qa-hero-art`、`qa-sprites`、`godot-import`、`runtime-unit/scene/boss/perf`、`build-web`、`build-web-qa`、`smoke`、`web-smoke`、`web-visual-qa`、`web-char-select`、`web-test-x` 均 PASS。两次 `web-perf`：第一次（`0454733`）idle 58.3 / play 43.1 / testmode 28.2 fps；第二次（`00f3aaf`）idle 59.0 / play 50.0 / testmode 27.8 fps（阈值 50），`pass=false`。`config-guards.mjs --perf qa/reports/web_perf/perf.json` 因此第 133 项 FAIL。
- 性能门禁的环境敏感性证据：单独 `npm run qa:perf` 曾有一次 PASS（idle 60.0 / play 59.7 / testmode 60.0，0 错误）；但连续执行 `web_test_x.mjs` 后再跑 `web_perf.mjs`，testmode 降到 42.3 fps；在临时 worktree 用 P3-A 之前的提交 `2ba8971` 构建旧版 Web，在负载较高时测得 testmode 25.3 fps，同样未过阈值。故 testmode 低帧率随环境/前序浏览器负载显著波动，**不是可复现的 P3-A 渲染回归**，但 P3-A 轮也不能宣称 Web 性能门禁已通过；未修改阈值或测试绕过。临时 worktree 已删除。
- 因 quick 在 web-perf 提前终止，剩余项单独复验：`npm run qa:bridge` **13/13 PASS**；`npm run test:e2e -- --repeat=1` **4/4 + 失败探针 PASS**；`guards --perf` 的失败仅为上述 web-perf 阈值项。
- 本轮未复跑/未通过：`verify_p1 --web` 的 200 局重验收、`ci:full`、Playwright E2E 3 连、真实 D3D11 GPU、WebAudio RMS、稳定的 Web 性能门禁；这些在 P3-S 轮通过（§9.3），不能当作 P3-A 复跑结果。已复跑 runtime/守卫/smoke/回放/Bridge、两套 Web 构建、E2E 单次与 Web 分项回归（除稳定的性能门禁）。
- P3-B～D 仍未实现：36 件/5 池/24 协同/3 套装、Boss 完全体独立招式/阶段、天使房与概率状态机、隐藏门爆破、诅咒/牺牲完整支付与奖励、商店 4 格、3 结局、6 挑战、契约/修正器、每日/种子码/历史、档案/解锁、`ExplorerBot` 与批量矩阵报告。
- 未执行真人试玩、可读性/路线评审、平衡评审、人耳听感、真人盲测、实体手机、GitHub Actions 远端；标题页 headless D3D11 rAF 低帧率（BUG-0014）仍未定位（非门禁）。跨平台确定性未验证。
- 已知无害观察项：无头退出偶发 `WARNING: N ObjectDB instances were leaked at exit`（BUG-0011，不判失败）。

## 11. Boss 阵容扩展（`ruleset-p3-4`，当前权威）

### 11.1 变更摘要

- **目标**：新增 3 个原创 Boss，让 1-1～3-2 每层 Boss 各不相同。新增 `boss4 腐沼巨蟾`（1-2）、`boss5 霜羽雪鸮`（2-2）、`boss6 熔心炎兽`（3-2）；原 1-1 `boss 泥沼巨像`、2-1 `boss2 霜铃守卫`、3-1 `boss3 熔核暴君` 保留。
- **数据**：`game/data/floors.gd` 的 `boss/bossEncounter/bossForm/bossName` 更新为 6 个独立 Boss（`bossForm` 为 `guardian/apex`）；`Enemies.DEFS/BOSS_IDS/BOSS_NAMES` 扩到 6 Boss；`boss4=50+floor*10`、`boss5=60+floor*14`、`boss6=90+floor*18`，`boss5 fly=true`。
- **招式/AI**：`BossPatterns` 新增 boss4（tongue/bubbles/spawn）、boss5（feathers/gale/dive）、boss6（charge/nova/spawn）各 3 招；`NEW_MOVES` 新增 `boss4: spawn`、`boss5: dive`、`boss6: charge`；`enemy.gd` 新增 `_update_boss4/5/6`、`_spawn_boss_minions`，新 Boss 半血 phase2，`world_view._enemy_frame` 新增攻击状态帧映射。设计见 `docs/adr/0005-p3-a-extra-bosses.md`。
- **资产**：新增 `qa/tools/extend_bosses.mjs` 生成 boss4/5/6 的 32×32 基线帧 0/1；`assets:extend` 扩为 25 组 6 帧；`assets:refine` 生成 HD 覆盖；`assets:rebuild` 已包含 `assets:bosses`；基线/HD 各 **222 张**，25 组 × 6 帧 = 150 帧。
- **版本**：`GAME_VERSION=0.4.1`、`RULESET_VERSION=ruleset-p3-4`、`CONTENT_VERSION=content-p3-3`；快照/摘要/回放结构未变，仍 `snapshot-v3`/`digest-v3`/`replay-v3`；旧 `ruleset-p3-3` 回放退出码 3 拒绝。示例 `qa/replay/example-replay-v3.json` 重录。

### 11.2 实测结果（当前规则版本）

| 检查 | 命令 | 实测 |
|---|---|---|
| 静态配置/契约守卫 | `npm run test:guards` | **132/132 OK**（P3 Boss 守卫扩为 6 Boss × 3 招、18 处 `cdMin`；楼层守卫断言 6 层 Boss 各不相同且含 boss4/5/6；资产守卫 222 张/25 组；`--perf` 第 133 项仍受 web-perf 环境影响，未作为通过项） |
| 运行时 unit | `npm run test:unit` | **64/64**（`P3-BOSS-01` 扩为 6 Boss × 3 招式权重检查；`P3A-FLOORS-01` 断言 6 层 Boss ID 唯一；无新增 unit 条数） |
| 运行时 scene / boss / perf | `npm run test:runtime` | unit **64/64**、scene **11/11**、prop **5/5**、boss **7/7**、perf **3/3**；合计 **90/90**，0 引擎错误。boss 7/7：6 层 boss6 击败→出口→WIN（BOSS-01..06）；2/4 层实际击败 boss4/boss5 并观测 phase2/telegraph（新增 BOSS-07） |
| 500 种子属性 + 生成审计 | `npm run test:prop` | 500 种子 × 6 层 = **3000 层**：`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true；fast-check 500 次抽样 PASS（prop 5/5；生成规则未改，复跑于新内容版本） |
| 回放示例 | `node scripts/cli/replay.mjs qa/replay/example-replay-v3.json` | PASS（seed 42，360 tick，`ruleset-p3-4`，initial `c07ad2ba8489f34e2b924ba88b4f8c8ea09df7276dbc428faee7dabf85fb97f8`，final `cc6fa2fc0ec612b6a08ce78beb5b86319ad03191f2156de61ee2be7708f052d9`，6 checkpoints） |
| 精灵 QA | `npm run qa:sprites` / `qa:hero-art` | 222 张、25 组 × 6 帧 PASS；元数据不符 0、>32 色 0/222、可见色 max=14；`qa:hero-art` 36/36 PASS |
| 小样本仿真 | `npm run test:p3-balance` | 12 局 GreedyBot，0 error（timeout 9 / death 3，均停在 floor1；仅健壮性，不代表人类难度）；报告已按 `ruleset-p3-4` 重生成 |
| Web 构建（最终干净） | `npm run build:web` / `build:web:qa` | 均退出码 0、各 9 个产物；`gitCommit=8598ec4`、`gitDirty=false`；生产 **44,246,226 B**、`bundleSha256=12bd062a56695fed…`；QA **44,246,230 B**、`bundleSha256=8b3f98090de336bb…`；干净构建 `qa:bridge` 13/13（详见 §11.3） |
| QA Bridge | `npm run qa:bridge` | **13/13 PASS**：`getBuildInfo` = `0.4.1/ruleset-p3-4/content-p3-3/digest-v3`、QA 只读冻结 3 方法、生产无 `__TUANZI_QA__`、真实键盘 PLAY/P 暂停 tick 冻结、控制台错误 0 |

### 11.3 最终干净构建与限制

- 最终干净构建（干净工作区，HEAD `8598ec4e2a9a4bbbf12cef9b0c4e74331ddfe16c`，`gitDirty=false`）：
  - 生产 `Web`：9 个产物，**44,246,226 B**，`bundleSha256=12bd062a56695fed60b60058b1c4578790e42779f7da7b90d22ba363d723c999`，`builtAt=2026-12-22T15:59:47.541Z`。
  - QA `WebQA`：9 个产物，**44,246,230 B**，`bundleSha256=8b3f98090de336bb524e21ce9e1c2e73742bf03faf2a61762f4db6eacb737aba`，`builtAt=2026-12-22T15:59:52.434Z`。
  - 干净构建上 `npm run qa:bridge` **13/13 PASS**：`getBuildInfo` = `0.4.1/ruleset-p3-4/content-p3-3/digest-v3`；生产无 Bridge、QA 只读冻结 3 方法、暂停 tick 冻结/恢复、0 控制台错误。
- 本次 Boss 扩展**未重跑** `ci:quick`/`ci:full`、E2E 3 连、`verify_p1` 200 局重验收、真实 D3D11 GPU、WebAudio RMS、稳定 Web 性能门禁；不能把 P3-A 轮结果（§10）或 P3-S 历史结果当作本次复跑。
- 本次已复跑：guards、unit、runtime（含 boss 7/7）、prop、replay、sprites/hero-art、p3-balance、Web 两套构建、Bridge 13/13。未做真人试玩、新 Boss 手感/难度评审、人耳听感、实体手机、GitHub Actions 远端；新 Boss 第二阶段是通用半血增强（冷却/弹数/追加弹幕），无独立第二形态美术/场景。
- 已知无害观察项沿用 §10.3：无头退出偶发 ObjectDB leak 警告（BUG-0011）；`ci:quick` 的 web-perf 环境敏感性见 §10.3，本次未改阈值/未绕过。

---

## 12. GitHub Actions 远端 CI 修复（2026-12-23）

> 本节是 2026-12-23 对 `CI / quick` 远端失败的复盘与修复记录；§11.3 中“未执行 GitHub Actions 远端”的表述由本节更新。数据来自 GitHub Actions 原始 job 日志（run id 见文中）。

- **修复前连续失败（2026-12-22，push/PR 触发的 `CI / quick`）**：
  - run 51009283996（6deff26）：`runtime-unit` 报 `Parse Error: Identifier "Depth" not declared in the current scope` —— 干净检出没有 Godot 全局类缓存。PR #1（d4beac7）在 quick 运行时套件前加 `godot-import` 步。
  - run 51094627674（4553f73）/ 51075523479（2ba8971）/ 51063317774（430acb7）：`web-visual-qa` 以 `TimeoutError: Navigation timeout of 90000 ms exceeded` 失败（`qa/tools/web_visual_qa.mjs` 的 `page.goto(..., waitUntil:'networkidle2')`）。PR #2（2d78029）只把 `web_smoke.mjs` 改成 `waitUntil:'load'`，其余浏览器脚本仍用 `networkidle2`。
  - run 51103366361（f074a4e，修复前最后一次）：`web-visual-qa` 108.6s、`web-char-select` 103.8s、`web-test-x` 94.7s 均 PASS 后，第 16 项 `web-perf` FAIL：`idle 29.3 / play 26.6 / testmode 19.5 fps`（阈值 50；frames=88/81/59，errors=0），`[ci] quick: FAIL steps=16 failed=1`，后 3 步未执行；整 job 8 分 21 秒。
- **根因与修复**：
  1. **等待方式**：`networkidle2` 在 GitHub-hosted 慢 runner 上等不到网络空闲，浏览器回归会卡到 90s 超时或在超时边缘。`qa/tools/env.mjs` 新增 `openGame(page,url,{timeout=120000,warmupMs=5000})`：`waitUntil:'load'` → 等 `canvas` → 等 `index.html` 在 `engine.startGame()` resolve 后移除 `#status` 遮罩（引擎就绪信号）→ `warmupMs`。`web_smoke` / `web_visual_qa` / `web_char_select` / `web_test_x` / `web_perf` / `web_bridge_check`（生产+QA 两处）统一改用 `openGame`，不再使用 `networkidle2`；修复后这些步骤在远端为 12.6–24.5s。
  2. **性能门禁的环境差异**：50fps 绝对阈值取自本机参考环境（Windows + Chrome SwiftShader；§10.3 已记录其波动）。GitHub-hosted `ubuntu-latest` 无 GPU、SwiftShader 软件渲染、CPU 共享，同构建实测只有 19.0–29.3fps。`qa/tools/web_perf.mjs` 仅在 GitHub-hosted（`GITHUB_ACTIONS=true` 且 `RUNNER_ENVIRONMENT=github-hosted`）把帧率阈值降为 advisory：仍强制 `errors===0` 且三模式都采到帧（`frames>0`），帧率照常写 `perf.json`（新增 `gateAdvisory`/`noFrames`/`environment.hostedCi`）；本地仍按 ≥50fps 判 PASS/FAIL、阈值 50 未改；`QA_PERF_ADVISORY=1` 可本地验证 advisory 分支。`qa/tools/config-guards.mjs --perf` 识别 `gateAdvisory`：advisory 下检查 0 错误 + 三模式有帧；本地仍校验 `帧率阈值 ≥50fps`（当前守卫 135/136）。
  3. **web-test-x 偶发按键日志丢失**：一次本机 quick 的 `web-test-x` 中第二次 X 的 `[test]` 日志未出现（应为 2 条只剩 1 条；截图显示测试模式已开启、游戏时间正常），随后单跑 10 次均通过。修复：不再固定 `wait(2500)`/`wait(1500)` 后只数一次日志；改为等待对应 `[test]` 日志出现再截图（X 在测试模式幂等，可重试；两处日志不全仍 exit 1），仍断言标题页 X 与游戏内 X 都生效。
- **验证**：
  - 本机干净 worktree（f074a4e + 本次改动，`npm ci`、`godot-import`）跑 `node scripts/ci/quick.mjs`：`web-test-x` 改后 PASS（13.0s），前 15 项 PASS，第 16 项 `web-perf` 本机实测 `idle 60.0 / play 59.0 / testmode 40.4` FAIL（`gateAdvisory=false`），与 §10.3 的环境敏感一致；把 `web_perf` 临时改回旧 `networkidle2` 流程同样 `60.0 / 58.0 / 30.7` FAIL，说明不是新等待方式造成的回归。随后 `guards --perf` 仅该项失败。另单独复验 `web_bridge_check` **13/13 PASS**、`e2e_playwright --repeat=1` **4/4 + 失败探针 PASS**。
  - **GitHub Actions 远端实跑（成功）**：提交 `4c22637` 的 run **51116913872**（push，2026-12-22T17:00:22Z 触发）quick job **success**，`[ci] quick: PASS steps=19 failed=0`（quick 步 17:01:01Z→17:04:10Z，约 3 分 09 秒；整 job 3 分 46 秒）。步骤耗时：guards 104ms、hero-art 106ms、sprites 76ms、godot-import 8157ms、runtime-unit 1550ms、runtime-scene 1333ms、runtime-boss 1709ms、runtime-perf 1796ms、build-web 3287ms、build-web-qa 3003ms、smoke 1607ms、web-smoke 24481ms、web-visual-qa 22076ms、web-char-select 18541ms、web-test-x 12642ms、web-perf 21931ms、guards-perf 93ms、web-bridge 17159ms、e2e-critical 49077ms。web-perf 输出 `perf gate: PASS ... (advisory: fps recorded only)` 与 `perf advisory below threshold: idle<50, play<50, testmode<50`；`guards-perf` 的 hosted CI 项为 `hosted CI 帧率仅记录（不作绝对门禁）[idle=26.4 play=24.3 testmode=19.0]`，最终 `配置守卫通过：136/136`。
- **限制**：GitHub-hosted CI 不再用 50fps 绝对性能门禁（只要求错误=0 且有帧），性能回归判定仍需在本地参考机或专用硬件 runner 运行 `npm run qa:perf`；`nightly` 本轮未验证（只在 schedule/workflow_dispatch 触发，且 `web_gpu_mobile_qa` 需要真实硬件 GPU，GitHub-hosted ubuntu 上预期不满足，尚未修）。跨平台确定性仍未验证。

---

## 13. P3-B/C/D 完整版实测（v0.5.0 / ruleset-p3-5，2026-12-23）

> 本节是 P3-B/C/D 完成轮的质量记录；§12 是同一时期的 GitHub Actions 修复记录，§11 及以前为历史。数据均来自本机 2026-12-23 脚本实测；Bot 是规则代理，不代表人类通关率。

- **范围**：36 件池道具（8 主动）/24 协同/3 套装/角色初始被动；天使/恶魔交易、炸弹破岩/隐藏门、诅咒/牺牲支付；`Modifiers`/5 契约/6 挑战/3 结局/种子码/每日/档案/历史/解锁/`ExplorerBot`/标题元信息与种子码输入/批量仿真。设计见 `docs/adr/0006-*`、`0007-*`、`0008-*`、`docs/item-catalog.md`，确定性规格见 `docs/determinism.md` §15。
- **版本**：`0.5.0 / ruleset-p3-5 / content-p3-4`；`snapshot-v4 / digest-v4 / replay-v4`；旧 `ruleset-p3-4` 回放由 `replay.gd` 退出码 3 拒绝。
- **本机实测（干净提交 `609e643e6d9d6fa68576682b3c37d6ab23304d5e` 的代码树；本轮后续仅追加本节文档）**：
  - `npm run test:guards`：**135/135**（静态检查，非运行时）。
  - `npm run test:runtime`：unit **75/75**、scene **11/11**、prop **5/5**、boss **7/7**、perf **3/3** = **101/101**，0 引擎错误。unit 新增 `P3B-ITEMS-01/P3B-ACTIVE-01/P3C-DEAL-01/P3C-BOMB-01/P3C-SACRIFICE-01/P3C-CURSE-01/P3D-MOD-01/P3D-ENDING-01/P3D-SEED-01/P3D-META-01/P3D-BOT-01`。
  - `npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true；fast-check 500 runs PASS。
  - `npm run test:smoke`：PASS（测试模式 36 道具/24 协同/3 套装；900 tick）。
  - `npm run qa:sprites`：**234 张 / 25 组 × 6 帧 PASS**；`npm run qa:hero-art`：PASS（36/36）。
  - `node scripts/cli/replay.mjs qa/replay/example-replay-v4.json`：PASS（seed 42/朵朵/ScriptedBot/360 tick/`ruleset-p3-5`；initial `504679e01ae57ae29becc5b1c15d0dd28c7c42f26b3175db76dd01e640e2bed4`，final `00938ae02a4379946e31bba43c409d67f4b80b881c3043fd105709ed59c72001`，6 checkpoints）。
  - `npm run test:p3-balance`：12 局 GreedyBot，**0 error，0 通关 / 1 死亡 / 11 超时**（仅健壮性小样本；不代表人类难度）。
  - `npm run test:p3-sweep`：26 局 ExplorerBot 小矩阵（3 角色 × 5 种子基线 15 + 6 挑战 + 3 契约 + 2 每日；maxTicks **7200**；代码 commit `c497319` 干净工作区）→ **0 通关 / 16 死亡 / 10 超时 / 0 错误**；4 局到达第 2 层，22 局仍在第 1 层；平均楼层 1.15、平均房间 8.38、平均击杀 14.73、平均道具 4.08、套装成形率 3.8%、协同出现率 23.1%、交易 0。原始 JSONL 在 `qa/reports/p3/sweep-raw.jsonl`（忽略，SHA-256 `efd1d1d55f558745d723c00802583f8154b559c391412d1bb81679f45b5d8852`）；报告 `docs/qa/p3-sweep-report.md`，汇总 `p3-sweep-summary.json` / `p3-sweep-runs.csv`。
- **干净 Web 构建（commit `609e643e6d9d6fa68576682b3c37d6ab23304d5e`，`gitDirty=false`）**：
  - 生产 `Web`：9 个产物，**44,458,734 B**，`bundleSha256=faf91b99cdc913246d5f1343939a527256724811c409d61957db19f3319c7b21`，`builtAt=2026-12-22T17:08:33.149Z`。
  - QA `WebQA`：9 个产物，**44,458,770 B**，`bundleSha256=7749aed83fa08517255fcd23d5f525bb3dca417ee227e404b56ba473267f785a`，`builtAt=2026-12-22T17:08:46.484Z`。
  - 干净构建上 `npm run qa:bridge`：**13/13 PASS**；`getBuildInfo` 为 `0.5.0/ruleset-p3-5/content-p3-4/digest-v4`、`snapshot-v4`、`godotVersion=4.7.2.stable.official.ed1daf0bf`；生产构建无 `__TUANZI_QA__`、QA 只读 3 方法冻结、真实键盘开局/暂停 tick 冻结/恢复、控制台错误 0。
- **远端 CI**：§12 记录 `4c22637` 的 run **51116913872** quick **19/19 PASS**（3 分 09 秒，含 `e2e-critical` 4/4 与只读 Bridge）。该提交之后 `c497319` 只增加 sim 结果元数据/加深 sweep、`f02acdb` 为 sweep 报告、`609e643` 为文档；推送后最终提交 **`9e5641f`** 触发 run **51119658884**，quick job **success**（completed 2026-12-22T17:16:15Z；nightly skipped）。本地在本节树（含上述后续代码/文档）复跑了 guards/runtime/prop/smoke/replay/sprites/构建/Bridge。
- **已确认限制（不得写成通过）**：
  - 浏览器 **E2E-09～13**（标题契约/挑战/每日/种子码输入、刷新后历史/档案持久化、清空历史二次确认）**未实现/未执行**；现有远端 `e2e-critical` 是 P1/P2 关键路径，不等于 P3-D 专项 E2E。标题/档案/种子码 UI 只有静态守卫与单元级路径检查，未做真实浏览器点击回归。
  - 部分新协同/被动（stormchain、thornburst、turretlink、frostsoul 等）只有组合断言或静态接线，未逐件独立场景；诅咒房进入支付未做独立场景断言（奖励 unit 覆盖）。
  - 小矩阵/平衡报告均为 Bot 规则代理，小样本且 0 通关；不能得出人类难度、通关率或平衡结论。`ExplorerBot` 未优化复杂 Boss 躲避/资源规划。
  - `nightly` 远端未验证；跨平台确定性未验证；真人试玩/听感/盲测/实体手机未执行。

---

## 14. P3-L 与 P3 质量缺口实测（v0.6.0 / ruleset-p3-6 / content-p3-5，2026-12-23）

> 本节是 P3-L 加厚与 P3 质量缺口的当前权威记录；§13 及以前为历史版本。深层模式、AI 失败分诊、真人试玩/平衡与批量仿真重跑本轮明确未做；v0.5.0 的 sweep/balance 报告保留为历史样本。

- **范围**：
  - **糖糖**：隐藏角色（小男孩，2 红心容器，伤害 2.0，射速 0.50s，移速 162）；专属被动 `bond_candy`「糖纸护符」（进新房间 0.8 秒护盾、移速 +12）；怒气「糖潮回响」；通关任意结局（`wins >= 1`）解锁；标题选角门控，每日/rotate 仍只用 3 个基础角色；新增 12 帧 24×26 像素资产。
  - **宝库房**：`vault` 房型，`VAULT_MIN_FLOOR=2`、`VAULT_CHANCE=0.25`，每层至多 1 间，优先死路且不占 Boss 主干；进入扣 1 钥匙、`vaultPaid` 快照字段，首次发 `boss`+`risk` 池各 1 个基座，重入不再收费/发奖。
  - **雷暴套装**：`storm` = `thunder` + `coil` + `battery`；雷击额外命中 1 个敌人、连锁线圈额外电击 1 个目标；共 4 套装、12 个唯一套件。
  - **凶暴词缀**：`fierce`，min_floor=2、weight=0.8，敌人伤害 +1；房间词缀共 7 种。
  - **质量缺口**：E2E-09～13（每日日期注入/历史、种子码合法/非法、契约/6 常规挑战、档案解锁与刷新持久化、二次确认清空历史、HUD 字段）；独立协同/被动断言；诅咒房进入支付场景；修复 `setFroststar + syn:snowstorm` 同次击杀重复触发霜爆。
- **版本与格式**：`0.6.0 / ruleset-p3-6 / content-p3-5`；`snapshot-v5 / digest-v5 / replay-v5`；`qa/replay/example-replay-v5.json` 已重录并通过（seed 42/朵朵/ScriptedBot/360 tick，final `e33ce5009c2b9f07179fffbef3827650812958e74d9811016fe56f1cba13895f`，6 checkpoints）；旧 v4 回放退出码 3。
- **本机实测**：
  - `npm run test:guards`：**135/135**（静态检查，非运行时）。
  - `npm run test:runtime`：**110/110**（unit 83、scene 12、prop 5、boss 7、perf 3），0 引擎错误。新增 `P3B-ITEMS-02`、`P3B-SYNERGY-02`、`SCENE-12`、`P3L-CHARACTER-01/02`、`P3L-SET-01`、`P3L-AFFIX-01`、`P3L-VAULT-01/02`；`P3B-ITEMS-01`/`P3-SET-01` 更新为 4 套装/12 套件。
  - `npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true；fast-check 500 runs PASS（审计新增宝库死路/每层≤1/不占主干约束）。
  - `npm run test:smoke`：PASS（测试模式 36 道具/24 协同/4 套装；900 tick）。
  - `npm run qa:sprites`：**246 张 / 27 组 × 6 帧 PASS**；`npm run qa:hero-art`：**48/48 PASS**（糖糖剪影与 6 帧互异通过）。
  - `npm run qa:bridge`：**13/13 PASS**（`0.6.0/ruleset-p3-6/content-p3-5/digest-v5/snapshot-v5`；生产无 `__TUANZI_QA__`、QA 只读 3 方法冻结、真实键盘/暂停 tick 冻结、控制台错误 0）。
  - P3-D 专项浏览器 E2E：**5/5 PASS**（`p3d_daily_history`、`p3d_seed_code`、`p3d_contracts_challenges`、`p3d_meta_persistence`、`p3d_hud_readability`；P3-D 用例 repeat=1，关键路径仍默认 3 连）。
- **干净 Web 构建（代码 commit `2f8a700a8c35b6f1b86203eb74381a4bec92889b`，`gitDirty=false`）**：生产 `Web` 9 产物 **44,563,542 B**、`bundleSha256=c9548b786dc32572a98d213635dc768274aedc47773344e58309b81e93d0f21a`（builtAt 2026-12-22T19:01:38.419Z）；QA `WebQA` 9 产物 **44,563,562 B**、`bundleSha256=efb4c5c636dd0c1fe52e3bfda54b97aa9706115aa2226b45a59d7fdb100ac4f2`（builtAt 2026-12-22T19:01:52.612Z）；干净构建上 `qa:bridge` **13/13 PASS**、P3-D E2E **5/5 PASS**。
- **已知限制（不得写成通过）**：
  - 深层/无尽模式、AI 失败分诊、真人试玩、平衡评审、`p3-sweep`/`p3-balance` 重跑本轮未做；现有 v0.5.0 报告只代表历史 Bot 小样本。
  - nightly 远端 CI、跨平台确定性、GPU/音频/实体手机仍未验证；P3-L 后的新规则没有新的平衡结论。
  - E2E 的 P3-D 用例 repeat=1（关键路径仍 3 连）；历史 `example-replay-v4.json` 保留为旧版本拒绝样本。

---

## 15. 主菜单与角色选择拆分（2026-12-23）

- **状态机**：新增 `ST_SELECT`（`SELECT`）。`TITLE` 只画主菜单，不再显示角色选择；`回车/空格` 进入 `SELECT`，再 `回车/空格` 开局；`SELECT` 中 `A/D` 或方向键切换角色，`Esc/Q` 返回主菜单。`TITLE/SELECT` 均不推进逻辑 tick。
- **保留行为**：主菜单仍承载 `1` 契约 / `2` 挑战 / `3` 每日 / `4` 档案 / `5` 种子码、档案清空二次确认和种子码输入；角色选择仍按解锁角色轮换，`糖糖` 未解锁时不出现。
- **实测**：`npm run test:runtime` **110/110**；`npm run test:guards` **135/135**；`npm run qa:bridge` **13/13**（真实键盘：主菜单 → 角色选择 → 开局 → 暂停 tick 冻结）；完整浏览器 E2E **17/17**（critical 4 用例 × 3 连 = 12，P3-D 5 用例 = 5；failure probe PASS）。
- **干净构建（代码 commit `3f83bbeacd1ce3c02a5512e0c227d15db52d0bc0`，`gitDirty=false`）**：生产 `Web` 9 产物 **44,568,614 B**、`bundleSha256=49e2918e10360894075d76a8e3047db6c079db52f304ffd61c6d273796112392`；QA `WebQA` 9 产物 **44,568,634 B**、`bundleSha256=75a78d531128993975b905d85b21640ebdde54447a356b4a4f0aa589d0b391a4`；干净构建上 Bridge 13/13、E2E 17/17。

---

## 16. P4 四阶段改进实测（v0.7.0 / ruleset-p4-1 / content-p4-1 / v6，2026-12-25）

> 本节为当前权威实测；§15 及以前为 P3/历史记录。所有数字来自本机 Windows + Godot 4.7.2 + Node 24.13 + Chrome 156 实测；“未执行”项不写成通过。

### 16.1 完成范围

- **追加（鼠标 UI 与图鉴详细化，2026-12-25）**：新增 `game/systems/ui_layout.gd`（HUD 绘制与输入共用命中矩形）；`Controls` 增加 LIVE 专用鼠标位置/点击计数队列/滚轮（SCRIPT/REPLAY 恒空，不影响确定性）；主菜单 7 个选项 + “开始游戏”全部支持悬停高亮与左键点击；选角页支持点击左右箭头换角色、点击中间角色开始；档案/图鉴改为 3 页签 + 右侧详情面板：道具每页 24 件（48 件分 2 页，彻底修复旧版 3 列×16 行溢出面板）、敌人 19 个（新加中文名/行为说明/Boss 楼层与立绘）、结局三格、解锁条件与进度；设置页支持点击音量条/开关；E2E 新增 `p4_mouse_ui` 并修正 Puppeteer 脚本的点击位置（避免点中主菜单选项）。
- **阶段一（P0 缺陷）**：每日固定全 48 件池（LIVE/CLI/高解锁档案初始摘要一致）；魂心完全吸收不破连击、玻璃心额外半格只在红心受损时生效、死亡判定同时看红心+魂心；`can_pay_half_heart` 至少保留 1 半格；拾魂罐删除 `on_kill` 回魂心；挑战 `startItems` 标记 used；清除 `P3-C 开放结算` 占位文案并让房间提示框自适应宽度；暂停/死亡/胜利 `Q` 文案改为“返回主菜单”；每日/挑战选角页锁定固定角色；限时挑战显示剩余时间；档案页显示解锁条件/进度；HUD 改为两列统计并重排右侧主动槽/小地图。
- **阶段二（可玩性外壳）**：暂停页 `Tab` 切换“构筑/物品栏”（分页 9 件/页，展示全部持有物含初始被动/主动、名称/类型/描述、协同列表、套装进度、魂心规则）；设置页（标题/暂停 `6` 或 `O`：主音量/音乐/音效、屏幕震动、全屏、测试模式开关，`user://settings.json` 原子写入并即时应用，`P4-SETTINGS-01`）；首次运行新手提示（`tutorialT` 纯表现，不阻塞、不进摘要）；鼠标瞄准 + 左键射击（LIVE 专用）与手柄运行时映射（`P4-INPUT-01`）；面包屑/选角/暂停/设置音效；BGM 按 3 章 + Boss 切换和弦与鼓点（`MUSIC_THEMES`/`set_zone`）；中文/ASCII 统一 Fusion Pixel 12px 整数倍字号，关闭抗锯齿/子像素，HUD 文本行距不再重叠。
- **阶段三（内容加厚）**：`RoomLayouts` 房间模板 + `G_ICE=8`/`G_LAVA=9` 章节地形（冰面松手滑行 0.16s、熔岩踩踏扣半格）；6 种敌人新行为（orbiter/phaser/slammer/bomber/shielded/charger，带预警与护盾/弹幕表现）；Boss 二阶段补齐 1-1 并为 6 个 Boss 加入二阶段专属层（新弹幕/冲锋后追加/双环/震地弹幕等）与二阶段光环视觉；12 件新道具（池 48 件/9 主动）+ 6 组协同（30 组）+ 魂织套装（5 套 15 唯一套件）+ 12 个新图标（基线+HD，精灵 258 张）；档案分 3 页图鉴（历史/解锁、道具、敌人与结局）；深层模式（通关解锁，标题 `7` 切换；第 7 层循环 1-1 数据、第 12 层胜利、敌人深层成长，`P4-DEEP-01`）。
- **阶段四（验证与交付）**：GreedyBot/ExplorerBot 增加弹幕与 Boss 预警规避、更多主动使用（仍只用 `bot` 流）；更新 `qa/sim/matrix.json`（maxTicks=18000，覆盖 6 挑战/5 契约/3 每日/3 角色×5 种子=29 局）并重跑 sweep/balance；新增 `docs/qa/playtest-plan.md`（**真人试玩未执行**）；截图归档 `docs/art/screenshots/`；README/package 版本/文档同步。

### 16.2 本机实测

| 检查 | 命令 | 实测 |
|---|---|---|
| 静态守卫 | `npm run test:guards` | **144/144 OK**（P4 修复/外壳/内容/设置/深层 + 鼠标 UI 布局静态检查；非单元测试） |
| 无头运行时 | `npm run test:runtime` | **125/125**：unit **98**、scene **12**、prop **5**、boss **7**、perf **3**，0 引擎错误；新增 `P4-HP-01/02/03`、`P4-HOOK-01`、`P4-CHALLENGE-01`、`P4-DAILY-01`、`P4-SETTINGS-01`、`P4-INPUT-01`、`P4-UI-01`、`P4-ITEMS-01/02`、`P4-SYNERGY-01`、`P4-DEEP-01`、`P4-TERRAIN-01`、`P4-ENEMY-01` |
| 500 种子属性 | `npm run test:prop` | **PASS**：500 种子 × 6 层 = 3000 层，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true，`branchFloors=1434`；fast-check 500 runs PASS |
| 断言冒烟 | `npm run test:smoke` | **PASS**：固定种子 900 tick，测试模式 48 道具/30 协同/5 套装 |
| 示例回放 | `node scripts/cli/replay.mjs qa/replay/example-replay-v6.json` | **PASS**：seed 42/朵朵/ScriptedBot/360 tick/`ruleset-p4-1`；initial `b1339222…`，final `f9bd149c…`，6 checkpoints |
| 精灵/角色 QA | `npm run qa:sprites` / `npm run qa:hero-art` | **258 张**（基线+HD 各 258）、27 组 × 6 帧、48 个池道具图标、HUD 缩放 0 非整数倍 PASS；`qa:hero-art` **48/48 PASS** |
| 浏览器 E2E | `npm run test:e2e` | **18/18 PASS**（critical 4 用例 × 3 连 = 12 + P3-D 6 用例 = 6，repeat=3，失败探针 PASS）；`p3d_daily_history` 的过门寻路按 QA Bridge 只读 `room.grid/player` + BFS 更新，去掉了对随机房型的脆性依赖；新增 `p4_mouse_ui`（鼠标主菜单/档案页签/道具格/翻页/敌人格/关闭/设置/选角箭头/点击角色开始）；`p3d_meta_persistence` 写档等待 1000–1500ms 以覆盖 Web IndexedDB 落盘时序 |
| Web 构建 / Bridge | `npm run build:web` / `build:web:qa` / `npm run qa:bridge` | 鼠标 UI 追加后的干净工作区 commit `b4fb1f8`（`gitDirty=false`）：生产 `Web` 9 产物 **44,870,814 B**、`bundleSha256=9d3f1063284d9d15086e7f1a2af3425c65b402c61a743c813f91e6830beb2503`；QA `WebQA` 9 产物 **44,870,850 B**、`bundleSha256=9d1ea49edf7730c173351e5b1f8ea285fb1c4be4d500ee54e260d208ee4a1dbd`；**13/13 PASS**（`0.7.0/ruleset-p4-1/content-p4-1/digest-v6/snapshot-v6`，生产无 Bridge、QA 只读冻结、暂停 tick 冻结、0 控制台错误）；产物被 gitignore，不入库 |
| 旧 Web 脚本 | `node qa/tools/web_smoke.mjs` / `web_test_x.mjs` / `web_char_select.mjs` | `web_smoke` 0 控制台错误；`web_test_x` 标题/局内两次 X 均出现 `[test]` 日志且 0 错误（测试模式 48 道具/30 协同）；`web_char_select` 0 错误（标题粉色像素区域已适配拆分后的主菜单，选角/回主菜单/重进均通过） |
| 批量仿真 | `npm run test:p3-sweep` | 29 局：0 通关 / 14 死亡 / 15 超时 / 0 错误；平均楼层 1.45、平均房间 12.76、平均击杀 28.86；报告 `docs/qa/p3-sweep-report.md`（干净工作区 commit `eeb06d2`，规则 `ruleset-p4-1`，maxTicks=18000，原始 JSONL SHA-256 `5f78b042…`） |
| 平衡样本 | `npm run test:p3-balance` | 12 局 GreedyBot：0 通关 / 5 死亡 / 7 超时 / 0 错误；`docs/qa/balance-report.md` |

### 16.3 已知限制（不得写成通过）

- **真人试玩未执行**：只有计划与记录模板 `docs/qa/playtest-plan.md`；Bot 样本（29 局/12 局 0 通关）不代表人类难度/通关率/手感；未做真人盲测与人耳听感评审。
- **移动端不支持**：当前只面向桌面键盘/鼠标/手柄；未做虚拟摇杆/触屏按键/实体手机真机；手机竖屏视口仅用于截图检查，不作为可玩性验证。
- **未复跑/未验证**：`verify:p1 --web` 的 200 局历史验收、真实 GPU（D3D11）与 Web 音频 RMS 本轮未重跑（历史结果见 §9/§12，不能当作 P4 复跑结果）；nightly 远端 CI 未验证；跨平台确定性未验证；实体手机/人耳听感/录屏演示未做。
- **观察项**：无头退出偶发 ObjectDB leak WARNING（BUG-0011，不影响退出码）；标题页 headless D3D11 rAF 低帧率（BUG-0014）未定位；`docs/art/presentation/` 的封面/主菜单/选角图是更早的手绘风格设计稿，当前实机截图见 `docs/art/screenshots/`。

---

## 17. P5 视觉升级 M1–M5 实测（2026-12-25，表现层 / 资产 / 输出分辨率，规则与格式不变）

### 17.1 完成范围

- **M1 快速视觉收益**：`ENEMY_SCALE=4.0`、`TEAR_SCALE=4.0`（整数像素缩放，artifact QA 检查全整数）；新增 `game/shaders/post_grade.gdshader`（三章 shadow/mid/high 染色、对比/饱和、暗角、轻颗粒、熔核热浪、濒死/受击红晕；`_setup_post/_update_post` 全屏 ColorRect，仅 WorldView 层、HUD 在上层不受影响）；`SettingsStore.quality`（high/medium/low，持久化 `user://settings.json`、设置页可选/可点击）；`world_view` 危险地形动态（泥泡/冰闪/熔岩脉动/气泡）、章节环境粒子（浮尘/飘雪/余烬）、动态光（熔岩光池/泪弹拖光/角色主色晕，按画质分级）；`Effects._particle_cap` 粒子按画质 150/300/460。2× 地板缓存不再在 GDScript 中逐像素叠加中心暖光/边缘压暗（改由 post 着色器 + `_draw_room_ao` 承担），消除 Web 软渲染下进新房卡顿（`p3d_daily_history` 导航超时回归已修复）。
- **M2 角色/敌人/Boss**：8 个角色朝向各扩至 **12 帧**（0..3 行走 / 4 攻击 / 5 受击 / 6–7 待机呼吸 / 8–9 攻击蓄力 / 10–11 倒地；`HERO_EXTRA` 在 `icon_art.mjs` 基于现有 24×26 调色板确定性派生，`_player_frame` 接入待机/攻击/倒地分支）；角色签名浮游微粒（四角色不同形状）、狂暴/闪现残影、多层护盾气泡；精英改为金冠+宝石绘制；Boss 二阶段暖红染色叠加既有二阶段光环/读招/核心机制；`qa:hero-art` 升级为 96 帧（8 朝向 × 12 帧全互异、24×26、≤32 色、四角透明、剪影差异不变）；`extend_actor_frames.mjs` 生成角色 12 帧基线。
- **M3 场景与材质**：`_draw_room_dressing` 房型地面纹章（Boss/挑战/诅咒/牺牲/天使/恶魔/宝库/宝藏/商店/隐藏/精英，含旋转符文、五芒、羽翼、星环、铜币地毯与遮阳棚）；`_prop_layout/_draw_room_props` 章节道具（泥沼：木箱/骨堆/蘑菇/树根；霜铃：冰晶/霜罐/雪堆/冰晶；熔核：黑曜石/火盆/焦骨/熔岩块，沿墙确定性摆放、带投影/微动效）；`_draw_wall_decor` 墙面挂饰（藤蔓/冰棱/锁链 + Boss/挑战/交易/宝库挂旗）；`_draw_foreground` 顶部前景遮挡层（藤蔓/冰棱/锁链压在角色上层）。
- **M4 VFX/画质/交互**：`Effects` 强化死亡爆裂（双环+中心闪点+按画质 9/13/18 碎片）与拾取火花（16 粒子+光环）；脚步尘土按章节着色（泥尘/霜尘/余烬）；设置页新增画质行（鼠标点击/键盘 ←→ 循环）；`_panel_frame`/图标/阴影/护盾等既有 UI 与场景统一铜金暗色。
- **M5 2× 渲染密度**：项目窗口覆盖 `1920×1080`（`window_width_override`/`window_height_override`，可缩放；逻辑画布仍 960×540，HUD/输入/E2E 坐标不变）；`qa/tools/build_2x_assets.mjs` 从 `sprites_hd` 生成 **`assets/sprites_2x` 306 键**（EPX/Scale2x 2× 像素提升 + 角色/敌人/Boss 外沿左上补光/右下压暗），`SpriteFactory` 在 `RENDER_DENSITY=2` 时加载并提供逻辑 `size_of`/`pixel_size_of`/`density`；`world_view` 的 `_floor_bg`、`_room_shell`、门洞 EPX、`_door_base` 全部按 2× 缓存烘焙（地板/墙 32px 缓存格、2× 细节裂纹/苔藓/水洼/砂砾/砖缝、2× 角石/墙脚），绘制逻辑坐标不变。
- **边界**：所有新增均为表现层/资产/设置，**不改变玩法规则、快照、摘要、回放格式与示例回放**；`Controls` 鼠标逻辑未改；`sprites_2x`/HD/基线索引均已入库。

### 17.2 本机实测

| 检查 | 命令 | 实测 |
|---|---|---|
| 静态守卫 | `npm run test:guards` | **146/146 OK**（新增 P5-M1 与 P5-M2～M5 静态检查：整数缩放/着色器/画质档位/环境粒子/动态光/12 帧/306 资产/2× 包/1920 窗口/场景函数接线） |
| 无头运行时 | `npm run test:runtime` | **125/125**（unit 98、scene 12、prop 5、boss 7、perf 3），0 引擎错误（表现层不影响逻辑/回放） |
| 属性 | `npm run test:prop` | PASS：500 种子 × 6 层 = 3000 层 0 违反 |
| 角色 QA | `npm run qa:hero-art` | **PASS**：96 帧（8 朝向 × 12 帧全互异）、24×26、≤32 色、semi=0、四角透明、剪影差异 >0.10 |
| 精灵 QA | `npm run qa:sprites` | **PASS**：306 张（基线+HD 各 306）；27 组（角色 12 帧 / 敌人 6 帧）；48 个池道具图标；全整数缩放；HUD 缩放 0 非整数 |
| 2× 资产包 | `node qa/tools/build_2x_assets.mjs` | 306 键 → `assets/sprites_2x/sprites.json`；物理尺寸 = HD × 2；角色/敌人/Boss 加边缘补光 |
| 浏览器启动（1920×1080 与 960×540） | 真实 Chromium headless 截图 | 两分辨率均 0 控制台错误；1920×1080 下 2× 角色/Boss/地砖/门洞/道具清晰，1920 截图归档 `docs/art/screenshots/`（标题/选角/新手提示/对局/暂停/设置/档案三页/测试构筑） |
| Web 构建 / Bridge | `npm run build:web` / `build:web:qa` / `qa:bridge` | 干净工作区 commit `7e99a4f`（`gitDirty=false`）：生产 `Web` 9 产物 **45,362,078 B**、`bundleSha256=5bcda8ce43ec96cd6b06d91c85fb001f754eec09b7e6161d8d2cc4285a5570cf`；QA `WebQA` 9 产物 **45,362,082 B**、`bundleSha256=a968c15943b5640c5896a03902974e1824ae2dadd4a45a559049f71637de3391`；`qa:bridge` **13/13 PASS**；`web_smoke`/`web_test_x`/`web_char_select` 0 控制台错误 |
| E2E | `npm run test:e2e` | **18/18 PASS**：critical 4 用例×3 连=12 + P3-D 5 + P4 鼠标 UI 1（`p3d_daily_history` 46.6s、`p4_mouse_ui` 10.2s、失败探针 PASS；repeat=3） |
| smoke / 回放 / 属性 | `test:smoke` / `replay example-v6` / `test:prop` | smoke PASS；回放 PASS（360 tick，final `f9bd149cd33e176f1729611567b310cbd5be0e60c3995e87e02b9ad1423d4551`）；属性 500 种子×6 层=3000 层 0 违反 |

### 17.3 已知限制

- 2× 资产由 EPX/Scale2x + 边缘补光从 HD 合成（非重新手绘全部细节）；角色 12 帧中的 6..11 为确定性派生帧（待机/蓄力/倒地），敌人/Boss 仍为 6 帧。
- 无头/960 视口下 2× 资产按半分辨率采样，极细像素可能与 1920 输出略有差异；原生窗口已设 1920×1080 覆盖且可缩放。
- `verify:p1 --web` 200 局、真实 GPU/音频 RMS、nightly、跨平台确定性、真人试玩、实体手机触控仍按前文口径未执行/未验证。
- M5 仅提升渲染分辨率与表现细节，不改逻辑坐标与 HUD 布局命中矩形；旧 `docs/art/presentation` 设计稿仍为历史素材，不作当前界面依据。

---

## 18. P5-M6 探索式小地图实测（2026-12-26，纯表现层 HUD，规则/状态/版本不变）

### 18.1 用户需求与实现

- **需求**：默认地图偏小；地图增加细节（宝箱房有宝箱图案、每种特殊房间有对应图案）；参考经典地牢射击的探索揭示：开局不显示完整地图，完成一个房间才解锁与它相邻的房间轮廓，营造探索感。
- **实现位置**：新增纯逻辑表现层 `game/systems/minimap_view.gd`（`MinimapView`，只读 `GameState.world.rooms`）；`game/scenes/ui/hud.gd` 重写 `_draw_minimap`、新增 `_draw_map_icon`、升级 `_draw_minimap_legend`。未修改 `GameState` 字段、`DungeonGenerator`、`Digest`、`Replay`、规则/内容常量。
- **尺寸与布局**：小地图面板逻辑 **188×142**（位置 `762,54`，1920×1080 输出为 376×284 物理像素），原来顶部 148×52 上限；房间格 `min(可用宽/列, 可用高/行)`，范围 8–34 逻辑像素（1920 下 16–68 物理像素）；仅以**可见房间**计算包围盒并居中，开局不会泄露整层范围。
- **探索揭示规则**：
  - 已访问（`visited=true`）房间：完整显示（暗色房型底 + 房型色描边 + 高亮图标）。
  - 相邻轮廓：仅当某房间为探索锚点且门连通时，对其邻房显示轮廓。锚点 = `visited && (cleared || type ∈ {start,item,treasure,shop,vault,deal,secret,curse,sacrifice})`。战斗中锁门房（未清 combat/elite/challenge/boss）不算锚点，不提前揭示下一圈。
  - 隐藏房：`hiddenFromMap=true` 且未访问时绝不显示；被 `_reveal_secret_neighbors` / 隐藏门爆破揭示后按普通轮廓显示；访问后完整显示。
  - 起点房开局即锚点：初始只显示起点 + 门连通邻房轮廓；清房/进入安全房后逐圈揭示。
- **房型图标（13 类 + 2 状态）**：`flag` 起点旗、`skull` Boss 骷髅、`chest` 宝藏房宝箱、`pedestal` 道具基座、`coin` 商店金币、`question` 隐藏/未探明问号、`swords` 挑战交叉剑、`eye` 诅咒之眼、`flame` 牺牲火焰、`angel` 天使交易四芒星、`devil` 恶魔交易角头、`key` 宝库钥匙、`crown` 精英王冠；普通战斗未清/进行中 `battle` 圆点、已清 `cleared` 对勾。
- **地图细节**：可见房间间绘制铜色门连廊与门点；未探明格为房型色四角框 + 淡淡的房型图标（普通战斗为问号）；已探索房为暗底亮色图标、已清房右上绿点；当前房金色脉动外框；标题栏 `楼层码 地图` + `已探 N`；暂停-信息页图例升级为 13 项图标格（新增“已清战斗”）。
- **不改状态/确定性**：绘制仅使用既有 `world.rooms` 的 `gx/gy/type/doors/visited/cleared/hiddenFromMap/dealType`，不写回、不消耗 RNG；示例回放/快照/摘要不变，版本仍 `0.7.0 / ruleset-p4-1 / content-p4-1 / snapshot-v6 / digest-v6 / replay-v6`。

### 18.2 实测结果

| 检查 | 命令 | 实测 |
|---|---|---|
| 静态守卫 | `npm run test:guards` | **147/147 PASS**（新增 P5-M6：minimap_view/SAFE_TYPES/is_anchor/hiddenFromMap/图标/188×142 面板/HUD 接线/旧 148×52 代码移除） |
| 运行时 | `npm run test:runtime` | **128/128 PASS**（unit 101、scene 12、prop 5、boss 7、perf 3，0 引擎错误；unit 新增 3 项） |
| 探索单测 | `P5-MAP-01` | PASS：seed 20261222 起点仅显示已访问起点 + 门连通邻房轮廓（5/16 房，已探 1），隐藏房/远处不显示 |
| 轮廓揭示单测 | `P5-MAP-02` | PASS：合成地图中战斗中不提前揭示；清房后宝箱房轮廓出现；隐藏房 `hiddenFromMap=true` 不显示、解锁后显示轮廓；连廊 4 条 |
| 图标与尺寸单测 | `P5-MAP-03` | PASS：14 项图标映射全（含 chest/skull/coin/key/swords/flame/angel/devil/eye/crown/flag/question/cleared/battle）；面板 188×142，3×3 图 cell=34 |
| 实机视觉（1920×1080） | 真实游戏场景截图（seed 20261222） | 开局：仅起点 + 门连通邻房轮廓（`12_map_initial.png` 为 seed 20261222，可见宝藏房宝箱轮廓，已探 1；生产 `04_gameplay.png` seed 2027596 可见上方宝藏房宝箱轮廓与下方诅咒房眼轮廓）；全图强制探索：16 房全部图标/连廊显示，已探 16；暂停图例 13 项图标无溢出；`docs/art/screenshots/12_map_initial.png`、`13_map_full.png`、`05_pause_info.png` 及全部生产截图已重录为 1920×1080 |
| Web 干净构建 | `build:web` / `build:web:qa` | commit `1b06068`（`gitDirty=false`）：生产 `Web` 9 产物 **45,417,334 B**、`bundleSha256=1065d9db5a378759e760aa2c7ded694e587eaa6669fac0737879b2bd2183dda9`；QA `WebQA` **45,417,354 B**、`bundleSha256=08bd1aff262e5fb6d2dbb452b913ed9d53992c6c880311bcf400bb5cc8f44b37`；`qa:bridge` **13/13 PASS** |
| Web E2E | `npm run test:e2e` | **18/18 PASS**（在干净构建 `1b06068` 上复跑：critical 4 用例×3 连=12 + P3-D 5 + P4 鼠标 UI 1；`p3d_daily_history` 53.9s、`p4_mouse_ui` 11.6s、失败探针 PASS） |
| 浏览器启动脚本 | `web_smoke` / `web_test_x` / `web_char_select` | 均在干净构建 8098 服务实测：`web_smoke` 0 控制台错误；`web_test_x` titleOk/playOk 2 项 PASS、errors 0；`web_char_select` 返回标题/可重选 PASS、0 错误 |
| smoke / 回放 / 属性 | `test:smoke` / `replay example-v6` / `test:prop` | 逻辑未改；沿用并复核通过（smoke PASS、回放 final `f9bd149c…`、prop 500 种子×6 层 0 违反） |

### 18.3 说明与未验证

- 图标为 HUD 矢量像素绘制（非新增 PNG 精灵），不改变精灵总数（306）与资产包。
- 隐藏房在被相邻房揭示 `hiddenFromMap=false` 后才会显示轮廓；若该相邻房正在战斗中，则需清房后才显示轮廓（符合“完成房间解锁相邻轮廓”）。
- 未执行项沿用前文口径：真人试玩、实体手机触控、真实 GPU 帧率/音频 RMS、`verify:p1 --web`、nightly、跨平台确定性。小地图每次绘制重建小型可见集合/排序（≤ 整层房数），无头/SwiftShader E2E 已通过，但未做真实低端机帧率专项测试。

## 19. P6 玩法/体验改进（v0.8.2 / ruleset-p6-3 / content-p6-3 / snapshot-v6 / digest-v6 / replay-v6，2026-12-27）

### 19.1 完成内容

- 池道具 48→80（24 新被动 + 8 新主动；17 主动/63 被动），新图标 32 张（基线+HD+2×），资产索引 306→338；每局按种子抽 36 件本局池。
- 新机制（暴击/减速/灼烧/散布/金币增伤/低血增伤/炸弹强化/掉落加成等）、6 新协同（36）、1 新套装「爆破专家」（6 套/18 唯一套件）、8 新主动。
- 交易概率表现挂钩、恶魔不再永久清零天使、Boss 清场掷出类型；魂心增加精英/清房/天使/魂花/魂笼魂棱镜来源；恶魔池独立权重；敌人逐层成长、第 3 章伤害 +半格、深层加强；角色/怒气/聚宝盆重做；商店 5 金币刷新；HUD 左侧属性与交易概率面板、暂停属性面板+机制手册、标题/选角/图鉴信息透明；测试模式不写档；新锁定道具 3 件与 8 条解锁提示。
- **P6.1 试玩反馈修复**：取消连击/评级/连击奖励；32 件数值型被动可重复抽取并叠层（`itemStacks`；特殊/主动/唯一不叠加；无候选才余烬）；门洞 36px 通行走廊；满心提示每次靠近一次；战斗房怪物头像图标与 15 项图例；牺牲房靠近提示；HUD 伤害显示改为实时单发伤害。
- **P6.2 数值真实性审计**：修复贪心偶像金币掉落 +8%（此前未接线）；HUD/暂停射速/多重/DPS 纳入狂暴/超速/暴食/疾风糖/超新星/恐龙动态并复用 `fire_tear` 同一公式；商店按当前折扣刷新未购价格（进店/购得幸运道具后）；校准超频/贪吃鬼/壁垒/爆破专家/火药桶/冰上芭蕾/锐牙/利爪/暴击本能/魂织/魂棱镜描述；交易概率面板=公式=掷出阈值。

### 19.2 最终实测（0.8.2，干净工作区 `e475630`）

| 项 | 结果 |
|---|---|
| `npm run test:guards` | **140/140 PASS**（静态源码/配置/资产检查） |
| `npm run test:runtime` | **137/137 PASS**：unit 110 / scene 12 / prop 5 / boss 7 / perf 3，0 引擎错误；新增 `P6-DOOR-01`、`P6-AUDIT-01/02/03` |
| `npm run test:prop` | **PASS**：500 种子×6 层=3000 层 0 违反，fast-check 500 runs |
| `npm run test:smoke` | **PASS**（80 道具/36 协同/6 套装） |
| `example-replay-v6.json` | 重录并回放 **PASS**（`ruleset-p6-3/content-p6-3`，final `7b946a3dc9d40a76b01a874272bf383be4e94f20bcfa1019799bed0bc78485ec`，6 checkpoints） |
| `npm run qa:sprites` / `qa:hero-art` | **PASS**：338 张（基线/HD/2× 各 338），0/338 超 32 色，27 组帧序列；hero-art 96/96 |
| `npm run build:web` / `build:web:qa` | **PASS**（生产 45,657,390 B / `0e9c4b64…`；QA 45,657,394 B / `41737a58…`） |
| `npm run qa:bridge` | **13/13 PASS**（`0.8.2/ruleset-p6-3/content-p6-3/digest-v6/snapshot-v6`） |
| `npm run test:e2e` | **18/18 PASS**（critical 4 用例×3 连 + P3-D 5 用例 + `p4_mouse_ui`） |
| `npm run test:p3-balance` | 12 局 0 错误：0 通关 / 5 死亡 / 7 超时（GreedyBot） |
| `npm run test:p3-sweep` | 29 局 0 错误：0 通关 / 12 死亡 / 17 超时（ExplorerBot） |

### 19.3 限制与未验证

- **未重跑**：1920×1080 截图重拍（`docs/art/screenshots/` 仍为 P5 时点）、`verify:p1 --web`、`ci:quick/ci:full`、nightly、真实 GPU/音频、浏览器附加脚本（`web_smoke`/`web_visual_qa`/`web_char_select`/`web_test_x`/`qa:perf`）、跨平台确定性。
- **未执行**：正式真人试玩计划（`docs/qa/playtest-plan.md` 仍为计划/模板；本轮仅收到一轮试玩反馈并完成 P6.1/P6.2 修复）、实体手机真机。
- Bot 为确定性规则代理，不代表人类通关率/难度/手感；P6 数值为代码推算 + Bot/属性测试结果，需真人反馈继续调。
- 未纳入项（基础闪避、敌人寻路、标签式协同、新角色/真结局/每日榜）见 `docs/p6-gameplay-improvement-plan.md`。

## 20. P6.3 真隐藏房与炸弹玩法扩展（v0.8.3 / ruleset-p6-4 / content-p6-4 / snapshot-v6 / digest-v6 / replay-v6，2026-12-27）

### 20.1 完成内容

- **真隐藏房**：隐藏房开局不连门、不可进入且 `hiddenFromMap=true`；生成器为每个相邻普通锚点记录可爆破 `entries`（锚点、方向、锚点门格、隐藏房对向门格）。清完锚点后小地图只显示裂纹线索 `crack`（未访问、`clue=true`），世界内墙面绘制裂纹并在 48px 内提示“用炸弹（B）炸开隐藏门”；炸弹命中任一裂纹门格才打开双向门、清裂纹，地图转为普通 `?` 轮廓。
- **5 件炸弹道具（池道具 80→85；17 主动 + 68 被动；图标键 338→343）**：
  - `tossglove` 抛投手套：炸弹沿瞄准方向投掷（最远 84px，撞墙/岩石停下），落点圆环与实际落点一致。
  - `minerhelmet` 矿工帽：每块被炸岩石独立掉落资源（35% 金币 / 8% 炸弹 / 6% 钥匙 / 5% 红心）；炸弹可直接炸开半径 +1 格内宝箱并取得道具。
  - `thermite` 热熔粉：爆炸固化范围内泥沼/冰面/熔岩为地板，留下 2.5 秒灼烧区（每 0.25 秒约 2 DPS 并减速）。
  - `shockfuse` 震荡引信：爆炸眩晕敌人 1.2 秒（Boss 0.6 秒），打断蓄力/冲锋/砸地预警并清空护盾层；眩晕期间敌人不行动。
  - `clusterfuse` 集束雷管：爆炸射出 6 发 60% 当前单发伤害的破片泪弹，并将半径 +1 格内其他炸弹引信压到 0.08 秒连锁引爆。
- **生成审计与测试**：`cli_runner` 连通性豁免未开启隐藏房并校验 `entries`（锚点/方向/门格/初始无门）；`MinimapView` 输出裂纹线索；运行时新增 `P6-BOMB-01/02/03`，更新 `P3A-SECRET-01`/`P3C-BOMB-01`/`P5-MAP-02/03` 与道具/资产计数；配置守卫更新到 85 道具 / 343 资产且通过。

### 20.2 最终实测（0.8.3，干净工作区 `5c9dcb6`）

| 项 | 结果 |
|---|---|
| `npm run test:guards` | **140/140 PASS** |
| `npm run test:runtime` | **140/140 PASS**：unit 113 / scene 12 / prop 5 / boss 7 / perf 3，0 引擎错误；新增 `P6-BOMB-01/02/03` |
| `npm run test:prop` | **PASS**：500 种子×6 层=3000 层 0 违反，fast-check 500 runs |
| `npm run test:smoke` | **PASS**（85 道具/36 协同/6 套装） |
| `example-replay-v6.json` | 重录并回放 **PASS**（`ruleset-p6-4/content-p6-4`，initial `aeada42e…`，final `a4cd78cc3c2d554f6e240e33aec959e63d00d3843b571ba200c526420b72084b`，6 checkpoints，result=timeout） |
| `npm run qa:sprites` / `qa:hero-art` | **PASS**：343 张（基线/HD/2× 各 343），0/343 超 32 色，27 组帧序列；hero-art 96/96 |
| `npm run build:web` / `build:web:qa` | **PASS**（生产 45,732,494 B / `a9cf09f09cb224c4a364ae72038120f4939221d180c658ba84786523b3ba51cd`；QA 45,732,498 B / `af3999a1112de287f956bede456e752b05c67f01f29b92f5b64b1452d02f9f24`） |
| `npm run qa:bridge` | **13/13 PASS**（`0.8.3/ruleset-p6-4/content-p6-4/digest-v6/snapshot-v6`） |
| `npm run test:e2e` | **18/18 PASS**（critical 4 用例×3 连 + P3-D 5 用例 + `p4_mouse_ui`） |
| `npm run test:p3-balance` | 12 局 0 错误：0 通关 / 7 死亡 / 5 超时（GreedyBot） |
| `npm run test:p3-sweep` | 29 局 0 错误：0 通关 / 11 死亡 / 18 超时（ExplorerBot，生成时工作区因已更新 balance 报告而有改动） |

### 20.3 限制与未验证

- 沿用既有口径：**未重跑** 1920×1080 截图重拍、`verify:p1 --web`、`ci:quick/ci:full`、nightly、真实 GPU/音频、浏览器附加脚本（`web_smoke`/`web_visual_qa`/`web_char_select`/`web_test_x`/`qa:perf`）、跨平台确定性；**未执行** 正式真人试玩与实体手机真机。
- 隐藏房裂纹线索仅在小地图与墙面表现层呈现；隐藏房开启后只影响房间连通与既有奖励，不改变快照/摘要/回放字段，因此示例回放重录主要因版本号与生成/道具池内容变化。
- 5 件炸弹道具为 `ruleset-p6-4` 新内容，Bot 代理样本不代表人类强度或手感；仍需真人试玩反馈调平衡。
