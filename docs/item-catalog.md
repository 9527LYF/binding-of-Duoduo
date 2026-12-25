# 道具目录（P4，v0.7.0）

> 冻结数量：**48 件池道具**（9 主动 + 39 被动）、**30 组协同**、**5 套套装（15 个唯一套件）**、4 个角色专属初始物（不在池、不可抽）。  
> 对应版本：`ruleset-p4-1` / `content-p4-1` / `snapshot-v6` / `digest-v6` / `replay-v6`。数据源：`game/data/items.gd`、`sets.gd`、`synergies.gd`、`characters.gd`、`item_pools.gd`。  
> 池缩写：**T**=treasure，**S**=shop，**B**=boss，**DD**=deal_devil，**DA**=deal_angel，**R**=risk。`deal` 是 DD/DA 的上位池。

## 1. 36 件池道具

| ID | 中文名 | 类型 | 品质 | 池 | 套装 | 基础效果 | 触发 / 测试点 |
|---|---|---|---|---|---|---|---|
| dmg | 叉子 | 被动 | common | T,S,DD,R | — | 伤害 +1.2 | BuildResolver 属性；P3-POOL-01、P3-SYN-01 |
| speed | 靴子 | 被动 | common | T,S | — | 移动速度 +22 | BuildResolver 属性；P3-POOL-01 |
| rate | 泡泡 | 被动 | common | T,S,DD | — | 射击间隔 ×0.75 | BuildResolver 属性；P3-POOL-01 |
| range | 望远镜 | 被动 | common | T,S | — | 射程 +0.25 | BuildResolver 属性；P3-POOL-01 |
| heartup | 果酱心 | 被动 | common | T,S,DA | — | 红心容器 +1 颗并回复 1 颗 | Economy.add_red_containers；P3-POOL-01 |
| homing | 向日葵 | 被动 | rare | T,S,B,DA | — | 泪弹自动追踪 | BuildResolver homing；P3-POOL-01 |
| triple | 三叶草 | 被动 | rare | T,S,B | — | 三向齐射 | BuildResolver multishot；P3-POOL-01 |
| pierce | 针 | 被动 | rare | T,S,B | — | 泪弹穿透 | BuildResolver pierce；P3-POOL-01 |
| mudspray | 泥巴喷射 | 主动 | rare | T,S,B | sticky_family | 主动：减速全场敌人（CD 4s） | ItemEffects.use_active；P3B-ACTIVE-01 |
| explosive | 爆爆弹 | 被动 | rare | T,S,B,DD,R | — | 泪弹命中爆炸 | BuildResolver / Combat；P3-POOL-01 |
| lifesteal | 吸血酱 | 被动 | rare | T,S,B,DD,R | — | 击杀回复半格红心 | on_kill；P3-HOOK-01 |
| freeze | 冰棒 | 被动 | rare | T,S,B | — | 概率冰冻敌人 | BuildResolver freeze；P3-POOL-01 |
| lucky | 黄金四叶草 | 被动 | rare | T,S | — | 幸运 +1 | BuildResolver luck；P3-POOL-01 |
| thunder | 雷击 | 主动 | rare | T,S,B | storm | 主动：闪电劈最近敌人（CD 3s） | ItemEffects.use_active；P3B-ACTIVE-01 邻接 |
| wings | 羽翼 | 被动 | rare | T,S,DA | — | 飞越泥沼、移速 +22 | BuildResolver fly；P3-POOL-01 |
| glass | 玻璃心 | 被动 | rare | T,S,DD,R | — | 红心容器 +2 颗；红心受损时额外 +半格（魂心完全吸收不触发） | Economy/Combat；P4-HP-01 |
| bounce | 弹弹泪 | 被动 | rare | T,S,B | sticky_family | 泪弹可在墙面弹射 3 次 | BuildResolver bounces；P3-SET-01 |
| farsight | 远视镜 | 被动 | rare | T,S,B,DD | — | 射程 +0.2，伤害 +0.3 | BuildResolver 属性；P3-POOL-01 |
| sprout | 双叶芽 | 被动 | common | T,S | sticky_family | 多重射击 +1 | BuildResolver multishot；P3-SET-01 |
| blink | 流萤闪步 | 主动 | rare | T,S,B | — | 主动：朝瞄准方向闪现并短暂无敌（CD 4s） | ItemEffects.use_active；P3B-ACTIVE-01 邻接 |
| purify | 净泪铃 | 主动 | rare | T,S,B,DA | — | 主动：清空敌弹并获得 0.8s 护盾（CD 6s） | ItemEffects.use_active；P3B-ACTIVE-01 邻接 |
| nova | 星屑爆裂 | 主动 | epic | T,S,B,DD,R | — | 主动：引爆周围星屑，伤害并击退（CD 5s） | ItemEffects.use_active；P3B-ACTIVE-01 邻接 |
| orbit | 星轨环 | 被动 | rare | T,S,B,DA,R | — | 2 颗星屑环绕自身并接触伤害 | PlayerSystem orbit；P3-POOL-01 |
| souljar | 拾魂罐 | 被动 | rare | T,S,B,DA | — | 清空房间获得半格魂心（P4：删除旧的击杀回魂心） | on_room_clear；P4-HOOK-01 |
| mint | 聚宝盆 | 主动 | rare | T,S,B,DA | — | 主动：立刻获得 4 金币（CD 7s） | ItemEffects.use_active；**P3B-ACTIVE-01** |
| turret | 泡塔 | 主动 | rare | T,S,B,DD | — | 主动：部署 6 秒自动瞄准炮台（CD 8s） | ItemEffects.use_active / tick_turret；**P3B-ACTIVE-01** |
| lullaby | 安眠铃 | 主动 | rare | T,S,B,DA | froststar | 主动：冻结并减速全场敌人（CD 6s） | ItemEffects.use_active；**P3B-ACTIVE-01** |
| snowbloom | 霜花 | 被动 | rare | T,S,B,DA | froststar | 冻结概率 +0.08 | BuildResolver freezeChance；P3B-ITEMS-01 |
| luckycat | 招财猫 | 被动 | rare | T,S,R | glutton | 幸运 +0.5，金币掉落概率 +0.08 | BuildResolver luck/coinDropBonus；P3B-ITEMS-01 |
| magnet | 磁石 | 被动 | common | T,S | glutton | 拾取范围 ×1.6 | BuildResolver pickupRadiusMul；P3B-ITEMS-01 |
| soulshard | 魂片 | 被动 | rare | T,S,DA,R | glutton | 受伤时获得 0.6 秒护盾 | on_hurt；P3B-ITEMS-01 |
| knockback | 弹簧拳套 | 被动 | rare | T,S,B | — | 泪弹击退 +50% | BuildResolver kbMul；P3B-ITEMS-01 |
| battery | 发条电池 | 被动 | rare | T,S,B,DA | storm | 主动冷却时间 ×0.75 | BuildResolver activeCdMul；P3B-ITEMS-01 |
| guard | 护身符 | 被动 | rare | T,S,DA,R | — | 进入新房间获得 1.2 秒护盾 | on_room_enter；P3B-ITEMS-01 |
| spike | 尖刺甲 | 被动 | rare | T,S,DD,R | — | 受伤时反击周围敌人 | on_hurt / _spike_burst；P3B-ITEMS-01 邻接 |
| coil | 连锁线圈 | 被动 | rare | T,S,B,DD,R | storm | 击杀时电击最近的一个敌人 | on_kill / _chain_lightning；P3B-ITEMS-01 邻接 |
| echo | 回声铃 | 被动 | rare | T,S,B | — | 泪弹命中时 25% 概率弹出一发 50% 伤害的回声泪弹 | ProjectileSystem；P4-SYNERGY-01 |
| splash | 溅射水珠 | 被动 | rare | T,S,B | — | 泪弹命中时对 36 范围其他敌人造成 30% 伤害 | ProjectileSystem；P4-ITEMS-01 |
| ricochet | 弹珠 | 被动 | rare | T,S,B | — | 泪弹每次弹射后伤害 +35% | ProjectileSystem；P4-SYNERGY-01 |
| bigtear | 大泪滴 | 被动 | rare | T,S,B,DD | — | 泪弹变大、伤害 +0.8，但射击间隔 ×1.15 | ProjectileSystem；P4-ITEMS-01/02 |
| soulbloom | 魂花 | 被动 | rare | T,S,DA | soul_weave | 每清空 3 个房间获得半格魂心 | BuildResolver on_room_clear；P4-SYNERGY-01 |
| soulprism | 魂棱镜 | 被动 | rare | T,S,DA | soul_weave | 每拥有一整颗魂心，伤害 +4%（最多 +24%） | fire_tear；P4-ITEMS-01/02 |
| soulcage | 魂笼 | 被动 | rare | T,S,DA | soul_weave | 魂心上限 +2 颗；带魂心进新房间获得 0.5 秒护盾 | Economy.soul_cap/on_room_enter；P4-SYNERGY-01 |
| frenzy | 辣椒酱 | 主动 | rare | T,S,B | — | 主动：3 秒内射速翻倍、伤害 +25%（CD 8s） | ItemEffects.use_active；P4-ITEMS-02 |
| jackpot | 招财金币 | 被动 | common | T,S,R | — | 拾取金币时 15% 概率额外获得 2 金币 | PickupSystem；P4-ITEMS-02 |
| moss | 苔藓 | 被动 | common | T,S | — | 每清空 4 个房间回复半格红心 | BuildResolver on_room_clear；P4-SYNERGY-01 |
| slowfield | 凝霜领域 | 被动 | rare | T,S,B | — | 附近 64 范围内的敌人移速 -15% | EnemySystem._speed_mul；P4-ITEMS-01 |
| greedy | 贪心偶像 | 被动 | rare | T,S,DD | — | 商店价格 -10%，金币掉落概率 +8% | BuildResolver.price_coupon / drop_loot；P4-ITEMS-01 |

