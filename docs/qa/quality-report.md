# 质量报告（P0 工程底座）

> 报告日期：2026-12-21 ｜ 阶段：P0 ｜ 结论：**P0 静态守卫、构建与浏览器冒烟/视觉回归在本机通过；单元测试、确定性/回放、属性测试、CI 与性能门禁尚未实现，性能未测。**

## 1. 被测对象与环境

| 项 | 值 |
|---|---|
| 仓库 | `binding-of-Duoduo`（P0 基线） |
| 工程 | Godot 4.7.2 工程 `game/`，Web 预设 `Web` → `game/build/web/index.html` |
| 操作系统 | Windows（win32） |
| Node.js / npm | v24.13.0 / 11.6.2 |
| Godot | `4.7.2.stable.official.ed1daf0bf` |
| 导出模板 | `4.7.2.stable`，`web_nothreads_release.zip`（本机 `%APPDATA%\Godot\export_templates\4.7.2.stable\`） |
| 浏览器 | Chrome `156.0.8078.80`（puppeteer-core `25.6.0`，`headless: true`，`--use-gl=angle --use-angle=swiftshader --enable-webgl`） |
| 视口 | 浏览器用例桌面视口 960×540；`web_visual_qa` 另有 375×667 手机视口 |

## 2. 结果汇总

| 检查 | 命令 | 结果 |
|---|---|---|
| 依赖安装 | `npm ci --no-audit --no-fund` | 退出码 0，added 25 packages |
| 静态配置守卫 | `npm run test:guards` | **86 OK / 0 FAIL**（`配置守卫通过：86/86`），退出码 0 |
| 角色 HD 像素 QA | `npm run qa:hero-art` | **PASS**，退出码 0 |
| 精灵与 HUD 像素 QA | `npm run qa:sprites` | 退出码 0 |
| 重画 / 精修覆盖包 | `npm run assets:redraw` → `npm run assets:refine` | 退出码 0；41 个重画键；109 键 / 94 refined |
| 种子预览脚本 | `hero_seed.mjs`、`seed_preview.mjs` | 退出码 0，输出到 `qa/reports/` |
| 无头自检 | `godot --headless --path game -- --smoke` | 退出码 0（**只打印不断言**，含 1 条退出时 ObjectDB 警告） |
| Web 构建 | `$env:GODOT_BIN=...; npm run build:web` | 退出码 0；9 个产物 43,094,110 字节（主仓库）/ 43,093,566 字节（LF 全新克隆） |
| 全新克隆复验 | 本地 clone 到临时目录后按 README：`npm ci` → `test:guards` → `build:web` | 536 个跟踪文件；守卫 86/86；构建退出码 0；`build-info.json` 记录与克隆时 HEAD 一致的 `gitCommit`、`gitDirty=false`；构建后 `git status` 干净 |
| `CHROME_PATH` 缺失负向校验 | 清除变量后 `node qa/tools/web_smoke.mjs` | 退出码 1，输出清晰中文提示 |
| Web 冒烟 | `node qa/tools/web_smoke.mjs` | 退出码 0；0 错误；canvas 960×540；3 张截图 |
| Web 五态视觉回归 | `node qa/tools/web_visual_qa.mjs` | **PASS**，退出码 0；6 张截图；0 错误 |
| 标题页角色选择回归 | `node qa/tools/web_char_select.mjs` | 退出码 0；0 错误；3 个标题变体；可开局并返回重选 |
| `X` 测试模式诊断 | `node qa/tools/web_test_x.mjs` | 退出码 0；0 错误；标题/游戏内截图均变化 |
| 单元 / 属性 / 回放 / 批量仿真 / CI / 性能门禁 | — | **未实现 / 未测**（见 §5） |

## 3. 静态与资产检查明细

### 3.1 `npm run test:guards`（86 项）

覆盖分组：数据集合与配置（角色 `duoduo/landou/juanjuan`、18 道具、16 敌人、3 Boss 名、4 诅咒、6 状态、关键常量、项目名、Web 预设）、深潜四系统配置与 14 处接线、玩法机制静态断言、资产覆盖包（基线 109 / 覆盖 109 / 缺失 0、重画 41、精修 109、角色 12 与门 2 尺寸）、去 IP 文本/文件名/索引键命中均为 0、README 致敬句仅出现 1 次、SimHei 已移除且 Fusion Pixel 与 OFL 文件存在、必需文档与入口存在。

> 注意：这是静态源码/资产检查，不是运行时单元测试。

### 3.2 角色美术 QA（`qa/tools/hero_art_qa.mjs`）

- 12 张 HD 角色精灵全部 `24×26`，可见色数 10–13，`semi=0`（无半透明像素），四角透明。
- 三角色剪影两两差异：朵朵 vs 蓝豆 `0.268`、朵朵 vs 卷卷 `0.192`、蓝豆 vs 卷卷 `0.296`（阈值 > 0.10）。
- 结论行：`hero art QA: PASS`（退出码 0）。
- 人工目视：已查看 `qa/reports/web_smoke/web_title.png`，三只新角色（粉脸+金花+背带裤、蓝色豆子+嫩芽+橙围巾、淡紫云朵羊+弯角）辨识差异明确，与原 IP 形象不同。

### 3.3 精灵与 HUD 像素 QA（`qa/tools/art_qa.mjs`）

- 样本 109 张，RGBA8、无交点，元数据不一致 0 处；尺寸范围 `6×6 .. 32×32`。
- 可见色数：min=1，p50=4，p90=8，max=11；无 32 色以上图片（0/109）。
- 半透明像素：2 张基线低分辨率图含半透明像素，共 112 像素（`heartEmpty.png` 64、`heartFull.png` 48，alpha 1–8）；角色 HD 均为 `semi=0`。记录为观察项 BUG-0010。
- 种子资产 16×16：色数 6、alphaLevels=2、semi=0 → PASS。
- HUD `_icon` 可解析 13 处，非整数缩放 1 处：`coin` 10×10 → 24×24（rx=ry=2.4），记录为 BUG-0009。
- 缩放常量：`SCALE=3`、`CHAR_SCALE=3`、`ENEMY_SCALE=4.05`（非整数）、`BOSS_SCALE=3`、`TEAR_SCALE=3.6`（非整数）。

### 3.4 资产重生成脚本

- `assets:redraw`：`[redraw_icons] 41 icons -> game/assets/sprites_hd`，退出码 0。
- `assets:refine`：`[refine] 109 sprites, 94 refined -> game/assets/sprites_hd`，退出码 0。
- 两者按「先 redraw 后 refine」顺序执行；未做跨机器字节级可复现性比对，故只证明本机可重跑。

## 4. 构建与浏览器实测明细

### 4.1 Web 构建

- 输出目录 `game/build/web/`（被忽略），产物 9 个：主仓库工作区（部分文件仍为 CRLF）构建总计 **43,094,110 字节**；全新克隆（Git 按 `.gitattributes` 规范化为 LF）构建总计 **43,093,566 字节**。两者 8 个产物字节数一致，仅 `index.pck` 不同（主仓库工作区 3,240,048 / 全新克隆 3,239,504 字节）：

| 产物 | 字节数 |
|---|---:|
| `index.wasm` | 39,514,754 |
| `index.pck` | 3,239,504（全新克隆）/ 3,240,048（主仓库工作区） |
| `index.js` | 279,815 |
| `index.png` | 21,443 |
| `index.apple-touch-icon.png` | 16,013 |
| `index.audio.worklet.js` | 7,298 |
| `index.icon.png` | 6,241 |
| `index.html` | 5,525 |
| `index.audio.position.worklet.js` | 2,973 |

- `build-info.json`（不入库）记录：`godotVersion=4.7.2.stable.official.ed1daf0bf`、`templateVersion=4.7.2.stable`、`templateFile=web_nothreads_release.zip`、UTC 构建时间与每个产物 SHA-256，以及 `gitCommit` / `gitDirty`；全新克隆构建后 `gitCommit` 与克隆时 HEAD 一致且 `gitDirty=false`。`bundleSha256` 以产物清单计算，不参与玩法摘要；主仓库工作区与全新克隆的 `bundleSha256` 不同，且同一全新克隆连续两次构建的 `bundleSha256` 相同。本轮未做跨机器/跨平台字节级可复现性验证，不声称跨环境产物哈希一致。
- 版本/模板/预设不一致时的失败分支代码已审阅，未在本轮做负向执行实验（见 TC-BUILD-003/004）。

### 4.2 无头自检（仅观察）

`godot --headless --path game -- --smoke` 退出码 0，关键打印：

```text
[test] 测试模式开启: 道具=18 协同=8 伤害=4.35 多重射击=5
[smoke] room types: { "start": 1, "combat": 1, "boss": 1, "item": 1, "shop": 1, "secret": 1 }
[smoke] room sizes: { "17x11": 5, "19x11": 1 }
[smoke] fixed sizes: start=17x11 boss=17x11
[smoke] start: floor=1 rooms=6 affixed=3 enemies=3 items=18 state=FLOOR
[smoke] end: state=PLAY floor=1 kills=5 bestCombo=3 synergies=8 grade=D enemies=6 maxBullets=6 hp=4.0 tears=13 bullets=0 parts=170
```

- stderr 出现 `WARNING: 2 ObjectDB instances were leaked at exit`（退出时 2 个对象未释放），已在 `bug-report.md` 记为观察项 BUG-0011。
- 该命令**无断言**，不计为测试通过。

### 4.3 浏览器回归

| 用例 | 实测输出 |
|---|---|
| `web_smoke.mjs` | `canvas: {"w":960,"h":540,"visible":true}`；`errors: 0`；截图 `web_title.png` 24,868 B、`web_play.png` 71,817 B、`web_action.png` 70,503 B |
| `web_visual_qa.mjs` | 截图 6 张：`visual_open` 68,294、`visual_wall` 68,723、`visual_transition` 68,674、`visual_locked` 72,214、`visual_bullets` 90,057、`visual_mobile` 40,530 字节；`console errors: 0`；`visual QA: PASS` |
| `web_char_select.mjs` | `title variants (of 4): 3`；`returned to title: true | reselectable: true`；`console lines: 9 errors: 0`；截图 7 张（24479–30171 B） |
| `web_test_x.mjs` | `x_0_title.png` 哈希 `9ad358e0b8fa`、`x_1_after_title_x.png` `3713fcd0ec3e`、`x_2_after_play_x.png` `209f7f5aceb6`；`title -> after X@TITLE : DIFFERENT`、`after X@TITLE -> X@PLAY: DIFFERENT`；`test-mode prints: 2`；`errors: 0` |
| 缺 `CHROME_PATH` 负向校验 | `[web_smoke] 缺少环境变量 CHROME_PATH：请将其设为 Chrome/Chromium 可执行文件的绝对路径。` 并退出 1 |

- 以上截图与 `visual_qa_report.json` 均保存在被忽略的 `qa/reports/`，不进入仓库。
- 人工目视 `web_title.png`：标题「朵朵的结合」使用 Fusion Pixel 字体正常渲染；选角面板显示「朵朵 / 大招·泥团震击 / 生命 3 伤害 1.5 射速 0.42 移速 150」等中文，无缺字方框。`web_play.png`：进入房间，角色为新的朵朵造型，HUD/门/地砖正常。

## 5. 未测 / 未实现（不得写成已验证）

| 项 | 状态 |
|---|---|
| 运行时单元测试（GdUnit4/GUT） | 尚未引入，0 条 |
| 固定种子确定性 / `gen_floor` 100 次摘要一致 | 未实现，未测（现状见 `docs/determinism.md`） |
| 回放录制/回放一致性/首次偏差定位 | 未实现，未测 |
| 属性测试（500 种子）、无头批量仿真（200 局） | 未实现，未测 |
| GitHub Actions CI（PR/Nightly） | 未实现 |
| 性能基线（idle/play/testmode fps） | 本轮未采集；不沿用旧记录的数字，不给出 fps 结论 |
| `record_demo.mjs` 录屏与演示视频 | 本轮未执行；旧视频不进入新仓库 |
| `fetch_web_template.mjs` 下载模板 | 本轮未执行（使用本机已装模板） |
| Godot Web 在真实 GPU / 移动设备上的兼容性 | 未测（仅 headless SwiftShader 桌面与手机视口模拟） |
| `git ls-files` 仓库卫生与旧 IP 扫描 | 提交前 `git add -A` 后复核：`git ls-files` 共 536 个文件（game 506、qa/tools 16、docs 8、scripts 1、根配置 5），不含 `_setup/`、`build/`、`.godot/`、`node_modules/`、`qa/reports/`、zip/视频/导出产物；候选文件全量扫描旧 IP 关键词命中 0，致敬词仅出现在 README 致敬句；单文件最大为字体 TTF 7,316,996 字节，仓库候选总计约 8.0 MB |

## 6. 结论与下一步

- P0 工程底座检查项：去 IP（文本/文件名/索引键命中 0、角色美术重绘通过）、字体替换（OFL 随附、中文渲染正常）、可复现 Web 构建（Godot 4.7.2 + 模板校验、`build-info.json`）、工具环境变量化（`CHROME_PATH` 缺失清晰报错）、静态守卫（86 项通过）、文档骨架（README + `docs/` 8 份，其中 QA 4 份）均已完成并有本轮实测输出。
- **未完成**：P1（确定性随机、输入抽象、固定 tick、摘要、回放、无头仿真 CLI、失败包、QA Bridge）与 P2（单元/属性/场景测试、CI、性能门禁）。本报告不声称这些能力已存在。
- 下一步建议：按 `docs/determinism.md` §6 先完成 P1；在引入 CI 前先选定 GdUnit4/GUT 与 Playwright/puppeteer 路线；公开前完成名称查重、许可证选择与权利复核。
