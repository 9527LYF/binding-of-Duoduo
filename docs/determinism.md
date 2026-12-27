# 确定性规格与实测（P1 + P3-S + P3-A + Boss 阵容扩展 + P3-B/C/D）

> 更新：2026-12-23（P3 完整版）。状态：P1 确定性核心/回放/无头仿真/失败现场包/只读 QA Bridge、P2 测试金字塔/CI、P3-S/P3-A/P3-A+/P3-B/C/D 均已实现并本机实测。当前规则 `ruleset-p3-5`，内容 `content-p3-4`，快照/摘要/回放 `snapshot-v4`/`digest-v4`/`replay-v4`。**§9 为 `ruleset-p1-2` 历史，§12 为 `ruleset-p3-2` 历史，§13 为 P3-A 历史，§14 为 Boss 扩展历史；当前 P3 完整版数据见 §15。**

## 1. 保证范围与不保证范围

**保证（本机、同一构建）**：在本仓库同一提交、同一 Godot 4.7.2 构建与同一运行方式（本机 Windows 无头/Web Chromium）下，只要满足

> 同一构建 + 同一种子 + 同角色/配置 + 同一初始配置 + 同一逐 tick 输入脚本

则固定 60Hz 逻辑 tick 下的检查点摘要与最终摘要一致。覆盖的玩法状态包括：章节/楼层/房间图（6 层=3 章×2；显式主干/岔路、死路功能房、隐藏房 2 锚点与可爆破门候选、finalize 状态、隐藏揭示/访问/宝箱/商店/掉落/词缀/诅咒）、玩家全部属性与资源（心/金币/炸弹/钥匙/道具/协同/套装/测试模式标记）、敌人与六个 Boss（血量/阶段/核心/招式计时/状态）、泪弹与敌弹、炸弹、宝箱、基座、商店/交易、修正器、契约/挑战、结局判定（归一/清白者/逃出地牢）与 RNG 流状态。

**不保证（排除在玩法摘要之外）**：
- 渲染帧率、绘制顺序、相机/震动、粒子、飘字、音效/BGM、HUD/菜单动画与 toast；这些使用独立的 `presentation` 流或纯表现字段，不进入 `snapshot-v3`。
- 仿真 Bot 自身决策随机使用 `bot` 流；Bot 输入在录制时固化到回放 `inputs`，因此 `bot` 流也不进入玩法摘要。
- P3-S 已纳入确定性范围：半心整数 `redContainers/redHp/soulHp` 与魂心、5 池权重不放回/池空降级、`BuildResolver` 派生/协同/套装/hook 预算、商店 3 格与价格、安全宝藏/2 波挑战/恶魔交易房（容器支付、`devilDealsTaken`）、每 Boss 1 个新招式、`poolExhausted/chainBudgetHits`。
- P3-A 已纳入确定性范围：`Floors` 6 层表、章节/主题/Boss 遭遇映射、生成器 v2 的主干/岔路/隐藏候选/房型分配/统一 finalize、`world.mainPath/secretCandidate/generation`、房间 `finalized` 与诅咒/牺牲房骨架状态；P3-A 全部只消费 `generation` 流。
- Boss 阵容扩展已纳入确定性范围：6 层独立 Boss ID（`boss/boss4/boss2/boss5/boss3/boss6`）、6 Boss × 3 招式的权重轮盘/冷却/弹数/弹速/弹种/预警、半血 phase2、boss4/5/6 的召唤物生成与 `boss5 fly=true`；新 Boss 招式选择/冷却走 `combat` 流，召唤落点沿用既有确定性 `random_spawn_point()`。
- P3-B/C/D 已纳入当前版本（见 §15）：36 件/24 协同/3 套装与角色初始物；天使/恶魔交易概率、炸弹破岩/隐藏门爆破、诅咒/牺牲完整支付与领奖；5 契约/6 挑战/修正器、3 结局、种子码/每日、历史/档案/解锁、`ExplorerBot` 与批量仿真。`runConfig` 固化 `contracts/challenge/modifiers/unlockSetHash/dailyDate/settings`；`unlockSetHash` 在无 `unlockedItems` 的 CLI/回放 fixture 下为 `fixture:none`，LIVE 新局为 `unlock-v1:<sha256>` 或 `daily:<ruleset>`。
- **未宣称跨平台/跨机器浮点一致性**。当前仅在本机 Windows（Windows / Node 24.13.0 / Godot 4.7.2.stable.official.ed1daf0bf / Chrome 156.0.8078.80）实测；不同平台/编译器/Godot 版本的摘要一致性未验证，回放会拒绝不同 Godot 版本的头部。
- 逻辑 tick 只使用 `Config.TICK_RATE = 60` 的固定步长与累积计时；不读取系统墙钟/真实 `delta` 参与玩法。

## 2. 命名随机流（`game/autoload/rng.gd`）

- 每条流一个独立 `RandomNumberGenerator`，其 64 位种子由主种子经
  `SHA-256("duoduo/rng/v1/" + stream + ":" + seed)` 的前 8 字节派生（`HashingContext` + `decode_u32`）。
- 流列表（`Rng.STREAMS`）与职责：

| 流 | 调用域（示例） | 进入 `snapshot-v3` / 摘要 |
|---|---|---|
| `generation` | 楼层/房间尺寸/房间连接/功能房分配/装饰格/隐藏房/精英与 Boss 房间生成、诅咒与楼层词缀、进房布置（精英数量/词缀/掉落池以外）、敌人初始化相位与出生点、精英词缀掷选 | 是 |
| `combat` | 泪弹速度抖动、敌人 AI 冷却/蜘蛛随机方向/Boss 招式选择、冰冻概率 | 是 |
| `loot` | 击杀掉落、Boss 金币数量/位置、开箱 60/40 与金币数量位置、炸弹开箱金币、**道具权重池抽取 `GameState.roll_item()` 的加权轮盘 `Rng.randf("loot")`**、商店消耗品选择 `Rng.pick("loot", ...)` | 是 |
| `bot` | 仿真 Bot 距离并列/探索方向等自身随机（`Rng.randf("bot")`） | 否（输入录制后固化，不计入玩法状态） |
| `presentation` | 粒子方向/速度/溅射、音效噪声波形、相机震动偏移、受击表现触发 | 否（只影响表现） |

- 调用接口全部显式传流名：`Rng.randf(stream)`、`Rng.chance(stream, p)`、`Rng.frnd/rnd(stream, a, b)`、`Rng.irnd(stream, a, b)`、`Rng.randi_range(stream, a, b)`、`Rng.pick(stream, arr)`、`Rng.rand(stream)`；纯数学工具 `Rng.dist/ang_to/clamp_*/lerp_num` 不消耗随机。未知流名会 `push_error` 而不静默回退。
- 开局/重开唯一入口：`GameState.new_run(char_id, run_seed = -1, cfg = {})` 先确定种子（`run_seed < 0` 时只在此时调用一次 `Rng.generate_seed()`：`Crypto.generate_random_bytes(4)` 取 24 位，随后作为普通整数保存/显示/写入回放），再调用 `Rng.reset_run(seed)` 同时重置所有流；`Rng.reset_run` 也在 `_ready()` 以种子 0 初始化，避免未初始化状态。
- 表现白名单（静态守卫强制 `"presentation"` 字面量只出现在这些 `.gd`）：`autoload/rng.gd`、`autoload/audio_director.gd`、`autoload/game_state.gd`（相机震动偏移）、`scenes/fx/effects.gd`。验收用的额外消耗统一走 `Rng.churn_presentation(n)`。
- 当前玩法代码中 `Rng.math_random`、`Rng.seed_run` 调用数为 **0**；除 `autoload/rng.gd` 外无 `RandomNumberGenerator.new()` 或直接 `randf()/randi()/randomize()`。P3-S 的 `roll_item()` 已改为 `ItemPools.weighted_index(pool, candidates, Rng.randf("loot"))`，抽中标记 `_used=true`（全池不放回），池空 `poolExhausted += 1` 并返回 `Items.FALLBACK` 余烬补偿（BUG-0004 已关闭）。
- 种子显示：HUD 统计列显示 `种子 <seed>`；暂停/死亡/胜利结算页居中显示种子，并在暂停/结算页按 `C` 将纯数字种子复制到系统剪贴板（`DisplayServer.clipboard_set`；Web 端复制成功与否取决于浏览器剪贴板权限，仅验证无报错）。

## 3. 输入抽象 `Controls`（`game/autoload/controls.gd`）

