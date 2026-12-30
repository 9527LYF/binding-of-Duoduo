# 美术升级 v2 · 垂直切片实机截图（1920×1080）

对应计划：[../art-upgrade-plan.md](../art-upgrade-plan.md)。三章场景均已换新为 v3 精修像素 + 2.5D 光影（见 [../scene-v3/README.md](../scene-v3/README.md)）；以下截图取自 `game/build/web` 生产导出产物（0.8.3 / `ruleset-p6-4`）在无头 Chrome 1920×1080 下的实机画面，0 控制台错误。

场景光影：高画质下约 **1/3 房间随机**启用「低照度动态光照」——角色暖光主池、泪弹拖光、两盏壁灯暖橙光池，房间四周石墙与角落沉入冷调暗部，形成经典地牢肉鸽式的暗调聚焦观感；其余 2/3 房间为正常亮度的新美术场景（标题/选角页不受影响）。本组 `03/04/05` 截图抓取自低照度房间（该版本截图时尚未引入随机开关；当前构建中同一房间是否压暗由种子哈希随机决定）。

| 文件 | 画面 |
|---|---|
| `01_title.png` | 主菜单：像素艺术字 Logo、青苔遗迹大厅标题背景（`scene_v3/c/title_bg.png`：青绿大块石板 + 壁灯暖光 + 骸骨/蘑菇/水洼/铁栅）、动态火把与上升火星、九宫格石质面板与主按钮 |
| `02_select.png` | 角色选择：朵朵（粉猪，居中选中，地面主色光环）、公爵（左，海星公爵：珊瑚粉五角星/紫貂披风/三角帽白羽/单片眼镜/领结）、紫黄（右，黑牛：炭黑身躯/紫色额发/金角/金鼻环/黄领巾）；青苔遗迹石板底与九宫格信息面板，含初始被动说明 |
| `03_gameplay_combat.png` | 1-1 战斗房（主画面）：朵朵在右侧火把暖光下向左射击，泪弹拖光、泡泡鸭、锁门红芯同屏；暗调低照度下角色与泪弹自带光池，四周墙地沉入暗部 |
| `04_gameplay_combat_b.png` | 1-1 战斗房（双发泪弹）：朵朵居右上近壁灯处连射，两发泪弹 + 敌弹同屏，泡泡鸭逼近，金币与顶部 HUD/小地图完整可见 |
| `05_gameplay_combat_c.png` | 1-1 战斗房（走位拉扯）：朵朵居右中部单发点射，泡泡鸭居中、敌方子弹逼近；暖橙壁灯光池与冷调地面明暗层次清晰 |
| `06_heroes_lineup.png` | 角色帧一览（`qa/reports/art_v2_preview/preview_heroes.png`）：朵朵 / 紫黄 / 公爵 / 阳阴（隐藏，黑框眼镜奶龙）各 15 个代表帧 |

## 复现

```powershell
$env:GODOT_BIN = "<Godot 4.7.2 console exe>"
$env:CHROME_PATH = "<Chrome/Chromium exe>"
# 1) 场景 v3 三章资产（9 尺寸底图 + 门洞 + 覆盖物 + 前景 + 标题背景）
python qa/tools/scene_v3_gen.py all_themes
# 2) 重建 Web 导出并在 1920×1080 无头 Chrome 实机连拍（默认输出 qa/reports/art_slice/）
npm run build:web
node qa/tools/art_slice_shots.mjs
```

脚本会连拍多张战斗帧（`v2_combat_0..7.png`、`v2_gameplay_*.png`），最终归档时人工挑选最清晰的帧重命名为 `03/04/05`。本目录当前版本对应 `qa/reports/art_slice_lowkey/`：`v2_combat_3.png → 03`、`v2_combat_4.png → 04`、`v2_combat_6.png → 05`。