> 说明：`potion`（药瓶）是卷卷的专属初始主动，`bond_flower` / `bond_horn` / `bond_candy` 是朵朵/蓝豆/糖糖的专属初始被动；四者都不计入 36 件池道具，不可从池中抽到。`fallback`（余烬）是池空补偿，也不是第 37 件道具。

## 2. 角色专属初始物（不进池）

| 角色 | ID | 名称 | 效果 | 进入 owned 的路径 | 测试点 |
|---|---|---|---|---|---|
| 朵朵 | bond_flower | 花种护符 | 泪弹弹射 +1、移速 +8 | Characters.DEFS.startPassive → GameState.make_player | P3B-ITEMS-01 |
| 蓝豆 | bond_horn | 牛角护符 | 击退 +50%、伤害 +0.2 | Characters.DEFS.startPassive → GameState.make_player | P3B-ITEMS-01 |
| 卷卷 | potion | 药瓶 | 主动：立刻回复 1 颗红心（CD 6s） | Characters.DEFS.startActive | P3-SKILL / P3B-ACTIVE-01 邻接 |
| 糖糖 | bond_candy | 糖纸护符 | 进入新房间获得 0.8 秒护盾，移速 +12 | Characters.DEFS.startPassive → GameState.make_player | P3L-CHARACTER-01 |