- 作为 autoload 全局访问；玩法与菜单状态机只通过 `Controls` 读取，`project.godot` 的 `[input]` 定义全部 21 个动作（12 个玩法动作 + 9 个菜单/系统动作）。
- 三种来源（`Controls.MODE_LIVE / MODE_SCRIPT / MODE_REPLAY`）：
  - `LIVE`：`main._process` 每渲染帧调用 `Controls.capture_live_frame()` 一次；除 `Input.is_action_pressed` 外，`_input(event)` 会缓冲按下/抬起事件，保证浏览器在两次渲染帧之间完成的极短按键（如自动化 `keyboard.press`）至少被一个固定 tick 消费，再在下一帧释放。
  - `SCRIPT`：仿真/Bot 每 tick 调 `Controls.set_script_state(dict)`，`begin_tick` 时应用并计算按下/松开边沿；未提供的动作视为松开。
  - `REPLAY`：`Controls.set_replay_mode(events)` 按 `{tick, action, pressed}` 重建状态；同一 tick 可多次读取 `just_pressed` 结果稳定。
- 动作集合：`move_left/right/up/down`、`aim_left/right/up/down`、`rage`、`use_active`、`place_bomb`、`interact` 为玩法动作（回放 `inputs` 只允许这些）；`pause/confirm/back_to_title/copy_seed/test/mute/music/select_left/right` 仅 LIVE 生效。
- `SCRIPT`/`REPLAY` 强制忽略真实键盘上的菜单、测试与静音开关（`main._handle_global_input` 在非 LIVE 直接返回），避免键盘误触污染。菜单/标题仍走 `Controls`（LIVE）读取，不直接调用 `Input.is_action_*`。
- 暂停：在 `ST_PLAY` 按 `pause` 进入 `ST_PAUSE`，暂停期间不进入 FLOOR/PLAY/DEATH/WIN 分支，`GameState.tick` 不递增；`pause` 与其余系统动作不写入回放输入。恢复后从原 tick 继续。
- 逐 tick 动作快照：`Controls.action_trace_line(tick)` 输出固定顺序的 `tick|action=0/1,...`；回放/测试用 `--dump-actions` 可直接 diff，录制时同时把整局动作序列哈希写入 `annotations.inputTraceSha256`，回放结束时校验。
- 静态守卫：除 `autoload/controls.gd` 外，玩法 `.gd` 中 `Input.is_action_*` / `Input.is_key_pressed` 等直接读取计数为 0。

## 4. 固定 60Hz tick 与更新顺序

- `scenes/main.gd`：`TICK_RATE = 60`、`TICK_DT = 1/60`；`_process(delta)` 将真实帧时间钳制到 0.25s 后累加，每帧最多消费 8 个固定 tick（超出清零防螺旋）。
- 每个固定 tick 的边界顺序：
  1. `Controls.capture_live_frame()`（每渲染帧一次）/ `Controls.begin_tick(tick_index)` 应用本 tick 输入；
  2. `_unlock_audio_on_first_key()`、`_handle_global_input()`（仅 LIVE）；
  3. 若 `GameState.hitstop > 0`：只递减顿帧与计时器，结束本 tick；
  4. 按状态分派：TITLE 选角/开始；FLOOR 楼层横幅计时（1.95s 后进入 PLAY）；PLAY 中依次 `PlayerSystem.update → ProjectileSystem.update → PickupSystem.update_bombs → EnemySystem.update → Depth.tick → Effects.update → 过门时序/解锁保险 → GameState.update_camera → _check_room_transition`；PAUSE 仅处理恢复；DEATH/WIN 等待确认并重开；
  5. `GameState.tick_timers(dt)`（`time/runTimer/提示/门拒绝计时`）；
  6. `_finish_tick`：仅当本 tick 开始与结束时都处于活跃状态且非本 tick 新开局时 `GameState.tick += 1`；随后 `_sync_world()` 进入新楼层/新局的起始房并请求重绘。
- 无头/回放路径不运行 `_process`：`main._ready` 检测 CLI 参数后 `set_process(false)`，由 `RunSession` 逐 tick 调用 `Controls.begin_tick(GameState.tick)` + `main.step(TICK_DT)`，与 LIVE 共用同一 `step()`。
- 逻辑 ID：`GameState.next_id()` 每局从 1 递增（`next_id_counter` 在 `new_run` 清零），用于敌人、泪弹、敌弹、拾取物、宝箱、炸弹、地面心（draws）、基座与商店条目；`EnemySystem/ProjectileSystem` 不再持有跨局静态计数器。表现字段 `deadAt/flash/telegraph*` 不写入快照；实体的逻辑顺序在快照中按 ID 排序，在模拟中保持生成顺序。

## 5. 快照 `snapshot-v3` 与摘要 `digest-v3`（`game/systems/digest.gd`）

- 版本常量：`Config.GAME_VERSION="0.4.1"`、`RULESET_VERSION="ruleset-p3-4"`、`CONTENT_VERSION="content-p3-3"`、`TICK_RATE=60`；快照/摘要版本为 `snapshot-v3` / `digest-v3`。P3-S 字段（半心/魂心、套装、`devilDealsTaken/poolExhausted/chainBudgetHits`、房间 `sealed/challenge/dealType/dealOffers/cursePaid/sacrifice`）保留；P3-A 新增房间 `finalized` 与 `world.floorIndex/chapter/code/bossKey/bossEncounter/mainPath/secretCandidate/secretFallback/generation`。改变规则/内容/格式时必须同步升级版本，旧回放被 `replay.gd` 以退出码 3 拒绝。Boss 扩展只改规则/内容，未改快照字段结构。
- 快照顶层字段（`Digest.state_snapshot()`）：
  `schemaVersion, digestVersion, gameVersion, rulesetVersion, contentVersion, tickRate, tick, seed, runStatus, floor, runConfig, run{...}, player{...全部玩家字段}, world{rooms{<gx,gy>: 房间完整网格/门/访问/锁定/解锁计时/词缀/宝箱/基座/商店/掉落/心/拾取/炸弹/敌人/finalized}, start, target, floorIndex, chapter, code, bossKey, bossEncounter, mainPath, secretCandidate, secretFallback, generation}, currentRoom, pendingTransition, tears, bullets, itemPool[{id,used}按池顺序], nextId, rng{generation,combat,loot:{seed,state}}`。
- 每个房间内的列表（enemies/chests/pedestals/shopItems/droppedItems/draws/pickups/bombs）去掉指向房间的循环引用 `room`，敌人去掉表现字段，列表按逻辑 ID 升序；房间字典键按字典序。
- **不进入快照**：`parts`、`floatingTexts`、`itemToast`、`roomToast`、`lastErr`、`selChar/selCharAnim`、`cam_x/cam_y/cam_ready`、`shake/shake_offset`、`trail_count`、`world_serial`、`lastRoom`、`presentation`/`bot` 流状态、音频/渲染节点、`build-info.json`、构建时间/机器名/绝对路径。
- 规范化与摘要：`canonicalize()` 将浮点四舍五入到 4 位小数（`roundf(v*10000)/10000`，非有限值编码为 `"__nonfinite__"`，`-0.0` 归一为 `0.0`）；`JSON.stringify(..., sort_keys=true, full_precision=true)` 得到唯一文本；`SHA-256` 十六进制小写字符串即摘要。`Digest.diff_snapshots(a,b)` 递归输出字段路径/期望/实际，最多 80 条。
- 检查点：`RunSession` 生成 `initialDigest`（tick 0）+ 每 60 tick + 终局 tick 的 `{tick,digest}`；`--trace-digest` 每 tick 写 `{tick,digest}` JSONL（含 tick 0），`--snapshots-dir` 每 tick 另存规范化快照 `000000.json` 供字段级 diff。关键事件由 `EventBus` 信号采集（`floor_enter/room_entered/room_cleared/boss_killed/boss_phase_changed/chest_opened/shop_purchased/item_picked/run_win/run_death`），记录 `{tick,type,...}`，不参与摘要。

## 6. 回放 `replay-v3`、CLI 与失败现场包

- 回放格式：
  - 头部：`schemaVersion, gameVersion, rulesetVersion, contentVersion, godotVersion, digestVersion, snapshotVersion, tickRate, seed, character, contracts, challenge, modifiers, unlockSetHash, settings`；
  - 输入：`inputs[{tick, action, pressed}]` 只记录变化事件，tick 升序、同 tick 同动作唯一；不写绝对路径/机器名/时间戳；
  - 校验：`initialDigest, checkpoints[{tick,digest}], final{tick,digest,result,floor,ending}`；`annotations`（只读说明，含 `bot/maxTicks/inputTraceSha256/eventCount`，不参与摘要）。
  - JSON Schema：`qa/replay/replay-v3.schema.json`；示例：`qa/replay/example-replay-v3.json`（seed 42 / 朵朵 / ScriptedBot / 360 tick / `ruleset-p3-4`，initial/final 摘要随新规则重录；可由回放运行器直接通过）。
