#!/usr/bin/env python3
"""High-resolution hand-drawn direction sample.

The direction keeps the existing character designs but redraws them as
anti-aliased, ink-outlined hand-drawn art instead of pixel sprites.
Only writes concept boards under docs/art/handdrawn-lab.
"""

from __future__ import annotations

import math
import random
import sys
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import style_lab as sl  # noqa: E402


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "art" / "handdrawn-lab"
SPR = ROOT / "game" / "assets" / "sprites_hd"
PIXEL_FONT = ROOT / "game" / "assets" / "font" / "fusion-pixel-12px-proportional-zh_hans.ttf"
HAND_FONT = Path("C:/Windows/Fonts/STXINGKA.TTF")
BODY_FONT = Path("C:/Windows/Fonts/simkai.ttf")

INK = (18, 12, 12)
WALL = (74, 56, 47)
WALL_HI = (125, 97, 72)
WALL_DK = (42, 30, 28)
WALL_MORTAR = (23, 16, 16)
FLOOR = (91, 67, 45)
FLOOR_HI = (133, 98, 61)
FLOOR_DK = (56, 40, 30)
MOSS = (75, 95, 50)
BLOOD = (92, 26, 26)
BONE = (207, 186, 148)
GOLD = (213, 161, 76)
GOLD_HI = (252, 217, 137)
TORCH = (255, 152, 70)
TORCH_HI = (255, 228, 154)
TEXT = (238, 222, 193)
MUTED = (163, 141, 116)
TEAL = (45, 126, 116)
TEAL_HI = (82, 168, 151)
TEAL_DK = (24, 72, 73)
PINK = (226, 119, 140)
PINK_HI = (255, 179, 191)
PINK_DK = (166, 73, 100)
BLUE = (87, 144, 190)
BLUE_HI = (145, 198, 224)
BLUE_DK = (48, 90, 133)
PURPLE = (158, 130, 195)
PURPLE_HI = (211, 187, 232)
PURPLE_DK = (99, 72, 137)
ORANGE = (223, 137, 63)
YELLOW = (232, 187, 76)
YELLOW_HI = (255, 229, 142)


@lru_cache(maxsize=None)
def _font(path_str: str, size: int) -> ImageFont.FreeTypeFont:
    p = Path(path_str)
    if not p.exists():
        p = PIXEL_FONT
    return ImageFont.truetype(str(p), size)


def hand(size: int) -> ImageFont.FreeTypeFont:
    return _font(str(HAND_FONT), size)


def body(size: int) -> ImageFont.FreeTypeFont:
    return _font(str(BODY_FONT), size)


def pixel(size: int) -> ImageFont.FreeTypeFont:
    return _font(str(PIXEL_FONT), size)


def darken(c, f):
    return tuple(max(0, int(v * f)) for v in c[:3])


def lighten(c, f):
    return tuple(int(v + (255 - v) * f) for v in c[:3])


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


class Painter:
    """Draw in logical coordinates; supersample by s for anti-aliased ink."""

    def __init__(self, w: int, h: int, s: int = 2, bg=(0, 0, 0, 0)):
        self.w, self.h, self.s = w, h, s
        self.img = Image.new("RGBA", (w * s, h * s), bg)
        self.d = ImageDraw.Draw(self.img)

    def _box(self, box):
        return tuple(int(v * self.s) for v in box)

    def _pts(self, pts):
        return [(int(x * self.s), int(y * self.s)) for x, y in pts]

    def _width(self, w):
        return max(1, int(round(w * self.s))) if w else 0

    def rect(self, box, fill=None, outline=None, width=0):
        self.d.rectangle(self._box(box), fill=fill, outline=outline, width=self._width(width))

    def ellipse(self, box, fill=None, outline=None, width=0):
        self.d.ellipse(self._box(box), fill=fill, outline=outline, width=self._width(width))

    def rounded(self, box, radius, fill=None, outline=None, width=0):
        self.d.rounded_rectangle(self._box(box), radius=int(radius * self.s), fill=fill,
                                 outline=outline, width=self._width(width))

    def polygon(self, pts, fill=None, outline=None, width=0):
        self.d.polygon(self._pts(pts), fill=fill, outline=outline, width=self._width(width))

    def line(self, pts, fill, width=1, joint="curve"):
        self.d.line(self._pts(pts), fill=fill, width=self._width(width), joint=joint)

    def arc(self, box, start, end, fill, width=1):
        self.d.arc(self._box(box), start=start, end=end, fill=fill, width=self._width(width))

    def text(self, xy, s, size, fill, fnt="body", anchor="la", stroke=0, stroke_fill=None):
        if fnt == "hand":
            f = hand(size * self.s)
        elif fnt == "pixel":
            f = pixel(size * self.s)
        else:
            f = body(size * self.s)
        self.d.text((int(xy[0] * self.s), int(xy[1] * self.s)), s, font=f, fill=fill,
                    anchor=anchor, stroke_width=self._width(stroke) if stroke else 0,
                    stroke_fill=stroke_fill)

    def downsample(self) -> Image.Image:
        return self.img.resize((self.w, self.h), Image.Resampling.LANCZOS)


