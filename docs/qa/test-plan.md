# 测试计划（P3-A + Boss 阵容扩展更新）

> 版本：v0.6（2026-12-22）｜ 状态：**P0 工程底座 + P1 确定性核心 + P2 测试金字塔/CI/性能门禁 + P3-S 玩法切片 + P3-A 章节路线与房间生态 + Boss 阵容扩展（3 个新 Boss）** 已实现并在本机执行；P3-B～D（36 道具/24 协同/3 套装、天使/爆破隐藏门/完整支付、结局挑战契约每日档案/ExplorerBot）尚未开始。
> P1 历史实测见 `docs/determinism.md` §9（`ruleset-p1-2`）；P2/P3-S/P3-A/Boss 扩展实测数字见 `docs/qa/quality-report.md` §8/§9/§10/§11、`docs/adr/0001-*`、`0002-*`、`0004-*`、`0005-*` 与 `qa/reports/p2|p3/`（被忽略的产物目录，运行脚本可重建）。

## 1. 目标与范围

- **被测对象**：《朵朵的结合》Godot 4.7.2 工程（`game/`）、Web 导出产物、确定性 CLI/回放/失败包、QA 工具链（`qa/tools/`、`scripts/cli/`、`scripts/build_web.mjs`）。
- **质量目标**：
  1. 配置/数据/接线/资产/命名/确定性契约与 P3-S/P3-A 规则不回归（静态配置守卫 132 项；`--perf` 追加第 133 项当前环境 web-perf 未通过，见质量报告 §10.3）。
  2. 可复现构建：全新克隆按 README 能构建生产 Web 与 WebQA；`build-info.json` 可追溯；生产构建不含 QA Bridge。
  3. 浏览器可运行：标题、开局、移动、射击、角色选择、五态画面、暂停冻结在真实 Chrome 中无控制台错误。
  4. （P1 已实现）确定性：同一构建 + 同种子 + 同初始配置 + 同输入脚本 → 同逻辑快照摘要；可录制回放、可检测变异、可定位首个差异 tick 与字段级 diff、失败自动留下现场包。
  5. （P2 已实现）运行时单元/场景/Boss 流程/属性/E2E/真实 GPU 与移动视口/音频自动化/性能门禁与 CI 工作流。
  6. （P3-S 已实现）5 池权重抽取（获得才消耗/子池空借用全局/全部获得后余烬）、24 件池道具/16 协同/1 套装/`BuildResolver`（顺序无关/幂等/hook 预算）、半心整数红心/魂心、商店 3 格与折扣、安全宝藏/2 波挑战/恶魔交易房、掉落物落点收拢与全道具描述浮窗、每 Boss 1 个数据表招式；快照/摘要/回放 v2；小样本仿真报告（GreedyBot 规则代理，不作人类难度结论）。
  7. （P3-A 已实现）3 章 6 层 `Floors` 表与 6 个 Boss 遭遇映射；生成器 v2 的规则化房间约束/死路优先/最远 Boss/隐藏房 2 锚点与可爆破门候选/统一 finalize；安全宝藏/挑战/诅咒/牺牲房骨架；章节横幅与小地图图例；500 种子 × 6 层 = 3000 层生成审计 0 违反。
  8. （Boss 阵容扩展已实现）新增 3 个原创 Boss（boss4 腐沼巨蟾/ boss5 霜羽雪鸮/ boss6 熔心炎兽），6 层 Boss 各不相同；6 Boss × 3 数据表招式/半血 phase2/新预警与召唤；3 套 32×32 原创 6 帧资产；规则 `ruleset-p3-4`/内容 `content-p3-3`；运行时 90/90（boss 7/7）、精灵 222 张/25 组、示例回放重录。
- **不在范围**：多人联机、在线服务、云存档、商业化支付、旧版原型源码、实体手机真机与真人听感/盲测招募（后者需人工执行，见 §5.3）。

## 2. 测试分层与现状

