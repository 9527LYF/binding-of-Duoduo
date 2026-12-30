# 朵朵的结合（binding-of-Duoduo）

原创像素 Roguelike 地牢射击游戏，Godot 4.7.2 工程，可导出为桌面 Web 版；渲染分辨率 1920×1080（逻辑画布 960×540，2× 渲染密度 + 2× 资产/缓存），仓库同时包含确定性固定 tick / 命名流 RNG / 回放与失败现场包、无头仿真 CLI 与 Bot、静态配置守卫、像素资产 QA、浏览器 E2E 与性能/音频测试。

> **当前版本：`0.8.3 / ruleset-p6-4 / content-p6-4 / snapshot-v6 / digest-v6 / replay-v6`（P6 玩法与整体体验改进：85 件池 + 每局 36 件本局池、真隐藏房与裂纹地图线索、5 件炸弹玩法道具、交易/魂心/难度曲线/角色/经济重配、HUD 左侧属性与交易概率、暂停机制手册；快照/摘要/回放格式仍为 v6）**
>
> P6 在 P4/P5 基础上：池道具扩到 **85 件**（17 主动 + 68 被动）并为每局按种子抽 **36 件本局池**；新增 6 组协同（**36**）、1 套套装（**6** 套「爆破专家」）；加入暴击/减速/灼烧/散布/金币增伤/低血增伤/炸弹强化等新机制与 8 个新主动；交易概率改为与无伤清房/受击/跳过/恶魔交易挂钩（恶魔不再永久清零天使），新增精英/清房/天使魂心来源与恶魔池独立品质权重；常规敌人逐层成长、第 3 章伤害 +半格、深层加强；角色/怒气重配；聚宝盆改为每层首次 6 金币并新增商店 5 金币刷新；HUD 左侧常驻属性与天使/恶魔概率面板、暂停新增机制手册与属性面板、图鉴相关协同/购买协同预览；修复交易房 toast 固定恶魔文案、测试模式写档案、半格文案等缺陷。**P6.3（0.8.3）** 将隐藏房改为真隐藏房（开局无门，清完相邻锚点后地图仅显示裂纹线索，需炸弹破墙）并新增 5 件炸弹玩法道具（抛投手套/矿工帽/热熔粉/震荡引信/集束雷管），资产键 343。P6.3 已重跑两套 Web 构建（`5c9dcb6`：生产 45,732,494 B / `a9cf09f0…`；QA 45,732,498 B / `af3999a1…`）、Bridge **13/13**、E2E **18/18**；**未重拍 P6 截图、未跑附加浏览器脚本、未执行真人试玩**。

![主菜单](docs/art/screenshots/01_title.png)

## 游戏是什么

俯视角像素地牢射击：`WASD` 移动，方向键或鼠标左键/手柄右摇杆瞄准射击，清光当前房间的敌人后房门解锁，逐层深入；3 章 6 层（深层模式可继续循环到 12 层）、规则化房间图与章节地形、6 个各不相同的 Boss、85 件池道具（17 主动 + 68 被动，每局抽 36 件本局池）、36 组协同、6 个三件套、楼层诅咒、房间词缀与精英词缀、交易/爆破/诅咒/牺牲/宝库房组成每局变化。

- 3 名基础原创角色：**朵朵**（粉猪，均衡，怒气「泥团震击」）、**紫黄**（黑牛，重击/高容器，怒气「蛮牛冲撞」）、**公爵**（海星公爵，高射速/低基础伤害，怒气「星辉壁垒」）；隐藏角色 **阳阴**（戴黑框眼镜的奶龙，通关任意结局解锁，怒气「阴阳吐息」）。内部角色 id 沿用 `duoduo/landou/juanjuan/tangtang` 以保持存档、每日与回放兼容。
- 3 章 6 层（`1-1`～`3-2`）、6 个独立 Boss：**泥沼巨像**（`boss`，1-1）、**腐沼巨蟾**（`boss4`，1-2）、**霜铃守卫**（`boss2`，2-1）、**霜羽雪鸮**（`boss5`，2-2）、**熔核暴君**（`boss3`，3-1）、**熔心炎兽**（`boss6`，3-2）；P4 为 6 个 Boss 各加入二阶段专属招式层/视觉变化（1-1 Boss 也补齐二阶段）。
- 19 个敌人定义（13 小怪 + 6 Boss）：第 2/3 章不再是换皮——`bat/orbiter`（环绕射击）、`wraith/phaser`（瞬移）、`golem/slammer`（预警砸地）、`cinder/bomber`（死亡弹幕）、`imp/shielded`（周期护盾）、`magma/charger`（冲锋预警）。
- 85 件池道具（17 主动）、5 个权重池（+deal_devil/deal_angel 子池）、36 组协同、6 个三件套（黏黏家族/霜星/贪吃鬼/雷暴/魂织/爆破专家，18 个唯一套件）、4 种楼层诅咒、7 种房间词缀、4 种精英词缀；角色专属初始被动/主动不进池；每局从 85 件中按种子抽 36 件本局池。
- 半心整数生命（红心容器/魂心，1 整心 = 2 半格）：P4 强化魂心差异——魂心先扣、红心掉落/药水不回魂心；魂心优先扣除、红心掉落/药水不回魂心；玻璃心额外 +半格只在红心受损时生效；诅咒/牺牲支付后至少保留 1 半格；魂织套装扩展魂心上限并提供按魂心数量增伤。
- 3 章地形与房间模板：第 1 章泥沼减速，第 2 章冰面滑行加速，第 3 章熔岩踩踏伤害；普通/精英/诅咒/牺牲/宝库/隐藏/Boss 房均带布局模板，门与中央安全区不被阻断。
- 商店 3 格（2 道具 + 1 消耗品）与幸运折扣；安全宝藏房、2 波挑战房、Boss 清场后按概率开启天使/恶魔交易房、炸弹破岩与隐藏门爆破、诅咒房半心支付+风险奖励、牺牲房 4 档支付/奖励。
- 深层模式：通关任意结局解锁，标题 `7` 切换；第 6 层后循环 1-6 层主题/Boss 数据并放大敌人与 Boss 血量/速度/伤害，第 12 层 Boss 胜利结算；局外成长含 3 件锁定道具、阳阴、深层模式与图鉴/解锁条件展示。

