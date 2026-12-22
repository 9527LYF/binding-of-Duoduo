# 平衡 / 健壮性样本报告（P3-S 小样本）

> 生成时间：2026-12-22T11:38:11.846Z ｜ 脚本：`scripts/cli/p3_balance_sample.mjs` ｜ 规则版本：`ruleset-p3-1` ｜ 原始日志：`qa/reports/p3/balance-sample.jsonl`（被忽略）
> **口径**：GreedyBot 只是确定性规则代理，**不是人类通关率/难度/体验结论**；样本小，仅用于确认新系统（24 件池、半心、商店、挑战、交易）在连续对局中不崩溃、不产生非法值。P3-D 再扩展矩阵与字段。

## 矩阵与环境

- 种子：`1-12`（`--character=rotate`，3 角色轮换）｜ Bot：`greedy` ｜ 最大 tick：2400 ｜ 局数：12 ｜ 用时：44.3s
- 环境：win32 x64，Node v24.13.0，Godot 4.7.2；渲染层无头跳过（CLI）。

## 实测汇总

| 指标 | 实测 |
|---|---|
| 对局数 / 运行错误 | 12 / 0 |
| 结果分布 | timeout=10（83.3%）；death=2（16.7%） |
| 结束楼层分布 | floor1=11；floor2=1 |
| 击败最终 Boss（胜利） | 0（0.0%） |
| 到时超时 | 10（83.3%） |
| 集齐套装「黏黏家族」的局数 | 0 |
| 恶魔交易成交次数 | 0 |

## 道具与协同出现频次（按持有/达成次数）

- 道具：rate×3 / blink×2 / speed×2 / bounce×1 / dmg×1 / explosive×1 / farsight×1 / freeze×1 / nova×1 / orbit×1 / souljar×1 / sprout×1
- 协同：shred×1 / supernova×1

## 限制（不得写成已验证）

- GreedyBot 不会主动做最优交易/挑战策略，`timeout` 不代表人类无法通关；本样本不对难度、胜率或 Build 平衡下结论。
- 样本量小（P3-S 冒烟）；无真人试玩、人耳听感或盲测数据。
- 未做跨平台（Linux/macOS）仿真与实体手机验证。
