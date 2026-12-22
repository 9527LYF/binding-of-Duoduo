# ADR 0005：为 6 层各配置一个独立 Boss（新增 3 个原创 Boss）

- 状态：Accepted（2026-12-22，P3-A+ / Boss 阵容扩展）
- 规则版本：`ruleset-p3-4`；内容版本：`content-p3-3`；游戏版本：`0.4.1`
- 快照/摘要/回放：`snapshot-v3` / `digest-v3` / `replay-v3`（结构未变，仅内容/规则版本升级并重录示例）

## 背景

P3-A 把地图扩为 3 章 6 层，但 6 个 `bossEncounter` 仍复用 3 个 Boss 原型（`boss`/`boss2`/`boss3`），1-2、2-2、3-2 只是同一原型的“完全体”元数据。本次按用户要求新增 3 个原创 Boss，使 1-1～3-2 每层 Boss 都不同。

## 决策

### 1. 楼层与遭遇映射

| 楼层 | Boss ID | 名称 | 遭遇 ID | 形态标记 |
|---|---|---|---|---|
| 1-1 | `boss` | 泥沼巨像 | `mud_guardian` | `guardian` |
| 1-2 | `boss4` | **腐沼巨蟾** | `mud_toad` | `apex` |
| 2-1 | `boss2` | 霜铃守卫 | `frost_guardian` | `guardian` |
| 2-2 | `boss5` | **霜羽雪鸮** | `frost_owl` | `apex` |
| 3-1 | `boss3` | 熔核暴君 | `magma_guardian` | `guardian` |
| 3-2 | `boss6` | **熔心炎兽** | `magma_beast` | `apex` |

- `bossForm` 现在只表示 `guardian`（章首守卫）/`apex`（章末独立 Boss），不再表示同一 Boss 的第二形态。
- `Enemies.DEFS/BOSS_IDS/BOSS_NAMES` 同步扩到 6 个 Boss；`Enemies.is_boss` 覆盖 6 个 ID；`boss_for_floor` 继续只从 `Floors` 表读取。
- 3 个新 Boss 血量：`boss4 = 50 + floor*10`（1-2 为 70）、`boss5 = 60 + floor*14`（2-2 为 116）、`boss6 = 90 + floor*18`（3-2 为 198）；`boss5` 为飞行 Boss（`fly=true`），可越过地面障碍。原 3 个 Boss 数值/招式不变。

### 2. 新 Boss 招式表（`game/data/bosses.gd`）

- 每个 Boss 3 个数据表招式；`NEW_MOVES` 为 6 个 Boss 各指定一个标志招式；`pick()` 仍只消费 `combat` 流，二阶段权重 ×1.15（`summon/spawn` 除外），`cooldown()` 二阶段 ×0.82。
- **boss4 腐沼巨蟾**（1-2）：
  - `tongue` 舌击：line 预警，170 速度短冲（2.4–3.2s 冷却）。
  - `bubbles` 沼泡：circle 预警 0.45s，8/12 发慢速沼泡环（kind 1，speed 100）；二阶段追加 6 发偏置泡。
  - `spawn` 孵卵：summon 预警 0.65s，生成 2/3 只 `frog`，场上上限 4。
- **boss5 霜羽雪鸮**（2-2）：
  - `feathers` 冰羽扇：circle 预警 0.4s，5/7 发扇形冰羽（kind 2，speed 170）；二阶段追加 4 向侧射。
  - `gale` 霜风环：circle 预警 0.45s，12/16 发环射（speed 125）。
  - `dive` 俯冲掠袭：line 预警，190 速度俯冲（2.4–3.0s 冷却）。
- **boss6 熔心炎兽**（3-2）：
  - `charge` 熔火冲锋：line 预警，205 速度冲锋，结束释放 6 发径向余波。
  - `nova` 爆炎新星：circle 预警 0.5s，14/18 发环射（speed 130）。
  - `spawn` 熔火召来：summon 预警 0.65s，生成 2/3 只 `cinder`，场上上限 4。
- 新 Boss 均沿用 50% 血量阶段转换（`phase2` 预警无敌/冷却加速/弹数变化），并保留 Boss 核心、破核虚弱、核心重建机制。

### 3. 像素资产与可复现流水线