- 回放运行器（`node scripts/cli/replay.mjs <replay.json> [--out=...] [--trace-digest[=FILE]] [--snapshots-dir=DIR] [--dump-actions=FILE] [--failure-dir=DIR] [--expect-snapshots=DIR]`，底层 `game/cli/cli_runner.gd` 的 replay 模式）：
  - 强制 `Controls.REPLAY`；回放只读取文件内固化配置，不读实时档案/解锁/系统日期。
  - 结构性错误返回退出码 2；`schemaVersion/rulesetVersion/contentVersion/digestVersion/snapshotVersion/tickRate/godotVersion` 任一不匹配返回退出码 **3** 并明确打印期望/实际，不跑出“假不一致”；音频/菜单/真实键盘输入在回放中不生效。
  - 逐 tick 比较期望检查点；检测首个不一致 tick 区间与类型（`initial_digest/checkpoint_digest/checkpoint_missing/final_tick/final_digest/final_result/final_floor/final_ending/input_trace`），并对照 `annotations.inputTraceSha256` 验证逐 tick 动作重建一致。
  - 通过：退出码 0，写 `replay-result-v1` JSON（`--out` 缺省为 `qa/reports/replay/replay-result-v1.json`），**不创建失败包目录**。不一致：退出码 1，自动写失败现场包。
- 无头仿真（`node scripts/cli/sim.mjs --seeds=... --character=... --bot=none|scripted|greedy | --bots=none,greedy ...`）：
  - 同进程连续跑多局，复用主场景；每局 `start_run_explicit` → `GameState.new_run` 重置全部状态与 `Rng`；结果逐行 JSONL 写 `--out`（未给则 stdout），包含 seed/character/contracts/challenge/unlockSetHash/bot/result/ending/ticks/floor/floorCode/chapter/kills/roomsSeen/items/completedSynergies/sets/deal/finalStats/initialDigest/finalDigest/peakEntities/error/replayPath/failureBundlePath 等字段。
  - `--events=events.jsonl` 写关键事件；`--record-dir` 写每局 `replay-v3`；`--trace-digest[=FILE|DIR]`、`--snapshots-dir`、`--dump-actions` 可选；`--repeat=N` 连续重复；`--fail-fast`；`--expect-digest=HEX` 用于失败注入自检（不一致时写失败包并退出码 1）；`--presentation-churn=N` 仅验收用。
  - Bot：`ScriptedBot`（按 tick 的固定动作脚本）、`GreedyBot`（清房时靠近并 8 向瞄准射击、残血/主动道具、清房后拾取/开箱/购买、按房间图走门/出口；无法处理的复杂机制未实现，仅用于确定性与健壮性冒烟，不代表人类难度或通关率）；`none` 不发动作。`--bot=random|explorer` 与 `ExplorerBot` 属后续阶段，P1 明确报错（退出码 2）不假装支持；`--contracts/--challenge` 非空同样明确报错；`--unlock-profile` 仅接受 `none|fixture` 并写入 `runConfig.unlockSetHash`（`fixture:none` / `fixture:p1-default`，无实际局外解锁）。
  - 包装器 `scripts/cli/*.mjs` 负责解析路径、调用 `godot --headless --path game -- ...`、扫描 stderr 中未预期引擎错误（`SCRIPT ERROR:/ERROR:/Parse Error:/USER ERROR:/Failed to load script`）并在 Godot 未自建现场包时兜底生成，整体退出码非 0。
  - `--smoke` 兼容入口改为通过同一 CLI 驱动执行 900 tick 脚本场景并做真实断言（失败退出码 1），不再只是打印。
- 失败现场包（`game/systems/failure_bundle.gd`）：目录 `qa/reports/failures/<case>-<seed>-<build>-<YYYYMMDD-HHMMSS-mmm>/`（时间只用于目录名与 `meta.generatedAt`，不进回放/摘要）。固定文件：
  - `meta.json`：case/seed/buildId/版本/Godot 版本/OS/命令参数/失败类型/首错 tick/区间；
  - `replay.json`：该局回放（回放不一致时为变异/实际输入文件原件；仿真失败时为按失败 tick 结束的该局回放）；
  - `snapshot.json`：首错 tick（或结束 tick）的 `snapshot-v3` 实际快照；
  - `digest.json`：期望/实际摘要、首错、全部不一致列表、`fieldDiff`（若提供 `--expect-snapshots` 或 trace 对比）；
  - `log.txt`：stdout/stderr（Godot 自身日志 + 包装器追加，超过 64,000 字符固定保留首尾各半并标记截断）；
  - `report.md`：一页摘要 + **一行可复制复现命令**（`node scripts/cli/replay.mjs qa/reports/failures/<dir>/replay.json` 或 sim 复现命令，`{BUNDLE_REL}` 占位替换为仓库相对路径）。
- 跨构建定位：两次运行分别加 `--trace-digest=a.jsonl --snapshots-dir=snapsA` 与 B 同样参数，再运行
  `node scripts/cli/trace_diff.mjs a.jsonl b.jsonl snapsA snapsB --max=20`，输出首个不同 tick 与字段级 `A=... B=...` 差异（退出码 1 表示有差异，0 表示一致）。同一工具也用于比较同回放的不同变异输入。

## 7. 重开清理清单（`GameState.new_run` / `start_floor`）

- `new_run` 重置：`seed/tick/next_id_counter/run_config/floor/kills/combo/comboT/bestCombo/damageDealt/time/runTimer`（含 `time` 以便 `deadAt` 等可视化引用不跨局残留）、`itemsTaken/itemCounts/itemToast/lastErr/roomsSeen/rage/hitstop/trail_count/curse/bossBarT/doorT/doorPhase/doorDir/doorDenyT/roomToast/nextRoomEnter/world/room/enemies/tears/bullets/parts/draws/floatingTexts/pickups/bombs/chests/lastRoom`、相机 `cam_x/cam_y/cam_ready/shake/shake_offset`、道具池 `items`、玩家 `player`，调用 `Rng.reset_run(seed)` 与 `Depth.reset_run()`（清空连锁爆炸递归深度静态变量），随后 `start_floor()`。
- `start_floor` 重置：`curse/world/world_serial/room/enemies/tears/bullets/parts/trail_count/draws/floatingTexts/pickups/bombs/chests/lastRoom/nextRoomEnter/doorT/doorPhase/doorDir/doorDenyT/hitstop/floorT/cam_ready` 并发出 `floor_enter`。
- 不重置但非玩法状态的字段：`state`（由 `start_run_explicit` 设为 `FLOOR`）、`selChar`（标题选角索引，不进入摘要）、`world_serial`（渲染缓存失效用，单调递增且不进摘要）、`AudioDirector/SpriteFactory` 单例内部缓存（不参与快照）。
- 验收采用两条独立证据：同一进程内 200 局混合 Bot/角色/种子后每局 `initialDigest` 与**独立新进程**同种子/同角色 `--max-ticks=0` 的 `initialDigest` 逐一比对；以及 200 局过程由包装器扫描无 `ERROR/SCRIPT ERROR`。实测结果见 §9。

## 8. 原型遗留问题运行时验证（P1 记录；BUG-0005 已在 P3-S 修复）

- **追加分支房未进 `all_rooms`**（BUG-0005，**P3-S 已修复并关闭**）：P1 时 `DungeonGenerator.gen_floor` 在补齐分支房前固化 `all_rooms`；P3-S 改为分支补完后统一 `all_rooms = rooms.values()`，类型分配/装饰/词缀覆盖全部房间（P3 属性套件 500 种子 × 3 层审计 0 违反，分支房有装饰）。以下为 P1 实测记录。用 `node scripts/cli/sim.mjs --audit=generation --seeds=1-40 --out=<jsonl>` 实测：40 个种子 × 3 层 = 120 层，其中 49 层触发 40% 分支追加；追加房间（按字典插入顺序的最后 2 个键）存在 `type=="combat"` 且 `decorationTiles==0` 的现象（共 83 个追加房间受旧快照影响，少数被后续精英分配循环改成 `elite`）；这些房间仍可进入、连通与正常刷怪，只是不参与特殊房型分配且不生成岩石/泥沼/草丛装饰。该行为已由运行时种子确认，P1 只记录不修（P3-A 统一修）。
- **15×9 小房型越界**：同次审计覆盖 120 层全部房间（`minSize=15x9`，共 16 间 15×9 房间），检查门格、对侧回门、边界格、装饰格只在内圈、宝箱/基座/商店/商店主位置均在可通行内圈；`violations=0`。P1 审计中**未复现** 15×9 出生点/装饰/宝箱越界，不记为已确认缺陷（待后续更大种子扫描/P3-A 验证；规划中 BUG-0005 一栏同时保留“待验证”说明）。

## 9. P1 验收实测（历史记录：`ruleset-p1-2`，本机 2026-12-22；当前版本重跑见 §12 与质量报告 §9）

统一入口：`node scripts/cli/verify_p1.mjs --web`（结果目录 `qa/reports/p1/` 已在 `.gitignore`；下列数字来自该次实测输出，未执行项不填“通过”）。