| 层级 | 内容 | 工具/入口 | 现状 |
|---|---|---|---|
| L0 P3 完整版规则数据/契约 | 36 件池道具（8 主动）/24 协同/3 套 9 件/角色初始物/半心字段贯穿/经济与房间规则/6 Boss × 3 招式 + 6 层表/生成器 v2/交易/爆破/契约/挑战/结局/种子码/每日/档案/ExplorerBot/UI 静态检查 | `npm run test:guards`（`qa/tools/config-guards.mjs` P3 段） | ✅ 135/135（**静态检查，不是单元测试**；`--perf` 环境项见质量报告 §13） |
| L0 静态配置守卫 | 数据集合/常量/接线点/资产索引/重画与精修报告/去 IP/README 致敬唯一性/字体许可/必需文档 + P1 随机/输入/tick/摘要/回放/失败包/WebQA Bridge 规则 + P2 6 帧覆盖/播放接线 + P3-S 池/构筑/半心/房间/Boss + P3-A/P3-A+ 楼层/生成器/摘要/6 Boss + **P3-B/C/D 36 道具/24 协同/3 套装/交易/爆破/契约/挑战/结局/档案/ExplorerBot/UI/234 资产**/--perf 阈值 | `npm run test:guards`（`qa/tools/config-guards.mjs`） | ✅ 135 项全通过（**静态检查，不是单元测试**；`--perf` 环境项见质量报告 §13） |
| L0 像素资产 QA | 36 张角色 HD 帧尺寸/颜色/半透明/剪影/6 帧互异；**234 张精灵（含 25 组 × 6 帧、6 Boss 与 36 个池道具图标）**与 HUD 缩放/调色板 | `npm run qa:hero-art`、`npm run qa:sprites` | ✅ PASS（P3 完整版 234 张 / 25 组 × 6 帧） |
| L1 无头冒烟 | `--smoke` 固定种子 900 tick 脚本场景 + 真实断言 | `npm run test:smoke`（`scripts/cli/smoke_run.mjs`） | ✅ 已断言（失败退出码 1） |
| L1 确定性/回放（CLI） | 同种子重复、presentation 流隔离、录制→回放 3 次、变异检测、版本拒绝、trace 首错定位、失败包 | `npm run verify:p1 -- --web`（包装 `sim.mjs`/`replay.mjs`/`trace_diff.mjs`） | ✅ P1 验收脚本；结果在 `qa/reports/p1/` |
| L1 无头批量仿真 | 200 局单进程混合 Bot/角色/种子 + 独立新进程初始快照逐局对照 | `sim.mjs --seeds=1000-1199 --character=rotate --bots=none,greedy --max-ticks=600`（由 `verify_p1.mjs` 驱动） | ✅ 已实测（结果见质量报告） |
| L2 生成审计 | 房间图连通/尺寸/边界/门/位置 + P3-A 房型约束/最远 Boss/死路/隐藏候选/finalize/概率房门槛 | `node scripts/cli/sim.mjs --audit=generation --seeds=a-b` | ✅ 500 种子 × 6 层 = 3000 层 `violations=0`、`secretFallback=0`、`generationFallbacks=0` |
| L2 运行时单元/场景/Boss | 75 单元断言（含 P3A/P3B/P3C/P3D 新增）+ 11 场景 + 7 Boss 全流程 + 5 属性 + 3 性能断言 | `npm run test:runtime` / `test:unit` / `test:scene` / `test:prop` / `test:boss` / `test:perf-logic` | ✅ 75/75 + 11/11 + 5/5 + 7/7 + 3/3 = **101/101**；0 引擎错误 |
| L2 属性/批量统计 | 500 种子 × 6 层 = 3000 层不变量（连通/房型约束/最远 Boss/死路/隐藏候选/finalize/交易/挑战/基座位置/半心范围/无 NaN/池合法）+ fast-check 500 次抽样 | `npm run test:prop`（`qa_tests` prop 套件 + `scripts/cli/property_tests.mjs`） | ✅ 500/500 种子，3000 层 0 违反；fast-check 500 runs PASS |
| L3 Web E2E | Playwright 关键路径（换角色/开局、暂停 tick 冻结、过门、X 模式）+ 失败四件套；关键路径连续 3 次稳定 | `npm run test:e2e`（`scripts/cli/e2e_playwright.mjs`） | ✅ 见质量报告 §8 |
| L3 浏览器回归 | P0 冒烟/五态视觉/选角/X 模式、P1 QA Bridge 13 项、真实 GPU + 375×667 触屏视口、WebAudio 输出端 RMS 自动化 | `web_*.mjs`、`qa/tools/web_bridge_check.mjs`、`qa/tools/web_gpu_mobile_qa.mjs`、`qa/tools/audio_qa.mjs` | ✅ 全通过（详见质量报告 §8） |
| L4 P3-S 小样本报告 | 12 局 GreedyBot（seeds 1–12，2400 tick 上限）健壮性/结果分布/道具协同频次 | `npm run test:p3-balance`（`scripts/cli/p3_balance_sample.mjs`） | ✅ 12 局 0 错误；写入 `docs/qa/balance-report.md`（非人类难度结论） |
| L4 性能 | 逻辑无头性能基线 + Web idle/play/testmode 基线 JSON、环境指纹、阈值 50fps 门禁 | `npm run test:perf-logic`、`npm run qa:perf`、`node qa/tools/config-guards.mjs --perf qa/reports/web_perf/perf.json` | ✅ 已采集并设门禁（本机数据见质量报告 §8） |
| CI | PR 快套件（19 步，含 `godot-import` 先于运行时套件）+ Nightly 全量（含 E2E 3 连、P1 验收、属性全量） | `npm run ci:quick` / `npm run ci:full`；`.github/workflows/ci.yml` | ⚠️ P3-S 轮本地全通过；P3-A 轮 `ci:quick` 两次前 16 步 PASS 后 `web-perf` FAIL（testmode 28.2/27.8<50；单独 `qa:perf` 曾 60.0/59.7/60.0 PASS，连续浏览器回归后波动，旧构建负载时 25.3 也失败，非 P3-A 回归；质量报告 §10.3）；**Boss 扩展后未重跑 ci:quick/ci:full**；2026-12-23 远端 CI 修复：run 51116913872 quick **19/19 PASS**（3 分 09 秒；hosted 帧率仅记录），详见质量报告 §12；nightly 未验证 |

