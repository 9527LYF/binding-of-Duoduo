# 测试计划（P0 骨架）

> 版本：v0.1（2026-12-21）｜ 状态：**P0 骨架**，仅静态守卫与浏览器冒烟/视觉回归可用；单元测试、属性测试、回放、CI 与性能门禁属 P1–P2 计划，尚未实现。
> 说明：文中 `[N]` / `[TBD]` 为待在后续阶段回填的占位，不代表已有数字。

## 1. 目标与范围

- **被测对象**：《朵朵的结合》Godot 4.7.2 工程（`game/`）及其 Web 导出产物、QA 工具链（`qa/tools/`、`scripts/build_web.mjs`）。
- **质量目标**：
  1. 配置/数据/接线/资产/命名不回归（静态配置守卫）。
  2. 可复现构建：全新克隆按 README 能构建 Web，构建元数据可追溯。
  3. 浏览器可运行：标题、开局、移动、射击、角色选择、五态画面在真实 Chrome 中无控制台错误。
  4. （P1）确定性：同种子 + 同输入 + 同初始配置 → 同状态摘要；可回放、可定位首次偏差。
  5. （P2）建立单元/属性/场景/E2E/性能的分层自动化与缺陷回归闭环。
- **不在范围**：多人联机、在线服务、云存档、商业化支付、旧版原型源码。

## 2. 测试分层与现状

| 层级 | 内容 | 工具 | 现状 |
|---|---|---|---|
| L0 静态配置守卫 | 数据集合、常量、接线点、资产索引、重画/精修报告、去 IP 文本/文件名扫描、README 致敬唯一性、字体许可、必需文档 | `qa/tools/config-guards.mjs` | ✅ 已可用（**不是单元测试**） |
| L0 像素资产 QA | 角色 HD 尺寸/颜色/半透明/剪影差异；全部精灵与图标缩放/调色板检查 | `hero_art_qa.mjs`、`art_qa.mjs` | ✅ 已可用 |
| L1 无头冒烟 | `--smoke` 模拟一局并打印房型/尺寸/状态 | Godot headless | ⚠️ 仅打印，不断言；不算测试通过依据 |
| L1 运行时单元测试 | 规则/数值/状态机/公式（GdUnit4 或 GUT，选型待验证 Godot 4.7.2 兼容） | 待引入 | ❌ 尚未实现 |
| L2 确定性/回放 | 固定种子摘要、回放一致性、首次偏差定位、200 局状态泄漏检查 | 待建设（P1） | ❌ 尚未实现 |
| L2 属性/批量仿真 | 500 种子不变量、批量统计（pytest + Hypothesis 等） | 待建设（P1–P2） | ❌ 尚未实现 |
| L3 Web E2E | 关键用户路径真实键鼠回归（可迁移 Playwright 或保留 puppeteer-core） | `web_smoke.mjs`、`web_visual_qa.mjs`、`web_char_select.mjs`、`web_test_x.mjs` | ⚠️ 已有冒烟/视觉/选角脚本，尚未用例化与 CI 化 |
| L4 性能 | idle / play / testmode 帧率采样、基线 JSON、阈值门禁 | `web_perf.mjs` + `config-guards.mjs --perf` | ⚠️ 采样脚本只打印；P0 **未**采新基线、未设定通过结论 |
| CI | PR 快套件 + Nightly 全量 | GitHub Actions（待建设） | ❌ 尚未实现 |

## 3. 运行环境

| 项 | P0 实测环境 |
|---|---|
| 操作系统 | Windows（win32） |
| Node.js / npm | v24.13.0 / 11.6.2（`engines: >=24 <25`） |
| Godot | 4.7.2.stable.official.ed1daf0bf，官方 `4.7.2.stable` 导出模板（`web_nothreads_release.zip`） |
| 浏览器 | Chrome 156.0.8078.80（puppeteer-core 25.6.0 驱动，headless + SwiftShader WebGL） |
| ffmpeg | 仅录屏脚本可选，P0 未执行录屏验收 |

