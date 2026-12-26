# 测试用例与自动化检查清单

> 更新：2026-12-23（P3-B/C/D 完成，P3 完整版）。状态：✅ 实测通过；⚠️ 仅作观察/辅助或仅静态检查；❌ 本轮未执行或需人工（部分旧行保留历史口径）。
> 当前版本为 `0.5.0` / `ruleset-p3-5` / `content-p3-4` / `snapshot-v4` / `digest-v4` / `replay-v4`；P1/P2/P3-S/P3-A/Boss 历史段落中的摘要是当轮实测记录。
> 实测环境与数字详见 `docs/qa/quality-report.md`（§13 为 P3 完整版；§12 为远端 CI 修复）与 `docs/determinism.md` §15。

## A. 静态守卫与资产检查（P0 延续 + P1/P2 扩展）

| ID | 检查项 | 入口 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-GUARD-001 | 配置守卫全量（P0 数据/常量/资产/去 IP/字体/文档 + P1 RNG/Input/tick/摘要/回放/失败包/WebQA + P2 6 帧覆盖与播放接线/--perf + P3-S/P3-A/P3-A+ + **P3-B/C/D 36 道具/24 协同/3 套装/交易/爆破/契约/挑战/结局/档案/ExplorerBot/UI**） | `npm run test:guards` | 全部 OK，退出码 0 | ✅ 135/135 通过（静态检查，非单元测试）；`--perf` 环境项见质量报告 §13 |
| TC-GUARD-002 | `--perf` 指向不存在文件时失败 | `node qa/tools/config-guards.mjs --perf <missing>` | 报「文件不存在」并退出 1 | ✅ 退出 1，输出 `文件不存在` |
| TC-GUARD-003 | 去 IP 负向校验 | 临时注入黑名单词后运行守卫 | 旧 IP 命中检查 FAIL | ✅ 临时探针文件使公开文本去 IP 检查 FAIL、退出 1；探针已删除，未提交 |
| TC-GUARD-004 | `math_random`/`seed_run` 清零与业务直接随机调用清零 | `npm run test:guards` | 命中 0；仅 `rng.gd` 可用 `RandomNumberGenerator` | ✅ 0 / 0 |
| TC-GUARD-005 | 玩法代码直接 `Input.is_action_*` 清零 | 守卫规则 | 仅 `autoload/controls.gd` 白名单 | ✅ 0 |
| TC-GUARD-006 | `presentation` 流白名单 | 守卫规则 | 仅 `rng.gd/audio_director.gd/game_state.gd/effects.gd` 出现字面量 | ✅ |
| TC-ART-001 | 角色 HD 精灵 QA（6 帧） | `npm run qa:hero-art` | PASS，36/36（3 角色 × 2 朝向 × 6 帧） | ✅ 36/36：24×26、色数 ≤14、semi=0、四角透明、剪影差异 0.192/0.268/0.296、每组 6 帧互异 |
| TC-ART-002 | 精灵 **234 张**（含 36 个池道具图标与 6 Boss）/ **25 组** 6 帧 / HUD 缩放 QA | `npm run qa:sprites` | 退出码 0，6 帧覆盖 PASS | ✅ 234 张、>32 色 0/234、HUD 非整数缩放失败 0、25 组 × 6 帧 PASS、退出 0 |
| TC-ART-003 | 6 帧扩展/重画/精修/导入流水线可重跑 | `npm run assets:rebuild` | 退出 0，产物与索引一致 | ✅ extend +24 角色帧 / +64 敌人帧；icons P3-B 新增 12（池道具图标共 36）；redraw 84 键；refine 234（219 变化）；`godot --import` PASS |
| TC-ART-004 | 种子预览脚本 | `hero_seed.mjs`、`seed_preview.mjs` | 退出码 0 | ✅（P0 实测，P1/P2 未改脚本） |
| TC-ART-005 | 6 帧序列帧播放接线与状态映射 | `npm run test:unit`/`qa:sprites`/守卫 | 行走 0..3 / 攻击 4 / 受击 5 接线存在 | ✅ `world_view.gd _enemy_frame/_player_frame` + 守卫 + 真实截图目视（见质量报告 §8） |

## B. 构建与运行入口

| ID | 检查项 | 入口 / 前置 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-BUILD-001 | 依赖安装 | `npm ci` | 退出码 0（含 puppeteer-core、playwright-core、fast-check） | ✅ `npm install` 更新 lock；`ci:quick/full` 可运行 |
| TC-BUILD-002 | 生产 Web 构建 | `npm run build:web` | 退出 0，产出 9 文件与 `build-info.json`（`qaBuild=false`） | ✅ 详见质量报告；资源新增后需 `assets:rebuild`（含 `--import`） |
| TC-BUILD-003 | QA Web 构建 | `npm run build:web:qa` | 退出 0，产出 `game/build/web-qa`（`qaBuild=true`、`preset=WebQA`） | ✅ |
| TC-BUILD-004 | 生产构建无 QA 特性 / QA 构建含 `custom_features="qa"` | 守卫 + `web_bridge_check.mjs` | 生产页面无 `__TUANZI_QA__`；QA 页面本地可用 | ✅ |
| TC-BUILD-005 | 版本/模板/预设不匹配负向 | 非 4.7.2 或空模板目录 | 清晰报错并退出 1 | ⏳ 代码审阅通过，未执行负向实验 |
| TC-RUN-001 | 无头 `--smoke` 断言冒烟 | `npm run test:smoke` / `godot --headless --path game -- --smoke` | 退出 0，`smoke: PASS`，失败退出 1 | ✅ 退出 0，`parts=320` |
| TC-RUN-002 | 本地静态服务 | `npm run serve:web` / `node game/web/serve.mjs [端口] [--dir=...]` | 可指定目录与临时端口 | ✅ |
| TC-RUN-003 | 参数/未实现选项负向 | `sim.mjs --bot=explorer` / `--contracts=x` / `--challenge=x` | 明确报错并退出 2，不假装支持 | ✅（P3-B～D 契约/挑战功能仍未实现） |
| TC-RUN-004 | 新资产导入 | `npm run assets:import` | 退出 0，生成 `.import` 且无引擎错误 | ✅ 新 6 帧 PNG 导入后可被运行时加载 |