## 3. 运行环境

| 项 | P0/P1 实测环境 |
|---|---|
| 操作系统 | Windows（win32） |
| Node.js / npm | v24.13.0 / 11.6.2（`engines: >=24 <25`） |
| Godot | 4.7.2.stable.official.ed1daf0bf，官方 `4.7.2.stable` 导出模板（`web_nothreads_release.zip`） |
| 浏览器 | Chrome 156.0.8078.80；P0/P1 回归用 puppeteer-core 25.6.0 + headless SwiftShader；P2 E2E/真实 GPU/音频用 playwright-core 1.66.1（D3D11 NVIDIA GeForce RTX 4060 Laptop GPU，375×667 触屏视口为模拟） |
| 属性测试工具 | fast-check 5.0.1（Node）；Python 3.12.12 本机存在但 pip 无法安装 Hypothesis，改由 Node fast-check 对 Godot 500 种子数据集做属性检查 |
| ffmpeg | 未用于 P2；录音/录屏未执行 |

CI 目标环境（GitHub Actions 工作流已配置）：ubuntu-latest + Node 24 + Godot 4.7.2（chickensoft-games/setup-godot v2 + 导出模板）+ 系统 Chrome；2026-12-23 起 GitHub Actions 远端已实跑 quick 并跑通（run 51116913872，质量报告 §12）；nightly 未验证；hosted runner 无 GPU，帧率只记录（`gateAdvisory`）。跨平台确定性未验证前，回放/金标摘要按平台标签隔离。本地 Windows 通过 `npm run ci:quick` / `npm run ci:full` 使用同一套脚本验证。

## 4. 环境变量约定

