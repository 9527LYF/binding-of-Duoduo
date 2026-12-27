# 道具目录（P6.1，v0.8.1）

> 冻结数量：**80 件池道具**（17 主动 + 63 被动）、**36 组协同**、**6 套套装（18 个唯一套件）**、4 个角色专属初始物（不在池、不可抽）。  
> 对应版本：`ruleset-p6-2` / `content-p6-2` / `snapshot-v6` / `digest-v6` / `replay-v6`。数据源：`game/data/items.gd`、`sets.gd`、`synergies.gd`、`characters.gd`、`item_pools.gd`。  
> **本局池（P6）**：每局按种子从 80 件中确定性抽取 **36 件**（`Config.RUN_POOL_SIZE`，`GameState.run_pool`）；所有奖励/商店/交易池只在 36 件本局池内不放回抽取，池空降级为余烬。每日模式同种子同 36 件，不受本地档案解锁影响。  
> 池缩写：**T**=treasure，**S**=shop，**B**=boss，**DD**=deal_devil，**DA**=deal_angel，**R**=risk。`deal` 是 DD/DA 的上位池。  
> **P6.1 叠加规则**：32 件数值型被动标记 `stack: true`（如叉子/泡泡/暴击/金币增伤等），全部 36 件本局池道具获得后可重复抽到并叠层结算；特殊效果、唯一被动与主动道具不叠加；只有没有任何可叠加候选时才出现余烬。连击/评级机制已取消。

## 1. 池道具（80 件）

