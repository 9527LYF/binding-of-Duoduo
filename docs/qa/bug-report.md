# 缺陷记录

> 更新：2026-12-23（P3-L + 质量缺口后；新增 BUG-0016 已修复）。状态：Open / 待验证 / Closed。级别：S1 阻塞 / S2 严重 / S3 一般 / S4 轻微。
> P3-S 已关闭 BUG-0004（权重池/不放回/池空降级）与 BUG-0005（分支房漏 finalize）；P3-A 新增 BUG-0015（生成器 v2 早期死路/候选不足，已在提交前关闭）；BUG-0008/0009 为 P2 已修复项在本表的补记。
> 本表只列有源码或实测证据的条目；未复现的推断标注「待验证」，不写成已确认缺陷。

## 1. 缺陷模板

```markdown
### BUG-<编号> <标题>

- 状态：Open / 待验证 / Closed（修复提交 / 日期）
- 级别：S1 / S2 / S3 / S4
- 发现日期：YYYY-MM-DD
- 影响版本：commit / 环境
- 复现步骤：
  1. ...
- 期望结果：
- 实际结果：
- 证据：日志 / 截图 / 脚本 / 代码位置
- 关联用例：TC-xxx
- 根因与修复：
- 回归验证：
```

## 2. 开放问题与已知技术债（P0/P1）

### BUG-0001 玩法随机源未统一，同种子不可复现

- 状态：**Closed**（P1 修复，2026-12-22）
- 级别：S2
- 影响版本：P0 基线（commit 见仓库历史）
- 证据（修复前）：`game/autoload/rng.gd` 中 `math_random()` 直接委托 `_native.randf()`；静态扫描 21 处 `Rng.math_random()` 调用，其中 11 处影响玩法（`game_state.gd:77`、`enemy.gd:25/278/423`、`pickups.gd:73/79/85`、`combat.gd:45/144/147/202`），明细见 P0 审计记录。
- 修复：重写 `rng.gd` 为 `generation/combat/loot/bot/presentation` 命名流 + SHA-256 域分隔派生；全部玩法调用改为显式流；表现调用走 `presentation`；`math_random`/`seed_run` 已删除；静态守卫 `math_random|seed_run` 命中 0。
- 回归验证：`verify_p1.mjs` P1-DET-01/02/03/04、P1-REPLAY-01/02 通过（同种子 3 次摘要一致、presentation 额外消耗 100 次/ tick 摘要不变、回放一致）；守卫通过。详见 `docs/determinism.md` §9。
- 关联用例：TC-DET-001 / TC-DET-002 / TC-DET-003 / TC-DET-005。

### BUG-0002 输入直接耦合 `Input` 单例，无输入抽象

- 状态：**Closed**（P1 修复，2026-12-22）
- 级别：S2
- 证据（修复前）：`player.gd` 11 处 + `main.gd` 19 处，共 30 处直接 `Input.is_action_*`。
- 修复：新增 autoload `Controls`（`LIVE/SCRIPT/REPLAY`）；`main.gd`/`player.gd` 全部改走 `Controls`；输入动作迁入 `project.godot` `[input]`；`Controls._input` 缓冲浏览器帧间极短按键。静态守卫确认仅 `autoload/controls.gd` 可调用 `Input.is_action_*`。
- 回归验证：`verify_p1.mjs` P1-IN-01（SCRIPT 与 REPLAY 逐 tick 动作快照文件字节一致）、P1-WEB-01（真实键盘 Enter/P 驱动与暂停冻结 tick 通过）；守卫通过。
- 关联用例：TC-IN-001 / TC-WEB-008。

### BUG-0003 开局种子来自原生 RNG 且未记录

- 状态：**Closed**（P1 修复，2026-12-22）
- 级别：S2
- 证据（修复前）：`game_state.gd:77` `seed = int(Rng.math_random() * 0xFFFFFF)` 后 `Rng.seed_run(seed)`；界面与工具链未显示/保存种子。
- 修复：`GameState.new_run(char_id, run_seed=-1, cfg={})` 显式接收种子；仅 `run_seed<0` 时在开局点用 `Crypto` 生成一次 24 位种子并保存在 `GameState.seed`；HUD/暂停/死亡/胜利页显示种子，暂停/结算页 `C` 复制纯数字种子；回放头部固化 `seed`。
- 回归验证：`P1-CAP-01`、`P1-REPLAY-01/02`（回放使用文件固化种子）、`P1-WEB-01`（Bridge `getState.seed` 为数值并与开局一致）。

