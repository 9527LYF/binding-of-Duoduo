# 原风格封面 / 主菜单 / 角色选择页

这一版回到游戏当前的像素美术风格：使用 `game/assets/sprites_hd/` 里的原始角色、Boss、敌人、门、地砖与墙体资源，不使用手绘重绘。

## 流程

**主菜单** → `开始游戏` → **角色选择页** → 开始冒险。

主菜单本身不放角色选择；角色选择是独立页面。

## 文件

- [cover_original_1920x1080.png](cover_original_1920x1080.png) — 1920×1080 横版封面 / key art。
- [main_menu_original_960x540.png](main_menu_original_960x540.png) — 960×540 主菜单：只有菜单入口，没有角色选择。
- [character_select_original_960x540.png](character_select_original_960x540.png) — 960×540 角色选择页：四角色、选中角色详情、开始提示。
- 生成脚本：[qa/tools/original_style_lab.py](../../../../qa/tools/original_style_lab.py)

## 内容

- 封面：原版朵朵/蓝豆/卷卷/糖糖 + 三个 Boss + 原版地砖/墙体 + 原版像素字体标题。
- 主菜单：标题、`主菜单` 面板、`开始游戏` 主按钮、`1 契约 / 2 挑战 / 3 每日 / 4 档案 / 5 种子码`；底部明确提示“开始游戏后选择角色”。
- 角色选择页：`选择你的角色` 标题、四个角色、选中高亮、角色属性面板、`A/D 换角色 · 回车/空格 开始 · Esc 返回主菜单` 提示。

## 边界

- 目前是 **设计图**；没有修改 `game/` 的正式资产或 `hud.gd` 标题状态。
- 如果要接入实际游戏，需要把 `Title` 状态拆成主菜单与角色选择两个阶段，并保留现有契约/挑战/每日/档案/种子码逻辑。
- 所有资源来自项目当前资产；没有引入外部素材。

## 复现

```powershell
python qa/tools/original_style_lab.py
```
