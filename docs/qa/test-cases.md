# 测试用例与自动化检查清单

> 更新：2026-12-22（P1）。状态：✅ 本轮实测通过；⚠️ 仅作观察/辅助或仅静态检查；⏳ 计划中（P2–P3 未实现）；❌ 本轮未执行或未复现。
> 实测环境与数字详见 `docs/qa/quality-report.md` 与 `docs/determinism.md` §9。

## A. 静态守卫与资产检查（P0 延续 + P1 扩展）

| ID | 检查项 | 入口 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-GUARD-001 | 配置守卫全量（P0：数据集合/常量/接线/资产/去 IP/README 致敬/字体/文档 + P1：RNG/Input/tick/摘要/回放/失败包/WebQA） | `npm run test:guards` | 全部 OK，退出码 0 | ✅ 110/110 通过（静态检查，非单元测试） |
| TC-GUARD-002 | `--perf` 指向不存在文件时失败 | `node qa/tools/config-guards.mjs --perf <missing>` | 报「文件不存在」并退出 1 | ⏳ P2 未执行 |
| TC-GUARD-003 | 去 IP 负向校验 | 临时注入黑名单词后运行守卫 | 旧 IP 命中检查 FAIL | ⏳ 未做破坏性注入（仅验证当前 0 命中） |
| TC-GUARD-004 | `math_random`/`seed_run` 清零与业务直接随机调用清零 | `npm run test:guards` P1 规则 | 命中 0；仅 `rng.gd` 可用 `RandomNumberGenerator` | ✅ 0 / 0 |
| TC-GUARD-005 | 玩法代码直接 `Input.is_action_*` 清零 | 守卫 P1 规则 | 仅 `autoload/controls.gd` 白名单 | ✅ 0 |
| TC-GUARD-006 | `presentation` 流白名单 | 守卫 P1 规则 | 仅 `rng.gd/audio_director.gd/game_state.gd/effects.gd` 出现字面量 | ✅ |
| TC-ART-001 | 角色 HD 精灵 QA | `npm run qa:hero-art` | PASS，12/12 | ✅（P0 实测，P1 未改资产） |
| TC-ART-002 | 精灵/HUD 像素 QA | `npm run qa:sprites` | 退出码 0 | ✅（P1 复跑） |
| TC-ART-003 | 重画/精修脚本可重跑 | `npm run assets:redraw` → `assets:refine` | 41 行 / 109 键 | ✅（P0 实测；P1 未改资产） |
| TC-ART-004 | 种子预览脚本 | `hero_seed.mjs`、`seed_preview.mjs` | 退出码 0 | ✅（P0 实测） |

## B. 构建与运行入口

| ID | 检查项 | 入口 / 前置 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-BUILD-001 | 依赖安装 | `npm ci` | 退出码 0 | ✅（P0 实测；P1 版本字段已同步，未新增依赖） |
| TC-BUILD-002 | 生产 Web 构建 | `npm run build:web` | 退出 0，产出 9 文件与 `build-info.json`（`qaBuild=false`） | ✅（P1 复跑，详见质量报告） |
| TC-BUILD-003 | QA Web 构建 | `npm run build:web:qa` | 退出 0，产出 `game/build/web-qa`（`qaBuild=true`、`preset=WebQA`） | ✅ |
| TC-BUILD-004 | 生产构建无 QA 特性 / QA 构建含 `custom_features="qa"` | 守卫 + `web_bridge_check.mjs` | 生产页面无 `__TUANZI_QA__`；QA 页面本地可用 | ✅ |
| TC-BUILD-005 | 版本/模板/预设不匹配负向 | 非 4.7.2 或空模板目录 | 清晰报错并退出 1 | ⏳ 代码审阅通过，未执行负向实验 |
| TC-RUN-001 | 无头 `--smoke` 断言冒烟 | `godot --headless --path game -- --smoke` | 退出 0，`smoke: PASS`，失败退出 1 | ✅（P1 已改为真实断言；见质量报告） |
| TC-RUN-002 | 本地静态服务 | `npm run serve:web` / `node game/web/serve.mjs [端口] [--dir=...]` | 可指定目录与临时端口 | ✅（P0 沿用；P1 支持 `--dir`/端口 0） |
| TC-RUN-003 | 参数/未实现选项负向 | `sim.mjs --bot=explorer` / `--contracts=x` / `--challenge=x` | 明确报错并退出 2，不假装支持 | ✅ 见质量报告 |

## C. P0 浏览器回归（真实 Chrome headless + SwiftShader）

