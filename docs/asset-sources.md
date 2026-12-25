# 素材来源与授权清单

> 核查日期：2026-12-25（P0 初始清单；P2 6 帧序列帧；P3-S 6 个新池道具图标与契约商人；Boss 扩展 boss4/5/6 各 6 帧；P3-B 12 个道具图标使池道具 36 个；**P4 新增 12 个池道具图标使池道具 48 个；P5 为 8 个角色朝向各补 6 帧（待机/攻击蓄力/倒地），角色共 12 帧，精灵总数 306 张（基线+HD 各 306）+ 2× 渲染密度包 sprites_2x 306 张（EPX 2× + 角色边缘补光）**）。本清单逐项说明公开仓库内全部素材/字体的来源与授权依据；未列出的第三方素材即不存在于本仓库。

## 1. 像素精灵（角色、敌人、Boss、道具、房间与门）

| 项 | 内容 |
|---|---|
| 位置 | `game/assets/sprites/*.png`（基线 **306 张**）+ `game/assets/sprites_hd/*.png`（高清/精修 **306 张**）+ `game/assets/sprites_2x/*.png`（2× 渲染密度 **306 张**），索引分别见各目录 `sprites.json` |
| 来源 | **项目脚本程序化原创绘制**，逐像素生成，不是 AI 图片模型产出，未使用第三方图库或官方素材 |
| 生成/重绘脚本 | `qa/tools/icon_art.mjs`（绘制函数 + `ART_TARGETS` / `REDRAW_KEYS`；P3-L 新增 `drawTangtang`/`heroTangtang`/`heroTangtangF`）、**`qa/tools/extend_bosses.mjs`（Boss 扩展新增：程序化绘制 boss4 腐沼巨蟾 / boss5 霜羽雪鸮 / boss6 熔心炎兽 32×32 基线帧 0/1）**、`qa/tools/extend_actor_frames.mjs`（新角色 0..5 帧、旧角色帧 2..5 与敌人/Boss 帧 2..5，27 组）、`qa/tools/extend_item_icons.mjs`（P3-S 新增 blink/purify/nova/sprout/orbit/souljar 6 个 14×14 道具图标键与 16×20 契约商人 `dealKeeper`；P3-B 新增 mint/turret/lullaby/snowbloom/luckycat/magnet/soulshard/knockback/battery/guard/spike/coil 12 个 14×14 图标）、`qa/tools/redraw_icons.mjs`（重画 108 个图标键：含 48 个池道具图标、48 张角色帧、门等）、`qa/tools/refine_sprites.mjs`（对 306 个键生成 HD 精修与 `refine_report.json`）、`qa/tools/build_2x_assets.mjs`（P5 以 HD 为源，EPX/Scale2x 2× 提升 + 角色外沿补光，生成 `assets/sprites_2x` 306 键）、`scripts/cli/godot_import.mjs`（触发 Godot 资源导入生成 `.import`） |
| 角色/敌人 6 帧序列 | **27 个基础组（8 个角色朝向组 + 13 小怪 + 6 Boss）** × 6 帧 = 162 帧：帧 0..3 为四帧行走循环、帧 4 攻击/蓄力、帧 5 受击/倒地；角色帧由 `icon_art.mjs` 绘制（24×26 HD；基线 16×21 由最近邻下采样），敌人/Boss 帧 2..5 由基线 0/1 帧确定性整体位移 / 上半身倾斜 / 水平镜像得到（不引入新颜色）。播放映射在 `game/scenes/world_view.gd` `_enemy_frame` / `_player_frame`。 |
| P0 角色重绘 | 四角色 48 张 HD 角色图（`heroDuoduo*` / `heroLandou*` / `heroJuanjuan*` / `heroTangtang*`，每角色 2 朝向 × 6 帧）及对应基线图按新原创设计重绘：朵朵 = 粉脸圆鼻 + 头顶金色小花 + 青绿背带裤；蓝豆 = 蓝色椭豆 + 双叶嫩芽 + 橙围巾；卷卷 = 淡紫云朵羊 + 金色弯角 + 绿背带裤；糖糖 = 棕发小男孩 + 黄色雨衣 + 斜挎糖纸小包 |
| 复核证据 | `qa/tools/hero_art_qa.mjs`：96 张 HD 均 24×26、色数 ≤14、semi=0、四角透明，两两剪影差异均 >0.10（糖糖 0.176 / 0.200 / 0.279），8 个角色朝向组各自 **12 帧**互异；`qa/tools/art_qa.mjs`：**306 张**精灵尺寸/色数（>32 色 0 张）/半透明/HUD 缩放 QA + **角色 12 帧 / 敌人 6 帧（27 组）**覆盖与互异 PASS；`redraw_report.json` / `refine_report.json` |
| 许可状态 | 项目原创生成；整体授权方式待作者确认（仓库暂未附整体许可证）。旧 IP 外观素材已全部替换并从仓库清除 |

## 2. 中文像素字体

