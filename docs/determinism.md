# 确定性现状审计（P0 草稿）

> 审计日期：2026-12-21。**当前尚未完成确定性改造**（属 P1）；本文只记录 P0 基线中与「同种子 / 同输入 / 同结果」相关的真实现状与风险，所有「目标」条目均为计划，不是已实现能力。

## 1. 结论速览

| 维度 | 当前现状 | 确定性结论 |
|---|---|---|
| 逻辑随机源 | 双轨：`Rng.rand()`（mulberry32，种子可控）+ `Rng.math_random()`（委托引擎原生 `RandomNumberGenerator`）；21 处 `math_random()` 调用中 **11 处影响玩法** | ❌ 同种子不可复现 |
| 开局种子 | `GameState.new_run()` 用 `Rng.math_random()` 生成并 `Rng.seed_run(seed)`；种子未显示在界面，也未写入任何回放/摘要 | ❌ 无法事后知道本局种子 |
| 输入来源 | `Input.is_action_pressed / is_action_just_pressed` 共 30 处（`player.gd` 11、`main.gd` 19），直接读取引擎单例 | ❌ 无头/回放无法注入输入 |
| 主循环 | `main.gd` 的 `_process(delta)` 直接 `step(clampf(delta, 1/240, 1/20))`，随渲染帧推进；无固定 tick 累积器 | ❌ 跨帧率不一致 |
| 时间/时钟依赖 | 全仓 `Time.`、`Time.get_ticks_msec`、`OS.get_ticks` 扫描结果为 0；玩法只用累积 `dt` 计时器 | ✅ 未发现墙钟依赖 |
| 状态摘要 / 回放 | 无规范化状态序列化、无 checkpoint/摘要、无回放格式、无无头批量仿真 CLI、无失败现场包 | ❌ 未实现 |
| 道具发牌 | `GameState.roll_item()` 忽略入参，按 `items` 列表逆序取未用项；池空恒返回 `dmg` | ⚠️ 确定但非设计意图（P3 改造） |
| 地牢生成 | `dungeon_generator.gd` 通过 `Rng.chance/pick/irnd` 等种子流随机（见下方注意点） | ⚠️ 依赖 Rng 种子状态；`gen_floor` 多次调用摘要一致性**未测** |

扫描方式：对 `game/` 下 26 个 `.gd` 文件做正则统计（`\bInput\.`、`Rng\.math_random\(`、`RandomNumberGenerator`、`\brandf\(`、`\brandi\(`、`Time\.`、`OS\.get_ticks`）。结果可随代码变化，复测时请重新统计并更新本文。

## 2. 随机源审计

### 2.1 双轨实现（`game/autoload/rng.gd`）

- `_native := RandomNumberGenerator.new()`，`_ready()` 中调用 `_native.randomize()`（1 处 `RandomNumberGenerator`）。
- `seed_run(s)` 写入 mulberry32 状态并置 `_seeded = true`；`rand()` 在 `_seeded` 为真时走 mulberry32，否则返回 `_native.randf()`。
- `math_random()` **直接返回 `_native.randf()`**，完全绕开 mulberry32 种子流。
- `frnd / rnd / irnd / pick / chance` 均经 `rand()`，属于种子流；`randf(` 仅出现在 `rng.gd` 内部（2 处），业务代码未直接调用引擎 `randf`/`randi`。

### 2.2 `Rng.math_random()` 调用点（21 处）

| 文件 | 行号 | 调用上下文 | 分类 |
|---|---|---|---|
| `autoload/audio_director.gd` | 69 | 噪声波形随机 | 表现/音频 |
| `autoload/game_state.gd` | 77 | `seed = int(Rng.math_random() * 0xFFFFFF)` | **玩法：开局种子** |
| `autoload/game_state.gd` | 258–259 | 震屏随机偏移（2 处） | 表现/音频 |
| `scenes/entities/enemy.gd` | 25 | 敌人初始化动画相位 `"t"`（写入实体字典，影响实体初始状态） | **玩法**（实体状态） |
| `scenes/entities/enemy.gd` | 278 | 蜘蛛敌人冲刺随机方向 `Rng.math_random() * TAU` | **玩法** |
| `scenes/entities/enemy.gd` | 423 | Boss 招式选择 `roll`（windup / summon / …） | **玩法** |
| `scenes/entities/pickups.gd` | 73 | 开箱 60/40 判定 `roll`（上锁箱） | **玩法** |
| `scenes/entities/pickups.gd` | 79 | 上锁箱金币数 `6 + rand*6 + luck*2` | **玩法** |
| `scenes/entities/pickups.gd` | 85 | 普通箱金币数 `2 + rand*4 + luck` | **玩法** |
| `scenes/fx/effects.gd` | 28, 29, 35, 36, 42, 43, 55 | 粒子方向/速度（7 处） | 表现/音频 |
| `systems/combat.gd` | 45 | 冰冻概率判定 | **玩法** |
| `systems/combat.gd` | 144 | Boss 死亡金币数 `16 + rand*10` | **玩法**（掉落数量） |
| `systems/combat.gd` | 147 | Boss 金币散布半径 `18 + rand*24` | **玩法**（掉落位置） |
| `systems/combat.gd` | 202 | 炸弹金币数 `2 + rand*4` | **玩法** |

合计 **21 处调用**：玩法相关 11 处（`game_state.gd:77`、`enemy.gd:25/278/423`、`pickups.gd:73/79/85`、`combat.gd:45/144/147/202`），表现/音频 10 处（`audio_director.gd:69`、`game_state.gd:258–259`、`effects.gd` 7 处）。（`rng.gd` 内另有 3 处 `math_random` 文本：函数定义与两行注释，不计入调用。）

### 2.3 风险