### BUG-0004 `roll_item()` 逆序固定发牌且池空恒返回 `dmg`

- 状态：**Closed**（P3-S 修复，2026-12-22）
- 级别：S3
- 证据（修复前）：`game/autoload/game_state.gd` 的 `roll_item()` 忽略 `_where`，取 `avail[avail.size() - 1]`，池空 `return Items.by_id("dmg")`；`game/data/items.gd` 注释已标明权重在原型中失效。实际结果：18 件道具按列表逆序固定发放，权重/品质/池定义不起作用，抽完 18 件后永远返回「叉子」。
- 修复（P3-S）：
  - 新增 `data/item_pools.gd`（5 主池 treasure/shop/boss/deal(devil|angel)/risk + 池别名/成员/品质×基础权重纯函数 `weighted_index`）；
  - `GameState.roll_item(where)` 改为按池过滤未用道具、`Rng.randf("loot")` 加权抽取、抽中标记 `_used=true`（全局不放回）；池空 `poolExhausted += 1` 并返回 `Items.FALLBACK`（余烬：+3 金币 +1 炸弹），不再冒充道具；
  - 24 件池道具（原 18 + 3 主动 + 3 被动）都声明所属池；池为空/权重和退化为 0 的边界在单元断言内验证。
- 回归验证：`P3-POOL-01/02/03`、`BUILD-02`（treasure 池连续 24 次抽满且不重复、第 25 次显式 fallback + `poolExhausted=1`）、`BUILD-03`；静态守卫 `P3 改牌` 检查不再含 `avail[avail.size() - 1]`。
- 关联用例：TC-P3-POOL / TC-P3-BUILD。

### BUG-0005 追加分支房不参与类型分配与装饰（P3-S 已修复）

- 状态：**Closed**（P3-S 修复，2026-12-22；P1 运行时复现，2026-12-22）
- 级别：S3
- 证据（修复前，源码）：`game/systems/dungeon_generator.gd` 在补齐分支房之前固化 `all_rooms = rooms.values()`，后续类型分配/装饰/词缀循环只遍历旧 `all_rooms`；P1 审计 40 种子 × 3 层 = 120 层中 49 层触发分支追加，追加房间全部 `decorationTiles=0` 且 83 间保持 `combat`（详见 P2 质量报告 §3 记录）。
- 修复（P3-S）：`gen_floor` 在普通房与 40% 分支房都补完后才执行 `var all_rooms: Array = rooms.values()`，之后进行 Boss 选取、类型分配（item/treasure/shop/secret/challenge/elite）、装饰与词缀；追加的 Boss 旁 `deal` 房在装饰后单独挂接，`decorate_room` 不再在生成期调用 `roll_item`（基座/宝箱改为首次进房生成）。
- 回归验证：P3-S 属性套件 500 种子 × 3 层 = 1500 层生成审计 0 违反（含起始房 BFS 连通性、门/回门/边界/装饰格越界、交易房/商店/基座位置、分支房装饰）；`qa_test_runner` prop 5/5 PASS（44.5s）；`verify_p1` 生成审计用例与 `sim --audit=generation` 复跑通过。
- 关联计划：P3-A 的更大种子图扫描与 `INV-GEN` 不变量（本项已在 P3-S 提前修复）。

### BUG-0006 主循环随渲染帧推进，无固定 tick / 摘要 / 回放

- 状态：**Closed**（P1 修复，2026-12-22）
- 级别：S3
- 证据（修复前）：`main.gd` `step(clampf(delta, 1/240, 1/20))`；无固定步长、摘要、回放、失败包。
- 修复：`main._process` 改为固定 60Hz 累积器（每帧最多 8 tick）；`RunSession` 逐 tick 驱动同一 `step()`；新增 `snapshot-v1/digest-v1`、检查点、`replay-v1`、`sim/replay` CLI 与失败包。
- 回归验证：`P1-DET-01/02/03/04`、`P1-REPLAY-01/02`、`P1-MUT-01/02/03`、`P1-TRACE-01`、`P1-FAIL-00/01/02`。
- 关联用例：TC-DET-002 / TC-DET-003 / TC-DET-004。

### BUG-0007 无头 `--smoke` 只打印不断言

