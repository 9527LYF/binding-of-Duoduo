#!/usr/bin/env python3
"""Cover and menu designs in the game's original pixel-art style.

Uses the actual HD sprites and tile textures from game/assets/sprites_hd.
The menu is intentionally separate from the character-select screen.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance

sys.path.insert(0, str(Path(__file__).resolve().parent))
import style_lab as sl  # noqa: E402


ROOT = Path(__file__).resolve().parents[2]
SPR = ROOT / "game" / "assets" / "sprites_hd"
OUT = ROOT / "docs" / "art" / "presentation" / "original"

INK = (20, 12, 18)
TEXT = (245, 234, 214)
MUTED = (178, 160, 138)
GOLD = (225, 170, 96)
PINK = (255, 154, 179)


def spr(name: str, scale: int) -> Image.Image:
    im = Image.open(SPR / name).convert("RGBA")
    return im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)


def make_room_bg(w: int, h: int, tile: int) -> Image.Image:
    floors = [spr(f"floorVars_{i}.png", tile // 16) for i in range(4)]
    wall = spr("wall.png", tile // 16)
    img = Image.new("RGBA", (w, h), (17, 13, 18, 255))
    cols = math.ceil(w / tile)
    rows = math.ceil(h / tile)
    for r in range(rows):
        for c in range(cols):
            if r == 0 or c == 0 or c == cols - 1 or r == rows - 1:
                t = wall
            else:
                t = floors[(c * 7 + r * 13) % 4]
            img.paste(t, (c * tile, r * tile), t)
    return img


def darken(img: Image.Image, factor: float) -> Image.Image:
    return ImageEnhance.Brightness(img).enhance(factor)


def add_dark_veil(img: Image.Image, alpha: int) -> Image.Image:
    layer = Image.new("RGBA", img.size, (0, 0, 0, alpha))
    img.alpha_composite(layer)
    return img


def draw_torch(d: ImageDraw.ImageDraw, cx: int, cy: int, s: int):
    d.rectangle((cx - 5 * s, cy + 4 * s, cx + 5 * s, cy + 13 * s), fill=(74, 56, 52), outline=INK, width=max(2, s))
    d.rectangle((cx - 2 * s, cy + 13 * s, cx + 2 * s, cy + 27 * s), fill=(51, 38, 38), outline=INK, width=max(2, s // 2))
    d.polygon([(cx - 7 * s, cy + 5 * s), (cx + 7 * s, cy + 5 * s), (cx + 4 * s, cy - 7 * s),
               (cx, cy - 16 * s), (cx - 4 * s, cy - 7 * s)], fill=(255, 151, 71), outline=INK)
    d.polygon([(cx - 3 * s, cy + 4 * s), (cx + 3 * s, cy + 4 * s), (cx, cy - 7 * s)],
              fill=(255, 226, 144))
    d.rectangle((cx - 8 * s, cy + 5 * s, cx + 8 * s, cy + 8 * s), fill=(124, 93, 63))


def text(d: ImageDraw.ImageDraw, xy, s, size, fill, anchor="mm", stroke=0, stroke_fill=None):
    d.text(xy, s, font=sl.font(size), fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=stroke_fill)


def draw_cover() -> Image.Image:
    img = make_room_bg(1920, 1080, 96)
    img = darken(img, 0.62)
    # big boss behind the party
    boss = spr("boss6_0.png", 10)       # 320x320
    boss2 = spr("boss4_0.png", 6)       # 192x192
    boss3 = spr("boss5_0.png", 6)
    img.alpha_composite(boss2, (590, 420))
    img.alpha_composite(boss3, (1140, 420))
    img.alpha_composite(boss, (800, 330))
    # torches and title
    d = ImageDraw.Draw(img)
    draw_torch(d, 258, 300, 5)
    draw_torch(d, 1662, 300, 5)
    d.text((960, 108), "朵朵的结合", font=sl.font(178), fill=PINK, anchor="mm",
           stroke_width=10, stroke_fill=(30, 15, 24))
    d.text((960, 232), "BINDING  OF  DUODUO", font=sl.font(34), fill=(255, 218, 140), anchor="mm",
           stroke_width=4, stroke_fill=INK)
    d.line((630, 268, 1290, 268), fill=GOLD, width=4)
    d.text((960, 306), "四个小伙伴，一间会吃人的地牢。", font=sl.font(30), fill=TEXT, anchor="mm",
           stroke_width=3, stroke_fill=INK)
    # actual current hero sprites, upscaled
    placements = [
        ("heroLandou_0.png", 8, 380, 778),
        ("heroDuoduo_0.png", 10, 790, 735),
        ("heroTangtang_0.png", 8, 1250, 790),
        ("heroJuanjuan_0.png", 8, 1640, 778),
    ]
    for name, scale, cx, top in placements:
        im = spr(name, scale)
        # contact shadow
        shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
        sd = ImageDraw.Draw(shadow)
        sd.ellipse((cx - im.width * 0.32, top + im.height - 22, cx + im.width * 0.32, top + im.height + 10),
                   fill=(0, 0, 0, 150))
        img.alpha_composite(shadow)
        img.alpha_composite(im, (cx - im.width // 2, top))
    # small enemies
    for name, scale, x, y in [("piglet_0.png", 4, 220, 560), ("ducky_0.png", 4, 1500, 620),
                               ("bat_0.png", 4, 1280, 540), ("imp_0.png", 4, 520, 580)]:
        im = spr(name, scale)
        img.alpha_composite(im, (x, y))
    # tears / bullets
    for name, scale, x, y in [("tear.png", 5, 1060, 520), ("tear.png", 4, 690, 500),
                               ("tear.png", 4, 1320, 450), ("tear.png", 3, 470, 490)]:
        img.alpha_composite(spr(name, scale), (x, y))
    img = sl.add_glow(img, 258, 300, 220, 190, (255, 160, 82), 0.42, 76)
    img = sl.add_glow(img, 1662, 300, 220, 190, (255, 160, 82), 0.42, 76)
    img = sl.add_glow(img, 960, 500, 300, 260, (255, 160, 82), 0.18, 120)
    img = sl.add_vignette(img, 0.52)
    return img.convert("RGB")


def draw_main_menu() -> Image.Image:
    img = make_room_bg(960, 540, 48)
    img = darken(img, 0.62)
    # door and torches: atmospheric, no character selection here
    door = spr("doorOpen.png", 3)
    img.alpha_composite(door, (438, 120))
    d = ImageDraw.Draw(img)
    draw_torch(d, 150, 180, 3)
    draw_torch(d, 810, 180, 3)
    text(d, (480, 58), "朵朵的结合", 84, PINK, "mm", 6, (30, 15, 24))
    text(d, (480, 130), "BINDING  OF  DUODUO", 18, (255, 218, 140), "mm", 2, INK)
    d.line((320, 154, 640, 154), fill=GOLD, width=2)
    # menu panel
    d.rectangle((300, 240, 660, 506), fill=(21, 15, 25), outline=(176, 132, 80), width=2)
    d.rectangle((306, 246, 654, 500), outline=(176, 132, 80), width=1)
    d.rectangle((300, 240, 660, 242), fill=(255, 196, 118))
    text(d, (480, 270), "主 菜 单", 24, (255, 210, 132), "mm", 1, INK)
    d.rectangle((342, 298, 618, 352), fill=(122, 46, 62), outline=(255, 190, 112), width=2)
    text(d, (480, 325), "开 始 游 戏", 27, (255, 238, 198), "mm", 1, INK)
    items = ["1  契约", "2  挑战", "3  每日", "4  档案", "5  种子码"]
    for i, label in enumerate(items):
        y = 376 + i * 23
        text(d, (480, y), label, 17, TEXT, "mm", 1, INK)
    text(d, (480, 482), "开始游戏后选择角色", 14, MUTED, "mm")
    text(d, (480, 526), "回车/空格 开始 · 1–5 菜单", 14, MUTED, "mm")
    img = sl.add_glow(img, 150, 180, 140, 120, (255, 160, 82), 0.40, 48)
    img = sl.add_glow(img, 810, 180, 140, 120, (255, 160, 82), 0.40, 48)
    img = sl.add_vignette(img, 0.55)
    return img.convert("RGB")


def draw_character_select() -> Image.Image:
    img = make_room_bg(960, 540, 48)
    img = darken(img, 0.68)
    door = spr("doorOpen.png", 3)
    img.alpha_composite(door, (438, 66))
    d = ImageDraw.Draw(img)
    draw_torch(d, 150, 122, 3)
    draw_torch(d, 810, 122, 3)
    text(d, (480, 38), "选择你的角色", 60, PINK, "mm", 5, (30, 15, 24))
    text(d, (480, 96), "选择后按回车开始冒险", 18, TEXT, "mm", 2, INK)
    d.line((320, 122, 640, 122), fill=GOLD, width=2)
    kinds = [
        ("heroLandou_0.png", "蓝豆", "重击 · 蛮牛冲撞", 150, 4, False),
        ("heroDuoduo_0.png", "朵朵", "均衡 · 泥团震击", 370, 5, True),
        ("heroJuanjuan_0.png", "卷卷", "射速 · 云绒屏障", 590, 4, False),
        ("heroTangtang_0.png", "糖糖", "隐藏 · 糖潮回响", 810, 4, False),
    ]
    for name, cname, role, cx, scale, selected in kinds:
        im = spr(name, scale)
        top = 185
        if selected:
            d.ellipse((cx - 62, 248, cx + 62, 384), outline=(255, 200, 120), width=2)
        d.ellipse((cx - 34, top + im.height - 14, cx + 34, top + im.height + 2), fill=(0, 0, 0, 130))
        img.alpha_composite(im, (cx - im.width // 2, top))
        text(d, (cx, 358), cname, 24, (255, 215, 140) if selected else TEXT, "mm", 1, INK)
        text(d, (cx, 384), role, 13, MUTED, "mm")
    # detail panel
    d.rectangle((120, 406, 840, 494), fill=(21, 15, 25), outline=(176, 132, 80), width=2)
    text(d, (480, 428), "朵朵 · 均衡型", 25, (255, 210, 132), "mm", 1, INK)
    text(d, (480, 460), "怒气：泥团震击  ·  生命 3  伤害 1.5  射速 0.42  移速 150", 16, TEXT, "mm")
    text(d, (480, 480), "怒气：震落全场敌人并清空敌弹", 14, MUTED, "mm")
    text(d, (480, 520), "A/D 换角色 · 回车/空格 开始 · Esc 返回主菜单", 14, MUTED, "mm")
    img = sl.add_glow(img, 150, 122, 140, 110, (255, 160, 82), 0.38, 48)
    img = sl.add_glow(img, 810, 122, 140, 110, (255, 160, 82), 0.38, 48)
    img = sl.add_vignette(img, 0.55)
    return img.convert("RGB")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_cover().save(OUT / "cover_original_1920x1080.png", optimize=True)
    draw_main_menu().save(OUT / "main_menu_original_960x540.png", optimize=True)
    draw_character_select().save(OUT / "character_select_original_960x540.png", optimize=True)
    print("wrote original-style cover, main menu and character select")


if __name__ == "__main__":
    main()
