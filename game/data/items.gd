class_name Items
## 36 件池道具定义（id/类型/名称/描述/品质/权重/所属池/套装/恶魔交易归属/主动冷却）。
## P3-S 24 件（旧 18 + 3 主动 + 3 被动）；P3-B 扩到 36 件（新增 3 主动 + 9 被动，池内主动共 8）。
## 发牌由 GameState.roll_item() 调用 ItemPools 按池权重抽取、不放回、池空显式降级。

const DEFS := [
	{"id": "dmg", "kind": "passive", "name": "Fork", "cn": "叉子", "desc": "伤害 +1.2", "weight": 6, "tier": "common", "pools": ["treasure", "shop", "deal_devil", "risk"], "stack": true},
	{"id": "speed", "kind": "passive", "name": "Boot", "cn": "靴子", "desc": "移动速度 +22", "weight": 6, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "rate", "kind": "passive", "name": "Bubbles", "cn": "泡泡", "desc": "射速提升（射击间隔 ×0.75）", "weight": 6, "tier": "common", "pools": ["treasure", "shop", "deal_devil"], "stack": true},
	{"id": "range", "kind": "passive", "name": "Telescope", "cn": "望远镜", "desc": "射程 +0.25", "weight": 5, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "heartup", "kind": "passive", "name": "Jam Heart", "cn": "果酱心", "desc": "红心容器 +1 颗（回复 1 颗红心）", "weight": 5, "tier": "common", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel"},
	{"id": "homing", "kind": "passive", "name": "Sunflower", "cn": "向日葵", "desc": "泪弹自动追踪", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "deal": "angel"},
	{"id": "triple", "kind": "passive", "name": "Clover", "cn": "三叶草", "desc": "三向齐射", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "pierce", "kind": "passive", "name": "Needle", "cn": "针", "desc": "泪弹穿透", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "mudspray", "kind": "active", "name": "Mud Spray", "cn": "泥巴喷射", "desc": "主动·减速全场敌人", "weight": 5, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 4.0, "set": "sticky_family"},
	{"id": "explosive", "kind": "passive", "name": "Pop Bomb", "cn": "爆爆弹", "desc": "泪弹命中爆炸", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil", "risk"], "deal": "devil"},
	{"id": "lifesteal", "kind": "passive", "name": "Blood Jam", "cn": "吸血酱", "desc": "击杀回复半格红心", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil", "risk"], "deal": "devil"},
	{"id": "freeze", "kind": "passive", "name": "Ice Lolly", "cn": "冰棒", "desc": "概率冰冻敌人", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "lucky", "kind": "passive", "name": "Gold Clover", "cn": "黄金四叶草", "desc": "幸运 +1（更多掉落/商店折扣）", "weight": 4, "tier": "rare", "pools": ["treasure", "shop"], "stack": true},
	{"id": "thunder", "kind": "active", "name": "Thunder", "cn": "雷击", "desc": "主动·召唤闪电劈最近的敌人，雷暴套装件", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 3.0, "set": "storm"},
	{"id": "wings", "kind": "passive", "name": "Wings", "cn": "羽翼", "desc": "飞越泥沼，移速 +22", "weight": 6, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel", "stack": true},
	{"id": "glass", "kind": "passive", "name": "Glass Heart", "cn": "玻璃心", "desc": "红心容器 +2 颗，但红心受损时额外 +半格", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "deal_devil", "risk"], "deal": "devil"},
	{"id": "bounce", "kind": "passive", "name": "Bouncy Tear", "cn": "弹弹泪", "desc": "泪弹可在墙面弹射 3 次", "weight": 6, "tier": "rare", "pools": ["treasure", "shop", "boss"], "set": "sticky_family"},
	{"id": "farsight", "kind": "passive", "name": "Spyglass", "cn": "远视镜", "desc": "射程 +0.2，伤害 +0.3", "weight": 5, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil"], "deal": "devil", "stack": true},
	{"id": "sprout", "kind": "passive", "name": "Sprout", "cn": "双叶芽", "desc": "额外发射 1 发泪弹（多重射击 +1）", "weight": 5, "tier": "common", "pools": ["treasure", "shop"], "set": "sticky_family"},
	{"id": "blink", "kind": "active", "name": "Firefly Step", "cn": "流萤闪步", "desc": "主动·朝瞄准方向闪现并短暂无敌", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 4.0},
	{"id": "purify", "kind": "active", "name": "Tear Bell", "cn": "净泪铃", "desc": "主动·清除全场敌弹并获得 0.8 秒护盾", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "cooldown": 6.0, "deal": "angel"},
	{"id": "nova", "kind": "active", "name": "Stardust Nova", "cn": "星屑爆裂", "desc": "主动·引爆周围星屑，伤害并击退附近敌人", "weight": 2, "tier": "epic", "pools": ["treasure", "shop", "boss", "deal_devil", "risk"], "cooldown": 5.0, "deal": "devil"},
	{"id": "orbit", "kind": "passive", "name": "Orbit Ring", "cn": "星轨环", "desc": "2 颗星屑环绕自身，接触敌人造成伤害", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel", "risk"], "deal": "angel"},
	{"id": "souljar", "kind": "passive", "name": "Soul Jar", "cn": "拾魂罐", "desc": "每清空一个房间获得半格魂心（不超上限）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "deal": "angel"},
	{"id": "mint", "kind": "active", "name": "Mint Pot", "cn": "聚宝盆", "desc": "主动·每层首次使用获得 6 金币（单层限一次，不再无限刷钱）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "cooldown": 7.0, "deal": "angel"},
	{"id": "turret", "kind": "active", "name": "Bubble Turret", "cn": "泡塔", "desc": "主动·部署 6 秒自动瞄准的泡塔炮台", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil"], "cooldown": 8.0, "deal": "devil"},
	{"id": "lullaby", "kind": "active", "name": "Snow Bell", "cn": "安眠铃", "desc": "主动·冻结并减速全场敌人", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "cooldown": 6.0, "set": "froststar", "deal": "angel"},
	{"id": "snowbloom", "kind": "passive", "name": "Snow Bloom", "cn": "霜花", "desc": "冻结概率 +0.08，霜星套装件", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "set": "froststar", "deal": "angel", "stack": true},
	{"id": "luckycat", "kind": "passive", "name": "Lucky Cat", "cn": "招财猫", "desc": "幸运 +0.5，金币掉落概率 +0.08，贪吃鬼套装件", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "risk"], "set": "glutton", "stack": true},
	{"id": "magnet", "kind": "passive", "name": "Magnet", "cn": "磁石", "desc": "拾取范围 ×1.6，贪吃鬼套装件", "weight": 4, "tier": "common", "pools": ["treasure", "shop"], "set": "glutton", "stack": true},
	{"id": "soulshard", "kind": "passive", "name": "Soul Shard", "cn": "魂片", "desc": "受伤时获得 0.6 秒护盾，贪吃鬼套装件", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel", "risk"], "set": "glutton", "deal": "angel"},
	{"id": "knockback", "kind": "passive", "name": "Spring Glove", "cn": "弹簧拳套", "desc": "泪弹击退 +50%", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "battery", "kind": "passive", "name": "Clockwork Battery", "cn": "发条电池", "desc": "主动冷却时间 ×0.75，雷暴套装件", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "deal": "angel", "set": "storm", "stack": true},
	{"id": "guard", "kind": "passive", "name": "Guard Charm", "cn": "护身符", "desc": "进入新房间时获得 1.2 秒护盾", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "deal_angel", "risk"], "deal": "angel"},
	{"id": "spike", "kind": "passive", "name": "Thorn Mail", "cn": "尖刺甲", "desc": "受伤时反击周围敌人", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_devil", "risk"], "deal": "devil"},
	{"id": "coil", "kind": "passive", "name": "Chain Coil", "cn": "连锁线圈", "desc": "击杀时电击最近的一个敌人，雷暴套装件", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil", "risk"], "deal": "devil", "set": "storm"},
	{"id": "echo", "kind": "passive", "name": "Echo Bell", "cn": "回声铃", "desc": "泪弹命中时 25% 概率弹出一发 50% 伤害的回声泪弹", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "splash", "kind": "passive", "name": "Splash Orb", "cn": "溅射水珠", "desc": "泪弹命中时对 36 范围其他敌人造成 30% 伤害", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "ricochet", "kind": "passive", "name": "Marble", "cn": "弹珠", "desc": "泪弹每次弹射后伤害 +35%", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "bigtear", "kind": "passive", "name": "Big Tear", "cn": "大泪滴", "desc": "泪弹变大、伤害 +0.8，但射击间隔 ×1.15", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil"], "deal": "devil", "stack": true},
	{"id": "soulbloom", "kind": "passive", "name": "Soul Bloom", "cn": "魂花", "desc": "每清空 2 个房间获得半格魂心，魂织套装件", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel", "set": "soul_weave"},
	{"id": "soulprism", "kind": "passive", "name": "Soul Prism", "cn": "魂棱镜", "desc": "每拥有一整颗魂心，伤害 +4%（最多计 6 颗整心）；获得时获得 1 颗魂心；魂织套装件", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel", "set": "soul_weave", "stack": true},
	{"id": "soulcage", "kind": "passive", "name": "Soul Cage", "cn": "魂笼", "desc": "魂心上限 +2 颗；获得时获得 1 颗魂心；带魂心进新房间获得 0.5 秒护盾；魂织套装件", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel", "set": "soul_weave", "stack": true},
	{"id": "frenzy", "kind": "active", "name": "Chili Sauce", "cn": "辣椒酱", "desc": "主动·3 秒内射速翻倍、伤害 +25%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 8.0},
	{"id": "jackpot", "kind": "passive", "name": "Lucky Coin", "cn": "招财金币", "desc": "拾取金币时 15% 概率额外获得 2 金币", "weight": 4, "tier": "common", "pools": ["treasure", "shop", "risk"]},
	{"id": "moss", "kind": "passive", "name": "Moss Patch", "cn": "苔藓", "desc": "每清空 4 个房间回复半格红心", "weight": 4, "tier": "common", "pools": ["treasure", "shop"]},
	{"id": "slowfield", "kind": "passive", "name": "Frost Aura", "cn": "凝霜领域", "desc": "附近 64 范围内的敌人移速 -15%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "greedy", "kind": "passive", "name": "Greed Idol", "cn": "贪心偶像", "desc": "商店价格 -10%，金币掉落概率 +8%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_devil"], "deal": "devil"},
	# ---- P6 扩充：24 被动 + 8 主动（池 48→80）----
	{"id": "slingshot", "kind": "passive", "name": "Slingshot", "cn": "弹弓", "desc": "弹速 +90，射程 +0.12", "weight": 6, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "luckyboot", "kind": "passive", "name": "Lucky Boots", "cn": "幸运靴", "desc": "移动速度 +16，幸运 +0.6", "weight": 5, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "bandage", "kind": "passive", "name": "Bandage", "cn": "绷带", "desc": "每清空 2 个房间回复半格红心", "weight": 5, "tier": "common", "pools": ["treasure", "shop"]},
	{"id": "soulamber", "kind": "passive", "name": "Soul Amber", "cn": "魂珀", "desc": "魂心上限 +1 颗（2 半格）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel", "stack": true},
	{"id": "crit", "kind": "passive", "name": "Sharp Tooth", "cn": "锐牙", "desc": "暴击率 +15%（暴击造成 2 倍伤害）", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "claw", "kind": "passive", "name": "Iron Claw", "cn": "利爪", "desc": "暴击率 +10%，暴击倍率 +0.5", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "syrup", "kind": "passive", "name": "Syrup", "cn": "糖浆", "desc": "泪弹命中使敌人减速 0.8 秒", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "pepper", "kind": "passive", "name": "Chili Powder", "cn": "辣椒粉", "desc": "泪弹命中使敌人灼烧（3 秒内共 4 伤害）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil"], "deal": "devil"},
	{"id": "frostskin", "kind": "passive", "name": "Frost Skin", "cn": "霜肤", "desc": "冻结持续时间 +40%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop"], "stack": true},
	{"id": "blastpowder", "kind": "passive", "name": "Blast Powder", "cn": "火药桶", "desc": "炸弹伤害 +50%，炸弹爆炸半径 +20%", "weight": 4, "tier": "rare", "pools": ["treasure", "shop", "boss"], "set": "blast_expert", "stack": true},
	{"id": "keyring", "kind": "passive", "name": "Keyring", "cn": "钥匙串", "desc": "钥匙掉落概率 +8%（每击杀）", "weight": 5, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "scrapmetal", "kind": "passive", "name": "Scrap Metal", "cn": "废铁", "desc": "炸弹掉落概率 +10%（每击杀）", "weight": 5, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "meat", "kind": "passive", "name": "Jerky", "cn": "肉干", "desc": "红心掉落概率 +6%（每击杀）", "weight": 5, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "miser", "kind": "passive", "name": "Miser", "cn": "守财奴", "desc": "每持有 10 金币伤害 +0.12（最多 +1.2）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "risk"]},
	{"id": "berserk", "kind": "passive", "name": "Wounded Fury", "cn": "血怒", "desc": "红心未满时伤害 +25%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil", "risk"], "deal": "devil"},
	{"id": "focus", "kind": "passive", "name": "Focus Lens", "cn": "聚焦镜", "desc": "泪弹散布 ×0.45，射程 +0.15", "weight": 4, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "fan", "kind": "passive", "name": "Folding Fan", "cn": "折扇", "desc": "额外发射 1 发泪弹，散布 ×1.6", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "spikeball", "kind": "passive", "name": "Iron Ring", "cn": "铁环", "desc": "环绕星屑 +1 颗", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "boulder", "kind": "passive", "name": "Boulder", "cn": "巨石", "desc": "泪弹伤害 +0.7，体积 +2，击退 +30%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "magnetite", "kind": "passive", "name": "Magnetite", "cn": "磁石碎片", "desc": "拾取范围 ×1.4，金币掉落 +4%", "weight": 4, "tier": "common", "pools": ["treasure", "shop"], "stack": true},
	{"id": "leech", "kind": "passive", "name": "Leech", "cn": "水蛭", "desc": "击杀时 6% 概率回复半格魂心", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel"},
	{"id": "gilded", "kind": "passive", "name": "Gilded Tear", "cn": "镀金弹", "desc": "泪弹命中时 10% 概率掉 1 金币", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "risk"]},
	{"id": "capacitor", "kind": "passive", "name": "Capacitor", "cn": "电容器", "desc": "主动冷却时间 -18%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "stack": true},
	{"id": "aegis", "kind": "passive", "name": "Aegis Chip", "cn": "小块护盾", "desc": "进入新房间时获得 0.6 秒护盾", "weight": 4, "tier": "common", "pools": ["treasure", "shop", "deal_angel"], "deal": "angel"},
	{"id": "sprayfan", "kind": "active", "name": "Bog Fan", "cn": "泥扇", "desc": "主动·向四周喷出 8 发 60% 伤害的泥泪", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 5.0},
	{"id": "syrupspeed", "kind": "active", "name": "Swift Syrup", "cn": "疾风糖", "desc": "主动·3 秒内移速 +40%、射速 +35%", "weight": 3, "tier": "rare", "pools": ["treasure", "shop"], "cooldown": 8.0},
	{"id": "mudtrap", "kind": "active", "name": "Mire Trap", "cn": "泥沼陷阱", "desc": "主动·留下 4 秒泥沼领域，持续伤害并减速其中敌人", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 8.0},
	{"id": "holywater", "kind": "active", "name": "Holy Water", "cn": "圣水", "desc": "主动·回复半格红心并清除全部敌弹", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_angel"], "cooldown": 10.0, "deal": "angel"},
	{"id": "ironhide", "kind": "active", "name": "Iron Hide", "cn": "铁皮", "desc": "主动·获得 2 秒护盾并震退周围敌人", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"], "cooldown": 7.0},
	{"id": "goldmagnet", "kind": "active", "name": "Gold Bell", "cn": "招财铃", "desc": "主动·立刻收取当前房间的金币/钥匙/炸弹掉落", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "risk"], "cooldown": 12.0},
	{"id": "bombfruit", "kind": "active", "name": "Bomb Fruit", "cn": "炸弹果", "desc": "主动·在脚下引爆一枚不消耗库存的炸弹", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil"], "cooldown": 10.0, "deal": "devil", "set": "blast_expert"},
	{"id": "soulpact", "kind": "active", "name": "Soul Pact", "cn": "魂契", "desc": "主动·将 1 半格红心转为 2 半格魂心并获得 1 秒护盾", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "deal_angel"], "cooldown": 12.0, "deal": "angel"},
	# ---- P6.3 炸弹扩充：5 件爆破主题被动（85 件池）----
	{"id": "tossglove", "kind": "passive", "name": "Toss Glove", "cn": "抛投手套", "desc": "炸弹改为向瞄准方向投掷（最远 84px，撞墙/岩石停下），落点显示圆环", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "minerhelmet", "kind": "passive", "name": "Miner Helmet", "cn": "矿工帽", "desc": "炸弹炸开岩石时额外掉落资源（每块：35% 金币 / 8% 炸弹 / 6% 钥匙 / 5% 红心）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "risk"]},
	{"id": "thermite", "kind": "passive", "name": "Thermite", "cn": "热熔粉", "desc": "炸弹爆炸将范围内泥沼/冰面/熔岩变为普通地板，并留下 2.5 秒灼烧区（每秒 2 伤害）", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss"]},
	{"id": "shockfuse", "kind": "passive", "name": "Shock Fuse", "cn": "震荡引信", "desc": "炸弹爆炸眩晕敌人 1.2 秒（Boss 0.6 秒），打断蓄力/冲锋并清空小恶魔/精英护盾层", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil", "risk"], "deal": "devil"},
	{"id": "clusterfuse", "kind": "passive", "name": "Cluster Fuse", "cn": "集束雷管", "desc": "炸弹爆炸向四周射出 6 发破片泪弹（60% 单发伤害），并连锁引爆范围内其他炸弹", "weight": 3, "tier": "rare", "pools": ["treasure", "shop", "boss", "deal_devil"], "deal": "devil"},
]

const ACTIVE_COOLDOWN := {"mudspray": 4.0, "thunder": 3.0, "blink": 4.0, "purify": 6.0, "nova": 5.0,
	"mint": 7.0, "turret": 8.0, "lullaby": 6.0, "frenzy": 8.0, "potion": 6.0,
	"sprayfan": 5.0, "syrupspeed": 8.0, "mudtrap": 8.0, "holywater": 10.0,
	"ironhide": 7.0, "goldmagnet": 12.0, "bombfruit": 10.0, "soulpact": 12.0}
const POTION := {
	"id": "potion", "kind": "active", "name": "Milk", "cn": "药瓶",
	"desc": "主动·喝一口立刻回复 1 颗红心", "cooldown": 6.0, "weight": 0, "tier": "common",
}
## 池空显式降级：全部 36 件池道具都已获得后，后续池抽取改为补偿金币与炸弹。
const FALLBACK := {
	"id": "fallback", "kind": "consumable", "name": "Embers", "cn": "余烬",
	"desc": "全部池道具已获得：补偿 3 金币与 1 炸弹", "weight": 0, "tier": "common",
}

static func all_ids() -> Array:
	var out: Array = []
	for d in DEFS:
		out.append(d["id"])
	return out

static func active_ids() -> Array:
	var out: Array = []
	for d in DEFS:
		if String(d["kind"]) == "active":
			out.append(d["id"])
	return out

static func by_id(id: String) -> Dictionary:
	if id == "potion":
		return POTION
	if id == "fallback":
		return FALLBACK
	for d in DEFS:
		if d["id"] == id:
			return d
	return DEFS[0]

static func has_id(id: String) -> bool:
	if id == "potion" or id == "fallback":
		return true
	for d in DEFS:
		if d["id"] == id:
			return true
	return false