### P6 玩法改进要点（0.8.3）

- **道具池 85 件 + 本局 36 件池**：`GameState.run_pool` 按种子（纯整数哈希）抽取 36 件，所有池抽取只在本局池内不放回；每日模式同种子同池。
- **交易房**：天使/恶魔概率实时显示于 HUD 左侧并计入无伤清房（+4%/房，上限 +32%）、受击（−6%/次，上限 −24%）、跳过交易（+15%/次）、已买恶魔（−18%/次，不再永久清零）；交易类型在 Boss 清场时掷出；天使免费二选一并附带 1 颗魂心；恶魔池独立权重（common 1.5 / rare 5.0 / epic 3.2）。
- **魂心来源**：Boss 1 颗、精英 35%、非 Boss 清房 8%、天使交易 1 颗、`soulbloom` 每 2 房半格、`soulcage`/`soulprism` 拾取时各注入 1 颗。
- **难度与角色**：普怪 HP × `(1 + 0.15 × (floor-1))`、第 3 章伤害 +半格、深层额外 HP/速度/伤害成长；朵朵 1.7/0.40/152、公爵 4 心、紫黄 dino 5s/×2.0/额外 1 弹；怒气伤害随 `damage` 成长。
- **HUD/信息**：画面左侧常驻角色属性 + 天使/恶魔概率；暂停页新增属性面板与机制手册（操作/核心规则/房间/成长）；标题挑战/契约说明、选角初始物展示；商店/基座 tooltip 预览将激活协同与套装进度；图鉴显示相关协同。
- **经济**：聚宝盆改为每层首次 +6 金币（`mint_charge` 再 +2）；靠近商店老板按 E 花 5 金币刷新未购买商品。
- **新机制道具**：暴击、命中减速、灼烧 DoT、聚焦/折扇散布、金币动态增伤、低血增伤、炸弹强化、掉落加成、镀金掉币、冻结延长等；8 个新主动（泥扇/疾风糖/泥沼陷阱/圣水/铁皮/招财铃/炸弹果/魂契）。
- **缺陷修复**：交易房 toast 按实际类型显示；测试模式（X）不再写入档案/历史/解锁/结局；契约/词缀伤害单位统一“+半格”。
- **P6.1 试玩反馈修复（0.8.2）**：取消连击/评级/连击奖励（HUD 连击改为房间计数，临时 buff 与里程碑同步移除）；全部本局池道具获得后，32 件数值型被动可重复抽到并叠加（`itemStacks`，特殊/主动/唯一效果不叠加；仍无候选才出余烬）；门洞增加 36px 通行走廊（不再需要 1px 对齐，解决反复卡门）；满血红心/魂心靠近只提示一次；小地图普通战斗房改为怪物头像（与隐藏房 `?` 区分），暂停图例补齐天使/恶魔/战斗/已清；牺牲房靠近中央祭坛显示献祭档位/生命不足/枯竭提示。
- **显示热修（`e475630`）**：HUD 左侧与暂停页的“伤害/单发伤害”改为实时单发泪弹伤害（含魂棱镜、守财奴、血怒、狂暴、暴食/套装等动态加成，未计暴击），不再只显示基础 `p.damage`（此前会让玩家误以为伤害卡在 2.00）；魂棱镜描述改为“最多计 6 颗整心”。
- **P6.2 数值真实性审计（`e475630`，0.8.2）**：修复「贪心偶像」描述的金币掉落 +8% 实际未接线（现与血金协同合计 +16%）；HUD/暂停的射速、多重与 DPS 改按当前动态状态计算（狂暴/超速/暴食/疾风糖/超新星/恐龙），与实际发射一致；商店在重进/购得幸运道具后按当前折扣重算未购商品价格；校准超频（射速 +25%）、贪吃鬼（射速 +25%）、壁垒（2.2 秒）、爆破专家/火药桶（仅炸弹范围）、冰上芭蕾（+14% 冰冻）、锐牙/利爪/暴击本能（暴击倍率 +0.5/+0.25）、魂织（最多计 6 整心）等文案与实现一致；新增 `P6-AUDIT-01/02/03` 覆盖道具生效、交易概率面板=掷出阈值、商店价格刷新。
- **P6.3 真隐藏房与炸弹拓展（0.8.3）**：隐藏房开局不连门且保持 `hiddenFromMap`；清完相邻锚点后小地图只显示裂纹线索（`crack`），必须用炸弹命中锚点裂纹门格才开门并转为普通 `?` 轮廓。新增 5 件炸弹道具：**抛投手套**（沿瞄准方向投掷，最远 84px，撞墙/岩石停下并显示落点环）、**矿工帽**（炸岩石额外掉资源）、**热熔粉**（固化泥沼/冰面/熔岩并留 2.5 秒灼烧区）、**震荡引信**（眩晕/打断蓄力冲锋/清空护盾）、**集束雷管**（6 发破片泪弹 + 连锁引爆邻近炸弹）；炸弹还能直接炸开宝箱取得道具。