| ID | 检查项 | 入口 | 期望 | 本轮结果 |
|---|---|---|---|---|
| TC-WEB-001 | `CHROME_PATH` 缺失负向 | 清除变量后 `node qa/tools/web_smoke.mjs` | 清晰中文错误，退出码 1 | ✅（P0 实测） |
| TC-WEB-002 | Web 冒烟：加载/截图/回车开局/移动/射击 | `web_smoke.mjs`（先构建并启动本地服务） | 0 错误，3 张截图非空，开局后画面变化 | ✅ 退出 0；canvas 960×540 可见；errors 0；截图 24,868 / 71,556 / 69,151 B |
| TC-WEB-003 | 五态视觉回归 + 手机视口 | `web_visual_qa.mjs` | PASS，6 张截图 >1000B，0 错误 | ✅ 退出 0；`visual QA: PASS`；6 张截图 40,838–91,215 B；console errors 0 |
| TC-WEB-004 | 标题页角色选择回归 | `web_char_select.mjs` | 3 个标题变体，可返回重选，0 错误 | ✅ 退出 0；`title variants (of 4): 3`；`returned to title: true | reselectable: true`；errors 0 |
| TC-WEB-005 | `X` 测试模式诊断 | `web_test_x.mjs` | 标题/游戏截图变化，2 条 `[test]` 日志，0 错误 | ✅ 退出 0；标题→X→再 X 截图哈希均变化；`test-mode prints: 2`；errors 0 |
| TC-WEB-006 | 帧率采样 | `web_perf.mjs` | 仅采样，不作性能门禁 | ⏳ P2 |
| TC-WEB-007 | QA Bridge 验收 | `npm run qa:bridge`（需两套 Web 构建 + `CHROME_PATH`） | 13 项全 OK：生产无 Bridge、QA 本地只读冻结 Bridge、版本字段、真实键盘开局、P 暂停 tick 冻结/恢复增长、0 控制台错误 | ✅ 13/13 PASS（`verify_p1 --web` 与最终构建复跑均通过；暂停 tick 123→123，恢复 123→131） |

## D. P1 确定性 / 回放 / 仿真验收