| 变量 | 适用脚本 | 说明 |
|---|---|---|
| `GODOT_BIN` | `scripts/build_web.mjs`、`scripts/cli/*.mjs` | Godot 4.7.2 可执行文件；未设置时回退查找 PATH 的 `godot`/`godot4`；版本非 4.7.2 时 CLI/构建明确退出 2/1 |
| `GODOT_TEMPLATES_DIR` | `scripts/build_web.mjs` | 可选，指向模板版本目录或其上级目录 |
| `GIT_COMMIT` | `scripts/build_web.mjs` | 可选，覆盖 `build-info.json` 的 `gitCommit` |
| `P1_BUILD_ID` | `scripts/cli/*.mjs` | 可选，覆盖失败包目录与 meta 中的 buildId（缺省取 `git rev-parse --short HEAD`，脏工作区加 `-dirty`） |
| `CHROME_PATH` | `qa/tools/web_*.mjs`、`record_demo.mjs` | 必填；缺失或不存在时清晰报错并退出 1 |
| `GAME_URL` | `web_*.mjs`（`web_bridge_check.mjs` 自起本地服务） | 可选，默认 `http://localhost:8080/`；也可用第一个位置参数覆盖 |
| `QA_OUT_DIR` | 所有产出报告的 QA 脚本、`web_bridge_check.mjs` | 可选，覆盖默认 `qa/reports/<脚本名>/` |
| `QA_FAILURE_DIR` | `web_bridge_check.mjs` | 可选，覆盖失败包根目录（默认 `qa/reports/failures/`） |
| `FFMPEG_PATH` | `record_demo.mjs` | 可选，默认 `ffmpeg` |

## 5. 入口与退出标准

### 5.1 P1 + P2 + P3-S 已完成/可用入口

- `npm run test:guards`：132 项全部 OK 退出 0，任一 FAIL 退出 1（仅静态契约）；`node qa/tools/config-guards.mjs --perf qa/reports/web_perf/perf.json` 追加第 133 项帧率阈值检查，当前环境 web-perf testmode 未过（见质量报告 §10.3）。
- `npm run build:web` / `npm run build:web:qa`：预设/版本/模板/产物校验；生产预设 `custom_features=""`，QA 预设 `custom_features="qa"`；写入 `build-info.json`（`qaBuild`/`preset`）。
- `npm run qa:bridge`（先构建两个 Web 版本，需 `CHROME_PATH`）：自起两个本地静态服务（随机空闲端口），校验生产构建 `typeof window.__TUANZI_QA__ === "undefined"`（加载后与开始游戏后）、QA 构建本地地址启用只读冻结 Bridge、`getBuildInfo` 版本、`getState` 摘要、真实键盘开始游戏与暂停期间 `tick` 不增长且恢复后继续增长；通过时退出 0、不写失败包，失败时退出 1 并在 `qa/reports/failures/` 写 `screenshot.png/console.log/log.txt/meta.json/digest.json/report.md`。
- `node scripts/cli/sim.mjs ...`：无头单进程仿真；退出码 0 成功，1 运行失败/摘要不一致，2 参数或未实现选项错误。
- `node scripts/cli/replay.mjs <replay.json>`：退出码 0 通过、1 不一致/运行失败、2 结构/参数错误、3 版本不匹配；失败自动写失败现场包。
- `node scripts/cli/trace_diff.mjs a.jsonl b.jsonl snapsA snapsB`：退出码 0 完全一致；1 有差异并输出首个差异 tick 与字段级 diff。
- `npm run verify:p1 -- --web`：P1 验收汇总（A 同种子重复/B 展示流隔离/录制回放/变异/失败包/C trace 字段定位/D 200 局独立新进程对照/Web Bridge）；结果写 `qa/reports/p1/verify-summary.json`，任一项失败退出 1。
- `godot --headless --path game -- --audit=generation --seeds=1-40`：生成审计 JSONL。
- `godot --headless --path game -- --smoke`：900 tick 脚本冒烟并断言。
- 负向校验：`CHROME_PATH` 缺失运行 `qa/tools/web_*.mjs` 退出 1；回放版本被改动后退出 3；未实现参数（`--contracts`/`--challenge` 非空、`--bot=random|explorer`）退出 2。
- `npm run test:runtime` / `test:unit` / `test:scene` / `test:prop` / `test:boss` / `test:perf-logic`：无头 Godot 运行时套件（`scripts/cli/p2_runtime_tests.mjs` 驱动 `game/qa_tests/qa_test_runner.tscn`），解析 `[qa] PASS/FAIL`，写 `qa/reports/p2/`；任一项失败或引擎 `ERROR/SCRIPT ERROR` 退出 1。
- `npm run test:property`：读 500 种子数据集 `qa/reports/p2/property-seeds.jsonl`，fast-check 500 次抽样 + 全量扫描，写 `qa/reports/p2/property.json`。
- `npm run test:e2e`：Playwright 关键路径（`scripts/cli/e2e_playwright.mjs`），写 `qa/reports/p2/e2e.json` 与失败/探针包 `qa/reports/p2/e2e-failures/`；可用 `--repeat=N` 控制每个关键用例的重复次数。
- `npm run qa:perf` + `--perf` 门禁：`qa/reports/web_perf/perf.json`（环境指纹 + 三模式帧率 + 阈值 50fps）；`npm run qa:gpu-mobile`：D3D11 硬件 GPU 检查 + 桌面/手机视口截图；`npm run qa:audio`：两条用户手势路径的 WebAudio 输出端 RMS 验证。
- `npm run assets:rebuild`：3 个新 Boss 基线（`extend_bosses.mjs`）→ 25 组 6 帧扩展 → 池道具图标（`extend_item_icons.mjs`，P3-S 新增 6 个）→ 72 键重画 → 222 键 HD 精修 → Godot `--import`；`npm run assets:import` 单独触发导入。
- `npm run test:p3-balance`：`scripts/cli/p3_balance_sample.mjs` 跑 GreedyBot 小样本并写 `docs/qa/balance-report.md` 与 `qa/reports/p3/balance-sample-summary.json`（原始 JSONL 被忽略）。
- `npm run ci:quick` / `npm run ci:full`：本地与 GitHub Actions 共用的 PR 快套件 / Nightly 全量编排。

