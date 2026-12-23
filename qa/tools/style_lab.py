#!/usr/bin/env python3
"""Generate three visual-direction boards for 朵朵的结合.

Only writes PNGs under docs/art/style-lab; never touches game assets or runtime.
Run with:
    python qa/tools/style_lab.py
"""

from __future__ import annotations

import math
import random
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "art" / "style-lab"
FONT = ROOT / "game" / "assets" / "font" / "fusion-pixel-12px-proportional-zh_hans.ttf"
BASELINE_TITLE = ROOT / "qa" / "reports" / "web_smoke" / "web_title.png"
BASELINE_ACTION = ROOT / "qa" / "reports" / "web_smoke" / "web_action.png"


STYLES = {
    "A": {
        "key": "A_dark_handdrawn",
        "title": "A · 暗黑手绘童话",
        "subtitle": "厚描边 · 暗色地牢 · 戏剧光影 · 怪诞童话",
        "bg": (17, 13, 20),
        "panel": (27, 21, 31),
        "sheet_bg": (19, 15, 24),
        "outline": (8, 6, 10),
        "outline_w": 3,
        "wall": (59, 48, 64),
        "wall_hi": (86, 70, 92),
        "wall_dk": (34, 27, 38),
        "floor": (98, 81, 60),
        "floor_hi": (126, 106, 78),
        "floor_dk": (67, 55, 44),
        "floor_accent": (80, 104, 77),
        "torch": (255, 169, 82),
        "torch_hi": (255, 227, 151),
        "text": (245, 234, 212),
        "muted": (178, 164, 149),
        "gold": (227, 172, 98),
        "danger": (235, 100, 110),
        "heart": (255, 111, 140),
        "hero_pink": (247, 142, 166),
        "hero_pink_hi": (255, 191, 204),
        "hero_pink_dk": (199, 96, 122),
        "outfit": (46, 119, 112),
        "outfit_hi": (80, 162, 147),
        "outfit_dk": (27, 78, 81),
        "flower": (255, 207, 104),
        "flower_hi": (255, 235, 168),
        "tear": (255, 208, 228),
        "tear_hi": (255, 255, 255),
        "enemy": (163, 105, 96),
        "enemy_hi": (211, 149, 125),
        "ui_fill": (30, 23, 34),
        "ui_line": (177, 134, 80),
        "ui_sel": (255, 204, 126),
        "card_fill": (37, 29, 43),
        "rim": (255, 223, 177),
        "sheet_accent": (235, 177, 103),
        "swatches": ["#17131B", "#231D27", "#3A3040", "#62513C", "#2E7770", "#F78EA6", "#FFCF68", "#FFB45C"],
        "notes": [
            "方向：暗黑手绘童话；氛围优先，偏怪诞、厚重。",
            "关键词：粗黑描边 / 低饱和地牢 / 暖色火光 / 裂纹、苔藓 / 大眼角色。",
            "适合：想要更接近暗黑手绘地牢的气质，接受角色和地砖重绘。",
            "成本：中；地砖、角色、UI 重绘 + 烘焙光影即可落地。",
            "风险：暗部容易吃掉细节，必须用暖光和高对比轮廓保可读性。",
        ],
    },
    "B": {
        "key": "B_bright_pixel",
        "title": "B · 明亮高细节像素",
        "subtitle": "高饱和 · Q 版比例 · 清晰描边 · 密集细节 · 明快弹幕",
        "bg": (20, 27, 48),
        "panel": (30, 42, 70),
        "sheet_bg": (23, 32, 56),
        "outline": (22, 28, 55),
        "outline_w": 3,
        "wall": (82, 92, 148),
        "wall_hi": (132, 145, 214),
        "wall_dk": (49, 55, 102),
        "floor": (98, 180, 156),
        "floor_hi": (144, 222, 196),
        "floor_dk": (61, 126, 120),
        "floor_accent": (255, 218, 118),
        "torch": (255, 180, 72),
        "torch_hi": (255, 246, 182),
        "text": (255, 247, 225),
        "muted": (182, 201, 228),
        "gold": (255, 209, 92),
        "danger": (255, 110, 140),
        "heart": (255, 101, 135),
        "hero_pink": (255, 119, 158),
        "hero_pink_hi": (255, 184, 206),
        "hero_pink_dk": (205, 75, 121),
        "outfit": (24, 174, 160),
        "outfit_hi": (90, 235, 205),
        "outfit_dk": (15, 113, 118),
        "flower": (255, 219, 80),
        "flower_hi": (255, 247, 167),
        "tear": (113, 235, 255),
        "tear_hi": (255, 255, 255),
        "enemy": (255, 164, 87),
        "enemy_hi": (255, 214, 130),
        "ui_fill": (22, 32, 56),
        "ui_line": (255, 207, 96),
        "ui_sel": (255, 237, 153),
        "card_fill": (30, 43, 72),
        "rim": (255, 255, 255),
        "sheet_accent": (255, 220, 105),
        "swatches": ["#141B30", "#1E2A46", "#525C94", "#62B49C", "#FF779E", "#FFDB50", "#71EBFF", "#FFA457"],
        "notes": [
            "方向：明亮高细节像素；轻快、卡通、战斗反馈醒目。",
            "关键词：高饱和 / Q 版大头身 / 2px 干净描边 / 地砖细节多 / 明亮弹幕。",
            "适合：想要更接近明快动作地牢的爽感、角色更可爱、整体更亮。",
            "成本：高；角色、敌人、Boss、地砖和 UI 都需要更大规模重绘。",
            "风险：细节容易堆成视觉噪音，需要严格限制每屏主色和高光数量。",
        ],
    },
    "C": {
        "key": "C_hybrid",
        "title": "C · 暗色地牢 + 明亮角色/特效",
        "subtitle": "暗底 · 高饱和角色 · 暖冷对比 · 厚描边 · 克制后处理",
        "bg": (12, 12, 18),
        "panel": (19, 19, 29),
        "sheet_bg": (15, 15, 23),
        "outline": (4, 5, 10),
        "outline_w": 3,
        "wall": (40, 42, 55),
        "wall_hi": (70, 71, 94),
        "wall_dk": (23, 24, 34),
        "floor": (53, 50, 63),
        "floor_hi": (85, 79, 96),
        "floor_dk": (32, 30, 43),
        "floor_accent": (63, 118, 118),
        "torch": (255, 154, 76),
        "torch_hi": (255, 216, 140),
        "text": (250, 240, 224),
        "muted": (168, 166, 187),
        "gold": (210, 160, 85),
        "danger": (255, 96, 126),
        "heart": (255, 83, 119),
        "hero_pink": (255, 139, 170),
        "hero_pink_hi": (255, 197, 214),
        "hero_pink_dk": (203, 88, 126),
        "outfit": (26, 202, 177),
        "outfit_hi": (96, 245, 218),
        "outfit_dk": (15, 112, 119),
        "flower": (255, 206, 86),
        "flower_hi": (255, 245, 165),
        "tear": (125, 247, 255),
        "tear_hi": (255, 255, 255),
        "enemy": (130, 112, 160),
        "enemy_hi": (191, 171, 223),
        "ui_fill": (12, 12, 19),
        "ui_line": (210, 160, 85),
        "ui_sel": (255, 210, 130),
        "card_fill": (22, 21, 32),
        "rim": (255, 229, 175),
        "sheet_accent": (255, 203, 121),
        "swatches": ["#0C0C12", "#13131D", "#282A37", "#35323F", "#1ACAB1", "#FF8BAA", "#FFCE56", "#7DF7FF"],
        "notes": [
            "方向：暗色地牢托底，角色/弹幕/道具/UI 用高饱和与暖冷对比提亮。",
            "关键词：暗底 / 厚描边 / 暖火把 + 冷影 / 明亮角色 / 克制 bloom 与暗角。",
            "适合：既要有氛围，又希望战斗反馈够醒目；综合 A 的氛围与 B 的可读性。",
            "成本：中；先改暗底与光影，再集中提亮角色、弹幕和 HUD。",
            "风险：需要统一描边和光色规则，避免“暗底 + 亮色”变成两种画风拼接。",
        ],
    },
}


