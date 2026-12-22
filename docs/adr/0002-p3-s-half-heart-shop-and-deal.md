# ADR 0002：P3-S 半心整数模型、3 格商店、安全宝藏/挑战房与恶魔交易房

- 状态：Accepted（2026-12-22，P3-S 落地）
- 关联：`game/systems/economy.gd`、`game/systems/shop_system.gd`、`game/data/consumables.gd`、`game/data/room_rules.gd`、`game/systems/dungeon_generator.gd`、`game/scenes/main.gd`、`game/scenes/entities/pickups.gd`、`game/scenes/entities/combat.gd`、`game/systems/digest.gd`
- 规则版本：`ruleset-p3-2`；快照/摘要/回放：`snapshot-v2` / `digest-v2` / `replay-v2`

## 1. 半心整数模型

- **决策**：玩家血量字段改为 `redContainers`（红心容器上限，半格单位）、`redHp`（当前红心，半格）、`soulHp`（当前魂心，半格）；1 颗整心 = 2 半格。角色表仍保留 `maxHearts`（整心，用于标题/选角显示）；`GameState.make_player()` 转成 `redContainers = maxHearts * 2`、`redHp = redContainers`、`soulHp = 0`。`Config.MAX_RED_HALF = 24`（12 颗整心）、`Config.SOUL_CAP_HALF = 12`（6 颗魂心）。
- **伤害**：`Combat.hurt_player(dmg_half)` 的入参为整数半格；敌人基础接触/弹幕 `dmg = 1`（半格）；精英 +1 半格；`glass` 玻璃心每次额外 +1 半格；`Economy.hurt_player_half()` 先扣 `soulHp` 再扣 `redHp`，红心降至 0 判死（`dead=true`）。无敌帧/护盾/受伤后 2 秒无敌沿用旧逻辑（护盾整体挡下一次伤害）。
- **回复/拾取**：`Combat.kill_enemy` 的吸血改为 hook（`Economy.heal_red_half`）；`ItemEffects` 的药水回复 2 半格（1 整心），满红心不消耗；红心掉落只回 `redHp`（+2 半格至上限），红心已满时留在地上不消耗；魂心掉落只回 `soulHp`（+2 半格至 `SOUL_CAP_HALF`），满值不消耗；`heartup` +2 半格容器并回 2 半格，`glass` +4 半格容器并回 4 半格（同时设置玻璃心易伤）。Boss 死亡额外掉落 1 颗魂心（`kind="soul"`）。
- **支付函数**：`Economy.pay_half_heart()`（优先魂心、其次红心余量，不足返回 false 不变更；为 P3-C 诅咒/牺牲房预留）；`Economy.pay_containers(p, n)` 扣除 `2n` 半格容器并保证支付后至少保留 1 颗红心容器（`redContainers >= 2`），`redHp` clamp 到新上限，不额外回血。
- **UI**：HUD 心形按容器槽位自适应缩放，支持半心（左右半张 `heartFull` 贴图裁剪）；魂心以蓝色半心槽位接在红心后，容量变化时整体缩放仍收入 372px 面板。低血屏边脉冲阈值 `redHp + soulHp <= 2`。
- **属性**：`INV-STATE`（prop 套件）校验 `2 <= redContainers <= 24`、`0 <= redHp <= redContainers`、`0 <= soulHp <= 12`；旧 `hearts/maxHearts` 字段不再存在于玩家字典（HUD/机器人/QA Bridge 只读新字段；Bridge 兼容输出 `hp/maxHp` 整心换算与半格字段）。

## 2. 商店 3 格与折扣

- `ShopSystem.populate_shop(room, player)` 在商店房首次进入时一次生成 3 格：2 件 `shop` 池道具 + 1 件消耗品（`Consumables.SHOP_IDS` 中由 `Rng` 的 `loot` 流选取）。
- 基础价：道具按品质 `common 12 / rare 18 / epic 26`；消耗品 `cons_heart 6 / cons_soul 9 / cons_key 5 / cons_bomb 4`。
- 唯一价格函数 `Economy.shop_price(base, luck, coupon)`：`max(1, round(base * (1 - clamp(luck * 0.04 + coupon, 0, 0.35))))`；`coupon` 预留给后续 hook（`BuildResolver.price_coupon` 当前返回 0）。每格库存/价格/`bought` 在生成时写入房间字典并进入快照；UI 直接画 `it["price"]`，购买也扣同一字段，不二次计算；重进商店不重 roll。
- 购买（`PickupSystem.try_buy_shop_item`）：金币不足、已售、消耗品已满时只提示不扣费；成功后扣费/标记已售/生效（道具走 `ItemEffects.apply_item`，消耗品走 `Economy.apply_consumable`）；`EventBus.shop_purchased` 保留。
- 消耗品：红心果 +2 半格红心（红心满拒绝）、魂心露 +2 半格魂心（魂心满拒绝）、钥匙 +1、炸弹 +1；不进道具持有数/道具池。

## 3. 房间规则（`data/room_rules.gd` + `dungeon_generator.gd`）

