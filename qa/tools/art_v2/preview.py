"""离线预览：按与 GDScript 相同的规则拼出整间房，快速肉眼检查美术资产。"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image

from .core import PREVIEW_DIR, OUT_DIR, comp, new, save_preview

T = 48


def _load(key: str) -> Image.Image:
    p = OUT_DIR / "env" / f"{key}.png"
    return Image.open(p).convert("RGBA")


def compose_room(cols=17, rows=11, doors=("n", "s", "w", "e"), dv=0, locked=False) -> Image.Image:
    w, h = cols * T, rows * T
    img = new(w, h)
    floor = [_load(f"tile_floor_{v}") for v in range(8)]
    wall = [_load(f"tile_wall_{v}") for v in range(6)]
    midc, midr = (cols - 1) // 2, (rows - 1) // 2
    # 1) 地板
    for r in range(1, rows - 1):
        for c in range(1, cols - 1):
            hv = (c * 13 + r * 29 + dv * 7 + (c * r) % 5) % 8
            # 防止同变体左右相邻：按 2×2 区块分配基色再扰动
            hv = ((c // 2) * 5 + (r // 2) * 11 + dv * 3 + ((c + r) & 1) * 0) % 8
            if (c + r) % 5 == 0:
                hv = (hv + 3) % 8
            img.paste(floor[hv], (c * T, r * T))
    # 2) 贴花（确定性）
    rng = random.Random(1234 + dv * 97 + cols * 7 + rows * 3)
    fx0, fy0, fx1, fy1 = T + 6, T + 6, w - T - 6, h - T - 6
    cxm, cym = w / 2, h / 2

    def place(key, n, margin=10, avoid_center=95):
        nonlocal img
        tiles = [_load(key)] if isinstance(key, str) else [_load(k) for k in key]
        done = 0
        tries = 0
        while done < n and tries < 200:
            tries += 1
            src = rng.choice(tiles)
            x = rng.randint(fx0 + margin, fx1 - src.width - margin)
            y = rng.randint(fy0 + margin, fy1 - src.height - margin)
            if ((x + src.width / 2 - cxm) ** 2 + (y + src.height / 2 - cym) ** 2) ** 0.5 < avoid_center:
                continue
            layer = new(w, h)
            layer.paste(src, (x, y))
            img = comp(img, layer)
            done += 1

    place(["decal_crack_0", "decal_crack_1"], 3, avoid_center=70)
    place(["decal_puddle_0", "decal_puddle_1"], 2, avoid_center=80)
    place(["decal_moss_0", "decal_moss_1"], 3, avoid_center=85)
    place(["decal_rubble_0", "decal_rubble_1"], 2)
    place("decal_bones_0", 1)
    place("decal_mushroom_0", 1, margin=-4, avoid_center=110)
    place("decal_grate_0", 1, margin=-12)
    # 3) 墙环
    for r in range(rows):
        for c in range(cols):
            if c == 0 or r == 0 or c == cols - 1 or r == rows - 1:
                hv = (c * 7 + r * 17 + dv * 5 + (c * 3 + r * 5) % 4) % 6
                img.paste(wall[hv], (c * T, r * T))
    # 4) 压边与角柱
    trim_top, trim_bottom = _load("trim_top"), _load("trim_bottom")
    trim_left, trim_right = _load("trim_left"), _load("trim_right")
    for c in range(1, cols - 1):
        img.paste(trim_top, (c * T, T - trim_top.height))
        img.paste(trim_bottom, (c * T, (rows - 1) * T))
    for r in range(1, rows - 1):
        img.paste(trim_left, (T - trim_left.width, r * T))
        img.paste(trim_right, ((cols - 1) * T, r * T))
    for key, (px, py) in (("corner_tl", (0, 0)), ("corner_tr", (w - T, 0)), ("corner_bl", (0, h - T)), ("corner_br", (w - T, h - T))):
        img.paste(_load(key), (px, py))
    # 5) 门洞
    for d in doors:
        state = "locked" if locked else "open"
        tex = _load(f"doorway_{d}_{state}")
        if d == "n":
            px, py = midc * T - 24, -24
        elif d == "s":
            px, py = midc * T - 24, (rows - 1) * T - 24
        elif d == "w":
            px, py = -24, midr * T - 24
        else:
            px, py = (cols - 1) * T - 24, midr * T - 24
        layer = new(w, h)
        layer.paste(tex, (px, py))
        img = comp(img, layer)
    # 6) 地板内沿 AO
    px = img.load()
    for i, a in enumerate((70, 48, 30, 16)):
        for k in range(4):
            # 顶
            for x in range(T, w - T):
                for y in (T + k, T + k + 4, T + k + 8) if False else (T + k,):
                    r0, g0, b0, a0 = px[x, y]
                    px[x, y] = (r0, g0, b0, a0)
        # 用叠加暗带实现（避免逐像素 GDScript 大循环，此处直接 alpha 叠层）
        band = new(w, h)
        from PIL import ImageDraw
        bd = ImageDraw.Draw(band)
        bd.rectangle([T, T, w - T - 1, T + 5 + i], fill=(10, 6, 16, a))
        bd.rectangle([T, h - T - 6 - i, w - T - 1, h - T - 1], fill=(10, 6, 16, a))
        bd.rectangle([T, T, T + 5 + i, h - T - 1], fill=(10, 6, 16, a))
        bd.rectangle([w - T - 6 - i, T, w - T - 1, h - T - 1], fill=(10, 6, 16, a))
        # 挖掉中央区域，只保留边框带
        hole = new(w, h)
        ImageDraw.Draw(hole).rectangle([T + 6 + i, T + 6 + i, w - T - 7 - i, h - T - 7 - i], fill=(0, 0, 0, 0))
        import numpy as np
        arr = np.array(band)
        hm = np.zeros((h, w), dtype=bool)
        hm[T + 6 + i : h - T - 6 - i, T + 6 + i : w - T - 6 - i] = True
        arr[hm, 3] = 0
        img = comp(img, Image.fromarray(arr, "RGBA"))
    return img


def build_preview():
    room = compose_room(17, 11, ("n", "s", "w", "e"), dv=1, locked=False)
    # 拼到 960×540 逻辑画布上（与实机一致的摆位：房顶 y=38，x=72；顶部被 HUD 遮挡）
    canvas = Image.new("RGBA", (960, 540), (16, 12, 22, 255))
    canvas.alpha_composite(room, (72, 38))
    # 遮住顶部 HUD 区
    from PIL import ImageDraw
    ImageDraw.Draw(canvas).rectangle([0, 0, 960, 63], fill=(20, 18, 30, 255))
    save_preview("preview_room", canvas)
    # 资产一览（放大的细节板）
    sheet = Image.new("RGBA", (sp_w := 6 * 110, 40 * 8 + 130), (24, 18, 30, 255))
    for v in range(8):
        sheet.paste(_load(f"tile_floor_{v}"), (8 + v * 100, 8))
    for v in range(6):
        sheet.paste(_load(f"tile_wall_{v}"), (8 + v * 100, 62))
    for i, k in enumerate(["corner_tl", "corner_tr", "corner_bl", "corner_br", "trim_top", "trim_bottom", "trim_left", "trim_right"]):
        sheet.alpha_composite(_load(k), (8 + i * 100, 116))
    for i, k in enumerate(["prop_crate", "prop_bones", "prop_mushroom", "prop_root", "torch_0", "torch_1", "torch_2", "torch_3"]):
        sheet.alpha_composite(_load(k), (8 + i * 100, 170))
    for i, k in enumerate(["decal_puddle_0", "decal_puddle_1", "decal_moss_0", "decal_bones_0", "decal_mushroom_0", "decal_grate_0"]):
        sheet.alpha_composite(_load(k), (8 + (i % 4) * 150, 236 + (i // 4) * 70))
    for i, d in enumerate(["n", "s", "w", "e"]):
        sheet.alpha_composite(_load(f"doorway_{d}_open"), (8 + i * 100, 360))
        sheet.alpha_composite(_load(f"doorway_{d}_locked"), (430 + (i % 2) * 100, 360 + (i // 2) * 0))
    save_preview("preview_assets", sheet, scale=2)


if __name__ == "__main__":
    build_preview()