| 验收项 | 判定 | 实测 |
|---|---|---|
| 同种子 + 同脚本连续 3 次摘要一致 | 3/3 一致 | ✅ ScriptedBot seed 20261222 600 tick：initial/final 3/3 一致，final `6437133abd88f976…`；GreedyBot seed 42：death @1186 tick，final `20e77f5672777ca6…` |
| 表现流不影响玩法摘要 | 一致 | ✅ 每 tick 额外 100 次 `presentation` 随机（600 tick）后 final 仍为 `6437133abd88f976…` |
| 玩法目录 `math_random` / 直接 `Input` | 0 / 0（白名单见 §2–§3） | ✅ 守卫实测 0 / 0（`math_random|seed_run` 0；仅 `autoload/controls.gd` 读 `Input.is_action_*`） |
| 回放录制 → 3 次回放 | 检查点与最终摘要一致 | ✅ seed 777/蓝豆/ScriptedBot 480 tick 录制→回放 3/3 退出 0、ok=true、initial/final 与录制一致（`0c2a3cc0d2be2677…`）；GreedyBot seed 42 回放通过；SCRIPT 与 REPLAY 动作快照文件 66,130 字节逐字节一致 |
| 变异回放可检测 + 首个差异 tick 可定位 | 通过 | ✅ 种子+1：exit 1，`initial_digest` tick 0；输入改 1 事件：exit 1，`checkpoint_digest` tick 180（区间 [120,180]）；版本变更：exit 3 且不建包；trace 工具：`firstDiffTick=146`、5 条字段 diff（例 `player.x`） |
| 无头连续 200 局无泄漏/无崩溃/无未预期错误 | 通过 | ✅ 单进程 seeds 1000–1199、none/greedy 各 100、角色 67/67/66、max-ticks=600：200 行、0 error、0 失败包、0 未预期引擎错误；`initialDigest` 与 200 个独立新进程 `--max-ticks=0` 逐局一致（200/200，0 mismatch） |
| 失败包可复现 | 通过 | ✅ 变异回放自动写 `meta/replay/snapshot/digest/log/report` 六件非空；`report.md` 命令按原文复跑 exit 1 且 kind 一致；正常通过用例不建包（0 目录） |
| 生产 Web 构建无 QA Bridge | 通过 | ✅ 生产构建加载后与开始游戏后 `typeof window.__TUANZI_QA__ === "undefined"`；QA 构建仅本地启用只读冻结 3 方法，13/13 项通过，0 控制台错误 |
| SCRIPT vs REPLAY 逐 tick 动作快照 | 一致 | ✅ `actions-sim.txt` 与回放导出逐字节一致（480 tick / 66,130 字节） |
| Boss 贴墙击退/脱困 | 通过 | ✅ `P1-REG-01`：420 tick 内 `solid_max_run=0`、hits=15、damage=28.13；人为置入墙内 `escaped_tick=10`；`boss-wall: PASS` |
| 跨构建 trace 差异字段定位（临时注入差异后回退） | 通过 | ✅ 临时移速 ×1.01：`DIFFERENT firstDiffTick=146`，`player.x A=138.5 B=138.525`、`tears[0].x A=155.5343 B=155.5593`；注入版回放 `checkpoint_digest` tick 180 失败；回退后回放 PASS、trace A/C `IDENTICAL ticksA=361 ticksB=361`（该次实测使用修复前示例，当时 final `d75460f2…`；P1 收尾因规则版本升级已重录为 `1e745482…`） |

## 10. 明确未实现 / 待测（Boss 扩展之后更新）

- P3-A 已实现：3 章 6 层、生成器 v2、隐藏门候选、诅咒/牺牲房骨架、章节横幅与小地图图例。Boss 阵容扩展已实现：3 个原创 Boss（boss4 腐沼巨蟾/boss5 霜羽雪鸮/boss6 熔心炎兽）与 6 层独立 Boss 映射、6 Boss × 3 招式/phase2/预警/召唤、32×32 6 帧像素资产；规则 `ruleset-p3-4`/内容 `content-p3-3`。P3-B～D 未实现：36 件/24 协同/3 套装、天使房与概率状态机、隐藏门爆破、诅咒/牺牲完整支付与奖励、契约/挑战/修正器、每日、种子码、局外解锁/档案/图鉴、3 结局（CLI 非空参数仍明确报错，不假装支持）。
- Bot：`ExplorerBot`/`--bot=random|explorer` 未实现；GreedyBot 仅作确定性与健壮性冒烟，未做通关率或难度评估。
- 游戏内手存最近一局回放的热键/入口未实现；录制仅在 CLI `--record-dir` 下提供，发布构建不自动写回放。
- Web 平台验收失败包（`web_bridge_check.mjs`）包含 `screenshot.png`、`console.log`、`log.txt`、`meta.json`、`digest.json`、`report.md`；P2 新增 Playwright E2E 失败/探针包包含 `screenshot.png + console.log + meta.json + trace.zip`（写入 `qa/reports/p2/e2e-failures/`）。
- 持久化/用户配置、跨进程浮点一致性、Linux/macOS 构建未测。真实 GPU 已在 P2 做本机 D3D11 烟测（质量报告 §8），实体手机、人耳听感与真人盲测未执行。
- 无头退出时个别场景仍可能打印 `WARNING: N ObjectDB instances were leaked at exit`（非 `ERROR/SCRIPT ERROR`，包装器不判失败；见 BUG-0011，P2 未定位根因，保留为观察项）。`verify_p1.mjs` 将其视为引擎警告而非未预期错误。

## 11. 白名单与静态守卫

`qa/tools/config-guards.mjs` 中 P1/P2/P3-S/P3-A 规则（当前全量 132 项；`--perf` 追加为 133 项，其中 web-perf 追加项当前环境未通过，见质量报告 §10.3）：
- P2 追加：6 帧角色/敌人序列帧覆盖（22 个基础组 × 6 帧，基线 + HD 文件非空且 6 帧互异）与 `world_view.gd` 播放映射接线（`_enemy_frame`/`_player_frame`、帧 4/5 与 `% 4` 行走循环）；`--perf` 阈值检查。
- P3-S 追加：5 池/24 件/5 主动/池成员/6 个新图标、1 套 3 件、BuildResolver 固定序+9 类 hook+预算/深度、半心字段贯穿（无残留 hearts/maxHearts 字面量）、经济函数/商店 3 格、安全宝藏/挑战/交易房 sealed 与 Boss 清场开启、3 Boss 各 1 个新招式+权重/冷却。
- P3-A 追加：6 层表/章节编码/6 个唯一 Boss 遭遇、`MAX_FLOOR` 从 `Floors` 派生、生成器 v2 标记（trunk/branch/secret/retry/finalize/无旧 `_connect`）、约束表与诅咒/牺牲骨架、`snapshot-v3` 的 finalized/world 元数据、章节横幅/楼层码/小地图图例/主题映射、ADR 0004 存在；版本 `ruleset-p3-3`/`content-p3-2`/`snapshot-v3`/`digest-v3`/`replay-v3` 与 schema/示例。
- `math_random|seed_run` 命中 = 0；业务 `.gd` 无直接引擎随机调用（仅 `autoload/rng.gd` 可 `RandomNumberGenerator.new()`）；所有 `Rng.<随机函数>` 首参为显式流字面量；`"presentation"` 仅出现在 §2 白名单文件。
- `Input.is_action_* / is_key_pressed` 仅允许在 `autoload/controls.gd`；`project.godot` 的 Input Map 必须覆盖 `Controls` 的 21 个动作。
- `main.gd` 必须保留固定 tick 累积器、每帧一次输入采样、`GameState.tick += 1`；`Config` 必须含版本/时间常量；`Digest` 必须含 `snapshot-v3/digest-v3`、规范化/摘要/diff 函数与 `rng` 状态字段。
- `replay-v3` schema 与示例结构校验、`roll_item` 权重池（无逆序发牌）、半心字段/经济/房间/Boss 招式 P3-S 静态检查、P3-A 生成器/楼层/骨架检查、CLI/失败包/Bot 关键文件与关键字、`WebQA` 预设 `custom_features="qa"` 且生产 `Web` 预设无 qa、`qa_bridge.gd` 双保险/冻结/只读无写接口（无改血、传送、改种子等关键字）。

> 静态守卫只是源码/配置契约检查，不是运行时测试；运行时结果以 §9 与 `docs/qa/quality-report.md` 为准。

## 12. P3-S 规则版本与实测（ruleset-p3-2，2026-12-22，历史）

