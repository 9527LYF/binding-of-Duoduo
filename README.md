# 朵朵的结合（binding-of-Duoduo）

原创像素 Roguelike 地牢射击游戏，Godot 4.7.2 工程，可导出为 Web 版；仓库同时包含静态配置守卫、像素资产 QA、浏览器回归、确定性回放/无头仿真 CLI、失败现场包，以及 P3 完整版：3 章 6 层、36 件池道具/24 协同/4 套装、天使/恶魔交易、炸弹破岩与隐藏门、诅咒/牺牲完整支付、5 契约/6 挑战/3 结局、种子码/每日/历史/档案/解锁、`ExplorerBot` 与小矩阵批量仿真报告；P3-L 加厚已加入隐藏角色糖糖、宝库房、雷暴套装与凶暴房间词缀。

> 当前阶段：**P3-L + P3 质量缺口已补齐（本机实测）**——在 P3-B/C/D 的 36 件池道具（8 主动）、24 组协同、3 套装基础上，新增隐藏角色 **糖糖**、**宝库房**、**雷暴**套装（thunder/coil/battery）与 **凶暴** 房间词缀；补齐 E2E-09～13、新协同/被动独立行为断言、诅咒房进入支付场景，并修复霜星+暴风雪霜爆重复触发。规则 `ruleset-p3-6`、内容 `content-p3-5`、快照/摘要/回放 `snapshot-v5`/`digest-v5`/`replay-v5`。深层模式、AI 失败分诊、真人试玩/平衡与批量仿真本轮明确不做；历史 v0.5.0 报告保留为样本。

## 游戏是什么

俯视角像素地牢射击：WASD 移动、方向键射击，清光当前房间的敌人后房门解锁，逐层深入；3 章 6 层、规则化房间图、6 个各不相同的 Boss、36 件池道具（8 主动 + 28 被动）、24 组协同、4 个三件套、楼层诅咒、房间词缀与精英词缀、交易/爆破/诅咒/牺牲/宝库房组成每局变化。

- 3 名基础原创角色：**朵朵**（均衡，怒气「泥团震击」）、**蓝豆**（重击/高容器，怒气「蛮牛冲撞」）、**卷卷**（高射速/低基础伤害，怒气「云绒屏障」）；隐藏角色 **糖糖**（小男孩，通关任意结局解锁，怒气「糖潮回响」）。
- 3 章 6 层（`1-1`～`3-2`）、6 个独立 Boss：**泥沼巨像**（`boss`，1-1）、**腐沼巨蟾**（`boss4`，1-2）、**霜铃守卫**（`boss2`，2-1）、**霜羽雪鸮**（`boss5`，2-2）、**熔核暴君**（`boss3`，3-1）、**熔心炎兽**（`boss6`，3-2）。
- 19 个敌人定义（13 小怪 + 6 Boss）、36 件池道具（8 个主动 + 28 个被动）、5 个权重池（含 `deal_devil`/`deal_angel`）、24 组协同、4 个三件套（黏黏家族/霜星/贪吃鬼/雷暴，12 个唯一套件）、4 种楼层诅咒、7 种房间词缀、4 种精英词缀；朵朵/蓝豆/糖糖各有专属初始被动，卷卷保留药瓶。
- 半心整数生命（红心容器/魂心，1 整心 = 2 半格）；商店 3 格（2 道具 + 1 消耗品）与幸运折扣；安全宝藏房、2 波挑战房、Boss 清场后按概率开启天使/恶魔交易房（天使免费 2 选 1，恶魔红心容器支付且至少保留 1 颗）、炸弹破岩与隐藏门爆破、诅咒房半心支付+风险奖励、牺牲房 4 档支付/奖励。

操作：`WASD` 移动 ｜ 方向键 瞄准/射击 ｜ `R` 怒气大招 ｜ `空格` 主动道具 ｜ `B` 放炸弹 ｜ `E` 交互/开箱/购买 ｜ `P` / `Esc` 暂停 ｜ `Q` 暂停/返回主菜单（暂停、死亡、结算；角色选择页返回主菜单） ｜ `C` 暂停/结算页复制种子（档案内清空历史需二次确认）｜ `X` 测试模式（主菜单直接开局并满配）｜ `M` 静音 ｜ `T` 音乐开关 ｜ `回车`/`空格` 主菜单进入角色选择 ｜ 角色选择 `A`/`D` 或方向键切换角色、`回车`/`空格` 开始冒险、`Esc`/`Q` 返回主菜单 ｜ 主菜单 `1` 契约 ｜ `2` 挑战 ｜ `3` 每日 ｜ `4` 档案/历史 ｜ `5` 种子码输入。

## 当前状态（如实说明）

