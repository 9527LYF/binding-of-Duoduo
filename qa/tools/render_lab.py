#!/usr/bin/env python3
"""Render-depth direction sample: keep current hero sprites, upgrade the scene.

This is a concept board, not an in-engine screenshot. It deliberately uses the
existing HD character sprites instead of redrawing them.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import style_lab as sl  # noqa: E402


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "art" / "render-lab"
SPR = ROOT / "game" / "assets" / "sprites_hd"
BASELINE = ROOT / "qa" / "reports" / "web_smoke" / "web_action.png"

C = {
    "outline": (11, 9, 12),
    "wall": (72, 58, 54),
    "wall_hi": (112, 91, 78),
    "wall_dk": (40, 32, 36),
    "wall_mortar": (26, 22, 26),
    "floor": (87, 68, 50),
    "floor_hi": (125, 99, 69),
    "floor_dk": (55, 44, 36),
    "floor_moss": (76, 101, 76),
    "wood": (112, 75, 47),
    "wood_hi": (158, 110, 66),
    "wood_dk": (65, 42, 31),
    "metal": (74, 68, 69),
    "metal_hi": (137, 124, 107),
    "gold": (226, 174, 103),
    "gold_hi": (255, 222, 154),
    "torch": (255, 162, 78),
    "torch_hi": (255, 232, 164),
    "text": (247, 235, 215),
    "muted": (172, 156, 138),
    "hud": (19, 15, 18),
    "teal": (77, 165, 156),
    "blue": (95, 166, 197),
    "crimson": (123, 43, 49),
}


def sprite(name: str, scale: int) -> Image.Image:
    img = Image.open(SPR / name).convert("RGBA")
    return img.resize((img.width * scale, img.height * scale), Image.Resampling.NEAREST)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def shadow(img: Image.Image, cx: int, cy: int, rx: int, ry: int, alpha=130, blur=6):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(0, 0, 0, alpha))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def rim_light(sprite_img: Image.Image, color, grow=3) -> Image.Image:
    """A subtle 1-2px light edge around a sprite, without changing its pixels."""
    a = sprite_img.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(grow))
    rim = Image.new("RGBA", sprite_img.size, color + (0,))
    rim.putalpha(ImageChops.subtract(grown, a))
    return rim


def floor_tile(variant: int) -> Image.Image:
    rng = random.Random(400 + variant * 37)
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 47, 47), fill=C["floor"])
    d.line((0, 0, 47, 0), fill=C["floor_hi"], width=2)
    d.line((0, 0, 0, 47), fill=C["floor_hi"], width=2)
    d.line((0, 47, 47, 47), fill=C["floor_dk"], width=3)
    d.line((47, 0, 47, 47), fill=C["floor_dk"], width=3)
    for _ in range(4):
        x = rng.randrange(7, 38)
        y = rng.randrange(7, 38)
        d.rectangle((x, y, x + rng.choice([2, 3, 5]), y + 2),
                    fill=C["floor_hi"] if rng.random() < 0.45 else C["floor_dk"])
    if variant in (1, 3):
        pts = [(9 + variant * 3, 10), (16, 19), (14, 26), (24, 33), (29, 39)]
        d.line(pts, fill=C["floor_dk"], width=2)
        d.line([(x + 1, y + 1) for x, y in pts], fill=C["floor_hi"], width=1)
    if variant in (0, 2):
        d.ellipse((30, 8, 39, 14), fill=C["floor_moss"])
        d.rectangle((32, 6, 34, 10), fill=C["floor_moss"])
    return img


def draw_side_walls(img: Image.Image):
    d = ImageDraw.Draw(img)
    for x0 in (72, 840):
        d.rectangle((x0, 160, x0 + 48, 496), fill=C["wall_dk"])
        for y in range(160, 496, 24):
            for x in (x0 + 2, x0 + 28):
                d.rectangle((x, y + 2, x + 21, y + 21), fill=C["wall"], outline=C["wall_mortar"], width=2)
                d.line((x + 2, y + 4, x + 19, y + 4), fill=C["wall_hi"], width=1)
        inner = x0 + 48 if x0 == 72 else x0
        d.rectangle((inner - 3, 160, inner + 3, 496), fill=C["outline"])
        d.line((inner - 7 if x0 == 72 else inner + 5, 160,
                inner - 7 if x0 == 72 else inner + 5, 496),
               fill=C["wall_hi"], width=2)


def draw_back_wall(img: Image.Image):
    d = ImageDraw.Draw(img)
    d.rectangle((72, 64, 888, 160), fill=C["wall_mortar"])
    rng = random.Random(17)
    y = 70
    row = 0
    while y < 156:
        h = 21 if row < 4 else 18
        x = 72
        while x < 888:
            w = rng.choice([48, 58, 64, 72, 84])
            if x + w > 888:
                w = 888 - x
            if w < 20:
                break
            c = C["wall"] if rng.random() < 0.68 else mix(C["wall"], C["wall_hi"], 0.18)
            d.rectangle((x + 2, y + 2, x + w - 2, y + h - 2), fill=c, outline=C["wall_mortar"], width=2)
            d.line((x + 4, y + 4, x + w - 5, y + 4), fill=C["wall_hi"], width=2)
            d.line((x + 4, y + h - 4, x + w - 5, y + h - 4), fill=C["wall_dk"], width=2)
            if rng.random() < 0.16:
                d.line((x + 12, y + 8, x + 18, y + 14), fill=C["wall_dk"], width=1)
            x += w
        y += h
        row += 1
    # top cornice + base ledge give the wall a readable height.
    d.rectangle((72, 64, 888, 74), fill=C["wall_dk"])
    d.line((72, 76, 888, 76), fill=C["wall_hi"], width=2)
    d.rectangle((72, 150, 888, 160), fill=C["wall_dk"])
    d.line((72, 150, 888, 150), fill=C["wall_hi"], width=2)
    d.line((72, 160, 888, 160), fill=C["outline"], width=3)
    # brick pilasters
    for px in (104, 170, 806):
        d.rectangle((px, 76, px + 26, 152), fill=mix(C["wall"], C["wall_hi"], 0.18), outline=C["outline"], width=2)
        d.line((px + 4, 80, px + 4, 146), fill=C["wall_hi"], width=2)
        d.line((px + 20, 80, px + 20, 146), fill=C["wall_dk"], width=2)


def draw_door(img: Image.Image):
    d = ImageDraw.Draw(img)
    # stone arch frame
    d.rounded_rectangle((412, 76, 548, 164), 48, fill=C["wall_hi"], outline=C["outline"], width=4)
    d.rounded_rectangle((432, 98, 528, 164), 34, fill=(12, 10, 16), outline=C["outline"], width=4)
    # warm inner edge
    d.arc((432, 98, 528, 164), 190, 350, fill=C["gold"], width=3)
    d.rectangle((430, 150, 530, 166), fill=C["wall_dk"], outline=C["outline"], width=3)
    d.line((434, 151, 526, 151), fill=C["wall_hi"], width=2)
    # a hint of light from beyond the arch
    d.ellipse((458, 138, 502, 156), fill=(104, 64, 39))
    d.ellipse((466, 144, 494, 154), fill=C["torch"])


def draw_torch(img: Image.Image, cx: int, cy: int):
    d = ImageDraw.Draw(img)
    d.rectangle((cx - 8, cy + 6, cx + 8, cy + 18), fill=C["metal"], outline=C["outline"], width=2)
    d.rectangle((cx - 4, cy + 18, cx + 4, cy + 34), fill=C["metal"], outline=C["outline"], width=2)
    d.ellipse((cx - 14, cy - 24, cx + 14, cy + 12), fill=C["torch"], outline=C["outline"], width=3)
    d.ellipse((cx - 7, cy - 16, cx + 7, cy + 5), fill=C["torch_hi"])
    d.ellipse((cx - 4, cy - 8, cx + 4, cy + 2), fill=(255, 248, 208))
    d.rectangle((cx - 16, cy + 3, cx + 16, cy + 7), fill=C["metal_hi"])


def draw_banner(img: Image.Image, x: int, y: int):
    d = ImageDraw.Draw(img)
    # shadow
    d.polygon([(x + 5, y + 3), (x + 51, y + 3), (x + 51, y + 90), (x + 28, y + 102),
               (x + 5, y + 90)], fill=(0, 0, 0, 90))
    d.polygon([(x, y), (x + 44, y), (x + 44, y + 82), (x + 22, y + 96),
               (x, y + 82)], fill=C["crimson"], outline=C["outline"])
    d.line((x + 8, y + 5, x + 8, y + 78), fill=(164, 72, 76), width=2)
    d.line((x + 36, y + 5, x + 36, y + 78), fill=(80, 28, 36), width=2)
    d.polygon([(x + 22, y + 28), (x + 32, y + 42), (x + 22, y + 56), (x + 12, y + 42)],
              fill=C["gold"], outline=C["outline"])
    d.ellipse((x + 18, y + 38, x + 26, y + 46), fill=C["gold_hi"])
    d.line((x + 22, y + 60, x + 22, y + 80), fill=C["gold"], width=2)


def draw_chains(img: Image.Image, x: int, y: int, links: int = 8):
    d = ImageDraw.Draw(img)
    for i in range(links):
        yy = y + i * 11
        d.ellipse((x - 5, yy, x + 5, yy + 13), outline=C["metal"], width=3)
        d.arc((x - 4, yy + 1, x + 4, yy + 10), 210, 330, fill=C["metal_hi"], width=1)


def draw_cobweb(img: Image.Image, x: int, y: int, size: int = 82):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    c = (186, 179, 165, 84)
    for a in (15, 35, 55, 75):
        ex = x + int(size * math.cos(math.radians(a)))
        ey = y + int(size * math.sin(math.radians(a)))
        d.line((x, y, ex, ey), fill=c, width=1)
    for rr in (20, 36, 52, 68):
        pts = []
        for a in range(12, 80, 4):
            pts.append((x + int(rr * math.cos(math.radians(a))), y + int(rr * math.sin(math.radians(a)))))
        d.line(pts, fill=c, width=1)
    img.alpha_composite(layer)


def draw_barrel(img: Image.Image, x: int, y: int):
    d = ImageDraw.Draw(img)
    shadow(img, x + 28, y + 68, 30, 10, 130, 6)
    d.rounded_rectangle((x, y, x + 56, y + 70), 14, fill=C["wood"], outline=C["outline"], width=3)
    d.ellipse((x + 2, y - 8, x + 54, y + 16), fill=C["wood_hi"], outline=C["outline"], width=3)
    d.ellipse((x + 8, y - 4, x + 48, y + 11), fill=C["wood_dk"], outline=C["outline"], width=2)
    for xx in (x + 10, x + 28, x + 46):
        d.line((xx, y + 8, xx, y + 66), fill=C["wood_dk"], width=2)
    for yy in (y + 17, y + 52):
        d.rectangle((x + 2, yy, x + 54, yy + 8), fill=C["metal"], outline=C["outline"], width=1)
        d.line((x + 5, yy + 2, x + 50, yy + 2), fill=C["metal_hi"], width=1)


def draw_crate(img: Image.Image, x: int, y: int):
    d = ImageDraw.Draw(img)
    shadow(img, x + 28, y + 52, 30, 9, 120, 5)
    d.rectangle((x, y, x + 56, y + 54), fill=C["wood"], outline=C["outline"], width=3)
    d.rectangle((x + 5, y + 5, x + 51, y + 49), outline=C["wood_hi"], width=2)
    d.line((x + 7, y + 7, x + 49, y + 47), fill=C["wood_dk"], width=2)
    d.line((x + 49, y + 7, x + 7, y + 47), fill=C["wood_dk"], width=2)
    for px, py in ((x + 5, y + 5), (x + 47, y + 5), (x + 5, y + 43), (x + 47, y + 43)):
        d.ellipse((px, py, px + 5, py + 5), fill=C["metal_hi"], outline=C["outline"])


def draw_mushrooms(img: Image.Image, x: int, y: int):
    d = ImageDraw.Draw(img)
    for dx, dy, r in ((0, 0, 8), (13, 5, 6), (23, 0, 5)):
        d.rectangle((x + dx + r - 2, y + dy + 2, x + dx + r + 1, y + dy + 13), fill=(186, 170, 146), outline=C["outline"])
        d.ellipse((x + dx, y + dy - 2, x + dx + r * 2, y + dy + r), fill=C["teal"], outline=C["outline"], width=2)
        d.ellipse((x + dx + 2, y + dy, x + dx + r * 2 - 4, y + dy + r - 5), fill=(128, 229, 204))


def draw_floor_and_edges(img: Image.Image):
    for r in range(7):
        for c in range(15):
            t = floor_tile((c * 7 + r * 13) % 4)
            img.paste(t, (120 + c * 48, 160 + r * 48), t)
    d = ImageDraw.Draw(img)
    # wet puddles with warm reflections
    for x, y, rx, ry in ((270, 430, 60, 18), (610, 236, 48, 14), (770, 450, 42, 12)):
        d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=(38, 54, 62, 170))
        d.ellipse((x - rx + 12, y - ry + 4, x + rx - 12, y + ry - 4), fill=(48, 72, 82, 150))
        d.arc((x - rx + 10, y - ry + 3, x + rx - 10, y + ry - 3), 200, 320, fill=(157, 187, 174, 150), width=2)
    # floor cracks / moss
    for pts in ([(160, 235), (190, 222), (212, 234), (230, 228)],
                [(520, 385), (556, 374), (578, 388), (610, 380)],
                [(650, 445), (675, 432), (694, 445)]):
        d.line(pts, fill=C["floor_dk"], width=3)
        d.line([(x + 1, y + 1) for x, y in pts], fill=C["floor_hi"], width=1)
    # ambient occlusion: wall/floor seam and inner side seams
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    for i in range(28):
        a = int(120 * (1.0 - i / 28.0) ** 1.7)
        ld.rectangle((120, 160 + i, 840, 161 + i), fill=(0, 0, 0, a))
    for i in range(18):
        a = int(90 * (1.0 - i / 18.0) ** 1.5)
        ld.rectangle((120 + i, 160, 121 + i, 496), fill=(0, 0, 0, a))
        ld.rectangle((839 - i, 160, 840 - i, 496), fill=(0, 0, 0, a))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(4)))
    # foreground bottom lip: the room reads as a cutaway, not a flat rectangle.
    d = ImageDraw.Draw(img)
    d.rectangle((72, 496, 888, 512), fill=C["wall_dk"], outline=C["outline"], width=3)
    d.line((76, 500, 884, 500), fill=C["wall_hi"], width=2)


def draw_hud_target(img: Image.Image):
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 960, 64), fill=C["hud"])
    d.line((0, 2, 960, 2), fill=C["wall_hi"], width=1)
    d.line((0, 62, 960, 62), fill=C["gold"], width=2)
    for i in range(3):
        s = sprite("heartFull.png", 2)
        img.alpha_composite(s, (18 + i * 33, 19))
    coin = sprite("coin.png", 2)
    img.alpha_composite(coin, (168, 21))
    sl.text(d, (190, 15), "08", 16, C["text"])
    bomb = sprite("bombPickup.png", 2)
    img.alpha_composite(bomb, (232, 19))
    sl.text(d, (256, 15), "01", 16, C["text"])
    key = sprite("key.png", 2)
    img.alpha_composite(key, (296, 19))
    sl.text(d, (322, 15), "01", 16, C["text"])
    sl.text(d, (392, 11), "1-1  泥沼地窖", 17, C["text"])
    sl.text(d, (392, 34), "种子 DD-7K3M-9Q2X", 13, C["muted"])
    sl.text(d, (620, 11), "时间 03:52", 16, C["text"])
    sl.text(d, (620, 34), "连击 12 · 协同 3 · 套装 1/4", 13, C["muted"])
    # beveled minimap
    sl.rounded(d, (838, 8, 950, 56), 7, (13, 11, 14), C["metal"], 2)
    for r in range(3):
        for c in range(3):
            col = C["floor_hi"] if (r, c) != (1, 1) else C["gold"]
            d.rectangle((854 + c * 18, 15 + r * 13, 866 + c * 18, 24 + r * 13),
                        fill=col, outline=C["outline"])
    d.rectangle((874, 30, 884, 38), outline=C["gold_hi"], width=2)


def draw_target() -> Image.Image:
    img = Image.new("RGBA", (960, 540), (15, 13, 17, 255))
    draw_floor_and_edges(img)
    draw_back_wall(img)
    draw_side_walls(img)
    draw_door(img)
    draw_banner(img, 318, 78)
    draw_chains(img, 610, 70, 8)
    draw_chains(img, 136, 176, 5)
    draw_cobweb(img, 74, 76, 86)
    draw_torch(img, 244, 112)
    draw_torch(img, 708, 112)
    # door light spill on the floor
    spill = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(spill)
    sd.polygon([(438, 160), (522, 160), (608, 300), (352, 300)], fill=(255, 166, 88, 36))
    img.alpha_composite(spill.filter(ImageFilter.GaussianBlur(22)))
    # props
    draw_barrel(img, 150, 384)
    draw_crate(img, 760, 394)
    chest = sprite("chest.png", 3)
    shadow(img, 716, 400, 28, 8, 120, 4)
    img.alpha_composite(chest, (692, 358))
    draw_mushrooms(img, 194, 446)
    # characters: the current sprites, unchanged
    hero = sprite("heroDuoduo_0.png", 3)
    pig = sprite("piglet_0.png", 3)
    duck = sprite("ducky_0.png", 3)
    shadow(img, 480, 328, 36, 11, 145, 6)
    shadow(img, 318, 310, 20, 7, 125, 4)
    shadow(img, 666, 338, 20, 7, 125, 4)
    img.alpha_composite(pig, (300, 276))
    img.alpha_composite(duck, (648, 304))
    img.alpha_composite(hero, (444, 250))
    # a soft warm rim on the hero only; sprite pixels themselves are unchanged.
    img.alpha_composite(rim_light(hero, (255, 220, 164), 3), (444, 250))
    # projectiles (current tear sprite + glow)
    for x, y in ((552, 228), (600, 254), (400, 242), (430, 292), (690, 250)):
        t = sprite("tear.png", 3)
        img.alpha_composite(t, (x, y))
    # light pools (drawn after sprites so the torches visibly light the room)
    img = sl.add_glow(img, 244, 116, 190, 150, C["torch"], 0.55, 54)
    img = sl.add_glow(img, 708, 116, 190, 150, C["torch"], 0.55, 54)
    img = sl.add_glow(img, 480, 180, 230, 120, C["torch"], 0.22, 70)
    for x, y in ((552, 228), (600, 254), (400, 242), (430, 292), (690, 250)):
        img = sl.add_glow(img, x + 10, y + 10, 30, 30, (255, 210, 225), 0.5, 16)
    # dust motes
    rng = random.Random(92)
    d = ImageDraw.Draw(img)
    for _ in range(70):
        x, y = rng.randrange(80, 890), rng.randrange(70, 500)
        a = rng.randrange(30, 110)
        d.point((x, y), fill=(255, 225, 180, a))
        if rng.random() < 0.22:
            d.rectangle((x, y, x + 1, y + 1), fill=(255, 231, 189, a))
    img = sl.add_vignette(img, 0.62)
    img = sl.add_grain(img, 41, 16)
    draw_hud_target(img)
    return img.convert("RGB")


def draw_board() -> Image.Image:
    board = Image.new("RGB", (1920, 1080), (15, 14, 19))
    d = ImageDraw.Draw(board)
    d.rectangle((0, 0, 1920, 56), fill=(27, 23, 26))
    sl.text(d, (28, 10), "渲染方向 · 保留当前角色，升级场景与光影", 30, C["text"], "la", 2, C["outline"])
    sl.text(d, (1892, 16), "同一房间 / 同一批角色", 17, C["muted"], "ra")
    if BASELINE.exists():
        board.paste(Image.open(BASELINE).convert("RGB"), (0, 56))
    target = draw_target()
    board.paste(target, (960, 56))
    # labels on the two panels
    d = ImageDraw.Draw(board)
    sl.rounded(d, (18, 550, 210, 584), 12, (10, 8, 12), C["gold"], 2)
    sl.text(d, (114, 567), "现在 · v0.6.0", 17, C["text"], "mm")
    sl.rounded(d, (978, 550, 1300, 584), 12, (10, 8, 12), C["gold"], 2)
    sl.text(d, (1139, 567), "目标 · 2.5D 场景渲染", 17, C["text"], "mm")
    # lower panel
    d.rectangle((0, 596, 1920, 1080), fill=(18, 16, 22))
    d.line((0, 596, 1920, 596), fill=C["gold"], width=2)
    sl.text(d, (40, 630), "不是换贴图：角色保留，场景升级", 38, C["text"], "la", 2, C["outline"])
    sl.text(d, (40, 684), "现有 24×26 角色与敌人精灵不改；把画面预算从“换色/换图”转到空间、光照、材质和动效。", 19, C["muted"])
    bullets = [
        "场景几何：2.5D 后墙高度、门洞纵深、侧墙切面、地板/墙脚关系。",
        "材质细节：砖缝、倒角、裂纹、苔藓、水洼、木纹、金属高光；不是整张换色。",
        "光照：壁灯火池、门口漏光、冷色环境光、接触阴影、墙脚 AO、角色受光轮廓。",
        "环境叙事：旗帜、锁链、蛛网、木桶、木箱、宝箱、蘑菇、浮尘。",
        "后处理：克制的 bloom、暗角、颗粒、颜色分级；先保可读性再谈氛围。",
        "动效：火苗、火星、弹道光晕、击中粒子、受击顿帧、清房/ Boss 演出继续加强。",
    ]
    y = 748
    for b in bullets:
        sl.text(d, (40, y), "· " + b, 19, C["text"])
        y += 38
    # render layer stack
    sl.text(d, (1130, 630), "渲染层", 24, C["gold"])
    layers = [
        ("01  场景骨架", "墙体高度 / 门洞 / 侧墙 / 地板", C["wall"]),
        ("02  材质", "砖石 / 木纹 / 苔藓 / 水洼", C["floor"]),
        ("03  道具与叙事", "旗帜 / 锁链 / 木桶 / 蛛网 / 蘑菇", C["crimson"]),
        ("04  角色", "保留现有精灵，不改模型", C["teal"]),
        ("05  光照", "火光 / 漏光 / AO / 接触阴影 / 轮廓光", C["torch"]),
        ("06  后处理", "bloom / 暗角 / 颗粒 / 颜色分级", C["gold"]),
    ]
    yy = 680
    for name, desc, color in layers:
        sl.rounded(d, (1130, yy, 1876, yy + 48), 8, (27, 23, 28), color, 2)
        d.rectangle((1130, yy + 8, 1144, yy + 40), fill=color)
        sl.text(d, (1160, yy + 8), name, 18, C["text"])
        sl.text(d, (1430, yy + 10), desc, 15, C["muted"])
        yy += 56
    sl.text(d, (1130, 1034), "角色模型：保持现状；变化来自场景的厚度、光和空气。", 17, C["gold_hi"])
    return board


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_board().save(OUT / "D_render_depth.png", optimize=True)
    print("wrote D_render_depth.png")


if __name__ == "__main__":
    main()