### 5.2 P3-B～D 仍为计划项（尚未实现；P3-A 已完成）

- P3-S 已完成：24 件池道具/5 池/16 协同/1 套装/`BuildResolver`；半心红心/魂心；3 格商店与幸运折扣；安全宝藏/2 波挑战/恶魔交易（固定 devil）房；3 Boss 各 1 个数据表招式；快照/摘要/回放 v2（历史）。
- P3-A 已完成：3 章 6 层与规则化楼层图（生成器 v2）；安全宝藏/挑战/隐藏房沿用并加约束/候选；诅咒/牺牲房生成与骨架状态；章节横幅/楼层码/小地图图例；`snapshot-v3`/`digest-v3`/`replay-v3`；500 种子 × 6 层审计 0 违反。
- Boss 阵容扩展已完成：3 个原创 Boss（boss4/5/6）+ 6 层 Boss 各不相同 + 6 Boss × 3 招式 + 32×32 6 帧资产 + 版本 `ruleset-p3-4`/`content-p3-3`；`test:boss` 7/7、runtime 90/90、`qa:sprites` 222/25 组 PASS。
- P3-B～D 未实现：36 道具/24 协同/3 套装；Boss 池奖励/角色初始物；天使房与概率状态机；爆破隐藏门；诅咒/牺牲房完整支付与奖励；3 结局；6 挑战；4–6 契约与统一 `Modifiers`；每日种子/种子码/历史/档案/解锁；`ExplorerBot` 与批量矩阵报告。CLI 非空 `--contracts/--challenge` 与 `--bot=random|explorer` 仍报错退出 2。
- 跨平台确定性、实体手机真机、真实人耳听感评审与真人盲测/新系统真人试玩（需人工执行；自动化替代见质量报告 §8/§9）。
- 录屏/演示视频（`record_demo.mjs`）本轮未执行。

## 6. 测试数据与缺陷管理