| 项 | 状态 |
|---|---|
| P0 去 IP 改名、角色重绘、Fusion Pixel 字体、环境变量化、Web 构建、文档骨架 | 已完成，P1 回归复跑通过（详见质量报告） |
| 命名流 RNG `generation/combat/loot/bot/presentation` + 显式种子 | 已完成；`math_random`/`seed_run` 清零；玩法随机不读引擎全局随机 |
| HUD/暂停/结算显示种子；`C` 复制种子文本 | 已完成（HUD 统计列 `种子 <seed>`；暂停/死亡/胜利页显示；复制内容为纯数字） |
| `Controls` 输入抽象（LIVE/SCRIPT/REPLAY） | 已完成；玩法代码直接 `Input.is_action_*` 计数 0（仅 `controls.gd` 白名单，含极短按键事件缓冲） |
| 固定 60Hz tick 累积器与统一 `step()` | 已完成；LIVE 每帧采样一次输入、固定步进；无头/回放逐 tick 驱动同一 `step()` |
| `snapshot-v5` / `digest-v5` 与检查点 | 已完成；规范化 SHA-256、已生成房间图与 RNG 状态；新增交易/诅咒/隐藏门/结局/修正器/发现字段（`dealPicked`、`curseRewardGranted`、`secretOpened`、`dealsSkipped`、`angelDealsTaken`、`ending`、`seenEnemies` 等）与宝库 `vaultPaid`；每 60 tick + 终局检查点；`--trace-digest` 每 tick |
| `replay-v5` 格式、录制、回放运行器 | 已完成；`qa/replay/replay-v5.schema.json` 与重录示例（seed 42/360 tick）；头部固化 `dailyDate` 等；版本不匹配退出码 3 |
| 无头仿真 CLI 与 Bot | 已完成 `sim.mjs` / `replay.mjs` / `trace_diff.mjs`；Bot 支持 `none/scripted/greedy/explorer`；`--contracts/--challenge/--daily/--seed-code` 已接入；`random` 仍明确报错退出 2 |
| 失败现场包 | 已完成（`meta.json/replay.json/snapshot.json/digest.json/log.txt/report.md`，一行复现命令） |
| 只读 QA Bridge（仅 WebQA 构建 + 本地地址） | 已完成；生产 Web 构建无 `__TUANZI_QA__`；QA 构建只读冻结 3 方法；Web 验收脚本 `qa/tools/web_bridge_check.mjs` |
| 静态配置守卫 `npm run test:guards` | **135/135 通过**（静态源码/配置/资产/去 IP/P1/P2/P3-S/P3-A/P3-B/C/D/P3-L 契约检查，**不是单元测试**；`--perf` 环境项见质量报告） |
| 6 帧序列帧（角色/敌人） | 已完成：27 个基础组 × 6 帧 = 162 帧（行走 0..3 / 攻击 4 / 受击 5）；基线 **246 张 + HD 246 张**（含 36 个池道具图标、6 个新道具图标、契约商人 NPC、boss4/5/6 各 6 帧与糖糖 12 帧），`qa:hero-art` 48 帧与 `qa:sprites` 27 组全覆盖 |
| P3-S 玩法系统（历史） | 当时已完成并本机实测：24 件池道具（5 主动）/5 池权重不放回 + 抽到不消耗、真正获得才标记不放回；小池用完先借用全局未用池，全部 24 件获得后才余烬补偿；16 组协同 + 1 套装 + `BuildResolver`（9 类 hook + 预算/深度封顶）；半心整数红心/魂心；3 格商店与折扣；安全宝藏房/挑战房/Boss 后恶魔交易房（新增契约商人 NPC）；靠近基座/脱落主动/商店/交易房道具显示名称/类型/描述/价格或拾取提示浮窗；掉落物落点收拢到可达内圈（不掉墙里/岩石里）；3 Boss 各 1 个新招式；`snapshot-v3`/`digest-v3`/`replay-v3` |
| P3-A 章节路线与房间生态（历史） | 当时已完成并本机实测：3 章 6 层 `Floors` 表与 6 个 Boss 遭遇映射；生成器 v2（显式主干+岔路、重试布局、死路优先、挑战不在主干、隐藏房 2 普通锚点+可爆破门候选、统一 finalize、deal 入 finalize）；安全宝藏/挑战沿用，诅咒/牺牲房生成与状态骨架（完整支付留 P3-C）；章节横幅/楼层码/小地图图例；500 种子 × 6 层 = 3000 层生成审计 0 违反；`snapshot-v3`/`digest-v3`/`replay-v3` |
| P3-A+ Boss 阵容扩展（历史） | 当时已完成并本机实测：新增 **腐沼巨蟾**（1-2）、**霜羽雪鸮**（2-2）、**熔心炎兽**（3-2），6 层 Boss 各不相同；每只 3 个数据表招式/阶段 2/line-circle-summon 预警；3 套 32×32 原创 6 帧像素资产；敌人 19（6 Boss）、资产 222/25 组；`ruleset-p3-4`/`content-p3-3`；Boss 7/7、runtime 90/90、`qa:sprites` 222 张/25 组 PASS、示例回放重录；最终干净 Web 构建 `8598ec4`、`qa:bridge` 13/13 |
| P3-B 完整构筑 | 已完成并本机实测：36 件池道具（8 主动）、24 组协同、3 套装（9 个唯一套件）、角色专属初始被动；新道具 14×14 基线图标 + HD；`P3B-ITEMS-01`、`P3B-ACTIVE-01`、`P3-POOL-*`、`P3-SYN-*`、`P3-SET-01`；目录见 `docs/item-catalog.md` |
| P3-C 完整经济 | 已完成并本机实测：天使/恶魔概率与二选一、跳过计数、炸弹清岩/隐藏门幂等、诅咒房支付+风险奖励、牺牲房 4 档；`P3C-DEAL-01`、`P3C-BOMB-01`、`P3C-SACRIFICE-01`、`P3C-CURSE-01` |
| P3-D 重玩与批量仿真 | 已完成并本机实测：5 契约/6 挑战、3 结局、种子码、每日、档案/历史/解锁（LIVE 写入）、ExplorerBot、`npm run test:p3-sweep` 小矩阵；主菜单 `1`–`5` 元信息入口与种子码输入；`P3D-MOD-01`、`P3D-ENDING-01`、`P3D-SEED-01`、`P3D-META-01`、`P3D-BOT-01`；26 局小矩阵 0 通关 / 16 死亡 / 10 超时 / 0 错误（4 局到第 2 层，Bot 代理）；报告 `docs/qa/p3-sweep-report.md` |
| P3-L 加厚（当前） | 已完成并本机实测：隐藏角色糖糖（通关解锁）、宝库房（钥匙支付/boss+risk 基座/死路生成）、雷暴套装、凶暴词缀；`P3L-CHARACTER-*`、`P3L-VAULT-*`、`P3L-SET-01`、`P3L-AFFIX-01`；E2E-09～13 与独立协同/被动断言补齐；深层模式与 AI 失败分诊明确不做 |
| 无头 `--smoke` | 通过：固定种子 900 tick 脚本场景 + 真实断言（失败退出码 1），不再只打印 |
| P1 验收 `verify_p1.mjs --web` | 历史轮次 **18/18 通过**（`ruleset-p3-2`）；P3-A 后本轮已复跑 runtime/守卫/smoke/Bridge，`verify_p1` 的 200 局重验收需在最终提交后按需重跑，详见质量报告 |
| P0 Web 冒烟 / 五态视觉 / 角色选择 / X 模式 | 全部通过，0 控制台错误（`web_smoke` / `web_visual_qa` / `web_char_select` / `web_test_x`，详见质量报告 §5.2） |
| 运行时单元/场景/Boss/属性/E2E/CI/性能门禁 | **P3-L 本机实测**：无头运行时 83 单元 + 12 场景 + 7 Boss 流程 + 5 属性 + 3 性能断言 = **110/110**；500 种子 × 6 层 = 3000 层属性 0 违反（fast-check 500 runs）；浏览器 E2E-09～13 已执行；P3-D 小矩阵 26 局为 v0.5.0 历史样本，本轮未重跑 |