| ID | 中文名 | 类型 | 品质 | 池 | 套装 | 基础效果 |
|---|---|---|---|---|---|---|
| dmg | 叉子 | 被动 | common(普通) | T,S,DD,R | — | 伤害 +1.2 |
| speed | 靴子 | 被动 | common(普通) | T,S | — | 移动速度 +22 |
| rate | 泡泡 | 被动 | common(普通) | T,S,DD | — | 射速提升（射击间隔 ×0.75） |
| range | 望远镜 | 被动 | common(普通) | T,S | — | 射程 +0.25 |
| heartup | 果酱心 | 被动 | common(普通) | T,S,DA | — | 红心容器 +1 颗（回复 1 颗红心） |
| homing | 向日葵 | 被动 | rare(稀有) | T,S,B,DA | — | 泪弹自动追踪 |
| triple | 三叶草 | 被动 | rare(稀有) | T,S,B | — | 三向齐射 |
| pierce | 针 | 被动 | rare(稀有) | T,S,B | — | 泪弹穿透 |
| mudspray | 泥巴喷射 | 主动 | rare(稀有) | T,S,B | sticky_family | 主动·减速全场敌人 |
| explosive | 爆爆弹 | 被动 | rare(稀有) | T,S,B,DD,R | — | 泪弹命中爆炸 |
| lifesteal | 吸血酱 | 被动 | rare(稀有) | T,S,B,DD,R | — | 击杀回复半格红心 |
| freeze | 冰棒 | 被动 | rare(稀有) | T,S,B | — | 概率冰冻敌人 |
| lucky | 黄金四叶草 | 被动 | rare(稀有) | T,S | — | 幸运 +1（更多掉落/商店折扣） |
| thunder | 雷击 | 主动 | rare(稀有) | T,S,B | storm | 主动·召唤闪电劈最近的敌人，雷暴套装件 |
| wings | 羽翼 | 被动 | rare(稀有) | T,S,DA | — | 飞越泥沼，移速 +22 |
| glass | 玻璃心 | 被动 | rare(稀有) | T,S,DD,R | — | 红心容器 +2 颗，但红心受损时额外 +半格 |
| bounce | 弹弹泪 | 被动 | rare(稀有) | T,S,B | sticky_family | 泪弹可在墙面弹射 3 次 |
| farsight | 远视镜 | 被动 | rare(稀有) | T,S,B,DD | — | 射程 +0.2，伤害 +0.3 |
| sprout | 双叶芽 | 被动 | common(普通) | T,S | sticky_family | 额外发射 1 发泪弹（多重射击 +1） |
| blink | 流萤闪步 | 主动 | rare(稀有) | T,S,B | — | 主动·朝瞄准方向闪现并短暂无敌 |
| purify | 净泪铃 | 主动 | rare(稀有) | T,S,B,DA | — | 主动·清除全场敌弹并获得 0.8 秒护盾 |
| nova | 星屑爆裂 | 主动 | epic(史诗) | T,S,B,DD,R | — | 主动·引爆周围星屑，伤害并击退附近敌人 |
| orbit | 星轨环 | 被动 | rare(稀有) | T,S,B,DA,R | — | 2 颗星屑环绕自身，接触敌人造成伤害 |
| souljar | 拾魂罐 | 被动 | rare(稀有) | T,S,B,DA | — | 每清空一个房间获得半格魂心（不超上限） |
| mint | 聚宝盆 | 主动 | rare(稀有) | T,S,B,DA | — | 主动·每层首次使用获得 6 金币（单层限一次，不再无限刷钱） |
| turret | 泡塔 | 主动 | rare(稀有) | T,S,B,DD | — | 主动·部署 6 秒自动瞄准的泡塔炮台 |
| lullaby | 安眠铃 | 主动 | rare(稀有) | T,S,B,DA | froststar | 主动·冻结并减速全场敌人 |
| snowbloom | 霜花 | 被动 | rare(稀有) | T,S,B,DA | froststar | 冻结概率 +0.08，霜星套装件 |
| luckycat | 招财猫 | 被动 | rare(稀有) | T,S,R | glutton | 幸运 +0.5，金币掉落概率 +0.08，贪吃鬼套装件 |
| magnet | 磁石 | 被动 | common(普通) | T,S | glutton | 拾取范围 ×1.6，贪吃鬼套装件 |
| soulshard | 魂片 | 被动 | rare(稀有) | T,S,DA,R | glutton | 受伤时获得 0.6 秒护盾，贪吃鬼套装件 |
| knockback | 弹簧拳套 | 被动 | rare(稀有) | T,S,B | — | 泪弹击退 +50% |
| battery | 发条电池 | 被动 | rare(稀有) | T,S,B,DA | storm | 主动冷却时间 ×0.75，雷暴套装件 |
| guard | 护身符 | 被动 | rare(稀有) | T,S,DA,R | — | 进入新房间时获得 1.2 秒护盾 |
| spike | 尖刺甲 | 被动 | rare(稀有) | T,S,DD,R | — | 受伤时反击周围敌人 |
| coil | 连锁线圈 | 被动 | rare(稀有) | T,S,B,DD,R | storm | 击杀时电击最近的一个敌人，雷暴套装件 |
| echo | 回声铃 | 被动 | rare(稀有) | T,S,B | — | 泪弹命中时 25% 概率弹出一发 50% 伤害的回声泪弹 |
| splash | 溅射水珠 | 被动 | rare(稀有) | T,S,B | — | 泪弹命中时对 36 范围其他敌人造成 30% 伤害 |
| ricochet | 弹珠 | 被动 | rare(稀有) | T,S,B | — | 泪弹每次弹射后伤害 +35% |
| bigtear | 大泪滴 | 被动 | rare(稀有) | T,S,B,DD | — | 泪弹变大、伤害 +0.8，但射击间隔 ×1.15 |
| soulbloom | 魂花 | 被动 | rare(稀有) | T,S,DA | soul_weave | 每清空 2 个房间获得半格魂心，魂织套装件 |
| soulprism | 魂棱镜 | 被动 | rare(稀有) | T,S,DA | soul_weave | 每拥有一整颗魂心，伤害 +4%（最多计 6 颗整心）；获得时获得 1 颗魂心；魂织套装件 |
| soulcage | 魂笼 | 被动 | rare(稀有) | T,S,DA | soul_weave | 魂心上限 +2 颗；获得时获得 1 颗魂心；带魂心进新房间获得 0.5 秒护盾；魂织套装件 |
| frenzy | 辣椒酱 | 主动 | rare(稀有) | T,S,B | — | 主动·3 秒内射速翻倍、伤害 +25% |
| jackpot | 招财金币 | 被动 | common(普通) | T,S,R | — | 拾取金币时 15% 概率额外获得 2 金币 |
| moss | 苔藓 | 被动 | common(普通) | T,S | — | 每清空 4 个房间回复半格红心 |
| slowfield | 凝霜领域 | 被动 | rare(稀有) | T,S,B | — | 附近 64 范围内的敌人移速 -15% |
| greedy | 贪心偶像 | 被动 | rare(稀有) | T,S,DD | — | 商店价格 -10%，金币掉落概率 +8% |
| slingshot | 弹弓 | 被动 | common(普通) | T,S | — | 弹速 +90，射程 +0.12 |
| luckyboot | 幸运靴 | 被动 | common(普通) | T,S | — | 移动速度 +16，幸运 +0.6 |
| bandage | 绷带 | 被动 | common(普通) | T,S | — | 每清空 2 个房间回复半格红心 |
| soulamber | 魂珀 | 被动 | rare(稀有) | T,S,DA | — | 魂心上限 +1 颗（2 半格） |
| crit | 锐牙 | 被动 | rare(稀有) | T,S,B | — | 暴击率 +15%（暴击造成 2 倍伤害） |
| claw | 利爪 | 被动 | rare(稀有) | T,S,B | — | 暴击率 +10%，暴击倍率 +0.5 |
| syrup | 糖浆 | 被动 | rare(稀有) | T,S,B | — | 泪弹命中使敌人减速 0.8 秒 |
| pepper | 辣椒粉 | 被动 | rare(稀有) | T,S,B,DD | — | 泪弹命中使敌人灼烧（3 秒内共 4 伤害） |
| frostskin | 霜肤 | 被动 | rare(稀有) | T,S | — | 冻结持续时间 +40% |
| blastpowder | 火药桶 | 被动 | rare(稀有) | T,S,B | blast_expert | 炸弹伤害 +50%，炸弹爆炸半径 +20% |
| keyring | 钥匙串 | 被动 | common(普通) | T,S | — | 钥匙掉落概率 +8%（每击杀） |
| scrapmetal | 废铁 | 被动 | common(普通) | T,S | — | 炸弹掉落概率 +10%（每击杀） |
| meat | 肉干 | 被动 | common(普通) | T,S | — | 红心掉落概率 +6%（每击杀） |
| miser | 守财奴 | 被动 | rare(稀有) | T,S,R | — | 每持有 10 金币伤害 +0.12（最多 +1.2） |
| berserk | 血怒 | 被动 | rare(稀有) | T,S,B,DD,R | — | 红心未满时伤害 +25% |
| focus | 聚焦镜 | 被动 | common(普通) | T,S | — | 泪弹散布 ×0.45，射程 +0.15 |
| fan | 折扇 | 被动 | rare(稀有) | T,S,B | — | 额外发射 1 发泪弹，散布 ×1.6 |
| spikeball | 铁环 | 被动 | rare(稀有) | T,S,B | — | 环绕星屑 +1 颗 |
| boulder | 巨石 | 被动 | rare(稀有) | T,S,B | — | 泪弹伤害 +0.7，体积 +2，击退 +30% |
| magnetite | 磁石碎片 | 被动 | common(普通) | T,S | — | 拾取范围 ×1.4，金币掉落 +4% |
| leech | 水蛭 | 被动 | rare(稀有) | T,S,DA | — | 击杀时 6% 概率回复半格魂心 |
| gilded | 镀金弹 | 被动 | rare(稀有) | T,S,R | — | 泪弹命中时 10% 概率掉 1 金币 |
| capacitor | 电容器 | 被动 | rare(稀有) | T,S,B | — | 主动冷却时间 -18% |
| aegis | 小块护盾 | 被动 | common(普通) | T,S,DA | — | 进入新房间时获得 0.6 秒护盾 |
| sprayfan | 泥扇 | 主动 | rare(稀有) | T,S,B | — | 主动·向四周喷出 8 发 60% 伤害的泥泪 |
| syrupspeed | 疾风糖 | 主动 | rare(稀有) | T,S | — | 主动·3 秒内移速 +40%、射速 +35% |
| mudtrap | 泥沼陷阱 | 主动 | rare(稀有) | T,S,B | — | 主动·留下 4 秒泥沼领域，持续伤害并减速其中敌人 |
| holywater | 圣水 | 主动 | rare(稀有) | T,S,B,DA | — | 主动·回复半格红心并清除全部敌弹 |
| ironhide | 铁皮 | 主动 | rare(稀有) | T,S,B | — | 主动·获得 2 秒护盾并震退周围敌人 |
| goldmagnet | 招财铃 | 主动 | rare(稀有) | T,S,R | — | 主动·立刻收取当前房间的金币/钥匙/炸弹掉落 |
| bombfruit | 炸弹果 | 主动 | rare(稀有) | T,S,B,DD | blast_expert | 主动·在脚下引爆一枚不消耗库存的炸弹 |
| soulpact | 魂契 | 主动 | rare(稀有) | T,S,DA | — | 主动·将 1 半格红心转为 2 半格魂心并获得 1 秒护盾 |