def draw_stone_block(p: Painter, x, y, w, h, fill, rng=None):
    j = 0
    if rng is not None:
        j = rng.randint(-2, 2)
    pts = [(x + 4, y + 3 + j), (x + w - 5, y + 2), (x + w - 1, y + 5),
           (x + w - 3, y + h - 5), (x + w - 8, y + h - 1), (x + 5, y + h - 2),
           (x + 1, y + 5)]
    p.polygon(pts, fill=fill, outline=INK, width=5)
    p.line([(x + 8, y + 8), (x + w - 10, y + 7)], fill=lighten(fill, 0.22), width=3)
    p.line([(x + w - 12, y + h - 8), (x + w - 5, y + h - 8)], fill=darken(fill, 0.28), width=3)


def draw_stone_wall(p: Painter, x0, y0, x1, y1, rows=4, fill=WALL):
    rng = random.Random(61)
    p.rect((x0, y0, x1, y1), fill=WALL_MORTAR)
    rh = (y1 - y0) / rows
    for r in range(rows):
        y = y0 + r * rh
        x = x0
        while x < x1:
            w = rng.choice([62, 78, 92, 108, 126])
            if x + w > x1:
                w = x1 - x
            if w < 32:
                break
            c = mix(fill, WALL_HI, rng.uniform(0.0, 0.28))
            draw_stone_block(p, x, y, w, rh, c, rng)
            x += w
    p.line([(x0 + 6, y0 + 4), (x1 - 8, y0 + 3)], fill=lighten(fill, 0.35), width=4)
    p.line([(x0 + 6, y1 - 4), (x1 - 8, y1 - 4)], fill=INK, width=7)


def draw_hand_floor(p: Painter, x0, y0, x1, y1):
    rng = random.Random(77)
    p.rect((x0, y0, x1, y1), fill=darken(FLOOR, 0.35))
    cols, rows = 8, 5
    cw = (x1 - x0) / cols
    ch = (y1 - y0) / rows
    for r in range(rows):
        for c in range(cols):
            xa, xb = x0 + c * cw, x0 + (c + 1) * cw
            ya, yb = y0 + r * ch, y0 + (r + 1) * ch
            pts = [(xa + rng.uniform(4, 16), ya + rng.uniform(2, 11)),
                   (xb - rng.uniform(4, 17), ya + rng.uniform(2, 10)),
                   (xb - rng.uniform(2, 11), yb - rng.uniform(4, 14)),
                   (xa + rng.uniform(4, 18), yb - rng.uniform(3, 12)),
                   (xa + rng.uniform(0, 9), ya + ch * 0.5)]
            fill = mix(FLOOR, FLOOR_HI, rng.uniform(0.0, 0.36))
            p.polygon(pts, fill=fill, outline=INK, width=6)
            p.line([(xa + 18, ya + 14), (xb - 20, ya + 12)], fill=lighten(fill, 0.18), width=3)
            p.line([(xa + 20, yb - 14), (xb - 22, yb - 12)], fill=darken(fill, 0.24), width=3)
            if rng.random() < 0.38:
                cx, cy = xa + rng.uniform(24, cw - 24), ya + rng.uniform(20, ch - 20)
                p.line([(cx - 14, cy), (cx + 8, cy + 11), (cx + 26, cy + 3)], fill=darken(fill, 0.42), width=4)
                p.line([(cx - 13, cy + 2), (cx + 8, cy + 13), (cx + 25, cy + 5)], fill=lighten(fill, 0.12), width=1)
            if rng.random() < 0.24:
                cx, cy = xa + rng.uniform(20, cw - 20), ya + rng.uniform(20, ch - 18)
                p.ellipse((cx - 16, cy - 7, cx + 18, cy + 8), fill=MOSS)
                p.ellipse((cx - 6, cy - 13, cx + 10, cy + 1), fill=lighten(MOSS, 0.15))
    # puddles with warm reflections
    for cx, cy, rx, ry in ((270, 468, 58, 15), (642, 264, 44, 12), (760, 485, 38, 10)):
        p.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(33, 51, 59))
        p.ellipse((cx - rx + 10, cy - ry + 4, cx + rx - 10, cy + ry - 4), fill=(44, 69, 78))
        p.arc((cx - rx + 9, cy - ry + 4, cx + rx - 9, cy + ry - 3), 200, 320,
              fill=(150, 180, 168), width=3)
    # blood / dirt
    for cx, cy, rx, ry in ((320, 340, 25, 12), (720, 438, 31, 13), (150, 392, 18, 9)):
        p.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=BLOOD)
        p.ellipse((cx - rx * 0.6, cy - ry * 0.6, cx + rx * 0.3, cy + ry * 0.4), fill=darken(BLOOD, 0.6))
        p.ellipse((cx + rx * 0.6, cy + ry * 0.1, cx + rx * 1.4, cy + ry * 0.9), fill=BLOOD)
        p.ellipse((cx - rx * 1.5, cy + ry * 0.3, cx - rx * 0.9, cy + ry * 0.8), fill=BLOOD)
    # scattered bones
    for x, y, a in ((555, 468, 15), (812, 350, -18), (128, 500, 8)):
        p.line([(x - 16, y - 6), (x + 16, y + 6)], fill=BONE, width=8)
        p.ellipse((x - 23, y - 12, x - 12, y - 1), fill=BONE, outline=INK, width=3)
        p.ellipse((x - 16, y - 2, x - 5, y + 9), fill=BONE, outline=INK, width=3)
        p.ellipse((x + 11, y - 4, x + 22, y + 7), fill=BONE, outline=INK, width=3)
        p.ellipse((x + 18, y - 1, x + 29, y + 10), fill=BONE, outline=INK, width=3)


