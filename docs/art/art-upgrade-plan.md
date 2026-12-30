# 美术升级计划（共识锁定版）

> 状态：**已与需求方逐项确认并开工**。首个交付为引擎内垂直切片；切片观感确认后再批量推广到全部角色、敌人、Boss、三章场景与全部 UI 页面。
> 本文档是后续所有美术改动的验收口径；实现进度与实测结果实时回填在文末「执行记录」。

## 1. 目标画面

- **定位**：精品像素 Roguelike —— 暗色氛围地牢 + 暖光光池 + 伪 2.5D 厚度 + 高饱和角色/弹幕/道具 + 精修 UI。
- **参考气质**：经典俯视地牢肉鸽的房间完成度与可读性、暖光手绘地牢的光影氛围（只借鉴通用视觉原则，不复制任何素材、角色或 UI）。
- **资产自由度**：全部美术资产可推翻重画；只锁角色辨识度与设定——朵朵（粉猪 + 黄花 + 青绿背带裤）、**紫黄**（黑牛：炭黑身躯 + 紫色额发/尾穗 + 金色弯角与鼻环 + 黄领巾）、**公爵**（海星公爵：珊瑚粉五角星 + 紫貂皮披风 + 紫金三角帽白羽 + 金边单片眼镜 + 领结）、**阳阴**（戴黑框眼镜的奶龙：奶黄圆滚小龙 + 小角/小翅/小胖尾 + 粗黑框眼镜）；名称、世界观、玩法不变。内部 id 沿用 `duoduo/landou/juanjuan/tangtang` 以保持存档/每日/回放兼容。
- **素材来源**：可复现的脚本化像素美术 + Godot 程序化渲染/UI，一键可重建（`qa/tools/art_v2_gen.py` → `game/assets/art_v2/`）。

## 2. 资产规范

| 项 | 规范 |
|---|---|
| 原生像素密度 | **1 美术像素 = 1 逻辑像素**（1920×1080 输出时整数 2× 最近邻）；不再使用 EPX/Scale2x 放大旧图。逻辑画布仍为 960×540，一格地砖 48×48 逻辑像素。 |
| 角色 | 原生约 72–84px 高（实际 78×84），每个角色 24 帧：待机 4、行走 8、攻击 3、受击 1、倒地 4、施放 4；仅左右翻转，不做四向。 |
| 敌人 | 10–14 帧（实际 12 帧：待机 4、移动 4、蓄力/攻击 2、特殊 1、受击/消亡 1）；按体型原生约 56–80px。 |
| Boss | 6 个 Boss 各 12–20 帧 + 二阶段换色/部件变化（本轮推广阶段落地）。 |
| 动感补足 | 程序化挤压拉伸、落地阴影、残影、粒子、受击闪白、入场浮现等保留并配合新帧动画。 |
| 旧资产 | `assets/sprites`、`assets/sprites_hd`、`assets/sprites_2x` 保持只读基线不删不改；新资产以覆盖包 `assets/art_v2/` 合入 `SpriteFactory`，未覆盖的键自动回落旧包。 |

## 3. 场景与主题

- **呈现方式**：正交俯视 + 伪 2.5D 立体布景。玩法保持纯 2D 网格；美术上把房间画成有厚度的箱庭：后墙砖砌立面、墙顶/墙脚压边、转角石柱、门洞石拱与纵深、地板倒角、墙脚 AO、挂饰/蛛网/苔藓；高分辨率（逻辑 1:1）整房烘焙 + 分层前景 + 动态光池/暖光溢出/粒子/热浪。
- **三章三套独立主题**：
  - 泥沼（第 1 章）：潮湿深褐/苔绿石砖 + 泥水洼 + 萤火微尘 + 暖橙火把；
  - 霜铃（第 2 章）：冷蓝灰石头 + 积雪/冰晶/霜纹 + 冷月光 + 霜铃微光；
  - 熔核（第 3 章）：黑曜石 + 裂纹熔岩 + 金属构件 + 炽热橙红 + 余烬。
  - 同章两层用配色/装饰/地形密度区分；深层模式复用 1–6 层主题数据。