def col(style, key):
    return tuple(style[key])


@lru_cache(maxsize=None)
def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT), size)


def text(draw, xy, s, size, fill, anchor="la", stroke=0, stroke_fill=None, shadow=None):
    f = font(size)
    if shadow is not None:
        draw.text((xy[0] + 2, xy[1] + 3), s, font=f, fill=shadow, anchor=anchor,
                  stroke_width=stroke, stroke_fill=shadow)
    draw.text(xy, s, font=f, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=stroke_fill)


def rounded(draw, box, radius, fill, outline=None, width=1):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def heart_points(cx, cy, r, n=40):
    pts = []
    for i in range(n):
        t = math.tau * i / n
        x = 16.0 * (math.sin(t) ** 3)
        y = 13.0 * math.cos(t) - 5.0 * math.cos(2 * t) - 2.0 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * r / 16.0, cy - y * r / 16.0))
    return pts


def draw_heart(draw, cx, cy, r, fill, outline, width=2):
    pts = heart_points(cx, cy, r)
    draw.polygon(pts, fill=fill)
    draw.line(pts + [pts[0]], fill=outline, width=width, joint="curve")
    draw.ellipse((cx - r * 0.42, cy - r * 0.34, cx - r * 0.20, cy - r * 0.12), fill=(255, 236, 237))


def draw_coin(draw, cx, cy, r, style):
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=style["gold"], outline=style["outline"], width=2)
    draw.ellipse((cx - r * 0.55, cy - r * 0.55, cx + r * 0.55, cy + r * 0.55), outline=style["torch_hi"], width=2)
    draw.line((cx, cy - r * 0.55, cx, cy + r * 0.55), fill=style["torch_hi"], width=2)


def draw_key(draw, cx, cy, r, style):
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), outline=style["gold"], width=3)
    draw.line((cx + r * 0.2, cy + r * 0.2, cx + r * 1.5, cy + r * 1.5), fill=style["gold"], width=3)
    draw.line((cx + r * 1.0, cy + r * 1.5, cx + r * 1.5, cy + r * 1.0), fill=style["gold"], width=2)