def draw_hand_room(p: Painter):
    p.rect((0, 0, 960, 540), fill=(15, 11, 11))
    # back wall + side walls + floor
    draw_stone_wall(p, 34, 0, 926, 170, 4)
    draw_stone_wall(p, 34, 170, 94, 540, 5)
    draw_stone_wall(p, 866, 170, 926, 540, 5)
    draw_hand_floor(p, 94, 170, 866, 540)
    p.rect((34, 160, 926, 176), fill=darken(WALL_DK, 0.75))
    p.line([(38, 162), (922, 162)], fill=WALL_HI, width=4)
    # doorway, dark arch
    p.rounded((414, 24, 546, 176), 58, fill=WALL_HI, outline=INK, width=10)
    p.rounded((438, 54, 522, 176), 44, fill=(9, 7, 9), outline=INK, width=9)
    p.arc((438, 54, 522, 176), 195, 345, fill=GOLD, width=5)
    p.rect((432, 152, 528, 174), fill=WALL_DK, outline=INK, width=7)
    p.line([(438, 155), (522, 155)], fill=WALL_HI, width=4)
    # torch sconces
    for cx in (230, 732):
        p.rect((cx - 10, 90, cx + 10, 110), fill=(74, 63, 57), outline=INK, width=6)
        p.rect((cx - 5, 108, cx + 5, 142), fill=(53, 44, 40), outline=INK, width=5)
        p.ellipse((cx - 18, 50, cx + 18, 104), fill=TORCH, outline=INK, width=7)
        p.ellipse((cx - 9, 62, cx + 9, 94), fill=TORCH_HI)
        p.ellipse((cx - 4, 76, cx + 4, 90), fill=(255, 247, 208))
    # hanging chains and banner
    for cx, n in ((622, 8), (136, 6)):
        for i in range(n):
            yy = 10 + i * 14
            p.ellipse((cx - 8, yy, cx + 8, yy + 17), outline=(76, 66, 61), width=5)
            p.arc((cx - 6, yy + 2, cx + 6, yy + 13), 210, 330, fill=(137, 116, 96), width=2)
    p.polygon([(300, 8), (352, 8), (352, 128), (326, 148), (300, 128)], fill=(105, 34, 42), outline=INK, width=7)
    p.line([(310, 14), (310, 122)], fill=(168, 66, 71), width=4)
    p.line([(342, 14), (342, 122)], fill=(67, 22, 29), width=4)
    p.polygon([(326, 54), (342, 76), (326, 98), (310, 76)], fill=GOLD, outline=INK, width=4)
    p.ellipse((320, 70, 332, 82), fill=GOLD_HI)
    # childlike chalk drawing pinned on wall
    p.polygon([(666, 30), (752, 24), (758, 112), (670, 118)], fill=(198, 178, 144), outline=INK, width=6)
    p.ellipse((686, 48, 738, 96), outline=(96, 42, 38), width=5)
    p.line([(704, 60), (696, 48)], fill=(96, 42, 38), width=5)
    p.line([(720, 60), (728, 48)], fill=(96, 42, 38), width=5)
    p.ellipse((700, 70, 710, 80), fill=(96, 42, 38))
    p.ellipse((718, 70, 728, 80), fill=(96, 42, 38))
    p.line([(706, 90), (718, 84), (730, 90)], fill=(96, 42, 38), width=4)
    # cobweb in top-left corner
    for a in (10, 28, 48, 68, 86):
        ex = 34 + int(100 * math.cos(math.radians(a)))
        ey = int(100 * math.sin(math.radians(a)))
        p.line([(34, 0), (ex, ey)], fill=(174, 164, 144), width=2)
    for rr in (28, 50, 72, 92):
        pts = [(34 + rr * math.cos(math.radians(a)), rr * math.sin(math.radians(a))) for a in range(12, 88, 5)]
        p.line(pts, fill=(174, 164, 144), width=2)
    # barrel, crate, chest, mushrooms
    draw_barrel(p, 140, 386)
    draw_crate(p, 760, 414)
    draw_chest(p, 680, 388)
    for x, y, r in ((196, 462, 9), (214, 468, 6), (228, 460, 6)):
        p.rect((x + r - 3, y + 4, x + r, y + 22), fill=(170, 152, 126), outline=INK, width=4)
        p.ellipse((x, y - 4, x + r * 2, y + r + 2), fill=TEAL_HI, outline=INK, width=5)
        p.ellipse((x + 4, y - 2, x + r * 2 - 6, y + r - 3), fill=(150, 235, 204))


def draw_barrel(p: Painter, x, y):
    p.ellipse((x - 4, y + 64, x + 72, y + 92), fill=(28, 21, 19))
    p.rounded((x, y, x + 68, y + 80), 18, fill=(106, 70, 44), outline=INK, width=8)
    p.ellipse((x + 3, y - 10, x + 65, y + 18), fill=(158, 111, 65), outline=INK, width=7)
    p.ellipse((x + 11, y - 4, x + 57, y + 12), fill=(63, 42, 30), outline=INK, width=5)
    for xx in (x + 13, x + 34, x + 55):
        p.line([(xx, y + 8), (xx, y + 76)], fill=(64, 41, 29), width=4)
    for yy in (y + 22, y + 60):
        p.rect((x + 2, yy, x + 66, yy + 10), fill=(74, 63, 58), outline=INK, width=4)
        p.line([(x + 6, yy + 3), (x + 60, yy + 3)], fill=(147, 127, 104), width=3)


