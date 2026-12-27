# 平衡 / 健壮性样本报告（P6 小样本）

> 生成时间：2026-12-27T11:52:57.777Z ｜ 脚本：`scripts/cli/p3_balance_sample.mjs` ｜ 规则版本：`ruleset-p6-4` ｜ 原始日志：`qa/reports/p3/balance-sample.jsonl`（被忽略）
> **口径**：GreedyBot 只是确定性规则代理，**不是人类通关率/难度/体验结论**；样本小，仅用于确认 P6 阶段规则（6 层/6 独立 Boss/生成器 v2 房间/85 件池+36 本局池/36 协同/6 套装/新协同与主动/交易概率与魂心来源/敌人逐层成长/商店刷新/挑战/契约/结局/深层模式）在连续对局中不崩溃、不产生非法值。更大矩阵见 `docs/qa/p3-sweep-report.md`。

## 矩阵与环境

- 种子：`1-12`（`--character=rotate`，3 角色轮换）｜ Bot：`greedy` ｜ 最大 tick：18000 ｜ 局数：12 ｜ 用时：42.9s
- 环境：win32 x64，Node v24.13.0，Godot 4.7.2；渲染层无头跳过（CLI）。

## 实测汇总

| 指标 | 实测 |
|---|---|
| 对局数 / 运行错误 | 12 / 0 |
| 结果分布 | timeout=5（41.7%）；death=7（58.3%） |
| 结束楼层分布 | floor1=5；floor2=5；floor3=2 |
| 击败最终 Boss（胜利） | 0（0.0%） |
| 到时超时 | 5（41.7%） |
| 集齐任意套装的局数 | 0 |
| 交易成交次数（恶魔+天使） | 0 |

## 道具与协同出现频次（按持有/达成次数）

- 道具：bandage×3 / bond_candy×3 / bond_flower×3 / bond_horn×3 / meat×3 / soulshard×3 / aegis×2 / focus×2 / frostskin×2 / keyring×2 / mint×2 / scrapmetal×2
- 协同：sharpshooter×1

## 限制（不得写成已验证）

- GreedyBot 已加入基础弹幕/Boss 预警规避与部分主动使用，但仍不会做最优交易/挑战策略；`timeout` 不代表人类无法通关，本样本不对难度、胜率或 Build 平衡下结论。
- 样本量小（P3 完整版冒烟）；无真人试玩、人耳听感或盲测数据。
- 未做跨平台（Linux/macOS）仿真与实体手机验证。
