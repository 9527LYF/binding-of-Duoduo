# ADR 0010：P3 质量缺口补齐（E2E-09～13 与独立行为断言）

- 日期：2026-12-23
- 状态：已接受并实现
- 关联：`docs/qa/quality-report.md` §14、`docs/determinism.md` §16

## 背景

v0.5.0 质量报告 §13 明确列出三项未完成：浏览器 E2E-09～13 未实现/未执行；部分新协同/被动只有组合断言或静态接线；诅咒房进入支付没有独立场景。另发现 `setFroststar + syn:snowstorm` 同次击杀会重复触发 `_frost_explosion`。

## 决策

1. **E2E 前置 UI**：标题显示契约点与关键倍率；档案内 `C` 清空历史需 `Enter` 二次确认、`Esc/Q` 取消；HUD 显示套装进度；QA Bridge 仍只读 3 方法，`getState()` 增加 `title`、`meta`、`setProgress` 与 `title.textMode/textBuffer` 字段。
2. **浏览器 E2E**：`scripts/cli/e2e_playwright.mjs` 增加 P3-D 专项 5 个用例，`--suite=p3d` 可单独运行、`--case=` 可单例复跑；P3-D 用例 repeat=1，原有 4 个关键路径仍默认 3 连。每日日期通过 QA 构建 `?qaDate=YYYY-MM-DD` 注入；E2E-09/12 用真实死亡流程写历史，E2E-12 用玻璃大炮连续 3 次死亡解锁 lullaby。
3. **独立行为断言**：新增 `P3B-ITEMS-02`、`P3B-SYNERGY-02`，逐项覆盖新被动/新协同；新增 `SCENE-12` 诅咒房进入支付场景；修复霜爆重复触发并加回归断言。
4. **只读边界**：不新增 QA 写接口、不伪造档案存储；清空历史只在真实 UI 流程验证。

## 验证

- `npm run test:runtime` 110/110；`npm run test:prop` 3000 层 0 违反；`node scripts/cli/e2e_playwright.mjs --suite=p3d` 5/5 PASS；`npm run qa:bridge` 13/13；`qa:sprites` 246 张/27 组、`qa:hero-art` 48/48。
- 本轮未做真人试玩、平衡、nightly、跨平台/GPU/音频/实体手机验证；v0.5.0 sweep/balance 报告未重跑。
