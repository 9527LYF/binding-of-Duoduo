# 质量报告（P1 确定性核心 / 回放 / 无头仿真 / QA Bridge）

> 报告日期：2026-12-22 ｜ 阶段：P1 ｜ 结论：**P1 确定性核心、回放、无头仿真、失败现场包与只读 QA Bridge 已实现并在本机实测；P0 静态守卫/资产/Web 回归复跑通过；单元测试、属性测试、CI 与性能门禁属 P2，尚未实现，性能未测。**

## 1. 被测对象与环境

| 项 | 值 |
|---|---|
| 仓库 | `binding-of-Duoduo`（P1 累计提交见 git 历史；本报告不绑定短提交哈希） |
| 工程 | Godot 4.7.2 工程 `game/`，游戏版本 `0.2.0`，规则版本 `ruleset-p1-2`，内容版本 `content-p1-1` |
| Web 预设 | `Web` → `game/build/web/index.html`（`custom_features=""`，无 QA Bridge）；`WebQA` → `game/build/web-qa/index.html`（`custom_features="qa"`） |
| 操作系统 | Windows（win32，32 逻辑核） |
| Node.js / npm | v24.13.0 / 11.6.2（`engines: >=24 <25`） |
| Godot | `4.7.2.stable.official.ed1daf0bf` |
| 导出模板 | `4.7.2.stable`，`web_nothreads_release.zip` |
| 浏览器 | Chrome `156.0.8078.80`（puppeteer-core `25.6.0`，`headless: true`，`--use-gl=angle --use-angle=swiftshader --enable-webgl`） |
| 视口 | 桌面 960×540；`web_visual_qa` 另有 375×667 手机视口 |

> 说明：`verify_p1 --web` 本轮 **18/18** 通过（`buildId=cf4dc83-dirty`，复核于 2026-12-22），覆盖新增 `P1-REG-01` Boss 贴墙回归。P1 验收期间发现并修复 BUG-0012（Boss 击退进墙后卡死、无法命中），规则版本升至 `ruleset-p1-2`，示例回放已重录；本表两套 Web 构建均为修复后产物。随后完成四轮纯表现打磨：手感包 P0（音频分层重做 + 射击/命中/死亡/墙面反馈 + Boss 血条残影与 HUD 脉冲）、房间节奏/Boss 演出/标题重做（进房生成环、清房横幅、Boss 入场/阶段/击破、拾取飞入 HUD、标题场景背景与壁灯）、美术样板（HUD 石质/铜边外框与资源底板、按楼层主题烘焙的地面裂纹/苔藓/水洼、墙脚软阴影、顶墙壁灯与火焰光池、Boss 房地面法阵）、以及界面与角色体验收尾（暂停/死亡/通关/楼层面板统一外框、紧凑道具栏、小地图底板、怒气满提示与光晕、角色主色准星/弹道/枪口光、受击/倒地动画、主动道具就绪脉冲）。用户试玩反馈 Web 端无声后定位并修复 BUG-0013：原增益过低，且 Godot 4.7.2 单线程 Web 导出在存在额外总线/总线效果时 AudioWorklet 输出恒为 0；现改为单 Master 总线、整体重新增益并让 BGM 音符交叠（见 §5.6）。全部不改规则，`RULESET_VERSION` 仍为 `ruleset-p1-2`，核心摘要 `6437133abd88f976` / `20e77f5672777ca6` 与改动前一致，详见 §5.4/§5.6/§5.7/§5.8。本机 Godot 编辑器版无头进程启动/退出单次约 4–9 秒（空工程 0.15 秒，原因未定位），因此 P1 验收的 200 局同进程仿真与 200 次独立新进程基线耗时较长；这是测试环境启动开销，不是游戏逻辑耗时，未据此给出性能结论。

## 2. 结果汇总