def draw_crate(p: Painter, x, y):
    p.ellipse((x - 5, y + 56, x + 72, y + 82), fill=(28, 21, 19))
    p.rect((x, y, x + 66, y + 66), fill=(106, 70, 44), outline=INK, width=8)
    p.rect((x + 6, y + 6, x + 60, y + 60), outline=(166, 112, 61), width=4)
    p.line([(x + 9, y + 9), (x + 57, y + 57)], fill=(61, 40, 29), width=4)
    p.line([(x + 57, y + 9), (x + 9, y + 57)], fill=(61, 40, 29), width=4)
    for px, py in ((x + 4, y + 4), (x + 55, y + 4), (x + 4, y + 52), (x + 55, y + 52)):
        p.ellipse((px, py, px + 7, py + 7), fill=(165, 142, 108), outline=INK, width=2)


def draw_chest(p: Painter, x, y):
    p.ellipse((x - 4, y + 48, x + 68, y + 68), fill=(28, 21, 19))
    p.rounded((x, y + 20, x + 66, y + 56), 8, fill=(122, 72, 42), outline=INK, width=8)
    p.rounded((x + 4, y, x + 62, y + 28), 12, fill=(166, 100, 56), outline=INK, width=8)
    p.line([(x + 6, y + 28), (x + 60, y + 28)], fill=GOLD_HI, width=4)
    p.rect((x + 27, y + 24, x + 39, y + 40), fill=GOLD, outline=INK, width=4)
    p.ellipse((x + 31, y + 30, x + 35, y + 34), fill=INK)


def char_duoduo() -> Image.Image:
    p = Painter(256, 288, 2)
    # boots + overalls
    p.rounded((84, 236, 122, 274), 16, fill=TEAL_DK, outline=INK, width=9)
    p.rounded((134, 236, 172, 274), 16, fill=TEAL_DK, outline=INK, width=9)
    p.rounded((60, 168, 196, 262), 34, fill=TEAL, outline=INK, width=11)
    p.rounded((100, 166, 156, 222), 18, fill=TEAL_HI, outline=INK, width=8)
    p.line([(82, 174), (100, 206)], fill=INK, width=9)
    p.line([(174, 174), (156, 206)], fill=INK, width=9)
    p.ellipse((110, 208, 122, 220), fill=GOLD, outline=INK, width=3)
    p.ellipse((134, 208, 146, 220), fill=GOLD, outline=INK, width=3)
    p.rounded((116, 228, 142, 252), 8, fill=TEAL_DK, outline=INK, width=4)
    # arms
    p.ellipse((18, 176, 76, 240), fill=PINK, outline=INK, width=10)
    p.ellipse((180, 176, 238, 240), fill=PINK, outline=INK, width=10)
    p.ellipse((28, 214, 64, 236), fill=PINK_HI)
    p.ellipse((192, 214, 228, 236), fill=PINK_HI)
    # ears + head
    p.ellipse((0, 26, 72, 108), fill=PINK, outline=INK, width=11)
    p.ellipse((184, 26, 256, 108), fill=PINK, outline=INK, width=11)
    p.ellipse((18, 52, 58, 94), fill=PINK_DK)
    p.ellipse((198, 52, 238, 94), fill=PINK_DK)
    p.ellipse((28, 28, 228, 202), fill=PINK, outline=INK, width=13)
    p.ellipse((52, 44, 148, 112), fill=PINK_HI)
    # flower
    for i in range(8):
        a = math.tau * i / 8
        ex, ey = 54 + math.cos(a) * 31, 28 + math.sin(a) * 24
        p.ellipse((ex - 18, ey - 14, ex + 18, ey + 14), fill=YELLOW, outline=INK, width=5)
    p.ellipse((40, 14, 68, 42), fill=YELLOW_HI, outline=INK, width=5)
    p.ellipse((47, 21, 61, 35), fill=(112, 72, 28), outline=INK, width=3)
    # snout + face
    p.ellipse((90, 126, 166, 180), fill=PINK_HI, outline=INK, width=10)
    p.ellipse((112, 146, 124, 160), fill=PINK_DK)
    p.ellipse((134, 146, 146, 160), fill=PINK_DK)
    p.arc((106, 154, 152, 194), 20, 160, fill=INK, width=5)
    p.ellipse((80, 96, 118, 140), fill=INK)
    p.ellipse((138, 96, 176, 140), fill=INK)
    p.ellipse((90, 106, 106, 124), fill=(255, 243, 226))
    p.ellipse((148, 106, 164, 124), fill=(255, 243, 226))
    p.ellipse((107, 126, 114, 134), fill=(255, 243, 226))
    p.ellipse((155, 126, 162, 134), fill=(255, 243, 226))
    p.ellipse((50, 144, 86, 166), fill=PINK_DK)
    p.ellipse((170, 144, 206, 166), fill=PINK_DK)
    # band-aid + hatching
    p.rounded((60, 160, 100, 174), 7, fill=(219, 193, 142), outline=INK, width=5)
    p.line([(74, 163), (74, 171)], fill=(166, 128, 92), width=3)
    for pts in ([(188, 84), (208, 102)], [(188, 104), (214, 126)], [(186, 126), (208, 146)]):
        p.line(pts, fill=PINK_DK, width=4)
    # overall stains
    for cx, cy, r in ((78, 236, 10), (154, 250, 8), (130, 226, 5)):
        p.ellipse((cx - r, cy - r * 0.6, cx + r, cy + r * 0.6), fill=TEAL_DK)
    return p.downsample()