- 状态：**Closed**（P1 修复，2026-12-22）
- 级别：S4
- 证据（修复前）：`--smoke` 退出码 0 但只打印，无断言。
- 修复：`--smoke` 由 `CliRunner` 复用 `RunSession` 执行固定种子 12345 的 900 tick 脚本场景（进入 combat 房、精英词缀、炸弹/主动/冰冻/协同路径），对楼层、击杀、峰值敌弹、粒子/特效、玩家坐标有限性、结束状态做断言；失败打印原因并退出码 1。
- 回归验证：`godot --headless --path game -- --smoke` 实测 `smoke: PASS`、退出码 0，无 `SCRIPT ERROR/ERROR`。

### BUG-0008 `web_perf.mjs` 只采样不门禁，无基线/环境指纹

- 状态：**Closed**（P2 修复，2026-12-22；本表补记）
- 级别：S4
- 证据（修复前）：`qa/tools/web_perf.mjs` 仅打印帧率文本；`config-guards.mjs --perf` 的 `fps ≥ 50` 检查需要外部 JSON；P1 未采集新性能基线。
- 修复（P2）：`web_perf.mjs` 写 `qa/reports/web_perf/perf.json`（环境指纹 + idle/play/testmode 帧间隔/FPS/slowFrames），`config-guards.mjs --perf` 校验三模式 ≥50fps；`ci:quick/full` 已接入门禁；P2 干净构建轮 idle 60.0 / play 58.3 / testmode 56.7。

### BUG-0009 `coin` HUD 图标非整数倍缩放

- 状态：**Closed**（P2 修复，2026-12-22；本表补记）
- 级别：S4
- 证据（修复前）：`npm run qa:sprites` 输出：`HUD _icon 可解析 13 处，非整数缩放损失比 1 - coin: 10x10 -> 24.00x24.00 (rx=2.4 ry=2.4)`。
- 修复（P2）：HUD 资源/道具图标改为整数倍缩放并恢复 bomb/key 图标 24px；P3-S 前复跑 `qa:sprites`：`HUD _icon 可解析 42 处，非整数倍/失比 0 处`。

### BUG-0010 基线心形精灵含少量低透明度像素（待确认是否设计意图）

- 状态：待确认（观察项）
- 级别：S4
- 证据：`npm run qa:sprites` 输出「半透明(0<a<255): 2 张含, 合计 112 像素」；逐像素核对为低分辨率 `game/assets/sprites/heartEmpty.png`（64 像素，alpha 1–3）与 `heartFull.png`（48 像素，alpha 0/1/3/8/255）。高清 `sprites_hd` 心形与 12 张角色 HD 的 `semi=0`。
- 影响：低分辨率素材在硬边放大时可能出现极轻微描边杂色；是否需要清理待美术确认。

### BUG-0011 无头运行退出时报告若干 ObjectDB 实例泄漏警告

- 状态：Open（观察项；P1 已排查但未定位根因，不影响退出码）
- 级别：S4
- 证据：P0 `--smoke` 偶见 `WARNING: 2 ObjectDB instances were leaked at exit`；P1 无头 sim/replay 部分运行偶见同类警告（实测 2–10 个实例不等，次数不稳定）。`--verbose` 下未稳定复现 `Leaked instance` 明细；进程退出码 0，stdout/stderr 无 `SCRIPT ERROR/ERROR`；`verify_p1.mjs` 包装器只把 `ERROR/SCRIPT ERROR/Parse Error/USER ERROR/Failed to load script` 判为未预期引擎错误，因此不把该 WARNING 计为失败。
- 影响：仅进程退出阶段警告，未见影响局内逻辑或 Web 运行；P2 实测 `--qa-suite` 偶发 12/18/21/25/27/42 个实例 WARNING，原因仍未定位，作为观察项保留；不影响退出码（无 `ERROR/SCRIPT ERROR`）与验收结论。

### BUG-0012 Boss 被击退推入墙体后永久卡死，泪弹无法命中

- 状态：**Closed**（P1 验收缺陷修复，2026-12-22；提交见仓库历史）
- 级别：S1（阻塞 Boss 房，无法继续游戏）
- 发现日期：2026-12-22
- 影响版本：P1 验收构建（`ruleset-p1-1`，生产构建 `f20a90aa…`）；Web 与无头 CLI 共用同一逻辑代码
- 复现步骤：
  1. 进入 Boss 房，站在 Boss 右侧持续向左射击，把 Boss 压到左墙边；
  2. 继续射击，泪弹的击退把 Boss 中心推入墙体；
  3. 停止射击后尝试从任意方向攻击，Boss 不再移动，泪弹在墙前销毁，生命/核心不再下降。