- **房型识别**：Boss、宝箱、商店、挑战、诅咒、牺牲、天使、恶魔、宝库、隐藏、精英等房型拥有专属地面纹章、陈设与照明色，进房一眼可辨。

## 4. UI 与画质

- **UI**：保留现有页面结构、键位与鼠标交互（`UiLayout` 命中矩形不变），只做视觉重做：
  - 材质化像素面板：深色石/木底 + 金属镶边 + 暖金描边 + 倒角高光 + 角饰；
  - 重绘并放大关键图标（红心/魂心、金币、炸弹、钥匙、主动槽等），重绘信息层级（字号/色块/图标化，不再纯文字堆叠）；
  - 标题页：像素艺术字 Logo（程序化生成的位图字 + 描边/渐变/高光/投影）+ 地牢壁炉氛围背景 + 装饰；
  - 正文保留 Fusion Pixel（OFL）；标题/角色名/关键数字用描边、渐变、阴影处理；如引入其他展示字体，仅限可随游戏分发的 OFL 字体且只用于标题。
- **三档画质全部使用新美术**，档位只控制效果层：
  - 高：全量动态光 / 后处理 / 粒子 / 环境特效；
  - 中：新美术 + 基础光效 + 减半粒子、关闭重后处理；
  - 低：新美术静态版（无全屏 shader、无关卡光池、少量粒子）。

## 5. 技术边界与验收

- 只改表现层：`game/assets/art_v2/`、`game/shaders/`、`game/scenes/world_view.gd` 绘制、`game/scenes/ui/hud.gd` 绘制、`game/autoload/sprite_factory.gd` 等；不改玩法规则、数值、快照/回放/digest 格式，不破坏确定性。
- 保留 1920×1080 桌面输出与 Web 导出；性能目标仍是 Web 流畅 60fps，不因美术把包体/显存拖垮。
- 每轮完成后跑通 `test:guards`、`test:runtime`、`qa:sprites` / `qa:hero-art`（必要时同步升级资产基线断言）、E2E 与 smoke，并更新 1920×1080 实机截图。

## 6. 实施顺序

### 阶段 A：垂直切片（先做，确认观感后再推广）

引擎内实机完成「主菜单 → 选角页 → 1-1 泥沼完整战斗房间」：

1. 新资产包与管线：`qa/tools/art_v2_gen.py`（Pillow + numpy，可一键重建）→ `game/assets/art_v2/manifest.json` + PNG；
2. 第 1 章环境：新地砖（8 变体）、砖墙/转角/压边、整房烘焙、地面贴花（水洼/苔藓/裂纹/碎石/骸骨/蘑菇/铁栅）、门洞石拱（开/锁）、道具（木箱/骨堆/蘑菇/树根）、墙灯火焰、蛛网/垂藤前景；
3. 4 名角色：各 24 帧（78×84 原生像素）+ 左右翻转变体；
4. 1-1 敌人池：泥沼小猪、泡泡鸭、飞羽鸟、荒原狼、慢壳蜗牛、跳跳蛙、疾行蛛，各 12 帧；
5. 对局内世界道具：红心/金币/炸弹/钥匙/掉落物/基座/宝箱/岩石/泥潭/草丛的新图；
6. HUD / 主菜单 / 选角页视觉重做：新 HUD 图标、材质面板、标题 Logo、地牢氛围背景；
7. 1920×1080 截图：`docs/art/screenshots_v2/`（标题、选角、1-1 战斗实机），全部现有测试通过。

### 阶段 B：批量推广（切片确认后）

1. 第 2/3 章主题（霜铃、熔核）与各房型专属陈设/照明；
2. 其余 6 个敌人与 6 个 Boss（含二阶段）+ 全部动画帧；
3. 48 件道具图标精修、图鉴立绘、全部 HUD/暂停/设置/档案/图鉴/结算页面材质统一；
4. 低/中/高三档效果层统一验收、Web 性能验收与全量文档/截图更新。

## 7. 执行记录