| 检查 | 命令 | 结果 |
|---|---|---|
| 静态配置守卫 | `npm run test:guards` | **110 OK / 0 FAIL**（`配置守卫通过：110/110`，退出码 0；其中 P1 新增 24 项） |
| 角色 HD 像素 QA | `npm run qa:hero-art` | PASS，退出码 0（P1 未改资产，复跑通过） |
| 精灵与 HUD 像素 QA | `npm run qa:sprites` | 退出码 0（P1 未改资产，复跑通过） |
| 无头 `--smoke`（断言版） | `godot --headless --path game -- --smoke` | 退出码 0，`smoke: PASS`；无 `SCRIPT ERROR/ERROR`（输出见 §3.1） |
| 生产 Web 构建 | `GODOT_BIN=... npm run build:web` | 退出码 0；9 个产物，43,618,230 字节；`bundleSha256=1d18643f07845baa82073307243da4532a840faf1175de595516e4fe09685be4`；`qaBuild=false`（`builtAt=2026-12-22T06:50:26.254Z`，含全部表现层改动） |
| QA Web 构建 | `GODOT_BIN=... npm run build:web:qa` | 退出码 0；9 个产物，43,618,234 字节；`bundleSha256=3d40d188a13e5829812820e33115409a4cd01f492bd874c6dc17c025b8498266`；`qaBuild=true`（`builtAt=2026-12-22T06:50:45.094Z`，含全部表现层改动） |
| P1 验收汇总 | `node scripts/cli/verify_p1.mjs --web` | **18/18 通过**，退出码 0；结果见 `qa/reports/p1/verify-summary.json`、§3.2 与 §3.5；新增 `P1-REG-01` Boss 贴墙回归（§3.7） |
| QA Bridge 浏览器验收 | `npm run qa:bridge`（或 verify 内执行） | **PASS（13/13）**：生产构建无 `__TUANZI_QA__`（加载后与开始游戏后）、QA 构建本地启用只读冻结 Bridge、`getBuildInfo`/`getState` 字段正确、真实键盘 Enter 进入 PLAY、P 暂停后 tick 冻结（123→123）且恢复后继续增长（123→131）、0 控制台错误；`verify_p1 --web` 与最终构建上的 `npm run qa:bridge` 均通过 |
| P0 浏览器回归（Web 冒烟/五态视觉/角色选择/X 模式） | `web_smoke.mjs` / `web_visual_qa.mjs` / `web_char_select.mjs` / `web_test_x.mjs` | 全部通过（4 个脚本退出码 0，0 控制台/页面/请求错误；详见 §5.2） |
| 生成审计 | `node scripts/cli/sim.mjs --audit=generation --seeds=1-40` | 40 种子 / 120 层；分支追加 49 层，未 finalize 追加房 83 个；15×9 房间 16 间；`violations=0` |
| 单元/属性/场景测试、CI、性能门禁 | — | **未实现 / 未测**（P2，见 §6） |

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

## 4. 静态守卫明细（110 项）

- P0 组（86 项）：数据集合与常量、深潜系统接线、玩法机制静态断言、资产覆盖包与重画、去 IP 文本/文件名/索引键、README 致敬句唯一、Fusion Pixel 字体与许可、必需文档/入口。
- P1 新增 24 项（见 `docs/determinism.md` §11）：随机流命名/清零/白名单、显式种子开局与逻辑 ID、`roll_item` 保真、Controls 三模式与 Input Map 21 动作、固定 60Hz tick 累积器、Config 版本常量、Digest 规范化/排除字段、关键事件信号、replay-v1 schema 与示例合法性、CLI/回放/失败包/Bot 文件、失败包六文件、Bot 实现与未实现声明、版本退出码 3/首错定位、Web/WebQA 预设隔离、QA Bridge 双保险与只读冻结、构建/服务入口、P1 文档与脚本存在。
- 重要口径：静态守卫只是源码/契约检查，**不是单元测试**，不能证明玩法规则正确；玩法正确性证据来自运行时验收、回放与生成审计。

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
- 未做/未验证：**4–6 帧角色/敌人行走与攻击序列帧精灵未实现**（仍需 2 帧精灵 + 程序化挤压/后坐/脚步尘土）；道具/宝箱/敌人独立高光贴图、墙体材质重绘、真实 GPU 观感与移动端表现未验证。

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
- 未验证：真实 GPU/移动端观感、人耳听感与盲测、完整流程的暂停/死亡/通关实机按键走查（页面由探针直接置状态截图，键位路径由现有脚本覆盖 Enter/P 暂停/Q 返回与 X 测试模式）；4–6 帧序列帧动画仍未实现。

## 6. 未测 / 未实现 / 已知限制（不得写成已验证）