### 视觉与画质设置（P5）

- **2× 渲染密度**：逻辑画布保持 960×540，桌面窗口默认 1920×1080；角色/敌人/Boss 使用 `assets/sprites_2x`（343 键 EPX 2× + 角色边缘补光），地板/墙体/门洞缓存按 2× 分辨率烘焙，2× 地砖与程序化裂纹/苔藓/水洼/砂砾独立烘焙。
- **章节调色与光影**：`game/shaders/post_grade.gdshader` 全屏后期（三章 shadow/mid/high 染色、对比/饱和、暗角、轻颗粒、熔核热浪、濒死红晕）；动态光池（熔岩脉动/泪弹拖光/角色主色晕/爆炸）；章节环境粒子（泥沼浮尘/霜铃飘雪/熔核余烬）；冰/熔岩/泥沼危险地形动态。
- **角色/敌人/Boss**：8 个角色朝向各 **12 帧**（行走 4 + 攻击 2 + 受击 1 + 待机 2 + 特殊/倒地 3）；角色签名浮游微粒、狂暴/闪现残影、多层护盾气泡；精英金冠；Boss 二阶段暖红染色/光环。
- **场景与房型**：`RoomLayouts` 布局模板 + 房型地面纹章（Boss/挑战/诅咒/牺牲/天使/恶魔/宝库/商店/隐藏/精英）、章节道具（木箱/骨堆/蘑菇/树根、冰晶/霜罐/雪堆、黑曜石/火盆/焦骨/熔岩块）、墙面挂饰（藤蔓/冰棱/锁链/房型挂旗）、前景遮挡层（顶部垂挂藤蔓/冰棱/锁链）。
- **画质档位**：设置页 `画质` 高/中/低（`SettingsStore.quality`，持久化到 `user://settings.json`，不进快照/回放）：高=全开（调色+热浪+粒子/光源/粒子上限 460）；中=调色+基础光效+半量粒子（上限 300）；低=纯像素基础（无全屏 shader，粒子上限 150）。

### 美术升级 v2 · 垂直切片（进行中）

> 完整共识、资产规范与阶段 B 待办见 [docs/art/art-upgrade-plan.md](docs/art/art-upgrade-plan.md)；实机截图见 [docs/art/screenshots_v2/](docs/art/screenshots_v2/README.md)；三章场景与低照度光影说明见 [docs/art/scene-v3/](docs/art/scene-v3/README.md)。