| 日期 | 事项 | 结果 |
|---|---|---|
| 2026-12-29 | 共识锁定并建立本计划 | 开始阶段 A 垂直切片 |
| 2026-12-29 | 阶段 A 垂直切片落地（art_v2 资产包 + 第 1 章环境/门洞/道具 + 4 角色 24 帧 + 1-1 敌人 7 种 12 帧 + HUD/标题/选角视觉重做） | 见下方「阶段 A 交付明细」 |
| 2026-12-29 | 需求更新：第 2/3/4 名角色换新形象与名字（紫黄=黑牛、公爵=海星公爵、阳阴=黑框眼镜奶龙）；`characters.gd`、`meta_store.gd`、`game_state.gd` 文案、`heroes_v2.py` 美术、守卫/运行时断言同步更新；重拍 1920×1080 截图 | 完成（见「角色换新」） |
| 2026-12-29 | 需求更新：角色冻结，第 1 章场景改走「精修像素 + 现代 2.5D 光影」（大块错缝石板 / 厚石砌墙+粗凿转角+少量破败 / 冷蓝灰石+暖橙火光）；手绘 HD 参考路线被否，半成品已撤除；先在引擎内出 a/b/c 三套变体实机对比图待选 | 对比截图见 `docs/art/scene-v3/`，待选定变体后生成全部 9 种尺寸并替换正式截图 |
| 2026-12-29 | 需求方选定场景 v3 **C 变体「青苔遗迹」** 并设为默认第 1 章场景：生成全部 9 种房间尺寸 + 8 门洞 + 4 覆盖物 + 标题背景（`game/assets/scene_v3/c/`）；a/b 资产归档不入库；重拍 `docs/art/screenshots_v2/`；合并远端 P6（0.8.3）基线后复测 | 完成（见「场景 v3 定稿（C · 青苔遗迹）」） |
| 2026-12-30 | 需求更新：不止第 1 章——三章场景全部换新，并做出参考图的「暗调聚焦光池」效果 | 完成（见「全章节场景 + 低照度动态光照」） |
| 2026-12-30 | 需求更新：低照度不必每关都有，改为随机 | 完成（见「低照度改为按房间随机（约 1/3 暗室）」） |

### 场景 v3 定稿（C · 青苔遗迹，2026-12-29）

- **选型**：需求方在三套引擎内实机对比图中选定 **C · 青苔遗迹**（青灰苔绿大块错缝石板 + 青绿厚石砌墙 + 更多裂缝/缺口/苔藓/垂藤 + 青绿环境冷光与暖橙火光对比）。a/b 变体仅保留对比截图（`docs/art/scene-v3/variant_a|b.png`），其生成资产移到 `qa/reports/archive_scene_v3_ab/`（本地、不入库）；`qa/tools/scene_v3_gen.py` 默认参数改为 `c all_sizes`（`all` 仍可重建三套对比）。
- **资产**：`game/assets/scene_v3/c/` —— 9 张整房底图 `shell_{15,17,19}x{9,11,13}.png`（1 美术像素 = 1 逻辑像素，如 17×11 = 816×528）、8 张 96×96 门洞 `door_{n,s,w,e}_{open,locked}.png`、4 张 48×48 覆盖物 `ov_{rock,rock2,grass,mud}.png`、1 张 960×540 标题背景 `title_bg.png`（全套 `.import` 入库）。
- **接入**：`game/scenes/world_view.gd` 新增 art_v2 原生路径（`_room_shell_v2` 整房烘焙 / 门洞 / 道具 / 火把 / 前景 / 覆盖物 / 12 帧敌人与 24 帧角色映射）与 v3 路径（`_draw_tiles_v3` / `_draw_wall_torches_v3` / `_draw_foreground_v3` / `_draw_one_door_v3`）；`_scene_variant()` 默认 `c`（`?scene=` 或 `DUODUO_SCENE_VARIANT` 可覆盖，缺失变体自动回落）；v3 下 `_update_post` 对比 +0.05、饱和 +0.04、bloom_lift 0.15、暗角 0.40。`game/scenes/ui/hud.gd` 主菜单/选角页标题背景优先加载 `scene_v3/c/title_bg.png`；`SpriteFactory` 合并 `assets/art_v2/manifest.json` 覆盖包（同键覆盖、未覆盖键回落旧包）。
- **合并 P6 基线**：本切片原先基于 `eb50826`（0.7.0）开发，提交前已 rebase 到 `origin/main` 的 `94eff00`（P6.3 / 0.8.3 / `ruleset-p6-4`）。冲突仅 4 个文件：`characters.gd` 保留 P6 数值（朵朵 1.7/0.40/152、公爵 4 心）并套用新名字/配色/怒气名；`config.gd` 保留 0.8.3 版本号并更新角色注释；`hud.gd` 保留 P6 移除连击后的 HUD + 左侧属性/交易概率面板 + 新小地图图例，同时保留 art_v2 的顶栏底图/九宫格面板/标题 Logo/选角重排；`README.md` 合并 P6 说明与美术章节。P6 新增的 37 个旧包道具图标未纳入 art_v2（自动回落旧包），art_v2 仍为 358 张。
- **验收实测（合并 P6 后，本机 2026-12-29）**：`npm run test:guards` **140/140 PASS**；`npm run qa:art-v2` **13/13 PASS**；`npm run test:runtime` **140/140 PASS**（unit 113 / scene 12 / prop 5 / boss 7 / perf 3，0 errors）；无头 `--smoke` **PASS**；`npm run build:web` 成功（9 个产物，48,362,110 字节，`bundleSha256=60d7aac8…`）；`node qa/tools/art_slice_shots.mjs qa/reports/art_slice_p6` 在 1920×1080 无头 Chrome 实机抓图，**0 控制台错误**。
- **正式截图**：`docs/art/screenshots_v2/` 全部重拍为 v3 C 场景 + P6 HUD：`01_title.png`、`02_select.png`、`03_gameplay_combat.png`（中场交战）、`04_gameplay_combat_b.png`（东侧锁门）、`05_gameplay_combat_c.png`（北墙火把区）、`06_heroes_lineup.png`（四角色代表帧）。