def draw_bomb(draw, cx, cy, r, style):
    draw.ellipse((cx - r, cy - r * 0.9, cx + r, cy + r * 1.1), fill=(48, 48, 58), outline=style["outline"], width=2)
    draw.arc((cx - r * 0.5, cy - r * 0.5, cx + r * 0.5, cy + r * 0.3), 200, 300, fill=style["muted"], width=2)
    draw.line((cx + r * 0.4, cy - r * 0.8, cx + r * 0.7, cy - r * 1.4), fill=style["torch"], width=2)
    draw.ellipse((cx + r * 0.5, cy - r * 1.6, cx + r * 0.9, cy - r * 1.2), fill=style["torch_hi"])


def add_glow(img, cx, cy, rx, ry, color, strength=1.0, blur=44):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    a = int(86 * strength)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(color[0], color[1], color[2], a))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    return Image.alpha_composite(img.convert("RGBA"), layer)


def add_vignette(img, strength=0.45):
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w]
    dx = (xx - w * 0.5) / (w * 0.5)
    dy = (yy - h * 0.5) / (h * 0.5)
    d = np.sqrt(dx * dx + dy * dy)
    a = np.clip((d - 0.35) * strength, 0.0, 0.72)
    v = np.zeros((h, w, 4), dtype=np.uint8)
    v[:, :, 3] = (a * 255).astype(np.uint8)
    return Image.alpha_composite(img.convert("RGBA"), Image.fromarray(v, "RGBA"))


def add_grain(img, seed=7, strength=14):
    rng = random.Random(seed)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(1400):
        x = rng.randrange(img.width)
        y = rng.randrange(img.height)
        d.point((x, y), fill=(255, 245, 225, rng.randrange(4, strength)))
    return Image.alpha_composite(img.convert("RGBA"), layer)


@lru_cache(maxsize=None)
def floor_tile(style_key, variant):
    s = STYLES[style_key]
    rng = random.Random(1000 + variant * 31 + (0 if style_key == "A" else 7))
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 47, 47), fill=s["floor"])
    d.line((0, 0, 47, 0), fill=s["floor_hi"], width=2)
    d.line((0, 0, 0, 47), fill=s["floor_hi"], width=2)
    d.line((0, 47, 47, 47), fill=s["floor_dk"], width=2)
    d.line((47, 0, 47, 47), fill=s["floor_dk"], width=2)
    for _ in range(5):
        x = rng.randrange(8, 40)
        y = rng.randrange(8, 40)
        c = s["floor_hi"] if rng.random() < 0.55 else s["floor_dk"]
        d.rectangle((x, y, x + rng.choice([2, 3, 4]), y + 2), fill=c)
    if variant in (1, 3):
        pts = [(8 + variant * 5, 11), (17, 20), (14, 26), (25, 33), (30, 38)]
        d.line(pts, fill=s["floor_dk"], width=2)
        d.line([(p[0] + 1, p[1] + 1) for p in pts], fill=s["floor_hi"], width=1)
    if variant in (0, 2):
        d.ellipse((29, 8, 38, 14), fill=s["floor_accent"])
        d.rectangle((32, 6, 34, 9), fill=s["floor_accent"])
        d.point((30, 10), fill=s["floor_hi"])
    if style_key == "C":
        d.point((10, 31), fill=s["floor_hi"])
        d.point((36, 35), fill=s["floor_hi"])
    return img