- **方向**：精品像素 Roguelike —— 暗色氛围地牢 + 暖光光池 + 伪 2.5D 厚度 + 高饱和角色/弹幕/道具 + 精修 UI；角色保留辨识度与设定，资产全部可重画；只动表现层，不改玩法规则/数值/确定性。
- **新资产包 `game/assets/art_v2/`**：358 张原生高精度像素图（**1 美术像素 = 1 逻辑像素**，1920×1080 下整数 2× 最近邻），由 `qa/tools/art_v2_gen.py`（Pillow + numpy，确定性）一键重建；`SpriteFactory` 自动合并覆盖包，旧三套资产包只读保留并作为未覆盖键的回退。
- **三章场景全部换新（v3 精修像素 + 2.5D 光影）**：在 art_v2 切片基础上重做墙地并加现代 2.5D 光影——大块错缝石板（48–96px，去逐块亮边与棋盘格）+ 厚石砌墙（三层压石/墙面/墙脚线 + 粗凿倒角转角石墩 + 破败细节）+ 烘焙壁灯光池与内沿 AO。第 1 章 **青苔遗迹**（`scene_v3/c/`：青灰苔绿石 + 苔藓垂藤/水洼/骸骨 + 暖橙壁灯，`?scene=a|b|c` 可切换，a/b 仅存对比截图与本地归档）；第 2 章 **霜铃回廊**（`scene_v3/frost/`：冰蓝灰石 + 积雪/垂挂冰锥/霜晶蕨/霜斑 + 冷蓝白霜火）；第 3 章 **熔核深渊**（`scene_v3/magma/`：黑曜石 + 地面熔岩裂隙/墙面熔岩脉/黑曜石反光/余烬 + 炽红火光）。每章 9 种房间尺寸底图、8 张门洞、4 张覆盖物（第 2/3 章另有 4 张前景），深层模式循环复用。
- **低照度动态光照（随机暗室，暗调聚焦）**：高画质下 `post_grade.gdshader` 启用 `lowkey` 光照段——角色主光（约 292px 呼吸光池）、泪弹拖光、两盏壁灯光池（约 178px 闪烁）、出口与熔岩中心光共最多 8 个动态光源；未受光区域沉入主题暗部，四周边缘额外压暗，受光区恢复本色并叠色。**不再每关都有**：按 `(种子, 楼层, 房间 gx, gy)` 确定性哈希，约 1/3（`LOWKEY_ROOM_PCT=34`）房间随机为低照度暗室，其余约 2/3 保持正常亮度；同种子/每日/回放固定不闪烁，不消耗玩法随机（标题/选角/中低画质与非 v3 回落不受影响；已有黑暗诅咒/暗房仍走原遮罩）。
- **切片范围（第 1 章泥沼地窖）**：
  - 环境：48px 逻辑地砖 8 变体、砖墙 6 变体、墙脚压边、转角石柱、地面贴花（水洼/苔藓/裂纹/碎石/骸骨/蘑菇/铁栅）、4 向石拱门洞（开/锁/解锁反馈）、木箱/骨堆/蘑菇/树根道具、4 帧壁灯火把、垂藤前景与蛛网；`world_view.gd` 的 `_room_shell_v2` 整房烘焙（含内沿 AO，按房间缓存）。
  - 角色：朵朵（粉猪）/ 紫黄（黑牛）/ 公爵（海星公爵）/ 阳阴（黑框眼镜奶龙）× 正/翻转 × **24 帧**（待机 4 含眨眼 / 行走 8 / 射击后坐 3 / 受击 1 / 倒地 4 / 施放 4），78×84 原生像素。
  - 敌人（1-1 池 7 种 × 12 帧）：泥沼小猪、泡泡鸭、飞羽鸟、荒原狼、慢壳蜗牛、跳跳蛙、疾行蛛。
  - 拾取物与 UI：金币/炸弹/钥匙/红心/泪弹/敌弹/基座/岩石/泥潭/草丛/宝箱/出口新图；HUD 顶栏底图 + 新图标 + 九宫格石质面板；主菜单像素艺术字 Logo + 预烘焙地牢大厅背景 + 动态火把/火星；选角页新角色展示与属性面板；暂停/设置/档案等页面通过 `_panel_frame`/`_ui_panel_btn` 同步换肤。
- **命令**：`npm run assets:art-v2`（重建 art_v2，需带 Pillow + numpy 的 Python 3）｜`python qa/tools/scene_v3_gen.py all_themes`（重建三章 v3 场景资产）｜`npm run qa:art-v2` / `npm run qa:scene-v3`（资产 QA）｜`npm run qa:art-v2-shots`（1920×1080 实机连拍，需 `CHROME_PATH` 与 `npm run build:web`）；三章主题截图用 `npm run build:web:qa` 后 `node qa/tools/scene_theme_shots.mjs [outDir] [dark|bright]`（`?qaFloor=1|3|5` 与 `?qaDark=1|0` 仅 WebQA 预览构建可用）。
- **本机实测（2026-12-30，0.8.3 基线）**：`test:guards` 140/140 PASS；`qa:art-v2` 13/13 PASS；`qa:scene-v3` 16/16 PASS；`test:runtime` 140/140 PASS（unit 113 / scene 12 / prop 5 / boss 7 / perf 3）；`--smoke` PASS；`build:web` 成功（9 个产物，51,128,295 字节，`bundleSha256=89ce1e83…`）；三章主题暗/亮对照截图与战斗实机截图均 0 控制台错误。
- **阶段 B 待办**：第 2/3 章房型专属陈设（Boss/商店/献祭等主题装饰）、其余 6 种敌人与 6 个 Boss（含二阶段，当前仍用旧包图，场景已是新主题）、85 件道具图标精修（P6 新增 37 件暂用旧包图标）、图鉴/暂停/设置等页面深度重做、三档画质效果层分级验收与全量文档/截图收尾。

### 探索式小地图（P5-M6）

- **更大的默认面板**：逻辑尺寸 **188×142**（1920×1080 下为 376×284 物理像素，固定在右上角 HUD 下方），房间格 8–34 逻辑像素自适应；标题栏显示 `楼层码 地图` 与 `已探 N`。
- **参考经典地牢射击的探索揭示**：开局只显示起点房及门连通的相邻房间**轮廓**；完成（清房/进入安全事件房）后解锁与它相邻的下一圈轮廓；战斗中未清的锁门房**不会**提前揭示下一间；隐藏房在 `hiddenFromMap` 被揭示前不显示。
- **房型图标（13 类 + 状态）**：起点旗、Boss 骷髅、**宝藏房宝箱**、道具基座、商店金币、隐藏房问号、挑战房交叉剑、诅咒房眼、牺牲房火焰、天使/恶魔交易星/角、宝库钥匙、精英王冠；普通战斗未清为问号/进行中圆点、已清为对勾、已清房加绿点；未探明轮廓用房型色四角框 + 淡图标，已访问格为暗色房型底 + 高亮图标，当前房金色脉动框。
- **细节**：可见房间之间绘制铜色门连廊与门点；暂停-信息页小地图图例同步改为图标格（13 项）。
- **纯表现层**：`game/systems/minimap_view.gd` 只读取 `GameState.world.rooms` 计算可见集合/布局/连廊，不写入任何规则状态；快照/摘要/回放格式与版本不变。