### 全章节场景 + 低照度动态光照（2026-12-30）

- **需求**：三章场景全部换新（原先仅第 1 章为 v3 青苔遗迹，第 2/3 章仍是旧像素墙地），并做出参考图的暗调聚焦观感：房间四周沉入暗部，角色/火光周围形成柔和光池，整体更暗、更有氛围与纵深。
- **第 2 章 `frost` 霜铃回廊**（`game/assets/scene_v3/frost/`，服务 2-1/2-2 与深层循环）：冰蓝灰大块错缝石板 + 蓝灰厚石墙 + 墙顶/墙脚/转角积雪 + 顶墙/侧墙垂挂冰锥 + 地面霜斑/霜晶蕨 + 冷蓝白烘焙光池；墙地深冷暗部，去掉暖色碎石。`ov_*` 为霜岩/冰霜草/冰面配色，4 张 `fg_*` 为雪檐冰锥，8 张门洞台阶/门槛冷蓝改色。
- **第 3 章 `magma` 熔核深渊**（`game/assets/scene_v3/magma/`，服务 3-1/3-2 与深层循环）：黑曜石炭黑石板 + 暗红厚石墙 + 地面熔岩裂隙（焦黑边/橙红熔体/亮黄脉络/分支，并计入烘焙辉光）+ 墙面熔岩脉 + 黑曜石反光条 + 墙脚余烬；`ov_*` 为黑曜石/火苔/熔岩池配色，4 张 `fg_*` 为垂挂黑曜石余烬链，门洞台阶炽红改色。
- **生成器**：`qa/tools/scene_v3_gen.py` 扩展为三主题调色板 + 主题专属装饰（`put_snow/put_icicle/put_frost_patch/put_frost_fern/put_lava_fissure/put_ember_cluster/paint_foreground`）；种子码 `vcode()` 保持 `a/b/c` 输出逐字节不变（已用哈希校验 `c/` 无差异）；新增 `all_themes` 一次生成三章全部资产。每主题 25 张 PNG（9 底图 + 8 门洞 + 4 覆盖物 + 4 前景；第 1 章另有标题背景），三章合计 75 张资产（`frost`/`magma` 新增 50 张 + `c` 25 张）。`qa/tools/scene_v3_qa.mjs`（`npm run qa:scene-v3`）静态校验三主题资产齐全与尺寸合规（15 项）。
- **全主题接入**：`world_view.gd` 新增 `_scene_theme_key(theme_n)`（1→`_scene_variant()` 默认 c；2→`frost`；3→`magma`），`_scene_shell/_scene_tex` 带主题参数；`_draw_tiles` 不再限定 `floor_n == 1`，三章与深层循环全部走 v3（缺失资产才回落旧路径）；`_draw_wall_torches_v3` 按主题给火焰着色与火星/雪粒；`_draw_foreground_v3` 优先使用主题 `fg_*`（第 1 章回落 art_v2 垂藤）。
- **低照度动态光照（`post_grade.gdshader` + `world_view.gd::_update_lowkey`，仅表现层）**：高画质（`ql >= 2`）且 v3 场景生效；最多 8 个光源（角色主光半径约 292px 呼吸、最多 3 颗泪弹拖光、两盏壁灯约 178px 闪烁、出口绿光、熔核最多 2 处熔岩中心），按像素平滑衰减叠加；未受光区乘 `lowkey_tint*(1-lowkey)` 沉入主题暗部，受光区恢复本色并叠色；再叠椭圆边缘压暗与既有暗角/颗粒。逐章参数：第 1 章 lowkey 0.43 / edge 0.45 / tint(0.72,0.86,1.0)；第 2 章 0.50 / 0.48 / (0.62,0.78,1.0)；第 3 章 0.46 / 0.50 / (1.0,0.72,0.56)。标题/选角/非 v3 回落/中低画质整段跳过。首版光源半径偏小导致第 3 章下半近乎全黑，已调大半径并放宽受光阈值，复查三章实机可达「暗而可读」。
- **QA 预览参数**：`main.gd::start_run_explicit` 在 `OS.has_feature("qa") and OS.has_feature("web")` 时读取 `?qaFloor=1..6` 直接开指定楼层起始房（仅 WebQA 预览构建，用于 `qa/tools/scene_theme_shots.mjs` 三章截图；正式构建无该特性）。
- **验收实测（2026-12-30，本机）**：`npm run test:guards` **140/140 PASS**；`npm run qa:art-v2` **13/13 PASS**；`npm run qa:scene-v3` **15/15 PASS**；`npm run test:runtime` **140/140 PASS**（unit 113 / scene 12 / prop 5 / boss 7 / perf 3，0 errors）；无头 `--smoke` **PASS**；`npm run build:web` 成功（9 个产物，51,124,391 字节，`bundleSha256=aea8a143…`）；`node qa/tools/scene_theme_shots.mjs`（WebQA 构建）三章实机截图 **0 控制台错误**；`node qa/tools/art_slice_shots.mjs`（生产构建）重拍战斗实机 **0 控制台错误**。
- **截图**：`docs/art/scene-v3/theme_moss.png` / `theme_frost.png` / `theme_magma.png`（三章起始房，低照度生效）；`docs/art/screenshots_v2/01..05` 全部重拍为带低照度光照的新版（`03` 右侧火把下射击、`04` 双发泪弹、`05` 走位点射），`06_heroes_lineup.png` 不变。

