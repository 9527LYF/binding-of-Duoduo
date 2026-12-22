# ADR 0007：修正器、挑战/契约、结局与局外最小闭环

- 状态：已采纳（v0.5.0 / `ruleset-p3-5` / `content-p3-4`）
- 范围：P3-D 全部；UI 入口、CLI、档案/历史与批量仿真

## 决策

### Modifiers / 契约 / 挑战

- `systems/modifiers.gd` 是唯一汇合点：`resolve(contracts, challenge)` 按契约 ID 排序去重、检测 `Contracts.EXCLUSIVE`（CT-01 + CT-05 互斥）和未知 ID，合并参数到冻结的 `modifierSet`；`*Mul` 相乘，`startBombsDelta/redContainersDelta/enemyDmgAdd/eliteExtra` 相加，`startItems` 合并，`startRedHalf/tickLimit` 覆盖。
- 5 个契约：CT-01 硬化（敌 HP ×1.25、敌伤 +1）、CT-02 匮乏（初始炸弹 -1、金币掉落 ×0.75）、CT-03 诅咒缠身（首层起 1 层诅咒，`generation` 流）、CT-04 精英压迫（精英 +1、精英 HP ×1.2）、CT-05 易碎契约（红心容器 -2 半格、伤害 ×1.3）。
- 6 个挑战：`barehand`（禁抽池，敌 HP ×0.85）、`glasscannon`（2 半格容器、伤害 ×2）、`chainreaction`（初始 explosive + pierce、敌 HP ×1.1）、`notrade`（`dealsDisabled`）、`timed`（`tickLimit=7200`，60Hz 玩法 tick）、`eliterush`（精英 +2、精英 HP ×1.3、敌 HP ×1.1）。每个挑战带固定种子与固定角色（均为朵朵，seed 20261222–20261227）。
- 修正器只通过 `Modifiers.active()/flag()/num()/int_param()` 读取：`GameState.make_player/start_floor/roll_item/roll_run_items`、`EnemySystem.make_enemy`、`Combat.drop_loot/activate_boss_exit`、`RoomRules.spawn_challenge_wave`、`main._finish_tick/_populate_room` 均已接线；`run_config.modifiers` 进入摘要/回放，不散落 if。

### 结局

- `Endings.resolve(player)`：任意 `sets` 非空 → `归一`；无套装且 `devilDealsTaken == 0` → `清白者`；其余 → `逃出地牢`。在 `GameState.set_state(ST_WIN)` 写入 `ending`，并进入 `Digest` run、历史、`final.ending` 与 WIN HUD。

### 种子码与每日

- `SeedCodec`：字符集 `0123456789ABCDEFGHJKMNPQRSTVWXYZ`（32 字符，去掉 I/L/O/U），7 位 5-bit 载荷 + 1 位前 7 位字符值和 mod 32 的校验位，格式 `DD-XXXX-XXXX`；`encode` 夹取 31 位非负整数，`decode` 去空白/连字符并转大写、返回 `{ok,seed,error}`；非法长度/字符/校验/越界原地报错不开始。
- `Daily`：`seed_for(date_utc) = (SHA-256("duoduo-daily-v1:" + RULESET_VERSION + ":" + date_utc) 前 8 hex) & 0x7fffffff`；`character_for` 取 SHA-256 前 2 hex mod 角色数；`config_for` 返回 `seed/character/dailyDate/unlockSetHash="daily:" + ruleset`。每日固定角色、无契约、无挑战；界面用显式 UTC 日期，进入模拟后只持有整数种子和固化配置，不读时钟。

### 档案 / 历史 / 解锁

- `MetaStore` 只在 LIVE 流程调用；`user://profile.json` 与 `user://run_history.json` 均写 `.tmp` 后 rename（原子写），损坏 JSON 备份为 `.corrupt` 并回到默认；历史最多 50 条，`append_history` 裁剪最旧。
- 档案字段：`discoveredItems/Enemies/Rooms`、`endings`、`bestChallenges`、`unlockedItems`、`runs/wins`。默认解锁 33/36，锁定 `turret/lullaby/coil`；`evaluate_unlocks` 按胜场 ≥1、局数 ≥3、发现道具 ≥12 依次解锁；`unlockSetHash = "unlock-v1:" + sha256(sorted(ids))`。
- LIVE `main._start_run` 开局时读取/规范化/评估档案，把 `unlockedItems` 写入 run 配置；`_finish_tick` 在 WIN/DEATH 时经 `_record_meta_run` 每局只记录一次历史并更新档案（CLI 仿真/回放不读写实时档案，`unlock-profile` 只影响 `unlockSetHash` 的 fixture 标记）。

### ExplorerBot 与批量仿真

- `cli/bots.gd` 的 `ExplorerBot extends GreedyBot` 仅覆盖 `_choose_exit_dir`：BFS 连通未访问房间，按 `treasure/shop/challenge/secret/curse/sacrifice/elite/item/combat/deal/boss` 价值优先级与距离选择下一房间；战斗/交互复用 GreedyBot；只通过 `Controls.SCRIPT` 注入。
- `qa/sim/matrix.json` + `qa/sim/sweep.mjs`（`npm run test:p3-sweep`）：矩阵为 3 角色 × 5 种子 ExplorerBot 基线 + 6 挑战 + 3 契约 + 2 每日（26 局，maxTicks 2400）；调用 `scripts/cli/sim.mjs`，原始 JSONL 写 `qa/reports/p3/`（忽略），汇总写 `docs/qa/p3-sweep-summary.json` / `p3-sweep-runs.csv` / `p3-sweep-report.md`，含 commit、环境、矩阵、原始 SHA-256 与限制。Bot 是规则代理，不代表人类通关率。

### UI 入口

- 标题页新增动作（`project.godot` + `Controls.ALL_ACTIONS`）：`1` 契约预设循环、`2` 挑战循环、`3` 每日（UTC 今日/关）、`4` 档案/历史面板、`5` 种子码输入；Enter 确认/ESC 取消种子码。HUD 标题显示当前元信息；胜利页显示结局与条件；暂停页显示种子码/模式；档案面板显示局数、胜场、图鉴、解锁与最近历史。
- 文本输入仅由 `controls.gd._input` 收集允许字符（唯一直接输入入口），不写入玩法代码；种子码在确认时经 `SeedCodec.decode` 校验。

## 兼容性与证据

- 新 `snapshot-v4` / `digest-v4` / `replay-v4`；`Config` 升到 `0.5.0 / ruleset-p3-5 / content-p3-4`；旧规则回放退出码 3。
- 断言：`P3D-MOD-01`、`P3D-ENDING-01`、`P3D-SEED-01`、`P3D-META-01`（含历史裁剪/损坏恢复/解锁）、`P3D-BOT-01`；静态守卫 135/135（含 3 条 P3-C/D 新守卫与界面守卫）。
- CLI 已冒烟：`--challenge=notrade`、`--daily=2026-12-22`、`--seed-code=DD-0000-01AB`、`--seed=42 --contracts=CT-01 --bot=explorer`；小矩阵报告由 `npm run test:p3-sweep` 生成。
- 未在本轮执行浏览器 E2E-09～13（Web 构建/只读 Bridge 的干净复验见质量报告；标题/档案/种子码 UI 只做了静态守卫与单元级路径检查，未做真实浏览器点击回归）。
