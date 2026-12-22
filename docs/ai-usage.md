# AI 使用声明

> 最近更新：2026-12-23（P3-B/C/D 完成，P3 完整版 v0.5.0）。本文如实记录 AI 参与范围、人工介入内容与本轮 P0–P3 完整版的改写事实；不夸大个人编码量，也不把 AI 产出表述为手写原创。

## 1. 使用的工具与模型

- 原型阶段：使用 **CodeBuddy 内置 AI 编程助手（Tencent Hunyuan Hy）** 完成需求拆解、GDScript 编写、资产绘制算法设计与文档整理；调用项目内「游戏大师」技能做美术/像素纪律与试玩验收规范。
- P0 工程底座阶段：使用 **AI 编程助手（OpenCode 会话）** 完成去 IP 改名、角色与图标程序化重绘、开源字体替换、QA 工具环境变量化、静态守卫合并、Web 构建脚本与文档整理，并在本机执行自动化验证。
- P1 确定性核心阶段：使用 **AI 编程助手（OpenCode 会话）** 完成命名流 RNG、Controls 输入抽象、固定 60Hz tick、快照/摘要、replay-v1、无头仿真 CLI/基础 Bot、失败现场包、Web QA Bridge、P1 验收脚本与文档更新，并在本机执行实测；规划中未实现部分（P2/P3）如实保留为未实现。
- P2 测试与表现收尾阶段：使用 **AI 编程助手（OpenCode 会话）** 完成 6 帧角色/敌人序列帧与资产 QA、界面/角色表现层收尾、运行时 unit/scene/boss/perf 测试运行器、500 种子属性数据集与 fast-check 测试、Playwright E2E、真实 GPU/移动视口与 WebAudio RMS 自动化、性能基线/门禁、CI 工作流与全部文档更新，并在本机执行实测；人工听感、真人盲测、实体手机与 GitHub 远端 CI 未执行，如实保留为未验证。
- P3-S 玩法切片阶段：使用 **AI 编程助手（OpenCode 会话）** 完成 24 件道具/5 池权重不放回/池空降级、`BuildResolver` 与 9 类 hook 调度/预算封顶、16 组协同与「黏黏家族」套装、半心整数红心/魂心模型、商店 3 格与幸运折扣、安全宝藏房/2 波挑战房/Boss 后恶魔交易房、3 Boss 各 1 个数据表招式、6 个新道具图标、契约商人 NPC 与靠近道具描述浮窗、快照/摘要/回放 v2、P3 单测/生成审计/小样本仿真报告与 ADR/文档更新，并在本机执行实测；P3-A～D 尚未实现，真人新玩法试玩/平衡评审未执行。
- P3-A 章节路线与房间生态阶段：使用 **AI 编程助手（DeepSeek Harness 会话）** 完成 3 章 6 层 `Floors` 表、生成器 v2（主干+岔路/重试布局/死路优先/最远 Boss/隐藏房 2 锚点与爆破门候选/统一 finalize）、诅咒/牺牲房生成与骨架状态、章节横幅/楼层码/小地图图例、`snapshot-v3`/`digest-v3`/`replay-v3` 与示例重录、500 种子 × 6 层属性/生成审计、守卫/单测/文档更新，并在本机执行实测；P3-B～D 尚未实现，真人新玩法试玩/路线与可读性评审/平衡评审未执行。
- Boss 阵容扩展阶段（用户要求“新加3个boss让每层boss不一样”）：使用 **AI 编程助手（DeepSeek Harness 会话）** 新增 3 个原创 Boss（`boss4 腐沼巨蟾`、`boss5 霜羽雪鸮`、`boss6 熔心炎兽`），将 6 层映射为 6 个不同 Boss；为每只新 Boss 新增 3 个数据表招式/半血 phase2/预警/召唤 AI，新增 32×32 6 帧程序化像素资产，更新楼层/敌人/守卫/运行时测试/回放示例/平衡报告与 ADR 0005/README/HANDOFF/质量报告；并在本机执行 runtime 90/90、guards 132/132、sprites 222/25 组等验证。未做真人试玩/平衡评审，未重跑 ci:quick/E2E/GPU/音频。
- P3 完整版阶段（用户要求“接下来一次性完成 p3 所有内容”）：使用 **AI 编程助手（DeepSeek Harness 会话）** 完成 P3-B/C/D：36 件池道具（8 主动）/24 协同/3 套装/角色初始被动与 12 个新道具图标；天使/恶魔交易概率与二选一、炸弹破岩/隐藏门、诅咒/牺牲支付；`Modifiers`/5 契约/6 挑战/3 结局/种子码/每日/档案/历史/解锁/`ExplorerBot`/标题 UI/批量仿真；升级 `0.5.0`/`ruleset-p3-5`/`content-p3-4`/`snapshot-v4`/`digest-v4`/`replay-v4`，重录示例回放，更新守卫/单测/文档/报告并在本机实测。未做浏览器 E2E-09～13、真人试玩/平衡评审与部分新协同的独立场景断言。
- 辅助工具：Godot 4.7.2、Node.js 24、puppeteer-core 25.6.0、playwright-core 1.66.1、fast-check 5.0.1、ffmpeg（可选，仅录屏脚本使用）。
- **未调用文生图、图生图、文生视频等外部生成式模型**；游戏内像素图由项目脚本逐像素绘制/精修，演示视频由浏览器真实运行录屏得到。中文像素字体为第三方开源字体（TakWolf Fusion Pixel Font，SIL OFL 1.1），不是 AI 生成。

