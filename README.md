# 朵朵的结合（binding-of-Duoduo）

原创像素 Roguelike 地牢射击游戏，Godot 4.7.2 工程，可导出为 Web 版；仓库同时包含静态配置守卫、像素资产 QA 与浏览器回归脚本。

> 当前阶段：**P0 工程底座**——去 IP 改名与原创角色重绘、开源字体替换、可复现 Web 构建、工具环境变量化、文档骨架。玩法逻辑保持基线未改动；P1 的确定性核心与 P2 的测试金字塔尚未开始。

## 游戏是什么

俯视角像素地牢射击：WASD 移动、方向键射击，清光当前房间的敌人后房门解锁，逐层深入；随机房间尺寸、精英与三场 Boss 战、18 种道具、8 组道具协同、楼层诅咒、房间词缀与精英词缀组成每局变化。

- 3 名原创角色：**朵朵**（均衡，怒气「泥团震击」）、**蓝豆**（重击/高容器，怒气「蛮牛冲撞」）、**卷卷**（高射速/低基础伤害，怒气「云绒屏障」）。
- 3 层、3 个 Boss：**泥沼巨像**（`boss`）、**霜铃守卫**（`boss2`）、**熔核暴君**（`boss3`）。
- 16 个敌人定义（13 小怪 + 3 Boss）、18 种道具、4 种楼层诅咒、8 组协同、6 种房间词缀、4 种精英词缀。

操作：`WASD` 移动 ｜ 方向键 瞄准射击 ｜ `R` 怒气大招 ｜ `空格` 主动道具 ｜ `B` 放炸弹 ｜ `E` 交互/开箱/购买 ｜ `P` / `Esc` 暂停 ｜ `Q` 返回标题 ｜ `X` 测试模式（标题页直接开局并满配）｜ `M` 静音 ｜ `T` 音乐开关 ｜ `回车` 开始游戏 / 标题页 `A`/`D` 或方向键切换角色。

## 当前状态（如实说明）

| 项 | 状态 |
|---|---|
| 去 IP 改名、角色重绘、旧 IP 关键词与素材清零 | 已完成，静态守卫覆盖 |
| Fusion Pixel 字体替换与许可随附 | 已完成，Web 导出截图中文字正常渲染 |
| `qa/tools/*` 环境变量化（`CHROME_PATH` / `GAME_URL` / `QA_OUT_DIR` / `FFMPEG_PATH`） | 已完成；缺失 `CHROME_PATH` 时清晰报错并退出 1 |
| `scripts/build_web.mjs` 与根 `package.json` / lockfile | 已完成，本机 Godot 4.7.2 实测导出成功 |
| 静态配置守卫 `npm run test:guards` | 通过（静态源码/资产/文档/去 IP 检查） |
| 无头自检 `godot --headless --path game -- --smoke` | 退出码 0（**只打印，不断言**） |
| Web 冒烟 / 五态视觉 / 角色选择回归 | 本机通过：0 控制台错误（详见 `docs/qa/quality-report.md`） |
| 单元测试、属性测试、回放、无头批量仿真、CI、性能门禁 | **尚未实现 / 待测**（P1–P2 计划） |

> 配置守卫是**静态源码检查**，用来防止配置、接线、资产与命名回退，**不是单元测试**，也不能证明玩法逻辑正确。

## 环境要求