@lru_cache(maxsize=None)
def wall_tile(style_key, variant):
    s = STYLES[style_key]
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 47, 47), fill=s["wall_dk"])
    for row in range(2):
        off = 0 if row == 0 else 14
        for x in range(-off, 48, 28):
            bx0, by0 = x + 1, row * 24 + 2
            bx1, by1 = x + 25, row * 24 + 21
            d.rectangle((bx0, by0, bx1, by1), fill=s["wall"], outline=s["outline"], width=2)
            d.line((bx0 + 2, by0 + 2, bx1 - 2, by0 + 2), fill=s["wall_hi"], width=2)
            d.line((bx0 + 2, by1 - 2, bx1 - 2, by1 - 2), fill=s["wall_dk"], width=2)
            if (variant + row + x // 28) % 4 == 0:
                d.line((bx0 + 7, by0 + 11, bx0 + 12, by0 + 14), fill=s["wall_dk"], width=1)
    return img


def make_duoduo(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (64, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol, w = s["outline"], s["outline_w"]
    # boots + overalls
    d.rounded_rectangle((20, 56, 29, 69), 4, fill=s["outfit_dk"], outline=ol, width=w)
    d.rounded_rectangle((35, 56, 44, 69), 4, fill=s["outfit_dk"], outline=ol, width=w)
    d.rounded_rectangle((18, 37, 46, 60), 9, fill=s["outfit"], outline=ol, width=w)
    d.rectangle((18, 53, 46, 60), fill=s["outfit_dk"])
    d.line((18, 53, 46, 53), fill=ol, width=max(1, w - 1))
    d.rectangle((25, 38, 39, 50), fill=s["outfit_hi"])
    d.line((25, 38, 39, 38), fill=ol, width=1)
    d.line((24, 38, 28, 46), fill=ol, width=3)
    d.line((40, 38, 36, 46), fill=ol, width=3)
    d.ellipse((29, 44, 32, 47), fill=s["flower"])
    d.ellipse((32, 44, 35, 47), fill=s["flower"])
    # arms
    d.rounded_rectangle((5, 40, 20, 51), 6, fill=s["hero_pink"], outline=ol, width=w)
    d.rounded_rectangle((44, 40, 59, 51), 6, fill=s["hero_pink"], outline=ol, width=w)
    d.ellipse((4, 46, 12, 53), fill=s["hero_pink_hi"], outline=ol, width=w)
    d.ellipse((52, 46, 60, 53), fill=s["hero_pink_hi"], outline=ol, width=w)
    # ears + head
    d.ellipse((2, 8, 18, 24), fill=s["hero_pink"], outline=ol, width=w)
    d.ellipse((46, 8, 62, 24), fill=s["hero_pink"], outline=ol, width=w)
    d.ellipse((6, 12, 14, 20), fill=s["hero_pink_hi"])
    d.ellipse((50, 12, 58, 20), fill=s["hero_pink_hi"])
    d.ellipse((8, 10, 56, 49), fill=s["hero_pink"], outline=ol, width=w)
    d.ellipse((15, 15, 29, 26), fill=s["hero_pink_hi"])
    # flower
    for dx, dy in [(0, -5), (-5, 0), (5, 0), (0, 5), (-4, -4), (4, -4), (-4, 4), (4, 4)]:
        d.ellipse((10 + dx - 4, 6 + dy - 4, 10 + dx + 4, 6 + dy + 4), fill=s["flower"], outline=ol, width=1)
    d.ellipse((7, 3, 13, 9), fill=s["flower_hi"], outline=ol, width=1)
    # snout, eyes, cheeks
    d.ellipse((24, 30, 40, 40), fill=s["hero_pink_hi"], outline=ol, width=w)
    d.ellipse((28, 33, 30, 35), fill=s["hero_pink_dk"])
    d.ellipse((34, 33, 36, 35), fill=s["hero_pink_dk"])
    d.ellipse((18, 22, 24, 29), fill=ol)
    d.ellipse((40, 22, 46, 29), fill=ol)
    d.ellipse((20, 23, 22, 25), fill=(255, 255, 255))
    d.ellipse((42, 23, 44, 25), fill=(255, 255, 255))
    d.ellipse((11, 32, 18, 38), fill=s["hero_pink_dk"])
    d.ellipse((46, 32, 53, 38), fill=s["hero_pink_dk"])
    if style_key == "C":
        d.arc((8, 10, 56, 49), 195, 285, fill=s["rim"], width=2)
        d.arc((18, 37, 46, 60), 190, 270, fill=s["rim"], width=1)
    return img


def make_landou(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (64, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol, w = s["outline"], s["outline_w"]
    d.ellipse((14, 25, 50, 68), fill=(90, 145, 245), outline=ol, width=w)
    d.ellipse((21, 31, 43, 55), fill=(135, 180, 255))
    d.ellipse((15, 60, 29, 68), fill=(60, 92, 173), outline=ol, width=w)
    d.ellipse((35, 60, 49, 68), fill=(60, 92, 173), outline=ol, width=w)
    d.rectangle((18, 48, 46, 55), fill=(244, 142, 72), outline=ol, width=2)
    d.polygon([(32, 29), (42, 15), (47, 23), (36, 33)], fill=(95, 190, 110), outline=ol)
    d.line((32, 27, 37, 19), fill=(191, 239, 150), width=2)
    d.ellipse((21, 39, 26, 45), fill=ol)
    d.ellipse((38, 39, 43, 45), fill=ol)
    d.ellipse((23, 40, 25, 42), fill=(255, 255, 255))
    d.ellipse((40, 40, 42, 42), fill=(255, 255, 255))
    d.arc((25, 44, 39, 53), 20, 160, fill=ol, width=2)
    if style_key == "C":
        d.arc((14, 25, 50, 68), 190, 275, fill=s["rim"], width=2)
    return img


def make_juanjuan(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (64, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol, w = s["outline"], s["outline_w"]
    for cx, cy, r in [(20, 20, 15), (35, 16, 15), (48, 24, 13), (17, 36, 14), (47, 39, 14), (32, 30, 19)]:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(201, 169, 245), outline=ol, width=w)
    d.ellipse((25, 31, 41, 42), fill=(231, 212, 255))
    d.arc((6, 3, 24, 21), 190, 320, fill=s["flower"], width=5)
    d.arc((40, 3, 58, 21), 220, 350, fill=s["flower"], width=5)
    d.rectangle((20, 44, 44, 60), fill=(78, 149, 125), outline=ol, width=w)
    d.line((25, 44, 25, 59), fill=(151, 214, 162), width=2)
    d.line((39, 44, 39, 59), fill=(151, 214, 162), width=2)
    d.ellipse((21, 25, 27, 32), fill=ol)
    d.ellipse((37, 25, 43, 32), fill=ol)
    d.ellipse((23, 26, 25, 28), fill=(255, 255, 255))
    d.ellipse((39, 26, 41, 28), fill=(255, 255, 255))
    d.arc((25, 33, 39, 41), 20, 160, fill=ol, width=2)
    if style_key == "C":
        d.arc((14, 9, 55, 51), 195, 285, fill=s["rim"], width=2)
    return img


def make_tangtang(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (64, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol, w = s["outline"], s["outline_w"]
    d.rounded_rectangle((20, 56, 29, 69), 4, fill=(92, 66, 52), outline=ol, width=w)
    d.rounded_rectangle((35, 56, 44, 69), 4, fill=(92, 66, 52), outline=ol, width=w)
    d.rounded_rectangle((16, 38, 48, 60), 7, fill=(255, 206, 91), outline=ol, width=w)
    d.rectangle((16, 52, 48, 60), fill=(208, 150, 52))
    d.line((32, 38, 32, 55), fill=(208, 150, 52), width=2)
    d.line((18, 44, 46, 44), fill=(255, 234, 159), width=1)
    d.rounded_rectangle((4, 41, 20, 53), 6, fill=(255, 206, 91), outline=ol, width=w)
    d.rounded_rectangle((44, 41, 60, 53), 6, fill=(255, 206, 91), outline=ol, width=w)
    d.ellipse((3, 47, 12, 55), fill=(255, 226, 198), outline=ol, width=w)
    d.ellipse((52, 47, 61, 55), fill=(255, 226, 198), outline=ol, width=w)
    # satchel
    d.line((45, 42, 52, 53), fill=(206, 144, 78), width=2)
    d.rounded_rectangle((47, 51, 60, 65), 3, fill=(156, 96, 54), outline=ol, width=w)
    d.rectangle((50, 54, 57, 57), fill=(206, 144, 78))
    # hair + face
    d.ellipse((8, 10, 56, 40), fill=(112, 74, 48), outline=ol, width=w)
    d.ellipse((15, 20, 49, 47), fill=(255, 226, 198), outline=ol, width=w)
    d.ellipse((18, 11, 35, 25), fill=(158, 108, 68))
    d.ellipse((30, 9, 48, 23), fill=(112, 74, 48))
    d.ellipse((43, 16, 56, 30), fill=(74, 46, 34))
    d.ellipse((19, 26, 25, 32), fill=ol)
    d.ellipse((39, 26, 45, 32), fill=ol)
    d.ellipse((21, 27, 23, 29), fill=(255, 255, 255))
    d.ellipse((41, 27, 43, 29), fill=(255, 255, 255))
    d.arc((26, 34, 38, 42), 20, 160, fill=(160, 100, 80), width=2)
    if style_key == "C":
        d.arc((8, 10, 56, 40), 195, 285, fill=s["rim"], width=2)
    return img


def make_piglet(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol, w = s["outline"], 2
    d.ellipse((5, 9, 43, 44), fill=s["enemy"], outline=ol, width=w)
    d.ellipse((12, 20, 28, 30), fill=s["enemy_hi"], outline=ol, width=2)
    d.ellipse((28, 20, 44, 30), fill=s["enemy_hi"], outline=ol, width=2)
    d.ellipse((15, 23, 18, 27), fill=ol)
    d.ellipse((34, 23, 37, 27), fill=ol)
    d.ellipse((22, 30, 34, 39), fill=s["hero_pink_hi"], outline=ol, width=2)
    d.ellipse((25, 33, 27, 35), fill=s["hero_pink_dk"])
    d.ellipse((29, 33, 31, 35), fill=s["hero_pink_dk"])
    return img


def make_ducky(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ol = s["outline"]
    d.ellipse((5, 13, 43, 43), fill=s["enemy_hi"], outline=ol, width=2)
    d.ellipse((13, 8, 32, 28), fill=s["enemy_hi"], outline=ol, width=2)
    d.ellipse((17, 15, 21, 20), fill=ol)
    d.ellipse((19, 17, 20, 18), fill=(255, 255, 255))
    d.polygon([(20, 22), (36, 25), (20, 29)], fill=(255, 148, 65), outline=ol)
    d.arc((10, 28, 35, 42), 20, 150, fill=ol, width=2)
    return img


def draw_chest(style_key, draw, x, y):
    s = STYLES[style_key]
    ol = s["outline"]
    draw.rounded_rectangle((x, y + 14, x + 60, y + 44), 5, fill=(131, 76, 48), outline=ol, width=3)
    draw.rounded_rectangle((x + 4, y + 5, x + 56, y + 24), 7, fill=(174, 111, 66), outline=ol, width=3)
    draw.rectangle((x + 27, y + 22, x + 33, y + 34), fill=s["gold"], outline=ol, width=2)
    draw.line((x + 2, y + 24, x + 58, y + 24), fill=s["torch_hi"], width=2)
    draw.ellipse((x + 29, y + 27, x + 31, y + 31), fill=ol)


def draw_hud(style_key, img):
    s = STYLES[style_key]
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 960, 64), fill=s["ui_fill"])
    d.line((0, 63, 960, 63), fill=s["ui_line"], width=2)
    # hearts
    for i in range(4):
        draw_heart(d, 24 + i * 28, 25, 13, s["heart"], s["outline"], 2)
    # resources
    draw_coin(d, 170, 24, 10, s)
    text(d, (187, 14), "08", 16, s["text"])
    draw_bomb(d, 232, 25, 9, s)
    text(d, (248, 14), "01", 16, s["text"])
    draw_key(d, 296, 24, 7, s)
    text(d, (312, 14), "01", 16, s["text"])
    # center stats
    text(d, (382, 11), "1-1  泥沼地窖", 16, s["text"])
    text(d, (382, 33), "种子 DD-7K3M-9Q2X", 13, s["muted"])
    text(d, (610, 11), "时间 03:52", 16, s["text"])
    text(d, (610, 33), "连击 12 · 协同 3 · 套装 1/4", 13, s["muted"])
    # mini map
    mx, my = 850, 10
    for r in range(3):
        for c in range(3):
            col = s["floor_hi"] if (r, c) != (1, 1) else s["ui_sel"]
            d.rectangle((mx + c * 18, my + r * 14, mx + c * 18 + 12, my + r * 14 + 9), fill=col, outline=s["outline"])
    d.rectangle((mx + 20, my + 16, mx + 30, my + 23), outline=s["ui_sel"], width=2)
    return img


def draw_room_background(style_key, img, x0, y0, cols=17, rows=9, tile=48, doors=True, darken=0.0):
    s = STYLES[style_key]
    for r in range(rows):
        for c in range(cols):
            x, y = x0 + c * tile, y0 + r * tile
            if r in (0, rows - 1) or c in (0, cols - 1):
                im = wall_tile(style_key, (c + r * 3) % 4)
            else:
                im = floor_tile(style_key, (c * 7 + r * 13) % 4)
            img.paste(im, (x, y), im)
    if darken > 0:
        overlay = Image.new("RGBA", img.size, (0, 0, 0, int(255 * darken)))
        img.alpha_composite(overlay)
    if doors:
        # top/bottom door recesses
        for yy in (y0, y0 + (rows - 1) * tile):
            x = x0 + (cols // 2) * tile - tile
            d = ImageDraw.Draw(img)
            d.rectangle((x + 6, yy + 4, x + tile * 2 - 6, yy + tile), fill=(20, 16, 23), outline=s["outline"], width=4)
            d.rectangle((x + 18, yy + 16, x + tile * 2 - 18, yy + tile), fill=(55, 38, 38))
            d.rectangle((x + 26, yy + 20, x + tile * 2 - 26, yy + tile), fill=(86, 55, 46))
        # left/right door recesses
        for xx in (x0, x0 + (cols - 1) * tile):
            y = y0 + (rows // 2) * tile
            d = ImageDraw.Draw(img)
            d.rectangle((xx + 4, y - tile // 2 + 6, xx + tile, y + tile // 2 - 6), fill=(20, 16, 23), outline=s["outline"], width=4)
            d.rectangle((xx + 16, y - tile // 2 + 18, xx + tile, y + tile // 2 - 18), fill=(60, 42, 40))
    return img


def draw_title_panel(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (960, 540), s["bg"] + (255,))
    # dungeon backdrop
    draw_room_background(style_key, img, 0, 0, 20, 12, 48, doors=False, darken=0.0)
    # dark veil
    veil_alpha = 88 if style_key == "B" else 170
    veil = Image.new("RGBA", img.size, (0, 0, 0, veil_alpha))
    img.alpha_composite(veil)
    # torches
    for tx in (130, 830):
        d = ImageDraw.Draw(img)
        d.rectangle((tx - 5, 120, tx + 5, 180), fill=s["wall_dk"], outline=s["outline"], width=2)
        d.ellipse((tx - 12, 94, tx + 12, 132), fill=s["torch"], outline=s["outline"], width=2)
        d.ellipse((tx - 5, 103, tx + 5, 122), fill=s["torch_hi"])
        img = add_glow(img, tx, 110, 120, 100, s["torch"], 0.7, 42)
    # logo
    d = ImageDraw.Draw(img)
    text(d, (480, 70), "朵朵的结合", 68, s["text"], "mm", 5, s["outline"], (8, 6, 10, 180))
    text(d, (480, 122), "BINDING  OF  DUODUO", 17, s["gold"], "mm")
    d.line((300, 142, 660, 142), fill=s["gold"], width=2)
    text(d, (480, 160), "选择你的角色", 22, s["text"], "mm", 1, s["outline"])
    # character cards
    chars = [
        ("朵朵", "均衡 · 泥团震击", make_duoduo(style_key), True),
        ("蓝豆", "重击 · 蛮牛冲撞", make_landou(style_key), False),
        ("卷卷", "射速 · 云绒屏障", make_juanjuan(style_key), False),
        ("糖糖", "隐藏 · 糖潮回响", make_tangtang(style_key), False),
    ]
    x0, card_w, gap = 60, 196, 16
    for i, (name, role, sprite, selected) in enumerate(chars):
        x = x0 + i * (card_w + gap)
        y = 190
        fill = s["card_fill"]
        outline = s["ui_sel"] if selected else s["ui_line"]
        rounded(d, (x, y, x + card_w, y + 186), 16, fill, outline, 4 if selected else 2)
        if selected:
            rounded(d, (x + 4, y + 4, x + card_w - 4, y + 182), 12, None, s["ui_sel"], 1)
        sx = x + card_w // 2 - 32
        sy = y + 14
        shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(shadow)
        sd.ellipse((sx + 8, sy + 68, sx + 56, sy + 82), fill=(0, 0, 0, 120))
        img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(5)))
        img.paste(sprite, (sx, sy), sprite)
        d = ImageDraw.Draw(img)
        text(d, (x + card_w // 2, y + 110), name, 24, s["ui_sel"] if selected else s["text"], "mm", 1, s["outline"])
        text(d, (x + card_w // 2, y + 140), role, 13, s["muted"], "mm")
        if name == "糖糖":
            text(d, (x + card_w // 2, y + 162), "隐藏", 13, s["gold"], "mm")
    # menu
    d = ImageDraw.Draw(img)
    rounded(d, (330, 396, 630, 448), 20, s["ui_sel"], s["outline"], 3)
    text(d, (480, 422), "开 始 游 戏", 25, s["outline"], "mm")
    chips = ["1 契约", "2 挑战", "3 每日", "4 档案", "5 种子码"]
    chip_w, chip_gap = 150, 14
    start_x = (960 - (chip_w * 5 + chip_gap * 4)) // 2
    for i, chip in enumerate(chips):
        x = start_x + i * (chip_w + chip_gap)
        rounded(d, (x, 464, x + chip_w, 500), 12, s["ui_fill"], s["ui_line"], 2)
        text(d, (x + chip_w // 2, 482), chip, 15, s["text"], "mm")
    img = add_glow(img, 480, 70, 250, 100, s["torch"], 0.35, 50)
    img = add_vignette(img, 0.30 if style_key == "B" else 0.55)
    return img.convert("RGB")


def draw_game_panel(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (960, 540), s["bg"] + (255,))
    draw_room_background(style_key, img, 72, 64, 17, 9, 48, doors=True)
    # floor decoration: a few inked cracks / puddles / moss
    d = ImageDraw.Draw(img)
    d.line((250, 400, 290, 380, 320, 392), fill=s["floor_dk"], width=3)
    d.line((620, 380, 680, 396, 710, 386), fill=s["floor_dk"], width=3)
    d.ellipse((180, 250, 240, 274), fill=s["floor_dk"])
    d.ellipse((190, 254, 226, 266), fill=s["floor_hi"])
    d.ellipse((580, 440, 650, 462), fill=s["floor_accent"])
    # torches
    for tx in (224, 736):
        d.rectangle((tx - 4, 72, tx + 4, 102), fill=s["wall_dk"], outline=s["outline"], width=2)
        d.ellipse((tx - 9, 58, tx + 9, 82), fill=s["torch"], outline=s["outline"], width=2)
        d.ellipse((tx - 4, 64, tx + 4, 76), fill=s["torch_hi"])
    # pedestal + chest
    draw_chest(style_key, d, 770, 372)
    # shadows and sprites
    for cx, cy, rx, ry in [(300, 322, 34, 10), (660, 334, 30, 9), (480, 324, 34, 11)]:
        shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(shadow)
        sd.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(0, 0, 0, 130))
        img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(5)))
    pig = make_piglet(style_key)
    duck = make_ducky(style_key)
    img.paste(pig, (276, 282), pig)
    img.paste(duck, (636, 294), duck)
    hero = make_duoduo(style_key)
    img.paste(hero, (448, 252), hero)
    # projectiles with trails
    d = ImageDraw.Draw(img)
    for (x, y, r, c) in [(560, 228, 8, s["tear"]), (604, 254, 7, s["tear"]), (398, 250, 8, s["tear"]),
                         (430, 290, 6, s["tear"]), (700, 248, 6, s["tear"])]:
        d.line((x - 24, y - 14, x - 4, y - 3), fill=(c[0], c[1], c[2], 120), width=3)
        d.ellipse((x - r, y - r, x + r, y + r), fill=c, outline=s["outline"], width=2)
        d.ellipse((x - r * 0.5, y - r * 0.5, x - r * 0.1, y - r * 0.1), fill=s["tear_hi"])
    # HUD last
    img = draw_hud(style_key, img)
    # bottom caption
    d = ImageDraw.Draw(img)
    text(d, (16, 516), "1-1 · 泥沼地窖", 15, s["muted"])
    img = add_glow(img, 224, 74, 150, 110, s["torch"], 0.55, 40)
    img = add_glow(img, 736, 74, 150, 110, s["torch"], 0.55, 40)
    img = add_vignette(img, 0.30 if style_key == "B" else 0.55)
    img = add_grain(img, 13 + (0 if style_key == "A" else 5))
    return img.convert("RGB")


def draw_style_sheet(style_key):
    s = STYLES[style_key]
    img = Image.new("RGBA", (1920, 484), s["sheet_bg"] + (255,))
    d = ImageDraw.Draw(img)
    # top rule
    d.line((40, 24, 1880, 24), fill=s["ui_line"], width=2)
    text(d, (40, 36), s["title"], 42, s["text"], "la", 2, s["outline"])
    text(d, (40, 92), s["subtitle"], 19, s["muted"])
    if style_key == "C":
        rounded(d, (1630, 42, 1770, 86), 22, s["ui_sel"], s["outline"], 2)
        text(d, (1700, 64), "推 荐", 24, s["outline"], "mm")
    # palette
    text(d, (40, 138), "色板", 20, s["gold"])
    sw = s["swatches"]
    for i, hx in enumerate(sw):
        x = 40 + i * 82
        c = tuple(int(hx[j:j + 2], 16) for j in (1, 3, 5))
        rounded(d, (x, 170, x + 70, 232), 8, c, s["outline"], 2)
        text(d, (x + 35, 244), hx, 11, s["muted"], "mm")
    # character zoom + tile swatch
    text(d, (40, 272), "角色 / 地砖放大", 20, s["gold"])
    hero = make_duoduo(style_key).resize((128, 144), Image.Resampling.NEAREST)
    img.alpha_composite(hero, (40, 300))
    pig = make_piglet(style_key).resize((96, 96), Image.Resampling.NEAREST)
    img.alpha_composite(pig, (185, 342))
    for i in range(2):
        t = floor_tile(style_key, i).resize((80, 80), Image.Resampling.NEAREST)
        img.alpha_composite(t, (305 + i * 88, 310))
        w = wall_tile(style_key, i).resize((80, 80), Image.Resampling.NEAREST)
        img.alpha_composite(w, (305 + i * 88, 394))
    # UI sample
    text(d, (560, 300), "UI", 20, s["gold"])
    rounded(d, (560, 332, 750, 380), 18, s["ui_fill"], s["ui_line"], 3)
    text(d, (655, 356), "开始游戏", 20, s["ui_sel"], "mm")
    draw_heart(d, 592, 420, 18, s["heart"], s["outline"], 2)
    text(d, (622, 410), "红心", 15, s["text"])
    draw_coin(d, 720, 420, 14, s)
    text(d, (742, 410), "金币", 15, s["text"])
    # notes
    nx = 800
    text(d, (nx, 138), "方向说明", 20, s["gold"])
    y = 178
    for line in s["notes"]:
        text(d, (nx, y), "· " + line, 18, s["text"])
        y += 36
    text(d, (nx, 380), "参考原则：不复制原版角色/纹样/UI；只借鉴层次、剪影、明暗与可读性。", 15, s["muted"])
    img = add_vignette(img, 0.25)
    return img.convert("RGB")


def compose_board(style_key):
    s = STYLES[style_key]
    board = Image.new("RGB", (1920, 1080), s["bg"])
    d = ImageDraw.Draw(board)
    d.rectangle((0, 0, 1920, 56), fill=s["panel"])
    text(d, (28, 10), s["title"], 30, s["text"], "la", 2, s["outline"])
    text(d, (930, 16), "标题页", 18, s["muted"])
    text(d, (1890, 16), "1-1 实机", 18, s["muted"], "ra")
    board.paste(draw_title_panel(style_key), (0, 56))
    board.paste(draw_game_panel(style_key), (960, 56))
    board.paste(draw_style_sheet(style_key), (0, 596))
    d = ImageDraw.Draw(board)
    d.line((0, 596, 1920, 596), fill=s["ui_line"], width=2)
    return board


def compose_baseline():
    board = Image.new("RGB", (1920, 1080), (16, 16, 24))
    d = ImageDraw.Draw(board)
    d.rectangle((0, 0, 1920, 56), fill=(27, 27, 37))
    text(d, (28, 10), "当前基线 · v0.6.0", 30, (245, 234, 212), "la", 2, (8, 6, 10))
    text(d, (1890, 16), "标题页 / 1-1 实机", 18, (178, 164, 149), "ra")
    if BASELINE_TITLE.exists():
        board.paste(Image.open(BASELINE_TITLE).convert("RGB"), (0, 56))
    if BASELINE_ACTION.exists():
        board.paste(Image.open(BASELINE_ACTION).convert("RGB"), (960, 56))
    text(d, (40, 640), "当前基线", 42, (245, 234, 212), "la", 2, (8, 6, 10))
    text(d, (40, 700), "当前画面的主要问题：平铺色块、角色/地砖细节少、明暗层次弱、UI 信息直接叠在背景上。", 22, (178, 164, 149))
    text(d, (40, 748), "下一步：对比 A / B / C 三个方向，选定后再进行完整画面大改。", 22, (178, 164, 149))
    return board


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for key, style in STYLES.items():
        img = compose_board(key)
        img.save(OUT / f"{style['key']}.png", optimize=True)
        print(f"wrote {style['key']}.png")
    if BASELINE_TITLE.exists() and BASELINE_ACTION.exists():
        compose_baseline().save(OUT / "current_baseline.png", optimize=True)
        print("wrote current_baseline.png")
    else:
        print("baseline screenshots not found; skipped current_baseline.png")


if __name__ == "__main__":
    main()