- 期望结果：击退不能把敌人中心推进实心格；即使因异常状态进入实心格，也应能脱困并继续被命中。
- 实际结果：Boss 中心进入墙体后，`_move` 的 x/y 两轴都因中心位于实心格而被拒绝，Boss 永久冻结；泪弹在墙前 `probe=r+2` 处销毁，无法命中。
- 证据：
  - 修复前临时探针（`godot --headless --path game -- --cli=boss-wall`）：`boss_x=-5.49 min_x=-5.49 tile=16 solid_now=true solid_ticks=416 max_depth_ticks=416 stuck_ticks=228 hits=2 damage=3.75`（420 tick 内仅 2 次命中，伤害停在 3.75）。
  - 修复后同一探针：`boss_x=17.07 min_x=16.00 solid_max_run=0 hits=15 damage=28.13 escaped_tick=10`，`boss-wall: PASS`；人为把中心放到 `x=-6.0` 后 10 tick 内回到可行走区域。
  - 根因代码：`game/systems/combat.gd` 的 `hit_enemy` 对 Boss 也累加 `kbx/kby`；`game/scenes/entities/enemy.gd` 的 `_tick` 直接 `x += kbx*dt`，未做碰撞检查；`_move` 只检查中心点，中心进入实心格后两轴都被判实心。
- 修复：
  - `_tick` 的击退改为复用 `_move` 的逐轴碰撞检查，击退不再能把中心推入实心格；
  - 新增 `_unstick` / `_nearest_open_tile` 安全网：中心已在实心格时，BFS 找最近可行走格中心并按固定速度脱困；
  - 未扩大 Boss 碰撞半径，未改泪弹销毁距离，避免改变平衡与既有规则。
- 回归验证：`verify_p1.mjs` 新增 `P1-REG-01`（`--cli=boss-wall`）：420 tick 内 `solid_max_run=0`、命中 15 次、伤害 28.13，异常进墙 10 tick 内脱困；同次验收的 DET/REPLAY/MUT/TRACE/SIM/WEB 项全部通过。规则版本随碰撞行为变更升至 `ruleset-p1-2`，旧回放按版本检查退出 3。
- 关联用例：TC-REG-001；`docs/qa/quality-report.md` §3.2/§3.7。

### BUG-0013 Web 端完全无声（音频总线/音量过低）与 BGM 出现静音空洞

- 状态：**Closed**（2026-12-22 修复；纯表现层，不改规则）
- 级别：S2（所有音效与音乐缺失，核心反馈丢失；不影响玩法逻辑）
- 发现日期：2026-12-22
- 影响版本：Web 构建（用户试玩时反馈“没有音乐，听不见声音”）；修复前手头构建为 `a9152a4a…`（commit `8342723` 时代码，`buildId=cf4dc83-dirty`）。原生窗口端最小测试可出声（见下），问题集中在 Web 导出链路与增益设置。
- 复现步骤：
  1. 用浏览器打开 Web 生产构建，点击页面后按回车开始游戏；
  2. 标题/游戏中听不到音乐；持续按住方向键射击也听不到射击音效。
- 现象与证据：
  1. **增益过低**：离线解析 `AudioDirector._make_wav` 生成的采样，音乐 pad 峰值 -45.0 dBFS / RMS -54.6、arp 峰值 -41.4 / RMS -52.7、bass 峰值 -35.1 / RMS -44.7，再叠 Music 总线 -4 dB 与 `MASTER=0.22` 的 -13 dB，实际听感等同静音；`shoot` 峰值仅 -25.3 dBFS、`hit` -26.3、`clear` -33.8。
  2. **Web 导出输出全 0**：在 Chrome headless（无 `--autoplay-policy` 覆盖）中注入 `AudioWorkletNode`/`AnalyserNode`，`AudioContext` 点击后为 `running`、`tone.playing=true`、`get_playback_position()` 正常前进，但挂到输出节点的 analyser `rms=0`，主线程回送的 256 帧块 `chunkPeak=0`。同一浏览器/模板、同一 Godot 4.7.2 导出的最小工程（单 Master 总线、循环 440Hz 正弦）`rms≈0.25`。排查确认：
     - 启动时运行 `AudioServer.add_bus()` + Reverb/Limiter 效果 → 全 0；
     - 改为静态 `res://default_bus_layout.tres`（3 总线，带效果或不带效果）→ 仍全 0；
     - 去掉额外总线与效果、所有播放器改走默认单 Master 总线 → 输出恢复非零。
     结论：本机 Godot 4.7.2 `web_nothreads_release.zip` 的 AudioWorklet 链路在存在额外总线/总线效果时输出静音，代码改为单 Master 总线以规避；未继续定位引擎侧根因。
  3. **BGM 静音空洞**：和弦 pad 时长 1.35 秒而一小节 8 步 × 0.32 秒 = 2.56 秒，arp 时长 0.16 秒/步；小节后半段只有零散气泡音，出现明显空白。