## C. 浏览器与设备自动化（Chrome + SwiftShader / 真实 D3D11）

| ID | 检查项 | 入口 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-WEB-001 | `CHROME_PATH` 缺失负向 | 清除变量后运行 `web_smoke.mjs` | 清晰中文错误，退出码 1 | ✅（P0 实测，脚本逻辑未变） |
| TC-WEB-002 | Web 冒烟：加载/截图/回车开局/移动/射击 | `web_smoke.mjs` | 0 错误，3 张截图非空，开局后画面变化 | ✅ 退出 0；0 错误；详见质量报告 §8 |
| TC-WEB-003 | 五态视觉回归 + 手机视口 | `web_visual_qa.mjs` | PASS，6 张截图 >1000B，0 错误 | ✅ |
| TC-WEB-004 | 标题页角色选择回归 | `web_char_select.mjs` | 标题变体、可返回重选，0 错误 | ✅ 判据已改为标题区粉色像素计数（场景背景+动画标题后原字节阈值失效） |
| TC-WEB-005 | `X` 测试模式诊断 | `web_test_x.mjs` | 画面变化，2 条 `[test]` 日志，0 错误 | ✅ |
| TC-WEB-006 | 帧率采样 + 基线 JSON + 阈值门禁 | `web_perf.mjs` → `qa/reports/web_perf/perf.json`；`config-guards.mjs --perf` | 输出环境指纹与三模式 fps，阈值 50fps | ✅ 门禁通过（本机数据见质量报告 §8） |
| TC-WEB-007 | QA Bridge 验收 | `npm run qa:bridge` | 13 项全 OK：生产无 Bridge、QA 本地只读冻结、版本字段、真实键盘开局、暂停 tick 冻结/恢复、0 错误 | ✅ 13/13（verify 与最终构建复跑） |
| TC-WEB-008 | 真实 GPU + 移动视口 QA | `npm run qa:gpu-mobile` | 硬件 GPU（非 SwiftShader）、桌面/移动截图、游玩 fps≥50、0 错误 | ✅ ANGLE D3D11 NVIDIA GeForce RTX 4060 Laptop GPU；playFps 60.4；375×667 触屏视口截图；0 错误 |
| TC-WEB-009 | WebAudio 输出端音频自动化 | `npm run qa:audio` | 点击后 Enter 与纯键盘 Enter 两条路径：音乐/射击 RMS 非零、无静音空洞、0 错误 | ✅ 两条路径 PASS（具体 RMS 见质量报告 §8） |
| TC-WEB-010 | 真实 GPU 标题页帧率 | `qa/reports/web_gpu_mobile/gpu_mobile.json` | 观察项 | ⚠️ headless D3D11 标题 rAF 采样 20.6–34.7fps（最终干净构建轮 22.5fps，p90 有长帧）；游玩 60.4fps；原因未定位，未作门禁 |

## D. P1 确定性 / 回放 / 仿真验收（P2 复跑保持）

| ID | 检查项 | 入口 | 期望 / 口径 | 本轮结果 |
|---|---|---|---|---|
| TC-DET-001 | 同种子 + 同 ScriptedBot 连续 3 次摘要一致 | `verify_p1.mjs` P1-DET-01 | 3/3 initial/final 摘要一致 | ✅ final `335ed39e5822c324…`（seed 20261222，600 tick，`ruleset-p3-2`；`6437133a…` 为 `ruleset-p1-2` 历史值） |
| TC-DET-002 | 表现流隔离 | `verify_p1.mjs` P1-DET-02 | 每 tick 额外 100 次 `presentation` 随机，摘要不变 | ✅ churn 与基线相同（`335ed39e5822c324`） |
| TC-DET-003 | GreedyBot 同种子连续 3 次摘要一致 | `verify_p1.mjs` P1-DET-03 | 3/3 一致 | ✅ 3/3 一致（timeout @2500 tick，final `85d56a87b34740c4…`，`ruleset-p3-2`；`death @1186` 为旧规则历史值） |
| TC-DET-004 | 单进程 200 局（none+greedy 混合/角色轮换）无错误 | `verify_p1.mjs` P1-SIM-01 | 200 行 JSONL，0 error，0 失败包，两类 Bot 均出现 | ✅ 200/200 timeout，0 error；不作为通关率/难度数据 |
| TC-DET-005 | 200 局初始快照 == 独立新进程同种子/角色初始快照 | `verify_p1.mjs` P1-DET-04 | 200/200 一致 | ✅ compared=200/200，mismatches=0 |
| TC-DET-006 | 生成审计（连通/分支房/15×9 边界） | `sim.mjs --audit=generation --seeds=1-40`；P2 扩展到 1–500 | 连通性/边界/门/位置 0 违反 | ✅ P2 500 种子 ×3 层 = 1500 层 violations=0（连通性断言已加入 `_audit_floor`） |
| TC-IN-001 | SCRIPT 与 REPLAY 逐 tick 动作快照一致 | `verify_p1.mjs` P1-IN-01 | 逐字节一致 | ✅ 66,130 bytes |
| TC-REPLAY-001 | 录制 ScriptedBot → 回放 3 次 | `verify_p1.mjs` P1-REPLAY-01 | 3/3 通过、摘要一致 | ✅ 3/3，final `313b7dcfe4c2334f…` |
| TC-REPLAY-002 | 录制 GreedyBot → 回放 | `verify_p1.mjs` P1-REPLAY-02 | bot 流不进摘要，回放通过 | ✅ |
| TC-MUT-001/002/003 | 改种子/改输入/改版本的回放检测 | `verify_p1.mjs` | 分别退出 1/1/3 并定位 | ✅ 同 P1 |
| TC-FAIL-001/002/003 | 失败包生成与一行复现 | `verify_p1.mjs` | 6 文件非空且可复现 | ✅ 同 P1 |
| TC-TRACE-001/002 | trace 首错定位与字段级 diff | `verify_p1.mjs` | 定位 firstDiffTick + 字段路径 | ✅ 同 P1 |
| TC-REG-001 | Boss 贴墙：击退碰撞与异常进墙脱困 | `verify_p1.mjs` P1-REG-01 | 中心不进实心格且异常进墙可脱困 | ✅ `solid_max_run=0`、hits=12、damage=22.50、escaped_tick=10（`ruleset-p3-2` 复跑） |