- 版本：`GAME_VERSION=0.3.0`、`RULESET_VERSION=ruleset-p3-2`、`CONTENT_VERSION=content-p3-1`；`SNAPSHOT_VERSION=snapshot-v2`、`DIGEST_VERSION=digest-v2`、回放 `replay-v2`（`qa/replay/replay-v2.schema.json`、`example-replay-v2.json`）。旧规则/旧格式回放由 `replay.gd` 以退出码 3 拒绝；§9 的 `6437133abd88f976` / `20e77f5672777ca6` 等是 `ruleset-p1-2` 历史值，不再对应当前版本。
- 规则变更（详见 ADR 0001/0002）：
  1. 道具池/构筑：24 件池道具（5 主动/19 被动）、5 主池（treasure/shop/boss/deal+devil/angel/risk）、`roll_item(where, exclude)` 消费 `loot` 流加权抽取，获得时才由 `mark_item_used` 标记 `_used`（不放回），子池空先借用全局未用池，全部 24 件池道具都获得后才降级为余烬并累加 `poolExhausted`（`ruleset-p3-2`）；`safe_point` 将掉落点收进可达内圈，全道具浮窗/NPC 纯表现不改快照；`BuildResolver.resolve()` 按固定键序重算派生、16 协同与 1 套装，与拾取顺序无关、重复拾取幂等；hook 调度每 tick 预算 24、深度 2，超限累加 `chainBudgetHits`。
  2. 半心模型：`redContainers/redHp/soulHp` 半格整数，伤害先魂心后红心、红心 0 判死；红心/魂心掉落满值不消耗；`heartup/glass` 增加容器并回红心；吸血/拾魂罐/魂之契约/荆棘之心等经 resolver hook 生效；主动 `blink/purify/nova` 及其协同均在逻辑 tick 与快照内。
  3. 经济与房间：商店 3 格（2 道具+1 消耗品）+ 折扣公式封顶 35%；安全宝藏房无怪；挑战房 2 波（波间 `betweenT`，最终清空发 `risk` 池奖励基座）；Boss 清场解除相邻 `deal` 房 `sealed`，恶魔报价 2 件、容器支付至少保留 1 颗红心容器；分支房统一进 `all_rooms`（BUG-0005 修复）。
  4. Boss：`BossPatterns` 为 3 个 Boss 各新增 1 个数据表招式（mire/shards/pulse），权重轮盘只消费 `combat` 流，阶段 2 冷却 ×0.82；核心/破核/虚弱/重建规则不变。
- 确定性专项实测（本机 2026-12-22，`ruleset-p3-2`）：
  - `verify_p1.mjs` 18/18 通过（P1-DET-01 final `335ed39e5822c324…`、presentation 隔离、录制→回放 3 次 `313b7dcfe4c2334f…`、变异/版本拒绝、trace 首错定位、200 局单进程 + 200 局独立初始快照对照、失败包六件套、Boss 贴墙回归、Web Bridge 13/13）；详见 `qa/reports/p1/verify-summary.json` 与质量报告 §9.3。
  - 运行时（`p2_runtime_tests --suite=all`）：unit 59/59、scene 11/11、boss 6/6、perf 3/3、prop 5/5（500 种子 × 3 层 = 1500 层，审计含连通性/分支 finalize/交易房与房间位置，violations=0）；其中 unit 新增 P3-POOL/SYN/SET/BUILD/HOOK/HP/SHOP/TREASURE/CHALLENGE/DEAL/BOSS/DIGEST/DROP 24 项断言。
  - 回放示例：`node scripts/cli/replay.mjs qa/replay/example-replay-v2.json` 通过（seed 42，360 tick，ruleset-p3-2，final `b628ddf28fde8560…`）；快照含半心/套装/交易/池耗尽字段。
  - 属性测试：`scripts/cli/property_tests.mjs` 对 500 行数据集（1500 层）全量扫描 + fast-check 500 次抽样（数据集由 P3-S 运行时生成，含新房间/池字段）。
  - P3-S 小样本仿真报告：`scripts/cli/p3_balance_sample.mjs --seeds=1-12 --max-ticks=2400` → 12 局 GreedyBot（timeout 11 / death 1），错误 0；结果见 `docs/qa/balance-report.md`（仅健壮性/规则代理数据，不代表人类难度）。
- 明确未测/未实现（P3-S 后）：跨平台/跨机器浮点一致性；P3-A～D 全部内容；真人试玩/人耳听感/盲测；GitHub Actions 远端实际运行。

## 13. P3-A 规则版本与实测（ruleset-p3-3，2026-12-22）

- 版本：`GAME_VERSION=0.4.0`、`RULESET_VERSION=ruleset-p3-3`、`CONTENT_VERSION=content-p3-2`；`SNAPSHOT_VERSION=snapshot-v3`、`DIGEST_VERSION=digest-v3`、回放 `replay-v3`（`qa/replay/replay-v3.schema.json`、`example-replay-v3.json`）。`ruleset-p3-2` 及更早回放由 `replay.gd` 以退出码 3 拒绝。
- 规则变更（详见 ADR 0004）：
  1. 3 章 6 层 `Floors` 表（`1-1..3-2`，主题 1/2/3 按章节复用；3 Boss 映射 6 个唯一遭遇 `mud_guardian/mud_full/frost_guardian/frost_full/magma_guardian/magma_full`）。`Config.MAX_FLOOR := Floors.MAX_FLOOR`，`Enemies.pool/boss_for_floor` 与 `world_view`/HUD 主题只走表。
  2. 生成器 v2：显式主干+岔路（基础 9 岔路，目标 13–16 房），重试布局；死路优先 `item/treasure/shop`；`challenge` 1-2 起且不在起点→Boss 主干；`curse` 第二章起 35%、`sacrifice` 1-2 起 35%（≤1/层，未命中保持 combat）；`elite` 1-2 起；隐藏房贴邻 ≥2 间普通房并记录 `secretCandidate`（from/to/方向/两侧门格/锚点），锚点保持 combat；Boss 为最远房（deal 旁挂不参与最远比较）；所有房间（含隐藏/交易/分支）统一 `finalize` 并写 `finalized=true`；`secretFallback`/`generation.fallbacks` 记录回退。
  3. 新房间骨架：`Rooms` 标签/入口提示、小地图颜色 `curse/sacrifice/elite`、`Rooms.SACRIFICE_TIERS` 4 档表；`cursePaid=false` 与 `sacrifice{tier,maxTier=4,claimed,available}` 进入快照。P3-A **不执行**半心支付、领奖或隐藏门爆破（P3-C）。
  4. 可读性：HUD 楼层码、章节横幅（章首层“新章节”前缀）、暂停页小地图图例；隐藏房初始 `hiddenFromMap=true`，进入相邻房按原逻辑揭示。