- 修复（`game/autoload/audio_director.gd`，仅表现层）：
  - 删除运行时 `add_bus`/总线效果与多总线配置，所有 SFX/Music 播放器统一走默认 `Master` 总线；`toggle_mute` 仍作用于 Master；
  - `MASTER` 0.22 → 1.0，并整体上调各层音量：`shoot` 峰值约 -11.0 dBFS、`hit` -12.5、`clear` -16.6、`kill` -13.8、`pickup` -14.3、`boss_intro` -12.4、`boss_dead` -12.7；音乐 pad 峰值约 -21.1 dBFS、bass -14.5、arp -22.1（离线计算，`sum_rms` 见质量报告）；
  - 原 Music 总线 -1 dB 改由 `_music_play` 播放器 `volume_db=-1.0` 承担；
  - BGM 改为交叠排布：pad 3.8 秒（跨小节尾音重叠）、arp 0.30 秒/步、和弦根音 0.52 秒、低频 0.22 秒，消除小节末静音空洞；时长/音量同步写入预热队列避免首次播放重新合成。
- 回归验证（最终构建 `3df0f996…` / QA `df15f903…`）：
  - Chrome headless + SwiftShader，未覆盖自动播放策略：先点击再按 Enter 与**纯键盘按 Enter（不点击）**两条路径，AudioContext 均变为 `running`；输出端 analyser 连续采样：音乐 3 秒 30 次采样 avg RMS 0.0922 / 0.0873、max 0.1797 / 0.1694、静音采样 0；按住左方向键射击 1.8 秒 avg RMS 0.1174 / 0.1192、max 0.2945 / 0.2902、静音采样 0；控制台 0 错误。
  - 原生窗口最小测试（Master 单总线常驻正弦，`AudioEffectCapture` 读取 Master 输出）peak=0.169，确认生成/播放链路在原生端可出声。
  - `verify_p1.mjs` 18/18（摘要 `6437133abd88f976` / `20e77f5672777ca6` 不变）；`config-guards` 110/110；`qa:hero-art`/`qa:sprites` PASS；`--smoke` PASS（`parts=320`）；P0 浏览器四项与 `web_bridge_check` 13/13 通过。
  - 未验证：物理扬声器/耳机的人耳听感（自动化为浏览器音频图输出端 RMS 测量，不是听感评审）；真实 GPU/移动端与 iOS/Android 浏览器未测；Web 端音量平衡仍建议由真人试听后微调。
- 关联：`docs/qa/quality-report.md` §5.4/§5.5/§5.6/§6。

### BUG-0014 真实 GPU headless 下标题页 rAF 采样偶发低帧率（观察项，未定位）

- 状态：Open（观察项；不影响游玩帧率与自动验收门禁）
- 级别：S4
- 发现日期：2026-12-22（P2 真实 GPU QA）
- 证据：Chrome headless + D3D11（ANGLE，NVIDIA GeForce RTX 4060 Laptop GPU）下 `qa/tools/web_gpu_mobile_qa.mjs` 的标题页 1.5s rAF 采样 `idleFps` 多次实测为 20.6–34.7fps（最终干净构建轮 22.5fps / 34 帧 / 1514ms；p90 长帧约 100ms+）；同一页面点击后进入游戏（`playFps=60.4`，121 帧/2006ms）恢复 60fps；SwiftShader 下无此现象。`gpu_mobile.json` 将标题页采样记为仅供参考，不作为门禁。
- 影响：可能仅影响 headless 真实 GPU 的标题首屏采样或 GPU 预热阶段；真人有头浏览器观感未确认，未定为已确认缺陷。
- 后续：P3-A 前在可见 Chrome 窗口重复采样并做帧时间分布定位；P3-S 复验最终干净构建轮 idleFps=22.5（见质量报告 §9），仍未定位。

### BUG-0015 P3-A 生成器 v2 早期布局死路/隐藏候选不足（已在提交前关闭）