### 操作（默认键鼠 / 手柄）

- 键盘：`WASD` 移动 ｜ 方向键 瞄准/射击 ｜ 鼠标移动瞄准 + 左键射击（LIVE）｜ `R` 怒气 ｜ `空格` 主动道具 ｜ `B` 放炸弹 ｜ `E` 交互/开箱/购买 ｜ `P` / `Esc` 暂停 ｜ `Tab` 暂停/构筑页切换 ｜ `Q` 暂停/结算页返回主菜单 ｜ `C` 复制种子（档案内清空历史需二次确认）｜ `X` 测试模式（可在设置里关闭）｜ `M` 静音 ｜ `T` 音乐开关 ｜ `6`/`O` 设置（主菜单/暂停）｜ `7` 深层模式（通关后，主菜单）。
- 主菜单（**全部选项支持鼠标悬停高亮 + 左键点击**）：`1` 契约 ｜ `2` 挑战 ｜ `3` 每日 ｜ `4` 档案/图鉴 ｜ `5` 种子码 ｜ `6` 设置 ｜ `7` 深层；`回车`/`空格` 进入角色选择。角色选择：`A/D` 或方向键切换角色，或**点击左右箭头换角色、点击中间角色开始**；`回车`/`空格` 开始、`Esc`/`Q` 返回主菜单；每日/挑战模式固定角色并锁定选择。
- 档案/图鉴（**鼠标操作**）：点击页签切换“历史 / 解锁 / 道具图鉴 / 敌人与结局”；道具图鉴每页 24 件（共 85 件，4 页），点击条目查看右侧详情（名称/类型/品质/所属池/套装/描述/未解锁条件/发现状态），点击“上一页/下一页”、使用滚轮或 A/D 切页；敌人图鉴 19 个条目含立绘、生命/移速/伤害/特性/行为说明与 Boss 楼层；结局三格显示条件与达成状态；右上角“关闭”或点击面板外关闭；历史页可点击“清空历史”二次确认。
- 设置页支持鼠标点击音量条（按位置设定 0–100%）与开关行，也保留键盘 ↑↓/←→/Enter。
- 手柄（P4 运行时映射）：左摇杆/十字键移动，右摇杆瞄准，A 确认，X 主动，B 炸弹，Y 交互，RB 怒气，Start 暂停，Back 返回。
- 设置页（`user://settings.json`）：主音量/音乐/音效、画质（高/中/低）、屏幕震动、全屏（仅桌面，Web 用浏览器全屏键）、测试模式开关、首次运行新手提示。
- 平台范围：**桌面 Web/桌面窗口**；移动端暂不支持（无虚拟摇杆/触屏按键），手机竖屏仅作视口截图检查。

## 当前状态（如实说明）