### 低照度改为按房间随机（约 1/3 暗室，2026-12-30）

- **反馈**：验收时低照度在每个关卡/房间都生效，暗得过于统一；需求方希望「不用每关都要，这种低照度随机」。
- **规则**：`world_view.gd::_lowkey_room_enabled()` 以 `(GameState.seed, floor, room.gx, room.gy)` 做确定性整数哈希，`h % 100 < LOWKEY_ROOM_PCT(34)` 的房间启用低照度（实测 50 个种子 × 6 层 × 36 格 = 36.1% 房间为暗室，每个种子 216 格里 63–91 间暗室），其余约 2/3 房间为正常亮度的新美术场景。判定结果按房间缓存（`_lowkey_cache_key`），同一局/每日/回放中同一房间结果固定、不会闪烁；纯表现层自定义哈希，不消耗玩法 `Rng`、不改规则/快照/digest。已有黑暗诅咒 / `Depth.room_dark()` 仍走原遮罩，不叠加低照度。
- **预览参数**：仅 WebQA 预览构建可用的 `?qaDark=1`（强制低照度）/ `?qaDark=0`（强制正常亮度），与既有 `?qaFloor=` 一样只在 `OS.has_feature("qa") and OS.has_feature("web")` 时读取，正式构建不启用。
- **验收实测（2026-12-30 追加）**：`npm run test:unit` 113/113 PASS；`npm run test:guards` 140/140 PASS；`npm run qa:scene-v3` **16/16 PASS**（新增「低照度为随机房间」检查）；`npm run build:web:qa` 成功（`bundleSha256=61ebe867…`）；`npm run build:web` 成功（9 个产物，51,128,295 字节，`bundleSha256=89ce1e83…`）；`node qa/tools/scene_theme_shots.mjs <outDir> bright`（`?qaDark=0`）与既有 dark 截图（`?qaDark=1`）均 0 控制台错误。
- **截图**：`docs/art/scene-v3/` 新增 `theme_moss_bright.png` / `theme_frost_bright.png` / `theme_magma_bright.png` 作为正常亮度对照；既有 `theme_moss.png` / `theme_frost.png` / `theme_magma.png` 为强制低照度暗室示例。`docs/art/screenshots_v2/03..05` 仍为暗室实机（抓图时尚未引入随机开关）。