def char_landou() -> Image.Image:
    p = Painter(256, 288, 2)
    # feet + body
    p.rounded((78, 234, 120, 274), 14, fill=BLUE_DK, outline=INK, width=9)
    p.rounded((136, 234, 178, 274), 14, fill=BLUE_DK, outline=INK, width=9)
    p.ellipse((54, 82, 202, 264), fill=BLUE, outline=INK, width=11)
    p.ellipse((76, 100, 142, 180), fill=BLUE_HI)
    # leaf
    p.polygon([(128, 88), (142, 34), (176, 52), (162, 100)], fill=(90, 142, 70), outline=INK, width=8)
    p.line([(134, 82), (158, 48)], fill=(163, 206, 121), width=5)
    # scarf
    p.rounded((70, 172, 186, 208), 18, fill=ORANGE, outline=INK, width=9)
    p.polygon([(160, 192), (208, 206), (196, 242), (168, 226)], fill=ORANGE, outline=INK, width=7)
    p.line([(76, 180), (180, 180)], fill=(255, 196, 104), width=4)
    # arms
    p.ellipse((22, 166, 70, 220), fill=BLUE, outline=INK, width=10)
    p.ellipse((186, 166, 234, 220), fill=BLUE, outline=INK, width=10)
    # eyes / mouth
    p.ellipse((88, 112, 120, 150), fill=INK)
    p.ellipse((138, 112, 170, 150), fill=INK)
    p.ellipse((98, 122, 110, 136), fill=(255, 243, 226))
    p.ellipse((148, 122, 160, 136), fill=(255, 243, 226))
    p.arc((104, 148, 154, 180), 20, 160, fill=INK, width=6)
    p.ellipse((52, 144, 82, 164), fill=BLUE_DK)
    p.ellipse((176, 144, 206, 164), fill=BLUE_DK)
    # tiny sprout
    p.line([(72, 122), (70, 96)], fill=(63, 105, 58), width=5)
    p.ellipse((52, 86, 72, 102), fill=(106, 166, 82), outline=INK, width=4)
    p.ellipse((68, 80, 90, 98), fill=(106, 166, 82), outline=INK, width=4)
    return p.downsample()


def char_juanjuan() -> Image.Image:
    p = Painter(256, 288, 2)
    # cloud head: overlapping puffs
    for box in ((14, 72, 102, 160), (46, 36, 144, 136), (98, 30, 198, 132),
                (152, 58, 242, 154), (60, 96, 170, 186), (126, 90, 220, 184)):
        p.ellipse(box, fill=PURPLE, outline=INK, width=11)
    p.ellipse((76, 86, 160, 154), fill=PURPLE_HI)
    # horns
    p.arc((2, 12, 72, 90), 190, 350, fill=GOLD, width=13)
    p.arc((186, 12, 256, 90), 190, 350, fill=GOLD, width=13)
    p.arc((10, 20, 62, 80), 190, 350, fill=GOLD_HI, width=5)
    p.arc((194, 20, 246, 80), 190, 350, fill=GOLD_HI, width=5)
    # body / overalls
    p.rounded((68, 168, 188, 260), 28, fill=TEAL, outline=INK, width=10)
    p.rounded((98, 168, 158, 214), 16, fill=TEAL_HI, outline=INK, width=7)
    p.line([(86, 176), (102, 206)], fill=INK, width=8)
    p.line([(170, 176), (154, 206)], fill=INK, width=8)
    p.ellipse((108, 208, 120, 220), fill=GOLD, outline=INK, width=3)
    p.ellipse((136, 208, 148, 220), fill=GOLD, outline=INK, width=3)
    # feet
    p.rounded((78, 238, 118, 274), 14, fill=TEAL_DK, outline=INK, width=8)
    p.rounded((138, 238, 178, 274), 14, fill=TEAL_DK, outline=INK, width=8)
    # face
    p.ellipse((86, 116, 120, 154), fill=INK)
    p.ellipse((138, 116, 172, 154), fill=INK)
    p.ellipse((96, 126, 110, 140), fill=(255, 243, 226))
    p.ellipse((148, 126, 162, 140), fill=(255, 243, 226))
    p.arc((104, 154, 154, 182), 20, 160, fill=INK, width=5)
    # wool curls
    for cx, cy in ((48, 102), (78, 60), (128, 42), (186, 76), (216, 118), (70, 144), (190, 150)):
        p.arc((cx - 16, cy - 12, cx + 16, cy + 16), 200, 340, fill=PURPLE_DK, width=4)
    return p.downsample()


