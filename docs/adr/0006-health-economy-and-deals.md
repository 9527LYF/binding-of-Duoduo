# ADR 0006：P3-C 生命、经济与交易完整化

- 状态：已采纳（v0.5.0 / `ruleset-p3-5` / `content-p3-4`）
- 范围：半心模型之上的 P3-C 补全；P3-B 构筑扩展见 ADR 0008，P3-D 见 ADR 0007

## 决策

### 天使 / 恶魔交易

- `data/deals.gd` 提供纯函数 `angel_chance(devil_taken, skipped)`：`0.5 + 0.2 × skipped`，封顶 `0.9`；本局买过任意恶魔交易后为 `0`。`roll_type` 只消费 `Rng` 的 `generation` 流。
- 每层 `GameState.start_floor()` 在生成楼层后，为 `deal` 房掷一次类型并写入 `dealType`（`angel` / `devil`）；`ShopSystem.populate_deal` 按类型从 `deal_angel` 或 `deal_devil` 子池取 2 个报价。
- 恶魔：可买多件；每件支付红心容器且至少保留 1 颗（`floorDealBought`、`devilDealsTaken`）。天使：免费二选一，选中后两个报价都标记 `bought`，`dealPicked=true`、`floorDealBought=true`、`angelDealsTaken++`，同 tick 不可再选。
- 离层：`goto_next_floor()` 在 `not floorDealBought and not Modifiers.flag("dealsDisabled")` 时递增 `dealsSkipped`；`notrade` 挑战的 `dealsDisabled` 会阻止 `Combat.activate_boss_exit` 解除交易房 `sealed`。清空与重开由 `new_run` 重置。

### 炸弹破岩与隐藏门

- `Combat.explode_bomb` 在半径内调用 `DungeonGenerator.clear_rocks`：只把 `G_ROCK → G_FLOOR`，不动墙、门、其它实体、不越界。
- `DungeonGenerator.open_secret_if_bomb(room, bx, by)` 读取 P3-A 的 `world.secretCandidate`：仅当爆点位于 `fromCell` 中心命中半径内，才同时写 `from` 房 `dir` 门、`to` 房 `toDir` 门、双向门格与 `hiddenFromMap=false`，并置 `world.secretOpened=true`；重入返回 `false`（幂等），非候选方向不生效。

### 诅咒 / 牺牲房支付

- 两者都复用 `Economy.pay_half_heart(p)`（先魂心、后红心余量，不足返回 false 且不扣）。
- 诅咒房首次进入（`_enter_room`）支付 1 半心后置 `cursePaid=true` 并 `Rooms.grant_curse_rewards(room)`：1 个 `risk` 池基座 + 1 个上锁 `risk` 池箱（`curseRewardGranted` 防重）；生命不足时 `_check_room_transition` 阻止进入。
- 牺牲房 `Rooms.try_sacrifice` 每层最多 4 档，每档 1 半心：+8 金币 → 魂心 +2 半格 → `risk` 池道具 → 大奖（+1 颗红心容器、魂心 +4 半格、+20 金币）。满档或生命不足只提示、不扣血、不推进档位；档位/`claimed` 写入房间状态。

## 快照 / 回放与兼容

- `snapshot-v4` 房间字段新增 `dealPicked`、`curseRewardGranted`、`secretOpened`（world），`run` 新增 `dealsSkipped`、`angelDealsTaken`、`floorDealBought`、`ending`；`digest-v4` 与 `replay-v4` 同步。
- `replay-v4` 头部新增可选 `dailyDate`；`ruleset-p3-5` 之前的旧回放由 `Replay.validate` 以退出码 3 拒绝，不尝试迁移旧规则摘要。

## 证据与限制

- 运行时断言：`P3C-DEAL-01`（概率/二选一/跳过）、`P3C-BOMB-01`（清岩/双向隐藏门/幂等）、`P3C-SACRIFICE-01`（4 档/不足拒绝/满档拒绝）、`P3C-CURSE-01`（奖励容器）；`P3-DIGEST-01` 覆盖新快照字段。
- 未新增独立的“进入诅咒房扣半心”场景断言：支付调用由静态守卫与 `_enter_room` 代码路径检查，奖励函数由 unit 覆盖；该完整浏览器 E2E 未在本轮执行，限制已写入质量报告。