## 2. 使用阶段

贯穿需求澄清与方案规划、GDScript 实现、像素资产生成与重绘算法、静态验收脚本、浏览器自动化回归、性能采样脚本、开发/QA 文档与演示脚本编写，以及 P0 去 IP 与仓库卫生改造。

## 3. AI 生成与改写的内容

- **文本与代码为主**：
  - Godot 侧 GDScript：45 个 `.gd` 文件（约 **12,116** 行，含注释与空行；含 P1 的 `game/cli/*`、`game/systems/digest.gd`/`replay.gd`/`failure_bundle.gd`、`game/autoload/controls.gd`/`qa_bridge.gd`，P2 的 `game/qa_tests/qa_test_runner.gd` 与 `cli_runner` 连通性审计，P3-S 的 `build_resolver.gd`/`economy.gd`/`shop_system.gd`、`data/item_pools.gd`/`sets.gd`/`consumables.gd`/`bosses.gd`/`room_rules.gd`，P3-A 的 `data/floors.gd`/`rooms.gd` 与 `systems/dungeon_generator.gd` v2，Boss 扩展的 `data/enemies.gd`/`bosses.gd`/`floors.gd`、`scenes/entities/enemy.gd`、`scenes/world_view.gd` 与 `qa_test_runner.gd` 新 Boss 流程），包括 `game/scenes/main.gd`、`game/autoload/*`、`game/systems/*` 等。
  - QA 与资产工具：`qa/tools/` 下 **22 个 `.mjs`**（约 **3,740** 行，含 P3-S 的 `extend_item_icons.mjs`、P3-A 守卫更新与 **Boss 扩展新增的 `extend_bosses.mjs`**），含 `icon_art.mjs` 的像素绘制函数（P2 扩展到 6 帧）、`extend_actor_frames.mjs`、`config-guards.mjs`、`web_*.mjs`、`audio_qa.mjs`、`hero_art_qa.mjs`/`art_qa.mjs` 等；`scripts/` 下 15 个 `.mjs`（约 **1,629** 行，含 `cli/p3_balance_sample.mjs`），含 `build_web.mjs`、`cli/`（sim/replay/trace_diff/verify_p1/p2_runtime_tests/property_tests/e2e_playwright/smoke_run/godot_import）与 `ci/`（quick/full/lib）。以上为 Boss 扩展完成时统计，不含 `node_modules`、构建产物与报告。
  - 文档：`README.md`、`docs/` 下全部文档、旧版规划与开发日志。