def char_tangtang() -> Image.Image:
    p = Painter(256, 288, 2)
    # boots + raincoat
    p.rounded((76, 236, 120, 276), 14, fill=(93, 65, 51), outline=INK, width=9)
    p.rounded((136, 236, 180, 276), 14, fill=(93, 65, 51), outline=INK, width=9)
    p.rounded((58, 164, 198, 264), 34, fill=YELLOW, outline=INK, width=11)
    p.rounded((104, 166, 152, 214), 14, fill=YELLOW_HI, outline=INK, width=7)
    p.line([(128, 164), (128, 250)], fill=(182, 130, 44), width=6)
    p.ellipse((116, 196, 128, 208), fill=GOLD, outline=INK, width=3)
    p.ellipse((130, 196, 142, 208), fill=GOLD, outline=INK, width=3)
    # arms
    p.ellipse((22, 176, 72, 236), fill=YELLOW, outline=INK, width=10)
    p.ellipse((184, 176, 234, 236), fill=YELLOW, outline=INK, width=10)
    p.ellipse((16, 212, 48, 238), fill=(255, 220, 184), outline=INK, width=8)
    p.ellipse((208, 212, 240, 238), fill=(255, 220, 184), outline=INK, width=8)
    # satchel
    p.line([(174, 180), (206, 228)], fill=(120, 78, 45), width=8)
    p.rounded((174, 220, 238, 268), 12, fill=(133, 80, 43), outline=INK, width=9)
    p.rounded((186, 230, 226, 246), 6, fill=(188, 129, 64), outline=INK, width=4)
    # head + hair
    p.ellipse((30, 26, 226, 178), fill=(123, 82, 50), outline=INK, width=12)
    p.ellipse((56, 52, 200, 186), fill=(255, 224, 193), outline=INK, width=10)
    p.ellipse((54, 32, 142, 92), fill=(156, 104, 61))
    p.ellipse((118, 22, 204, 76), fill=(123, 82, 50))
    p.ellipse((168, 48, 222, 112), fill=(92, 56, 37))
    p.ellipse((78, 108, 114, 146), fill=INK)
    p.ellipse((142, 108, 178, 146), fill=INK)
    p.ellipse((88, 118, 102, 132), fill=(255, 243, 226))
    p.ellipse((152, 118, 166, 132), fill=(255, 243, 226))
    p.arc((104, 144, 154, 174), 20, 160, fill=(158, 94, 73), width=5)
    p.ellipse((62, 134, 90, 152), fill=(229, 158, 145))
    p.ellipse((166, 134, 194, 152), fill=(229, 158, 145))
    # a little dirt
    for cx, cy, r in ((76, 242, 8), (150, 250, 7), (118, 224, 4)):
        p.ellipse((cx - r, cy - r * 0.5, cx + r, cy + r * 0.5), fill=(184, 134, 48))
    return p.downsample()


def char_by_kind(kind: str) -> Image.Image:
    if kind == "duoduo":
        return char_duoduo()
    if kind == "landou":
        return char_landou()
    if kind == "juanjuan":
        return char_juanjuan()
    return char_tangtang()


def paste_fit(img: Image.Image, sprite_img: Image.Image, center_x: int, top: int, height: int, scale: int = 1):
    w = int(sprite_img.width * height / sprite_img.height)
    s = sprite_img.resize((w, height), Image.Resampling.LANCZOS)
    img.alpha_composite(s, (int((center_x - w / 2) * scale), int(top * scale)))
    return w


def make_enemy_pig() -> Image.Image:
    p = Painter(160, 160, 2)
    p.ellipse((26, 44, 134, 142), fill=(176, 108, 98), outline=INK, width=9)
    p.ellipse((38, 56, 92, 106), fill=(219, 152, 124))
    p.ellipse((92, 56, 138, 106), fill=(219, 152, 124))
    p.ellipse((56, 74, 74, 96), fill=INK)
    p.ellipse((102, 74, 120, 96), fill=INK)
    p.ellipse((66, 80, 70, 86), fill=(255, 243, 226))
    p.ellipse((112, 80, 116, 86), fill=(255, 243, 226))
    p.ellipse((66, 102, 106, 132), fill=PINK_HI, outline=INK, width=6)
    p.ellipse((78, 114, 86, 122), fill=PINK_DK)
    p.ellipse((92, 114, 100, 122), fill=PINK_DK)
    p.polygon([(26, 52), (32, 22), (62, 44)], fill=(176, 108, 98), outline=INK, width=6)
    p.polygon([(122, 52), (128, 22), (144, 46)], fill=(176, 108, 98), outline=INK, width=6)
    return p.downsample()


def make_enemy_duck() -> Image.Image:
    p = Painter(160, 160, 2)
    p.ellipse((24, 50, 134, 140), fill=YELLOW, outline=INK, width=9)
    p.ellipse((48, 20, 112, 92), fill=YELLOW_HI, outline=INK, width=9)
    p.ellipse((64, 48, 82, 70), fill=INK)
    p.ellipse((72, 54, 78, 62), fill=(255, 243, 226))
    p.polygon([(74, 70), (128, 82), (76, 96)], fill=ORANGE, outline=INK, width=6)
    p.arc((46, 100, 112, 136), 20, 160, fill=INK, width=5)
    return p.downsample()