- 确定性专项实测（本机 2026-12-22，`ruleset-p3-3`）：
  - `npm run test:guards`：**132/132**（`--perf` 追加第 133 项当前环境 web-perf 未通过，见质量报告 §10.3）；`npm run test:runtime`：unit **64/64**、scene 11/11、prop 5/5、boss 6/6、perf 3/3，共 **89/89**，0 引擎错误；`npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true，fast-check 500 次抽样通过。
  - 回放示例：`node scripts/cli/replay.mjs qa/replay/example-replay-v3.json` 通过（seed 42，360 tick，`ruleset-p3-3`，final `b7e8e88586061e81…`，initial `a0e0840c4cc31af9…`，6 checkpoints）；v3 快照含 `finalized`、`world.mainPath/secretCandidate/generation`。
  - `npm run test:smoke` 通过；50 种子 × 900 tick GreedyBot 快扫 0 错误（50 局均 timeout@900，floor 1；仅健壮性，不代表难度/通关率）。
  - Web：`npm run build:web` 与 `build:web:qa` 通过；`npm run qa:bridge` **13/13**（版本字段 `0.4.0/ruleset-p3-3/content-p3-2`，生产无 Bridge、QA 只读冻结 3 方法、暂停 tick 冻结）。
- `ci:quick` 两次均前 16 步 PASS 后 `web-perf` FAIL（testmode 28.2 / 27.8<50）；单独 `qa:perf` 曾 PASS 60.0/59.7/60.0，但连续浏览器回归后波动，旧提交在负载下 testmode 25.3 也失败（见质量报告 §10.3，非可复现的 P3-A 回归）。`qa:bridge` 13/13 与 E2E 单次 4/4+探针已复验。本轮未复跑：`verify_p1` 200 局重验收、`ci:full`、E2E 3 连、GPU/音频、稳定 Web 性能门禁；历史轮次结果见质量报告 §8/§9，不能当作 P3-A 复跑结果。未做真人试玩/平衡评审，不声明人类难度/通关率。
- 明确未实现（P3-A 后）：P3-B 36 件池道具/24 协同/3 套装与 Boss 完全体独立招式/阶段；P3-C 天使房/概率状态机、隐藏门爆破、诅咒/牺牲完整支付与奖励、商店 4 格；P3-D 3 结局、6 挑战、契约/修正器、每日/种子码/历史、档案/解锁、`ExplorerBot` 与批量矩阵。

## 14. Boss 阵容扩展规则版本与实测（ruleset-p3-4，2026-12-22，当前）

- 版本：`GAME_VERSION=0.4.1`、`RULESET_VERSION=ruleset-p3-4`、`CONTENT_VERSION=content-p3-3`；`SNAPSHOT_VERSION=snapshot-v3`、`DIGEST_VERSION=digest-v3`、回放 `replay-v3`。`ruleset-p3-3` 及更早回放由 `replay.gd` 以退出码 3 拒绝；`ruleset-p3-3` 的 P3-A 结果见 §13，不能当作当前规则结果。
- 规则/内容变更（详见 ADR 0005）：
  1. 6 层 Boss 各不相同：1-1 `boss` 泥沼巨像、1-2 `boss4` 腐沼巨蟾、2-1 `boss2` 霜铃守卫、2-2 `boss5` 霜羽雪鸮、3-1 `boss3` 熔核暴君、3-2 `boss6` 熔心炎兽；`bossEncounter` 为 `mud_guardian/mud_toad/frost_guardian/frost_owl/magma_guardian/magma_beast`；`bossForm` 为 `guardian/apex`（不是同一 Boss 的第二形态）。
  2. `Enemies.DEFS/BOSS_IDS/BOSS_NAMES` 扩到 6 Boss（19 个敌人 = 13 小怪 + 6 Boss）；新 Boss 血量 `boss4=50+floor*10`（1-2=70）、`boss5=60+floor*14`（2-2=116）、`boss6=90+floor*18`（3-2=198）；`boss5 fly=true`；原 3 Boss 数值/招式不变。
  3. `BossPatterns` 新增 `boss4`（tongue/bubbles/spawn）、`boss5`（feathers/gale/dive）、`boss6`（charge/nova/spawn）各 3 招；`NEW_MOVES` 为 `boss4: spawn`、`boss5: dive`、`boss6: charge`；`pick()` 仍只消费 `combat` 流，phase2 权重 ×1.15（`summon/spawn` 除外），`cooldown()` phase2 ×0.82；新 Boss 半血 phase2 与预警 kind（line/circle/summon）全部进入快照/回放；boss4 召唤 `frog`、boss6 召唤 `cinder`（场上上限 4）。
  4. 3 个新 Boss 均为 32×32 原创像素资产，6 帧/组（0..3 行走、4 攻击、5 受击），由 `extend_bosses.mjs → extend_actor_frames.mjs → refine_sprites.mjs` 生成；资产 222 张（基线/HD 各 222）、25 组 6 帧；`qa:sprites` 实测 222 张、>32 色 0、元数据不符 0、25 组互异 PASS。
- 确定性专项实测（本机 2026-12-22，`ruleset-p3-4`）：
  - `npm run test:guards`：**132/132**（静态检查，非运行时；P3 Boss 守卫扩为 6 Boss × 3 招式、18 处 `cdMin`，楼层守卫检查 6 层 Boss 各不相同；`--perf` 第 133 项当前环境 web-perf 仍未稳定通过，见质量报告 §10.3/§11）。
  - `npm run test:runtime`：unit **64/64**、scene **11/11**、prop **5/5**、boss **7/7**、perf **3/3**，共 **90/90**，0 引擎错误。`boss 7/7` 含：6 层 `boss6` 击败并出口 WIN（BOSS-01..06），以及 2/4 层 `boss4`/`boss5` 实际击败并观测 phase2/telegraph（新增 BOSS-07）。
  - `npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true、fast-check 500 次抽样通过（生成规则未改，但复跑覆盖新内容版本）。
  - 回放示例：`node scripts/cli/replay.mjs qa/replay/example-replay-v3.json` 通过（seed 42，360 tick，`ruleset-p3-4`，initial `c07ad2ba8489f34e2b924ba88b4f8c8ea09df7276dbc428faee7dabf85fb97f8`，final `cc6fa2fc0ec612b6a08ce78beb5b86319ad03191f2156de61ee2be7708f052d9`，6 checkpoints）。
  - `npm run test:p3-balance`：12 局 GreedyBot，0 error（timeout 9 / death 3，均停在 floor1；仅健壮性数据）；报告已按 `ruleset-p3-4` 重生成。
  - Web：`npm run build:web` / `build:web:qa` 通过（干净提交 `8598ec4`、`gitDirty=false`；生产 44,246,226 B / `bundleSha256=12bd062a…`；QA 44,246,230 B / `bundleSha256=8b3f9809…`）；干净构建上 `npm run qa:bridge` **13/13**（版本字段 `0.4.1/ruleset-p3-4/content-p3-3/digest-v3`；详见质量报告 §11）。
- 本次未复跑：`ci:quick`/`ci:full`、E2E 3 连、`verify_p1` 200 局重验收、真实 D3D11 GPU、WebAudio RMS、稳定 Web 性能门禁；P3-A 轮 `ci:quick` 两次在 web-perf 失败的记录仍见 §13/质量报告 §10.3。未做真人试玩/新 Boss 手感与平衡评审，不声明人类难度/通关率。
- 明确未实现（Boss 扩展后）：P3-B 36 件池道具/24 协同/3 套装、Boss 池奖励与角色初始物；P3-C 天使房/概率状态机、隐藏门爆破、诅咒/牺牲完整支付与奖励、商店 4 格；P3-D 3 结局、6 挑战、契约/修正器、每日/种子码/历史、档案/解锁、`ExplorerBot` 与批量矩阵。新 Boss 的第二阶段为通用半血增强，未做独立新形态美术/场景。

## 15. P3-B/C/D 完整版规则版本与实测（ruleset-p3-5，2026-12-23，当前）

- 版本：`GAME_VERSION=0.5.0`、`RULESET_VERSION=ruleset-p3-5`、`CONTENT_VERSION=content-p3-4`；`SNAPSHOT_VERSION=snapshot-v4`、`DIGEST_VERSION=digest-v4`、回放 `replay-v4`。`ruleset-p3-4` 及更早回放由 `replay.gd` 以退出码 3 拒绝；§14 的 `ruleset-p3-4` 数字是历史，不能当作当前结果。
- P3-B 确定性点（ADR 0008、`docs/item-catalog.md`）：
  1. 36 件池道具（8 主动/28 被动）、24 协同、3 套装（9 个唯一套件）、角色初始被动 `bond_flower/bond_horn`；新增 12 件池道具的池成员/权重/品质与图标覆盖。
  2. 新派生字段（`kbMul/activeCdMul/pickupRadiusMul/coinDropBonus/startBounces/setFroststar/setGlutton`）由 `BuildResolver.resolve` 固定顺序计算；新 hook（`guard` 的 on_room_enter、`spike/soulshard` 的 on_hurt、`coil` 的 on_kill、霜爆/连锁等）复用既有预算/深度；未新增直接 `Input` 或系统随机。
  3. 3 个新主动（mint/turret/lullaby）效果在 `ItemEffects.use_active`，炮台在 `tick_turret`；初始被动写入 `owned` 后走同一 `BuildResolver`。
- P3-C 确定性点（ADR 0006）：
  1. `Deals.angel_chance` 为 `0.5 + 0.2 × skipped` 封顶 `0.9`，本局买过恶魔后 `0`；每层 `start_floor` 在 `gen_floor` 后用 `generation` 流掷一次 `dealType` 并写入房间；`dealsSkipped` 在 `goto_next_floor` 中仅当未买且 `dealsDisabled=false` 时递增。
  2. 天使免费 2 选 1（选中后两报价都 `bought`、`dealPicked=true`、`floorDealBought=true`、`angelDealsTaken++`）；恶魔沿用容器支付；`notrade` 的 `dealsDisabled` 阻止 `activate_boss_exit` 解除 `sealed`。
  3. `clear_rocks` 只改 `G_ROCK→G_FLOOR`；`open_secret_if_bomb` 命中 `secretCandidate.fromCell` 时一次事务更新两侧 `doors`/门格/`hiddenFromMap=false` 与 `world.secretOpened=true`，重入返回 false。
  4. 诅咒房首次进入由 `Economy.pay_half_heart` 支付并 `grant_curse_rewards`（1 个 `risk` 基座 + 1 个上锁 `risk` 箱，`curseRewardGranted` 防重）；牺牲房 `try_sacrifice` 4 档，满档/生命不足不扣血；`cursePaid/curseRewardGranted/sacrifice` 均在 `Digest.ROOM_KEYS`。