- 状态：**Closed**（P3-A 开发中修复，2026-12-22；未进入已提交基线）
- 级别：S3
- 发现：实现生成器 v2 后用 `--audit=generation --seeds=1-500` 复现：初版每层 6 条岔路且隐藏锚点占死路，导致 `treasure/shop` 回退到非死路、部分楼层无精英房；更早的布局随机性还会出现无“贴邻 ≥2 普通房”的隐藏房候选（记录为 `secretFallback`）。
- 根因：岔路数量不足以同时容纳 item/treasure/shop/challenge/elite/可选 curse/sacrifice 与隐藏房 2 锚点；早期版本无布局重试。
- 修复：每层基础 9 条岔路、目标 13–16 房；隐藏房优先选非叶锚点，找不到可满足约束的布局时最多重排 64 次；统一 finalize 并对所有房间审计。`secretFallback`/`generationFallbacks` 保留为回退记录而非静默吞掉。
- 回归：`P3A-GEN-01`、`P3A-SECRET-01`、`P3A-ROOM-01`、`PROP-02`；500 种子 × 6 层 = 3000 层 `violations=0`、`secretFallback=0`、`generationFallbacks=0`、`finalized` 全 true。`npm run test:guards` 132/132、`npm run test:runtime` 89/89 通过。

### BUG-0016 霜星套装 + 暴风雪同次击杀重复触发霜爆（P3 质量缺口修复）

- 状态：**Closed**（2026-12-23，P3 质量缺口轮修复）
- 级别：S3
- 发现：代码复核 `BuildResolver._run_handler("on_kill")` 时发现 `set:froststar` 与 `syn:snowstorm` 两个键都调用 `_frost_explosion`；同时集齐霜星套装（lullaby/snowbloom/freeze）与暴风雪协同（snowbloom+freeze）时，同一次冻结击杀会触发两次范围伤害。
- 根因：套装与协同两条 hook 分支未去重。
- 修复：`syn:snowstorm` 分支仅在 `not p.setFroststar` 时触发；霜星套装仍触发一次。新增回归断言：同次击杀目标只受一次 5.0 基础霜爆伤害（`P3B-SYNERGY-02`）。
- 回归：`npm run test:unit` 83/83、`npm run test:runtime` 110/110；见质量报告 §14。

## 3. P1 排查结论（不构成已确认缺陷；P3-S 复核）

- **15×9 小房型出生点/装饰/宝箱越界疑点**：P1 生成审计 `node scripts/cli/sim.mjs --audit=generation --seeds=1-40` 覆盖 120 层全部房间（其中 15×9 房间 16 间），检查门格/回门/边界格/内圈装饰/宝箱/基座/商店与商店主坐标均未越界（`violations=0`）。**本轮未复现**，不登记为缺陷；P3-S 属性套件 500 种子 × 3 层（1500 层）审计 `violations=0`，仍未复现。

## 4. P0 已关闭项（本轮验证）

| 原问题 | 级别 | 关闭日期 | 处理与验证证据 |
|---|---|---|---|
| 公开文案/文件名/资产键残留旧 IP 名称 | S1 | 2026-12-21 | 改名 `project.godot`、角色/敌人/HUD/主场景文案与精灵键；`config-guards.mjs` 去 IP 文本/文件名/索引键命中 0 |
| 三角色外观仍具原 IP 辨识度 | S1 | 2026-12-21 | 程序化重绘新原创造型并重生成 base+HD；`hero_art_qa.mjs` PASS，剪影差异 0.192/0.268/0.296（阈值 >0.10）；`web_smoke` 标题/游戏截图目视确认 |
| 旧图标 `icon.svg` 沿用旧角色形象 | S2 | 2026-12-21 | 重写为新角色元素（粉脸、金色四瓣花、青绿背带裤），Godot 导入并导出成功 |
| `SimHei.ttf` 来源/许可不明，缺中文字体许可文件 | S2 | 2026-12-21 | 删除旧字体，替换 Fusion Pixel 12px proportional zh_Hans（OFL 1.1）并随附许可原文与第三方许可；`bitmap_font.gd` 指向新路径；Web 导出截图中文渲染正常；守卫检查通过 |
| `qa/tools` 硬编码本机 Chrome 路径 | S2 | 2026-12-21 | 新增 `env.mjs` 统一 `CHROME_PATH`；缺失时 `web_smoke.mjs` 清晰报错并退出 1；设置后浏览器回归通过 |
| 工具路径硬编码旧目录（`game-godot`、`tools/`、`_setup`、`qa_out`） | S3 | 2026-12-21 | 全部改为基于 `env.mjs` 的 `GAME_DIR/REPO_ROOT/REPORTS_DIR`；`config-guards.mjs` 重建并统一入口 |
| 4 份分散的 `verify_*.mjs` 依赖旧版 `js/` 源码，无法独立运行 | S3 | 2026-12-21 | 合并为不依赖 `js/` 的 `qa/tools/config-guards.mjs`（86 项检查） |
| `qa/tools/seed_preview.mjs` 仍按旧根路径读取 `assets/sprites_hd` 且引用已废弃的 `hero_0` 键，运行即 `ENOENT` | S3 | 2026-12-21 | 改为通过 `env.mjs` 的 `GAME_DIR` 取 `assets/sprites_hd`，键改为 `heroDuoduo_0`；复跑退出码 0，输出 `qa/reports/visual-seed/visual_seed.png` |
| 仓库缺 `.gitignore`/`.gitattributes`，构建产物与报告易误入库 | S3 | 2026-12-21 | 新增忽略规则（`game/build/`、`qa/reports/`、`node_modules/`、`_setup/`、`交付物/`、zip/视频/日志等）与 LF/二进制属性 |
| 缺少可复现 Web 构建入口与文档 | S3 | 2026-12-21 | 新增 `scripts/build_web.mjs`、根 `package.json`/lockfile、README 与 8 份 docs；`npm run build:web` 实测成功 |

