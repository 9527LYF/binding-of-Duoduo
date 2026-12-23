#!/usr/bin/env python3
"""Cover art and main-menu concept for 朵朵的结合.

Uses the high-resolution hand-drawn character/environment language from
handdrawn_lab; writes concept images under docs/art/presentation.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import handdrawn_lab as hl  # noqa: E402
import style_lab as sl  # noqa: E402


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "art" / "presentation"


def soft_shadow(img: Image.Image, cx: int, cy: int, rx: int, ry: int, alpha=130, blur=18):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(0, 0, 0, alpha))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def draw_cover_floor(p: hl.Painter, x0, y0, x1, y1):
    rng = random.Random(303)
    p.rect((x0, y0, x1, y1), fill=hl.darken(hl.FLOOR, 0.38))
    cols, rows = 10, 4
    cw = (x1 - x0) / cols
    ch = (y1 - y0) / rows
    for r in range(rows):
        for c in range(cols):
            xa, xb = x0 + c * cw, x0 + (c + 1) * cw
            ya, yb = y0 + r * ch, y0 + (r + 1) * ch
            pts = [(xa + rng.uniform(6, 22), ya + rng.uniform(4, 16)),
                   (xb - rng.uniform(5, 24), ya + rng.uniform(3, 15)),
                   (xb - rng.uniform(3, 16), yb - rng.uniform(4, 18)),
                   (xa + rng.uniform(5, 25), yb - rng.uniform(4, 16)),
                   (xa + rng.uniform(0, 12), ya + ch * 0.5)]
            fill = hl.mix(hl.FLOOR, hl.FLOOR_HI, rng.uniform(0.0, 0.34))
            p.polygon(pts, fill=fill, outline=hl.INK, width=9)
            p.line([(xa + 32, ya + 26), (xb - 36, ya + 22)], fill=hl.lighten(fill, 0.16), width=5)
            p.line([(xa + 36, yb - 26), (xb - 40, yb - 22)], fill=hl.darken(fill, 0.25), width=5)
            if rng.random() < 0.46:
                cx, cy = xa + rng.uniform(40, cw - 40), ya + rng.uniform(28, ch - 24)
                p.line([(cx - 24, cy), (cx + 12, cy + 18), (cx + 40, cy + 4)], fill=hl.darken(fill, 0.42), width=5)
            if rng.random() < 0.32:
                cx, cy = xa + rng.uniform(34, cw - 34), ya + rng.uniform(28, ch - 24)
                p.ellipse((cx - 28, cy - 12, cx + 30, cy + 14), fill=hl.MOSS)
                p.ellipse((cx - 12, cy - 22, cx + 14, cy + 2), fill=hl.lighten(hl.MOSS, 0.14))
    # puddles, blood, bones
    for cx, cy, rx, ry in ((238, 884, 118, 30), (1540, 918, 104, 26), (1040, 1030, 90, 22)):
        p.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(31, 49, 58))
        p.ellipse((cx - rx + 22, cy - ry + 8, cx + rx - 22, cy + ry - 8), fill=(44, 69, 78))
        p.arc((cx - rx + 18, cy - ry + 8, cx + rx - 18, cy + ry - 6), 200, 320,
              fill=(147, 180, 166), width=5)
    for cx, cy, rx, ry in ((846, 1004, 74, 30), (1320, 1020, 46, 18), (650, 950, 34, 16)):
        p.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=hl.BLOOD)
        p.ellipse((cx - rx * 0.5, cy - ry * 0.6, cx + rx * 0.3, cy + ry * 0.3), fill=hl.darken(hl.BLOOD, 0.55))
        p.ellipse((cx + rx * 0.7, cy - ry * 0.3, cx + rx * 1.5, cy + ry * 0.7), fill=hl.BLOOD)
    for x, y in ((190, 1012), (1360, 982), (1700, 1008), (520, 990)):
        p.line([(x - 34, y - 10), (x + 34, y + 10)], fill=hl.BONE, width=14)
        p.ellipse((x - 52, y - 24, x - 28, y + 2), fill=hl.BONE, outline=hl.INK, width=5)
        p.ellipse((x - 34, y - 4, x - 10, y + 22), fill=hl.BONE, outline=hl.INK, width=5)
        p.ellipse((x + 24, y - 12, x + 48, y + 14), fill=hl.BONE, outline=hl.INK, width=5)
        p.ellipse((x + 40, y + 2, x + 64, y + 28), fill=hl.BONE, outline=hl.INK, width=5)


def draw_cover_torch(p: hl.Painter, cx, cy):
    p.rect((cx - 18, cy + 36, cx + 18, cy + 78), fill=(74, 63, 57), outline=hl.INK, width=10)
    p.rect((cx - 9, cy + 76, cx + 9, cy + 132), fill=(53, 44, 40), outline=hl.INK, width=8)
    p.ellipse((cx - 38, cy - 44, cx + 38, cy + 48), fill=hl.TORCH, outline=hl.INK, width=12)
    p.ellipse((cx - 20, cy - 20, cx + 20, cy + 28), fill=hl.TORCH_HI)
    p.ellipse((cx - 9, cy + 2, cx + 9, cy + 22), fill=(255, 247, 210))
    p.line([(cx - 40, cy + 38), (cx + 40, cy + 38)], fill=hl.INK, width=10)


def draw_cover() -> Image.Image:
    p = hl.Painter(1920, 1080, 2)
    p.rect((0, 0, 1920, 1080), fill=(15, 11, 11))
    hl.draw_stone_wall(p, 0, 0, 1920, 540, 6, fill=(69, 51, 44))
    draw_cover_floor(p, 0, 540, 1920, 1080)
    p.rect((0, 526, 1920, 556), fill=hl.WALL_DK)
    p.line([(0, 530), (1920, 530)], fill=hl.WALL_HI, width=6)
    # huge arch doorway
    p.rounded((720, 170, 1200, 780), 190, fill=hl.WALL_HI, outline=hl.INK, width=26)
    p.rounded((820, 270, 1100, 780), 140, fill=(9, 7, 9), outline=hl.INK, width=22)
    p.arc((820, 270, 1100, 780), 195, 345, fill=hl.GOLD, width=10)
    p.rect((810, 748, 1110, 790), fill=hl.WALL_DK, outline=hl.INK, width=14)
    p.line([(820, 754), (1100, 754)], fill=hl.WALL_HI, width=6)
    # eyes in the dark arch
    p.ellipse((902, 382, 950, 432), fill=(30, 22, 24), outline=hl.INK, width=10)
    p.ellipse((970, 382, 1018, 432), fill=(30, 22, 24), outline=hl.INK, width=10)
    p.ellipse((918, 397, 934, 415), fill=hl.GOLD_HI)
    p.ellipse((986, 397, 1002, 415), fill=hl.GOLD_HI)
    p.ellipse((924, 403, 931, 410), fill=(70, 32, 20))
    p.ellipse((992, 403, 999, 410), fill=(70, 32, 20))
    # torches, banners, chains
    draw_cover_torch(p, 250, 350)
    draw_cover_torch(p, 1670, 350)
    for cx, y0, n in ((562, 60, 12), (1394, 60, 12)):
        for i in range(n):
            yy = y0 + i * 22
            p.ellipse((cx - 13, yy, cx + 13, yy + 26), outline=(80, 69, 63), width=8)
            p.arc((cx - 10, yy + 3, cx + 10, yy + 21), 210, 330, fill=(144, 121, 100), width=3)
    for x in (380, 1500):
        p.polygon([(x, 110), (x + 86, 110), (x + 86, 330), (x + 43, 364), (x, 330)],
                  fill=(105, 34, 42), outline=hl.INK, width=12)
        p.line([(x + 20, 118), (x + 20, 320)], fill=(172, 70, 74), width=6)
        p.line([(x + 66, 118), (x + 66, 320)], fill=(63, 20, 27), width=6)
        p.polygon([(x + 43, 174), (x + 66, 218), (x + 43, 262), (x + 20, 218)],
                  fill=hl.GOLD, outline=hl.INK, width=6)
        p.ellipse((x + 33, 208, x + 53, 228), fill=hl.GOLD_HI)
    # cobweb top-left
    for a in (12, 32, 52, 72, 88):
        ex, ey = int(150 * math.cos(math.radians(a))), int(150 * math.sin(math.radians(a)))
        p.line([(0, 0), (ex, ey)], fill=(170, 158, 137), width=3)
    for rr in (44, 78, 112, 144):
        pts = [(rr * math.cos(math.radians(a)), rr * math.sin(math.radians(a))) for a in range(12, 88, 5)]
        p.line(pts, fill=(170, 158, 137), width=3)
    # roots / vines from the top corners
    for x, pts in ((90, [(90, 0), (104, 160), (78, 300), (100, 430)]),
                   (1830, [(1830, 0), (1814, 180), (1840, 330), (1818, 470)])):
        p.line(pts, fill=(51, 66, 42), width=10)
        p.line([(p[0] + 8, p[1] + 4) for p in pts], fill=(88, 104, 62), width=4)
    bg = p.downsample()
    # lighting under the characters
    bg = sl.add_glow(bg, 250, 360, 260, 220, hl.TORCH, 0.55, 90)
    bg = sl.add_glow(bg, 1670, 360, 260, 220, hl.TORCH, 0.55, 90)
    bg = sl.add_glow(bg, 960, 430, 360, 290, hl.TORCH, 0.25, 120)
    # characters: keep current designs, high-resolution redraws
    placements = [
        ("landou", 350, 600, 400),
        ("duoduo", 790, 405, 560),
        ("tangtang", 1260, 500, 470),
        ("juanjuan", 1650, 590, 400),
    ]
    for kind, cx, top, h in placements:
        soft_shadow(bg, cx, top + h - 26, int(h * 0.30), int(h * 0.075), 145, 20)
        hl.paste_fit(bg, hl.char_by_kind(kind), cx, top, h)
    # a few glowing tears
    d = ImageDraw.Draw(bg)
    for x, y, r in ((1100, 380, 16), (1180, 460, 12), (520, 440, 12), (1470, 390, 13)):
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 190, 216), outline=hl.INK, width=7)
        d.ellipse((x - r * 0.45, y - r * 0.55, x - r * 0.05, y - r * 0.15), fill=(255, 247, 234))
    # title block
    title_font = hl.hand(176)
    sub_font = hl.pixel(34)
    tag_font = hl.body(32)
    d.text((962, 122), "朵朵的结合", font=title_font, fill=(246, 231, 203), anchor="mm",
           stroke_width=14, stroke_fill=(45, 18, 21))
    d.text((960, 236), "BINDING  OF  DUODUO", font=sub_font, fill=hl.GOLD_HI, anchor="mm",
           stroke_width=4, stroke_fill=hl.INK)
    d.line((640, 266, 1280, 266), fill=hl.GOLD, width=5)
    d.text((960, 304), "四个小伙伴，一间会吃人的地牢。", font=tag_font, fill=(231, 211, 179), anchor="mm",
           stroke_width=4, stroke_fill=hl.INK)
    d.text((960, 1042), "暗黑手绘 · 地牢冒险", font=hl.body(27), fill=(190, 163, 128), anchor="mm",
           stroke_width=2, stroke_fill=hl.INK)
    bg = sl.add_vignette(bg, 0.64)
    bg = sl.add_grain(bg, 31, 18)
    return bg.convert("RGB")


def draw_main_menu() -> Image.Image:
    p = hl.Painter(960, 540, 2)
    # stage background
    hl.draw_stone_wall(p, 16, 0, 944, 228, 5, fill=(63, 48, 42))
    hl.draw_hand_floor(p, 80, 228, 880, 540)
    p.rect((16, 218, 944, 236), fill=hl.WALL_DK)
    p.line([(20, 222), (940, 222)], fill=hl.WALL_HI, width=5)
    p.rounded((410, 46, 550, 236), 54, fill=hl.WALL_HI, outline=hl.INK, width=10)
    p.rounded((434, 80, 526, 236), 40, fill=(9, 7, 9), outline=hl.INK, width=9)
    p.arc((434, 80, 526, 236), 195, 345, fill=hl.GOLD, width=5)
    for cx in (152, 808):
        p.rect((cx - 9, 106, cx + 9, 128), fill=(74, 63, 57), outline=hl.INK, width=6)
        p.rect((cx - 5, 124, cx + 5, 160), fill=(53, 44, 40), outline=hl.INK, width=5)
        p.ellipse((cx - 18, 68, cx + 18, 122), fill=hl.TORCH, outline=hl.INK, width=7)
        p.ellipse((cx - 9, 82, cx + 9, 112), fill=hl.TORCH_HI)
    # title
    p.text((480, 64), "朵朵的结合", 80, (242, 226, 197), fnt="hand", anchor="mm", stroke=6, stroke_fill=(47, 18, 21))
    p.text((480, 128), "BINDING  OF  DUODUO", 17, hl.GOLD_HI, fnt="pixel", anchor="mm")
    p.text((480, 154), "选择你的角色", 22, hl.TEXT, fnt="body", anchor="mm", stroke=1, stroke_fill=hl.INK)
    # character row
    chars = [
        ("landou", "蓝豆", "重击 · 蛮牛冲撞"),
        ("duoduo", "朵朵", "均衡 · 泥团震击"),
        ("juanjuan", "卷卷", "射速 · 云绒屏障"),
        ("tangtang", "糖糖", "隐藏 · 糖潮回响"),
    ]
    for i, (kind, name, role) in enumerate(chars):
        cx = 155 + i * 216
        selected = kind == "duoduo"
        if selected:
            p.ellipse((cx - 76, 176, cx + 76, 326), outline=hl.GOLD, width=5)
        hl.paste_fit(p.img, hl.char_by_kind(kind), cx, 182, 142, p.s)
        p.text((cx, 336), name, 26, hl.GOLD_HI if selected else hl.TEXT, fnt="hand", anchor="mm",
               stroke=1, stroke_fill=hl.INK)
        p.text((cx, 362), role, 13, hl.GOLD_HI if selected else hl.MUTED, fnt="body", anchor="mm")
        if kind == "tangtang":
            p.text((cx, 378), "隐藏", 13, hl.GOLD, fnt="body", anchor="mm")
    # selected info panel
    p.rounded((32, 392, 444, 526), 18, fill=(25, 18, 18), outline=hl.GOLD, width=4)
    p.rounded((38, 398, 438, 520), 14, outline=(91, 67, 49), width=2)
    p.text((52, 400), "朵朵", 33, hl.GOLD_HI, fnt="hand", stroke=1, stroke_fill=hl.INK)
    p.text((52, 438), "均衡 · 怒气：泥团震击", 18, hl.TEXT, fnt="body")
    p.text((52, 466), "生命 3   伤害 1.5   射速 0.42   移速 150", 16, hl.TEXT, fnt="body")
    p.text((52, 493), "怒气：震落全场敌人并清空敌弹", 15, hl.MUTED, fnt="body")
    # menu panel
    p.rounded((468, 392, 928, 526), 18, fill=(25, 18, 18), outline=hl.GOLD, width=4)
    p.rounded((474, 398, 922, 520), 14, outline=(91, 67, 49), width=2)
    p.rounded((520, 404, 876, 452), 18, fill=(112, 37, 42), outline=hl.INK, width=7)
    p.rounded((525, 408, 871, 447), 15, outline=hl.GOLD, width=2)
    p.text((698, 426), "开 始 游 戏", 26, hl.GOLD_HI, fnt="hand", anchor="mm", stroke=1, stroke_fill=hl.INK)
    p.text((698, 474), "1 契约   2 挑战   3 每日   4 档案   5 种子码", 16, hl.TEXT, fnt="body", anchor="mm")
    p.text((698, 503), "回车/空格 开始 · A/D 换角色", 15, hl.MUTED, fnt="body", anchor="mm")
    img = p.downsample()
    img = sl.add_glow(img, 152, 104, 140, 110, hl.TORCH, 0.45, 46)
    img = sl.add_glow(img, 808, 104, 140, 110, hl.TORCH, 0.45, 46)
    img = sl.add_vignette(img, 0.58)
    img = sl.add_grain(img, 23, 18)
    return img.convert("RGB")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_cover().save(OUT / "cover_1920x1080.png", optimize=True)
    draw_main_menu().save(OUT / "main_menu_960x540.png", optimize=True)
    print("wrote cover_1920x1080.png, main_menu_960x540.png")


if __name__ == "__main__":
    main()
