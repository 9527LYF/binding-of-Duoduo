# 测试用例与自动化检查清单

> 更新：2026-12-21（P0）。状态说明：✅ 本轮实测通过；⚠️ 可运行但只观察/不算通过依据；⏳ 计划中（P1–P2，未实现）；❌ 本轮未执行。
> 实测环境与数字详见 `docs/qa/quality-report.md`。

## A. P0 静态守卫与资产检查

| ID | 检查项 | 入口 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-GUARD-001 | 配置守卫全量（数据集合、常量、接线、资产索引、去 IP、README 致敬句、字体许可、文档与入口存在） | `npm run test:guards` | 全部 OK，退出码 0 | ✅ 全部通过（具体条目数见质量报告） |
| TC-GUARD-002 | `--perf` 指向不存在文件时失败 | `node qa/tools/config-guards.mjs --perf <missing>` | 报「文件不存在」并退出 1 | ❌ 未执行（P2 性能门禁时补测） |
| TC-GUARD-003 | 去 IP 负向校验：文件/文本出现旧 IP 黑名单词时守卫失败 | 临时注入黑名单词后运行 `config-guards.mjs` | 旧 IP 命中检查 FAIL | ❌ 本轮未做破坏性注入实验（仅验证当前仓库命中为 0） |
| TC-ART-001 | 角色 HD 精灵 QA：12 张 24×26、色数、semi=0、四角透明、剪影差异 > 0.10 | `npm run qa:hero-art` | 输出 `hero art QA: PASS`，退出码 0 | ✅ 12/12 OK；剪影 0.192 / 0.268 / 0.296 |
| TC-ART-002 | 精灵与 HUD 缩放/调色板 QA | `npm run qa:sprites` | 输出 PASS，退出码 0 | ✅ 通过 |
| TC-ART-003 | 重画/精修脚本可重跑 | `npm run assets:redraw` → `npm run assets:refine` | 生成 `redraw_report.json`（41 行）与 `refine_report.json`（109 键 / 94 refined） | ✅ 本轮按顺序重跑成功（未做跨机器字节级比对） |
| TC-ART-004 | 种子预览脚本可运行 | `node qa/tools/hero_seed.mjs`、`node qa/tools/seed_preview.mjs` | 退出码 0，输出到 `qa/reports/` | ✅ 本轮通过（输出仅本地，不入库） |

## B. 构建与运行入口

| ID | 检查项 | 入口 / 前置 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-BUILD-001 | 全新依赖安装 | `npm ci` | 退出码 0，安装 puppeteer-core 25.6.0 及其依赖 | ✅ 本轮在新仓库执行成功 |
| TC-BUILD-002 | Web 构建（Godot 4.7.2 + 模板） | `$env:GODOT_BIN=...; npm run build:web` | 退出码 0，产出 `index.html/wasm/pck` 与 `build-info.json` | ✅ 导出成功，9 个产物约 43.1 MB |
| TC-BUILD-003 | 缺少 `GODOT_BIN`/Godot 不在 PATH | `npm run build:web` | 清晰报错并退出 1 | ❌ 未在本机做负向执行（脚本含显式错误分支，代码审阅通过） |
| TC-BUILD-004 | Godot 版本不匹配或模板缺失 | 指向非 4.7.2 或空模板目录 | 打印版本/模板错误并退出 1 | ❌ 未执行负向实验 |
| TC-BUILD-005 | 全新克隆复验（按 README 步骤） | 本地 `git clone` 到临时目录 → `npm ci` → `node qa/tools/config-guards.mjs` → `node scripts/build_web.mjs` | 536 个跟踪文件、守卫 86/86、构建退出码 0、`gitDirty=false`、构建后 `git status` 干净 | ✅ 通过（LF 克隆产物 43,093,566 字节） |
| TC-RUN-001 | 无头自检 `--smoke` | `godot --headless --path game -- --smoke` | 退出码 0，打印房型/尺寸/状态 | ✅ 退出码 0（⚠️ 只打印不断言，不作为通过依据） |
| TC-RUN-002 | 本地静态服务器 | `npm run serve:web` | 监听 8080 并能被 Chrome 加载 | ✅ 配合下列浏览器用例通过 |

## C. 浏览器回归（真实 Chrome headless + SwiftShader）