## 5. P4 缺陷修复与观察项（2026-12-25）

| 编号 | 问题 | 级别 | 状态 | 修复与回归证据 |
|---|---|---|---|---|
| BUG-0017 | 每日模式被本地解锁集合影响，且与 CLI 每日不一致 | S2 | Closed | `game_state._build_run_config` 在 `dailyDate` 非空时保留 `daily:<ruleset>`；`main._start_run` 每日注入 `Items.all_ids()`；`P4-DAILY-01` 验证 LIVE/CLI/高解锁档案初始摘要一致 |
| BUG-0018 | 红心为 0 且有魂心时受伤直接判死；半心支付可留下 0 血存活 | S2 | Closed | `combat.gd` 死亡条件改为红心与魂心同时 <=0；`economy.can_pay_half_heart` 要求支付后至少剩 1 半格；`P4-HP-02/03` |
| BUG-0019 | 魂心与红心差异不足；玻璃心对魂心吸收的伤害也追加额外半格 | S3 | Closed | 魂心完全吸收伤害不再触发 `Depth.on_hurt`（不破连击）；玻璃心额外 +半格只在穿透到红心时生效；`P4-HP-01` |
| BUG-0020 | “连锁反应”挑战初始道具仍在池中，可抽到重复无效道具 | S3 | Closed | `make_player` 处理 `startItems` 时调用 `mark_item_used`；`P4-CHALLENGE-01` |
| BUG-0021 | 拾魂罐描述写“清房回半格”，实现额外在每次击杀回半格 | S3 | Closed | 删除 `build_resolver.gd` 的 `on_kill` souljar 分支，仅保留 `on_room_clear`；`P4-HOOK-01` |
| BUG-0022 | 玩家可见房间提示泄露 `P3-C 开放结算` 占位文案，且固定 152px 提示框放不下长文案 | S3 | Closed | `rooms.gd` 文案改为玩家向描述；`hud._draw_room_toast` 按 `BitmapFont.text_width` 自适应；守卫扫描玩家文案禁止 `P*-*` 开发标签 |
| BUG-0023 | 暂停/死亡/胜利页写“Q 返回角色选择”，实际回到主菜单 | S4 | Closed | `hud.gd` 三处文案改为“Q 返回主菜单”；守卫断言旧文案清零 |
| BUG-0024 | 每日/挑战模式强制角色，但选角页仍允许切换并显示其他角色 | S3 | Closed | `main._update_select` 按 `_forced_mode_character` 锁定角色与选择操作；`hud._draw_select` 显示“固定角色 · 自动选择” |
| BUG-0025 | 限时挑战无倒计时；档案页缺少解锁条件展示 | S3 | Closed | HUD 在 `tickLimit>0` 时显示剩余秒数（<=15s 变红），暂停页显示中文挑战名与剩余时间；档案页展示 `MetaStore.unlock_hints` 进度/条件 |
| BUG-0026 | HUD 多道具/主动道具/小地图重叠；道具列表截断 24 件；中文 8px 缩小发虚 | S3 | Closed | HUD 两列统计 + 独立主动/协同/套装区 + 右侧小地图（800..950）；道具列表移入暂停构筑页分页展示（9 件/页）；中文统一 Fusion Pixel 12px 整数倍字号并关闭抗锯齿（截图见 `docs/art/screenshots/`） |
| BUG-0027 | 每日/挑战/设置/鼠标/手柄/构筑页/音效/音乐分区缺失；暂停失败页说明与实际操作不符 | S4 | Closed | 阶段二外壳全部接入；`P4-SETTINGS-01`、`P4-INPUT-01`、`web_smoke`/`web_test_x` 0 错误；档案页脚改为实际生效按键 |
| BUG-0028 | `p3d_daily_history` E2E 依赖随机房型直线走门，遇到死路 item 房/障碍时来回打转超时 | S3 | Closed（测试脆弱性） | QA Bridge 只读增加 `room.grid/cols/rows/tile` 与 `player`；E2E 改 BFS 寻路 + 门记忆避免回头；`test:e2e` 17/17 PASS（repeat=3） |
| BUG-0029 | 测试模式满 48 道具后 DPS 过高，Boss 测试观测不到预警（BOSS-03 fail） | S3 | Closed（测试口径） | `_suite_boss` 将测试 Boss/核心血量放大 6 倍，仅测试内使用；`BOSS-01..07` 7/7 PASS |