- **Node.js 24.x**（`engines: >=24.0.0 <25`；P0 实测 `v24.13.0`，npm `11.6.2`）。
- **Godot 4.7.2 stable 标准版**（实测 `4.7.2.stable.official.ed1daf0bf`）。仅构建 Web 不需要 .NET 版。
- **Godot 4.7.2.stable 导出模板**，至少包含 `web_nothreads_release.zip`。默认查找路径：
  - Windows：`%APPDATA%\Godot\export_templates\4.7.2.stable\`
  - macOS：`~/Library/Application Support/Godot/export_templates/4.7.2.stable/`
  - Linux：`~/.local/share/godot/export_templates/4.7.2.stable/`
  - 也可用环境变量 `GODOT_TEMPLATES_DIR` 指向该版本目录或其上级目录。
- **Chrome / Chromium**：仅浏览器 QA 脚本需要，通过 `CHROME_PATH` 指定（实测 Chrome `156.0.8078.80`）。
- **ffmpeg**：仅 `qa/tools/record_demo.mjs` 录屏需要，通过 `FFMPEG_PATH` 指定（默认 `ffmpeg`）。

## 快速开始

### 1. 安装依赖

```powershell
npm ci
```

`npm ci` 只安装 `devDependencies`（`puppeteer-core 25.6.0`），供浏览器 QA 脚本使用；仓库本身没有前端打包依赖。

### 2. 打开 Godot 工程

用 Godot 4.7.2 编辑器导入/打开 `game/` 目录（`game/project.godot`）。命令行等价写法：

```powershell
godot --path game --editor
```

Windows 上若未把 Godot 加入 `PATH`，请把 `godot` 换成 Godot 4.7.2 可执行文件的绝对路径。

### 3. 无头自检（只打印）

```powershell
godot --headless --path game -- --smoke
```

该命令模拟一局并打印房型/房间尺寸/状态等数据，**只打印不断言**，不能替代单元测试。

### 4. 构建 Web

`scripts/build_web.mjs` 会依次校验 Web 导出预设、Godot 版本、导出模板，执行 `--headless --export-release "Web" game/build/web/index.html`，并在 `game/build/web/build-info.json` 写入版本、commit（若可用）、UTC 时间、产物字节数与 SHA-256。

PowerShell：

```powershell
$env:GODOT_BIN = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"
npm run build:web
```

bash：

```bash
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 npm run build:web
```

- Windows 上若 `GODOT_BIN` 指向 `*_win64.exe`，脚本会在同目录存在 `*_win64_console.exe` 时自动改用 console 包装器，便于捕获导出日志。
- 版本不匹配（非 `4.7.2`）或缺少模板时脚本直接失败并给出明确提示；不会静默产出。
- 构建产物写入 `game/build/web/`（已在 `.gitignore` 中忽略）。`build-info.json` 仅用于报告与界面展示，**不参与玩法摘要**。

### 5. 本地运行 Web 版

```powershell
npm run serve:web
# 浏览器打开 http://localhost:8080/
```

`game/web/serve.mjs` 是零依赖 Node 静态服务器，从 `game/build/web/` 提供文件；线程版模板需要时自动附带 COOP/COEP 响应头。Godot Web 导出不能用 `file://` 直接打开。

### 6. 静态配置守卫

```powershell
npm run test:guards
# 等价于: node qa/tools/config-guards.mjs
```

覆盖：数据集合与常量、深潜四系统接线、玩法机制静态断言、资产覆盖包/重画/精修索引、去 IP 文本与文件名扫描、README 致敬句唯一性、字体与许可文件、必需文档与入口存在。可选 `--perf <path>` 对 `web_perf.mjs` 输出做 `fps ≥ 50` 门禁（P0 未把性能采集当成验收依据）。

### 7. 浏览器 QA（需先启动 `npm run serve:web`）

```powershell
$env:CHROME_PATH = "C:\Program Files\Google\Chrome\Application\chrome.exe"
node qa/tools/web_smoke.mjs        # 标题/开局/移动/射击截图 + 控制台错误
node qa/tools/web_visual_qa.mjs    # 五态 + 手机视口截图与报告
node qa/tools/web_char_select.mjs  # 标题页换角色回归
node qa/tools/web_test_x.mjs       # X 测试模式/快照像素诊断
node qa/tools/web_perf.mjs         # 帧率采样（仅打印，非门禁）
```

- `CHROME_PATH` 必填：未设置或文件不存在时脚本打印清晰错误并以退出码 1 结束。
- 可选 `GAME_URL`（默认 `http://localhost:8080/`）或把 URL 作为第一个位置参数传入。
- 可选 `QA_OUT_DIR` 覆盖输出目录；默认输出到 `qa/reports/<脚本名>/`（已忽略，不入库）。

## 目录结构

```text
binding-of-Duoduo/
├─ game/                          Godot 4.7.2 工程（project.godot / export_presets.cfg）
│  ├─ autoload/                   全局单例：Config / Rng / EventBus / GameState / Effects / SpriteFactory / AudioDirector
│  ├─ data/                       角色、道具、敌人、诅咒、协同、房间词缀、精英词缀
│  ├─ systems/                    战斗、道具效果、地牢生成、深潜协议、位图字体
│  ├─ scenes/                     主场景、世界绘制、HUD、实体与特效
│  ├─ assets/sprites/             109 张基线像素精灵 + sprites.json
│  ├─ assets/sprites_hd/          109 张高分辨率/精修精灵 + 报告
│  ├─ assets/font/                Fusion Pixel 12px TTF + OFL 许可 + ASCII 5x7 位图字模
│  ├─ web/serve.mjs               零依赖本地静态服务器
│  └─ build/                      导出产物（gitignore）
├─ qa/
│  ├─ tools/                      配置守卫、像素 QA、素材脚本、浏览器 QA（16 个 .mjs）
│  └─ reports/                    生成报告与截图（gitignore）
├─ scripts/build_web.mjs          可复现 Web 构建入口
├─ docs/                          架构、确定性现状、素材来源、AI 声明、QA 文档
├─ package.json / package-lock.json
├─ .gitignore / .gitattributes
└─ README.md
```