> 说明：`potion` 是卷卷专属初始主动，`bond_flower` / `bond_horn` / `bond_candy` 是朵朵/蓝豆/糖糖专属初始被动；四者不计入 80 件池道具，不可从池中抽到。`fallback`（余烬）是池空补偿，也不是第 81 件道具。

## 2. 协同（36 组）

| Key | 中文名 | 配方 | 效果 |
|---|---|---|---|
| shred | 撕裂弹幕 | 叉子 + 泡泡（dmg + rate） | 叉子+泡泡：泪弹穿透，弹幕伤害 +20% |
| frostbite | 霜噬 | 冰棒 + 向日葵（freeze + homing） | 冰棒+向日葵：冰冻概率 +0.2，对冻结目标增伤 35% |
| volley | 五重奏 | 三叶草 + 弹弹泪（triple + bounce） | 三叶草+弹弹泪：五向齐射，弹射次数 +2 |
| bloodpact | 血契 | 吸血酱 + 玻璃心（lifesteal + glass） | 吸血酱+玻璃心：击杀额外回复半格红心（合计 1 颗心） |
| chainreaction | 连锁反应 | 爆爆弹 + 针（explosive + pierce） | 爆爆弹+针：击杀引发范围爆炸 |
| mirror | 镜厅 | 弹弹泪 + 远视镜（bounce + farsight） | 弹弹泪+远视镜：弹墙分裂出 2 发小泪弹 |
| overclock | 超频 | 泡泡 + 靴子（rate + speed） | 泡泡+靴子：射速 +25%，弹速 +20%，移速 +10 |
| glasscannon | 玻璃炮 | 玻璃心 + 叉子（glass + dmg） | 玻璃心+叉子：伤害 +50%（受伤仍更重） |
| zephyr | 疾风残影 | 流萤闪步 + 靴子（blink + speed） | 流萤闪步+靴子：闪现后 1.2 秒移速 +40%，并在原地震伤周围敌人 |
| clarity | 澄心 | 净泪铃 + 拾魂罐（purify + souljar） | 净泪铃+拾魂罐：净化额外回复半格魂心，护盾延长 0.5 秒 |
| supernova | 超新星 | 星屑爆裂 + 泡泡（nova + rate） | 星屑爆裂+泡泡：星爆后 2 秒内射速翻倍并多射 1 发泪弹 |
| twinorbit | 双星环 | 星轨环 + 双叶芽（orbit + sprout） | 星轨环+双叶芽：环绕星屑 +1 颗 |
| soulbond | 魂之契约 | 拾魂罐 + 果酱心（souljar + heartup） | 拾魂罐+果酱心：进入有敌人的房间时获得 1.5 秒护盾 |
| shardstorm | 星屑风暴 | 净泪铃 + 双叶芽（purify + sprout） | 净泪铃+双叶芽：清除的敌弹最多 6 发化为追踪泪弹 |
| thornheart | 荆棘之心 | 星轨环 + 玻璃心（orbit + glass） | 星轨环+玻璃心：受伤时向周围释放星环反击并减速 |
| gale | 风暴之翼 | 羽翼 + 雷击（wings + thunder） | 羽翼+雷击：雷击同时劈向最近 3 个敌人，并获得 0.6 秒无敌 |
| snowstorm | 暴风雪 | 霜花 + 冰棒（snowbloom + freeze） | 霜花+冰棒：冻结概率 +0.12，冻结目标死亡时触发霜爆 |
| stormchain | 雷链 | 连锁线圈 + 发条电池（coil + battery） | 连锁线圈+发条电池：击杀时电击最多 2 个额外敌人 |
| goldrush | 淘金热 | 招财猫 + 磁石（luckycat + magnet） | 招财猫+磁石：每拾取 1 金币额外获得 1 金币，拾取范围 +40% |
| bulwark | 壁垒 | 护身符 + 弹簧拳套（guard + knockback） | 护身符+弹簧拳套：进房护盾延长至 2.2 秒，击退 +50% |
| thornburst | 尖刺爆裂 | 尖刺甲 + 果酱心（spike + heartup） | 尖刺甲+果酱心：受伤时释放大范围尖刺反击 |
| turretlink | 双联炮塔 | 泡塔 + 双叶芽（turret + sprout） | 泡塔+双叶芽：泡塔持续 +2 秒，每次齐射 +1 发 |
| mint_charge | 聚财充能 | 聚宝盆 + 发条电池（mint + battery） | 聚宝盆+发条电池：聚宝盆每层首次使用额外 +2 金币，主动冷却 -20% |
| frostsoul | 霜魂 | 霜花 + 魂片（snowbloom + soulshard） | 霜花+魂片：击杀冻结敌人回复半格魂心 |
| echoes | 回声共鸣 | 回声铃 + 三叶草（echo + triple） | 回声铃+三叶草：回声概率 +15%，回声伤害提升至 80% |
| bigbang | 大爆炸 | 大泪滴 + 爆爆弹（bigtear + explosive） | 大泪滴+爆爆弹：爆炸范围 +50%，爆炸伤害 +30% |
| slippery | 冰上芭蕾 | 弹珠 + 冰棒（ricochet + freeze） | 弹珠+冰棒：冰冻概率 +14% |
| bloodgreed | 血金 | 吸血酱 + 贪心偶像（lifesteal + greedy） | 吸血酱+贪心偶像：金币掉落 +8%，商店折扣再 -5% |
| overdrive | 过载 | 辣椒酱 + 泡泡（frenzy + rate） | 辣椒酱+泡泡：狂暴持续 +1.5 秒，主动冷却 -20% |
| soul_fortress | 魂堡 | 魂笼 + 魂片（soulcage + soulshard） | 魂笼+魂片：魂心未满时受伤回复半格魂心，受伤护盾额外 +0.5 秒 |
| triggerhappy | 暴击本能 | 锐牙 + 利爪（crit + claw） | 锐牙+利爪：暴击率 +8%，暴击倍率 +0.25 |
| caramel | 焦糖 | 辣椒粉 + 糖浆（pepper + syrup） | 辣椒粉+糖浆：命中减速 +0.4 秒，灼烧持续 +2 秒 |
| sharpshooter | 狙击手 | 聚焦镜 + 弹弓（focus + slingshot） | 聚焦镜+弹弓：泪弹散布再 ×0.6，弹速 +15% |
| soulwell | 魂井 | 魂珀 + 魂契（soulamber + soulpact） | 魂珀+魂契：魂心上限 +1 颗；受伤且魂心未满时回复半格魂心 |
| blastcore | 爆破核心 | 火药桶 + 血怒（blastpowder + berserk） | 火药桶+血怒：炸弹伤害再 +25%，红心未满时伤害加成额外 +15% |
| miserly | 守财通道 | 守财奴 + 镀金弹（miser + gilded） | 守财奴+镀金弹：金币增伤上限 +0.6，镀金弹掉币概率 +6% |

