# 测试用例与自动化检查清单

> 更新：2026-12-22（P2 完成）。状态：✅ 实测通过；⚠️ 仅作观察/辅助或仅静态检查；⏳ 计划中（P3 未实现）；❌ 本轮未执行或需人工。
> 实测环境与数字详见 `docs/qa/quality-report.md`（P1 + P2）与 `docs/determinism.md` §9。

## A. 静态守卫与资产检查（P0 延续 + P1/P2 扩展）

| ID | 检查项 | 入口 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-GUARD-001 | 配置守卫全量（P0 数据/常量/资产/去 IP/字体/文档 + P1 RNG/Input/tick/摘要/回放/失败包/WebQA + P2 6 帧覆盖与播放接线/--perf） | `npm run test:guards` | 全部 OK，退出码 0 | ✅ 112/112 通过（静态检查，非单元测试）；带 `--perf` 时 113/113 |
| TC-GUARD-002 | `--perf` 指向不存在文件时失败 | `node qa/tools/config-guards.mjs --perf <missing>` | 报「文件不存在」并退出 1 | ✅ 退出 1，输出 `文件不存在` |
| TC-GUARD-003 | 去 IP 负向校验 | 临时注入黑名单词后运行守卫 | 旧 IP 命中检查 FAIL | ✅ 临时探针文件使公开文本去 IP 检查 FAIL、退出 1；探针已删除，未提交 |
| TC-GUARD-004 | `math_random`/`seed_run` 清零与业务直接随机调用清零 | `npm run test:guards` | 命中 0；仅 `rng.gd` 可用 `RandomNumberGenerator` | ✅ 0 / 0 |
| TC-GUARD-005 | 玩法代码直接 `Input.is_action_*` 清零 | 守卫规则 | 仅 `autoload/controls.gd` 白名单 | ✅ 0 |
| TC-GUARD-006 | `presentation` 流白名单 | 守卫规则 | 仅 `rng.gd/audio_director.gd/game_state.gd/effects.gd` 出现字面量 | ✅ |
| TC-ART-001 | 角色 HD 精灵 QA（6 帧） | `npm run qa:hero-art` | PASS，36/36（3 角色 × 2 朝向 × 6 帧） | ✅ 36/36：24×26、色数 ≤14、semi=0、四角透明、剪影差异 0.192/0.268/0.296、每组 6 帧互异 |
| TC-ART-002 | 精灵 197 张 / 22 组 6 帧 / HUD 缩放 QA | `npm run qa:sprites` | 退出码 0，6 帧覆盖 PASS | ✅ 197 张、>32 色 0 张、HUD 非整数缩放失败 0、22 组 × 6 帧 PASS、退出 0 |
| TC-ART-003 | 6 帧扩展/重画/精修/导入流水线可重跑 | `npm run assets:rebuild` | 退出 0，产物与索引一致 | ✅ extend +24 角色帧 / +64 敌人帧；redraw 65 键；refine 197（182 变化）；`godot --import` PASS |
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
| TC-RUN-003 | 参数/未实现选项负向 | `sim.mjs --bot=explorer` / `--contracts=x` / `--challenge=x` | 明确报错并退出 2，不假装支持 | ✅（P3 功能仍未实现） |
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
| TC-DET-001 | 同种子 + 同 ScriptedBot 连续 3 次摘要一致 | `verify_p1.mjs` P1-DET-01 | 3/3 initial/final 摘要一致 | ✅ final `6437133abd88f976…`（seed 20261222，600 tick） |
| TC-DET-002 | 表现流隔离 | `verify_p1.mjs` P1-DET-02 | 每 tick 额外 100 次 `presentation` 随机，摘要不变 | ✅ 与基线相同 |
| TC-DET-003 | GreedyBot 同种子连续 3 次摘要一致 | `verify_p1.mjs` P1-DET-03 | 3/3 一致 | ✅ death @1186 tick，final `20e77f5672777ca6…` |
| TC-DET-004 | 单进程 200 局（none+greedy 混合/角色轮换）无错误 | `verify_p1.mjs` P1-SIM-01 | 200 行 JSONL，0 error，0 失败包，两类 Bot 均出现 | ✅ 200/200 timeout，0 error；不作为通关率/难度数据 |
| TC-DET-005 | 200 局初始快照 == 独立新进程同种子/角色初始快照 | `verify_p1.mjs` P1-DET-04 | 200/200 一致 | ✅ compared=200/200，mismatches=0 |
| TC-DET-006 | 生成审计（连通/分支房/15×9 边界） | `sim.mjs --audit=generation --seeds=1-40`；P2 扩展到 1–500 | 连通性/边界/门/位置 0 违反 | ✅ P2 500 种子 ×3 层 = 1500 层 violations=0（连通性断言已加入 `_audit_floor`） |
| TC-IN-001 | SCRIPT 与 REPLAY 逐 tick 动作快照一致 | `verify_p1.mjs` P1-IN-01 | 逐字节一致 | ✅ 66,130 bytes |
| TC-REPLAY-001 | 录制 ScriptedBot → 回放 3 次 | `verify_p1.mjs` P1-REPLAY-01 | 3/3 通过、摘要一致 | ✅ 3/3 |
| TC-REPLAY-002 | 录制 GreedyBot → 回放 | `verify_p1.mjs` P1-REPLAY-02 | bot 流不进摘要，回放通过 | ✅ |
| TC-MUT-001/002/003 | 改种子/改输入/改版本的回放检测 | `verify_p1.mjs` | 分别退出 1/1/3 并定位 | ✅ 同 P1 |
| TC-FAIL-001/002/003 | 失败包生成与一行复现 | `verify_p1.mjs` | 6 文件非空且可复现 | ✅ 同 P1 |
| TC-TRACE-001/002 | trace 首错定位与字段级 diff | `verify_p1.mjs` | 定位 firstDiffTick + 字段路径 | ✅ 同 P1 |
| TC-REG-001 | Boss 贴墙：击退碰撞与异常进墙脱困 | `verify_p1.mjs` P1-REG-01 | 中心不进实心格且异常进墙可脱困 | ✅ `solid_max_run=0`、hits=15、damage=28.13、escaped_tick=10 |