## 工具速查

| 命令 | 作用 | 依赖 |
|---|---|---|
| `npm run test:guards` | 静态配置守卫（非单元测试） | Node |
| `npm run build:web` | 校验版本/模板并导出 Web，写 `build-info.json` | Godot 4.7.2 + 模板 |
| `npm run serve:web` | 本地静态服务 `game/build/web/` | Node |
| `npm run qa:hero-art` | 角色 HD 精灵尺寸/颜色/半透明/剪影差异 QA | Node |
| `npm run qa:sprites` | 像素精灵与 HUD 图标缩放 QA | Node |
| `npm run assets:redraw` | 重画关键图标、角色与门（需在精修前运行） | Node |
| `npm run assets:refine` | 对基线精灵做确定性精修并更新覆盖包 | Node |
| `node qa/tools/hero_seed.mjs` / `seed_preview.mjs` | 生成角色种子图 / 房间视觉预览 | Node |
| `node qa/tools/fetch_web_template.mjs` | 下载并校验 Godot 4.7.2 Web 导出模板 | Node + 网络 |
| `node qa/tools/web_*.mjs` | 浏览器冒烟、角色选择、视觉回归、性能采样 | Node + Chrome + `serve:web` |
| `node qa/tools/record_demo.mjs` | 真实运行录屏 | Node + Chrome + ffmpeg |

环境变量：`CHROME_PATH`（浏览器 QA 必填）、`GAME_URL`、`QA_OUT_DIR`、`GODOT_BIN`、`GODOT_TEMPLATES_DIR`、`GIT_COMMIT`、`FFMPEG_PATH`。

## 字体、素材与 AI 声明

- **字体**：中文使用 TakWolf 的 [Fusion Pixel Font](https://github.com/TakWolf/fusion-pixel-font) `12px proportional zh_Hans`（release `2026.11.10`），许可为 **SIL OFL 1.1**。字体文件与原始许可文本随包放在 `game/assets/font/`（`fusion-pixel-12px-proportional-zh_hans.ttf`、`FusionPixel-OFL.txt`、`FusionPixel-LICENSES/` 下的第三方 OFL/Galmuri 许可、`NOTICE.md`）。旧的中文黑体 `SimHei.ttf` 已移除。ASCII 使用仓库内 5x7 位图字模 `bitmap5x7.json`。
- **像素素材**：`game/assets/sprites/` 与 `game/assets/sprites_hd/` 下 109 × 2 张 PNG 全部由 `qa/tools/` 的脚本逐像素程序化绘制/精修；P0 用新的原创角色设计（朵朵：粉脸 + 头顶金色小花 + 青绿背带裤；蓝豆：蓝色豆子 + 双叶嫩芽 + 橙围巾；卷卷：淡紫云朵羊 + 金色弯角 + 绿背带裤）重绘了三角色 12 张 HD 与对应基线图。
- **音频**：仓库不含任何外部音频文件，音效/BGM 由 `game/autoload/audio_director.gd` 运行时合成。
- **AI 使用**：代码、像素绘制算法、工具脚本与文档在 AI 编程助手辅助下生成/改写，由用户给出需求、视觉取舍与验收结论；未使用文生图/图生视频模型。详见 [`docs/ai-usage.md`](docs/ai-usage.md) 与 [`docs/asset-sources.md`](docs/asset-sources.md)。
- **授权说明**：仓库目前未附整体开源许可证（`package.json` 标为 `UNLICENSED`），代码与原创美术的授权方式待作者确认；字体按 OFL 1.1 随附许可。公开前请自行完成名称查重与商标/著作权风险评估。

## 文档索引

- [docs/ai-usage.md](docs/ai-usage.md) — AI 使用声明与人工介入范围
- [docs/asset-sources.md](docs/asset-sources.md) — 逐项素材来源、字体许可与复核方式
- [docs/architecture.md](docs/architecture.md) — 工程结构、状态机、构建与 QA 工具链
- [docs/determinism.md](docs/determinism.md) — 确定性现状审计（P0 草稿，P1 改造前基线）
- [docs/qa/test-plan.md](docs/qa/test-plan.md) — 测试计划骨架
- [docs/qa/test-cases.md](docs/qa/test-cases.md) — 当前自动化检查与计划用例
- [docs/qa/bug-report.md](docs/qa/bug-report.md) — 缺陷模板、P0 已关闭项与已知问题
- [docs/qa/quality-report.md](docs/qa/quality-report.md) — P0 实测质量报告（2026-12-21）

## 致谢

玩法结构上 inspired by The Binding of Isaac；标题、角色、Boss、道具、美术、音频与文本均为本项目原创内容，未使用其素材。
