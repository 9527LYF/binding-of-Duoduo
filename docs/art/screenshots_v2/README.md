# 美术升级 v2 · 垂直切片实机截图（1920×1080）

对应计划：[../art-upgrade-plan.md](../art-upgrade-plan.md)。场景已定稿为 **v3 C 变体「青苔遗迹」**（见 [../scene-v3/README.md](../scene-v3/README.md)）；以下截图均取自 `game/build/web` 导出产物（0.8.3 / `ruleset-p6-4`）在无头 Chrome 1920×1080 下的实机画面，0 控制台错误。

| 文件 | 画面 |
|---|---|
| `01_title.png` | 主菜单：像素艺术字 Logo、青苔遗迹大厅标题背景（`scene_v3/c/title_bg.png`：青绿大块石板 + 壁灯暖光 + 骸骨/蘑菇/水洼/铁栅）、动态火把与上升火星、九宫格石质面板与主按钮 |
| `02_select.png` | 角色选择：朵朵（粉猪，居中选中，地面主色光环）、公爵（左，海星公爵：珊瑚粉五角星/紫貂披风/三角帽白羽/单片眼镜/领结）、紫黄（右，黑牛：炭黑身躯/紫色额发/金角/金鼻环/黄领巾）；人物脚下为青苔遗迹石板底与九宫格信息面板，含初始被动说明 |
| `03_gameplay_combat.png` | 1-1 战斗房（中场交战）：朵朵在房间中偏右射击，泪弹在飞、飞羽鸟与荒原狼同屏；青苔遗迹场景（大块错缝石板 + 厚石砌墙 + 暖橙壁灯光池 + 垂藤/苔藓/水洼/骸骨/铁栅）；顶栏新 HUD + 左侧「角色属性 / 交易概率」面板 + 右上探索式小地图（怪物头像房型图标） |
| `04_gameplay_combat_b.png` | 1-1 战斗房（东侧锁门）：朵朵贴近东侧石拱门向左射击，「锁」提示与红色锁芯可见，泪弹拖光与荒原狼走位同屏 |
| `05_gameplay_combat_c.png` | 1-1 战斗房（北墙火把区）：朵朵在顶墙双火把暖光下走位，北门锁闭石拱、垂藤、水洼与骸骨点缀，底部荒原狼逼近 |
| `06_heroes_lineup.png` | 角色帧一览（`qa/reports/art_v2_preview/preview_heroes.png`）：朵朵 / 紫黄 / 公爵 / 阳阴（隐藏，黑框眼镜奶龙）各 15 个代表帧 |

## 复现

```powershell
$env:GODOT_BIN = "<Godot 4.7.2 console exe>"
$env:CHROME_PATH = "<Chrome/Chromium exe>"
# 1) 场景 v3 C 变体资产（9 尺寸底图 + 门洞 + 覆盖物 + 标题背景）
python qa/tools/scene_v3_gen.py c all_sizes
# 2) 重建 Web 导出并在 1920×1080 无头 Chrome 实机连拍（默认输出 qa/reports/art_slice/）
npm run build:web
node qa/tools/art_slice_shots.mjs
```

脚本会连拍多张战斗帧（`v2_combat_0..7.png`、`v2_gameplay_*.png`），最终归档时人工挑选最清晰的帧重命名为 `03/04/05`。本目录当前版本对应 `qa/reports/art_slice_p6/`：`v2_combat_2.png → 03`、`v2_combat_3.png → 04`、`v2_combat_5.png → 05`。