### 已知未关闭/未验证项（不是已确认缺陷）

- 真人试玩、人耳听感、实体手机真机、跨平台确定性、`nightly` 远端 CI 与 `verify:p1 --web` 200 局重验收未在 P4 执行；不得据此宣称平衡或兼容性结论。
- 移动端触控不支持（按用户决策本阶段不做）。
- `docs/art/presentation/` 的旧手绘设计稿与当前实机界面不同；当前实机以 `docs/art/screenshots/` 为准。
- BUG-0011（无头退出偶发 ObjectDB leak 警告，观察项）与 BUG-0014（标题页 headless D3D11 rAF 低帧率，观察项）状态不变。

### BUG-0030 主菜单/档案图鉴不支持鼠标；道具图鉴 48 项溢出面板底部

- 状态：**Closed**（2026-12-25，鼠标 UI 追加）
- 级别：S3（交互不可用 / 图鉴内容被遮挡）
- 复现：主菜单点击选项无反应；进入档案→道具图鉴，3 列×16 行（48 件）超出面板底部并与底部提示/页脚重叠，第 16 行掉出面板外。
- 修复：新增 `game/systems/ui_layout.gd` 统一命中矩形；`Controls` 新增 LIVE 鼠标位置/点击计数队列/滚轮；主菜单全部选项与“开始游戏”支持悬停高亮+点击；选角页点击箭头切换/点击角色开始；档案/图鉴三页签+详情面板，道具每页 24 件（2 页，3×8 网格）、敌人 19 个（2×10）含立绘/属性/行为/中文名、结局三格、解锁条件与进度；设置页支持点击音量条（按位置设 0–100%）与开关；关闭/清空历史按钮可点击；`_draw_meta_archive` 全部布局限制在 `Rect2(100,24,760,492)` 内。
- 回归：`P4-UI-01`（布局命中/分页数量/末行不越界/SCRIPT 模式鼠标无效）、E2E `p4_mouse_ui`、`test:e2e` 18/18；截图 `docs/art/screenshots/09_archive_items.png`、`10_archive_enemies.png`。

### BUG-0031 鼠标 UI 上线后测试脚本点击画布中心误触主菜单“挑战”

- 状态：**Closed**（2026-12-25，测试脚本修复）
- 级别：S3（测试脆弱性，非玩法缺陷）
- 证据：E2E/浏览器脚本 `page.click('canvas')` 或 `locator('canvas').click({position})`（Puppeteer locator 忽略 position）点击画布中心 (480,270)，命中主菜单第 2 项“挑战”，导致标题配置被改成 `barehand`，选角页被锁定角色。
- 修复：所有 Puppeteer QA 脚本改用 `page.mouse.click(20,20)` 或按 canvas boundingBox 安全角落点击；Playwright `boot()` 使用 `locator('canvas').click({position:{x:20,y:20}})`；`web_char_select.mjs` 的标题粉色像素统计区域更新为新的主菜单标题位置（y 28..76），`web_char_select` 通过。
- 回归：`web_smoke`、`web_test_x`、`web_char_select`、`qa:bridge` 13/13、`test:e2e` 18/18。