## 3. 24 组协同

| key | 中文名 | need | 效果 | 测试点 |
|---|---|---|---|---|
| shred | 撕裂弹幕 | dmg + rate | 穿透，弹幕伤害 +20% | P3-SYN-01、P3-SYN-02 |
| frostbite | 霜噬 | freeze + homing | 冰冻概率 +0.2，对冻结目标增伤 35% | P3-SYN-01 |
| volley | 五重奏 | triple + bounce | 五向齐射，弹射次数 +2 | P3-SYN-01、P3-SYN-02 |
| bloodpact | 血契 | lifesteal + glass | 击杀额外回复半格红心 | P3-SYN-01 |
| chainreaction | 连锁反应 | explosive + pierce | 击杀引发范围爆炸 | P3-SYN-01 |
| mirror | 镜厅 | bounce + farsight | 弹墙分裂 2 发小泪弹 | P3-SYN-01 |
| overclock | 超频 | rate + speed | 射速/弹速 +20%，移速 +10 | P3-SYN-01 |
| glasscannon | 玻璃炮 | glass + dmg | 伤害 +50% | P3-SYN-01 |
| zephyr | 疾风残影 | blink + speed | 闪现后移速 +40% 并范围伤害 | P3-SYN-01 |
| clarity | 澄心 | purify + souljar | 净化回半格魂心，护盾 +0.5s | P3-SYN-01 |
| supernova | 超新星 | nova + rate | 星爆后 2s 射速翻倍、多 1 发 | P3-SYN-01 |
| twinorbit | 双星环 | orbit + sprout | 环绕星屑 +1 | P3-SYN-01 |
| soulbond | 魂之契约 | souljar + heartup | 进有敌房间获得 1.5s 护盾 | P3-SYN-01 |
| shardstorm | 星屑风暴 | purify + sprout | 清除敌弹最多 6 发化为追踪泪弹 | P3-SYN-01 |
| thornheart | 荆棘之心 | orbit + glass | 受伤释放星环反击并减速 | P3-SYN-01 |
| gale | 风暴之翼 | wings + thunder | 雷击劈最近 3 个敌人并 0.6s 无敌 | P3-SYN-01 |
| snowstorm | 暴风雪 | snowbloom + freeze | 冻结概率 +0.12；冻结死亡触发霜爆 | P3B-ITEMS-01 |
| stormchain | 雷链 | coil + battery | 击杀电击最多 2 个额外敌人 | P3B-ITEMS-01 邻接 |
| goldrush | 淘金热 | luckycat + magnet | 每金币额外 +1，拾取范围 +40% | P3B-ITEMS-01 |
| bulwark | 壁垒 | guard + knockback | 进房护盾 2s，击退 +50% | P3B-ITEMS-01 |
| thornburst | 尖刺爆裂 | spike + heartup | 受伤释放大范围尖刺反击 | P3B-ITEMS-01 邻接 |
| turretlink | 双联炮塔 | turret + sprout | 泡塔 +2s，每次齐射 +1 发 | P3B-ITEMS-01 邻接 |
| mint_charge | 聚财充能 | mint + battery | 使用主动额外 +2 金币，主动 CD -20% | P3B-ACTIVE-01 |
| frostsoul | 霜魂 | snowbloom + soulshard | 击杀冻结敌人回半格魂心 | P3B-ITEMS-01 邻接 |
| echoes | 回声共鸣 | echo + triple | 回声概率 +15%，回声伤害提升至 80% | P4-SYNERGY-01 |
| bigbang | 大爆炸 | bigtear + explosive | 爆炸范围 +50%，爆炸伤害 +30% | P4-SYNERGY-01 |
| slippery | 冰上芭蕾 | ricochet + freeze | 弹射泪弹命中时额外 +14% 冰冻概率 | P4-SYNERGY-01 |
| bloodgreed | 血金 | lifesteal + greedy | 金币掉落 +8%，商店折扣再 -5% | P4-SYNERGY-01 |
| overdrive | 过载 | frenzy + rate | 狂暴持续 +1.5 秒，主动冷却 -20% | P4-SYNERGY-01 |
| soul_fortress | 魂堡 | soulcage + soulshard | 魂心未满时受伤回复半格魂心，受伤护盾额外 +0.5 秒 | P4-SYNERGY-01 |