- 固定样本：`qa/replay/example-replay-v3.json`（seed 42 / 朵朵 / ScriptedBot / 360 tick / `ruleset-p3-4`）；小样本 seeds 1–12（`docs/qa/balance-report.md`）；`scripts/cli/verify_p1.mjs` 固定种子集（20261222、42、777、1000–1199）；`--audit=generation` P3-A 实测 seeds 1–500 × 6 层 = 3000 层；属性数据集写 `qa/reports/p2/property-seeds.jsonl`。
- 临时产物：`qa/reports/p2/`、`qa/reports/audio_qa/`、`qa/reports/web_gpu_mobile/`、`qa/reports/web_perf/`、`qa/reports/p1/`、`qa/reports/replays`、`qa/reports/traces/`、`qa/reports/failures/` 均在 `.gitignore` 覆盖的 `qa/reports/` 下，不入库。
- 缺陷单：模板与用例见 `docs/qa/bug-report.md`；已修复项（BUG-0001/0002/0003/0006/0007）保留修复前证据与回归结果；未复现疑点不写成确认缺陷。
- 实测报告：`docs/qa/quality-report.md`（P1 + P2 + P3-S + P3-A + Boss 扩展 + P3-B/C/D 报告，§13 当前；§12 为远端 CI 修复）、`docs/determinism.md`（规格与验收表，§15 当前）、`docs/qa/balance-report.md`、`docs/qa/p3-sweep-report.md`、`docs/adr/0001-p3-s-item-pools-and-build.md`、`docs/adr/0002-p3-s-half-heart-shop-and-deal.md`、`docs/adr/0004-map-generation-rules.md`、`docs/adr/0005-p3-a-extra-bosses.md`、`docs/adr/0006-health-economy-and-deals.md`、`docs/adr/0007-modifiers-meta-progression.md`、`docs/adr/0008-p3-b-items-synergies-sets.md`。

## 7. 风险与依赖

| 风险 | 影响 | 缓解 |
|---|---|---|
| 静态守卫被误当运行时测试 | 质量结论虚高 | 守卫注释/文档/报告均声明“静态契约检查”；运行时以 `verify_p1`、`web_bridge_check` 与 QA 报告为准 |
| 本机 Chrome/Godot 版本差异 | 浏览器/摘要结果波动 | `GODOT_BIN`/`CHROME_PATH` 显式注入；版本写入 `build-info.json`/回放头部；版本不匹配回放退出 3 |
| 无头 WebGL 使用 SwiftShader | 性能基线不代表真实 GPU | 性能门禁仍基于 SwiftShader 基线；另设 `web_gpu_mobile_qa.mjs` 在真实 D3D11 GPU 上验证渲染器/画面/游玩帧率（见质量报告 §8） |
| 真实 GPU 标题页偶发掉帧 | 标题首屏观感 | D3D11 headless 实测标题 rAF 采样出现 p90 长帧（23.8–34.7fps），点击后/游玩 60fps；已在报告中列为观察项，未定位是否 headless 特有 |
| 实体手机与真人听感/盲测未执行 | 移动端真机与主观体验结论缺失 | 仅做 375×667 触屏视口模拟与 WebAudio 输出端 RMS 自动化；真人听感/盲测/实体手机需人工执行，未在文档中宣称通过 |
| 跨平台浮点差异 | 回放摘要跨平台不一致 | 回放头部绑定 `godotVersion`；当前只声明同构建/本机；跨平台须另行验证后写入文档 |
| 浏览器极短按键落在两帧之间 | 自动化键盘输入偶发丢失 | `Controls._input` 事件缓冲 + 锁存，确保至少一个固定 tick 消费按下边沿；`web_bridge_check` 实测 |
| 生成器原型行为（分支房未 finalize） | 追加房间缺少装饰/特殊房型 | **P3-S 修复 BUG-0005；P3-A 生成器 v2 改为所有房间统一 finalize**；500 种子 × 6 层 = 3000 层审计 0 违反 |
| P3-A 新系统改变规则/摘要 | 旧回放/归档摘要失效 | 规则/内容版本升 `ruleset-p3-3`/`content-p3-2`，快照/摘要/回放升 v3；旧 v2 文件替换为 `example-replay-v3.json`/`replay-v3.schema.json`；旧回放退出码 3 |
| Boss 扩展改变规则/内容 | 旧 `ruleset-p3-3` 回放/摘要失效 | 规则/内容升 `ruleset-p3-4`/`content-p3-3`，结构仍 v3；示例回放重录并拒绝旧规则；新增 boss4/5/6 的招式/AI/资产守卫与 boss 7/7 流程 |
| P3-S 模拟平衡不代表真人体验 | 误把 GreedyBot 数据当难度结论 | `docs/qa/balance-report.md` 明确标注 12 局小样本与 Bot 局限；P3-D 才做批量矩阵；未宣称人类通关率 |
| AI 生成代码与资产 | 公开合规追问 | `docs/ai-usage.md` 如实声明；用户确认授权与查重 |

