# ADR 0008：P3-B 36 件道具、24 协同与 3 套装

- 状态：已采纳（v0.5.0 / `ruleset-p3-5` / `content-p3-4`）
- 关联：P3-S 的池/构筑/半心基线见 ADR 0001、0002；本 ADR 只记录 P3-B 的扩展决定

## 决策

- 在 P3-S 24 件池道具（5 主动 + 19 被动）基础上补 **12 件**：3 主动（`mint` 聚宝盆、`turret` 泡塔、`lullaby` 安眠铃）+ 9 被动（`snowbloom`、`luckycat`、`magnet`、`soulshard`、`knockback`、`battery`、`guard`、`spike`、`coil`），总数 **36 件、池内主动 8 件**；所有新道具都有数据表字段、池成员、14×14 基线图标与 HD 重画覆盖（基线/HD 各 234 键）。
- 协同从 16 扩到 **24 组**：`snowstorm`、`stormchain`、`goldrush`、`bulwark`、`thornburst`、`turretlink`、`mint_charge`、`frostsoul`。所有 `need` 均为池内合法 ID，`P3-SYN-01` 逐组仅凭 owned 激活；旧 16 组行为对照由 `P3-SYN-02` 保留。
- 套装从 1 扩到 **3 套**（每套 3 件，共 9 个唯一套件）：`sticky_family`（mudspray+bounce+sprout）、`froststar`（lullaby+snowbloom+freeze）、`glutton`（luckycat+magnet+soulshard）；`BuildResolver.resolve` 写 `sets`，`setFroststar/setGlutton` 标志驱动对应效果；`P3-SET-01` 覆盖未齐/集齐/幂等/移件关闭。
- 新道具效果走既有 `BuildResolver` 派生字段与 9 类 hook，不新增一次性分支：`kbMul/activeCdMul/pickupRadiusMul/coinDropBonus/startBounces/setFroststar/setGlutton` 等；主动效果在 `ItemEffects.use_active`，炮台 `tick_turret`；霜爆/连锁闪电/尖刺反击等以 `_chain_lightning`、`_frost_explosion`、`_spike_burst` 复用。所有随机调用显式命名流，未新增直接 `Input` 或系统随机。
- 角色初始物：朵朵 `bond_flower`（弹射 +1、移速 +8）、蓝豆 `bond_horn`（击退 +50%、伤害 +0.2），由 `Characters.DEFS.startPassive` 写入 `owned` 并参与 `BuildResolver`；卷卷保留 `potion`。三者不进池、不可抽到。

## 资产与守卫

- `qa/tools/icon_art.mjs` 为 12 件新道具提供绘制函数；`extend_item_icons` 生成基线、`redraw_icons`/`refine_sprites` 生成 HD。`qa:sprites` 234 张、25 组×6 帧通过；`qa:hero-art` PASS。
- 配置守卫：道具 36 且 id 唯一、池成员/权重/引用、36/8 主动、24 协同、3 套 9 件不重复、图标键全覆盖、版本 v4 等，共 135 项。

## 证据与限制

- `P3B-ITEMS-01`（数量/套装/角色初始被动/护身符）、`P3B-ACTIVE-01`（聚宝盆+发条电池、泡塔、安眠铃）、`P3-POOL-*`、`P3-SYN-*`、`P3-SET-01`、`P3-HOOK-01`、`P3-HP-*`。
- 新协同/新被动的部分行为分支只在组合断言中触发，没有逐件独立场景断言（例如 stormchain/thornburst/turretlink/frostsoul 的完整战斗流程）；已在 `docs/item-catalog.md` 与质量报告中标注，不声称每件都有独立行为测试。
- 初始被动与部分新被动让测试模式满配 DPS 提高；BOSS-07 的测试 Boss 在测试内单独放大血量以保持预警阶段可观测（不影响正式数值）。