> 配置守卫是**静态源码检查**，用来防止配置、接线、资产、命名与确定性契约回退，**不是单元测试**，也不能证明玩法逻辑正确。确定性只在本机 Windows + Godot 4.7.2 + 本机 Chromium 实测范围内声明；未做跨平台一致性验证。

## 环境要求

- **Node.js 24.x**（`engines: >=24.0.0 <25`；实测 `v24.13.0`，npm `11.6.2`）。
- **Godot 4.7.2 stable 标准版**（实测 `4.7.2.stable.official.ed1daf0bf`）。CLI 与构建均拒绝非 4.7.2 版本。仅构建 Web 不需要 .NET 版。
- **Godot 4.7.2.stable 导出模板**，至少包含 `web_nothreads_release.zip`。默认查找路径：
  - Windows：`%APPDATA%\Godot\export_templates\4.7.2.stable\`
  - macOS：`~/Library/Application Support/Godot/export_templates/4.7.2.stable/`
  - Linux：`~/.local/share/godot/export_templates/4.7.2.stable/`
  - 也可用环境变量 `GODOT_TEMPLATES_DIR` 指向该版本目录或其上级目录。
- **Chrome / Chromium**：仅浏览器 QA 脚本与 `web_bridge_check.mjs` 需要，通过 `CHROME_PATH` 指定（实测 Chrome `156.0.8078.80`）。
- **ffmpeg**：仅 `qa/tools/record_demo.mjs` 录屏需要，通过 `FFMPEG_PATH` 指定（默认 `ffmpeg`）。

## 快速开始

PowerShell 示例（bash 把 `$env:X = "..."` 换为 `export X=...`）：

```powershell
$env:GODOT_BIN = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"
npm ci
```

`npm ci` 只安装 `devDependencies`（`puppeteer-core 25.6.0`、`playwright-core 1.66.1`、`fast-check 5.0.1`），供自动化 QA 脚本使用；仓库本身没有前端打包依赖。

### 1. 打开 Godot 工程

用 Godot 4.7.2 编辑器导入/打开 `game/` 目录（`game/project.godot`）。命令行等价写法：`godot --path game --editor`。

### 2. 静态守卫与资产 QA

```powershell
npm run test:guards     # 135 项静态检查（RNG/Input/tick/摘要/回放/WebQA/6 帧资产/P3-B/C/D/P3-L/去IP 等）
npm run qa:hero-art     # 角色 HD 48 帧 QA（尺寸/色数/剪影/6 帧互异）
npm run qa:sprites      # 246 张精灵、27 组 6 帧、36 个池道具图标与 HUD 缩放 QA
```

### 3. 无头 `--smoke`（断言冒烟）

```powershell
godot --headless --path game -- --smoke
```

固定种子 12345 的 900 tick 脚本场景，断言楼层/击杀/敌弹/粒子/坐标有限性/结束状态；通过打印 `smoke: PASS` 并退出 0，失败打印原因并退出 1。它不是单元测试，也不替代回放/仿真验收。

### 4. 构建 Web（生产与 QA 两套预设）

```powershell
npm run build:web        # 生产预设 Web   → game/build/web/    （无 QA Bridge，qaBuild=false）
npm run build:web:qa     # QA 预设 WebQA  → game/build/web-qa/ （custom_features="qa"，仅本地地址启用只读 Bridge）
```

- 脚本先校验预设、Godot 版本 4.7.2、导出模板与产物，再在 `build-info.json` 写入 `preset/qaBuild/gitCommit/gitDirty/builtAt/产物字节数/SHA-256/bundleSha256`。产物在 `.gitignore` 范围内，不入库。
- Web 构建只声明“同一构建流程可重复/元数据可追溯”，**不声明跨机器或跨平台字节级一致**；`build-info.json` 不参与玩法摘要。
- 版本/模板/预设不匹配时脚本直接失败并给出明确提示；生产预设若出现 `qa` 特性、WebQA 预设缺少 `qa` 特性都会失败。

### 5. 本地运行 Web 版

```powershell
npm run serve:web                   # 默认 8080，从 game/build/web 提供
node game/web/serve.mjs 8081 --dir=build/web-qa   # 指定端口与目录（相对 game/）
# 浏览器打开 http://localhost:8080/ 或 http://localhost:8081/
```

`game/web/serve.mjs` 是零依赖 Node 静态服务器；端口 `0` 由系统分配并打印实际地址。Godot Web 导出不能用 `file://` 直接打开。