## E. P2 运行时测试 / 属性 / E2E / 性能 / CI

| ID | 用例 | 入口 | 验收口径与结果 |
|---|---|---|---|
| TC-UNIT-001 | 无头运行时单元测试（RNG/GEN/CMB/PICK/HP/ROOM/BUILD/CHAR/FLOW/CFG + P3-S 池/协同/套装/BuildResolver/半心/商店/挑战/交易/Boss 数据 + P3-A 楼层表/生成器 v2/隐藏揭示/骨架/快照 v3，共 64 项断言） | `npm run test:unit`（`game/qa_tests/qa_test_runner.tscn --qa-suite=unit`） | ✅ 64/64，0 引擎错误。**选型说明**：项目内轻量 GDScript 断言运行器，未引入 GdUnit4/GUT 外部插件 |
| TC-SCENE-001 | 场景测试（进房/锁门/解锁/连击评级/Boss 核心周期/过门两段/死亡重开/通关） | `npm run test:scene` | ✅ 11/11：核心破坏→虚弱双倍伤害→重建；过门两段完成；死亡重开清空；第 6 层（`3-2`）Boss 房出口→WIN |
| TC-BOSS-001 | 完整 Boss 战流程（第 6 层 boss6，真实自动加载与 `main.step`+脚本按键） | `npm run test:boss` | ✅ **7/7**：第 6 层 boss6 在测试模式满配输入下被击败（非人类试玩），观测到 phase2、telegraph、击杀计数增加、出口激活、踏上出口→WIN；新增 BOSS-07 在 2/4 层实际击败 boss4/boss5 并观测 phase2/telegraph |
| TC-PROP-001 | 500 种子属性不变量（连通/房型约束/最远 Boss/死路/隐藏候选/finalize/交易与挑战房/边界/门/位置/无 NaN/半心范围/池合法） | `npm run test:prop`（`prop` 数据集 + `scripts/cli/property_tests.mjs`） | ✅ 500 种子 ×6 层 = **3000 层** violations=0、secretFallback=0、generationFallbacks=0、finalized 全 true、nonfinite=0、negative=0、poolBad=0；fast-check 5.0.1：500 次抽样 + 全量扫描 PASS。**选型说明**：Python 3.12 + Hypothesis 因本机 pip 构建依赖失败未采用，改用 Node fast-check 驱动同一批 500 种子 Godot 实测数据集 |
| TC-E2E-001 | Playwright 关键路径：换角色+开局 / 暂停 tick 冻结+恢复 / 过门 / X 测试模式射击移动；关键用例连续 3 次；失败四件套 | `npm run test:e2e`（默认 `--repeat=3`） | ✅ P3-S 后 `ci:full` 复跑 4 用例 × 3 次 = 12/12 通过（125.7s）；过门用例按只读 Bridge 的 `room.doors` 方向走真实门（修复仅东西门起始房随机失败）；故意失败探针生成 `screenshot.png + console.log + meta.json + trace.zip` 四件套（`qa/reports/p2/e2e-failures/`）。拾取/结算/商店/交易未做浏览器 E2E，由运行时断言覆盖 |
| TC-PERF-001 | 逻辑性能 + Web 性能基线/阈值/环境指纹 | `npm run test:perf-logic`、`npm run qa:perf`、`config-guards.mjs --perf perf.json` | ✅ 逻辑（P3-S 全量）：generate_100=846.8ms、sim_600=456.7ms、newrun_50=387.7ms（阈值各 <8000ms）；Web：idle 60.0 / play 58.3 / testmode 58.3 fps（slowFrames 0/3/5，errors=0），门禁 PASS（详见质量报告 §9.3） |
| TC-CI-001 | PR 快套件 + Nightly 全量；报告/失败包可下载 | `npm run ci:quick` / `npm run ci:full`；`.github/workflows/ci.yml` | ✅ 本地 Windows 同源脚本实测：最终 HEAD `fa5fadf` 干净工作区 quick **19/19 步 PASS**（含远端 PR 的 `godot-import` 步与 `web_smoke` waitUntil=load 调整；E2E 4/4+探针，构建 `gitDirty=false`）；**P3-S 后 full 19/19 步 PASS**（verify_p1 18/18、runtime-all 84、property 500 种子、E2E 12/12，详见质量报告 §9.3）。GitHub Actions 工作流已配置（PR quick / nightly full + artifact 上传），2026-12-23 远端 run 51116913872 quick **19/19 PASS**（3 分 09 秒；hosted 帧率仅记录；质量报告 §12）；nightly 未验证 |
| TC-DOC-001 | 文档数字与报告一致、无旧 IP 词、README 致敬唯一 | `npm run test:guards` + 人工核对 | ✅ 守卫 135/135（去 IP / README 唯一 / 文档存在）；本报告、质量报告 §13、ADR 0001/0002/0004/0006/0007/0008 与 balance-report/p3-sweep-report 已同步 |
| TC-BOT-001 | `ExplorerBot` / `--bot=random|explorer` | `sim.mjs --bot=explorer` 等 | ✅ `explorer` 已实现（`P3D-BOT-01`、CLI `--bot=explorer` 与 26 局小矩阵）；`random` 仍明确退出 2 |

## E2. P3-S 玩法切片（24 件池道具 / 5 池 / 16 协同 / 1 套装 / 半心 / 商店 / 挑战 / 交易 / Boss 招式）

