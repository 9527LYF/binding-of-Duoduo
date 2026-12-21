# 工程架构说明

> 适用版本：P0 工程底座（2026-12-21）。本文描述当前仓库实际结构与数据流；目标态（确定性核心、测试金字塔等）见规划文档与 `docs/determinism.md` 的 P1 清单，未实现的内容不写成现状。

## 1. 总览

- **引擎**：Godot 4.7.2 stable（`config/features=PackedStringArray("4.7", "GL Compatibility")`），2D、GL Compatibility 渲染器。
- **显示**：窗口/视口 960×540，`canvas_items` 拉伸、`keep` 宽高比；纹理默认最近邻过滤（像素风格）。Web 导出通过 `export_presets.cfg` 的 `Web` 预设注入 `image-rendering: pixelated`，线程模式关闭（`html/threads=false`，对应 `web_nothreads_release.zip`）。
- **场景入口**：`game/scenes/main.tscn`。节点树：

```text
Main (Node2D, scenes/main.gd)
├─ WorldView (Node2D, scenes/world_view.gd)      # 房间/实体/特效/光照绘制
└─ HUD (CanvasLayer, layer=10)
   └─ HUDView (Node2D, scenes/ui/hud.gd)         # 标题/选角/HUD/暂停/结算/小地图
```

- **物理配置**：`project.godot` 中 `physics/common/physics_ticks_per_second=60`，但当前玩法循环不使用 `_physics_process`，而是由 `scenes/main.gd` 的 `_process(delta)` 驱动（`step(clampf(delta, 1/240, 1/20))`）。

## 2. 全局单例（autoload）

| 名称 | 文件 | 职责 |
|---|---|---|
| `Config` | `game/autoload/config.gd` | 全局常量与平衡/视觉参数（`MAX_FLOOR=3`、`RAGE_MAX=100`、炸弹、门、光照、画质等） |
| `Rng` | `game/autoload/rng.gd` | 随机封装：`rand()` 在已设种子时走 mulberry32，否则用内置 `RandomNumberGenerator`；`math_random()` 直接委托 `RandomNumberGenerator.randf()`（确定性缺口见 `docs/determinism.md`） |
| `EventBus` | `game/autoload/event_bus.gd` | 全局信号总线（房间进入、清房、拾取等信号声明） |
| `GameState` | `game/autoload/game_state.gd` | 整局状态：六态状态机常量、楼层/计时/连击/怒气、玩家/世界/房间数据字典、道具与重开清理逻辑 |
| `Effects` | `game/scenes/fx/effects.gd` | 粒子、飘字、冲击波、震屏数据更新，由 WorldView 绘制 |
| `SpriteFactory` | `game/autoload/sprite_factory.gd` | 精灵取图：优先 `assets/sprites_hd`，缺失时回退 `assets/sprites`，失败再程序化兜底 |
| `AudioDirector` | `game/autoload/audio_director.gd` | 运行时合成 SFX/BGM（`AudioStreamWAV` + 播放器池），无外部音频文件 |

## 3. 数据与规则层

| 目录/文件 | 说明 |
|---|---|
| `game/data/characters.gd` | 三角色定义：`duoduo`（朵朵）、`landou`（蓝豆）、`juanjuan`（卷卷），属性、配色与怒气文案 |
| `game/data/items.gd` | 18 种道具定义（id/类型/名称/描述/品质/权重等）；当前发牌仍走 `GameState.roll_item()` 的逆序逻辑，权重池尚未改造 |
| `game/data/enemies.gd` | 16 个敌人定义（13 小怪 + `boss` 泥沼巨像 / `boss2` 霜铃守卫 / `boss3` 熔核暴君）及 Boss 名称、小怪池、血量公式 |
| `game/data/curses.gd` | 4 种楼层诅咒与抽取规则 |
| `game/data/synergies.gd` | 8 组道具协同（key/need/效果） |
| `game/data/room_affixes.gd` / `elite_traits.gd` | 6 种房间词缀、4 种精英词缀 |
| `game/systems/combat.gd` | 战斗规则：伤害、掉落、清房、Boss 出口、炸弹 |
| `game/systems/item_effects.gd` | 道具与主动道具效果、冷却 |
| `game/systems/dungeon_generator.gd` | 地牢与房间生成（纯数据字典输出；分支房快照顺序见缺陷记录） |
| `game/systems/depth.gd` | 深潜协议：连击/评分等进度状态 |
| `game/systems/bitmap_font.gd` | 文本渲染：ASCII 用 `assets/font/bitmap5x7.json` 的 5×7 点阵，非 ASCII 用 Fusion Pixel 12px TTF |

## 4. 场景与更新流