### 6. 无头仿真 / 回放 / 追踪对比 CLI

底层由 `godot --headless --path game res://cli/cli_main.tscn -- ...` 运行轻量 CLI 场景（无绘制层），包装器捕获 stdout/stderr 并扫描未预期引擎错误；未设置 `GODOT_BIN` 时回退 PATH 中的 `godot`/`godot4`。

```powershell
# 单进程批量仿真（JSONL；--out 缺省写 stdout）
npm run sim -- --seeds=1-10 --character=rotate --bots=none,greedy --max-ticks=1000 --out=qa/reports/sim/run.jsonl

# 录制一局（产出 replay-v5 文件）
npm run sim -- --seed=777 --character=landou --bot=scripted --max-ticks=480 --record-dir=qa/reports/replays --out=qa/reports/sim/rec.jsonl

# 回放（退出码 0 通过 / 1 不一致并写失败包 / 2 结构或参数错误 / 3 版本不匹配）
npm run replay -- qa/replay/example-replay-v5.json --out=qa/reports/replays/result.json

# 一次录制 + 每 tick trace + 快照（用于跨构建/跨输入首个差异 tick 与字段级 diff）
npm run replay -- <replay.json> --trace-digest=qa/reports/traces/a.jsonl --snapshots-dir=qa/reports/traces/snapsA
npm run trace:diff -- qa/reports/traces/a.jsonl qa/reports/traces/b.jsonl qa/reports/traces/snapsA qa/reports/traces/snapsB

# P1 验收汇总（--web 需先构建两套 Web 并设置 CHROME_PATH；结果在 qa/reports/p1/）
npm run verify:p1 -- --web
```