| ID | 用例 | 入口（运行时断言） | 验收口径与结果 |
|---|---|---|---|
| TC-P3-POOL-001 | 5 主池 + deal 子池可解析、24 件/5 主动、每件至少 1 池、归一化权重和=1、普通权重>史诗、Boss 池无普通、devil 成员合法 | `test:unit` P3-POOL-01/02 | ✅ 24/24 件在合法池；treasure 归一化和=1.0000；common 0.49 > epic 0.00 |
| TC-P3-POOL-002 | 权重轮盘边界、获得时才消耗不放回、子池空借用与全部获得后余烬 | P3-POOL-03、BUILD-02/03 | ✅ r=0→0、r→1→14（15 个 boss 成员）；devil 7 件均已拿后借用全局未用池（非余烬）；treasure 依次获得并 mark 24 件不重复、第 25 次返回 fallback 且 poolExhausted=1 |
| TC-P3-SYN-001 | 16 组协同逐组只凭 need 激活（BuildResolver 汇总） | P3-SYN-01 | ✅ 16/16 组；`p["synergies"]` 只读派生 |
| TC-P3-SYN-002 | 旧 18 件/旧 8 协同数值对照（shred/glasscannon/overclock/volley/frostbite） | P3-SYN-02 | ✅ damage 2.7 / 4.05、fireCd 0.42×0.75×0.8、moveSpeed 182、shotSpeed 360、multishot 5、synBounces 2、freezeChance 0.36 等与旧规则一致 |
| TC-P3-SET-001 | 1 套 3 件「黏黏家族」：未齐不触发、集齐幂等、移件关闭、newSets 只报一次 | P3-SET-01 | ✅ 套件 mudspray/bounce/sprout；synDmgMult 1.15；二次 resolve 无 newSets；移件后 setSticky=false |
| TC-P3-BUILD-001 | BuildResolver 顺序无关、幂等、heartup 容器收益 +2 并回 2 半格、重复拾取不再加 | P3-BUILD-01 | ✅ A/B 两种拾取顺序 9 个派生字段逐项相同；重复 heartup 容器不变 |
| TC-P3-HOOK-001 | hook 调度：on_kill 吸血回 1 半格；每 tick 预算 24/深度 2；超限只加 chainBudgetHits | P3-HOOK-01 | ✅ 吸血 2→3；同 tick 20 次调度触发预算截断 hits>0，无错误/无死循环 |
| TC-P3-HP-001 | 半心伤害顺序（先魂心后红心）、玻璃心额外 +1 半格 | P3-HP-01/02 | ✅ 5+3 红/魂 → 扣 2 → 5+1 → 扣 2 → 4+0；玻璃心容器 6→10、每次受伤额外 1 半格（5→3） |
| TC-P3-HP-002 | 红心/魂心掉落规则、满值不消耗留在地上；pay_half_heart 与 pay_containers 边界 | P3-HP-03/04 | ✅ 魂心 +2 半格、满值留地；红心满值留地；容器支付后至少留 2 半格（1 整心），不足不变更 |
| TC-P3-SHOP-001 | 价格唯一公式与折扣封顶、3 格（2 道具+1 消耗品）、金币不足/满值不扣费、购买生效、重进不重 roll | P3-SHOP-01/02/03 | ✅ 12/0→12、12/2→11、12/20+0.5→8、折扣封顶 0.35；3 格卡池与价格和公式一致；库存/价格重进不变 |
| TC-P3-ROOM-001 | 安全宝藏房：无怪、不锁门、1 基座 + 1 上锁箱 | P3-TREASURE-01 | ✅ `enemies=[]`、`locked=false`、`pedestals=1`、`chests=1(locked)` |
| TC-P3-ROOM-002 | 2 波挑战房：首波刷怪锁门、波间 pending 仍锁、次波部署、清完解锁并发 risk 池奖励基座 | P3-CHALLENGE-01/02 | ✅ 首波 2 只、次波 4 只、done=true、cleared=true、locked=false、pedestals=1（奖励来自 risk 池） |
| TC-P3-DEAL-001 | 恶魔交易房：初始 sealed、Boss 清场开启、2 个 devil 报价（容器 1–2）、可买多件但至少留 1 颗红心容器、不足拒绝且不扣 | P3-DEAL-01 | ✅ 库存 2 件均合法；支付后红心<=容器；仅剩 1 颗容器时第二件拒绝且 devilDealsTaken 保持 1 |
| TC-P3-BOSS-001 | 6 Boss 各 3 个数据表招式（原 mire/shards/pulse + 新 boss4 tongue/bubbles/spawn、boss5 feathers/gale/dive、boss6 charge/nova/spawn）+ 权重/冷却/预警 | P3-BOSS-01、`test:boss` | ✅ 6 Boss × 3 招（cdMin 18 处）；NEW_MOVES 6 项；权重轮盘只返回合法招式；`test:boss` **7/7** 通过（6 层 boss6 + 2/4 层 boss4/boss5） |
| TC-P3-DIGEST-001 | P3-S 快照字段在 v3 中保留（半心/sets/devilDealsTaken/poolExhausted/房间字段）；replay-v3 示例可回放 | P3-DIGEST-01、`replay.mjs example-replay-v3.json` | ✅ 快照字段齐全；示例 seed 42/360 tick 回放 PASS（Boss 扩展重录：ruleset-p3-4，final `cc6fa2fc0ec612b6…`，initial `c07ad2ba8489f34e…`） |
| TC-P3-VISUAL-001 | 恶魔交易房契约商人 NPC + 靠近道具描述浮窗（基座/脱落主动/商店/交易房） | `world_view._draw_deal_keeper/_draw_offer_tooltips`；临时窗口化探针（未提交）截图 `qa/reports/npc_qa/deal_npc_tooltip.png`、`shop_tooltip.png` | ✅ NPC 位于报价上方（名牌「契约商人」+ 红紫魂火）；靠近商店/交易房显示「名称·类型 / 描述 / 价格 / E 交互」，靠近基座/脱落主动显示「基座道具 / 靠近自动拾取」「脱落的主动道具 / 走近拾取切换」；静态守卫校验接线；不改快照/摘要 |
| TC-P3-DROP-001 | 掉落/宝箱/脱落物落点收拢到可到达内圈，贴墙金币可拾取 | P3-DROP-01、`DungeonGenerator.safe_point` | ✅ 越界输入 (-999,9999)/(-999,-999) 收拢到 [24,rw-24] 且非实心格；右墙边金币靠近后成功拾取（不落墙内/岩石内） |
| TC-P3-BALANCE-001 | 小样本 GreedyBot 仿真（seeds 1–12，max 1800 tick）错误/结果/道具协同频次写出报告 | `npm run test:p3-balance` | ✅ Boss 扩展规则（ruleset-p3-4）：12 局 0 错误（timeout 9、death 3、结束楼层均 floor1）；`docs/qa/balance-report.md` 如实注明 Bot 局限，不代表人类难度 |