### 角色换新（2026-12-29）

- **紫黄**（原第 2 角色槽位 `landou`）：黑牛。炭黑壮实身躯、紫色蓬松额发与尾穗、金色弯角、金色鼻环、黄色领巾、金瞳白眼底；怒气仍为「蛮牛冲撞」，专属被动「牛角护符」，配色 `#c79bff`。
- **公爵**（原第 3 角色槽位 `juanjuan`）：海星公爵。珊瑚粉五角星身体 + 深粉斑点、紫色貂皮披风（金边 + 白貂点）、紫金三角帽与白羽、金边单片眼镜与垂链、紫色领结与小虎牙；怒气改名「星辉壁垒」，初始主动仍为药瓶，配色 `#ff8fb0`。
- **阳阴**（原隐藏角色槽位 `tangtang`）：戴黑框眼镜的奶龙。奶黄色圆滚身体、浅色肚皮横纹、金棕小角、小翅膀、小胖尾、小虎牙、粗黑框圆角矩形眼镜（淡蓝镜片反光）；怒气改名「阴阳吐息」（`game_state.gd` 施放飘字同步），专属被动改名「镜框护符」（id 仍为 `bond_candy`），配色 `#ffe08a`；隐藏解锁条件不变（通关任意结局解锁）。
- 同步更新：`qa/tools/art_v2/actors.py` 的 `HERO_SPECS` 映射到 `heroes_v2.py`（键名 `heroLandou/heroJuanjuan/heroTangtang` 不变，24 帧规格不变）；`qa/tools/config-guards.mjs` 角色名检查；`game/qa_tests/qa_test_runner.gd` P3L-CHARACTER 断言与描述；`game/systems/meta_store.gd` 解锁提示；README 角色与美术章节；`docs/art/screenshots_v2/` 重拍截图与角色一览图。

### 阶段 A 交付明细（2026-12-29）

**新增资产管线（可一键重建）**

- `qa/tools/art_v2_gen.py`（入口）+ `qa/tools/art_v2/{core,env_art,actors,ui_art,preview}.py`：Pillow + numpy 程序化像素绘制，确定性种子；`python qa/tools/art_v2_gen.py all` 生成 `game/assets/art_v2/`（358 张 PNG + `manifest.json`，合计约 1.07 MB）与离线预览 `qa/reports/art_v2_preview/`。
- 资产结构：`env/` 54 张（8 地砖、11 贴花、6 砖墙、4 压边、4 角柱、8 门洞开/锁、4 道具、4 帧火把、4 垂藤、1 蛛网）；`heroes/` 192 张（4 角色 × 正/翻转 × 24 帧，78×84 原生像素）；`enemies/` 84 张（泥沼小猪/泡泡鸭/飞羽鸟/荒原狼/慢壳蜗牛/跳跳蛙/疾行蛛 × 12 帧）；`pickups/` 17 张（金币/炸弹/钥匙/红心/魂心槽/泪弹/敌弹/基座/岩石/泥潭/草丛/宝箱开合/出口）；`ui/` 11 张（HUD 小图标、5 张九宫格面板、960×64 HUD 顶栏、540×132 标题 Logo、960×540 标题背景）。
- 接入方式：`SpriteFactory` 自动合并 `assets/art_v2/manifest.json` 覆盖包（同键覆盖、未覆盖键回落旧包，旧三套资产包只读保留）；`world_view.gd` 第 1 章走 `art_v2` 原生高精度烘焙与绘制路径；`hud.gd` 在存在 `art_v2` UI 贴图时启用九宫格面板/新图标/标题 Logo/选角重排。

