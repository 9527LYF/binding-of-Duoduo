# 测试计划（P1 更新）

> 版本：v0.2（2026-12-22）｜ 状态：**P0 工程底座 + P1 确定性核心** 可用；P2（单元/属性/场景/E2E 分层、CI、性能门禁）尚未实现。
> 文中 `[N]` / `[待测]` 为后续阶段回填占位，不代表已有数字；P1 实测数字统一见 `docs/qa/quality-report.md` 与 `docs/determinism.md` §9。

## 1. 目标与范围

- **被测对象**：《朵朵的结合》Godot 4.7.2 工程（`game/`）、Web 导出产物、确定性 CLI/回放/失败包、QA 工具链（`qa/tools/`、`scripts/cli/`、`scripts/build_web.mjs`）。
- **质量目标**：
  1. 配置/数据/接线/资产/命名/确定性契约不回归（静态配置守卫，110 项）。
  2. 可复现构建：全新克隆按 README 能构建生产 Web 与 WebQA；`build-info.json` 可追溯；生产构建不含 QA Bridge。
  3. 浏览器可运行：标题、开局、移动、射击、角色选择、五态画面、暂停冻结在真实 Chrome 中无控制台错误。
  4. （P1 已实现）确定性：同一构建 + 同种子 + 同初始配置 + 同输入脚本 → 同逻辑快照摘要；可录制回放、可检测变异、可定位首个差异 tick 与字段级 diff、失败自动留下现场包。
  5. （P2 待实现）单元/属性/场景/E2E/性能分层自动化与 CI/缺陷回归闭环。
- **不在范围**：多人联机、在线服务、云存档、商业化支付、旧版原型源码。

## 2. 测试分层与现状

| 层级 | 内容 | 工具/入口 | 现状 |
|---|---|---|---|
| L0 静态配置守卫 | 数据集合/常量/接线点/资产索引/重画与精修报告/去 IP/README 致敬唯一性/字体许可/必需文档 + **P1 随机/输入/tick/摘要/回放/失败包/WebQA Bridge 规则** | `npm run test:guards`（`qa/tools/config-guards.mjs`） | ✅ 110 项全通过（**静态检查，不是单元测试**） |
| L0 像素资产 QA | 角色 HD 尺寸/颜色/半透明/剪影差异；精灵与图标缩放/调色板 | `npm run qa:hero-art`、`npm run qa:sprites` | ✅ 可运行（P0 结果保留） |
| L1 无头冒烟 | `--smoke` 固定种子 900 tick 脚本场景 + 真实断言 | `godot --headless --path game -- --smoke` | ✅ 已断言（失败退出码 1） |
| L1 确定性/回放（CLI） | 同种子重复、presentation 流隔离、录制→回放 3 次、变异检测、版本拒绝、trace 首错定位、失败包 | `node scripts/cli/verify_p1.mjs [--web]`（包装 `sim.mjs`/`replay.mjs`/`trace_diff.mjs`） | ✅ P1 验收脚本；结果在 `qa/reports/p1/` |
| L1 无头批量仿真 | 200 局单进程混合 Bot/角色/种子 + 独立新进程初始快照逐局对照 | `sim.mjs --seeds=1000-1199 --character=rotate --bots=none,greedy --max-ticks=600`（由 `verify_p1.mjs` 驱动） | ✅ 已实测（结果见质量报告） |
| L2 生成审计 | 房间图连通/尺寸/边界/门/位置静态检查 + 追加分支房观测 | `node scripts/cli/sim.mjs --audit=generation --seeds=a-b` | ✅ 已实现并用于 P1 排查 |
| L2 运行时单元测试 | 规则/数值/状态机/公式（GdUnit4 或 GUT，待验证 Godot 4.7.2 兼容） | 待引入（P2） | ❌ 尚未实现 |
| L2 属性/批量统计 | Python + Hypothesis 500 种子不变量与统计 | 待建设（P2） | ❌ 尚未实现 |
| L3 Web E2E | P0 冒烟/视觉/选角/测试模式 + P1 QA Bridge（生产无 Bridge / QA 只读 Bridge / 暂停 tick 冻结） | `web_smoke.mjs`、`web_visual_qa.mjs`、`web_char_select.mjs`、`web_test_x.mjs`、`web_bridge_check.mjs` | ⚠️ P1 已有 Bridge 浏览器验收；Playwright/用例化/CI 属 P2 |
| L4 性能 | idle/play/testmode 帧率采样、基线 JSON、阈值门禁 | `web_perf.mjs` + `config-guards.mjs --perf` | ⚠️ 仅采样脚本；P1 未采性能基线、未给性能结论 |
| CI | PR 快套件 + Nightly 全量 | GitHub Actions（P2） | ❌ 尚未实现 |

## 3. 运行环境

| 项 | P0/P1 实测环境 |
|---|---|
| 操作系统 | Windows（win32） |
| Node.js / npm | v24.13.0 / 11.6.2（`engines: >=24 <25`） |
| Godot | 4.7.2.stable.official.ed1daf0bf，官方 `4.7.2.stable` 导出模板（`web_nothreads_release.zip`） |
| 浏览器 | Chrome 156.0.8078.80（puppeteer-core 25.6.0，headless + SwiftShader WebGL） |
| ffmpeg | 仅 `record_demo.mjs` 可选，未用于 P1 验收 |

CI 目标环境（未实现）：Linux runner + 固定 Node/Godot 版本；跨平台确定性未验证前，回放/金标摘要按平台标签隔离。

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