## 8. P3-B/C/D 历史实现与实测（v0.5.0 / ruleset-p3-5，2026-12-23）

- 范围：36 件池道具（8 主动）/24 协同/3 套装/角色初始物；天使/恶魔交易、炸弹破岩/隐藏门、诅咒/牺牲支付；`Modifiers`/5 契约/6 挑战/3 结局/种子码/每日/档案/历史/解锁/`ExplorerBot`/标题 UI/批量仿真。
- 设计文档：`docs/item-catalog.md`、`docs/adr/0006-health-economy-and-deals.md`、`0007-modifiers-meta-progression.md`、`0008-p3-b-items-synergies-sets.md`；规格/实测 `docs/determinism.md` §15；质量报告 §13。
- 实测入口与结果：
  - `npm run test:guards` **135/135**（静态，非运行时）；`npm run test:runtime` **101/101**（unit 75、scene 11、prop 5、boss 7、perf 3）；`npm run test:prop` 3000 层 0 违反；`npm run test:smoke` PASS；`npm run qa:sprites` 234 张/25 组；`qa:hero-art` PASS。
  - `node scripts/cli/replay.mjs qa/replay/example-replay-v4.json` PASS（seed 42/360 tick；initial `504679e01ae57ae2…`，final `00938ae02a437994…`）。
  - `npm run test:p3-sweep`：26 局小矩阵（3 角色 × 5 种子 ExplorerBot 基线 + 6 挑战 + 3 契约 + 2 每日，maxTicks 7200）→ **0 通关 / 16 死亡 / 10 超时 / 0 错误**，4 局到第 2 层；报告 `docs/qa/p3-sweep-report.md`、`p3-sweep-summary.json`、`p3-sweep-runs.csv`；原始 JSONL 在 `qa/reports/p3/`（忽略）。Bot 是规则代理，不代表人类通关率。
  - `npm run test:p3-balance`：重跑 GreedyBot 12 局报告（见 `docs/qa/balance-report.md`）。
- 未执行/限制：浏览器 E2E-09～13（标题元信息/种子码输入、档案刷新持久化、清空历史）、`ci:quick`/`ci:full`、GPU/音频、`verify_p1` 200 局重验收；部分新协同/被动仅有组合断言；诅咒房进入支付未做独立场景；`ExplorerBot` 未优化复杂 Boss 躲避。以上不得写成已验证。

## 9. P3-L 与 P3 质量缺口当前实现（v0.6.0 / ruleset-p3-6，2026-12-23）

- 范围：糖糖（隐藏角色）、宝库房、雷暴套装、凶暴词缀；E2E-09～13、新协同/被动独立行为断言、诅咒房进入支付场景；修复霜星+暴风雪霜爆重复触发。
- 设计：`docs/adr/0009-p3-l-expansion.md`、`docs/adr/0010-p3-quality-gaps.md`；确定性规格 `docs/determinism.md` §16；质量报告 §14。
- 实测：
  - `npm run test:guards` **135/135**（静态，非运行时）；`npm run test:runtime` **110/110**（unit 83、scene 12、prop 5、boss 7、perf 3），0 引擎错误。
  - `npm run test:prop` 500 种子×6 层 = 3000 层 0 违反；`npm run test:smoke` PASS；`npm run qa:sprites` **246 张/27 组**；`npm run qa:hero-art` **48/48**；`npm run qa:bridge` **13/13**。
  - `node scripts/cli/replay.mjs qa/replay/example-replay-v5.json` PASS（seed 42/朵朵/ScriptedBot/360 tick/`ruleset-p3-6`；final `e33ce5009c2b9f07179fffbef3827650812958e74d9811016fe56f1cba13895f`，6 checkpoints）。
  - `node scripts/cli/e2e_playwright.mjs --suite=p3d`：**5/5 PASS**（每日/历史、种子码、契约/6 挑战、档案持久化/清空确认、HUD 字段；P3-D 用例 repeat=1，关键路径仍默认 3 连）。
- 明确未做：深层模式、AI 失败分诊、真人试玩、平衡评审、`test:p3-sweep`/`test:p3-balance` 重跑、nightly/跨平台/GPU/音频/实体手机。v0.5.0 的 sweep/balance 报告只作历史样本。