- 参数详情见 `node scripts/cli/sim.mjs --help`、`node scripts/cli/replay.mjs --help` 与 `docs/determinism.md`。`--bot=random` 仍明确报错（退出码 2）；`--bot=explorer`、`--contracts=CT-01,...`、`--challenge=<id>`、`--daily=YYYY-MM-DD|today`、`--seed-code=DD-XXXX-XXXX` 已接入；每日固定无契约/挑战，挑战不能叠加契约。
- 生成审计：`node scripts/cli/sim.mjs --audit=generation --seeds=1-40 --out=qa/reports/audit.jsonl`。
- 失败现场包自动写入 `qa/reports/failures/<case>-<seed>-<build>-<timestamp>/`（`qa/reports/` 已忽略），包内 `report.md` 给出仓库根目录可直接执行的一行复现命令。

### 7. 浏览器 QA

```powershell
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"
npm run serve:web        # 另开终端；默认 http://localhost:8080/（生产构建）
node qa/tools/web_smoke.mjs          # 标题/开局/移动/射击截图 + 控制台错误
node qa/tools/web_visual_qa.mjs      # 五态 + 手机视口截图与报告
node qa/tools/web_char_select.mjs    # 角色选择页换角色/返回重选回归
node qa/tools/web_test_x.mjs         # X 测试模式/快照像素诊断
npm run qa:bridge                    # 自起生产+QA 两个静态服务，验收只读 QA Bridge 与暂停冻结 tick

# 可选：自定义地址 / 输出目录
$env:GAME_URL = "http://localhost:8081/"
$env:QA_OUT_DIR = "qa/reports/custom"
```

- `CHROME_PATH` 必填：未设置或文件不存在时清晰报错并退出 1。
- `web_bridge_check.mjs` 不需要手动开服务；前提是 `game/build/web` 与 `game/build/web-qa` 均已构建。失败时在 `qa/reports/failures/` 写 `screenshot.png / console.log / log.txt / meta.json / digest.json / report.md`。

### 8. P2 自动化测试（运行时 / 属性 / E2E / 性能 / CI）

```powershell
# 无头运行时套件（unit/scene/prop/boss/perf；任一失败或引擎 ERROR 退出 1；报告写 qa/reports/p2/）
npm run test:runtime
npm run test:unit; npm run test:scene; npm run test:boss; npm run test:perf-logic

# 500 种子属性（Godot 生成数据集 -> fast-check 500 次抽样 + 全量扫描）
npm run test:prop

# Playwright 关键路径 E2E（需 build:web:qa；默认关键用例连续 3 次 + 失败四件套探针）
npm run test:e2e

# 浏览器：真实 GPU + 手机视口 / WebAudio 输出端 RMS / Web 性能基线 + 门禁
npm run serve:web    # 另开终端
npm run qa:gpu-mobile
npm run qa:audio
npm run qa:perf      # 写 qa/reports/web_perf/perf.json（三模式阈值 50fps）
node qa/tools/config-guards.mjs --perf qa/reports/web_perf/perf.json

# 资源重建（6 帧扩展 -> 新池道具图标 -> 重画 -> HD 精修 -> Godot 导入；改资产后运行）
npm run assets:rebuild

# CI 同源套件（PR 快套件 19 步 / Nightly 全量含 P1 验收与 E2E 3 连）
npm run ci:quick
npm run ci:full
```

- 测试运行器为项目内轻量 GDScript 断言框架（未引入 GdUnit4/GUT 外部插件）；属性测试用 Node fast-check 驱动 Godot 生成的数据集（Python+Hypothesis 因本机 pip 构建失败未采用）。
- 真实 GPU QA 使用本机 Chrome D3D11 硬件渲染（实测 NVIDIA RTX 4060 Laptop，游玩帧率采样通过）；手机端为 375×667 触屏视口模拟，不是实体手机。
- 音频 QA 用 WebAudio 输出端 Analyser 测音乐/射击 RMS（点击与纯键盘两条路径），**不是人耳听感评审或真人盲测**。
- Playwright 失败现场写在 `qa/reports/p2/e2e-failures/<case>-<时间>/`（`screenshot.png + console.log + meta.json + trace.zip`，已忽略）。
- 已知未执行/待人工：实体手机真机、人耳听感与真人盲测、录屏/演示视频、跨平台确定性。GitHub Actions 远端 `quick` 已于 2026-12-23 实跑通过（run 51116913872，见 `docs/qa/quality-report.md` §12）；`nightly` 尚未验证。

## 目录结构