- **生成修复**：`gen_floor` 先完成普通房与 40% 追加分支房，再统一取 `all_rooms`，类型分配/装饰/词缀全部覆盖分支房（修复 BUG-0005）。目标房数 `6+floor`（上限 13，迷宫诅咒 +2）。
- **安全宝藏房**：每层固定 1 间 `treasure`；`decorate_room` 不再预放宝箱/道具（生成阶段不 `roll_item`），首次进入时只生成 1 个基座道具（`treasure` 池）+ 1 个上锁箱，无敌人、不锁门。
- **挑战房**：二层（旧 3 层口径的第 2 层）起每层 1 间 `challenge`；进入时 `RoomRules.init_challenge` 掷出奖励（`risk` 池）并刷第 1 波（`CHALLENGE_WAVES = 2`，第 1 波 2 只、第 2 波 3 只且首只可能精英）；门保持锁定。每波清空后 `Combat.check_room_clear` 调 `RoomRules.advance_wave_or_finish`：未结束则 `wave+1`、`betweenT=0.35`（`RoomRules.tick_between` 倒计时后刷下一波），期间 `Combat.room_cleared()` 返回 false、`_update_world` 的保险解锁跳过 pending；最终波清空后 `done=true`，在房间中央放奖励基座并正常清房解锁。波次/奖励/是否已发奖全部进快照。
- **恶魔交易房**：Boss 房旁挂 1 间 `deal` 房（`sealed=true`，只与 Boss 房连通），不参与最远距离与词缀；Boss 清场 `Combat.activate_boss_exit` 将其 `sealed=false` 并提示。首次进入时 `ShopSystem.populate_deal` 从 `deal_devil` 子池抽 2 件报价（1–2 颗红心容器，奇物/史诗为 2）；`PickupSystem.try_buy_deal` 用 `Economy.pay_containers`，容器不足拒绝且不扣费、不变更；买入标记 `bought`、`GameState.devilDealsTaken += 1` 并进快照。P3-S 固定为恶魔房；天使房与概率状态机属 P3-C。
- **隐藏房**：沿用现有“相邻房揭示”逻辑（`_reveal_secret_neighbors`）；爆破隐藏门/诅咒/牺牲房完整行为属 P3-C。

## 4. Boss 新招式数据表

- 新增 `game/data/bosses.gd`（`BossPatterns`）：为 3 个 Boss 各定义 3 个招式（含原行为的数据表化 + 1 个新招式）：`boss` 新 `mire`（泥沼漩涡：2 圈慢速弹幕，冷却 2.4–3.2s）、`boss2` 新 `shards`（冰晶散射：0.45s 预警后 5/7 发快速扇射，二阶段追加 8 向环）、`boss3` 新 `pulse`（熔核脉冲：0.5s 预警后 14/18 发环射）；权重、冷却、预警时长、弹数/弹速/弹种全部在数据表，`pick()` 只消费 `combat` 流，`cooldown()` 二阶段 ×0.82。
- 保留原核心/破核/虚弱/重建与 50% 阶段切换；`_update_boss_telegraph` 为 `mire/shards/pulse` 输出 circle 预警。P2 的 `boss` 流程场景在规则版本升级后重跑通过（见质量报告）。

## 4.1 后续体验修订（ruleset-p3-2，2026-12-22）

- 掉落到墙内/岩石旁的金币、钥匙、炸弹、红心/魂心、脱落主动与精英/Boss 宝箱拾不到：`DungeonGenerator.safe_point(room, x, y, 24)` 将落点收进房间内圈（24px 边距）并在实心格上按固定 8px 环搜索最近可站立点；`Combat.spawn_pickup` / `spawn_draw` 统一走该收拢，`GameState.drop_active`、精英/Boss 宝箱同样处理。纯确定性，不消费随机数。
- 道具描述浮窗扩展到基座道具与脱落的主动道具（56px 内出现；自动拾取类显示「基座道具 / 走近自动拾取」）；商店/交易房维持原触发与底部「E 购买 / E 交易」提示。
- `ruleset-p3-2`：池抽取改为获得时才消耗（`mark_item_used`）、小池空先借用全局未用池、只有全部 24 件池道具均获得后池空才给余烬（+3 金币 +1 炸弹）；余烬说明改为「全部池道具已获得：补偿 3 金币与 1 炸弹」。

## 5. 快照 / 摘要 / 回放

- `SNAPSHOT_VERSION = snapshot-v2`、`DIGEST_VERSION = digest-v2`、`Replay.Schema = replay-v2`；回放头仍固化 `seed/character/contracts/challenge/modifiers/unlockSetHash/settings`（契约/挑战/修正器非空仍报错，等待 P3-D）。
- `run` 新增 `devilDealsTaken/poolExhausted/chainBudgetHits`；`player` 新增半心字段与 `sets/orbitCount/orbitAngle/orbitCd/novaHasteT/speedBoostT/setSticky`；房间新增 `sealed/challenge/dealType/dealOffers/cursePaid/sacrifice`（`dealOffers` 为按 id 排序的列表）。
- 旧 `qa/replay/example-replay-v1.json` / `replay-v1.schema.json` 已替换为 `qa/replay/example-replay-v2.json` / `replay-v2.schema.json`；`ruleset-p1-2` 等旧版本回放由 `replay.gd` 以退出码 3 拒绝。

## 未覆盖 / 后续

- 6 层 3 章、36 道具/24 协同/3 套装、天使房/概率状态机、隐藏门爆破、诅咒/牺牲房支付、红心容器上限调整、3 结局、挑战/契约/每日/种子码/历史/档案/解锁与 `ExplorerBot` 尚未实现（P3-A～D）。
- 人耳听感/真人盲测/真机仍无法自动验证；`docs/qa/balance-report.md` 当前仅为 P3-S 小样本冒烟数据，不是难度/通关率结论。