| 项 | 内容 |
|---|---|
| 文件 | `game/assets/font/fusion-pixel-12px-proportional-zh_hans.ttf`（7,316,996 字节） |
| 名称/版本 | Fusion Pixel 12px Proportional zh-Hans，release `2026.11.10`（字体内部版本 `2026.11.10`） |
| 作者/上游 | TakWolf — https://github.com/TakWolf/fusion-pixel-font |
| 下载地址 | https://github.com/TakWolf/fusion-pixel-font/releases/download/2026.11.10/fusion-pixel-font-12px-proportional-ttf-v2026.11.10.zip |
| SHA-256 | `7e93fedda2c55bb37badb2262aaf43b08e3cb5976a0e3de2d90986ce59fe902e` |
| 许可 | **SIL Open Font License 1.1**。原文：`game/assets/font/FusionPixel-OFL.txt`；第三方许可原文：`game/assets/font/FusionPixel-LICENSES/ark-pixel/OFL.txt`、`cubic-11/OFL.txt`、`galmuri/LICENSE.txt`；说明见 `game/assets/font/NOTICE.md` |
| 使用位置 | `game/systems/bitmap_font.gd` 的 `CN_FONT`，**P4 起用于全部文本渲染（中文与 ASCII 统一 12px 原生字号整数倍；bitmap5x7 仅作为字体缺失回退）** |
| 已移除 | 旧的 `SimHei.ttf`（中文黑体）已从仓库删除，不再被任何脚本引用 |

## 3. ASCII 5×7 位图字模

| 项 | 内容 |
|---|---|
| 文件 | `game/assets/font/bitmap5x7.json` |
| 来源 | 项目自带的 5×7 ASCII 点阵字模数据（`systems/bitmap_font.gd` 读取后生成小纹理）；P4 起仅作为 Fusion Pixel 加载失败时的回退，不再是主要渲染路径 |
| 许可状态 | 随项目代码一同处理，授权方式待作者确认 |

## 4. 音频（音效与 BGM）

| 项 | 内容 |
|---|---|
| 文件 | **仓库无任何 `.wav` / `.ogg` / `.mp3` / `.m4a` / `.flac` 音频文件** |
| 来源 | `game/autoload/audio_director.gd` 运行时合成：`AudioStreamWAV` 多层波形（sine / triangle / saw / square / noise），24 路 SFX + 12 路音乐 `AudioStreamPlayer` 池，采样率 22050Hz，统一走默认 `Master` 单总线（Web 单线程导出在额外总线/效果下输出为 0 的问题见质量报告 §5.6）；BGM 为 64 步分层循环，P4 起按 3 章 + Boss 使用不同和弦进行与鼓点（`MUSIC_THEMES`），全局/音乐/音效音量由 `SettingsStore` 设置并在播放时叠加增益 |
| 许可状态 | 项目原创合成，无第三方采样/音乐 |

## 5. 界面、图标与房间视觉

| 项 | 内容 |
|---|---|
| 房间/墙/门/光照/粒子 | `game/scenes/world_view.gd`、`game/scenes/fx/effects.gd` 运行时 `CanvasItem` 绘制，无色图文件 |
| HUD/标题/结算文字与面板 | `game/scenes/ui/hud.gd` + `game/systems/bitmap_font.gd` 运行时绘制 |
| 应用图标 | `game/icon.svg`（手写 SVG：粉脸、金色四瓣花、青绿背带裤；P0 按新角色重画） |
| 许可状态 | 项目原创生成，授权方式待作者确认 |

## 6. 构建与导出外壳

| 项 | 内容 |
|---|---|
| Godot 导出模板 | Godot 4.7.2.stable 官方导出模板 `web_nothreads_release.zip`（由本机 Godot 安装模板提供；Godot Engine 为 MIT 许可，导出模板同为官方发行物） |
| 字体/引擎 NOTICE | 字体许可见上；Godot 引擎许可见其官方发行包，本仓库未修改引擎源码 |
| 仓库入库规则 | `game/build/`、`node_modules/`、`qa/reports/`、`_setup/`、`交付物/`、`*.zip`、视频与日志均被 `.gitignore` 排除，不进入 git 历史 |

## 7. 明确未使用

- 未使用任何旧 IP 的角色名、Boss 名、标题、图标、截图、录屏或压缩包。
- 未使用文生图 / 图生图 / 文生视频模型生成素材。
- 未使用第三方图库、第三方字体（除上述 Fusion Pixel 外）、第三方音乐/音效。
- 未复制或修改任何第三方游戏源码；旧版原型代码未进入本仓库。

## 8. 复核方式

```powershell
npm run qa:hero-art        # 角色 HD 96 帧（尺寸/色数/二值 alpha/剪影/12 帧互异）
npm run qa:sprites         # 246 张精灵 + 27 组 × 6 帧 + 36 道具图标 + HUD 缩放 QA
npm run test:guards        # 含去 IP / 字体许可 / 资产索引 / 6 帧覆盖/播放接线 / P3-S/P3-A/P3-B/C/D 静态检查（135 项）
npm run assets:rebuild     # 新 Boss 基线 → 6 帧扩展 → 重画 → HD 精修 → Godot --import（可重复生成）
```

> 说明：`hero_art_qa.mjs` 与 `art_qa.mjs` 会在被忽略的 `qa/reports/` 下生成检查图与摘要，不随仓库提交。公开前如需再次确认权利状态，请结合 `docs/ai-usage.md` 与本清单人工复核。