## 3. 套装（6 套 / 18 个唯一套件）

| Key | 中文名 | 套件 | 3 件效果 |
|---|---|---|---|
| sticky_family | 黏黏家族 | 泥巴喷射 + 弹弹泪 + 双叶芽 | 3 件：泪弹弹射 +1、伤害 +15%，击杀时溅出减速泥浆 |
| froststar | 霜星 | 安眠铃 + 霜花 + 冰棒 | 3 件：冻结敌人死亡时触发霜爆，对周围敌人造成伤害并减速 |
| glutton | 贪吃鬼 | 招财猫 + 磁石 + 魂片 | 3 件：拾取红心/魂心后 3 秒内伤害 +20%、射速 +25%（可刷新不叠加） |
| storm | 雷暴 | 雷击 + 连锁线圈 + 发条电池 | 3 件：雷击额外命中 1 个敌人；连锁线圈额外电击 1 个目标 |
| soul_weave | 魂织 | 魂花 + 魂棱镜 + 魂笼 | 3 件：魂心上限再 +2 颗；每拥有一整颗魂心额外获得 2% 伤害加成（最多计 6 颗整心） |
| blast_expert | 爆破专家 | 火药桶 + 辣椒粉 + 炸弹果 | 3 件：炸弹伤害 +30%，炸弹爆炸半径 +25% |