## 4. 4 套套装

| key | 中文名 | 套件（3 件） | 集齐效果 | 测试点 |
|---|---|---|---|---|
| sticky_family | 黏黏家族 | mudspray + bounce + sprout | 泪弹弹射 +1、伤害 +15%，击杀时溅出减速泥浆 | P3-SET-01、P3-SYN-01 |
| froststar | 霜星 | lullaby + snowbloom + freeze | 冻结敌人死亡时触发霜爆，范围伤害并减速 | P3B-ITEMS-01、P3-SET-01 |
| glutton | 贪吃鬼 | luckycat + magnet + soulshard | 拾取红心/魂心后 3s 内伤害 +20%、射速 +20%（可刷新不叠加） | P3B-ITEMS-01、P3-SET-01 |
| storm | 雷暴 | thunder + coil + battery | 雷击额外命中 1 个敌人；连锁线圈额外电击 1 个目标 | P3L-SET-01 |
| soul_weave | 魂织 | soulbloom + soulprism + soulcage | 魂心上限再 +2 颗；每拥有一整颗魂心额外获得 2% 伤害加成 | P4-ITEMS-01 |

## 5. 池与测试覆盖（P4 更新）

- 5 个主池：`treasure`、`shop`、`boss`、`deal`、`risk`；`deal` 含 `deal_devil` / `deal_angel` 两个子池。权重与成员见 `game/data/item_pools.gd`。P4 新增 12 件道具使池道具达到 48 件（9 主动）；协同 30 组、套装 5 套（15 唯一套件）。
- 静态守卫：`P3 池：36 件池道具/8 主动`、`P3 套装：4 套各 3 件`、`协同组数 = 24`、`P3 BuildResolver`、`P3 半心模型`。
- 运行时：`P3-POOL-01/02/03`（池成员/权重/不放回/借用/余烬）、`P3-SYN-01/02`（24 组逐组激活、旧行为对照）、`P3-SET-01`、`P3L-SET-01`、`P3-BUILD-01`、`P3-HOOK-01`、`P3-HP-*`、`P3-SHOP-*`、`P3B-ITEMS-01/02`、`P3B-ACTIVE-01`、`P3B-SYNERGY-02`。
- 未覆盖的边界：当前自动测试没有逐件验证全部 24 组协同的**每个行为分支**（激活与关键旧/新对照已覆盖）；本轮新增的 8 组新协同已补独立行为断言（`P3B-SYNERGY-02`），但仍未覆盖所有旧协同的每个边界分支。完整描述与限制见 `docs/qa/quality-report.md`。