### 5.1 P1 已完成/可用入口

- `npm run test:guards`：110 项全部 OK 退出 0，任一 FAIL 退出 1（仅静态契约）。
- `npm run build:web` / `npm run build:web:qa`：预设/版本/模板/产物校验；生产预设 `custom_features=""`，QA 预设 `custom_features="qa"`；写入 `build-info.json`（`qaBuild`/`preset`）。
- `npm run qa:bridge`（先构建两个 Web 版本，需 `CHROME_PATH`）：自起两个本地静态服务（随机空闲端口），校验生产构建 `typeof window.__TUANZI_QA__ === "undefined"`（加载后与开始游戏后）、QA 构建本地地址启用只读冻结 Bridge、`getBuildInfo` 版本、`getState` 摘要、真实键盘开始游戏与暂停期间 `tick` 不增长且恢复后继续增长；通过时退出 0、不写失败包，失败时退出 1 并在 `qa/reports/failures/` 写 `screenshot.png/console.log/log.txt/meta.json/digest.json/report.md`。
- `node scripts/cli/sim.mjs ...`：无头单进程仿真；退出码 0 成功，1 运行失败/摘要不一致，2 参数或未实现选项错误。
- `node scripts/cli/replay.mjs <replay.json>`：退出码 0 通过、1 不一致/运行失败、2 结构/参数错误、3 版本不匹配；失败自动写失败现场包。
- `node scripts/cli/trace_diff.mjs a.jsonl b.jsonl snapsA snapsB`：退出码 0 完全一致；1 有差异并输出首个差异 tick 与字段级 diff。
- `npm run verify:p1 -- --web`：P1 验收汇总（A 同种子重复/B 展示流隔离/录制回放/变异/失败包/C trace 字段定位/D 200 局独立新进程对照/Web Bridge）；结果写 `qa/reports/p1/verify-summary.json`，任一项失败退出 1。
- `godot --headless --path game -- --audit=generation --seeds=1-40`：生成审计 JSONL。
- `godot --headless --path game -- --smoke`：900 tick 脚本冒烟并断言。
- 负向校验：`CHROME_PATH` 缺失运行 `qa/tools/web_*.mjs` 退出 1；回放版本被改动后退出 3；未实现参数（`--contracts`/`--challenge` 非空、`--bot=random|explorer`）退出 2。

### 5.2 后续阶段计划（P2/P3，占位未完成）

- 单元测试：[N] 条全部通过（GdUnit4/GUT 选型后回填）；测试辅助 `TestRunFactory/assert_snapshot_equal/apply_actions`。
- 属性测试：500 种子不变量（房间连通/边界/无 NaN/资源非负等）通过或有登记的已知问题。
- E2E：Playwright 用例化、关键用例连续 3 次稳定、失败带 `screenshot.png + trace.zip + console`。
- 性能：逻辑无头性能基线 + Web 性能基线/阈值门禁；具体数值 `[待测]`，不沿用旧记录。
- CI/Nightly：PR 快套件与 Nightly 全量均可运行并上传 JSONL/报告/失败包。

## 6. 测试数据与缺陷管理

- 固定样本：`qa/replay/example-replay-v1.json`（seed 42 / 朵朵 / ScriptedBot / 360 tick）；`scripts/cli/verify_p1.mjs` 固定种子集（20261222、42、777、1000–1199）；`--audit=generation` 当前实测 seeds 1–40（可扩展）。
- 临时产物：`qa/reports/p1/`、`qa/reports/replays`、`qa/reports/traces/`、`qa/reports/failures/` 均在 `.gitignore` 覆盖的 `qa/reports/` 下，不入库。
- 缺陷单：模板与用例见 `docs/qa/bug-report.md`；已修复项（BUG-0001/0002/0003/0006/0007）保留修复前证据与回归结果；未复现疑点不写成确认缺陷。
- 实测报告：`docs/qa/quality-report.md`（P1 报告）、`docs/determinism.md`（规格与验收表）。

## 7. 风险与依赖

| 风险 | 影响 | 缓解 |
|---|---|---|
| 静态守卫被误当运行时测试 | 质量结论虚高 | 守卫注释/文档/报告均声明“静态契约检查”；运行时以 `verify_p1`、`web_bridge_check` 与 QA 报告为准 |
| 本机 Chrome/Godot 版本差异 | 浏览器/摘要结果波动 | `GODOT_BIN`/`CHROME_PATH` 显式注入；版本写入 `build-info.json`/回放头部；版本不匹配回放退出 3 |
| 无头 WebGL 使用 SwiftShader | 帧率不代表真实 GPU 性能 | P1 不做性能结论；性能门禁 P2 设环境门槛 |
| 跨平台浮点差异 | 回放摘要跨平台不一致 | 回放头部绑定 `godotVersion`；当前只声明同构建/本机；跨平台须另行验证后写入文档 |
| 浏览器极短按键落在两帧之间 | 自动化键盘输入偶发丢失 | `Controls._input` 事件缓冲 + 锁存，确保至少一个固定 tick 消费按下边沿；`web_bridge_check` 实测 |
| 生成器原型行为（分支房未 finalize） | 追加房间缺少装饰/特殊房型 | 已运行时复现并登记 BUG-0005；P1 不改玩法，P3-A 修管线并加不变量测试 |
| AI 生成代码与资产 | 公开合规追问 | `docs/ai-usage.md` 如实声明；用户确认授权与查重 |