```text
binding-of-Duoduo/
├─ game/                          Godot 4.7.2 工程（project.godot 含 Input Map / export_presets.cfg 含 Web + WebQA）
│  ├─ autoload/                   Config / Rng / Controls / EventBus / GameState / SpriteFactory / AudioDirector / QaBridge
│  ├─ data/                       角色（4，含隐藏糖糖）、36 件道具、5 池（item_pools）、4 套装（sets）、消耗品、敌人、Boss 招式表（bosses）、诅咒、24 组协同、房间词缀（7）、精英词缀、房间规则（room_rules）、楼层表（floors）、房间类型表（rooms）、契约（contracts）、挑战（challenges）、交易（deals）
│  ├─ systems/                    战斗、道具效果、构筑解析（build_resolver）、经济/半心（economy）、商店/交易（shop_system）、地牢生成器 v2、深潜协议、modifiers、endings、seed_codec、daily、meta_store、digest（快照/摘要 v4）、replay（v4）、failure_bundle、位图字体
│  ├─ scenes/                     主场景、世界绘制、HUD、实体（player/enemy/pickups/projectiles）与特效
│  ├─ cli/                        cli_main.tscn（轻量无头场景）、cli_runner.gd、run_session.gd、bots.gd
│  ├─ qa_tests/                   P2 运行时测试场景与断言（unit/scene/prop/boss/perf）
│  ├─ assets/sprites/             246 张基线像素精灵（含 27 组 6 帧与 36 个池道具图标）+ sprites.json
│  ├─ assets/sprites_hd/          246 张高分辨率/精修精灵 + 报告
│  ├─ assets/font/                Fusion Pixel 12px TTF + OFL 许可 + ASCII 5x7 位图字模
│  ├─ web/serve.mjs               零依赖本地静态服务器（支持端口与 --dir）
│  └─ build/                      导出产物（gitignore）：web/ 与 web-qa/
├─ qa/
│  ├─ tools/                      配置守卫、资产/6 帧/池道具图标脚本、像素 QA、浏览器/GPU/音频/性能 QA（含 web_bridge_check.mjs）
│  ├─ replay/                     replay-v5.schema.json、example-replay-v5.json
│  ├─ sim/                        matrix.json、sweep.mjs（P3-D 批量仿真入口）
│  └─ reports/                    生成报告/截图/失败包/验收产物（gitignore）
├─ scripts/
│  ├─ build_web.mjs               生产/QA Web 构建入口
│  ├─ cli/                        common、sim、replay、trace_diff、verify_p1、p2_runtime_tests、property_tests、e2e_playwright、smoke_run、godot_import、p3_balance_sample
│  └─ ci/                         lib.mjs、quick.mjs、full.mjs（本地与 GitHub Actions 同源）
├─ .github/workflows/ci.yml       PR 快套件 + Nightly 全量（quick 远端已跑通；nightly 未验证，见质量报告 §12）
├─ docs/                          架构、确定性规格与实测、素材来源、AI 声明、item-catalog、ADR（0001/0002 P3-S、0004 P3-A、0005 P3-A+、0006 P3-C、0007 P3-D、0008 P3-B）、QA 文档（test-plan/test-cases/bug-report/quality-report/balance-report/p3-sweep-report）
├─ package.json / package-lock.json
├─ .gitignore / .gitattributes
└─ README.md
```

## 工具速查

| 命令 | 作用 | 依赖 |
|---|---|---|
| `npm run test:guards` | 静态配置/确定性契约守卫（135 项；非单元测试；`--perf` 环境项见质量报告） | Node |
| `npm run test:runtime` | 无头运行时 unit/scene/prop/boss/perf 套件（75+11+5+7+3=101 断言；写 `qa/reports/p2/`） | Node + Godot 4.7.2 |
| `npm run test:p3-balance` | 小样本仿真报告（GreedyBot 规则代理，非人类难度结论） | Node + Godot 4.7.2 |
| `npm run test:p3-sweep` | P3-D 小矩阵批量仿真（ExplorerBot 基线 + 挑战/契约/每日；写 `docs/qa/p3-sweep-report.md` 等） | Node + Godot 4.7.2 |
| `npm run test:prop` / `test:property` | 500 种子属性数据集 + fast-check 500 次抽样 | Node + Godot 4.7.2 |
| `npm run test:e2e` | Playwright 关键路径（开局换角色/暂停冻结/过门/X 模式，3 连）+ 失败四件套探针 | Node + Chrome + QA Web 构建 |
| `npm run qa:gpu-mobile` | 真实 D3D11 GPU 渲染器/游玩帧率 + 375×667 触屏视口截图 | Node + Chrome + `serve:web` |
| `npm run qa:audio` | WebAudio 输出端音乐/射击 RMS 自动化（点击与纯键盘两条路径） | Node + Chrome + `serve:web` |
| `npm run qa:perf` | Web 性能基线 JSON（环境指纹 + 三模式 50fps 阈值） | Node + Chrome + `serve:web` |
| `npm run assets:rebuild` | 6 帧扩展 → 池道具图标 → 重画 → HD 精修 → Godot 导入 | Node + Godot 4.7.2 |
| `npm run ci:quick` / `ci:full` | PR 快套件（19 步）/ Nightly 全量（含 P1 验收、E2E 3 连）；与 GitHub Actions 同源 | Node + Godot + Chrome |
| `npm run build:web` / `npm run build:web:qa` | 校验版本/模板并导出生产 Web / QA Web，写 `build-info.json` | Godot 4.7.2 + 模板 |
| `npm run serve:web` | 本地静态服务 `game/build/web`（`node game/web/serve.mjs [端口] [--dir=...]`） | Node |
| `npm run qa:bridge` | 生产/QA 两套构建的只读 QA Bridge + 暂停冻结 tick 浏览器验收 | Node + Chrome + 两套 Web 构建 |
| `npm run qa:hero-art` / `npm run qa:sprites` | 角色 HD / 精灵与 HUD 像素 QA | Node |
| `npm run assets:redraw` / `npm run assets:refine` | 重画关键图标/角色/门；确定性精修覆盖包 | Node |
| `npm run sim -- ...` | 无头仿真/录制/生成审计（`scripts/cli/sim.mjs`） | Node + Godot 4.7.2 |
| `npm run replay -- <replay.json>` | 回放运行与校验（`scripts/cli/replay.mjs`） | Node + Godot 4.7.2 |
| `npm run trace:diff -- a b [snapsA] [snapsB]` | 首个差异 tick 与字段级 diff | Node |
| `npm run verify:p1 -- --web` | P1 验收汇总（可加 `--skip-heavy --skip-trace --skip-web`） | Node + Godot 4.7.2（`--web` 另需 Chrome 与两套构建） |
| `node qa/tools/web_*.mjs` | P0 浏览器冒烟、角色选择、视觉回归、测试模式/性能采样 | Node + Chrome + `serve:web` |
| `node qa/tools/hero_seed.mjs` / `seed_preview.mjs` | 角色种子图 / 房间视觉预览 | Node |
| `node qa/tools/record_demo.mjs` | 真实运行录屏 | Node + Chrome + ffmpeg |