| ID | 检查项 | 入口 | 期望 / 口径 | 本轮结果 |
|---|---|---|---|---|
| TC-DET-001 | 同种子 + 同 ScriptedBot 连续 3 次摘要一致 | `verify_p1.mjs` P1-DET-01 | 3/3 initial/final 摘要一致 | ✅ final `6437133abd88f976…`（seed 20261222，600 tick） |
| TC-DET-002 | 表现流隔离 | `verify_p1.mjs` P1-DET-02 | 每 tick 额外 100 次 `presentation` 随机，摘要不变 | ✅ 与基线相同 `6437133abd88f976…` |
| TC-DET-003 | GreedyBot 同种子连续 3 次摘要一致 | `verify_p1.mjs` P1-DET-03 | 3/3 一致 | ✅ death @1186 tick，final `20e77f5672777ca6…` |
| TC-DET-004 | 单进程 200 局（none+greedy 混合/角色轮换）无错误 | `verify_p1.mjs` P1-SIM-01 | 200 行 JSONL，0 error，0 失败包，两类 Bot 均出现 | ✅ 200 行；none/greedy 各 100；角色 67/67/66；600 tick 上限内全部 timeout；0 error/0 失败包；greedy 100 局均离起始房、71 局有击杀、3 局拾取道具；最大击杀 3 |
| TC-DET-005 | 200 局每局初始快照 == 独立新进程同种子/角色初始快照 | `verify_p1.mjs` P1-DET-04 | 200/200 一致 | ✅ 200/200 一致（freshFailures=0，mismatches=0；独立新进程 `--max-ticks=0`） |
| TC-DET-006 | 生成审计（分支房/15×9 边界） | `sim.mjs --audit=generation --seeds=1-40` | 分支房行为记录；越界 violations=0 | ✅ 40 种子/120 层：49 层分支追加、83 个未 finalize 追加房；15×9 共 16 间，violations=0（未复现越界） |
| TC-IN-001 | SCRIPT 与 REPLAY 逐 tick 动作快照一致 | `verify_p1.mjs` P1-IN-01 | `actions-sim.txt` 与回放导出一致 | ✅ 480 tick，66,130 字节逐字节一致（seed 777/蓝豆/ScriptedBot） |
| TC-REPLAY-001 | 录制 ScriptedBot → 回放 3 次 | `verify_p1.mjs` P1-REPLAY-01 | 3/3 退出 0，结果 ok，最终/初始摘要一致 | ✅ 3/3，final `0c2a3cc0d2be2677…` |
| TC-REPLAY-002 | 录制 GreedyBot → 回放 | `verify_p1.mjs` P1-REPLAY-02 | bot 流不进摘要，回放通过 | ✅ death @1186 tick，`20e77f5672777ca6…` |
| TC-MUT-001 | 改种子变异回放检测 | `verify_p1.mjs` P1-MUT-01 | 退出 1，首错 tick 0（initial_digest） | ✅ |
| TC-MUT-002 | 改 1 个输入事件变异回放检测 | `verify_p1.mjs` P1-MUT-02 | 退出 1，定位首个受影响检查点区间 [120,180] tick 180 | ✅ |
| TC-MUT-003 | 版本不匹配回放拒绝 | `verify_p1.mjs` P1-MUT-03 | 退出 3，明确列出 `rulesetVersion` 不匹配，不新增失败包 | ✅ |
| TC-FAIL-001 | 正常通过不产生失败包 | `verify_p1.mjs` P1-FAIL-00 | 通过用例后失败目录无 bundle | ✅ |
| TC-FAIL-002 | 失败自动生成现场包 | `verify_p1.mjs` P1-FAIL-01 | `meta.json/replay.json/snapshot.json/digest.json/log.txt/report.md` 均存在非空 | ✅ 6/6 |
| TC-FAIL-003 | 失败包一行命令可复现 | `verify_p1.mjs` P1-FAIL-02 | 按 `report.md` 中命令执行得到同 kind 失败、退出 1 | ✅ `replay-initial_digest` |
| TC-TRACE-001 | trace-digest 定位首个差异 tick + 字段级 diff | `verify_p1.mjs` P1-TRACE-01 | 变异回放 trace 对比定位 firstDiffTick 并输出字段路径 | ✅ firstDiffTick=146，5 条字段差异（如 `player.x`、`tears[0].x`） |
| TC-TRACE-002 | 跨“两构建”临时注入差异后 trace 定位并回退 | 临时修改移动速度 ×1.01 + trace 对比 + 回退 | 输出首错 tick 与字段 diff；回退后恢复一致 | ✅ firstDiffTick=146；`player.x: A=138.5 B=138.525`、`tears[0].x: A=155.5343 B=155.5593`；注入版回放 tick 180 失败；回退后回放 PASS，trace A/C `IDENTICAL 361/361`（修复前示例；P1 收尾重录后 final `1e745482…`） |
| TC-REG-001 | Boss 贴墙：击退碰撞与异常进墙脱困 | `verify_p1.mjs` P1-REG-01 / `--cli=boss-wall` | 420 tick 内中心不进入实心格且可持续命中；异常进墙后有限 tick 内脱困 | ✅ `solid_max_run=0`；hits=15；damage=28.13；人为置入墙内后 `escaped_tick=10` |

## E. P2 / P3 计划用例（未实现，不填写结果）

| ID | 计划用例 | 验收口径 |
|---|---|---|
| TC-UNIT-001 | GdUnit4/GUT 规则单测（RNG/GEN/CMB/PICK/HP/ROOM/BUILD/CHAR/FLOW/CFG） | `[N]` 条全部通过（待选型） |
| TC-PROP-001 | 500 种子属性不变量（连通/边界/无 NaN/资源非负/池合法） | 0 违反或有登记已知问题 |
| TC-SCENE-001 | 场景测试（Boss 核心周期、上锁箱、商店、交易、连击、过门、重开、通关） | 全部通过 |
| TC-E2E-001 | Playwright 关键路径（开局/换角色/过门/拾取/暂停/结算/失败带 screenshot+trace） | 全通过且关键用例连续 3 次稳定 |
| TC-PERF-001 | 逻辑性能 + Web 性能基线/阈值/环境指纹 | 实测后回填 |
| TC-CI-001 | PR 快套件 + Nightly 全量 | 绿，报告/现场包可下载 |
| TC-DOC-001 | 文档数字与报告一致、无旧 IP 词 | 通过 |
| TC-BOT-001 | `ExplorerBot` / `--bot=random|explorer` | P3-D 实现前明确报错未实现 |

## F. 判定规则

- 任何自动化检查失败即整条用例 FAIL，不通过「部分通过」口径。
- 静态守卫通过 ≠ 玩法正确；`--smoke` 退出 0 只在断言通过时成立；未执行/未测项必须标注 ⏳ / ❌，不得写成已验证。
- 缺陷候选未运行时复现前只写「待验证」，不写成「已确认缺陷」。