- P3-D 确定性点（ADR 0007）：
  1. `Modifiers.resolve(contracts, challenge)` 排序/去重、CT-01+CT-05 互斥、未知 ID 报错；`*Mul` 相乘、delta/extra 相加、`startItems` 合并、`startRedHalf/tickLimit` 覆盖。`run_config.modifiers` 进入快照与回放；`GameState.make_player/start_floor/roll_item/roll_run_items`、`EnemySystem.make_enemy`、`Combat.drop_loot/activate_boss_exit`、`RoomRules.spawn_challenge_wave`、`main._finish_tick/_populate_room` 只通过 `Modifiers` query 读取。
  2. 5 契约 CT-01..CT-05、6 挑战固定种子/角色/参数（barehand/glasscannon/chainreaction/notrade/timed/eliterush）；`timed` 只计玩法 tick（`tickLimit=7200`），不读系统时钟。
  3. `Endings.resolve` 优先级 归一（任意套装）→ 清白者（无套装且 `devilDealsTaken==0`）→ 逃出地牢；`set_state(ST_WIN)` 写入 `ending`，并进入 `Digest` run、历史与 `final.ending`。
  4. `SeedCodec` 字符集 32、7 位载荷 + 1 位 mod 32 校验、`DD-XXXX-XXXX`；`Daily.seed_for = (sha256("duoduo-daily-v1:" + ruleset + ":" + date)[0..8] & 0x7fffffff)`，角色由 sha256 前 2 hex mod 角色数，每日 `unlockSetHash="daily:<ruleset>"`；每日无契约/挑战，模拟只持有固化整数种子与配置。
  5. `MetaStore` 只在 LIVE 读写 `user://profile.json` / `user://run_history.json`；CLI/回放不读取实时档案/时钟。`unlockSetHash = "unlock-v1:" + sha256(sorted(ids))`；档案/历史不进玩法摘要（但 `seenEnemies` 收集进 run 供 LIVE 档案更新）。
  6. `ExplorerBot` 只通过 `Controls.SCRIPT`；`qa/sim/sweep.mjs` 调用 `scripts/cli/sim.mjs`，原始 JSONL 在忽略目录，汇总与报告在 `docs/qa/p3-sweep-*`。
- 快照/回放变化：
  - `snapshot-v4` 的 `runConfig` 固化 `contracts/challenge/modifiers/unlockSetHash/dailyDate/settings`；`run` 新增 `dealsSkipped/angelDealsTaken/floorDealBought/ending/seenEnemies`；`world` 新增 `secretOpened`；房间字段新增 `dealPicked/curseRewardGranted`；`deals`/`dealsSkipped` 等与 P3-C/D 状态进入检查点。
  - `replay-v4` 头部可选 `dailyDate`，并固化 `contracts/challenge/modifiers/unlockSetHash`；`Replay.validate` 对旧 ruleset 返回 code 3。示例 `qa/replay/example-replay-v4.json` 为 seed 42/朵朵/ScriptedBot/360 tick/`ruleset-p3-5`，initial `504679e01ae57ae29becc5b1c15d0dd28c7c42f26b3175db76dd01e640e2bed4`，final `00938ae02a4379946e31bba43c409d67f4b80b881c3043fd105709ed59c72001`，6 checkpoints。
- 本机实测（2026-12-23，`ruleset-p3-5`）：
  - `npm run test:guards`：**135/135**（静态检查，非运行时；新增 P3-C/D 元系统/界面与 P3-B 计数/图标检查）。
  - `npm run test:runtime`：unit **75/75**、scene **11/11**、prop **5/5**、boss **7/7**、perf **3/3**，共 **101/101**，0 引擎错误。unit 新增 `P3B-ITEMS-01/P3B-ACTIVE-01/P3C-DEAL-01/P3C-BOMB-01/P3C-SACRIFICE-01/P3C-CURSE-01/P3D-MOD-01/P3D-ENDING-01/P3D-SEED-01/P3D-META-01/P3D-BOT-01`；`P3B-ITEMS-01` 与 `P3B-ACTIVE-01` 覆盖 36/8/24/3、新主动、角色初始物；BOSS-07 的测试 Boss 单独放大血量以观测预警（不改变正式数值）。
  - `npm run test:prop`：500 种子 × 6 层 = **3000 层**，`violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true；fast-check 500 runs PASS。
  - `npm run test:smoke`：PASS（测试模式 36 道具/24 协同/3 套装；900 tick）。
  - `npm run qa:sprites`：**234 张 / 25 组 × 6 帧 PASS**；`npm run qa:hero-art`：PASS（36/36）。
  - `npm run test:p3-sweep`：小矩阵 26 局（3 角色 × 5 种子 ExplorerBot 基线 + 6 挑战 + 3 契约 + 2 每日，maxTicks 2400）；原始 JSONL 在 `qa/reports/p3/`（忽略），汇总/报告 `docs/qa/p3-sweep-report.md`、`p3-sweep-summary.json`、`p3-sweep-runs.csv`（Bot 是规则代理，不代表人类）。
  - `npm run test:p3-balance`：重跑小样本 GreedyBot 报告（结果见 `docs/qa/balance-report.md`，仅健壮性）。
- 本轮未复跑：浏览器 E2E-09～13、`ci:quick`/`ci:full`、`verify_p1` 200 局重验收、真实 D3D11 GPU、WebAudio RMS、稳定 Web 性能门禁；Web 构建与只读 Bridge 复验见质量报告 §13。未做真人试玩/平衡评审，不声明人类难度/通关率。
- 已知限制：部分新协同/被动（stormchain/thornburst/turretlink/frostsoul 等）只有组合断言或静态接线，未逐件独立场景；诅咒房进入支付由 `_enter_room` 代码路径 + 奖励 unit 覆盖，未新增完整浏览器场景；标题/档案/种子码 UI 只做静态守卫与单元级路径检查，未做真实浏览器点击回归。

---

## 16. P3-L 与 P3 质量缺口（v0.6.0 / ruleset-p3-6 / content-p3-5，2026-12-23）

- **版本**：`GAME_VERSION=0.6.0`、`RULESET_VERSION=ruleset-p3-6`、`CONTENT_VERSION=content-p3-5`；`snapshot-v5` / `digest-v5` / `replay-v5`。旧 `ruleset-p3-5` / v4 回放由 `Replay.validate` 退出码 3 拒绝；`qa/replay/example-replay-v5.json` 重录。
- **新增确定性内容**：
  - 隐藏角色 `tangtang`（糖糖，2 红心容器，伤害 2.0，射速 0.50s，移速 162）；`bond_candy` 进房 0.8 秒护盾、移速 +12；`GameState.unleash_rage` 糖糖分支清弹、无敌、伤害并减速 3 秒。
  - `MetaStore` profile 新增 `unlockedCharacters`（默认三基础角色）；`wins >= 1` 解锁糖糖。标题选角/`selChar` 只使用已解锁角色；`Daily.character_for` 仍只用 `Characters.base_ids()`（3 个基础角色），每日种子因 `RULESET_VERSION` 变化而更新。
  - 宝库房 `vault`：`VAULT_MIN_FLOOR=2`、`VAULT_CHANCE=0.25`、每层≤1、只从 off-main 死路候选生成；生成期消费 `generation` 流；进入扣 1 钥匙并写 `vaultPaid=true`；首次 populate 发 `boss` 池 + `risk` 池各 1 个基座；重入不再扣费/发奖。`generation.rolls` 增加 `vault`。
  - 雷暴套装 `storm`（`thunder`/`coil`/`battery`）：`BuildResolver` 写 `setStorm`；雷击额外 1 个目标、`_chain_lightning` 额外 1 个目标；`RoomAffixes` 新增 `fierce`（凶暴，敌人伤害 +1，min_floor 2）。
  - `Contracts.DEFS` 增加 `points`（CT-01=2、CT-02=1、CT-03=2、CT-04=1、CT-05=2）及 `total_points`；仅影响标题 HUD 展示，不进入玩法摘要。
  - 质量修复：`setFroststar + syn:snowstorm` 同次击杀只触发一次 `_frost_explosion`；诅咒房进入支付场景断言（`SCENE-12`）补齐。
- **快照/回放变化**：`Digest.ROOM_KEYS` 新增 `vaultPaid`（`snapshot-v5`）；`world` 仍由生成器产生 `code/chapter/generation`；`runConfig` 结构不变。`replay-v5` 头部字段沿用 v4 集合（含 `dailyDate`），schema/示例同步升级。因为宝库生成会消费 `generation` RNG，旧种子的楼层布局不再保证与 v0.5.0 相同（版本升级已声明）。
- **本机实测**（2026-12-23）：
  - `npm run test:guards` **135/135**；`npm run test:runtime` **110/110**（unit 83、scene 12、prop 5、boss 7、perf 3），0 引擎错误。
  - `npm run test:prop` 500 种子×6 层 = 3000 层 0 违反，fast-check 500 runs PASS；`npm run test:smoke` PASS（36 道具/24 协同/4 套装）；`qa:sprites` **246 张 / 27 组**；`qa:hero-art` **48/48**；`qa:bridge` **13/13**；P3-D E2E-09～13 **5/5**。
  - 示例回放 `qa/replay/example-replay-v5.json`：seed 42 / 朵朵 / ScriptedBot / 360 tick，initial/final 摘要按 v5 重录，final `e33ce5009c2b9f07179fffbef3827650812958e74d9811016fe56f1cba13895f`，6 checkpoints。
- **未验证/边界**：深层模式、AI 失败分诊、真人试玩、平衡评审、p3-sweep/p3-balance 重跑、nightly、跨平台确定性、GPU/音频/实体手机未做；v0.5.0 报告仅为历史 Bot 样本。P3-D E2E 用例 repeat=1（关键路径仍默认 3 连）。

## 17. P4 改进（v0.7.0 / ruleset-p4-1 / content-p4-1 / snapshot-v6 / digest-v6 / replay-v6，2026-12-25）

- **版本与格式**：`GAME_VERSION=0.7.0`、`RULESET_VERSION=ruleset-p4-1`、`CONTENT_VERSION=content-p4-1`；快照/摘要/回放升至 `snapshot-v6 / digest-v6 / replay-v6`（`qa/replay/replay-v6.schema.json`，示例 `qa/replay/example-replay-v6.json`）。旧 `example-replay-v5.json` 保留为版本不匹配拒绝样本（退出码 3）。
- **规则行为变化（入摘要）**：
  - 每日固定池：`_build_run_config` 在 `dailyDate` 非空时保留 `daily:<ruleset>` 哈希，不再被本地档案解锁哈希覆盖；`main._start_run` 对每日注入 `Items.all_ids()`（全 48 件），LIVE/CLI/不同档案初始状态一致；`runConfig.deep` 与 `run.deepMode` 新增进摘要，`room.layout` 新增进房间快照。
  - 魂心/红心：伤害先扣魂心；魂心完全吸收伤害时不触发 `Depth.on_hurt`（不破连击）；玻璃心额外半格只在伤害穿透到红心时追加；死亡条件 `redHp<=0 && soulHp<=0`；`can_pay_half_heart` 要求支付后至少剩 1 半格。
  - 拾魂罐删除 `on_kill` 回魂心，仅保留 `on_room_clear`；挑战 `startItems` 写入 `owned` 同时 `mark_item_used`，不再被池重复抽到。
  - 新内容：48 道具/30 协同/5 套装（魂织）；冰面滑行（`p.slideT/slideX/slideY`）、熔岩踩踏伤害；6 种新敌人行为；Boss 二阶段补齐 1-1 并加入专属二阶段层；深层模式（`deep_mode`、`DEEP_MAX_FLOOR=12`、`Floors.def` 深层层数取模循环）。
- **纯表现/输入（不进摘要）**：`SettingsStore`（`user://settings.json`：音量/震动/全屏/测试模式/新手提示）不进入 `run_config`/快照；`GameState.pausePage/pauseItemPage/settingsOpen/settingsCursor/archivePage/tutorialT` 为界面字段不进摘要；鼠标瞄准/左键射击只在 `Controls.MODE_LIVE` 生效，SCRIPT/REPLAY 恒为 false；手柄映射运行时注入 InputMap，不改变脚本/回放输入事件；音频分区/音量只影响播放；HUD 重排、构筑页、图鉴分页、新手提示均为纯绘制。
- **回放示例（重录并回放通过）**：seed 42 / 朵朵 / ScriptedBot / 360 tick，initial `b1339222765255c82d6f0b18a790d3ac48546f9fcdb557dc524d29fba79851d4`，final `f9bd149cd33e176f1729611567b310cbd5be0e60c3995e87e02b9ad1423d4551`（6 checkpoints，result=timeout）。
- **随机流边界**：全部新玩法随机仍走 `combat`/`loot`/`generation`/`bot` 命名流（回声/溅射使用 `combat`；jackpot 金币判定使用 `loot`；房间模板选择/贴图使用 `generation`；Bot 规避不消费随机流）；`presentation` 仍仅用于表现与音频抖动。
- **实测**：见 `docs/qa/quality-report.md` §16（守卫 143/143、runtime 124/124、prop 3000 层 0 违反、smoke PASS、sprites 258、hero-art 48/48、E2E 17/17、bridge 13/13）。

