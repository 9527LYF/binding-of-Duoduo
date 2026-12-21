# 缺陷记录

> 更新：2026-12-21。状态：Open / 待验证 / Closed。级别：S1 阻塞 / S2 严重 / S3 一般 / S4 轻微。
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

## 2. 开放问题与已知技术债（P0 结束时）

### BUG-0001 玩法随机源未统一，同种子不可复现

- 状态：Open（计划 P1 修复）
- 级别：S2
- 影响版本：P0 基线（commit 见仓库历史）
- 证据：`game/autoload/rng.gd` 中 `math_random()` 直接委托 `_native.randf()`；静态扫描 21 处 `Rng.math_random()` 调用，其中 11 处影响玩法（`game_state.gd:77`、`enemy.gd:25/278/423`、`pickups.gd:73/79/85`、`combat.gd:45/144/147/202`），明细见 `docs/determinism.md` §2。
- 实际结果：固定 `seed` 后开箱、冰冻、Boss 招式/掉落与开局种子仍可能不同。
- 期望结果：玩法随机全部走显式种子流，同种子 + 同输入状态摘要一致。
- 关联用例：TC-DET-001 / TC-DET-005。
- 备注：P0 只审计未改玩法逻辑。

### BUG-0002 输入直接耦合 `Input` 单例，无输入抽象

- 状态：Open（计划 P1 修复）
- 级别：S2
- 证据：`game/scenes/entities/player.gd` 11 处 + `game/scenes/main.gd` 19 处，共 30 处 `Input.is_action_pressed / is_action_just_pressed`；`docs/determinism.md` §3 有逐行清单。
- 影响：无头/回放/脚本模式无法按 tick 注入输入，无法做精确回放与首次偏差定位。
- 关联用例：TC-IN-001。

### BUG-0003 开局种子来自原生 RNG 且未记录

- 状态：Open（计划 P1 修复）
- 级别：S2
- 证据：`game/autoload/game_state.gd:77` `seed = int(Rng.math_random() * 0xFFFFFF)` 后 `Rng.seed_run(seed)`；界面与工具链均未保存/显示该种子。
- 影响：Bug 复现时无法得知该局种子，更无法从种子重放。

### BUG-0004 `roll_item()` 逆序固定发牌且池空恒返回 `dmg`

- 状态：Open（按计划留待 P3 改造；P0 明确不改玩法逻辑）
- 级别：S3
- 证据：`game/autoload/game_state.gd:140-151` 忽略 `_where`，取 `avail[avail.size() - 1]`，池空 `return Items.by_id("dmg")`；`game/data/items.gd` 注释已标明权重在原型中失效。
- 实际结果：18 件道具按列表逆序固定发放，权重/品质/池定义不起作用，抽完 18 件后永远返回「叉子」。
- 期望结果：显式池 + 权重轮盘 + 不放回 + 池空显式降级并记录事件（规划 P3-B）。

### BUG-0005 追加分支房不参与类型分配与装饰（已由代码确认，运行时影响待验证）

- 状态：待验证 / 已知原型行为（计划 P3-A 连同管线一起修）
- 级别：S3
- 证据：`game/systems/dungeon_generator.gd:115-131` 注释「旧版在补分支之前取快照，后加的分支房不参与类型分配与装饰」；`all_rooms` 在追加分支房前取值，后续类型分配/装饰循环遍历 `all_rooms`，新追加的 2 间房只存在于 `rooms` 与 `coords` 中。
- 实际影响（静态阅读）：当 40% 补分支触发时，追加的 2 间房保持 `combat` 且不参与特殊房分配与装饰；对连通性、Boss 选取与通关的实际影响尚未用运行时种子测试验证。
- 关联计划：P3-A 规则化楼层图，先修管线再扩容。

### BUG-0006 主循环随渲染帧推进，无固定 tick / 摘要 / 回放

- 状态：Open（计划 P1）
- 级别：S3
- 证据：`game/scenes/main.gd:106-107` `step(clampf(delta, 1/240.0, 1/20.0))`；无固定步长累积器、无状态摘要、无回放格式、无失败现场包。
- 影响：不同帧率/负载下逻辑步长与步数不同；无法逐 tick 对比、无法自动定位首次偏差。
- 关联用例：TC-DET-002 / TC-DET-003 / TC-DET-004。

### BUG-0007 无头 `--smoke` 只打印不断言

- 状态：Open（计划 P1–P2 用单测/场景测试替代）
- 级别：S4
- 证据：`godot --headless --path game -- --smoke` 退出码 0，但输出仅为打印（`[smoke] room types: ...` 等），未对结果做断言，也未在失败时返回非 0。
- 影响：不能作为「测试通过」证据；README 与质量报告已明确标注。

### BUG-0008 `web_perf.mjs` 只采样不门禁，无基线/环境指纹

- 状态：Open（计划 P2）
- 级别：S4
- 证据：`qa/tools/web_perf.mjs` 仅打印帧率文本；`config-guards.mjs --perf` 的 `fps ≥ 50` 检查为可选且需要外部 JSON；P0 未采集新性能基线，旧记录不沿用。
- 影响：无性能回归门禁；`docs/qa/quality-report.md` 不写性能结论。

### BUG-0009 `coin` HUD 图标非整数倍缩放

- 状态：Open（P2 视觉打磨，待排期）
- 级别：S4
- 证据：`npm run qa:sprites` 输出：`HUD _icon 可解析 13 处，非整数缩放损失比 1 - coin: 10x10 -> 24.00x24.00 (rx=2.4 ry=2.4)`。
- 影响：金币图标按 2.4 倍渲染，像素边缘可能出现非均匀采样；不影响功能与自动化结果。

### BUG-0010 基线心形精灵含少量低透明度像素（待确认是否设计意图）

- 状态：待确认（观察项）
- 级别：S4
- 证据：`npm run qa:sprites` 输出「半透明(0<a<255): 2 张含, 合计 112 像素」；逐像素核对为低分辨率 `game/assets/sprites/heartEmpty.png`（64 像素，alpha 1–3）与 `heartFull.png`（48 像素，alpha 0/1/3/8/255）。高清 `sprites_hd` 心形与 12 张角色 HD 的 `semi=0`。
- 影响：低分辨率素材在硬边放大时可能出现极轻微描边杂色；是否需要清理待美术确认。

### BUG-0011 无头 `--smoke` 退出时报告 2 个 ObjectDB 实例泄漏

- 状态：Open（观察项，待 P1 排查退出清理；不影响退出码）
- 级别：S4
- 证据：`godot --headless --path game -- --smoke` 退出码 0，stderr 打印 `WARNING: 2 ObjectDB instances were leaked at exit (run with --verbose for details).`（`--verbose` 未展开定位）。
- 影响：单次进程退出时存在未释放对象；是否影响 Web 运行时或批量仿真（P1 将在同进程连跑多局）尚未验证。

## 3. P0 已关闭项（本轮验证）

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