## E. P2 运行时测试 / 属性 / E2E / 性能 / CI

| ID | 用例 | 入口 | 验收口径与结果 |
|---|---|---|---|
| TC-UNIT-001 | 无头运行时单元测试（RNG/GEN/CMB/PICK/HP/ROOM/BUILD/CHAR/FLOW/CFG 等 37 项断言） | `npm run test:unit`（`game/qa_tests/qa_test_runner.tscn --qa-suite=unit`） | ✅ 37/37，0 引擎错误。**选型说明**：项目内轻量 GDScript 断言运行器，未引入 GdUnit4/GUT 外部插件 |
| TC-SCENE-001 | 场景测试（进房/锁门/解锁/连击评级/Boss 核心周期/过门两段/死亡重开/通关） | `npm run test:scene` | ✅ 11/11：核心破坏→虚弱双倍伤害→重建；过门 159 tick 完成；死亡重开清空；第 3 层 Boss 房出口→WIN |
| TC-BOSS-001 | 完整 Boss 战流程（第 3 层 boss3，真实自动加载与 `main.step`+脚本按键） | `npm run test:boss` | ✅ 6/6：boss3 在 108 tick 内被击败（测试模式满配输入、非人类试玩），观测到 phase2、telegraph、击杀计数增加、出口激活、踏上出口→WIN；玩家未死亡（hearts=6） |
| TC-PROP-001 | 500 种子属性不变量（连通/边界/门/位置/无 NaN/资源非负/池合法） | `npm run test:prop`（`prop` 数据集 + `scripts/cli/property_tests.mjs`） | ✅ 500 种子 ×3 层 = 1500 层 violations=0、nonfinite=0、negative=0、poolBad=0；fast-check 5.0.1：500 次抽样 + 全量扫描 PASS。**选型说明**：Python 3.12 + Hypothesis 因本机 pip 构建依赖失败未采用，改用 Node fast-check 驱动同一批 500 种子 Godot 实测数据集 |
| TC-E2E-001 | Playwright 关键路径：换角色+开局 / 暂停 tick 冻结+恢复 / 过门 / X 测试模式射击移动；关键用例连续 3 次；失败四件套 | `npm run test:e2e`（默认 `--repeat=3`） | ✅ 4 用例 × 3 次 = 12/12 通过；故意失败探针生成 `screenshot.png + console.log + meta.json + trace.zip` 四件套（`qa/reports/p2/e2e-failures/`）。拾取/结算未做浏览器 E2E，由 TC-UNIT/PICK-01..08、TC-SCENE-001、TC-BOSS-001 覆盖 |
| TC-PERF-001 | 逻辑性能 + Web 性能基线/阈值/环境指纹 | `npm run test:perf-logic`、`npm run qa:perf`、`config-guards.mjs --perf perf.json` | ✅ 逻辑：generate_100、sim_600、newrun_50 毫秒数见质量报告 §8（阈值 <8000ms）；Web：`perf.json` 含 Chrome/Node/平台/SwiftShader 指纹，idle/play/testmode 阈值 ≥50fps，门禁通过（实际数字见质量报告 §8） |
| TC-CI-001 | PR 快套件 + Nightly 全量；报告/失败包可下载 | `npm run ci:quick` / `npm run ci:full`；`.github/workflows/ci.yml` | ✅ 本地 Windows 同源脚本实测：quick 18 步全部 PASS；full 见质量报告 §8。GitHub Actions 工作流已配置（PR quick / nightly full + artifact 上传），**远端未实际执行**（本机无法启动远端 runner） |
| TC-DOC-001 | 文档数字与报告一致、无旧 IP 词、README 致敬唯一 | `npm run test:guards` + 人工核对 | ✅ 守卫 112/112（去 IP / README 唯一 / 文档存在）；本报告与质量报告已同步更新 |
| TC-BOT-001 | `ExplorerBot` / `--bot=random|explorer` | `sim.mjs --bot=explorer` 等 | ⏳ P3 未实现，CLI 明确退出 2（未改变） |