## 4. 池与交易/魂心/经济规则（P6）

- 5 个主池：treasure / shop / boss / deal / risk；deal 分成 `deal_devil` 与 `deal_angel` 两个子池，分别使用独立品质权重。
- 品质权重：treasure `common 6 / rare 3 / epic 0.8`；shop `common 5 / rare 4 / epic 1.2`；boss 无普通 `rare 4 / epic 2.5`；risk `common 1 / rare 4 / epic 2.2`。
- 恶魔池（P6 独立）：`common 1.5 / rare 5.0 / epic 3.2`；天使池：`common 3.0 / rare 5.0 / epic 2.0`。
- **天使/恶魔概率**（HUD 左侧实时显示）：`天使概率 = clamp(0.40 + 0.15×跳过交易 + 0.04×本层无伤清房(上限0.32) − 0.18×已买恶魔 − 0.06×本层受击(上限0.24), 0.05, 0.95)`；`恶魔概率 = 1 − 天使概率`。
- 交易类型在 Boss 清场开启交易房时掷出并固定；天使房免费二选一且附带 1 颗魂心；恶魔房按品质支付 1–2 颗红心容器（至少保留 1 颗）。
- **魂心来源（P6）**：Boss 掉落 1 颗；精英击杀 35% 掉 1 颗；非 Boss 房清房 8% 掉 1 颗；天使交易附带 1 颗；`souljar` 每清房 +半格；`soulbloom` 每 2 房 +半格；`soulcage` / `soulprism` 获得时各注入 1 颗；`soul_fortress` / `clarity` / `frostsoul` 等协同触发。魂心上限基础 12 半格（6 颗），受 `soulamber` / `soulcage` / `soul_weave` 扩展。
- **聚宝盆（P6）**：主动每层首次使用 +6 金币（`mint_charge` 协同再 +2），同层第二次拒绝；`Config.SHOP_REROLL_COST=5`：靠近商店老板按 E 花 5 金币刷新未购买商品。