def draw_hand_hud_layer() -> Image.Image:
    p = Painter(960, 540, 2)
    # ragged dark ink bar
    p.polygon([(0, 0), (960, 0), (960, 57), (934, 63), (900, 58), (862, 64),
               (820, 58), (770, 62), (724, 58), (680, 64), (628, 58), (580, 62),
               (540, 58), (498, 64), (450, 58), (404, 62), (360, 58), (320, 63),
               (270, 58), (230, 62), (184, 58), (136, 63), (94, 58), (48, 62), (0, 58)],
              fill=(19, 14, 14))
    p.line([(4, 57), (956, 57)], fill=(193, 147, 87), width=3)
    # hearts (3 for 朵朵)
    for i in range(3):
        pts = sl.heart_points(34 + i * 48, 27, 20)
        p.polygon(pts, fill=(214, 67, 84), outline=INK, width=6)
        p.ellipse((22 + i * 48, 16, 36 + i * 48, 30), fill=(255, 186, 184))
    # coin / bomb / key
    p.ellipse((190, 16, 222, 48), fill=GOLD, outline=INK, width=5)
    p.ellipse((199, 25, 213, 39), outline=GOLD_HI, width=4)
    p.text((230, 18), "08", 21, TEXT, fnt="body")
    p.ellipse((290, 16, 322, 48), fill=(57, 51, 49), outline=INK, width=5)
    p.line([(314, 18), (330, 4)], fill=TORCH, width=5)
    p.text((332, 18), "01", 21, TEXT, fnt="body")
    p.ellipse((390, 18, 410, 38), outline=GOLD, width=5)
    p.line([(406, 32), (430, 54)], fill=GOLD, width=5)
    p.text((438, 18), "01", 21, TEXT, fnt="body")
    p.text((520, 12), "1-1  泥沼地窖", 23, TEXT, fnt="body")
    p.text((520, 36), "种子 DD-7K3M-9Q2X", 16, MUTED, fnt="body")
    p.text((712, 12), "时间 03:52", 21, TEXT, fnt="body")
    p.text((700, 36), "连击 12 · 套装 1/4", 14, MUTED, fnt="body")
    # rough minimap
    p.rounded((836, 8, 952, 54), 8, fill=(15, 12, 12), outline=(122, 98, 68), width=4)
    for r in range(3):
        for c in range(3):
            col = (127, 93, 57) if (r, c) != (1, 1) else GOLD
            p.rect((850 + c * 18, 14 + r * 13, 864 + c * 18, 24 + r * 13), fill=col, outline=INK, width=2)
    p.rect((870, 29, 884, 40), outline=GOLD_HI, width=3)
    return p.downsample()


def draw_ingame() -> Image.Image:
    p = Painter(960, 540, 2)
    draw_hand_room(p)
    # characters: current designs, redrawn at high resolution
    hero = char_duoduo()
    pig = make_enemy_pig()
    duck = make_enemy_duck()
    # soft contact shadows
    p.ellipse((420, 398, 550, 430), fill=(26, 19, 18))
    p.ellipse((300, 332, 374, 354), fill=(25, 19, 18))
    p.ellipse((650, 356, 724, 378), fill=(25, 19, 18))
    paste_fit(p.img, pig, 334, 272, 76, p.s)
    paste_fit(p.img, duck, 686, 300, 76, p.s)
    paste_fit(p.img, hero, 480, 256, 148, p.s)
    # tears, ink outlined
    for x, y, r in ((560, 234, 12), (608, 260, 10), (404, 252, 12), (432, 300, 9), (702, 252, 9)):
        p.ellipse((x - r, y - r, x + r, y + r), fill=(255, 184, 212), outline=INK, width=5)
        p.ellipse((x - r * 0.45, y - r * 0.5, x - r * 0.05, y - r * 0.1), fill=(255, 247, 232))
    img = p.downsample()
    # hand-drawn light pools and atmosphere
    img = sl.add_glow(img, 230, 88, 185, 150, TORCH, 0.62, 58)
    img = sl.add_glow(img, 732, 88, 185, 150, TORCH, 0.62, 58)
    img = sl.add_glow(img, 480, 130, 240, 110, TORCH, 0.20, 70)
    img = sl.add_vignette(img, 0.68)
    img = sl.add_grain(img, 29, 20)
    img.alpha_composite(draw_hand_hud_layer())
    return img.convert("RGB")