| 项 | 状态 |
|---|---|
| P4 缺陷修复（每日固定 36→48 件全池、魂心死亡/连击/玻璃心、半心支付底线、拾魂罐 `on_kill` 移除、挑战初始道具标记、占位文案、Q 文案、选角锁定、限时倒计时、解锁条件展示） | 已完成并本机实测；对应 `P4-HP-*`、`P4-HOOK-01`、`P4-CHALLENGE-01`、`P4-DAILY-01` 等断言 |
| P4 可玩性外壳（HUD 重排、暂停构筑/物品栏、设置页与持久化、新手提示、菜单/选角音效、鼠标瞄准 + 手柄映射、章节/Boss 音乐变奏） | 已完成；`P4-SETTINGS-01`、`P4-INPUT-01`、截图归档 `docs/art/screenshots/` |
| P4 内容（房间模板 + 冰/熔岩地形、6 种新敌人行为、Boss 二阶段、12 新道具/6 新协同/魂织套装、图鉴分页、深层模式） | 已完成；`P4-ITEMS-01/02`、`P4-SYNERGY-01`、`P4-TERRAIN-01`、`P4-ENEMY-01`、`P4-DEEP-01` |
| P4 工具链（固定守卫 144 项、运行时 125 项、属性 500 种子×6 层、Bot 弹幕/预警规避、29 局 sweep、12 局 balance、真人试玩计划） | 已完成并本机实测；**真人试玩未执行**（仅有计划/模板 `docs/qa/playtest-plan.md`） |
| P4 追加：鼠标主菜单/选角/档案图鉴/设置；道具图鉴分页 24 件×2 页 + 详情面板（48 件/敌人 19 个/Boss/结局/解锁条件）；修复 48 项图鉴溢出面板 | 已完成；`P4-UI-01`、E2E `p4_mouse_ui`、`test:e2e` 18/18；截图更新至 `docs/art/screenshots/` |
| **P6 玩法/体验改进（0.8.3 / P6.3 真隐藏房+炸弹拓展）**：85 件池+36 本局池；交易概率/恶魔权重/魂心来源；敌人逐层成长/角色与怒气/深层加强；聚宝盆与商店刷新；8 主动+24 被动/6 协同/1 套装；HUD 左侧属性+交易概率；暂停手册/属性、图鉴协同/购买预览、标题/选角信息；测试模式不写档；**取消连击**、32 件可叠加被动（`itemStacks`）、**门洞行走廊**、满心提示一次、战斗房怪物图标/新图例、牺牲房靠近提示；**真隐藏房裂纹线索与 5 件炸弹道具** | 已完成并本机实测；guards **140/140**、runtime **140/140**（unit 113/scene 12/prop 5/boss 7/perf 3）、prop 3000 层 0 违反、smoke PASS、example replay-v6 PASS（final `a4cd78cc…`）、`qa:sprites` **343 张**、`qa:hero-art` 96/96；sweep 29 局 0 错误（0 通关/11 死亡/18 超时）、balance 12 局 0 错误（0 通关/7 死亡/5 超时，Bot 代理）；Web 两套构建成功（`5c9dcb6`：生产 45,732,494 B / `a9cf09f0…`；QA 45,732,498 B / `af3999a1…`）、`qa:bridge` 13/13、`test:e2e` 18/18；**截图重拍/附加浏览器脚本/真人试玩未执行** |
| **P5 视觉升级（M1–M5）**：整数像素缩放；全屏章节调色 shader + 动态光 + 环境粒子 + 危险地形动态 + 伤害/拾取 VFX；角色 12 帧 + 精英金冠/残影/护盾；房型纹章/章节道具/墙面挂饰/前景遮挡；画质 高/中/低；2× 资产包 `sprites_2x`（P6.3 已扩为 343 键）+ 2× 地板/墙体/门洞缓存 + 1920×1080 输出窗口 | P5 时点完成并实测；P6.3 当前资产为 **343 张**（含 85 个道具图标），`qa:sprites` 0 超 32 色/帧序列 PASS、`qa:hero-art` **96/96（12 帧）**；guards **140/140**、runtime **140/140**（含 P6 新断言）；截图仍为 P5 时点 1920×1080 |
| 静态配置守卫 `npm run test:guards` | **140/140 通过**（静态源码/配置/资产/去 IP/格式/内容/鼠标 UI/P5 视觉契约检查，**不是单元测试**） |
| 无头运行时套件 `npm run test:runtime` | **140/140**：unit 113（含 `P5-MAP-01/02/03`、`P6-BOMB-01/02/03`）、scene 12、prop 5、boss 7、perf 3，0 引擎错误（本机实测） |
| 500 种子属性 `npm run test:prop` | **PASS**：500 种子 × 6 层 = 3000 层 0 违反，fast-check 500 runs |
| 示例回放 `qa/replay/example-replay-v6.json` | 按 P6.3 重录并通过（seed 42 / 朵朵 / ScriptedBot / 360 tick / `ruleset-p6-4` / final `a4cd78cc…`；旧 `example-replay-v5.json` 保留为版本不匹配拒绝样本） |
| 精灵/角色 QA | `qa:sprites`：**343 张**（基线+HD+2× 各 343）、角色 12 帧/敌人 6 帧（27 组）、85 个池道具图标 PASS、0/343 超 32 色；`qa:hero-art`：**96/96 PASS**（8 朝向 × 12 帧、剪影差异 PASS）；`assets/sprites_2x`：343 键 2× 物理尺寸覆盖（P6.3 实跑 PASS） |
| Web 构建与 Bridge | **P6.3 当前（干净工作区 `5c9dcb6`）**：生产 `Web` 45,732,494 B / `a9cf09f0…`；`WebQA` 45,732,498 B / `af3999a1…`；`qa:bridge` **13/13 PASS**（`0.8.3/ruleset-p6-4/content-p6-4/digest-v6/snapshot-v6`）；`test:e2e` **18/18 PASS**（critical 4 用例×3 连 + P3-D 5 用例 + `p4_mouse_ui`） |
| 浏览器 E2E / 关键脚本 | **P6 E2E 18/18 PASS**（critical 4 用例×3 连=12 + P3-D 5 用例 + P4 鼠标 UI 1 用例）；P6 未重跑 `web_smoke`/`web_test_x`/`web_char_select`（P5 时点 0 控制台错误） |
| **探索式小地图（P5-M6）** | 更大面板 188×142 + 房型图标（宝藏宝箱/商店金币/Boss 骷髅/交易天使恶魔/宝库钥匙等）+ 清房解锁邻房轮廓 + 隐藏房保护 + 门连廊 + 暂停图例图标；`P5-MAP-01/02/03` 与守卫 P5-M6；截图为 `docs/art/screenshots/12_map_initial.png`、`13_map_full.png` |
| 仿真样本 | `docs/qa/p3-sweep-report.md`：29 局 0 通关 / 11 死亡 / 18 超时 / 0 错误（Bot 规则代理，maxTicks=18000）；`docs/qa/balance-report.md`：GreedyBot 12 局 0 通关 / 7 死亡 / 5 超时 / 0 错误；**不代表人类难度** |
| 已知未验证 | 真人试玩/听觉盲测、实体手机真机、跨平台确定性、夜间 CI（nightly）与 100% 浏览器全矩阵；**P6 截图未重拍、浏览器附加脚本（web_smoke 等）与 GPU/音频/性能未重跑**；详见质量报告限制与 P6 方案 |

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
npm run test:guards     # 143 项静态检查（RNG/Input/tick/v6 摘要/回放/WebQA/6 帧资产/P4 内容/去IP 等）
npm run qa:hero-art     # 角色 HD 96 帧 QA（24×26、8 朝向 × 12 帧、剪影差异）
npm run qa:sprites      # 343 张精灵、角色 12 帧 / 敌人 6 帧、85 个池道具图标与 HUD 缩放 QA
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
│  ├─ data/                       角色（4，含隐藏阳阴）、85 件道具、5 池（item_pools）、6 套装（sets）、消耗品、敌人、Boss 招式表（bosses）、诅咒、36 组协同、房间词缀（7）、精英词缀、房间规则（room_rules）、楼层表（floors）、房间类型表（rooms）、契约（contracts）、挑战（challenges）、交易（deals）
│  ├─ systems/                    战斗、道具效果、构筑解析（build_resolver）、经济/半心（economy）、商店/交易（shop_system）、地牢生成器 v2、房间布局模板（room_layouts）、小地图表现层（minimap_view）、深潜协议、modifiers、endings、seed_codec、daily、meta_store、settings_store、digest（快照/摘要 v6）、replay（v6）、failure_bundle、位图字体
│  ├─ scenes/                     主场景、世界绘制、HUD、实体（player/enemy/pickups/projectiles）与特效
│  ├─ cli/                        cli_main.tscn（轻量无头场景）、cli_runner.gd、run_session.gd、bots.gd
│  ├─ qa_tests/                   P2 运行时测试场景与断言（unit/scene/prop/boss/perf）
│  ├─ assets/sprites/             343 张基线像素精灵（含角色 12 帧/敌人 6 帧与 85 个池道具图标）+ sprites.json
│  ├─ assets/sprites_hd/          343 张高分辨率/精修精灵 + 报告
│  ├─ assets/sprites_2x/          343 张 2× 渲染密度资产包（EPX 2× + 角色边缘补光）+ sprites.json
│  ├─ shaders/post_grade.gdshader 全屏章节调色/暗角/颗粒/热浪/濒死红晕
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
| `npm run test:runtime` | 无头运行时 unit/scene/prop/boss/perf 套件（97+12+5+7+3=124 断言；写 `qa/reports/p2/`） | Node + Godot 4.7.2 |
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
- **像素素材**：`game/assets/sprites/`、`assets/sprites_hd/` 与 `assets/sprites_2x/` 下各 **343 张** PNG 全部由 `qa/tools/` 的脚本逐像素程序化绘制/精修/EPX 2× 提升（含 85 个池道具图标与契约商人 NPC、Boss 扩展 boss4/5/6 各 6 帧、阳阴 12 帧、P4 新增 12 个道具图标；P5 为 8 个角色朝向新增待机/攻击蓄力/受击/倒地 6 帧，共 12 帧，并以 2× 资产与 2× 缓存支持 1920×1080 渲染）；敌人/Boss 27 组中的 19 组保持 6 帧（行走 0..3 / 攻击 4 / 受击 5）。P0 用新的原创角色设计重绘三角色 HD 帧与对应基线图；P3-L 新增第 4 角色（现形象为阳阴）；P4 新增 12 个程序化道具图标（回声铃/溅射水珠/弹珠/大泪滴/魂花/魂棱镜/魂笼/辣椒酱/招财金币/苔藓/凝霜领域/贪心偶像）。实机角色美术现由 `assets/art_v2/` 原生 24 帧版本提供（朵朵/紫黄/公爵/阳阴）。
- **音频**：仓库不含任何外部音频文件，音效/BGM 由 `game/autoload/audio_director.gd` 运行时合成。
- **AI 使用**：代码、像素绘制算法、工具脚本与文档在 AI 编程助手辅助下生成/改写，由用户给出需求、视觉取舍与验收结论；未使用文生图/图生视频模型。详见 [`docs/ai-usage.md`](docs/ai-usage.md) 与 [`docs/asset-sources.md`](docs/asset-sources.md)。
- **授权说明**：仓库目前未附整体开源许可证（`package.json` 标为 `UNLICENSED`），代码与原创美术的授权方式待作者确认；字体按 OFL 1.1 随附许可。公开前请自行完成名称查重与商标/著作权风险评估。