## E3. P3-A 章节路线与房间生态（6 层 / 生成器 v2 / 房间骨架 / 小地图）

| ID | 用例 | 入口（运行时断言） | 验收口径与结果 |
|---|---|---|---|
| TC-P3A-FLOORS-001 | 3 章 6 层数据表：编码 `1-1..3-2`、**6 层 Boss 各不相同**、主题/章节辅助函数、`MAX_FLOOR=6` 派生 | `test:unit` P3A-FLOORS-01 | ✅ 6 层表/6 个唯一遭遇；Boss ID 集合 `boss/boss4/boss2/boss5/boss3/boss6` 唯一且均存在于 BOSS_NAMES/BossPatterns；`Config.MAX_FLOOR == Floors.MAX_FLOOR == 6`；主题 1/2/3 按章节复用；`Enemies.pool/boss_for_floor` 走表 |
| TC-P3A-GEN-001 | 生成器 v2 单种子六层约束审计（连通/最远 Boss/死路/隐藏候选/统一 finalize/概率房门槛） | `test:unit` P3A-GEN-01、`CliRunner._audit_floor` | ✅ seed 20261222 六层 `violations=0`；所有房间 `finalized=true`、无 secret/generation fallback；`treasure/shop` 为死路，挑战不在 mainPath |
| TC-P3A-SECRET-001 | 隐藏房初始不可见；进入相邻普通锚点后揭示（A 不做爆破） | `test:unit` P3A-SECRET-01 | ✅ 开局 `hiddenFromMap=true`；进入 `secretCandidate.from` 普通房后 `hiddenFromMap=false` 且未访问隐藏房；候选记录含 from/to/方向/两侧门格/2 锚点 |
| TC-P3A-ROOM-001 | 诅咒/牺牲房骨架：标签、小地图色、4 档牺牲表、`cursePaid`/`sacrifice` 状态容器；seed1 两类均生成 | `test:unit` P3A-ROOM-01 | ✅ `Rooms.DEFS` 12 类；`curse/sacrifice/elite` 有颜色；`SACRIFICE_TIERS` 4 档；seed1 六层两类均出现并写入状态；A 阶段不扣血/不领奖 |
| TC-P3A-DIGEST-001 | `snapshot-v3` 含房间 `finalized` 与 `world.floorIndex/chapter/code/bossKey/bossEncounter/mainPath/secretCandidate/secretFallback/generation` | `test:unit` P3A-DIGEST-01、P3-DIGEST-01 | ✅ 字段齐全；旧 v2 回放退出码 3；v3 示例 seed 42/360 tick 回放 PASS |
| TC-P3A-AUDIT-001 | 500 种子 × 6 层生成审计（3000 层） | `node scripts/cli/sim.mjs --seeds=1-500 --audit=generation --out=...`；`npm run test:prop` | ✅ `violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true、`branchFloors=1420`；fast-check 500 runs PASS |
| TC-P3A-WEB-001 | P3-A 重新构建生产/QA Web；只读 Bridge 版本字段与暂停冻结 | `npm run build:web` / `build:web:qa` / `qa:bridge` | ✅ 最终干净构建 `00f3aaf`、`gitDirty=false`：生产 9 文件 **44,176,722 B**、`bundleSha256=1de9963d…`；QA 9 文件 **44,176,742 B**、`bundleSha256=872c0477…`；`qa:bridge` 13/13；版本 `0.4.0/ruleset-p3-3/content-p3-2`、`digest-v3` |
| TC-P3A-SMOKE-001 | P3-A 后 smoke 与 50 种子快扫 | `npm run test:smoke`；`sim.mjs --seeds=1-50 --bot=greedy --max-ticks=900` | ✅ smoke PASS；50 局 0 error（均 timeout@900、floor 1；仅健壮性，不代表难度） |
| TC-P3A-CI-001 | `ci:quick` 全量本地尝试（构建/浏览器回归/性能/Bridge/E2E） | `npm run ci:quick`；失败后分项复验 `qa:bridge`、`test:e2e --repeat=1`、`qa:perf` | ⚠️ 两次均前 16 步 PASS 后 `web-perf` FAIL（testmode 28.2 / 27.8<50）；单独 `qa:perf` 曾 PASS 60.0/59.7/60.0，连续浏览器回归后波动，旧提交负载时 25.3 也失败（质量报告 §10.3，非 P3-A 回归）；`qa:bridge` 13/13、E2E 单次 4/4+探针 PASS；性能门禁未稳定通过，`--perf` 第133项 FAIL |

## E4. P3-A+ Boss 阵容扩展（3 个新 Boss）

| ID | 用例 | 入口（运行时断言） | 验收口径与结果 |
|---|---|---|---|
| TC-P3A-BOSS-001 | 3 个原创 Boss 数据/楼层映射：boss4/5/6，1-2/2-2/3-2 各不相同，6 层 Boss ID 唯一；6 Boss × 3 招式 | `test:unit` P3-BOSS-01 / P3A-FLOORS-01；`config-guards` | ✅ `boss4 腐沼巨蟾`/`boss5 霜羽雪鸮`/`boss6 熔心炎兽`；boss4=70 HP、boss5=116 HP（fly）、boss6=198 HP（对应楼层）；`cdMin` 18 处、NEW_MOVES 6 项；权重轮盘仅合法招式 |
| TC-P3A-BOSS-002 | 新 Boss 实际流程：2/4 层 boss4/boss5 被击败并观测 phase2/telegraph；6 层 boss6 仍可通关 | `npm run test:boss`（BOSS-01..07） | ✅ boss **7/7**：6 层 boss6 击败→出口→WIN；2/4 层 boss4/boss5 击败（BOSS-07）；玩家未死亡；0 引擎错误 |
| TC-P3A-ASSET-001 | 3 个新 Boss 32×32 基线/HD 6 帧；222 张精灵/25 组 6 帧 | `npm run assets:bosses` / `assets:extend` / `assets:refine` / `assets:import`；`npm run qa:sprites` | ✅ 基线/HD 各 222 张；25 组 × 6 帧互异 PASS；>32 色 0/222、元数据不符 0；`qa:hero-art` 36/36 PASS |
| TC-P3A-REPLAY-001 | Boss 扩展后重录 replay-v3 示例并回放 | `node scripts/cli/replay.mjs qa/replay/example-replay-v3.json` | ✅ seed 42/360 tick/`ruleset-p3-4` PASS；initial `c07ad2ba8489f34e…`，final `cc6fa2fc0ec612b6…`，6 checkpoints |
| TC-P3A-WEB-002 | Boss 扩展后重建生产/QA Web；Bridge 版本与暂停冻结 | `npm run build:web` / `build:web:qa` / `qa:bridge` | ✅ 最终干净构建 `8598ec4`、`gitDirty=false`：生产 9 文件 **44,246,226 B**、`bundleSha256=12bd062a…`；QA 9 文件 **44,246,230 B**、`bundleSha256=8b3f9809…`；`qa:bridge` 13/13；版本 `0.4.1/ruleset-p3-4/content-p3-3/digest-v3` |
| TC-P3A-BALANCE-001 | Boss 扩展规则下小样本 GreedyBot | `npm run test:p3-balance` | ✅ 12 局 0 error（timeout 9 / death 3，floor1）；仅健壮性，不代表人类难度 |

## E5. P3-B/C/D 完整版（v0.5.0 / ruleset-p3-5）

| ID | 用例 | 入口（运行时断言） | 验收口径与结果 |
|---|---|---|---|
| TC-P3B-ITEMS-001 | 36 件池道具（8 主动）、24 协同、3 套装（9 个唯一套件）、角色专属初始被动；3 个新主动真实执行 | `test:unit` P3B-ITEMS-01 / P3B-ACTIVE-01 / P3-POOL-01 / P3-SYN-01 / P3-SET-01；`config-guards` | ✅ unit 75/75；`P3B-ITEMS-01` 覆盖 36/8/24/3、霜星/贪吃鬼、护身符与初始被动；`P3B-ACTIVE-01` 覆盖聚宝盆+发条电池、泡塔、安眠铃；守卫 36/8/24/3、234 资产 |
| TC-P3C-DEAL-001 | 天使概率 50%+20%×跳过封顶 90%、恶魔后 0；天使免费二选一唯一；离层跳过计数 | `test:unit` P3C-DEAL-01；`config-guards` | ✅ 概率公式/二选一/重复交互拒绝/跳过 +1 通过；未新增独立场景断言（unit 设置 deal 房上下文） |
| TC-P3C-BOMB-001 | 炸弹半径清岩；命中隐藏候选 `fromCell` 打开双向门、揭示并幂等 | `test:unit` P3C-BOMB-01 | ✅ 清岩 `G_ROCK→G_FLOOR`；`open_secret_if_bomb` 两侧门/hiddenFromMap=false；重入返回 false |
| TC-P3C-ROOM-001 | 牺牲房 4 档支付/奖励、魂心优先、不足/满档拒绝；诅咒房风险基座+上锁箱 | `test:unit` P3C-SACRIFICE-01 / P3C-CURSE-01；`test:scene` SCENE-12 | ✅ 4 档与拒绝路径通过；诅咒房奖励容器通过；SCENE-12 验证无半心阻止、足够扣 1 半心、只发一次奖励、重入不重复 |
| TC-P3D-MOD-001 | `Modifiers` 合并/排序/互斥；CT-01 硬化、CT-02 匮乏、CT-05 易碎、玻璃大炮/无交易挑战精确生效 | `test:unit` P3D-MOD-01；CLI `--contracts/--challenge` 冒烟 | ✅ `resolve` 互斥拒绝；startBombsDelta=-1、startRedHalf=2、damageMul=2、dealsDisabled=true；CLI 三路径已冒烟 |
| TC-P3D-ENDING-001 | 三结局优先级：归一（任意套装）> 清白者（无套装无恶魔）> 逃出地牢 | `test:unit` P3D-ENDING-01 | ✅ 三种输入判定通过；WIN 时写入 `GameState.ending` 并由 HUD/回放读取（静态守卫） |
| TC-P3D-SEED-001 | 种子码 `DD-XXXX-XXXX` 往返/非法拒绝；每日日期派生稳定且随日期变化 | `test:unit` P3D-SEED-01；CLI `--seed-code=DD-0000-01AB`、`--daily=2026-12-22` | ✅ seed 42 往返；非法校验位拒绝；每日 `juanjuan`（2026-12-22）/不同日期不同种子；CLI 已冒烟 |
| TC-P3D-META-001 | 默认 33/36 解锁；历史 55→50 裁剪；记录胜利/发现/解锁；损坏 `.corrupt` 备份回空；清空历史 | `test:unit` P3D-META-01；E2E-12 | ✅ 临时 `user://qa_meta_test/` 下全部通过；E2E-12 验证刷新后档案/历史/解锁仍在，清空历史二次确认与取消 |
| TC-P3D-BOT-001 | `ExplorerBot` 可创建，按房型价值探索；小矩阵批量报告 | `test:unit` P3D-BOT-01；`npm run test:p3-sweep` | ✅ Bot 存在；26 局（maxTicks 7200）**0 通关 / 16 死亡 / 10 超时 / 0 错误**，4 局到第 2 层；报告 `docs/qa/p3-sweep-report.md`（commit c497319 干净工作区）；Bot 是规则代理，不代表人类 |
| TC-P3D-REPLAY-001 | replay-v5 示例重录并回放 | `node scripts/cli/replay.mjs qa/replay/example-replay-v5.json` | ✅ seed 42/朵朵/ScriptedBot/360 tick/`ruleset-p3-6`；final `e33ce5009c2b9f07179fffbef3827650812958e74d9811016fe56f1cba13895f`，6 checkpoints；旧 v4 退出码 3 |
| TC-P3D-UI-001 | 标题 `1`–`5` 元信息/种子码输入/档案面板/结局显示；E2E-09～13 | E2E-09～13；`config-guards` | ✅ P3-D 专项 E2E **5/5 PASS**：每日/历史、种子码、契约/6 挑战、档案持久化/清空确认、HUD 字段 |
| TC-P3D-WEB-001 | P3-L 重建生产/QA Web；只读 Bridge 版本字段与暂停冻结 | `npm run build:web` / `build:web:qa` / `qa:bridge` | ✅ 干净构建 commit `2f8a700`、`gitDirty=false`：生产 9 文件 44,563,542 B、`bundleSha256=c9548b78…`；QA 9 文件 44,563,562 B、`bundleSha256=efb4c5c6…`；Bridge **13/13 PASS**；版本 `0.6.0/ruleset-p3-6/content-p3-5/digest-v5/snapshot-v5`（质量报告 §14） |
| TC-P3D-BALANCE-001 | P3 完整版小样本 GreedyBot 报告 | `npm run test:p3-balance` | ⚠️ v0.5.0 历史样本：12 局 0 error、0 通关 / 1 死亡 / 11 超时；本轮未重跑，不代表人类难度 |