| 项 | 状态 |
|---|---|
| 运行时单元测试（GdUnit4/GUT） | 尚未引入，0 条（P2） |
| 属性测试（500 种子）、场景测试 | 尚未实现（P2）；P1 仅有 40 种子生成审计与 P1 验收脚本 |
| Playwright E2E、关键路径用例化、失败 trace.zip | 未实现（P2）；当前为 P0 浏览器脚本 + `web_bridge_check.mjs` |
| GitHub Actions CI / Nightly | 未配置（P2） |
| 性能基线（逻辑/Web）与门禁 | 未采集/未实现（P2）；§5.2 的 `web_perf.mjs` 仅为本机 SwiftShader 烟测，不是性能基线或门禁 |
| 契约/挑战/每日/种子码输入/局外解锁/3 结局/交易/商店 3 格/`ExplorerBot` | P3 范围，未实现；CLI 非空参数明确退出 2 |
| 游戏内手存最近一局回放入口/热键 | 未实现；仅 CLI `--record-dir` 录制（发布构建不自动写回放） |
| 跨机器/跨平台（Linux/macOS）确定性 | 未验证；回放版本头部绑定 `godotVersion` 并以退出码 3 拒绝不同版本 |
| 非 localhost 的 QA Web 部署禁用 Bridge | 代码路径存在（`location.hostname` 检查）但本轮只实测 localhost；生产构建无 Bridge 已实测 |
| Web E2E 失败包 `trace.zip`、`perf.json` | 未实现（P1 仅 CLI 完整六件 + Web Bridge 截图/日志包） |
| `record_demo.mjs` 录屏、`fetch_web_template.mjs` 下载模板 | 本轮未执行 |
| `web_perf.mjs` | 本机 headless Chrome + SwiftShader 烟测已执行（§5.2），非真实 GPU 性能基线；未纳入门禁 |
| 手感包人工听感/盲测/录屏对比 | 未执行；Web 端仅用浏览器输出端 analyser 测到非零音乐/射击 RMS（§5.6），未经人耳听感评审；临时探针截图人工目视仅覆盖画面 |
| 4–6 帧角色/敌人序列帧动画 | 未实现；当前仍为 2 帧精灵 + 程序化挤压/后坐/脚步尘土（§5.7） |
| ObjectDB 退出警告 BUG-0011 | 观察项，偶发 WARNING（本轮无头 CLI 实测出现 12/18/21/25/27 个 `AudioStreamWAV`/`AudioStreamPlaybackWAV` 实例；`--smoke` 本轮也出现 18 个）；退出码仍 0，未影响验收；原因未定位 |
| Godot 编辑器版无头进程启动偏慢 | 观察项：本机单次 4–9 秒；已改用轻量 `cli/cli_main.tscn` 跳过 WorldView/HUD，但基础启动仍慢；原因未定位，不影响逻辑计时 |
| Boss 贴墙回归覆盖范围 | 仅覆盖 Boss 房左墙 + 人为异常进墙的定向场景；未覆盖全部 Boss、全部地形与完整 Boss 战 E2E（P2 场景测试） |

## 7. 结论与下一步

- P1 目标「同一构建 + 同种子 + 同初始配置 + 同输入脚本 → 同一逻辑状态」已在本机通过可重复实测：命名流 RNG + Controls 输入抽象 + 固定 60Hz tick + 规范化快照/摘要 + 回放/变异/失败包 + 无头仿真 + 只读 QA Bridge 全部落地，并有 `verify_p1.mjs --web` 统一验收入口与真实输出记录。P1 验收期间发现并修复 BUG-0012（Boss 击退进墙后卡死、无法命中），新增 `P1-REG-01` 定向回归；规则版本升至 `ruleset-p1-2`，旧回放按版本检查退出 3。
- **未完成/不得宣称**：P2 的单元/属性/场景/E2E/CI/性能门禁全部未做；P3 的玩法扩容未做；跨平台确定性、真实 GPU 性能、通关率/难度结论均未测。
- 下一步：按规划进入 P2-1（先验证 GdUnit4/GUT 与 Godot 4.7.2 兼容性）并补齐 `docs/qa/test-cases.md` 中 P2 用例；P3 前先修 BUG-0005 生成器管线与 BUG-0004 发牌池（作为规则单测/属性测试的首批目标）。