def draw_title() -> Image.Image:
    p = Painter(960, 540, 2)
    # dark hand-drawn stage
    draw_stone_wall(p, 20, 0, 940, 238, 5, fill=(63, 48, 42))
    draw_hand_floor(p, 80, 238, 880, 540)
    p.rect((20, 228, 940, 244), fill=WALL_DK)
    p.line([(24, 231), (936, 231)], fill=WALL_HI, width=4)
    # arch + torches
    p.rounded((414, 44, 546, 244), 62, fill=WALL_HI, outline=INK, width=10)
    p.rounded((438, 78, 522, 244), 46, fill=(9, 7, 9), outline=INK, width=9)
    p.arc((438, 78, 522, 244), 195, 345, fill=GOLD, width=5)
    for cx in (178, 782):
        p.rect((cx - 9, 120, cx + 9, 142), fill=(74, 63, 57), outline=INK, width=6)
        p.rect((cx - 5, 138, cx + 5, 176), fill=(53, 44, 40), outline=INK, width=5)
        p.ellipse((cx - 18, 80, cx + 18, 136), fill=TORCH, outline=INK, width=7)
        p.ellipse((cx - 9, 94, cx + 9, 126), fill=TORCH_HI)
    # title lettering
    p.text((480, 72), "朵朵的结合", 86, (240, 225, 197), fnt="hand", anchor="mm", stroke=6, stroke_fill=(47, 18, 21))
    p.text((480, 146), "BINDING  OF  DUODUO", 18, GOLD_HI, fnt="pixel", anchor="mm")
    p.line([(278, 170), (682, 170)], fill=(188, 142, 83), width=3)
    p.text((480, 195), "选择你的角色", 25, TEXT, fnt="body", anchor="mm", stroke=1, stroke_fill=INK)
    # four characters
    kinds = [("duoduo", "朵朵", "均衡 · 泥团震击", True),
             ("landou", "蓝豆", "重击 · 蛮牛冲撞", False),
             ("juanjuan", "卷卷", "射速 · 云绒屏障", False),
             ("tangtang", "糖糖", "隐藏 · 糖潮回响", False)]
    for i, (kind, name, role, selected) in enumerate(kinds):
        cx = 166 + i * 209
        paste_fit(p.img, char_by_kind(kind), cx, 246, 150, p.s)
        p.text((cx, 412), name, 27, GOLD_HI if selected else TEXT, fnt="hand", anchor="mm", stroke=1, stroke_fill=INK)
        p.text((cx, 440), role, 14, MUTED if not selected else GOLD_HI, fnt="body", anchor="mm")
        if kind == "tangtang":
            p.text((cx, 462), "隐藏", 15, GOLD, fnt="body", anchor="mm")
    # start button
    p.rounded((330, 466, 630, 512), 24, fill=(112, 37, 42), outline=INK, width=8)
    p.rounded((336, 470, 624, 506), 20, outline=GOLD, width=3)
    p.text((480, 488), "开 始 游 戏", 27, GOLD_HI, fnt="hand", anchor="mm", stroke=1, stroke_fill=INK)
    p.text((480, 525), "契约 · 挑战 · 每日 · 档案 · 种子码", 16, MUTED, fnt="body", anchor="mm")
    img = p.downsample()
    img = sl.add_glow(img, 178, 110, 130, 100, TORCH, 0.45, 44)
    img = sl.add_glow(img, 782, 110, 130, 100, TORCH, 0.45, 44)
    img = sl.add_vignette(img, 0.62)
    img = sl.add_grain(img, 23, 20)
    return img.convert("RGB")


def draw_board() -> Image.Image:
    board = Image.new("RGBA", (1920, 1080), (17, 13, 13, 255))
    d = ImageDraw.Draw(board)
    # header
    d.rectangle((0, 0, 1920, 56), fill=(30, 21, 20))
    d.text((28, 8), "E · 暗黑手绘卡通：保留角色设计，高精度重绘", font=hand(30), fill=(239, 221, 189))
    d.text((1890, 16), "目标气质：手绘 / 脏旧 / 怪诞 / 厚描边", font=body(18), fill=(169, 144, 113), anchor="ra")
    board.paste(draw_ingame(), (0, 56))
    board.paste(draw_title(), (960, 56))
    d = ImageDraw.Draw(board)
    d.rectangle((0, 596, 1920, 1080), fill=(19, 14, 14))
    d.line((0, 596, 1920, 596), fill=(181, 137, 80), width=2)
    # character close-ups
    d.text((40, 630), "角色：保留设计，高精度重绘", font=hand(38), fill=(240, 224, 195))
    d.text((40, 684), "不是像素放大：用平滑手绘轮廓、阴影、高光和脏旧细节重画；朵朵仍是粉猪 + 小花 + 青绿背带裤。", font=body(19), fill=(165, 141, 116))
    names = [("duoduo", "朵朵"), ("landou", "蓝豆"), ("juanjuan", "卷卷"), ("tangtang", "糖糖")]
    for i, (kind, name) in enumerate(names):
        cx = 115 + i * 200
        paste_fit(board, char_by_kind(kind), cx, 716, 200)
        d.text((cx, 1006), name, font=hand(27), fill=(239, 221, 189), anchor="mm")
    # right notes
    x = 980
    d.text((x, 630), "E 的方向", font=hand(38), fill=(240, 224, 195))
    notes = [
        "不再用像素小图；角色/场景改成高分辨率手绘，轮廓略带抖动。",
        "粗黑墨线 + 扁平色块 + 手绘阴影/高光，表情更夸张、更有生命。",
        "保留现有四个角色的造型与配色关系：粉猪/蓝豆/紫羊/黄雨衣男孩。",
        "场景更脏旧：不规则石墙、裂缝、苔藓、水洼、血迹、骨头、蛛网、烛火。",
        "光从火把和门洞来：暖光池 + 深暗角，让角色从暗色地牢里跳出来。",
        "UI 也手绘化：骨头/血渍/羊皮纸/墨线边框，不再用规整的像素面板。",
    ]
    y = 702
    for line in notes:
        d.text((x, y), "· " + line, font=body(19), fill=(234, 216, 188))
        y += 43
    # palette
    d.text((x, 970), "色板", font=hand(25), fill=(204, 157, 90))
    sw = [(18, 12, 12), (74, 56, 47), (91, 67, 45), (226, 119, 140), (255, 179, 191),
          (45, 126, 116), (213, 161, 76), (92, 26, 26)]
    for i, c in enumerate(sw):
        d.rounded_rectangle((x + i * 78, 1006, x + i * 78 + 64, 1052), radius=8, fill=c,
                            outline=(18, 12, 12), width=3)
    return sl.add_grain(board, 53, 14).convert("RGB")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_ingame().save(OUT / "E_ingame.png", optimize=True)
    draw_title().save(OUT / "E_title.png", optimize=True)
    draw_board().save(OUT / "E_handdrawn.png", optimize=True)
    print("wrote E_ingame.png, E_title.png, E_handdrawn.png")


if __name__ == "__main__":
    main()