### P3-L 与质量缺口（当前）

| ID | 项 | 方法 | 状态 |
|---|---|---|---|
| TC-P3L-CHAR-001 | 糖糖配置/解锁/选角门控/专属被动/怒气 | `test:unit` P3L-CHARACTER-01/02；`qa:hero-art` | ✅ 4 角色（3 基础+隐藏）；`wins>=1` 解锁；每日不选隐藏；护盾/移速/怒气断言通过；hero-art 48/48 |
| TC-P3L-VAULT-001 | 宝库生成约束/钥匙支付/奖励/重入 | `test:unit` P3L-VAULT-01/02；`test:prop` | ✅ 每层≤1、1-1 不生成、死路且不占主干；无钥匙拒绝、有钥匙扣 1 把、2 基座、重入免费；3000 层审计 0 违反 |
| TC-P3L-SET-001 | 雷暴套装（thunder/coil/battery） | `test:unit` P3L-SET-01 | ✅ 4 套装/12 唯一套件；雷击 2 目标；线圈链 1+1 目标 |
| TC-P3L-AFFIX-001 | 凶暴词缀 | `test:unit` P3L-AFFIX-01 | ✅ 房间词缀 7 种；min_floor=2；敌人伤害 +1 |
| TC-P3-QG-001 | 新协同/被动独立行为断言 | `test:unit` P3B-ITEMS-02 / P3B-SYNERGY-02 | ✅ 逐项覆盖 guard/spike/coil/soulshard/luckycat/magnet/snowbloom/knockback/battery 与 8 组新协同；霜爆重复触发回归通过 |
| TC-P3-QG-002 | 诅咒房进入支付场景 | `test:scene` SCENE-12 | ✅ 无半心阻止、足够扣 1 半心、只发一次奖励、重入不重复 |
| TC-P3-QG-003 | 浏览器 E2E-09～13 | `node scripts/cli/e2e_playwright.mjs --suite=p3d` | ✅ 5/5 PASS（P3-D 用例 repeat=1；关键路径 3 连） |