环境变量：`GODOT_BIN`（构建与 CLI）、`GODOT_TEMPLATES_DIR`、`GIT_COMMIT`、`P1_BUILD_ID`（失败包/验收 buildId，缺省取短 commit，脏工作区带 `-dirty`）、`CHROME_PATH`（浏览器 QA 必填）、`GAME_URL`、`QA_OUT_DIR`、`QA_FAILURE_DIR`、`FFMPEG_PATH`。

## 确定性边界（摘要）

- 保证（同一构建/本机）：同种子 + 同角色/配置 + 同初始配置 + 同逐 tick 输入脚本 → 同 `snapshot-v5` 摘要（检查点每 60 tick + 终局）。`runConfig` 固化契约/挑战/修正器/解锁哈希/每日日期；`run` 含交易/结局/发现等 P3-C/D 状态；玩法随机流 `generation/combat/loot` 进摘要；`bot`（输入已录制固化）与 `presentation`（纯表现）不进摘要；构建信息/时间/绝对路径/实时档案不进摘要。
- 明确未覆盖：渲染帧率、粒子、相机、音效、HUD 动画；浏览器 E2E-09～13 未执行；部分新协同/被动只有组合断言或静态接线；跨平台/跨机器浮点一致性（未实测，回放拒绝不同 Godot 版本）。平衡报告仅为 GreedyBot/ExplorerBot 规则代理小样本，不代表人类难度。
- 完整规格、白名单、回放/失败包字段、重开清理清单、BUG-0005 分支房实测与 15×9 边界审计结论见 [`docs/determinism.md`](docs/determinism.md)；实测数字见 [`docs/qa/quality-report.md`](docs/qa/quality-report.md)。

## 字体、素材与 AI 声明