- 新增 `qa/tools/extend_bosses.mjs`：程序化绘制 3 个 32×32 新 Boss 基线帧 0/1（不调用外部生成模型、不引入第三方素材）。
- `npm run assets:bosses` 写入 `game/assets/sprites/boss4_0..1.png`、`boss5_0..1.png`、`boss6_0..1.png` 与 `sprites.json` 条目；`npm run assets:extend`（`ENEMY_BASES` 扩到 25 组）生成 2..5 帧；`assets:refine` 生成 HD 覆盖包与 `refine_report.json`；`assets:import` 生成 `.import`。
- `assets:rebuild` 顺序改为：`assets:bosses → assets:extend → assets:icons → assets:redraw → assets:refine → assets:import`。
- 精灵规模：基线/HD 各 **222 张**（原 204 + 3 Boss × 6 帧 = 18），角色/敌人 6 帧组 **25 组**（6 角色朝向组 + 13 小怪 + 6 Boss）；`qa:sprites` 通过（>32 色 0、元数据不符 0、6 帧互异 PASS）。`qa:hero-art` 仍 36/36 通过。

### 4. 版本与兼容性

- `GAME_VERSION=0.4.1`、`RULESET_VERSION=ruleset-p3-4`、`CONTENT_VERSION=content-p3-3`；快照/摘要/回放字段结构未变，仍为 `snapshot-v3`/`digest-v3`/`replay-v3`。
- 旧 `ruleset-p3-3` 回放由 `replay.gd` 以退出码 3 拒绝；示例 `qa/replay/example-replay-v3.json` 已按新规则重录（seed 42/朵朵/ScriptedBot/360 tick，initial `c07ad2ba8489f34e…`，final `cc6fa2fc0ec612b6…`）。
- `scripts/cli/p3_balance_sample.mjs` 的规则版本更新为 `ruleset-p3-4`，小样本报告已重跑（12 局 0 error：timeout 9 / death 3）。

### 5. 测试与验证

- `qa/tools/config-guards.mjs`：敌人集合 19（13 小怪 + 6 Boss）、6 个 Boss 名称、6 Boss × 3 招式（`cdMin` 18 处）、6 层 Boss ID 集合唯一且包含 boss4/5/6、资产 222 张 / 25 组 6 帧。
- `game/qa_tests/qa_test_runner.gd`：
  - `P3-BOSS-01` 扩为 6 Boss × 3 招式的数据表/权重检查；`P3A-FLOORS-01` 检查 6 层 Boss 各不相同。
  - `_suite_boss` 新增 `BOSS-07`：在 2 层、4 层分别实际进入 Boss 房，用 `main.step` + 测试模式脚本输入击败 `boss4`/`boss5`，并要求观测到 `phase2` 与 `telegraph`；原 `BOSS-01..06` 仍在 6 层击败 `boss6` 并通关。
- 实测（本机 2026-12-22）：`npm run test:guards` **132/132**；`npm run test:runtime` **90/90**（unit 64、scene 11、prop 5、boss 7、perf 3）；`qa:sprites` **222 张 / 25 组 × 6 帧 PASS**；`qa:hero-art` PASS；`example-replay-v3.json` 回放 PASS。
- 最终干净 Web 构建（干净工作区，HEAD `8598ec4e2a9a4bbbf12cef9b0c4e74331ddfe16c`，`gitDirty=false`）：生产 44,246,226 B / `bundleSha256=12bd062a56695fed…`；QA 44,246,230 B / `bundleSha256=8b3f98090de336bb…`；`qa:bridge` **13/13 PASS**，版本字段 `0.4.1/ruleset-p3-4/content-p3-3/digest-v3`。
- 未执行/未验证：真人试玩与平衡评审（新 Boss 的数值/手感未做真人评估）；`ci:quick` 全绿、`ci:full`、E2E 3 连、真实 GPU/音频/性能门禁未在本次 Boss 扩展后重跑；跨平台确定性未验证。

## 后果与后续

- 6 层 Boss 均不同，每章末尾有独立 Boss 与独立招式/像素外观；P3-B 仍可继续扩 36 道具/24 协同/3 套装、Boss 池奖励等。
- 新 Boss 的第二阶段目前为通用“半血阶段”增强（冷却/弹数/额外弹幕），未做独立新形态美术/全新 Boss 房场景；如需要可后续再做独立第二阶段资产或 Boss 挑战模式。
- 后续若改动 Boss 数据/资产，请同步：`enemies.gd`、`floors.gd`、`bosses.gd`、`enemy.gd`、`world_view.gd`、`qa/tools/extend_bosses.mjs`、`extend_actor_frames.mjs`、`art_qa.mjs`、`config-guards.mjs`、`qa_test_runner.gd`、`docs/asset-sources.md`、README/HANDOFF/质量报告。