## F. 未执行 / 需人工确认（不得写成已验证）

| ID | 项 | 状态 |
|---|---|---|
| TC-MANUAL-001 | 人耳听感评审 / BGM 音量平衡偏好 | ❌ 未执行：仅有 WebAudio 输出端 RMS 自动化（TC-WEB-009），需真人试听 |
| TC-MANUAL-002 | 真人盲测（两版偏好/理由） | ❌ 未执行：无真人受试者，未编造结果 |
| TC-MANUAL-003 | 实体手机 / 平板真机 | ❌ 未执行：仅 375×667 触屏视口模拟（TC-WEB-008） |
| TC-MANUAL-004 | 录屏/演示视频（`record_demo.mjs`） | ❌ 本轮未执行（需要 ffmpeg 与人工审片） |
| TC-MANUAL-005 | GitHub Actions 远端实际运行 | ✅ 2026-12-23 已实跑：run 51116913872 quick **19/19 PASS**（3 分 09 秒，见质量报告 §12）；nightly 尚未验证 |
| TC-MANUAL-006 | 真实 GPU 标题页 headless 帧率异常 | ⚠️ 观察项：D3D11 标题 rAF 采样 20.6–34.7fps（最终轮 22.5fps），点击/游玩 60.4fps；未定位，未设门禁 |
| TC-MANUAL-007 | 原生窗口端 6 帧动画/标题与真实 GPU 观感 | ⚠️ 仅通过浏览器截图/临时探针目视检查，未做真人观感评审 |
| TC-MANUAL-008 | P3-S 新系统真人试玩（半心/魂心、商店 3 格、挑战房、恶魔交易、Boss 新招、24 件池/套装手感与平衡） | ❌ 未执行：仅有无头规则断言与 GreedyBot 小样本；无真人试玩/平衡结论 |
| TC-MANUAL-009 | P3-A 新内容真人试玩（6 层地图路线、隐藏房揭示、诅咒/牺牲房入口、章节横幅/小地图图例） | ❌ 未执行：仅自动生成审计/单测/smoke；无真人路线与可读性评审 |
| TC-MANUAL-010 | P3-B～D 功能的真人试玩 | ❌ 未执行：浏览器 E2E-09～13 已通过；真人体验仍未做 |
| TC-MANUAL-011 | 3 个新 Boss 的真人试玩、手感/难度/可读性评审 | ❌ 未执行：仅测试模式脚本流程与数据/资产检查，无真人试玩与平衡结论 |

## G. 判定规则