- **字体**：中文使用 TakWolf 的 [Fusion Pixel Font](https://github.com/TakWolf/fusion-pixel-font) `12px proportional zh_Hans`（release `2026.11.10`），许可为 **SIL OFL 1.1**。字体文件与原始许可文本随包放在 `game/assets/font/`（`fusion-pixel-12px-proportional-zh_hans.ttf`、`FusionPixel-OFL.txt`、`FusionPixel-LICENSES/` 下的第三方 OFL/Galmuri 许可、`NOTICE.md`）。旧的中文黑体 `SimHei.ttf` 已移除。ASCII 使用仓库内 5x7 位图字模 `bitmap5x7.json`。
- **像素素材**：`game/assets/sprites/` 与 `game/assets/sprites_hd/` 下各 **246 张** PNG 全部由 `qa/tools/` 的脚本逐像素程序化绘制/精修（含 36 个池道具图标与契约商人 NPC、P3-B 新增 12 个图标、Boss 扩展新增 boss4/5/6 各 6 帧、糖糖 12 帧）；含 27 个角色/敌人基础组 × 6 帧（行走 0..3 / 攻击 4 / 受击 5）。P0 用新的原创角色设计（朵朵：粉脸 + 头顶金色小花 + 青绿背带裤；蓝豆：蓝色豆子 + 双叶嫩芽 + 橙围巾；卷卷：淡紫云朵羊 + 金色弯角 + 绿背带裤）重绘三角色 HD 帧与对应基线图；P3-L 新增糖糖（棕发小男孩、黄色雨衣、糖纸小包）。
- **音频**：仓库不含任何外部音频文件，音效/BGM 由 `game/autoload/audio_director.gd` 运行时合成。
- **AI 使用**：代码、像素绘制算法、工具脚本与文档在 AI 编程助手辅助下生成/改写，由用户给出需求、视觉取舍与验收结论；未使用文生图/图生视频模型。详见 [`docs/ai-usage.md`](docs/ai-usage.md) 与 [`docs/asset-sources.md`](docs/asset-sources.md)。
- **授权说明**：仓库目前未附整体开源许可证（`package.json` 标为 `UNLICENSED`），代码与原创美术的授权方式待作者确认；字体按 OFL 1.1 随附许可。公开前请自行完成名称查重与商标/著作权风险评估。

## 文档索引

- [docs/ai-usage.md](docs/ai-usage.md) — AI 使用声明与人工介入范围
- [docs/asset-sources.md](docs/asset-sources.md) — 逐项素材来源、字体许可与复核方式
- [docs/architecture.md](docs/architecture.md) — 工程结构、autoload、固定 tick/输入/确定性数据流、CLI 与 QA 工具链
- [docs/determinism.md](docs/determinism.md) — P1 确定性规格、随机流/输入/tick/快照/回放/失败包、白名单与实测表
- [docs/qa/test-plan.md](docs/qa/test-plan.md) — 测试计划（P1 + P2 + P3-S + P3-A 实测、P3-B～D 当前实现与限制）
- [docs/qa/test-cases.md](docs/qa/test-cases.md) — 自动化检查与用例结果清单（P0/P1/P2/P3-S/P3-A/P3-B～D/P3-L 实测 + 人工未执行项）
- [docs/qa/bug-report.md](docs/qa/bug-report.md) — 缺陷记录、P1/P2 修复闭环与排查结论
- [docs/qa/quality-report.md](docs/qa/quality-report.md) — P1 + P2 + P3-S + P3-A + P3-B/C/D + P3-L/质量缺口实测质量报告（含限制）
- [docs/qa/balance-report.md](docs/qa/balance-report.md) — P3 小样本健壮性/平衡冒烟报告（GreedyBot 规则代理；v0.5.0 历史）
- [docs/qa/p3-sweep-report.md](docs/qa/p3-sweep-report.md) — P3-D 小矩阵批量仿真报告（ExplorerBot；v0.5.0 历史；26 局，0 通关 / 16 死亡 / 10 超时 / 0 错误）
- [docs/item-catalog.md](docs/item-catalog.md) — 36 件池道具、24 协同、4 套装与角色初始物目录
- [docs/adr/0001-p3-s-item-pools-and-build.md](docs/adr/0001-p3-s-item-pools-and-build.md) / [0002-p3-s-half-heart-shop-and-deal.md](docs/adr/0002-p3-s-half-heart-shop-and-deal.md) — P3-S 设计与取舍
- [docs/adr/0004-map-generation-rules.md](docs/adr/0004-map-generation-rules.md) — P3-A 楼层表、生成器 v2 与房间生态骨架
- [docs/adr/0005-p3-a-extra-bosses.md](docs/adr/0005-p3-a-extra-bosses.md) — P3-A+ 额外 Boss 阵容
- [docs/adr/0006-health-economy-and-deals.md](docs/adr/0006-health-economy-and-deals.md) — P3-C 天使/恶魔、炸弹破岩/隐藏门、诅咒/牺牲
- [docs/adr/0007-modifiers-meta-progression.md](docs/adr/0007-modifiers-meta-progression.md) — P3-D 修正器/契约/挑战/结局/种子码/每日/档案/批量仿真
- [docs/adr/0008-p3-b-items-synergies-sets.md](docs/adr/0008-p3-b-items-synergies-sets.md) — P3-B 36 道具/24 协同/3 套装
- [docs/adr/0009-p3-l-expansion.md](docs/adr/0009-p3-l-expansion.md) — P3-L 糖糖/宝库/雷暴/凶暴
- [docs/adr/0010-p3-quality-gaps.md](docs/adr/0010-p3-quality-gaps.md) — E2E-09～13/独立断言/诅咒支付/霜爆修复
- [qa/replay/replay-v5.schema.json](qa/replay/replay-v5.schema.json) — 回放 JSON Schema；示例 [example-replay-v5.json](qa/replay/example-replay-v5.json)（`ruleset-p3-6`）

## 致谢

玩法结构上 inspired by The Binding of Isaac；标题、角色、Boss、道具、美术、音频与文本均为本项目原创内容，未使用其素材。