## 10. P4 四阶段改进（v0.7.0 / ruleset-p4-1，2026-12-25）

- 范围：四阶段改进全部落地（缺陷修复 / 可玩性外壳 / 内容加厚 / 验证交付），详见 `IMPROVEMENT-PLAN.md`、质量报告 §16、`docs/determinism.md` §17。
- 测试层次：
  - 静态守卫 144 项（新增 P4 文案/每日固定池/魂心规则/拾魂罐/挑战初始道具/界面/设置/输入/内容/深层/精灵数量等检查）。
  - 运行时 125 项（新增 `P4-HP-01/02/03`、`P4-HOOK-01`、`P4-CHALLENGE-01`、`P4-DAILY-01`、`P4-SETTINGS-01`、`P4-INPUT-01`、`P4-ITEMS-01/02`、`P4-SYNERGY-01`、`P4-DEEP-01`、`P4-TERRAIN-01`、`P4-ENEMY-01`）。
  - 属性：500 种子×6 层生成审计（含房间模板/冰/熔岩地形）0 违反。
  - 浏览器 E2E：18/18（critical 4 用例×3 连 + P3-D 6 用例，新增 `p4_mouse_ui` 鼠标 UI 用例）；过门寻路改为 QA Bridge 只读 `room.grid/player` + BFS + 门记忆，不再依赖随机房型直线可达。
  - Web/DOM：`web_smoke` 0 错误、`web_test_x` 标题/局内 X 测试模式日志与 0 错误；`qa:bridge` 13/13。
  - 截图：`docs/art/screenshots/` 11 张（主菜单/选角/新手提示/对局/暂停信息/暂停构筑/设置/档案 3 页/测试模式构筑页）。
- 未执行：真人试玩（计划见 `docs/qa/playtest-plan.md`）、真实 GPU/音频 RMS 复跑、`verify:p1 --web` 200 局、nightly、跨平台、实体手机/移动端触控。

## 11. P5 视觉升级 M1–M5（2026-12-25，表现层/资产）

- 静态守卫 146 项（新增 P5-M1/P5-M2～M5：整数缩放、post_grade shader、画质档位、环境粒子/危险地形、12 帧角色、306 资产、2× 资产包/1920 窗口、场景道具/房型纹章/前景接线）。
- 运行时 125 项保持全绿（unit 98、scene 12、prop 5、boss 7、perf 3）；规则/回放/摘要不变。
- 资产 QA：`qa:hero-art` 96/96（12 帧/剪影/色数/四角）；`qa:sprites` 306 张（角色 12 帧、敌人 6 帧、27 组）、全整数缩放；`build_2x_assets.mjs` 306 键 2× 包。
- 浏览器：`web_smoke`、`web_test_x`、`web_char_select`、`qa:bridge` 0 错误；1920×1080 与 960×540 截图 0 控制台错误；`docs/art/screenshots/` 更新为 1920 实机图；E2E 关键回归 `p4_mouse_ui` 通过（完整 18/18 见提交记录）。
- 未验证：真实 GPU 帧率/音频 RMS、nightly、跨平台、真人试玩、实体手机。

## 12. P5-M6 探索式小地图（2026-12-26，纯表现层）

- 静态守卫 147 项（新增 P5-M6：`minimap_view.gd` 锚点规则/隐藏房/图标/188×142 面板/HUD 接线/旧 148×52 移除）。
- 运行时 128 项（unit 101：新增 `P5-MAP-01` 初始只显示起点+邻房轮廓与隐藏房保护、`P5-MAP-02` 清房解锁宝箱轮廓/战斗中不揭示/隐藏房解锁后显示/连廊、`P5-MAP-03` 全房型图标映射与放大尺寸）。
- 浏览器：E2E 18/18、bridge 13/13、`web_smoke`/`web_test_x`/`web_char_select` 0 错误（运行结果见质量报告 §18）；1920×1080 截图重录并新增开局/全图小地图截图。
- 未验证：真人试玩、实体手机、真实 GPU 帧率、低端机小地图绘制性能专项、nightly、跨平台。