- **像素资产**：`game/assets/sprites/` 与 `game/assets/sprites_hd/` 各 **234 张** PNG 均由脚本逐像素生成，不是 AI 直接输出的图片文件（P0 基线 109 张 + P2 新增角色帧 24 张、敌人/Boss 帧 64 张 + P3-S 新增 6 个池道具图标与契约商人 `dealKeeper` + Boss 扩展新增 3 个 Boss × 6 帧 = 18 张 + P3-B 新增 12 个池道具图标）。
  - P0 中三角色 HD 角色精灵按新的原创角色方案重写绘制函数并重新生成：朵朵（粉脸、居中圆鼻、头顶四瓣金色小花、青绿背带裤）、蓝豆（蓝色椭圆豆子、双叶嫩芽、橙色围巾）、卷卷（淡紫云朵小羊、金色弯角、绿色背带裤）。
  - P2 新增 6 帧序列：角色 0..3 四帧行走（抬脚/摆臂/前倾）、4 攻击（前伸/张口）、5 受击（闭眼/张口）；敌人/Boss 帧 2..5 由基线 0/1 帧确定性位移/上半身倾斜/镜像生成（不引入新颜色）；全部仍为像素脚本产物。
  - `qa/tools/redraw_icons.mjs` 重画 84 个关键键（含 36 个池道具图标、36 张角色帧、门），`qa/tools/refine_sprites.mjs` 对 **234 个键**生成精修覆盖包（P3 完整版轮 219 个发生精修变化；部分新道具图标基线即 PD-16 画法与重画覆盖字节一致）。
  - Boss 扩展的 3 个新 Boss 由 `qa/tools/extend_bosses.mjs` 以像素函数绘制 32×32 基线 0/1 帧（苔绿蟾蜍、冰蓝雪鸮、玄武岩+熔核炎兽），再由 `extend_actor_frames.mjs` 确定性生成 2..5 帧，`refine_sprites.mjs` 生成 HD 覆盖；不是文生图模型产物。
- **声音**：`game/autoload/audio_director.gd` 在运行时合成音效与 BGM，无外部音频素材；P2 修复 Web 无声（单 Master 总线 / 增益重调）并加入 WebAudio RMS 自动化验证。

## 4. 人工修改、取舍与验证