## F. 未执行 / 需人工确认（不得写成已验证）

| ID | 项 | 状态 |
|---|---|---|
| TC-MANUAL-001 | 人耳听感评审 / BGM 音量平衡偏好 | ❌ 未执行：仅有 WebAudio 输出端 RMS 自动化（TC-WEB-009），需真人试听 |
| TC-MANUAL-002 | 真人盲测（两版偏好/理由） | ❌ 未执行：无真人受试者，未编造结果 |
| TC-MANUAL-003 | 实体手机 / 平板真机 | ❌ 未执行：仅 375×667 触屏视口模拟（TC-WEB-008） |
| TC-MANUAL-004 | 录屏/演示视频（`record_demo.mjs`） | ❌ 本轮未执行（需要 ffmpeg 与人工审片） |
| TC-MANUAL-005 | GitHub Actions 远端实际运行 | ❌ 未执行：工作流文件已配置，本地 `ci:quick`/`ci:full` 已通过 |
| TC-MANUAL-006 | 真实 GPU 标题页 headless 帧率异常 | ⚠️ 观察项：D3D11 标题 rAF 采样 20.6–34.7fps（最终轮 22.5fps），点击/游玩 60.4fps；未定位，未设门禁 |
| TC-MANUAL-007 | 原生窗口端 6 帧动画/标题与真实 GPU 观感 | ⚠️ 仅通过浏览器截图/临时探针目视检查，未做真人观感评审 |

## G. 判定规则

- 任何自动化检查失败即整条用例 FAIL，不通过「部分通过」口径。
- 静态守卫通过 ≠ 玩法正确；`--smoke` 退出 0 只在断言通过时成立；运行时测试与独立验收脚本（`verify_p1`、`p2_runtime_tests`、`e2e_playwright`、`property_tests`）才计为动态实测。
- 未执行/未测/需人工项必须标 ❌ / ⚠️ / ⏳，不得写成已验证。
- 缺陷候选未运行时复现前只写「待验证」，不写成「已确认缺陷」。