## 5. 角色与初始物（4 名）

| 角色 | 生命 | 伤害/射速/移速 | 初始被动/主动 | 怒气 |
|---|---|---|---|---|
| 朵朵 | 3 心 | 1.7 / 0.40 / 152 | 花种护符：泪弹弹射 +1、移速 +8 | 泥团震击：18 + 2.0×伤害，清弹，1.2s 无敌 |
| 蓝豆 | 4 心 | 1.7 / 0.62 / 150 | 牛角护符：击退 +50%、伤害 +0.2 | 蛮牛冲撞：5s 无敌冲撞（伤害 ×2、额外 1 弹、射速 ×2），14 + 1.5×伤害 |
| 卷卷 | 4 心 | 1.0 / 0.28 / 150 | 药瓶（主动，6s CD 回 1 心） | 云绒屏障：5s 免疫护盾 |
| 糖糖（隐藏） | 2 心 | 2.0 / 0.50 / 162 | 糖纸护符：进房 0.8s 护盾、移速 +12 | 糖潮回响：清弹、1s 无敌、减速，10 + 1.5×伤害 |

## 6. 章节/敌人成长（P6）

- 普通敌人 HP × `(1 + 0.15 × (floor-1))`；第 3 章起敌人伤害 +1 半格（基础 1 半格）。
- 深层模式（最多 12 层）：在逐层成长上再乘 HP `(1 + 0.20 × deep_n)`、速度 `(1 + 0.03 × min(deep_n,6))`，`deep_n ≥ 3` 伤害 +1 半格。
- Boss 血量继续使用 `Enemies.boss_hp(name, floor)`，不受 `floor_hp_mul` 额外放大；深层仍受 `deep_hp_mul` 影响。