| ID | 检查项 | 入口 / 前置 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-WEB-001 | `CHROME_PATH` 缺失负向校验 | 清除 `CHROME_PATH` 后运行 `node qa/tools/web_smoke.mjs` | 清晰中文错误提示，退出码非 0 | ✅ 退出码 1，提示设置 `CHROME_PATH` |
| TC-WEB-002 | Web 冒烟：加载、截图、回车开局、移动/射击 | 启动 `serve:web` 后运行 `node qa/tools/web_smoke.mjs` | canvas 960×540 可见，控制台/页面/请求错误 0，3 张截图非空 | ✅ 0 错误，3 张截图（标题/游戏内/动作） |
| TC-WEB-003 | 五态视觉回归 + 手机视口 | `node qa/tools/web_visual_qa.mjs` | 6 张截图 >1000 字节、0 错误、`visual_qa_report.json` pass=true | ✅ `visual QA: PASS`，6/6 截图，0 错误 |
| TC-WEB-004 | 标题页换角色回归 | `node qa/tools/web_char_select.mjs` | 左右切换产生不同标题画面，能开局并返回标题再选择，0 错误 | ✅ 3 个标题变体（共 4 状态）、0 错误、退出码 0 |
| TC-WEB-005 | `X` 测试模式诊断 | `node qa/tools/web_test_x.mjs` | 截图哈希对比 + 控制台错误检查 | ❌ 本轮未执行（P0 验收不依赖） |
| TC-WEB-006 | 帧率采样 | `node qa/tools/web_perf.mjs` | 输出 idle/play/testmode 采样 | ❌ 本轮未采新数据；旧数据不沿用；P0 不设为门禁 |
| TC-WEB-007 | 人工目视抽查 | 查看 `qa/reports/web_smoke/web_title.png`、`web_play.png` | 标题显示「朵朵的结合」，中文像素字体正常，三角色为新原创外观 | ✅ 已目视确认（截图不入库） |

## D. 计划用例（P1–P2，⏳ 尚未实现）

| ID | 计划用例 | 验收口径 |
|---|---|---|
| TC-DET-001 | 固定种子 `gen_floor` 连续 100 次摘要一致 | 0 mismatch |
| TC-DET-002 | 同回放连跑 3 次 checkpoint 摘要一致 | 3/3 一致 |
| TC-DET-003 | 改 1 个输入事件后回放定位首次偏差 tick 与字段 diff | 可定位 |
| TC-DET-004 | 重开后状态全等；连续 200 局无崩溃/无状态泄漏 | 全部通过 |
| TC-DET-005 | 玩法随机调用点清零（`math_random()` 仅允许表现/音频独立流） | 静态扫描 + 运行时校验 |
| TC-IN-001 | `Controls` 输入抽象 LIVE/REPLAY/SCRIPT 一致性 | 每 tick 输入快照可序列化 |
| TC-UNIT-001 | 规则/数值/公式/状态机单测 | GdUnit4/GUT `[N]` 条全部通过（待选型） |
| TC-PROP-001 | 500 种子不变量（连通性、资源非负、出生点边界、道具池不发非法物品等） | 全部通过或有登记的已知问题 |
| TC-SCENE-001 | Boss 核心周期、上锁箱、商店、连击、过门、死亡/重开/胜利场景 | 全部通过 |
| TC-E2E-001 | Playwright/浏览器关键路径（开局、换角色、过门、拾取、暂停、结算） | 每条路径独立用例并进 CI |
| TC-PERF-001 | idle/play/testmode 基线 JSON + 阈值门禁 + 环境指纹 | 实测后回填 `[x]` fps，不沿用旧数字 |
| TC-CI-001 | PR 快套件 + Nightly 全量（单测 + 快测 50 种子 + 冒烟；夜间 500–1000 种子 + 仿真 + E2E + 性能） | 绿，报告/现场包可下载 |
| TC-DOC-001 | 每次发布核对 README/文档数字与报告一致 | 无编造数字、无旧 IP 词 |

## E. 判定规则

- 任何自动化检查失败即整条用例 FAIL，不通过「部分通过」口径。
- 静态守卫通过 ≠ 玩法正确；`--smoke` 退出 0 ≠ 测试通过；`web_perf.mjs` 采样 ≠ 性能达标。
- 未执行/未测项必须标注 ❌ / ⏳，不得在 README、报告或简历中写成已验证。