CI 目标环境（未实现）：Linux runner + 固定 Node/Godot 版本，浏览器通过 Playwright 或 `CHROME_PATH` 注入。

## 4. 环境变量约定

| 变量 | 适用脚本 | 说明 |
|---|---|---|
| `CHROME_PATH` | `web_*.mjs`、`record_demo.mjs` | 必填，Chrome/Chromium 可执行文件路径；缺失或不存在时打印错误并以 1 退出 |
| `GAME_URL` | `web_*.mjs` | 可选，默认 `http://localhost:8080/`；也可用第一个位置参数覆盖 |
| `QA_OUT_DIR` | 所有产出报告的 QA 脚本 | 可选，覆盖默认的 `qa/reports/<脚本名>/` |
| `GODOT_BIN` | `scripts/build_web.mjs` | Godot 4.7.2 可执行文件；未设置时回退查找 PATH 中的 `godot`/`godot4` |
| `GODOT_TEMPLATES_DIR` | `scripts/build_web.mjs` | 可选，指向模板版本目录或其上级目录 |
| `GIT_COMMIT` | `scripts/build_web.mjs` | 可选，覆盖 `build-info.json` 的 `gitCommit` |
| `FFMPEG_PATH` | `record_demo.mjs` | 可选，默认 `ffmpeg` |

## 5. 入口与退出标准

### 5.1 P0 已完成入口

- `npm run test:guards`：全部检查 OK 才退出 0；任何 FAIL 退出 1。
- `npm run build:web`：预设/版本/模板任一不满足即失败；产物缺失即失败。
- `npm run qa:hero-art` / `npm run qa:sprites`：输出 `PASS` 且退出 0。
- `node qa/tools/web_smoke.mjs`、`web_visual_qa.mjs`、`web_char_select.mjs`：控制台/页面/请求错误数为 0 且截图非空才退出 0。
- 负向验证：不设置 `CHROME_PATH` 运行 `web_smoke.mjs`，必须输出清晰中文提示并以非 0 退出。

### 5.2 后续阶段计划（占位，未完成）

- 单元测试：[N] 条全部通过（GdUnit4/GUT 选型后回填）。
- 确定性：固定种子 `gen_floor` 连续 100 次摘要 0 mismatch；回放连跑 3 次 checkpoint 一致；改 1 个输入事件可定位首次偏差 tick。
- 批量：200 局无崩溃/无状态泄漏；500 种子属性不变量通过或有登记的已知问题。
- 性能：idle/play/testmode（及可选 combat/boss）场景基线 JSON + 阈值门禁；具体 fps `[待测]`，不沿用旧记录。
- CI：PR 快套件与 Nightly 全量均可运行并上传报告/现场包。

## 6. 测试数据与缺陷管理

- 测试种子：P0 暂无固定种子集；P1 建立 `seeds/` 或回放样本并写入缺陷记录。
- 缺陷单：模板、严重级别与生命周期见 `docs/qa/bug-report.md`；已知问题均标注状态与证据，不把「待验证」写成「已确认」。
- 用例：当前自动化检查与计划用例见 `docs/qa/test-cases.md`；每轮实测结果写入 `docs/qa/quality-report.md`。

## 7. 风险与依赖

| 风险 | 影响 | 缓解 |
|---|---|---|
| 本机 Chrome 路径/版本差异 | 浏览器 QA 结果波动 | `CHROME_PATH` 显式注入；质量报告记录版本 |
| 无头 WebGL 使用 SwiftShader | 帧率不代表真实 GPU 性能 | P0 不把 `web_perf` 作为验收依据；性能门禁待 P2 设定环境门槛 |
| Godot 导出模板版本漂移 | 构建不可复现 | `build_web.mjs` 校验 4.7.2 与模板目录；README 锁定版本；`build-info.json` 记录实际版本 |
| 静态守卫被误当成测试 | 质量结论虚高 | README 与守卫注释明确「静态源码检查，不是单元测试」；`--smoke` 不打印 PASS |
| AI 生成代码与资产 | 面试/公开合规追问 | `docs/ai-usage.md` 如实声明；用户确认授权与查重 |