## 实机截图（P5 时点，v0.7.0；P6 新增 HUD 左侧面板/机制手册尚未重拍）

以下均为当前生产 Web 构建的真实截图（**1920×1080**，Chromium headless + SwiftShader，0 控制台错误），归档于 `docs/art/screenshots/`：

| 主菜单（含设置/深层入口） | 角色选择 |
|---|---|
| ![title](docs/art/screenshots/01_title.png) | ![select](docs/art/screenshots/02_select.png) |
| **首次进入的新手提示与对局** | **常规对局 HUD（重排后）** |
| ![tutorial](docs/art/screenshots/03_tutorial_gameplay.png) | ![gameplay](docs/art/screenshots/04_gameplay.png) |
| **暂停 · 信息页** | **暂停 · 构筑/物品栏** |
| ![pause](docs/art/screenshots/05_pause_info.png) | ![build](docs/art/screenshots/06_pause_build.png) |
| **设置页（鼠标点击音量条/开关）** | **道具图鉴（分页 24/页 + 详情面板；P6.3 为 85 件 4 页并显示相关协同）** |
| ![settings](docs/art/screenshots/07_settings.png) | ![archive](docs/art/screenshots/09_archive_items.png) |
| **敌人图鉴（立绘/属性/行为说明）** | **结局与解锁** |
| ![enemies](docs/art/screenshots/10_archive_enemies.png) | ![unlock](docs/art/screenshots/08_archive_history.png) |
| ![map initial](docs/art/screenshots/12_map_initial.png) | ![map full](docs/art/screenshots/13_map_full.png) |

