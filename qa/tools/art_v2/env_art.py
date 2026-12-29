"""第 1 章「泥沼地窖」环境资产：地砖 / 贴花 / 砖墙套件 / 门洞 / 道具 / 壁灯火把 / 前景。"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image, ImageDraw

from .core import (
    layer, new, comp, clip, over_clipped, outline, rim_light, pixel,
    rgba, mix, lighten, darken, register, save_preview,
)

T = 48  # 逻辑地砖边长

# 泥沼地窖调色板：冷紫灰砖墙 + 暖褐石板 + 苔绿/泥水点缀
C = {
    "ink": rgba("#140c15"),
    "grout": rgba("#1d131b"),
    "slab_d": rgba("#43302f"),
    "slab": rgba("#5e4539"),
    "slab_l": rgba("#7b5c49"),
    "slab_hi": rgba("#9d7b5e"),
    "moss_d": rgba("#31492f"),
    "moss": rgba("#4f7040"),
    "moss_l": rgba("#82a356"),
    "water_d": rgba("#0d2a35"),
    "water": rgba("#164150"),
    "water_l": rgba("#2e7387"),
    "water_hi": rgba("#9fe8ee"),
    "brick": rgba("#3d2f3c"),
    "brick_d": rgba("#2a1f2d"),
    "brick_l": rgba("#58434e"),
    "brick_hi": rgba("#7c615d"),
    "stone": rgba("#7a6457"),
    "stone_l": rgba("#a68a6c"),
    "stone_hi": rgba("#d2b184"),
    "stone_d": rgba("#4d3d3d"),
    "stone_dd": rgba("#2c202a"),
    "gold": rgba("#ffd46a"),
    "torch": rgba("#ff922e"),
    "torch_y": rgba("#ffd45c"),
    "torch_w": rgba("#fff6d4"),
    "wood": rgba("#7a4f33"),
    "wood_l": rgba("#a37144"),
    "wood_d": rgba("#452b24"),
    "iron": rgba("#3b3542"),
    "iron_l": rgba("#77707f"),
}


def _noise(arr: np.ndarray, rng: random.Random, amp: int, mask: np.ndarray | None = None):
    h, w = arr.shape[:2]
    noise = np.array([[rng.randint(-amp, amp) for _ in range(w)] for _ in range(h)], dtype=np.int16)
    if mask is not None:
        noise = noise * mask
    for i in range(3):
        arr[..., i] = np.clip(arr[..., i].astype(np.int16) + noise, 0, 255).astype(np.uint8)
    return arr


# ----------------------------------------------------------------- 地砖

def make_floor_tile(v: int) -> Image.Image:
    """48×48 石板地砖：2×2 大块倒角石板 + 磨损。4 块石板共享边线，按 4 格循环时接缝自然。"""
    rng = random.Random(1000 + v * 77)
    img = Image.new("RGBA", (T, T), C["grout"])
    d = ImageDraw.Draw(img)
    bases = [C["slab"], C["slab"], C["slab_l"], C["slab"], rgba("#56413a"), C["slab"], C["slab_l"], rgba("#5a4034")]
    # 少量暗裂/缺角由 variant 决定
    for qy in range(2):
        for qx in range(2):
            x0, y0 = qx * 24 + 1, qy * 24 + 1
            x1, y1 = x0 + 22, y0 + 22
            idx = (qx + qy * 2)
            base = mix(bases[v], C["slab_d"], rng.uniform(0.0, 0.22))
            if idx == 3:
                base = darken(base, 0.06)
            # 圆角缺角
            d.rectangle([x0, y0, x1, y1], fill=base)
            for cx, cy in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
                d.point((cx, cy), fill=C["grout"])
            # 顶/左高光，底/右投影
            d.line([(x0 + 1, y0), (x1 - 1, y0)], fill=mix(base, C["slab_hi"], 0.55))
            d.line([(x0, y0 + 1), (x0, y1 - 1)], fill=mix(base, C["slab_l"], 0.55))
            d.line([(x0 + 1, y1), (x1, y1)], fill=mix(base, C["slab_d"], 0.8))
            d.line([(x1, y0 + 1), (x1, y1)], fill=mix(base, C["slab_d"], 0.8))
            d.line([(x0 + 1, y1 - 1), (x1 - 1, y1 - 1)], fill=mix(base, C["grout"], 0.35))
            d.line([(x1 - 1, y0 + 1), (x1 - 1, y1 - 1)], fill=mix(base, C["grout"], 0.35))
            # 表面磨损斑
            for _ in range(rng.randint(2, 5)):
                px = rng.randint(x0 + 3, x1 - 3)
                py = rng.randint(y0 + 3, y1 - 3)
                col = mix(base, C["slab_hi"], 0.45) if rng.random() < 0.5 else mix(base, C["slab_d"], 0.55)
                ln = rng.randint(1, 3)
                if rng.random() < 0.5:
                    d.line([(px, py), (px + ln, py)], fill=col)
                else:
                    d.line([(px, py), (px, py + ln)], fill=col)
            # 缺角（确定性的少数石板）
            if rng.random() < 0.30:
                cxp, cyp = (x1, y0) if rng.random() < 0.5 else (x1, y1)
                d.rectangle([cxp - 2, cyp if cyp == y0 else cyp - 1, cxp, (cyp + 1 if cyp == y0 else cyp + 1)], fill=C["grout"])
    arr = np.array(img)
    mask = np.zeros((T, T), dtype=np.int16)
    inner = np.zeros((T, T), dtype=bool)
    for qy in range(2):
        for qx in range(2):
            inner[qy * 24 + 2 : qy * 24 + 23, qx * 24 + 2 : qx * 24 + 23] = True
    mask[inner] = 1
    arr = _noise(arr, rng, 5, mask)
    img = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(img)
    # 特征：苔缝 / 裂纹 / 碎石
    if v in (2, 5):
        # 苔藓沿缝生长
        for _ in range(5 if v == 2 else 3):
            mx = rng.choice([0, 1, 23, 24, 25, 47])
            my = rng.randint(2, 46)
            d.rectangle([mx - 1, my, mx + 1, my + rng.randint(1, 3)], fill=C["moss_d"])
            d.point((mx, my), fill=C["moss"])
            if rng.random() < 0.5:
                d.point((mx + 1, my - 1), fill=C["moss_l"])
    if v in (1, 6):
        # 细裂纹
        x, y = rng.randint(8, 34), rng.randint(8, 30)
        pts = [(x, y)]
        for _ in range(rng.randint(4, 6)):
            x = max(3, min(44, x + rng.randint(-5, 6)))
            y = max(3, min(44, y + rng.randint(2, 6)))
            pts.append((x, y))
        d.line(pts, fill=C["grout"])
        d.line([(px + 1, py) for px, py in pts], fill=mix(bases[v], C["slab_hi"], 0.35))
    if v in (4, 7):
        # 泥渍渗色
        ox, oy = rng.randint(6, 30), rng.randint(6, 30)
        stain = layer(T, T)
        sd = ImageDraw.Draw(stain)
        sd.ellipse([ox, oy, ox + 14, oy + 10], fill=rgba(mix(C["slab_d"], C["slab"], 0.3), 150))
        img = over_clipped(img, stain)
    return img


# ----------------------------------------------------------------- 贴花

def _blob_mask(w: int, h: int, parts: list[tuple[float, float, float, float]]) -> Image.Image:
    m = new(w, h)
    d = ImageDraw.Draw(m)
    for cx, cy, rx, ry in parts:
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(255, 255, 255, 255))
    return m


def make_puddle(v: int) -> Image.Image:
    """泥水洼：深青水色 + 内阴影 + 高光涟漪。"""
    rng = random.Random(200 + v * 13)
    w, h = 100, 60
    img = new(w, h)
    parts = [(50, 32, 42, 20), (28, 30, 20, 13), (72, 34, 22, 12), (44, 24, 22, 10)]
    if v == 1:
        parts = [(52, 32, 46, 18), (34, 26, 20, 11), (70, 38, 18, 10)]
    mask = _blob_mask(w, h, parts)
    # 水体外沿（浅色湿痕）
    outer = layer(w, h)
    od = ImageDraw.Draw(outer)
    for cx, cy, rx, ry in parts:
        od.ellipse([cx - rx - 2, cy - ry - 2, cx + rx + 2, cy + ry + 2], fill=rgba(C["water_d"], 190))
    img = comp(img, outer)
    body = layer(w, h)
    bd = ImageDraw.Draw(body)
    for cx, cy, rx, ry in parts:
        bd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rgba(C["water"], 235))
    body = clip(body, mask)
    img = comp(img, body)
    # 深水内影
    inner = layer(w, h)
    ImageDraw.Draw(inner).ellipse([46, 28, 84, 46], fill=rgba(C["water_d"], 170))
    img = comp(img, clip(inner, mask))
    # 水波亮线
    lines = layer(w, h)
    ld = ImageDraw.Draw(lines)
    ld.arc([22, 24, 58, 42], 200, 300, fill=rgba(C["water_l"], 220), width=2)
    ld.arc([62, 28, 90, 42], 210, 300, fill=rgba(C["water_l"], 180), width=1)
    ld.line([(36, 27), (46, 26)], fill=rgba(C["water_hi"], 200))
    ld.line([(70, 33), (76, 33)], fill=rgba(C["water_hi"], 160))
    img = comp(img, clip(lines, mask))
    return img


def make_moss(v: int) -> Image.Image:
    rng = random.Random(300 + v * 7)
    w, h = 76, 44
    img = new(w, h)
    for _ in range(26 + v * 4):
        cx = rng.gauss(38, 14)
        cy = rng.gauss(26, 6)
        rx = rng.uniform(3, 7)
        ry = rx * rng.uniform(0.5, 0.75)
        lay = layer(w, h)
        d = ImageDraw.Draw(lay)
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rgba(rng.choice([C["moss_d"], C["moss"], C["moss"]]), 205))
        img = comp(img, lay)
        if rng.random() < 0.65:
            hx, hy = cx - rx * 0.3, cy - ry * 0.5
            pixel(img, hx, hy, rgba(C["moss_l"], 230))
            if rng.random() < 0.5:
                pixel(img, hx + 1, hy, rgba(C["moss"], 230))
    return img


def make_crack(v: int) -> Image.Image:
    rng = random.Random(400 + v * 11)
    w, h = 86, 60
    img = new(w, h)
    d = ImageDraw.Draw(img)
    x, y = rng.randint(10, 26), rng.randint(18, 40)
    pts = [(x, y)]
    for _ in range(9):
        x = max(4, min(w - 5, x + rng.randint(5, 11)))
        y = max(6, min(h - 6, y + rng.randint(-6, 6)))
        pts.append((x, y))
    d.line(pts, fill=rgba(C["grout"], 235), width=2)
    d.line([(px + 1, py + 1) for px, py in pts], fill=rgba(C["slab_hi"], 95), width=1)
    # 分叉
    bx, by = pts[len(pts) // 2]
    d.line([(bx, by), (bx + rng.randint(4, 9), by + rng.randint(6, 12)), (bx + rng.randint(7, 13), by + rng.randint(10, 16))],
           fill=rgba(C["grout"], 210), width=1)
    return img


def make_rubble(v: int) -> Image.Image:
    rng = random.Random(500 + v * 5)
    w, h = 60, 40
    img = new(w, h)
    for _ in range(8):
        cx, cy = rng.gauss(30, 10), rng.gauss(22, 6)
        r = rng.uniform(2.2, 5.0)
        lay = layer(w, h)
        d = ImageDraw.Draw(lay)
        d.ellipse([cx - r - 1, cy - r * 0.4, cx + r + 1, cy + r * 0.7], fill=rgba(C["ink"], 120))
        img = comp(img, lay)
        lay = layer(w, h)
        d = ImageDraw.Draw(lay)
        base = mix(C["slab"], C["slab_l"], rng.random() * 0.7)
        d.ellipse([cx - r, cy - r * 0.75, cx + r, cy + r * 0.55], fill=base)
        d.line([(cx - r * 0.5, cy - r * 0.55), (cx + r * 0.2, cy - r * 0.6)], fill=lighten(base, 0.35))
        d.line([(cx - r * 0.5, cy + r * 0.45), (cx + r * 0.8, cy + r * 0.3)], fill=darken(base, 0.35))
        img = comp(img, lay)
    return img


def make_bone_decal() -> Image.Image:
    """地面骸骨贴花：小骷髅 + 交叉骨。"""
    w, h = 70, 50
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 阴影
    shade = layer(w, h)
    ImageDraw.Draw(shade).ellipse([12, 33, 58, 45], fill=rgba(C["ink"], 105))
    img = comp(shade, img)  # 阴影垫在骨头下方
    # 骨
    bone_l = layer(w, h)
    bd = ImageDraw.Draw(bone_l)
    bd.line([(14, 38), (40, 28),], fill=rgba(rgba("#e8dcc2"), 255), width=3)
    bd.ellipse([10, 34, 16, 40], fill=rgba("#e8dcc2"))
    bd.ellipse([36, 24, 42, 30], fill=rgba("#e8dcc2"))
    bd.line([(18, 28), (44, 39)], fill=rgba("#cfc0a2"), width=3)
    bd.ellipse([14, 24, 20, 30], fill=rgba("#cfc0a2"))
    bd.ellipse([41, 35, 47, 41], fill=rgba("#cfc0a2"))
    img = comp(img, bone_l)
    # 骷髅
    sk = layer(w, h)
    sd = ImageDraw.Draw(sk)
    sd.ellipse([40, 12, 62, 32], fill=rgba("#efe5cc"))
    sd.rectangle([46, 28, 56, 36], fill=rgba("#e2d4b4"))
    sd.rectangle([41, 22, 45, 26], fill=C["ink"])
    sd.rectangle([55, 22, 59, 26], fill=C["ink"])
    sd.point((43, 23), fill=rgba("#ff8a7a"))
    sd.point((57, 23), fill=rgba("#ff8a7a"))
    sd.rectangle([49, 27, 50, 29], fill=C["ink"])
    for tx in (48, 51, 54):
        sd.line([(tx, 31), (tx, 35)], fill=C["ink"])
    sd.arc([42, 13, 60, 28], 200, 320, fill=rgba("#cdbb98"))
    img = comp(img, sk)
    return outline(img, C["ink"], thresh=96)


def make_mushroom_decal() -> Image.Image:
    w, h = 54, 48
    img = new(w, h)
    d = ImageDraw.Draw(img)
    shade = layer(w, h)
    ImageDraw.Draw(shade).ellipse([8, 36, 48, 46], fill=rgba(C["ink"], 130))
    img = comp(shade, img)
    # 草簇
    gd = ImageDraw.Draw(img)
    for gx in (10, 13, 20, 42, 45):
        gd.line([(gx, 42), (gx - 2, 35)], fill=C["moss"])
        gd.line([(gx + 2, 42), (gx + 4, 36)], fill=C["moss_l"])
    def shroom(cx, cy, r, hgt, cap_col=C["torch"] if False else rgba("#c9503f"), stem=rgba("#e9dcc0")):
        nonlocal img
        lay = layer(w, h)
        dd = ImageDraw.Draw(lay)
        dd.rectangle([cx - max(2, r // 3), cy - hgt, cx + max(2, r // 3), cy], fill=stem)
        dd.line([(cx + max(2, r // 3), cy - hgt), (cx + max(2, r // 3), cy)], fill=darken(stem, 0.28))
        dd.pieslice([cx - r, cy - hgt - r, cx + r, cy - hgt + r], 180, 360, fill=cap_col)
        dd.line([(cx - r + 2, cy - hgt - 1), (cx + r - 2, cy - hgt - 1)], fill=C["ink"])
        dd.ellipse([cx - r + 2, cy - hgt - r + 2, cx - r + 5, cy - hgt - r + 5], fill=lighten(cap_col, 0.45))
        dd.rectangle([cx - 2, cy - hgt - r // 2, cx, cy - hgt - r // 2 + 2], fill=rgba("#ffe9d6"))
        dd.rectangle([cx + r // 2 - 1, cy - hgt - r // 2 + 1, cx + r // 2 + 1, cy - hgt - r // 2 + 3], fill=rgba("#ffe9d6"))
        img = comp(img, lay)
    shroom(24, 40, 11, 12)
    shroom(38, 42, 7, 8, rgba("#b8453c"))
    shroom(14, 43, 5, 6, rgba("#d8694a"))
    img = outline(img, C["ink"], thresh=120)
    return img


def make_grate() -> Image.Image:
    s = 48
    img = Image.new("RGBA", (s, s), rgba(C["grout"]))
    d = ImageDraw.Draw(img)
    d.rectangle([5, 5, 42, 42], fill=C["stone_d"])
    d.rectangle([7, 7, 40, 40], fill=C["ink"])
    for i in range(4):
        x = 10 + i * 8
        d.rectangle([x, 8, x + 3, 39], fill=C["iron"])
        d.line([(x, 8), (x, 39)], fill=C["iron_l"])
    d.rectangle([7, 22, 40, 25], fill=C["iron"])
    d.line([(7, 22), (40, 22)], fill=C["iron_l"])
    for cx, cy in ((6, 6), (41, 6), (6, 41), (41, 41)):
        d.point((cx, cy), fill=C["stone_l"])
    img = outline(img, C["ink"], thresh=96)
    return img


# ----------------------------------------------------------------- 墙体套件

def _brick_wall(v: int) -> Image.Image:
    rng = random.Random(700 + v * 19)
    img = Image.new("RGBA", (T, T), rgba("#130c15"))
    d = ImageDraw.Draw(img)
    palettes = [
        (C["brick"], C["brick_l"]),
        (mix(C["brick"], C["brick_d"], 0.25), C["brick_l"]),
        (mix(C["brick"], C["brick_l"], 0.25), C["brick_hi"]),
        (C["brick_d"], C["brick"]),
        (C["brick"], C["brick_hi"]),
        (mix(C["brick"], C["brick_d"], 0.15), mix(C["brick_l"], C["brick_hi"], 0.4)),
    ]
    base, hi = palettes[v % len(palettes)]
    rows = 4  # 12px 一层砖
    for r in range(rows):
        y0 = r * 12 + 1
        xoff = 0 if r % 2 == 0 else -12
        for c in range(3):
            x0 = xoff + c * 24 + 1
            x1 = x0 + 22
            col = mix(base, C["brick_d"], rng.uniform(0.0, 0.22))
            yy0, yy1 = y0, y0 + 10
            # 允许越界（循环平铺）：绘制到临时层再回绕
            for shift in (0, T):
                xa, xb = x0 + shift, x1 + shift
                if xb < 0 or xa >= T:
                    continue
                d.rectangle([max(0, xa), yy0, min(T - 1, xb), yy1], fill=col)
                d.line([(max(0, xa) + 1, yy0), (min(T - 1, xb) - 1, yy0)], fill=mix(col, hi, 0.65))
                d.line([(max(0, xa), yy0 + 1), (max(0, xa), yy1 - 1)], fill=mix(col, hi, 0.3))
                d.line([(max(0, xa) + 1, yy1), (min(T - 1, xb), yy1)], fill=darken(col, 0.42))
                d.line([(min(T - 1, xb), yy0 + 1), (min(T - 1, xb), yy1)], fill=darken(col, 0.34))
                # 砖面斑点
                for _ in range(2):
                    px = rng.randint(max(0, xa) + 2, max(max(0, xa) + 2, min(T - 1, xb) - 2))
                    py = rng.randint(yy0 + 2, yy1 - 2)
                    d.point((px, py), fill=mix(col, hi, 0.55) if rng.random() < 0.5 else darken(col, 0.3))
    arr = np.array(img)
    rng2 = random.Random(990 + v)
    solid = (arr[..., 0] > 30).astype(np.int16)
    arr = _noise(arr, rng2, 4, solid)
    img = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(img)
    if v == 2:
        # 砖缝苔藓
        for mx, my in ((6, 11), (30, 11), (18, 35), (42, 23)):
            d.rectangle([mx, my, mx + 3, my + 1], fill=C["moss_d"])
            d.point((mx + 1, my), fill=C["moss"])
    if v in (4,):
        # 墙面水渍
        for wx in range(8, 20):
            for wy in range(2, 2 + (wx % 5) + 8):
                if img.getpixel((wx, wy))[3] > 0 and (wx + wy) % 2 == 0:
                    pixel(img, wx, wy, rgba(C["brick_d"], 200))
    if v == 5:
        # 细裂
        d.line([(14, 2), (17, 9), (15, 17), (19, 24)], fill=rgba(C["ink"], 200))
    return img


def _trim_top() -> Image.Image:
    """顶墙底部压边（墙裙/踢脚线），贴在内墙一侧（y=34..48）。"""
    w, h = 48, 16
    img = new(w, h)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], fill=rgba("#241826"))
    d.rectangle([0, 2, w - 1, 4], fill=rgba(C["brick_d"]))
    # 石质线脚
    d.rectangle([0, 5, w - 1, h - 1], fill=C["stone"])
    d.line([(0, 5), (w - 1, 5)], fill=C["stone_l"])
    d.line([(0, 6), (w - 1, 6)], fill=C["stone_hi"])
    d.line([(0, 11), (w - 1, 11)], fill=C["stone_d"])
    d.rectangle([0, 12, w - 1, h - 2], fill=C["stone_dd"])
    d.line([(0, h - 1), (w - 1, h - 1)], fill=C["ink"])
    # 接缝与苔
    for x in (0, 24):
        d.line([(x, 5), (x, h - 2)], fill=C["stone_dd"])
        d.point((x + 1, 6), fill=C["stone_hi"])
    for mx in (7, 8, 33, 34, 35, 40):
        d.point((mx, 5), fill=C["moss"])
    d.line([(33, 6), (36, 6)], fill=C["moss_d"])
    return img


def _trim_bottom() -> Image.Image:
    """底墙顶部压顶石（俯视时朝上的亮面），贴在底墙行顶部（y=0..16 of cell）。"""
    w, h = 48, 16
    img = new(w, h)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], fill=C["stone"])
    d.line([(0, 0), (w - 1, 0)], fill=C["stone_hi"])
    d.line([(0, 1), (w - 1, 1)], fill=C["stone_l"])
    d.rectangle([0, 2, w - 1, 10], fill=C["stone_l"])
    # 顶面斑驳
    for x in range(2, w - 2, 5):
        d.line([(x, 4 + (x % 3)), (x + 2, 4 + (x % 3))], fill=C["stone"])
    d.line([(0, 11), (w - 1, 11)], fill=C["stone_d"])
    d.rectangle([0, 12, w - 1, h - 1], fill=C["stone_dd"])
    d.line([(0, 15), (w - 1, 15)], fill=C["ink"])
    for x in (0, 24):
        d.line([(x, 0), (x, 11)], fill=C["stone_dd"])
    return img


def _trim_side(left: bool) -> Image.Image:
    """侧墙内侧压边（12×48），left=True 表示左墙的右缘（朝室内）。"""
    w, h = 12, 48
    img = new(w, h)
    d = ImageDraw.Draw(img)
    for y in range(h):
        if left:
            # 从墙内到室内：暗 → 亮棱 → 亮高光 → 接触阴影
            cols = [C["stone_d"], C["stone"], C["stone_l"], C["stone_hi"], C["stone_l"], C["stone"], C["stone_d"], rgba("#2b1e28"), rgba("#1a1120"), rgba("#140c17"), rgba("#140c17"), rgba("#140c17")]
        else:
            cols = [rgba("#140c17"), rgba("#140c17"), rgba("#140c17"), rgba("#1a1120"), rgba("#2b1e28"), C["stone_d"], C["stone"], C["stone_l"], C["stone_hi"], C["stone_l"], C["stone"], C["stone_d"]]
        for x, col in enumerate(cols):
            img.putpixel((x, y), col)
    # 横向石段接缝
    d = ImageDraw.Draw(img)
    for y in (0, 24):
        d.line([(0, y), (w - 1, y)], fill=rgba(C["ink"], 170))
    for my in (10, 35, 36):
        pixel(img, 8 if left else 3, my, C["moss"])
    return img


def _corner(kind: str) -> Image.Image:
    """48×48 转角石柱：大倒角方石 + 内嵌纹章 + 苔藓。"""
    img = Image.new("RGBA", (T, T), rgba(C["ink"]))
    d = ImageDraw.Draw(img)
    # 外框
    d.rectangle([2, 2, 45, 45], fill=C["stone_d"])
    # 顶面（斜切）
    d.polygon([(2, 2), (45, 2), (40, 8), (7, 8)], fill=C["stone_l"])
    d.line([(3, 3), (44, 3)], fill=C["stone_hi"])
    d.line([(4, 4), (43, 4)], fill=C["stone_l"])
    # 正面
    d.rectangle([7, 8, 40, 40], fill=C["stone"])
    d.line([(7, 8), (40, 8)], fill=C["stone_hi"])
    d.line([(7, 9), (40, 9)], fill=C["stone_l"])
    # 内侧凹面
    d.rectangle([11, 12, 36, 36], fill=C["stone_d"])
    d.line([(11, 12), (36, 12)], fill=C["stone_dd"])
    d.line([(11, 13), (11, 36)], fill=C["stone_dd"])
    d.line([(12, 36), (36, 36)], fill=C["stone_l"])
    d.line([(36, 13), (36, 36)], fill=C["stone_l"])
    # 中央菱纹
    d.polygon([(24, 17), (31, 24), (24, 31), (17, 24)], fill=C["stone"])
    d.line([(24, 17), (31, 24), (24, 31), (17, 24), (24, 17)], fill=C["stone_dd"])
    d.line([(22, 22), (24, 20), (26, 22)], fill=C["stone_hi"])
    # 底部斜边
    d.rectangle([2, 41, 45, 45], fill=C["stone_dd"])
    d.line([(4, 42), (43, 42)], fill=C["stone_d"])
    # 铆钉
    for px, py in ((9, 10), (38, 10), (9, 38), (38, 38)):
        pixel(img, px, py, C["stone_hi"])
        pixel(img, px + 1, py + 1, C["stone_dd"])
    # 苔藓在缝隙
    rng = random.Random({"tl": 11, "tr": 22, "bl": 33, "br": 44}[kind])
    for _ in range(6):
        mx, my = rng.choice([(4, 6), (43, 9), (10, 40), (39, 39), (6, 38), (24, 41)])
        mx += rng.randint(-1, 1)
        my += rng.randint(-1, 0)
        pixel(img, mx, my, C["moss"])
        if rng.random() < 0.5:
            pixel(img, mx + 1, my, C["moss_l"])
    # 裂纹
    d.line([(30, 12), (33, 17), (31, 22)], fill=C["stone_dd"])
    return img


# ----------------------------------------------------------------- 门洞

def _door_n(locked: bool) -> Image.Image:
    """顶门（96×96，居中对齐门格中心；可见部分为下方 ~50px：门洞 + 石拱 + 台阶）。"""
    w = h = 96
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 门洞开口（居中 x 22..74，y 6..56）
    ox0, ox1, oy0, oy1 = 22, 73, 4, 58
    # 暗部渐变
    for y in range(oy0, oy1):
        t = (y - oy0) / (oy1 - oy0)
        col = mix(rgba("#08060d"), rgba("#2a1b1d"), t * t)
        d.line([(ox0, y), (ox1, y)], fill=col)
    # 台阶（3 级，越下越亮）
    for i, (yy, col) in enumerate(((44, "#3a2a2c"), (49, "#5b4239"), (54, "#86664d"))):
        d.rectangle([ox0 + 2 + i * 2, yy, ox1 - 2 - i * 2, yy + 5], fill=rgba(col))
        d.line([(ox0 + 2 + i * 2, yy), (ox1 - 2 - i * 2, yy)], fill=rgba("#c39a72", 150))
    # 火把漏光在台阶上
    d.rectangle([40, 46, 56, 57], fill=rgba("#ffb35a", 46))
    d.rectangle([44, 51, 52, 57], fill=rgba("#ffd27a", 50))
    # 石拱门框：左右立柱 + 半圆拱顶
    frame = layer(w, h)
    fd = ImageDraw.Draw(frame)
    fd.rectangle([12, 2, 83, 60], fill=C["stone"])
    fd.pieslice([12, -34, 83, 46], 180, 360, fill=C["stone"])
    fd.ellipse([ox0, oy0, ox1, oy0 + 46], fill=(0, 0, 0, 0))
    fd.rectangle([ox0, oy0 + 23, ox1, oy1], fill=(0, 0, 0, 0))
    frame = clip(frame, _frame_mask(w, h))
    img = comp(img, frame)
    # 门框细节：左亮右暗、砖缝、拱石线
    det = layer(w, h)
    dd = ImageDraw.Draw(det)
    dd.arc([20, 2, 75, 52], 180, 360, fill=C["stone_dd"], width=2)
    dd.arc([16, -2, 79, 56], 180, 360, fill=C["stone_hi"], width=1)
    dd.line([(14, 22), (14, 58)], fill=C["stone_hi"])
    dd.line([(18, 24), (18, 58)], fill=C["stone_dd"])
    dd.line([(78, 10), (78, 58)], fill=C["stone_l"])
    dd.line([(82, 14), (82, 58)], fill=C["stone_dd"])
    dd.line([(12, 27), (22, 27)], fill=C["stone_dd"])
    dd.line([(74, 27), (83, 27)], fill=C["stone_dd"])
    dd.line([(12, 43), (22, 43)], fill=C["stone_hi"])
    dd.line([(74, 43), (83, 43)], fill=C["stone_l"])
    for gx in range(26, 74, 8):
        gy = 20 - int(math.sqrt(max(0, 1 - ((gx - 48) / 27.0) ** 2)) * 22) + 6
        dd.line([(gx, gy), (gx - 1, gy + 4)], fill=C["stone_dd"])
    img = comp(img, clip(det, frame))
    # 门槛石
    d = ImageDraw.Draw(img)
    d.rectangle([4, 58, 91, 65], fill=C["stone_l"])
    d.line([(4, 58), (91, 58)], fill=C["stone_hi"])
    d.line([(4, 65), (91, 65)], fill=C["stone_dd"])
    d.line([(4, 66), (91, 66)], fill=rgba("#140c17", 200))
    # 门槛阴影
    for i, a in enumerate((120, 80, 45)):
        d.line([(8, 67 + i), (87, 67 + i)], fill=rgba("#140c17", a))
    # 苔藓与磨损
    rng = random.Random(31 if not locked else 32)
    for _ in range(8):
        mx = rng.choice([7, 8, 13, 15, 80, 84, 88])
        my = rng.randint(40, 63)
        d.point((mx, my), fill=rng.choice([C["moss"], C["moss_l"], C["moss_d"]]))
    if locked:
        img = _draw_gate(img, ox0, ox1, oy0 + 14, oy1 - 6, vertical=True)
    img = outline(img, C["ink"], thresh=120)
    return img


def _frame_mask(w: int, h: int) -> Image.Image:
    m = new(w, h)
    d = ImageDraw.Draw(m)
    d.rectangle([10, 0, 86, 66], fill=(255, 255, 255, 255))
    return m


def _draw_gate(img: Image.Image, x0: int, x1: int, y0: int, y1: int, vertical: bool, seal: bool = True) -> Image.Image:
    g = layer(img.width, img.height)
    d = ImageDraw.Draw(g)
    if vertical:
        for x in range(x0 + 4, x1 - 2, 8):
            d.rectangle([x, y0, x + 3, y1], fill=C["iron"])
            d.line([(x, y0), (x, y1)], fill=C["iron_l"])
            d.line([(x + 3, y0), (x + 3, y1)], fill=rgba("#231d2a"))
        d.rectangle([x0, (y0 + y1) // 2 - 2, x1, (y0 + y1) // 2 + 2], fill=C["iron"])
        d.line([(x0, (y0 + y1) // 2 - 2), (x1, (y0 + y1) // 2 - 2)], fill=C["iron_l"])
    else:
        for y in range(y0 + 6, y1 - 2, 8):
            d.rectangle([x0, y, x1, y + 3], fill=C["iron"])
            d.line([(x0, y), (x1, y)], fill=C["iron_l"])
        for y in (y0 + 10, y1 - 4):
            pass
    img = comp(img, g)
    if seal:
        # 红色封印锁（带脉冲感的高饱和核心，便于战斗中辨识锁门）
        cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
        s = layer(img.width, img.height)
        sd = ImageDraw.Draw(s)
        sd.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=rgba("#3a1420"))
        sd.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=rgba("#d8394f"))
        sd.ellipse([cx - 5, cy - 6, cx + 4, cy + 1], fill=rgba("#ff7a78"))
        sd.rectangle([cx - 2, cy - 2, cx + 2, cy + 3], fill=rgba("#ffe1b8"))
        sd.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], outline=rgba("#7d1f33"), width=1)
        img = comp(img, s)
    return img


def _door_s(locked: bool) -> Image.Image:
    """底门（96×96，居中门格中心；可见部分为顶部 ~46px：拱顶 + 下行通道）。"""
    w = h = 96
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 下行通道开口
    ox0, ox1, oy0, oy1 = 24, 71, 6, 62
    for y in range(oy0, oy1):
        t = (y - oy0) / (oy1 - oy0)
        d.line([(ox0, y), (ox1, y)], fill=mix(rgba("#2a1b1e"), rgba("#08060d"), t))
    # 台阶向下
    for i, (yy, col) in enumerate(((10, "#8b684f"), (20, "#63473c"), (30, "#46302e"), (40, "#2c1e22"))):
        d.rectangle([ox0 + 2 + i * 3, yy, ox1 - 2 - i * 3, yy + 7], fill=rgba(col))
        d.line([(ox0 + 2 + i * 3, yy), (ox1 - 2 - i * 3, yy)], fill=rgba("#d2ab7e", 130))
    # 石拱框
    frame = layer(w, h)
    fd = ImageDraw.Draw(frame)
    fd.ellipse([14, 0, 85, 74], fill=C["stone"])
    fd.rectangle([14, 30, 85, 60], fill=C["stone"])
    fd.ellipse([ox0, oy0, ox1, oy0 + 46], fill=(0, 0, 0, 0))
    fd.rectangle([ox0, oy0 + 23, ox1, 62], fill=(0, 0, 0, 0))
    img = comp(img, frame)
    det = layer(w, h)
    dd = ImageDraw.Draw(det)
    dd.ellipse([20, 4, 79, 68], outline=C["stone_dd"], width=2)
    dd.ellipse([16, 0, 83, 72], outline=C["stone_hi"], width=1)
    # 拱石
    for gx in range(26, 72, 8):
        dd.line([(gx, 4), (gx - 1, 12)], fill=C["stone_dd"])
    dd.line([(18, 34), (22, 34)], fill=C["stone_dd"])
    dd.line([(75, 34), (80, 34)], fill=C["stone_dd"])
    img = comp(img, clip(det, frame))
    # 前景压边（墙顶）
    d = ImageDraw.Draw(img)
    d.rectangle([0, 58, 95, 69], fill=C["stone_l"])
    d.line([(0, 58), (95, 58)], fill=C["stone_hi"])
    d.line([(0, 66), (95, 66)], fill=C["stone_d"])
    d.rectangle([0, 67, 95, 69], fill=C["stone_dd"])
    d.line([(0, 70), (95, 70)], fill=C["ink"])
    d.line([(0, 71), (95, 71)], fill=rgba("#140c17", 180))
    rng = random.Random(41)
    for _ in range(8):
        mx = rng.choice([15, 20, 78, 82, 6, 88])
        my = rng.randint(56, 66)
        d.point((mx, my), fill=rng.choice([C["moss"], C["moss_l"], C["moss_d"]]))
    if locked:
        img = _draw_gate(img, ox0, ox1, oy0 + 6, 42, vertical=False)
        # 横向闸门用竖栏更像栅栏：再补几条竖杆
        g = layer(w, h)
        gd = ImageDraw.Draw(g)
        for x in range(ox0 + 6, ox1 - 2, 9):
            gd.rectangle([x, 10, x + 3, 44], fill=C["iron"])
            gd.line([(x, 10), (x, 44)], fill=C["iron_l"])
        gd.rectangle([ox0, 24, ox1, 28], fill=C["iron"])
        gd.line([(ox0, 24), (ox1, 24)], fill=C["iron_l"])
        img = comp(img, g)
        cx, cy = 48, 26
        s = layer(w, h)
        sd = ImageDraw.Draw(s)
        sd.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=rgba("#3a1420"))
        sd.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=rgba("#d8394f"))
        sd.ellipse([cx - 5, cy - 6, cx + 4, cy + 1], fill=rgba("#ff7a78"))
        sd.rectangle([cx - 2, cy - 2, cx + 2, cy + 3], fill=rgba("#ffe1b8"))
        img = comp(img, s)
    img = outline(img, C["ink"], thresh=120)
    return img


def _door_side(left: bool, locked: bool) -> Image.Image:
    """侧门（96×96，居中门格中心；左侧/右侧墙柱内开出的拱门 + 门槛）。"""
    w = h = 96
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 侧门开口是竖向的（居中 x/y）：x 20..76, y 18..78
    ox0, ox1, oy0, oy1 = 22, 74, 16, 78
    for x in range(ox0, ox1):
        t = (x - ox0) / (ox1 - ox0)
        d.line([(x, oy0), (x, oy1)], fill=mix(rgba("#2a1b1e") if left else rgba("#08060d"), rgba("#08060d") if left else rgba("#2a1b1e"), t))
    # 内部地板向外的亮光与台阶（从室内侧往门洞）
    steps_x = (26, 34, 42) if left else (70, 62, 54)
    for i, xx in enumerate(steps_x):
        d.rectangle([xx - 4, oy0 + 4 + i * 4, xx + 4, oy1 - 4 - i * 4], fill=rgba(mix(rgba("#7a5b48"), rgba("#20151c"), i / 2.5)))
    # 石拱框
    frame = layer(w, h)
    fd = ImageDraw.Draw(frame)
    fd.rectangle([8, 4, 87, 91], fill=C["stone"])
    fd.ellipse([ox0, oy0, ox1, oy1], fill=(0, 0, 0, 0))
    fd.rectangle([ox0, oy0 + 26, ox1, oy1], fill=(0, 0, 0, 0))
    img = comp(img, frame)
    det = layer(w, h)
    dd = ImageDraw.Draw(det)
    dd.ellipse([ox0 - 5, oy0 - 5, ox1 + 5, oy1 + 5], outline=C["stone_dd"], width=2)
    dd.ellipse([ox0 - 2, oy0 - 2, ox1 + 2, oy1 + 2], outline=C["stone_hi"], width=1)
    dd.line([(10, 10), (10, 86)], fill=C["stone_hi"])
    dd.line([(84, 12), (84, 86)], fill=C["stone_dd"])
    for yy in (18, 48, 78):
        dd.line([(8, yy), (16, yy)], fill=C["stone_dd"])
        dd.line([(78, yy), (87, yy)], fill=C["stone_l"])
    img = comp(img, clip(det, frame))
    # 门槛 / 地面亮面
    d = ImageDraw.Draw(img)
    d.rectangle([2, 82, 93, 90], fill=C["stone_l"])
    d.line([(2, 82), (93, 82)], fill=C["stone_hi"])
    d.line([(2, 90), (93, 90)], fill=C["stone_dd"])
    d.line([(2, 91), (93, 91)], fill=C["ink"])
    rng = random.Random(51 + (1 if left else 2))
    for _ in range(10):
        mx = rng.randint(8, 88)
        my = rng.choice([5, 6, 83, 85, 88])
        d.point((mx, my), fill=rng.choice([C["moss"], C["moss_l"], C["moss_d"]]))
    if locked:
        img = _draw_gate(img, ox0 + 2, ox1 - 2, oy0 + 6, oy1 - 6, vertical=True)
    img = outline(img, C["ink"], thresh=120)
    if not left:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img


# ----------------------------------------------------------------- 道具 / 火把 / 前景

def _prop_crate() -> Image.Image:
    w, h = 56, 58
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 顶面
    d.polygon([(6, 20), (14, 8), (52, 12), (46, 24)], fill=C["wood_l"])
    d.line([(6, 20), (14, 8), (52, 12)], fill=lighten(C["wood_l"], 0.35))
    # 正面
    d.rectangle([6, 20, 46, 54], fill=C["wood"])
    d.polygon([(46, 24), (52, 12), (52, 46), (46, 54)], fill=C["wood_d"])
    # 木板纹
    for y in (28, 37, 46):
        d.line([(7, y), (45, y)], fill=darken(C["wood"], 0.35))
        d.line([(7, y + 1), (45, y + 1)], fill=lighten(C["wood"], 0.16))
    for x in (14, 26, 38):
        d.line([(x, 22), (x, 53)], fill=lighten(C["wood"], 0.12))
        d.line([(x + 1, 22), (x + 1, 53)], fill=darken(C["wood"], 0.25))
    # 铁角
    for cx, cy in ((6, 20), (46, 20), (6, 54), (46, 54)):
        d.rectangle([cx - 3 if cx > 20 else cx, cy - 3 if cy > 30 else cy, cx + 3 if cx < 30 else cx + 2, cy + 2 if cy > 30 else cy + 3], fill=C["iron"])
        d.point((cx, cy), fill=C["iron_l"])
    # 斜撑
    d.line([(10, 52), (44, 24)], fill=C["wood_d"], width=3)
    d.line([(11, 51), (44, 24)], fill=C["wood_l"])
    # 高光 & 苔
    d.line([(7, 21), (45, 21)], fill=lighten(C["wood_l"], 0.25))
    d.line([(8, 15), (50, 19)], fill=lighten(C["wood_l"], 0.25))
    for mx, my in ((8, 53), (9, 54), (10, 53), (42, 53)):
        d.point((mx, my), fill=C["moss"])
    return outline(img, C["ink"], thresh=110)


def _prop_bones() -> Image.Image:
    w, h = 56, 42
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 阴影
    sh = layer(w, h)
    ImageDraw.Draw(sh).ellipse([6, 28, 50, 40], fill=rgba("#08060c", 130))
    img = comp(sh, img)
    d = ImageDraw.Draw(img)
    # 长骨两根
    for (x0, y0, x1, y1, col) in ((8, 32, 38, 22, "#d9cbae"), (12, 22, 42, 33, "#bfb197")):
        d.line([(x0, y0), (x1, y1)], fill=rgba(col), width=4)
        d.ellipse([x0 - 3, y0 - 3, x0 + 3, y0 + 3], fill=rgba(col))
        d.ellipse([x1 - 3, y1 - 3, x1 + 3, y1 + 3], fill=rgba(col))
        d.line([(x0, y0 - 1), (x1, y1 - 1)], fill=rgba(lighten(rgba(col), 0.35)))
    # 骷髅
    d.ellipse([26, 8, 48, 28], fill=rgba("#efe5cc"))
    d.rectangle([31, 22, 43, 32], fill=rgba("#e0d2b2"))
    d.line([(27, 16), (47, 16)], fill=rgba("#cdbb98"))
    d.ellipse([29, 15, 35, 22], fill=C["ink"])
    d.ellipse([39, 15, 45, 22], fill=C["ink"])
    d.point((31, 17), fill=rgba("#ff9a86"))
    d.point((41, 17), fill=rgba("#ff9a86"))
    d.polygon([(36, 22), (38, 22), (37, 25)], fill=C["ink"])
    for tx in (33, 36, 39, 42):
        d.line([(tx, 27), (tx, 31)], fill=C["ink"])
    return outline(img, C["ink"], thresh=110)


def _prop_mushroom() -> Image.Image:
    w, h = 56, 52
    img = new(w, h)
    d = ImageDraw.Draw(img)
    sh = layer(w, h)
    ImageDraw.Draw(sh).ellipse([6, 40, 52, 50], fill=rgba("#08060c", 130))
    img = comp(sh, img)
    d = ImageDraw.Draw(img)
    def shroom(cx, cy, r, hgt, cap, stem="#eadfc4"):
        d.rectangle([cx - max(2, r // 3), cy - hgt, cx + max(2, r // 3), cy], fill=rgba(stem))
        d.line([(cx + max(2, r // 3), cy - hgt), (cx + max(2, r // 3), cy)], fill=rgba(darken(rgba(stem), 0.25)))
        d.pieslice([cx - r, cy - hgt - r, cx + r, cy - hgt + r], 180, 360, fill=cap)
        d.line([(cx - r + 1, cy - hgt - r + 3), (cx - r + 3, cy - hgt - r + 1)], fill=rgba(lighten(cap, 0.55)))
        # 圆斑
        d.rectangle([cx - r // 2, cy - hgt - r // 2, cx - r // 2 + 2, cy - hgt - r // 2 + 2], fill=rgba("#fff0dc"))
        d.rectangle([cx + r // 3, cy - hgt - r // 2 + 1, cx + r // 3 + 2, cy - hgt - r // 2 + 3], fill=rgba("#fff0dc"))
        d.line([(cx - r + 2, cy - hgt), (cx + r - 2, cy - hgt)], fill=rgba(darken(cap, 0.45)))
    shroom(24, 44, 12, 13, rgba("#d24d40"))
    shroom(40, 46, 8, 9, rgba("#b8403c"))
    shroom(13, 47, 6, 6, rgba("#e06b4d"))
    for gx in (6, 10, 48, 51):
        d.line([(gx, 46), (gx - 2, 39)], fill=C["moss"])
        d.line([(gx + 1, 46), (gx + 3, 40)], fill=C["moss_l"])
    return outline(img, C["ink"], thresh=110)


def _prop_root() -> Image.Image:
    w, h = 60, 46
    img = new(w, h)
    d = ImageDraw.Draw(img)
    sh = layer(w, h)
    ImageDraw.Draw(sh).ellipse([4, 32, 56, 44], fill=rgba("#08060c", 130))
    img = comp(sh, img)
    d = ImageDraw.Draw(img)
    # 盘曲树根
    for (pts, wd, col) in (
        ([(8, 40), (18, 34), (26, 28), (36, 30), (46, 38)], 5, "#5b3c2e"),
        ([(14, 42), (24, 36), (30, 26), (40, 22), (52, 26)], 4, "#714a33"),
        ([(20, 42), (28, 38), (38, 34), (50, 40)], 3, "#4a3028"),
    ):
        d.line(pts, fill=rgba(col), width=wd)
        d.line([(x, y - wd // 2 + 1) for x, y in pts], fill=rgba(lighten(rgba(col), 0.28)), width=1)
    # 小叶芽
    for (lx, ly) in ((30, 22), (44, 20), (18, 30)):
        d.ellipse([lx - 3, ly - 2, lx + 3, ly + 2], fill=C["moss"])
        d.point((lx - 1, ly - 1), fill=C["moss_l"])
    return outline(img, C["ink"], thresh=110)


def _torch_frame(i: int) -> Image.Image:
    """壁灯：36×50；下方为铁支架，上方为 4 帧火苗。i=0..3。"""
    w, h = 36, 54
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 墙板
    d.rectangle([11, 26, 24, 44], fill=C["iron"])
    d.rectangle([12, 27, 23, 30], fill=C["iron_l"])
    d.line([(11, 26), (11, 44)], fill=C["iron_l"])
    d.line([(24, 26), (24, 44)], fill=rgba("#1f1a26"))
    for py in (30, 37, 43):
        d.point((14, py), fill=rgba("#a7a0ae"))
        d.point((21, py), fill=rgba("#a7a0ae"))
    # 灯托（碗形）
    d.polygon([(7, 26), (28, 26), (24, 34), (11, 34)], fill=rgba("#4a4352"))
    d.line([(7, 26), (28, 26)], fill=C["iron_l"])
    d.line([(11, 34), (24, 34)], fill=C["ink"])
    # 火苗（帧变化）
    sway = [0, 1, 0, -1][i]
    tall = [0, 1, -1, 0][i]
    # 外焰
    outer = [(18 - 8 + sway, 26), (18 + 8 + sway, 26), (18 + 6 - sway // 2, 17), (18 + 3 + sway * 2, 26 - 13 - tall * 2),
             (18, 26 - 20 - tall * 2), (18 - 4 + sway, 15), (18 - 7, 22)]
    d.polygon(outer, fill=C["torch"])
    # 中焰
    mid = [(14, 26), (22, 26), (21, 17), (19 + sway, 11 - tall), (18 + sway, 6 - tall * 2), (16, 14), (14 + sway, 20)]
    d.polygon(mid, fill=C["torch_y"])
    # 内焰
    d.polygon([(16, 26), (20, 26), (20, 18), (18 + sway // 2, 12 - tall), (16, 18)], fill=C["torch_w"])
    # 火星
    if i in (1, 3):
        d.point((24 + sway, 5 - i), fill=C["torch_y"])
        d.point((12 - sway, 9 - i), fill=C["torch"])
    img = outline(img, C["ink"], thresh=140)
    return img


def _fg_vine(i: int) -> Image.Image:
    """顶部垂藤前景（36×84），压在角色上沿制造纵深。"""
    rng = random.Random(900 + i)
    w, h = 40, 86
    img = new(w, h)
    d = ImageDraw.Draw(img)
    pts = [(20, 0)]
    x = 20.0
    for y in range(4, 74 - i * 10, 6):
        x += rng.uniform(-4.5, 4.5)
        x = max(6, min(w - 6, x))
        pts.append((x, y))
    d.line(pts, fill=rgba("#1e3324"), width=4)
    d.line([(px - 1, py) for px, py in pts], fill=rgba("#3d6a3d"), width=1)
    for k, (px, py) in enumerate(pts[1:]):
        side = -1 if k % 2 == 0 else 1
        lx, ly = px + side * 5, py + 1
        d.ellipse([lx - 4, ly - 3, lx + 4, ly + 2], fill=rgba("#2c5434"))
        d.ellipse([lx - 3, ly - 2, lx + 1, ly], fill=rgba("#4f8a45"))
        d.point((lx - 2, ly - 2), fill=rgba("#8bc45a"))
    return outline(img, rgba("#0d0b14"), thresh=96)


def _cobweb() -> Image.Image:
    s = 72
    img = new(s, s)
    d = ImageDraw.Draw(img)
    col = rgba("#cfd8ea", 96)
    col2 = rgba("#eef3ff", 130)
    cx, cy = 0, 0  # 左上角
    for ang in (10, 32, 55, 78):
        a = math.radians(ang)
        d.line([(cx, cy), (cx + math.cos(a) * 68, cy + math.sin(a) * 68)], fill=col)
    for r in (16, 30, 44, 58):
        pts = []
        for ang in (10, 32, 55, 78):
            a = math.radians(ang)
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
        d.line(pts, fill=col2 if r in (30, 58) else col)
    # 吊丝
    d.line([(40, 0), (46, 26), (44, 40)], fill=col)
    d.point((44, 44), fill=rgba("#eef3ff", 170))
    return img


def generate() -> dict:
    stat = {"floor": 0, "decal": 0, "wall": 0, "door": 0, "prop": 0}
    # 地砖 8 变体
    for v in range(8):
        register(f"tile_floor_{v}", make_floor_tile(v), d=1, subdir="env")
        stat["floor"] += 1
    # 贴花
    for v in range(2):
        register(f"decal_puddle_{v}", make_puddle(v), subdir="env")
        register(f"decal_moss_{v}", make_moss(v), subdir="env")
        register(f"decal_crack_{v}", make_crack(v), subdir="env")
        register(f"decal_rubble_{v}", make_rubble(v), subdir="env")
        stat["decal"] += 4
    register("decal_bones_0", make_bone_decal(), subdir="env")
    register("decal_mushroom_0", make_mushroom_decal(), subdir="env")
    register("decal_grate_0", make_grate(), subdir="env")
    stat["decal"] += 3
    # 墙体套件
    for v in range(6):
        register(f"tile_wall_{v}", _brick_wall(v), subdir="env")
    register("trim_top", _trim_top(), subdir="env")
    register("trim_bottom", _trim_bottom(), subdir="env")
    register("trim_left", _trim_side(True), subdir="env")
    register("trim_right", _trim_side(False), subdir="env")
    for k in ("tl", "tr", "bl", "br"):
        register(f"corner_{k}", _corner(k), subdir="env")
    register("cobweb", _cobweb(), subdir="env")
    stat["wall"] = 6 + 4 + 4 + 1
    # 门洞 4 向 × 2 状态
    doors = {
        "n": (_door_n(False), _door_n(True)),
        "s": (_door_s(False), _door_s(True)),
        "w": (_door_side(True, False), _door_side(True, True)),
        "e": (_door_side(False, False), _door_side(False, True)),
    }
    for dirname, (op, lock) in doors.items():
        register(f"doorway_{dirname}_open", op, subdir="env")
        register(f"doorway_{dirname}_locked", lock, subdir="env")
        stat["door"] += 2
    # 道具与装饰
    register("prop_crate", _prop_crate(), subdir="env")
    register("prop_bones", _prop_bones(), subdir="env")
    register("prop_mushroom", _prop_mushroom(), subdir="env")
    register("prop_root", _prop_root(), subdir="env")
    for i in range(4):
        register(f"torch_{i}", _torch_frame(i), subdir="env")
        register(f"fg_vine_{i}", _fg_vine(i), subdir="env")
    stat["prop"] = 4 + 8
    return stat