## 18. P6 玩法/体验改进（v0.8.3 / ruleset-p6-4 / content-p6-4 / snapshot-v6 / digest-v6 / replay-v6，2026-12-27）

- **版本**：`GAME_VERSION=0.8.3`、`RULESET_VERSION=ruleset-p6-4`、`CONTENT_VERSION=content-p6-4`；快照/摘要/回放结构保持 `snapshot-v6 / digest-v6 / replay-v6`（P6.1 移除 run 的 `combo/comboT/bestCombo`，P6.2 无格式变化；P6.3 改变生成/隐藏房与道具池内容、不改快照字段；`player.itemStacks` 随玩家字典进入快照）。
- **本局池确定性**：`ItemPools.roll_run_pool(seed, Items.all_ids(), 36)` 只用整数 FNV/混合哈希排序取前 36 件，不消费任何玩法 Rng 流；`roll_run_items` 将未抽中本局池与未解锁道具标 `_used=true`；`roll_item` 先取未用本局池道具，全部获得后按池/本局池优先重复抽取 `stack:true` 的可叠加被动，无候选才余烬。
- **P6.1/P6.2 行为变化**：连击/评级/里程碑移除；32 件数值型被动通过 `itemStacks` 叠层；门洞 `door_grace` 走廊只影响玩家碰撞且锁房失效；贪心偶像 `coin_drop_bonus +=0.08`；商店 `refresh_prices` 在进店与购得道具后按当前幸运/折扣重算未购价格；`ProjectileSystem.tear_damage_preview/tear_interval_preview/tear_count_preview` 与 `fire_tear` 共用同一公式（HUD/暂停显示与实际一致）。
- **交易概率**：`Deals.angel_chance(devil_taken, skipped, no_hit_rooms, hits)` 纯函数；HUD/暂停 `Deals.display_angel_chance()` 未定时等于公式值（`P6-AUDIT-02` 固定 0.61 情景），Boss 清场 `Combat.activate_boss_exit` 按同一参数调用 `Deals.roll_type` 掷出；确定后面板显示 100%/0%（已定）；`call Deals.roll_type` 阈值已用固定种子核对。
- **P6.3 真隐藏房与炸弹**：生成器 `_secret_candidate_record` 为每个锚点记录 `entries`（锚点房间/方向/门格 + 隐藏房反方向门格）；隐藏房初始 `doors` 全 false 且 `hiddenFromMap=true`，不连入房间图（生成审计豁免未开启隐藏房连通，但检查每个 entry 锚点/方向/门格及初始无门）；小地图 `MinimapView.build` 在关联锚点清房后为隐藏房输出 `clue:true/icon:"crack"`，`open_secret_if_bomb` 命中任一 entry 门格范围后连接对应双向门、清裂纹并置 `hiddenFromMap=false/secretOpened=true`。炸弹机制：`PickupSystem.bomb_landing_point` 纯函数沿瞄准射线 3px 步进检查实体格（最远 84px）；`Combat.explode_bomb` 依 `tossglove/minerhelmet/thermite/shockfuse/clusterfuse` 触发投掷落点、矿工帽 `loot` 掉落、热熔粉固化+余烬区（`emberT/X/Y/Tick`，玩家 tick 结算 `combat` 伤害）、震荡眩晕/打断/清 `ward`、集束 6 破片（`ProjectileSystem.tear_damage_preview*0.6`）+ 连锁压引信；宝箱在半径 +1 格内被炸开并按 `apply_item`/金币结算。新增道具均走既有 `combat`/`loot` 流，不新增随机流。
- **随机流边界**：新道具/机制使用 `combat`（暴击/条件触发）与 `loot`（掉币/魂心/刷新/奖励）；`generation` 用于生成/交易类型/词缀；`bot` 仅 Bot；`presentation` 纯表现；`roll_run_pool` 不用 Rng；HUD 预览函数不消费 Rng。
- **示例回放（重录并回放通过）**：`qa/replay/example-replay-v6.json`（seed 42 / 朵朵 / ScriptedBot / 360 tick / `ruleset-p6-4` / `content-p6-4`），initial digest `aeada42ef35f5ed293150dcd2ac09eaed554c794b075e00a19d59920f7272460`，final digest `a4cd78cc3c2d554f6e240e33aec959e63d00d3843b571ba200c526420b72084b`，6 checkpoints，result=timeout；旧 `example-replay-v5.json` 保留为版本不匹配拒绝样本。
- **实测（0.8.3，干净工作区 `5c9dcb6`）**：`test:guards` **140/140**；`test:runtime` **140/140**（unit 113 / scene 12 / prop 5 / boss 7 / perf 3，0 引擎错误；新增 `P6-BOMB-01/02/03`）；`test:prop` 500 种子×6 层=3000 层 0 违反 + fast-check 500 runs PASS；`test:smoke` PASS（85 道具）；`qa:sprites` 343 张/`qa:hero-art` 96/96 PASS；Web 两套构建成功（生产 45,732,494 B / `a9cf09f0…`；QA 45,732,498 B / `af3999a1…`）、`qa:bridge` 13/13、`test:e2e` 18/18；balance 12 局 0 错误（0 通关/7 死亡/5 超时）、sweep 29 局 0 错误（0 通关/11 死亡/18 超时，Bot 代理）。**未重跑**：截图重拍、浏览器附加脚本、正式真人试玩、verify_p1 --web、CI nightly、跨平台。