- **状态机**：`GameState` 定义六态 `TITLE / PLAY / PAUSE / FLOOR / DEATH / WIN`；`main.gd` 在 `step(dt)` 中先处理全局输入（静音、音乐、`Q` 返回/暂停、`X` 测试模式），再按状态分派；`hitstop > 0` 时冻结战斗并只推进计时器/特效。
- **输入**：`main.gd` 的 `_setup_input_map()` 在 `_ready()` 中注册 `ACTIONS`（键盘 `physical_keycode`）；玩法与 UI 更新直接调用 `Input.is_action_pressed / is_action_just_pressed`（共 30 处，见 `docs/determinism.md`）。
- **玩家/敌人/弹幕/拾取**：`scenes/entities/player.gd`、`enemy.gd`、`projectiles.gd`、`pickups.gd` 以静态函数操作 `GameState` 中的字典实体；`main.gd` 组织每步更新顺序。
- **绘制**：`world_view.gd` 负责世界坐标到屏幕坐标（×SCALE + HUD 高度）、房间地板/墙/门/实体/特效/光照与暗角；`hud.gd` 负责标题、选角、HUD、暂停、死亡与胜利界面。两者均通过 `queue_redraw()` 在状态更新后重绘，数据源是 `GameState`。
- **精灵资产**：`assets/sprites/` 与 `assets/sprites_hd/` 各 109 张 PNG，各有 `sprites.json` 记录尺寸；`sprites_hd/redraw_report.json` 记录 41 个重画键，`refine_report.json` 记录 109 键精修结果（94 个发生像素变化）。

## 5. 字体与文本

- 中文：`assets/font/fusion-pixel-12px-proportional-zh_hans.ttf`（Fusion Pixel，SIL OFL 1.1），由 `bitmap_font.gd` 的 `CN_FONT` 加载并按字号 `int(7.0 * scale)` `draw_string`。
- ASCII：`bitmap_font.gd` 将 `bitmap5x7.json` 的 0/1 行数据转成 5×7 `ImageTexture` 后逐字符 `draw_texture_rect`。
- 混排：逐字符判断，ASCII 走点阵，其余走 TTF；`draw_outline` 以四方向偏移描边。Game 首次导入时由 Godot 生成对应的 `*.import`/`*.uid` 元数据（相对 `res://` 路径，可入库）。

## 6. 构建与运行链路

```text
Godot 4.7.2 (GODOT_BIN)
   └─ scripts/build_web.mjs
        ├─ 校验 game/export_presets.cfg 中 Web 预设与输出路径 build/web/index.html
        ├─ 校验 Godot 版本 == 4.7.2、模板目录含 web_nothreads_release.zip
        ├─ 运行: godot --headless --path game --export-release Web game/build/web/index.html
        └─ 写出 game/build/web/build-info.json（版本/commit/UTC 时间/产物字节数与 SHA-256）
game/web/serve.mjs  →  http://localhost:8080/  （从 game/build/web/ 提供静态文件）
```

- 导出产物（约 43 MB，`index.wasm` 约 39.5 MB）与 `build-info.json` 都在 `.gitignore` 范围内，不入库。
- 根 `package.json` 锁定 Node `>=24 <25`，`devDependencies` 仅 `puppeteer-core 25.6.0`，lockfile 已提交。
- `build-info.json` 仅用于构建溯源与报告展示，不作为玩法状态或摘要的一部分。

## 7. QA 与工具层

```text
qa/tools/
├─ env.mjs                 统一路径（REPO_ROOT/GAME_DIR/REPORTS_DIR）、outDir、browserEnv（CHROME_PATH 必填校验）
├─ config-guards.mjs       静态配置守卫（数据集合/常量/接线/资产/去 IP/文档/字体许可）
├─ icon_art.mjs            像素绘制函数与重画/目标尺寸清单（PNG 编解码、drawDuoduo/drawLandou/drawJuanjuan）
├─ redraw_icons.mjs        重画关键图标、角色与门 → redraw_report.json
├─ refine_sprites.mjs      109 键精修覆盖包 → refine_report.json
├─ art_qa.mjs / hero_art_qa.mjs   像素/角色 QA（色彩、半透明、剪影差异）
├─ hero_seed.mjs / seed_preview.mjs  角色种子图 / 房间视觉种子预览
├─ fetch_web_template.mjs  下载并校验 Godot Web 导出模板
├─ web_smoke.mjs / web_test_x.mjs / web_char_select.mjs / web_visual_qa.mjs / web_perf.mjs
└─ record_demo.mjs         浏览器录屏（可选 ffmpeg）
```

- 所有工具通过 `env.mjs` 取路径，不写死个人路径与 Chrome 位置。
- 浏览器脚本统一通过 `CHROME_PATH` 指定浏览器（缺失时打印提示并 `exit 1`），`GAME_URL` 或位置参数指定 URL，`QA_OUT_DIR` 覆盖输出目录，默认写到 `qa/reports/<脚本名>/`。
- `qa/reports/` 与 `qa_out/` 均被忽略，报告和截图不进入仓库。

## 8. 已知技术债（P1–P3 处理）

1. 随机源双轨且玩法相关调用仍走原生 RNG（21 处 `math_random()` 调用中的 11 处），同种子不可复现。
2. 输入直接耦合 `Input` 单例（30 处），无输入抽象，无法脚本化回放。
3. 无固定 tick 累积器/状态摘要/回放格式/失败现场包；`-- --smoke` 只打印不断言。
4. `roll_item()` 逆序固定发牌且空池恒返回 `dmg`，权重与池定义无效（P3 改造，P0 保持原行为）。
5. 无单元测试（GdUnit4/GUT 尚未引入）、无属性测试、无 CI、无性能门禁基线。
6. 仓库暂无整体开源许可证；名称与商标未完成公开查重。