- 任何自动化检查失败即整条用例 FAIL，不通过「部分通过」口径。
- 静态守卫通过 ≠ 玩法正确；`--smoke` 退出 0 只在断言通过时成立；运行时测试与独立验收脚本（`verify_p1`、`p2_runtime_tests`、`e2e_playwright`、`property_tests`）才计为动态实测。
- 未执行/未测/需人工项必须标 ❌ / ⚠️ / ⏳，不得写成已验证。
- 缺陷候选未运行时复现前只写「待验证」，不写成「已确认缺陷」。

## H. P4 四阶段改进用例（2026-12-25）

| 用例 | 检查 | 结果 |
|---|---|---|
| TC-P4-DAILY | 每日固定全 48 件池：LIVE/CLI/高解锁档案初始摘要一致；`unlockSetHash=daily:<ruleset>` | ✅ `P4-DAILY-01` |
| TC-P4-HP | 魂心完全吸收不破连击；玻璃心仅红心受损追加；0 红心+魂心存活、魂心归零才死；半心支付至少保留 1 半格 | ✅ `P4-HP-01/02/03` |
| TC-P4-HOOK | 拾魂罐仅清房回半格魂心；`on_kill` 不回 | ✅ `P4-HOOK-01` |
| TC-P4-CHALLENGE | 连锁反应初始 explosive/pierce 标记 used，80 次抽池不重复出现 | ✅ `P4-CHALLENGE-01` |
| TC-P4-SETTINGS | 音量/震动/测试模式持久化、即时应用与边界 | ✅ `P4-SETTINGS-01` |
| TC-P4-INPUT | 鼠标仅 LIVE 生效、手柄映射注入、界面动作不进入 GAMEPLAY_ACTIONS、音频分区切换 | ✅ `P4-INPUT-01` |
| TC-P4-ITEMS | 12 件新道具/6 新协同/魂织套装参数与行为、辣椒酱主动、大泪滴/狂暴/魂棱镜伤害公式 | ✅ `P4-ITEMS-01/02`、`P4-SYNERGY-01` |
| TC-P4-DEEP | 深层模式 7/9/10/12 层映射、6 层不胜利/12 层胜利、敌人成长、非深层不生效 | ✅ `P4-DEEP-01` |
| TC-P4-TERRAIN | 房间 layout 全覆盖、冰/熔岩出现于 2/3 章、冰面滑行、熔岩扣半格 | ✅ `P4-TERRAIN-01` |
| TC-P4-ENEMY | orbiter/phaser/slammer/bomber/shielded/charger 6 种新行为与预警/弹幕/护盾 | ✅ `P4-ENEMY-01` |
| TC-P4-E2E | critical 4 用例×3 连 + P3-D 6 用例（含鼠标 UI）+ 失败探针 | ✅ 18/18 |
| TC-P4-MOUSE | 鼠标主菜单 7 项/开始按钮、选角箭头与角色区、档案页签/道具格/翻页/敌人格/关闭、设置行/音量条命中；SCRIPT 模式鼠标无效 | ✅ `P4-UI-01`、E2E `p4_mouse_ui` |
| TC-P4-SWEEP | 29 局矩阵（5 契约/6 挑战/3 每日/3 角色×5 种子，maxTicks=18000） | ✅ 0 错误，0 通关/14 死/15 超时（Bot 代理） |
| TC-P4-BALANCE | GreedyBot 12 局样本 | ✅ 0 错误，0 通关/5 死/7 超时（Bot 代理） |
| TC-P4-MANUAL | 真人试玩（3–5 人×3 局） | ❌ 未执行（仅 `docs/qa/playtest-plan.md`） |
| TC-P4-MOBILE | 移动端触控/实体手机 | ❌ 按决策不做；仅桌面键盘/鼠标/手柄 |

## I. P5 视觉升级用例（2026-12-25）

| 用例 | 检查 | 结果 |
|---|---|---|
| TC-P5-M1 | ENEMY/TEAR 整数缩放；post_grade shader（章节染色/暗角/颗粒/热浪）；quality 高/中/低持久化与循环；危险地形/环境粒子/动态光接线 | ✅ `P5-M1` 守卫、`P4-SETTINGS-01` 扩展 |
| TC-P5-M2 | 角色 8 朝向 × 12 帧（待机/攻击蓄力/倒地）资产与剪影/色数/四角；待机/倒地帧播放接线；精英金冠、浮游微粒、护盾、Boss 二阶段染色 | ✅ `qa:hero-art` 96/96、守卫 P5-M2～M5 |
| TC-P5-M3 | 房型地面纹章、章节道具、墙面挂饰、前景遮挡层绘制接线 | ✅ 守卫 + 1920 实机截图 |
| TC-P5-M4 | 死亡/拾取/脚步 VFX 强化与章节着色；设置页画质行 | ✅ 守卫 + `P4-SETTINGS-01` + 实测 |
| TC-P5-M5 | `assets/sprites_2x` 306 键 2× 物理尺寸；`SpriteFactory` 2× 加载与逻辑尺寸；`world_view` 2× 地板/墙体/门洞缓存；1920×1080 窗口覆盖；960 视口仍兼容 | ✅ 守卫 + `qa:sprites` + 双分辨率 Chromium 截图 |

## J. P5-M6 探索式小地图用例（2026-12-26）

| 用例 | 检查 | 结果 |
|---|---|---|
| TC-MAP-01 | 开局只显示起点房与门连通邻房轮廓（不显示整层/隐藏房/远处）；当前房标记 | ✅ `P5-MAP-01`（seed 20261222：5/16 房，已探 1） |
| TC-MAP-02 | 战斗中锁门房不揭示下一圈；清房后揭示相邻宝箱房轮廓；隐藏房 `hiddenFromMap=true` 不显示、解锁后显示轮廓；可见门连廊计数 | ✅ `P5-MAP-02`（合成 5 房 + 连廊 4） |
| TC-MAP-03 | 13 类房型及战斗进行/已清图标；面板 188×142、3×3 图 cell=34；HUD 绘制接线 | ✅ `P5-MAP-03` + 守卫 P5-M6 + 1920 实机截图 |
| TC-MAP-04 | 暂停信息页图例 13 项图标无溢出；Web 构建/E2E 回归 | ✅ 截图 `05_pause_info.png`、E2E 18/18、bridge 13/13 |