- 同样的种子与操作两次运行，开箱/冰冻/Boss 掉落/弹幕角度/开局种子都可能不同；`seed` 本身来自原生 RNG，「重放同一种子」目前只能靠外部记录 `seed` 值并手动 `Rng.seed_run`，但玩法中仍有 11 处 `math_random()` 逃逸，结果仍不一致。
- `Rng.chance/frnd` 等种子流调用与 `math_random()` 共用引擎内部时间无直接关系，但两者对同一逻辑序列的消费顺序尚未被任何测试锁定。

## 3. 输入审计

| 文件 | `Input.` 次数 | 主要位置 |
|---|---|---|
| `game/scenes/entities/player.gd` | 11 | `update()` 中 `use_active`、`place_bomb`、`interact`（3 处 just_pressed）；`_move()` 4 个方向（`is_action_pressed`）；`_aim()` 4 个方向（`is_action_pressed`） |
| `game/scenes/main.gd` | 19 | `step()`/`_unlock_audio_on_first_key()`/`_handle_global_input()`/`_update_title()`/`_update_world()`/过门边缘吸附（`407–413`） |

- 全部为 `Input.is_action_pressed` 或 `Input.is_action_just_pressed` 的直接调用，无输入抽象层、无 tick 级输入快照。
- `main.gd` 在 `_ready()` 里用 `InputMap` 注册 `ACTIONS`（`physical_keycode`），属于配置初始化，不涉及每帧输入读取。
- 影响：无头脚本/回放无法精确喂入输入；「同输入」只能指真实键盘事件，无法跨机器/跨帧率对齐。

## 4. 主循环与时间

- `scenes/main.gd:106-107`：

  ```gdscript
  func _process(delta: float) -> void:
      step(clampf(delta, 1.0 / 240.0, 1.0 / 20.0))
  ```

  没有累加器或固定步长补帧；不同刷新率/负载下 `step` 的次数与每步 `dt` 都可能不同。
- `autoload/audio_director.gd:144` 另有 `_process(delta)` 驱动 BGM 步进（只听感相关，不进玩法摘要）。
- `physics/common/physics_ticks_per_second=60` 仅在工程设置中声明，当前无 `_physics_process` 使用。
- `hitstop > 0` 时 `step()` 仅推进计时器/特效并提前返回（`main.gd:112-118`），顿帧消耗的 `dt` 与渲染帧率相关。
- 未发现 `Time.*` / `OS.get_ticks*` / 系统时间读取；`GameState.time / runTimer` 等均为 `delta` 累积。

## 5. 状态、发牌与生成

- **状态容器**：`GameState` 以一个 Node 单例持有大量 `Dictionary`/`Array`（玩家、世界、房间、箱子、拾取物、弹幕、粒子、UI 提示等），无规范化序列化、版本号或摘要函数。
- **重开**：`new_run()` 手工清空各字段并重建玩家/世界；是否有遗漏字段导致跨局泄漏**未验证**（P1 需要「重开后状态全等」单测与连续多局检查）。
- **道具发牌**：`GameState.roll_item(_where)`（`game_state.gd:140-151`）忽略 `_where`，直接从 `items` 末尾取一个 `_used == false` 的道具；池空时 `return Items.by_id("dmg")`。`data/items.gd` 注释已标明这是原型逻辑，P0 按要求**未修改**。结果确定但不符合权重/池设计，P3 改为显式池 + 权重 + 记录抽选事件。
- **地牢/房间生成**：`systems/dungeon_generator.gd` 使用 `Rng.chance/pick/irnd` 等种子流接口；`gen_floor` 与房间修饰的调用顺序未纳入摘要把关。另有已知待验证风险：追加分支房后类型分配/装饰循环是否使用追加前的 `all_rooms` 快照（见 `docs/qa/bug-report.md` 的 BUG-0005），需要在 P1 用种子测试与快照断言确认。
- **`-- --smoke`**：`main.gd` 的 `_run_smoke()` 在无头模式下模拟一局并打印房型/尺寸/状态，无断言；输出仅作人工观察。

## 6. P1 计划（未开始，完成后回填实测）

| 计划项 | 目标 / 验收口径（来自项目规划，尚未实测） | 当前状态 |
|---|---|---|
| 流式 RNG 统一 | 玩法相关 `math_random()` 全部改为显式种子流；表现/音频可保留独立非摘要流；`randf/randi` 不直接散落业务代码 | 未开始 |
| 开局种子显式化 | `_start_run(seed)` 显式先 `Rng.seed_run(seed)`，种子显示于 HUD/暂停页并写入回放头部 | 未开始 |
| 输入抽象 `Controls` | LIVE / REPLAY / SCRIPT 三种来源，每 tick 读取一份 action 状态；替换 30 处 `Input.` 直接调用 | 未开始 |
| 固定 tick | 主循环改为固定步长累积器（目标 60Hz），渲染帧率不影响推进次数 | 未开始 |
| 状态摘要 | 规范化 JSON 摘要 + 版本；`build-info.json` 不参与摘要；固定种子 `gen_floor` 连续 100 次一致性 `[待测]` | 未开始 |
| 回放格式 | 录制/回放种子 + 初始配置 + 每 tick 输入；首次偏差 tick 定位 | 未开始 |
| 无头仿真 CLI / Bot | 批量种子/单局仿真与状态摘要输出；连续 200 局无崩溃、无状态泄漏 `[待测]` | 未开始 |
| 失败现场包 | seed + 回放 + 快照 + 日志 + 截图/trace 一键打包 | 未开始 |
| QA Bridge | 只读观测接口，从浏览器/测试脚本读取状态与快照 | 未开始 |

> 在这些改造完成并通过实测前，README 与质量报告不声称任何「确定性」「可复现回放」能力。
