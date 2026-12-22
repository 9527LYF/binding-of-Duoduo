# ADR 0009：P3-L 加厚（糖糖 / 宝库房 / 雷暴 / 凶暴）

- 日期：2026-12-23
- 状态：已接受并实现
- 关联：`docs/item-catalog.md`、`docs/determinism.md` §16、`docs/qa/quality-report.md` §14

## 背景

P3-L 原规划为可选加厚项；本轮用户要求实施，但明确去掉深层模式和 AI 失败分诊。因此本次只做可验证的玩法内容：第 4 隐藏角色、宝库房、额外套装 + 房间词缀。

## 决策

1. **隐藏角色 `tangtang`（糖糖）**：小男孩；2 颗红心容器、伤害 2.0、射速 0.50s、移速 162；专属被动 `bond_candy`「糖纸护符」（进入新房间 0.8 秒护盾，移速 +12）；怒气「糖潮回响」（清空敌弹、短暂无敌、伤害并减速 3 秒）。通关任意结局（`wins >= 1`）后由 `MetaStore` 解锁。标题选角只循环已解锁角色；`Daily.character_for` 只用 3 个基础角色，避免每日挑战因隐藏解锁而漂移。
2. **宝库房 `vault`**：`RoomRules.VAULT_MIN_FLOOR=2`、`VAULT_CHANCE=0.25`，每层至多 1 间，只从 off-main 死路候选生成；进入时消耗 1 把钥匙并写 `vaultPaid=true`，首次发 `boss` 池 + `risk` 池各 1 个基座，重入不再收费或发奖；无钥匙时 `_check_room_transition` 拒绝并提示。
3. **雷暴套装 `storm`**：`thunder` + `coil` + `battery`；`setStorm` 使雷击额外命中 1 个敌人、连锁线圈额外电击 1 个目标。只通过既有 `Sets`/`BuildResolver` 框架实现。
4. **凶暴词缀 `fierce`**：`RoomAffixes` 新增第 7 个词缀，min_floor=2、weight=0.8，敌人伤害 +1；只通过既有 `RoomAffixes` 框架实现。

## 数据与版本影响

- `snapshot-v5` / `digest-v5` / `replay-v5`：`Digest.ROOM_KEYS` 新增 `vaultPaid`；`runConfig` 结构未变；旧 `ruleset-p3-5`/v4 回放由 `Replay.validate` 返回 code 3。
- 宝库生成消费 `generation` RNG，旧种子楼层布局不再保证与 v0.5.0 一致；版本升级已声明。
- 角色资产：新增 `heroTangtang`/`heroTangtangF` 共 12 帧；`qa:hero-art` 48/48、`qa:sprites` 246 张/27 组。

## 验证与边界

- 运行时新增 `P3L-CHARACTER-01/02`、`P3L-VAULT-01/02`、`P3L-SET-01`、`P3L-AFFIX-01`；prop 500 种子×6 层审计通过；`qa:bridge` 13/13；示例回放 v5 PASS。
- 本轮明确不做深层/无尽模式、AI 失败分诊、真人试玩、平衡评审与 p3-sweep/p3-balance 重跑；v0.5.0 报告只保留为历史 Bot 样本。