**玩法表现接线**

- 角色 24 帧：待机 0–3（含眨眼）、行走 4–11、射击后坐 12–14、受击 15、倒地 16–19、施放大招 20–23（由 `rage` 从满到清空的瞬间触发，仅表现计时）。
- 敌人 12 帧：待机 0–3、移动 4–7、蓄力/攻击 8–9、特殊 10、受击/消亡 11；攻击态仍复用原逻辑状态机，不新增状态字段。
- 场景：`_room_shell_v2` 以 48px 逻辑格烘焙整房（地砖 + 贴花 + 砖墙 + 压边 + 角柱 + 内沿 AO，按房间缓存）；`_draw_one_door_v2` 绘制 4 向石拱门（开/锁/解锁/拒绝反馈）；新火把 4 帧 + 新道具/垂藤/蛛网；HUD/标题/选角/九宫格面板统一重做。
- 未改玩法规则、数值、快照/回放/digest 与确定性；未改 `UiLayout` 命中矩形与键位。

**验收实测（本机，2026-12-29）**

- `npm run qa:art-v2`：**13/13 PASS**（358 张 PNG 存在/尺寸与 manifest 一致/帧数与命名规范/源管线齐备）。
- `npm run test:runtime`：**128/128 PASS**（unit 101 / scene 12 / prop 5 / boss 7 / perf 3，0 errors）。
- 无头 `--smoke`：**PASS**。
- `npm run qa:hero-art` / `npm run qa:sprites`：旧三套资产包基线仍 **PASS**（未改动旧包；新包由 `qa:art-v2` 覆盖）。
- `npm run test:guards`：与改动前基线一致，仅余 2 项既有文档致敬词检查失败（`docs/qa/quality-report.md`、`IMPROVEMENT-PLAN.md`，非本次引入）。
- `npm run build:web`：构建成功；`qa/tools/art_slice_shots.mjs` 在 1920×1080 无头 Chrome 实机抓图，0 控制台错误。
- `node scripts/cli/e2e_playwright.mjs --repeat=1`（WebQA 构建）：**9/10 PASS** —— 关键路径 4/4（换角开局、暂停恢复、过门、测试模式）、`p3d_seed_code` / `p3d_contracts_challenges` / `p3d_meta_persistence` / `p3d_hud_readability` / `p4_mouse_ui` 均通过；`p3d_daily_history` 在「刷新后每日历史」断言失败（本机既有时序 flaky：干净 HEAD 基线 `eb50826` 的同一用例在更早的「走房」步骤即失败，与本次表现层改动无关）。
- 实机截图（`docs/art/screenshots_v2/`）：`01_title.png`（标题）、`02_select.png`（选角：朵朵 / 公爵 / 紫黄）、`03_gameplay_combat.png` / `04_gameplay_combat_b.png` / `05_gameplay_combat_c.png`（1-1 战斗房：敌人、弹幕、锁门、清场横幅、HUD）、`06_heroes_lineup.png`（四角色代表帧一览，含隐藏角色阳阴）。

**已知边界与阶段 B 待办**

- 切片只覆盖第 1 章「泥沼地窖」：第 2/3 章场景、其余 6 种敌人（环舞蝠/幻影幽魂/石像守卫/余烬火灵/小恶魔/熔岩兽）与 6 个 Boss 仍走旧资产（回落旧包），需在阶段 B 按同一管线扩展。
- 48 件道具图标、图鉴/档案/暂停/设置页的深度精修、各房型专属陈设与三档画质的效果层分级验收属于阶段 B。
- 截图脚本 `qa/tools/art_slice_shots.mjs` 依赖 `CHROME_PATH` 与已导出的 `game/build/web`；生成管线依赖带 Pillow + numpy 的 Python 3（本机为 `AppData\Local\Programs\Python\Python313\python.exe`）。