- 用户负责：需求定义、选题与玩法方向、角色/视觉取舍、审阅种子图与截图、给出验收结论；公开前查重、商标/著作权风险评估与整体许可证选择由用户决定并执行。
- 原型阶段用户人工给出多轮方向性反馈并批准过两张种子图（房间视觉、三角色剪影）；用户**未逐行手写代码**，但掌控美术方向与验收结论。
- P0 阶段：AI 按「去 IP + 原创配色/剪影差异化」要求重画三角色，保证配色、头饰与剪影与原 IP 有可辨识差异（`hero_art_qa.mjs` 实测两两剪影差异 0.192 / 0.268 / 0.296，阈值 > 0.10），替换掉旧角色名、旧 Boss 名、旧标题、旧字体与旧 IP 图标；本机运行了静态守卫、无头 smoke、Web 导出、浏览器冒烟/五态视觉/角色选择回归，并目视检查了渲染截图（截图保存在被忽略的 `qa/reports/`，不随仓库发布）。
- P1 阶段：AI 按规划完成确定性核心/回放/无头仿真/失败包/只读 QA Bridge 与对应验收脚本；实测结果（含未通过/未实现项）以 `docs/qa/quality-report.md` 与 `docs/determinism.md` 为准。用户参与需求确认、进度指令（含「继续」）与验收，未逐行手写代码。
- P2 阶段：AI 完成 6 帧序列帧与 QA、界面/角色表现收尾、无头运行时测试运行器、500 种子属性数据集 + fast-check、Playwright E2E、真实 GPU/移动视口与 WebAudio 自动化、性能门禁与 CI 工作流；用户给出「开始 P2，把未实现的加上，一次性完成」指令并验收。真实 GPU 帧率由本机 RTX 4060 实测；人耳听感、真人盲测、实体手机与 GitHub Actions 远端运行并未由 AI 执行，也未在文档中写成已验证。
- P3-S 阶段：AI 完成 24 件池道具/5 池/16 协同/1 套装与 `BuildResolver`、半心红心/魂心、商店 3 格、安全宝藏/挑战/恶魔交易房、Boss 新招式与 v2 快照/回放及对应测试/文档；用户给出「开始P3」指令。P3-A～D 当时仍未实现；GreedyBot 小样本报告不代表人类难度，未做新系统真人试玩或平衡评审。
- P3-A 阶段：AI 按用户「继续P3-A」指令完成 3 章 6 层 `Floors` 表、生成器 v2、隐藏房 2 锚点/可爆破门候选、诅咒/牺牲房骨架、章节横幅/楼层码/小地图图例、v3 快照/摘要/回放与 500 种子 × 6 层审计、守卫/单测/文档；P3-B～D 仍未实现；未做真人路线/可读性/平衡评审，GreedyBot 小样本仅健壮性数据。
- Boss 阵容扩展阶段：AI 按用户「新加3个boss让每层boss不一样」指令新增 boss4/5/6、6 层独立 Boss 映射、6 Boss × 3 招式与 AI、3 套 32×32 6 帧像素资产、楼层/敌人/守卫/运行时测试/回放/平衡报告/ADR 0005 与文档；用户未逐行手写代码；未做真人新 Boss 试玩/平衡评审，未重跑 ci:quick/E2E/GPU/音频。
- P3 完整版阶段：AI 按用户「接下来一次性完成 p3 所有内容」指令完成 P3-B/C/D 的代码/数据/资产/测试/文档与实测；用户未逐行手写代码；未执行浏览器 E2E-09～13、真人试玩/平衡评审，部分新协同/被动只有组合断言或静态接线。
- P3-L 与质量缺口阶段：AI 按用户「P3质量缺口和P3L的开发，一次性开发完」及后续明确「深层模式先不加」「AI失败分诊不做」完成隐藏角色糖糖（用户命名并指定小男孩）、宝库房、雷暴套装、凶暴词缀；补齐 E2E-09～13、新协同/被动独立断言、诅咒房进入支付场景，并修复霜星+暴风雪霜爆重复触发。用户未逐行手写代码；未做真人试玩、平衡、批量仿真重跑、深层模式或 AI 失败分诊。
- 本声明与 `docs/qa/quality-report.md` 中的数字均来自仓库脚本实测或文件统计；未测项标为「待测 / 尚未实现 / 待人工」，不编造代码量、测试数、缺陷数或性能数据。

## 5. 权利与授权检查

- 像素素材、UI 与运行时合成音频均由项目脚本生成，**未复制任何第三方官方美术/音频资源**，未使用第三方图库、文生图或文生视频工具。
- 旧 IP 名称与旧素材已在 P0 从公开仓库文本、文件名与资产中移除；原目录仅保存在本机备份中，不进入本仓库与 git 历史。`game/assets/font/` 中旧的中文黑体已删除，替换为 Fusion Pixel 12px proportional zh_Hans（SIL OFL 1.1），许可原文与第三方许可随包附在 `game/assets/font/`。
- 引擎与工具链：Godot Engine 4.7.2（MIT）、Node.js、puppeteer-core（Apache-2.0）、playwright-core（Apache-2.0）、fast-check（MIT）等开源组件；Web 导出模板为 Godot 官方导出模板；Python+Hypothesis 计划未采用（本机 pip 构建依赖失败）。
- **仍需注意**：仓库当前未附整体开源许可证（`package.json` 标为 `UNLICENSED`）；项目名、角色名与 Boss 名尚未完成公开查重，本仓库不声称已查重。公开或商业化前，请自行完成名称/商标检索并确认代码与美术的授权方式。

## 6. 人工介入程度总结

- **用户**：需求定义、玩法方向、视觉取舍、验收结论、公开前合规决策（高介入）。
- **AI**：代码/资产生成与重绘、自动化验证执行、文档整理与记录（执行与记录角色）。
