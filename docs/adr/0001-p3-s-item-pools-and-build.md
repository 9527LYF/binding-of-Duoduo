# ADR 0001：P3-S 道具权重池、BuildResolver 与套装

- 状态：Accepted（2026-12-22，P3-S 落地）
- 关联：`game/data/items.gd`、`game/data/item_pools.gd`、`game/data/sets.gd`、`game/data/synergies.gd`、`game/systems/build_resolver.gd`、`game/systems/item_effects.gd`、`game/systems/economy.gd`
- 规则版本：`ruleset-p3-2`（相对 `ruleset-p1-2` 为规则变更，已重录 `qa/replay/example-replay-v2.json`）

## 背景

P1/P2 的 `GameState.roll_item()` 是原型逆序发牌（`avail[avail.size() - 1]`，池空回退 `dmg`），18 件道具的权重与品质栏位不生效（BUG-0004）。旧 `Synergies.check()` 在拾取瞬间直接改写玩家属性，容易产生顺序依赖/重复叠加；也没有套装和真正的池/消耗品。

## 决策

1. **24 件池道具**：原 18 件迁移 + 3 主动（`blink/purify/nova`）+ 3 被动（`sprout/orbit/souljar`）；角色专属药瓶 `potion` 不进池、不占道具数；只有全部 24 件池道具均已获得后才降级为 `Items.FALLBACK`（余烬：+3 金币 +1 炸弹），不再冒充道具（`ruleset-p3-2` 修订：抽取时不消耗，真正获得时由 `GameState.mark_item_used` 标记 `_used`；恶魔/风险等小池先用完时借用全部未用道具通用池，避免其它来源把子池挤空而提前出现余烬）。
2. **5 个主池**：`treasure`（基座/宝箱/隐藏箱）、`shop`、`boss`（Boss 奖励箱）、`deal`（子池 `deal_devil` / `deal_angel`）、`risk`（挑战房/风险奖励）。每件道具用 `pools` 声明所属池；`ItemPools.ALIASES` 把旧 `where`（`item/chest/treasure/boss/shop/risk/deal_devil/deal_angel`）映射到池。
3. **权重轮盘**：单件权重 = 池内品质权重（`tierWeights[pool][tier]`）× 道具基础权重 `weight`；`ItemPools.weighted_index(pool, candidates, r)` 为纯函数，`GameState.roll_item(where, exclude)` 只消费 `Rng` 的 `loot` 流；抽取时不改 `_used`，同一批商店/交易报价用 `exclude` 去重；真正获得时 `ItemEffects.apply_item` 调 `mark_item_used` 置 `_used=true`（全局不放回）；子池无未用成员时先回退全体未用道具，全部 24 件均已获得才 `poolExhausted += 1` 并返回余烬（`ruleset-p3-2`）。
4. **BuildResolver 为唯一派生计算点**：
   - 玩家持有只读集合 `owned`；`base` 保存角色基础属性；`BuildResolver.resolve(p)` 以固定字典序重算 `damage/shotSpeed/fireCd/moveSpeed/range/multishot/homing/pierce/explosive/lifesteal/freezeChance/luck/fly/glass/bounce/synDmgMult/synHeal/synBounces/orbitCount/setSticky`，并写入 `p["synergies"]`（16 组）与 `p["sets"]`。
   - 数值与旧 18 件对照：`dmg +1.2`、`speed +22`、`rate fireCd×0.75`、`range +0.25`、`freeze +0.16`、`wings fly+22`、`farsight range+0.2/damage+0.3` 等保持原值；协同 `shred`（穿透+20% 伤害）、`glasscannon`（伤害×1.5）、`overclock`（射速×0.8/弹速×1.2/移速+10）、`volley`（至少 5 向、弹射 +2）、`frostbite`（冰冻 +0.2，冻结目标增伤 35%）保持旧行为（由单测 `P3-SYN-02` 对照）。
   - `heartup/glass` 的红心容器收益、主动切换与冷却仍是有状态数据，不进 `resolve`；重复拾取同一被动为幂等。
5. **16 组协同**：原 8 组 + 8 组新增（`zephyr/clarity/supernova/twinorbit/soulbond/shardstorm/thornheart/gale`）；行为化协同通过 hook 或投射物/主动路径实现（如 `supernova` 让星爆后 2 秒射速翻倍并 +1 泪弹；`shardstorm` 把清除的敌弹最多 6 发化为追踪泪弹）。
6. **1 个三件套「黏黏家族」**：套件 `mudspray + bounce + sprout`（均计入 24 件）；集齐后泪弹弹射 +1、伤害 +15%，击杀时对 48 像素内敌人施加 1 秒减速（`on_kill` 的 `set:sticky_family` handler）。
7. **Hook 调度**：`BuildResolver.HOOKS` 含 `on_run_start/on_room_enter/on_shoot/on_hit_enemy/on_kill/on_hurt/on_pickup/on_price/on_room_clear`；`dispatch()` 按固定键序对 owned / synergies / sets 执行 handler；每次调度消耗预算（`MAX_CHAIN_PER_TICK = 24` 每逻辑 tick），递归深度上限 2，超限只累加 `GameState.chainBudgetHits` 不崩溃。当前已落地的 handler：`on_kill`（吸血/拾魂罐/黏黏家族）、`on_room_clear`（拾魂罐）、`on_room_enter`（魂之契约护盾）、`on_hurt`（荆棘之心反击）；其余 hook 已接线但 P3-S 无默认 handler。
8. **主动道具**：`blink`（56px 内碰撞安全步进闪现 + 0.5s 无敌）、`purify`（清全场敌弹 + 0.8s 护盾）、`nova`（96px 范围伤害/击退 + 星屑）；协同 `zephyr`（闪现后 1.2s 移速 ×1.4 并范围伤害）、`clarity`（净化回 1 半魂心、护盾 +0.5s）。`orbit` 环绕星屑位置由玩家逻辑字段 `orbitAngle` 推导（训练/快照/回放一致，绘制层不自转）。

## 不变量与验证

- `INV-POOL`：24 件 `id` 唯一；每件至少属 1 合法池；`deal_devil`/`deal_angel`/`risk` 非空；权重归一和为 1；Boss 池不含 `common`；未获得不消耗、子池空借用全局未用池、仅全部获得后余烬。
- `BUILD-*`：同 `owned` 集合不同拾取顺序派生值完全一致；重复拾取幂等；每 tick 调度预算与深度封顶。
- 旧回放/旧规则版本被 `replay.gd` 以退出码 3 拒绝（`ruleset-p3-2`）；快照/摘要版本升至 `snapshot-v2` / `digest-v2`。
- 运行时测试：`game/qa_tests/qa_test_runner.gd` 的 `unit` 套件 `P3-POOL-* / P3-SYN-* / P3-SET-* / P3-BUILD-* / P3-HOOK-*`；静态守卫见 `qa/tools/config-guards.mjs` P3 段。

## 未覆盖 / 后续

- P3-S 仅 24 件/16 协同/1 套装；36 件/24 协同/3 套装属 P3-B，会复用同一池/解析器框架并在 ADR 0005 记录。
- 新协同中部分仍以数值/简单行为为主，`on_shoot/on_hit_enemy/on_pickup/on_price` 暂无 handler；不是“每个 hook 都有道具”。
- `on_room_enter` 的护盾等提示仅有表现层音效/圆环，无语音或额外 UI。