> 小地图：`12_map_initial.png` 为开局仅起点+邻房轮廓；`13_map_full.png` 为 QA 强制探索全层以核对全部房型图标（正常玩法需逐房探索解锁）。

> 旧版 `docs/art/presentation/` 的封面与主菜单/选角图是更早的**手绘风格设计稿**；当前实机界面以 `docs/art/screenshots/` 为准。

## 文档索引

- [docs/ai-usage.md](docs/ai-usage.md) — AI 使用声明与人工介入范围
- [docs/asset-sources.md](docs/asset-sources.md) — 逐项素材来源、字体许可与复核方式
- [docs/architecture.md](docs/architecture.md) — 工程结构、autoload、固定 tick/输入/确定性数据流、CLI 与 QA 工具链
- [docs/determinism.md](docs/determinism.md) — P1 确定性规格、随机流/输入/tick/快照/回放/失败包、白名单与实测表
- [docs/qa/test-plan.md](docs/qa/test-plan.md) — 测试计划（P1 + P2 + P3-S + P3-A 实测、P3-B～D 当前实现与限制）
- [docs/qa/test-cases.md](docs/qa/test-cases.md) — 自动化检查与用例结果清单（P0/P1/P2/P3-S/P3-A/P3-B～D/P3-L 实测 + 人工未执行项）
- [docs/qa/bug-report.md](docs/qa/bug-report.md) — 缺陷记录、P1/P2 修复闭环与排查结论
- [docs/qa/quality-report.md](docs/qa/quality-report.md) — P1/P2/P3 历史 + P4 完整实测质量报告（含限制）
- [docs/qa/balance-report.md](docs/qa/balance-report.md) — P3 小样本健壮性/平衡冒烟报告（GreedyBot 规则代理；v0.5.0 历史）
- [docs/qa/p3-sweep-report.md](docs/qa/p3-sweep-report.md) — P4 小矩阵批量仿真报告（ExplorerBot；29 局，0 通关 / 14 死亡 / 15 超时 / 0 错误；Bot 规则代理不代表人类）
- [docs/qa/playtest-plan.md](docs/qa/playtest-plan.md) — 真人试玩计划与记录模板（本轮未执行真人试玩）
- [docs/p6-gameplay-improvement-plan.md](docs/p6-gameplay-improvement-plan.md) — P6 玩法与体验改进方案、执行记录与未纳入项
- [IMPROVEMENT-PLAN.md](IMPROVEMENT-PLAN.md) — P4 四阶段改进方案与逐项完成清单（历史）
- [docs/item-catalog.md](docs/item-catalog.md) — 85 件池道具、36 协同、6 套装与角色初始物目录
- [docs/adr/0001-p3-s-item-pools-and-build.md](docs/adr/0001-p3-s-item-pools-and-build.md) / [0002-p3-s-half-heart-shop-and-deal.md](docs/adr/0002-p3-s-half-heart-shop-and-deal.md) — P3-S 设计与取舍
- [docs/adr/0004-map-generation-rules.md](docs/adr/0004-map-generation-rules.md) — P3-A 楼层表、生成器 v2 与房间生态骨架
- [docs/adr/0005-p3-a-extra-bosses.md](docs/adr/0005-p3-a-extra-bosses.md) — P3-A+ 额外 Boss 阵容
- [docs/adr/0006-health-economy-and-deals.md](docs/adr/0006-health-economy-and-deals.md) — P3-C 天使/恶魔、炸弹破岩/隐藏门、诅咒/牺牲
- [docs/adr/0007-modifiers-meta-progression.md](docs/adr/0007-modifiers-meta-progression.md) — P3-D 修正器/契约/挑战/结局/种子码/每日/档案/批量仿真
- [docs/adr/0008-p3-b-items-synergies-sets.md](docs/adr/0008-p3-b-items-synergies-sets.md) — P3-B 36 道具/24 协同/3 套装
- [docs/adr/0009-p3-l-expansion.md](docs/adr/0009-p3-l-expansion.md) — P3-L 第 4 角色（现阳阴）/宝库/雷暴/凶暴
- [docs/adr/0010-p3-quality-gaps.md](docs/adr/0010-p3-quality-gaps.md) — E2E-09～13/独立断言/诅咒支付/霜爆修复
- [qa/replay/replay-v5.schema.json](qa/replay/replay-v5.schema.json) — 回放 JSON Schema；示例 [example-replay-v5.json](qa/replay/example-replay-v5.json)（`ruleset-p3-6`）

## 致谢

玩法结构上 inspired by The Binding of Isaac；标题、角色、Boss、道具、美术、音频与文本均为本项目原创内容，未使用其素材。
