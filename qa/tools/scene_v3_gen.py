#!/usr/bin/env python3
"""精修像素场景 v3（B 选项：精修像素 + 现代 2.5D 光影）资产生成器。

结构（Q2-A / Q3-A / Q4-A）：大块错缝冷色石板 + 厚石砌墙（墙顶压石/墙面/墙脚投影）+ 粗凿转角石墩
+ 少量破败（裂纹/缺口/苔藓/垂藤）+ 烘焙暖橙火光与冷色暗部（像素抖动光带）。
输出：game/assets/scene_v3/<variant>/shell_<cols>x<rows>.png（1 美术像素 = 1 逻辑像素）
      game/assets/scene_v3/<variant>/door_<dir>_<open|locked>.png
用法：
    python qa/tools/scene_v3_gen.py all          # a/b/c 三套变体的 17x11 对比底图 + 门洞
    python qa/tools/scene_v3_gen.py a all_sizes  # 指定变体生成全部 9 种房间尺寸
依赖：Pillow + numpy；确定性种子。
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game" / "assets" / "scene_v3"
V2_ENV = ROOT / "game" / "assets" / "art_v2" / "env"
ROOM_SIZES = [(15, 9), (15, 11), (15, 13), (17, 9), (17, 11), (17, 13), (19, 9), (19, 11), (19, 13)]


def hx(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def shift(col, dv):
    return tuple(max(0, min(255, int(col[i]) + dv)) for i in range(3))


VARIANTS = {
    "a": {
        "name": "冷岩火光",
        "grout": "#141a27", "deep": "#0d1220",
        "floor": ["#4a5568", "#434e63", "#515c70", "#3f4a5f", "#4d586c"],
        "floor_dark": "#28303f", "floor_hi": "#7f8da8",
        "wall": ["#3f4a61", "#39445a", "#46526a", "#333d52"],
        "wall_hi": "#7685a6", "wall_dark": "#1d2536", "wall_deep": "#111726",
        "cap": ["#6d7a96", "#7684a0", "#64718c"], "cap_hi": "#9fadc8", "cap_dark": "#3a455c",
        "corner": "#4a5670", "corner_hi": "#8494b2", "corner_dark": "#222b3e",
        "moss": ["#2f4f40", "#416a52", "#5f8f66", "#8fc27a"],
        "water": ["#123a4a", "#1f5a70", "#3f8ba0", "#b7f0f4"],
        "glow": ((255, 150, 70), (255, 208, 130)), "glow_k": 0.62, "ambient": ((120, 150, 200), 0.05),
    },
    "b": {
        "name": "暖褐地窖",
        "grout": "#1a1218", "deep": "#120c12",
        "floor": ["#5e4a3c", "#554236", "#685342", "#4f3d32", "#615043"],
        "floor_dark": "#2f2422", "floor_hi": "#a08670",
        "wall": ["#4a3a42", "#44343c", "#523f48", "#3e3038"],
        "wall_hi": "#8a7078", "wall_dark": "#231a20", "wall_deep": "#150f14",
        "cap": ["#7a6068", "#856a70", "#705860"], "cap_hi": "#b59490", "cap_dark": "#44333c",
        "corner": "#5c4850", "corner_hi": "#a08280", "corner_dark": "#2a1e24",
        "moss": ["#3a4a2a", "#52663a", "#74884a", "#a8b868"],
        "water": ["#183a3c", "#28605c", "#4a948a", "#b4e8d8"],
        "glow": ((255, 142, 58), (255, 196, 108)), "glow_k": 0.68, "ambient": ((255, 160, 90), 0.06),
    },
    "c": {
        "name": "青苔遗迹",
        "grout": "#0f191b", "deep": "#0a1214",
        "floor": ["#3f5458", "#37494f", "#48605f", "#33464a", "#43585a"],
        "floor_dark": "#1f2e31", "floor_hi": "#7fa6a2",
        "wall": ["#33474a", "#2d3f42", "#3b5154", "#283a3d"],
        "wall_hi": "#6e9896", "wall_dark": "#162427", "wall_deep": "#0c1719",
        "cap": ["#5f7d7e", "#69888a", "#567273"], "cap_hi": "#96c0bc", "cap_dark": "#2f4849",
        "corner": "#40595b", "corner_hi": "#7ba8a4", "corner_dark": "#1a2c2e",
        "moss": ["#2c4d38", "#3f6a4a", "#5d8f5e", "#97cc78"],
        "water": ["#103a40", "#1f626a", "#3f9298", "#b4f2ee"],
        "glow": ((255, 146, 72), (255, 204, 128)), "glow_k": 0.56, "ambient": ((110, 200, 190), 0.07),
    },
}


def load_env(name):
    p = V2_ENV / f"{name}.png"
    return Image.open(p).convert("RGBA") if p.exists() else None


def put_moss(img: Image.Image, rng, cx, cy, r, pal, dense=1.0):
    """像素苔藓：不规则 1–3px 簇，三色阶。"""
    px = img.load()
    n = int(18 * dense)
    for _ in range(n):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0, r)
        x = int(cx + math.cos(a) * rr * 1.5)
        y = int(cy + math.sin(a) * rr * 0.7)
        for dx, dy, col in ((0, 0, pal["moss"][1]), (1, 0, pal["moss"][0]), (0, 1, pal["moss"][0]), (-1, 0, pal["moss"][2] if rng.random() < 0.4 else pal["moss"][1])):
            xx, yy = x + dx, y + dy
            if 0 <= xx < img.width and 0 <= yy < img.height:
                px[xx, yy] = hx(col)
    for _ in range(int(5 * dense)):
        x = int(cx + rng.uniform(-r, r))
        y = int(cy + rng.uniform(-r * 0.5, r * 0.5))
        if 0 <= x < img.width and 0 <= y < img.height:
            px[x, y] = hx(pal["moss"][3])


def draw_crack(d: ImageDraw.ImageDraw, rng, x, y, ln, dark, lite):
    pts = [(x, y)]
    ang = rng.uniform(0, math.tau)
    for _ in range(max(3, ln // 7)):
        ang += rng.uniform(-0.7, 0.7)
        x += math.cos(ang) * rng.uniform(4, 8)
        y += math.sin(ang) * rng.uniform(3, 7)
        pts.append((int(x), int(y)))
    d.line(pts, fill=dark, width=1)
    d.line([(px + 1, py + 1) for px, py in pts[: len(pts) // 2 + 1]], fill=lite, width=1)


def paint_shell(cols: int, rows: int, variant: str) -> Image.Image:
    pal = VARIANTS[variant]
    grout = hx(pal["grout"])
    ink = hx(pal["deep"])
    WL, HL = cols * 48, rows * 48
    FX0, FY0, FX1, FY1 = 48, 48, WL - 48, HL - 48
    rng = random.Random(9000 + (ord(variant) - 96) * 131 + cols * 37 + rows * 53)
    img = Image.new("RGB", (WL, HL), grout)
    d = ImageDraw.Draw(img)
    px = img.load()
    decay = {"a": 0.55, "b": 0.55, "c": 1.35}[variant]

    # ============================================================ 地面：大块错缝石板
    fh = FY1 - FY0
    nrows = max(3, int(round(fh / 56.0)))
    raw = [rng.uniform(0.8, 1.2) for _ in range(nrows)]
    tot = sum(raw)
    row_h = [r * fh / tot for r in raw]
    y = float(FY0)
    for ri, rh in enumerate(row_h):
        x = float(FX0 - (ri % 2) * 44 - rng.randint(0, 18))
        y0, y1 = int(round(y)), int(round(y + rh))
        while x < FX1:
            w = rng.uniform(76, 148)
            x0, x1 = max(FX0, int(round(x + 2))), min(FX1, int(round(x + w - 2)))
            if x1 - x0 > 30:
                seam = rng.choice((2, 2, 3))
                a0, a1, b0, b1 = x0 + seam // 2, x1 - seam // 2, y0 + seam // 2, y1 - seam // 2
                base = hx(pal["floor"][rng.randrange(len(pal["floor"]))])
                base = shift(base, rng.randint(-5, 6))
                dark = mix(base, hx(pal["floor_dark"]), 0.62)
                lite = mix(base, hx(pal["floor_hi"]), 0.46)
                j = 1
                pts = [(a0 + rng.randint(-j, j), b0 + rng.randint(-j, j)), (a1 + rng.randint(-j, j), b0 + rng.randint(-j, j)),
                       (a1 + rng.randint(-j, j), b1 + rng.randint(-j, j)), (a0 + rng.randint(-j, j), b1 + rng.randint(-j, j))]
                d.polygon(pts, fill=base)
                # 右下内阴影（2px + 抖动第二层）
                d.line([(a0 + 2, b1 - 1), (a1 - 1, b1 - 1)], fill=dark)
                d.line([(a1 - 1, b0 + 2), (a1 - 1, b1 - 1)], fill=dark)
                for xx in range(a0 + 3, a1 - 2, 2):
                    if rng.random() < 0.6:
                        px[xx, b1 - 2] = dark
                for yy in range(b0 + 3, b1 - 2, 2):
                    if rng.random() < 0.6:
                        px[a1 - 2, yy] = dark
                # 左上受光（只给约 55% 石板，1px）
                if rng.random() < 0.55:
                    d.line([(a0 + 1, b1 - 3), (a0 + 1, b0 + 1), (a1 - 3, b0 + 1)], fill=lite)
                # 表面斑驳
                for _ in range(rng.randint(5, 11)):
                    sx, sy = rng.randint(a0 + 4, max(a0 + 5, a1 - 5)), rng.randint(b0 + 4, max(b0 + 5, b1 - 5))
                    c2 = shift(base, rng.choice((-14, -10, -8, 8, 11, 14)))
                    px[sx, sy] = c2
                    if rng.random() < 0.35 and sx + 1 < a1 - 2:
                        px[sx + 1, sy] = c2
                # 裂纹
                if rng.random() < 0.26 * (1.4 if variant == "c" else 1.0):
                    draw_crack(d, rng, rng.randint(a0 + 10, max(a0 + 11, a1 - 20)), rng.randint(b0 + 8, max(b0 + 9, b1 - 12)), rng.randint(16, 30), mix(ink, base, 0.18), lite)
                # 缺角
                if rng.random() < 0.32 * decay:
                    cx0, cy0 = rng.choice(((a0, b0), (a1, b0), (a1, b1), (a0, b1)))
                    sx = 1 if cx0 == a0 else -1
                    sy = 1 if cy0 == b0 else -1
                    k = rng.randint(2, 4)
                    d.polygon([(cx0, cy0), (cx0 + sx * k, cy0), (cx0, cy0 + sy * k)], fill=grout)
            x += w
        y += rh

    # ---- 地面贴花（复用 art_v2 像素贴花/道具；避开中心 92px 与门位）
    cx, cy = WL / 2.0, HL / 2.0
    placed = []

    def ok(px_, py_, r, safe=92):
        if math.hypot(px_ - cx, py_ - cy) < safe:
            return False
        # 门口区域留空
        if abs(px_ - cx) < 46 and (py_ < FY0 + 40 or py_ > FY1 - 44):
            return False
        if abs(py_ - cy) < 46 and (px_ < FX0 + 40 or px_ > FX1 - 44):
            return False
        return all(math.hypot(px_ - ox, py_ - oy) > r + orr for ox, oy, orr in placed)

    def stamp(name, px_, py_, r, safe=92):
        src = load_env(name)
        if src is None:
            return False
        img.paste(src, (int(px_ - src.width / 2), int(py_ - src.height / 2)), src)
        placed.append((px_, py_, r))
        return True

    def place(names, count, margin=26, r=28, safe=92):
        for _ in range(count):
            for _try in range(40):
                px_ = rng.uniform(FX0 + margin, FX1 - margin)
                py_ = rng.uniform(FY0 + margin, FY1 - margin)
                if ok(px_, py_, r, safe):
                    stamp(rng.choice(names) if isinstance(names, list) else names, px_, py_, r, safe)
                    break

    place(["decal_crack_0", "decal_crack_1"], 3, margin=20, r=24, safe=80)
    place(["decal_puddle_0", "decal_puddle_1"], 3 if variant == "c" else 2, margin=40, r=46, safe=100)
    place(["decal_moss_0", "decal_moss_1"], 5 if variant == "c" else 3, margin=26, r=30, safe=86)
    place(["decal_rubble_0", "decal_rubble_1"], 2, margin=26, r=22, safe=76)
    place("decal_bones_0", 1, margin=36, r=34, safe=104)
    place("decal_mushroom_0", 1, margin=20, r=22, safe=108)
    place("decal_grate_0", 1, margin=12, r=26, safe=70)

    # ============================================================ 墙体：厚石砌墙 + 粗凿转角
    def wall_block(x0, y0, x1, y1, base, hi_k=0.42, lo_k=0.55, cracks_p=0.12):
        dark = mix(base, hx(pal["wall_dark"]), lo_k)
        lite = mix(base, hx(pal["wall_hi"]), hi_k)
        d.rectangle([x0, y0, x1, y1], fill=base)
        d.line([(x0, y0), (x1, y0)], fill=lite)
        d.line([(x0, y0), (x0, y1)], fill=mix(base, lite, 0.55))
        d.line([(x0 + 1, y1), (x1, y1)], fill=dark)
        d.line([(x1, y0 + 1), (x1, y1)], fill=dark)
        if y1 - y0 >= 6:
            d.line([(x0 + 2, y1 - 1), (x1 - 1, y1 - 1)], fill=dark)
        for _ in range(max(2, (x1 - x0) * (y1 - y0) // 90)):
            sx, sy = rng.randint(x0 + 2, max(x0 + 2, x1 - 2)), rng.randint(y0 + 2, max(y0 + 2, y1 - 2))
            px[sx, sy] = shift(base, rng.choice((-12, -8, 7, 10)))
        if rng.random() < cracks_p * decay:
            draw_crack(d, rng, rng.randint(x0 + 4, max(x0 + 5, x1 - 10)), rng.randint(y0 + 2, max(y0 + 3, y1 - 4)), rng.randint(8, 16), mix(ink, base, 0.15), lite)

    # ---- 顶墙：墙顶压石(0..10) + 墙面(11..39) + 墙脚阴影(40..48)
    d.rectangle([0, 0, WL - 1, 10], fill=hx(pal["cap"][0]))
    d.line([(0, 0), (WL, 0)], fill=ink)
    d.line([(0, 1), (WL, 1)], fill=hx(pal["cap_hi"]))
    d.line([(0, 2), (WL, 2)], fill=mix(hx(pal["cap"][0]), hx(pal["cap_hi"]), 0.5))
    d.rectangle([0, 3, WL - 1, 8], fill=hx(pal["cap"][1]))
    d.line([(0, 9), (WL, 9)], fill=hx(pal["cap_dark"]))
    d.line([(0, 10), (WL, 10)], fill=ink)
    x = rng.randint(20, 56)
    while x < WL:
        d.line([(x, 1), (x, 9)], fill=hx(pal["cap_dark"]))
        d.point((x + 1, 2), fill=hx(pal["cap_hi"]))
        for _ in range(4):
            sx, sy = rng.randint(max(0, x - 30), min(WL - 1, x - 3)), rng.randint(3, 8)
            px[sx, sy] = shift(hx(pal["cap"][1]), rng.choice((-14, -8, 8, 12)))
        x += rng.randint(42, 78)
    # 墙面大块石（一皮 29px 高）
    x = -rng.randint(0, 26)
    while x < WL:
        w = rng.randint(38, 86)
        xa, xb = max(0, x + 1), min(WL - 1, x + w - 1)
        if xb - xa > 12:
            base = shift(hx(pal["wall"][rng.randrange(len(pal["wall"]))]), rng.randint(-4, 4))
            wall_block(xa, 11, xb, 39, base, hi_k=0.34, lo_k=0.55, cracks_p=0.18)
            # 偶尔缺角（破败）
            if rng.random() < 0.16 * decay:
                k = rng.randint(3, 6)
                if rng.random() < 0.5:
                    d.polygon([(xa, 11), (xa + k, 11), (xa, 11 + k)], fill=ink)
                else:
                    d.polygon([(xb, 39), (xb - k, 39), (xb, 39 - k)], fill=ink)
        x += w
    # 墙脚线脚与投影（40..48）
    d.rectangle([0, 40, WL - 1, 48], fill=mix(hx(pal["wall"][0]), hx(pal["wall_dark"]), 0.45))
    d.line([(0, 40), (WL, 40)], fill=mix(hx(pal["wall"][0]), hx(pal["wall_hi"]), 0.30))
    d.line([(0, 41), (WL, 41)], fill=mix(hx(pal["wall"][0]), hx(pal["wall_dark"]), 0.1))
    d.line([(0, 46), (WL, 46)], fill=ink)
    d.line([(0, 47), (WL, 47)], fill=ink)
    x = rng.randint(10, 40)
    while x < WL:
        d.line([(x, 42), (x, 47)], fill=ink)
        x += rng.randint(40, 70)

    # ---- 左右侧墙：大石块 + 内侧受光切面 + 外侧暗边
    for side in (0, 1):
        wx0, wx1 = (0, FX0) if side == 0 else (FX1, WL)
        d.rectangle([wx0, FY0, wx1 - 1, FY1 - 1], fill=ink)
        yy = FY0
        while yy < FY1:
            h = rng.randint(32, 50)
            ya, yb = yy + 1, min(FY1 - 1, yy + h - 1)
            if yb - ya > 10:
                base = shift(hx(pal["wall"][rng.randrange(len(pal["wall"]))]), rng.randint(-4, 4))
                wall_block(wx0 + 1, ya, wx1 - 2, yb, base, hi_k=0.30, lo_k=0.55, cracks_p=0.18)
                # 内侧受光切面（朝室内一侧）
                for k in range(5):
                    xx = (wx1 - 3 - k) if side == 0 else (wx0 + 1 + k)
                    col = mix(base, hx(pal["wall_hi"]), 0.55 - k * 0.11)
                    d.line([(xx, ya + 1), (xx, yb - 1)], fill=col)
                # 外侧暗边
                for k in range(3):
                    xx = (wx0 + 1 + k) if side == 0 else (wx1 - 2 - k)
                    d.line([(xx, ya + 1), (xx, yb - 1)], fill=mix(base, hx(pal["wall_deep"]), 0.55 - k * 0.15))
            yy += h
        # 墙脚与地面交界：最内侧 1px 深缝
        ex = (wx1 - 1) if side == 0 else wx0
        d.line([(ex, FY0), (ex, FY1)], fill=ink)
        # 侧墙苔藓
        for _ in range(int(5 * decay)):
            mx = rng.choice([rng.randint(wx0 + 3, wx0 + 14), rng.randint(wx1 - 14, wx1 - 3)])
            my = rng.randint(FY0 + 20, FY1 - 20)
            put_moss(img, rng, mx, my, 5, pal, 0.7)

    # ---- 底墙：压顶石亮面(上 24px) + 正面(下 24px)
    d.rectangle([0, FY1, WL - 1, HL - 1], fill=hx(pal["cap_dark"]))
    x = -rng.randint(0, 24)
    while x < WL:
        w = rng.randint(44, 80)
        xa, xb = max(0, x + 1), min(WL - 1, x + w - 1)
        if xb - xa > 12:
            base = shift(hx(pal["cap"][rng.randrange(len(pal["cap"]))]), rng.randint(-4, 4))
            d.rectangle([xa, FY1, xb, FY1 + 23], fill=base)
            d.line([(xa, FY1), (xb, FY1)], fill=ink)
            d.line([(xa, FY1 + 1), (xb, FY1 + 1)], fill=hx(pal["cap_hi"]))
            d.line([(xa, FY1 + 2), (xb, FY1 + 2)], fill=mix(base, hx(pal["cap_hi"]), 0.5))
            d.line([(xa, FY1 + 23), (xb, FY1 + 23)], fill=ink)
            d.line([(xa, FY1 + 22), (xb, FY1 + 22)], fill=hx(pal["cap_dark"]))
            for _ in range(5):
                sx, sy = rng.randint(xa + 2, max(xa + 2, xb - 2)), rng.randint(FY1 + 4, FY1 + 20)
                px[sx, sy] = shift(base, rng.choice((-12, -8, 8, 12)))
            if rng.random() < 0.3 * decay:
                k = rng.randint(2, 4)
                d.polygon([(xa, FY1 + 1), (xa + k, FY1 + 1), (xa, FY1 + 1 + k)], fill=ink)
        x += w
    # 底墙正面（较暗）
    x = -rng.randint(0, 30)
    while x < WL:
        w = rng.randint(38, 78)
        xa, xb = max(0, x + 1), min(WL - 1, x + w - 1)
        if xb - xa > 12 and FY1 + 24 < HL - 1:
            base = mix(hx(pal["wall"][rng.randrange(len(pal["wall"]))]), hx(pal["wall_deep"]), 0.25)
            d.rectangle([xa, FY1 + 24, xb, HL - 1], fill=base)
            d.line([(xa, FY1 + 24), (xb, FY1 + 24)], fill=mix(base, hx(pal["wall_hi"]), 0.35))
            d.line([(xa, FY1 + 24), (xa, HL - 1)], fill=mix(base, hx(pal["wall_hi"]), 0.18))
        x += w

    # ---- 四角粗凿转角石墩（无花纹，三面倒角 + 缺口 + 苔藓）
    for (cx0, cy0) in ((0, 0), (FX1, 0), (0, FY1), (FX1, FY1)):
        cx1, cy1 = cx0 + 47, cy0 + 47
        mid, hi, dk = hx(pal["corner"]), hx(pal["corner_hi"]), hx(pal["corner_dark"])
        d.rectangle([cx0, cy0, cx1, cy1], fill=mid)
        # 外轮廓深缝
        d.rectangle([cx0, cy0, cx1, cy1], outline=ink)
        # 顶面亮边（12px）
        d.polygon([(cx0 + 1, cy0 + 1), (cx1 - 1, cy0 + 1), (cx1 - 9, cy0 + 12), (cx0 + 9, cy0 + 12)], fill=mix(mid, hi, 0.45))
        d.line([(cx0 + 2, cy0 + 2), (cx1 - 2, cy0 + 2)], fill=hi)
        d.line([(cx0 + 2, cy0 + 3), (cx1 - 2, cy0 + 3)], fill=mix(mid, hi, 0.6))
        # 左侧亮面 / 右侧暗面
        d.polygon([(cx0 + 1, cy0 + 12), (cx0 + 9, cy0 + 12), (cx0 + 9, cy1 - 9), (cx0 + 1, cy1 - 1)], fill=mix(mid, hi, 0.25))
        d.line([(cx0 + 2, cy0 + 14), (cx0 + 2, cy1 - 4)], fill=mix(mid, hi, 0.55))
        d.polygon([(cx1 - 9, cy0 + 12), (cx1 - 1, cy0 + 1), (cx1 - 1, cy1 - 1), (cx1 - 9, cy1 - 9)], fill=mix(mid, dk, 0.45))
        # 底面暗边
        d.polygon([(cx0 + 9, cy1 - 9), (cx1 - 9, cy1 - 9), (cx1 - 1, cy1 - 1), (cx0 + 1, cy1 - 1)], fill=mix(mid, dk, 0.62))
        d.line([(cx0 + 10, cy1 - 8), (cx1 - 10, cy1 - 8)], fill=mix(mid, hi, 0.28))
        # 内凹面（倒角）
        d.rectangle([cx0 + 9, cy0 + 12, cx1 - 9, cy1 - 9], outline=mix(mid, dk, 0.55))
        d.line([(cx0 + 10, cy0 + 13), (cx1 - 10, cy0 + 13)], fill=mix(mid, dk, 0.6))
        d.line([(cx0 + 10, cy0 + 13), (cx0 + 10, cy1 - 10)], fill=mix(mid, dk, 0.5))
        for _ in range(6):
            sx, sy = rng.randint(cx0 + 12, cx1 - 12), rng.randint(cy0 + 15, cy1 - 12)
            px[sx, sy] = shift(mid, rng.choice((-12, -8, 8, 12)))
        # 缺口与裂纹
        if rng.random() < 0.6 * decay:
            k = rng.randint(3, 6)
            corner = rng.choice(("tl", "tr", "bl", "br"))
            if corner == "tl":
                d.polygon([(cx0 + 1, cy0 + 1), (cx0 + 1 + k * 2, cy0 + 1), (cx0 + 1, cy0 + 1 + k * 2)], fill=ink)
            elif corner == "tr":
                d.polygon([(cx1 - 1, cy0 + 1), (cx1 - 1 - k * 2, cy0 + 1), (cx1 - 1, cy0 + 1 + k * 2)], fill=ink)
            elif corner == "bl":
                d.polygon([(cx0 + 1, cy1 - 1), (cx0 + 1 + k * 2, cy1 - 1), (cx0 + 1, cy1 - 1 - k * 2)], fill=ink)
            else:
                d.polygon([(cx1 - 1, cy1 - 1), (cx1 - 1 - k * 2, cy1 - 1), (cx1 - 1, cy1 - 1 - k * 2)], fill=ink)
        draw_crack(d, rng, cx0 + rng.randint(14, 30), cy0 + rng.randint(14, 26), rng.randint(12, 22), mix(ink, mid, 0.2), hi)
        put_moss(img, rng, cx0 + rng.choice((6, 40)), cy1 - rng.randint(5, 12), 6, pal, 0.8 * decay)

    # ---- 墙面垂藤与青苔（破败感）
    for _ in range(int((5 if variant == "c" else 3) * (0.9 if variant != "c" else 1.2))):
        vx = rng.randint(70, WL - 70)
        if abs(vx - cx) < 60:
            continue
        vlen = rng.randint(14, 30) + (10 if variant == "c" else 0)
        xx = vx
        for k in range(vlen):
            yy = 11 + k
            xx += rng.choice((-1, 0, 0, 1))
            if 0 <= xx < WL:
                px[xx, yy] = hx(pal["moss"][0])
                if k % 4 == 0:
                    px[min(WL - 1, xx + 1), yy] = hx(pal["moss"][1])
                    px[max(0, xx - 1), yy + 1] = hx(pal["moss"][1])
                    px[min(WL - 1, xx + 2), yy + 1] = hx(pal["moss"][2])
                    px[max(0, xx - 2), yy + 2] = hx(pal["moss"][2])
    for _ in range(int(7 * decay)):
        mx = rng.randint(20, WL - 20)
        my = rng.choice((41, 42, 43, FY0 - 1))
        put_moss(img, rng, mx, my, rng.randint(4, 9), pal, 0.8)
    # 墙脚碎石
    for _ in range(int(5 * decay)):
        sx, sy = rng.randint(FX0 + 8, FX1 - 8), rng.choice((FY0 + 2, FY1 - 5))
        col = shift(hx(pal["floor"][1]), rng.randint(-10, 12))
        d.rectangle([sx, sy, sx + rng.randint(1, 3), sy + 1], fill=col)
        px[sx, sy + 2] = ink

    # ============================================================ 烘焙光照（像素抖动光带 + AO + 暗角）
    arr = np.array(img, dtype=np.float32)
    ys, xs = np.mgrid[0:HL, 0:WL].astype(np.float32)
    # Bayer 4×4 抖动矩阵
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0 - 0.5
    bmat = np.tile(bayer, (HL // 4 + 1, WL // 4 + 1))[:HL, :WL]

    def pool(gx, gy, sigma):
        return np.exp(-(((xs - gx) ** 2 + (ys - gy) ** 2) / (2.0 * sigma * sigma)))

    go, gi = pal["glow"]
    g_all = np.zeros((HL, WL), dtype=np.float32)
    for tx in (WL * 0.25, WL * 0.75):
        g1 = pool(tx, 42, 74.0) * 0.80 + pool(tx, 42, 34.0) * 0.55
        g_all = np.maximum(g_all, g1)
        # 墙上火把附近更亮
        g_all = np.maximum(g_all, pool(tx, 36, 18.0) * 0.95)
    # 量化 + 抖动（6 级像素光带）
    levels = 7
    q = np.clip(np.floor((g_all * 0.92 + bmat * 0.16) * levels) / levels, 0.0, 1.0)
    warm = np.array(go, dtype=np.float32)
    warm_hi = np.array(gi, dtype=np.float32)
    k = pal["glow_k"]
    for i in range(3):
        arr[..., i] += (warm[i] * 0.52 + warm_hi[i] * 0.22) * q * k
    # 中央冷/暖环境补光（抖动）
    amb, amb_k = pal["ambient"]
    g_amb = pool(WL * 0.5, HL * 0.52, max(WL, HL) * 0.42) * amb_k
    qa = np.clip(np.floor((g_amb + bmat * 0.08) * 8) / 8, 0.0, 1.0)
    for i in range(3):
        arr[..., i] += amb[i] * qa * 0.55
    # 暗部冷色倾向 + 暗角
    cool = np.clip(1.0 - g_all, 0.0, 1.0)
    arr[..., 0] *= 1.0 - 0.16 * cool
    arr[..., 1] *= 1.0 - 0.10 * cool
    arr[..., 2] *= 1.0 + 0.04 * cool
    vd = ((xs - WL / 2) / (WL * 0.62)) ** 2 + ((ys - HL / 2) / (HL * 0.66)) ** 2
    vig = 1.0 - np.clip((vd - 0.34) / 0.9, 0.0, 1.0) * 0.42
    arr *= vig[..., None]
    # 地板内沿 AO（贴墙 6px 接触阴影，抖动）
    inside = (xs >= FX0) & (xs < FX1) & (ys >= FY0) & (ys < FY1)
    dist = np.minimum(np.minimum(xs - FX0, FX1 - 1 - xs), np.minimum(ys - FY0, FY1 - 1 - ys))
    ao = 1.0 - np.clip((7.0 - dist) / 7.0, 0.0, 1.0) * 0.44
    ao = np.floor((ao + bmat * 0.10) * 12) / 12
    arr *= np.where(inside, ao, 1.0)[..., None]
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


# ============================================================ 门洞（像素，96×96，按变体配色）

def paint_door(dir_: str, locked: bool, variant: str) -> Image.Image:
    pal = VARIANTS[variant]
    ink = hx(pal["deep"])
    stone = hx(pal["wall"][1])
    stone_l = mix(stone, hx(pal["wall_hi"]), 0.42)
    stone_d = mix(stone, hx(pal["wall_dark"]), 0.45)
    cap = hx(pal["cap"][0])
    cap_hi = hx(pal["cap_hi"])
    rng = random.Random(77 + (ord(variant) - 96) * 13 + (7 if locked else 0))
    W = 96
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def bars_v(x0, x1, y0, y1):
        for x in range(x0 + 3, x1 - 1, 8):
            d.rectangle([x, y0, x + 2, y1], fill=hx("#3b3648"))
            d.line([(x, y0), (x, y1)], fill=hx("#77718c"))
        ym = (y0 + y1) // 2
        d.rectangle([x0, ym - 2, x1, ym + 2], fill=hx("#3b3648"))
        d.line([(x0, ym - 2), (x1, ym - 2)], fill=hx("#77718c"))
        seal((x0 + x1) // 2, ym)

    def bars_h(x0, x1, y0, y1):
        for y in range(y0 + 3, y1 - 1, 8):
            d.rectangle([x0, y, x1, y + 2], fill=hx("#3b3648"))
            d.line([(x0, y), (x1, y)], fill=hx("#77718c"))
        for x in range(x0 + 6, x1 - 2, 9):
            d.rectangle([x, y0, x + 2, y1], fill=hx("#3b3648"))
            d.line([(x, y0), (x, y1)], fill=hx("#5a5470"))
        seal((x0 + x1) // 2, (y0 + y1) // 2)

    def seal(cx, cy):
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=hx("#3a1420"), outline=ink)
        d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=hx("#d8394f"))
        d.ellipse([cx - 5, cy - 6, cx + 3, cy + 1], fill=hx("#ff7a78"))
        d.rectangle([cx - 2, cy - 2, cx + 2, cy + 3], fill=hx("#ffe1b8"))
        d.point((cx - 1, cy - 1), fill=(255, 248, 224, 255))

    def moss(x, y, n=5):
        for _ in range(n):
            xx, yy = x + rng.randint(-3, 3), y + rng.randint(-2, 2)
            if 0 <= xx < W and 0 <= yy < W:
                img.putpixel((xx, yy), hx(rng.choice(pal["moss"])) + (255,))

    if dir_ in ("n", "s"):
        if dir_ == "n":
            ox0, ox1, oy0, oy1 = 22, 74, 22, 74
            # 暗洞
            for y in range(oy0, oy1):
                t = (y - oy0) / (oy1 - oy0)
                d.line([(ox0, y), (ox1, y)], fill=mix(hx("#08060e"), hx("#2a1c24"), t * t))
            # 拱顶圆角（把两角切掉）
            for k in range(14):
                cut = int(14 - math.sqrt(max(0, 14 * 14 - (14 - k) * (14 - k))))
                d.line([(ox0, oy0 + k), (ox0 + cut, oy0 + k)], fill=(0, 0, 0, 0))
                d.line([(ox1 - cut, oy0 + k), (ox1, oy0 + k)], fill=(0, 0, 0, 0))
            # 台阶（暖光）
            for i, (yy, col) in enumerate(((58, "#3a2a30"), (63, "#5b4140"), (68, "#8a644c"))):
                d.rectangle([ox0 + 3 + i * 3, yy, ox1 - 3 - i * 3, yy + 5], fill=hx(col))
                d.line([(ox0 + 4 + i * 3, yy), (ox1 - 4 - i * 3, yy)], fill=mix(hx(col), hx("#f0c890"), 0.55))
            # 石拱框（拱石分块）
            ring = Image.new("RGBA", (W, W), (0, 0, 0, 0))
            rd = ImageDraw.Draw(ring)
            rd.ellipse([ox0 - 9, oy0 - 9, ox1 + 9, oy1 + 9], fill=stone)
            rd.rectangle([ox0 - 9, (oy0 + oy1) // 2, ox1 + 9, oy1 + 4], fill=stone)
            rd.ellipse([ox0, oy0, ox1, oy1], fill=(0, 0, 0, 0))
            rd.rectangle([ox0, (oy0 + oy1) // 2, ox1, oy1 + 5], fill=(0, 0, 0, 0))
            img.alpha_composite(ring)
            d = ImageDraw.Draw(img)
            # 拱石缝 + 高光
            for k in range(7):
                a = math.pi + k * math.pi / 6
                d.line([(48 + math.cos(a) * 25, 48 + math.sin(a) * 25), (48 + math.cos(a) * 34, 48 + math.sin(a) * 34)], fill=stone_d)
                d.line([(48 + math.cos(a + 0.12) * 27, 48 + math.sin(a + 0.12) * 27), (48 + math.cos(a + 0.12) * 32, 48 + math.sin(a + 0.12) * 32)], fill=stone_l)
            d.arc([ox0 - 8, oy0 - 8, ox1 + 8, oy1 + 8], 185, 300, fill=stone_l, width=2)
            d.arc([ox0 - 9, oy0 - 9, ox1 + 9, oy1 + 9], 180, 360, fill=ink, width=1)
            for sgn in (-1, 1):
                jx = 48 + sgn * 31
                d.rectangle([jx - 5, 48, jx + 5, oy1 + 4], fill=stone)
                d.line([(jx - 5, 48), (jx - 5, oy1 + 4)], fill=stone_l)
                d.line([(jx + 5, 48), (jx + 5, oy1 + 4)], fill=stone_d)
                d.rectangle([jx - 5, 48, jx + 5, oy1 + 4], outline=ink)
            # 门槛石
            d.rectangle([4, oy1 + 4, 91, oy1 + 12], fill=cap, outline=ink)
            d.line([(5, oy1 + 5), (90, oy1 + 5)], fill=cap_hi)
            d.line([(5, oy1 + 11), (90, oy1 + 11)], fill=ink)
            d.line([(6, oy1 + 13), (89, oy1 + 13)], fill=(8, 6, 14, 150))
            moss(10, oy1 + 8, 6)
            moss(86, oy1 + 7, 6)
            if locked:
                bars_v(ox0 + 2, ox1 - 2, oy0 + 12, oy1 - 4)
        else:
            ox0, ox1, oy0, oy1 = 24, 72, 16, 66
            for y in range(oy0, oy1):
                t = (y - oy0) / (oy1 - oy0)
                d.line([(ox0, y), (ox1, y)], fill=mix(hx("#33242a"), hx("#08060e"), t))
            for k in range(14):
                cut = int(14 - math.sqrt(max(0, 14 * 14 - (14 - k) * (14 - k))))
                d.line([(ox0, oy0 + k), (ox0 + cut, oy0 + k)], fill=(0, 0, 0, 0))
                d.line([(ox1 - cut, oy0 + k), (ox1, oy0 + k)], fill=(0, 0, 0, 0))
            # 下行台阶（越下越暗）
            for i, (yy, col) in enumerate(((20, "#8a644c"), (28, "#5b4140"), (36, "#3a2a30"), (44, "#241a22"))):
                d.rectangle([ox0 + 4 + i * 3, yy, ox1 - 4 - i * 3, yy + 7], fill=hx(col))
                d.line([(ox0 + 5 + i * 3, yy), (ox1 - 5 - i * 3, yy)], fill=mix(hx(col), hx("#f0c890"), 0.5))
            ring = Image.new("RGBA", (W, W), (0, 0, 0, 0))
            rd = ImageDraw.Draw(ring)
            rd.ellipse([ox0 - 9, oy0 - 9, ox1 + 9, oy1 + 9], fill=stone)
            rd.rectangle([ox0 - 9, (oy0 + oy1) // 2, ox1 + 9, oy1 + 4], fill=stone)
            rd.ellipse([ox0, oy0, ox1, oy1], fill=(0, 0, 0, 0))
            rd.rectangle([ox0, (oy0 + oy1) // 2, ox1, oy1 + 5], fill=(0, 0, 0, 0))
            img.alpha_composite(ring)
            d = ImageDraw.Draw(img)
            for k in range(7):
                a = math.pi + k * math.pi / 6
                d.line([(48 + math.cos(a) * 24, 41 + math.sin(a) * 25), (48 + math.cos(a) * 33, 41 + math.sin(a) * 33)], fill=stone_d)
                d.line([(48 + math.cos(a + 0.12) * 26, 41 + math.sin(a + 0.12) * 27), (48 + math.cos(a + 0.12) * 31, 41 + math.sin(a + 0.12) * 31)], fill=stone_l)
            d.arc([ox0 - 8, oy0 - 8, ox1 + 8, oy1 + 8], 185, 300, fill=stone_l, width=2)
            d.arc([ox0 - 9, oy0 - 9, ox1 + 9, oy1 + 9], 180, 360, fill=ink, width=1)
            # 前景压顶石（墙顶亮面）
            d.rectangle([0, 62, 95, 74], fill=cap, outline=ink)
            d.line([(1, 63), (94, 63)], fill=cap_hi)
            d.line([(1, 64), (94, 64)], fill=mix(cap, cap_hi, 0.5))
            d.line([(1, 72), (94, 72)], fill=hx(pal["cap_dark"]))
            d.line([(1, 75), (94, 75)], fill=(8, 6, 14, 150))
            moss(8, 68, 6)
            moss(86, 69, 6)
            if locked:
                bars_h(ox0 + 2, ox1 - 2, oy0 + 8, 58)
    else:
        cx, cy = 48, 48
        rx, ry = 19, 32
        # 暗洞
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=hx("#08060e"))
        for i in range(14):
            t = i / 13.0
            xx = cx + (-rx + 3 + (2 * rx - 6) * t)
            col = mix(hx("#08060e"), hx("#2c1e26"), (1 - t) if dir_ == "w" else t)
            d.line([(xx, cy - ry + 4), (xx, cy + ry - 4)], fill=col)
        # 台阶（朝室内一侧亮）
        left = dir_ == "w"
        for i, col in enumerate(("#2f2430", "#4a3540", "#6e4e46")):
            xx = cx + ((-8 + i * 8) if left else (8 - i * 8))
            d.rectangle([xx - 4, cy - ry + 9 + i * 3, xx + 4, cy + ry - 9 - i * 3], fill=hx(col))
            d.line([(xx + (3 if left else -3), cy - ry + 10 + i * 3), (xx + (3 if left else -3), cy + ry - 10 - i * 3)], fill=mix(hx(col), hx("#f0c890"), 0.45))
        # 拱环
        ring = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        rd = ImageDraw.Draw(ring)
        rd.ellipse([cx - rx - 10, cy - ry - 10, cx + rx + 10, cy + ry + 10], fill=stone)
        rd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(0, 0, 0, 0))
        img.alpha_composite(ring)
        d = ImageDraw.Draw(img)
        d.ellipse([cx - rx - 10, cy - ry - 10, cx + rx + 10, cy + ry + 10], outline=ink)
        d.ellipse([cx - rx - 9, cy - ry - 9, cx + rx + 9, cy + ry + 9], outline=stone_l, width=1)
        d.arc([cx - rx - 8, cy - ry - 8, cx + rx + 8, cy + ry + 8], 170, 285, fill=mix(stone_l, hx(pal["wall_hi"]), 0.5), width=2)
        for k in range(8):
            a = k * math.pi / 4 + 0.39
            d.line([(cx + math.cos(a) * (rx + 1), cy + math.sin(a) * (ry + 1)), (cx + math.cos(a) * (rx + 9), cy + math.sin(a) * (ry + 9))], fill=stone_d)
        # 门槛
        d.rectangle([2, cy + ry + 4, 93, cy + ry + 12], fill=cap, outline=ink)
        d.line([(3, cy + ry + 5), (92, cy + ry + 5)], fill=cap_hi)
        d.line([(3, cy + ry + 11), (92, cy + ry + 11)], fill=ink)
        moss(10, 6, 6)
        moss(84, 86, 6)
        if locked:
            bars_v(cx - rx + 1, cx + rx - 1, cy - ry + 6, cy + ry - 6)
        if dir_ == "e":
            img = img.transpose(Image.FLIP_LEFT_RIGHT)
    return img


def generate_variant(variant: str, sizes, doors=True):
    d = OUT / variant
    d.mkdir(parents=True, exist_ok=True)
    for (cols, rows) in sizes:
        img = paint_shell(cols, rows, variant)
        path = d / f"shell_{cols}x{rows}.png"
        img.save(path, optimize=True)
        print(f"[scene_v3] {variant} shell {cols}x{rows} -> {img.size} {path.stat().st_size // 1024} KB")
    if doors:
        for dir_ in ("n", "s", "w", "e"):
            for st, locked in (("open", False), ("locked", True)):
                paint_door(dir_, locked, variant).save(d / f"door_{dir_}_{st}.png", optimize=True)
        print(f"[scene_v3] {variant} doors written")


# ============================================================ 地形覆盖物（与变体配色一致）与标题背景

def paint_overlay(kind: str, variant: str) -> Image.Image:
    """48×48 像素覆盖物：岩石/苔石/草丛/泥潭，按变体配色（替换 art_v2 的暖褐旧图）。"""
    pal = VARIANTS[variant]
    ink = hx(pal["deep"])
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random({"rock": 70, "rock2": 71, "grass": 72, "mud": 73}[kind] + ord(variant))
    if kind in ("rock", "rock2"):
        base = mix(hx(pal["corner"]), hx(pal["wall"][0]), 0.4)
        hi = hx(pal["corner_hi"])
        dk = hx(pal["corner_dark"])
        pts = [(5, 41), (3, 28), (9, 15), (20, 7), (33, 8), (42, 16), (45, 29), (41, 41), (29, 45), (14, 45)] if kind == "rock" else \
              [(5, 39), (4, 25), (12, 12), (25, 6), (38, 11), (44, 24), (42, 38), (33, 44), (17, 44)]
        d.polygon(pts, fill=base, outline=(ink[0], ink[1], ink[2], 255))
        d.polygon([(8, 19), (18, 10), (31, 9), (40, 16), (28, 21), (15, 22)], fill=mix(base, hi, 0.62))
        d.polygon([(12, 16), (18, 11), (28, 10), (35, 14), (27, 17), (17, 18)], fill=mix(base, hi, 0.9))
        d.polygon([pts[-4], pts[-3], pts[-2], (26, 34), (36, 28)], fill=mix(base, dk, 0.55))
        d.line([(22, 22), (25, 29), (23, 35)], fill=ink)
        d.line([(25, 29), (32, 31)], fill=ink)
        d.line([(6, 41), (40, 42)], fill=mix(ink, base, 0.35))
        for _ in range(7):
            mx, my = rng.randint(12, 32), rng.randint(13, 22)
            if img.getpixel((mx, my))[3] > 0:
                img.putpixel((mx, my), hx(rng.choice(pal["moss"])) + (255,))
        for _ in range(3):
            mx, my = rng.randint(14, 30), rng.randint(15, 20)
            if img.getpixel((mx, my))[3] > 0:
                img.putpixel((mx, my), hx(pal["moss"][3]) + (255,))
    elif kind == "grass":
        d.ellipse([9, 33, 39, 43], fill=(10, 14, 16, 110))
        cols = [hx(pal["moss"][0]), hx(pal["moss"][1]), hx(pal["moss"][2]), hx(pal["moss"][3])]
        for (bx, by, tx, ty, wd, ci) in ((14, 39, 8, 18, 3, 0), (19, 40, 17, 12, 3, 1), (24, 40, 25, 9, 3, 1), (29, 40, 34, 13, 3, 0),
                                         (33, 39, 41, 20, 3, 1), (17, 39, 12, 24, 2, 1), (27, 39, 31, 20, 2, 2), (21, 40, 22, 22, 2, 3), (37, 39, 39, 28, 2, 0)):
            d.line([(bx, by), ((bx + tx) // 2 + (1 if tx > bx else -1), (by + ty) // 2), (tx, ty)], fill=cols[ci], width=wd)
            d.line([(bx, by), ((bx + tx) // 2 + (1 if tx > bx else -1), (by + ty) // 2), (tx, ty)], fill=ink, width=1)
    else:  # mud
        w = pal["water"]
        d.ellipse([4, 8, 43, 42], fill=(int(hx(w[0])[0] * 0.7), int(hx(w[0])[1] * 0.8), int(hx(w[0])[2] * 0.8), 240))
        d.ellipse([7, 11, 40, 38], fill=hx(w[0]))
        d.ellipse([11, 13, 34, 30], fill=hx(w[1]))
        d.arc([9, 11, 40, 34], 200, 300, fill=mix(hx(w[1]), hx(w[2]), 0.6), width=2)
        d.ellipse([27, 26, 35, 32], fill=hx(pal["grout"]))
        d.ellipse([13, 28, 19, 32], fill=hx(pal["grout"]))
        img.putpixel((15, 17), hx(w[3]) + (230,))
        img.putpixel((16, 17), hx(w[2]) + (200,))
        img.putpixel((32, 21), hx(w[3]) + (180,))
    return img


def paint_title_bg(variant: str) -> Image.Image:
    """960×540 标题/选角页背景（与场景同配色）：厚石墙大厅 + 大块石板 + 侧柱 + 地面法阵 + 烘焙暖光。"""
    pal = VARIANTS[variant]
    grout, ink = hx(pal["grout"]), hx(pal["deep"])
    rng = random.Random(424242 + ord(variant))
    W, H = 960, 540
    img = Image.new("RGB", (W, H), hx(pal["deep"]))
    d = ImageDraw.Draw(img)
    px = img.load()
    WY = 152  # 墙脚线

    def block(x0, y0, x1, y1, base, hi_k=0.34, lo_k=0.5):
        dark = mix(base, hx(pal["wall_dark"]), lo_k)
        lite = mix(base, hx(pal["wall_hi"]), hi_k)
        d.rectangle([x0, y0, x1, y1], fill=base)
        d.line([(x0, y0), (x1, y0)], fill=lite)
        d.line([(x0, y0), (x0, y1)], fill=mix(base, lite, 0.5))
        d.line([(x0 + 1, y1), (x1, y1)], fill=dark)
        d.line([(x1, y0 + 1), (x1, y1)], fill=dark)
        for _ in range(max(2, (x1 - x0) * (y1 - y0) // 130)):
            sx, sy = rng.randint(x0 + 2, max(x0 + 2, x1 - 2)), rng.randint(y0 + 2, max(y0 + 2, y1 - 2))
            px[sx, sy] = shift(base, rng.choice((-12, -8, 8, 11)))

    # 顶部墙：压石(0..11) + 大块墙面(12..140) + 墙脚(141..152)
    d.rectangle([0, 0, W, 11], fill=hx(pal["cap"][0]))
    d.line([(0, 0), (W, 0)], fill=ink)
    d.line([(0, 1), (W, 1)], fill=hx(pal["cap_hi"]))
    d.rectangle([0, 3, W, 9], fill=hx(pal["cap"][1]))
    d.line([(0, 10), (W, 10)], fill=hx(pal["cap_dark"]))
    d.line([(0, 11), (W, 11)], fill=ink)
    x = rng.randint(24, 60)
    while x < W:
        d.line([(x, 1), (x, 10)], fill=hx(pal["cap_dark"]))
        x += rng.randint(46, 84)
    # 两皮大块墙
    for ri, (ya, yb) in enumerate(((12, 76), (76, 140))):
        x = -rng.randint(0, 40)
        while x < W:
            w = rng.randint(52, 104)
            xa, xb = max(0, x + 1), min(W - 1, x + w - 1)
            if xb - xa > 14:
                block(xa, ya, xb, yb, shift(hx(pal["wall"][rng.randrange(len(pal["wall"]))]), rng.randint(-4, 4)))
            x += w
    d.rectangle([0, 141, W, WY - 1], fill=mix(hx(pal["wall"][0]), hx(pal["wall_dark"]), 0.45))
    d.line([(0, 141), (W, 141)], fill=mix(hx(pal["wall"][0]), hx(pal["wall_hi"]), 0.3))
    d.line([(0, 142), (W, 142)], fill=mix(hx(pal["wall"][0]), hx(pal["wall_dark"]), 0.1))
    d.line([(0, WY - 2), (W, WY - 2)], fill=ink)
    d.line([(0, WY - 1), (W, WY - 1)], fill=ink)
    # 地板：大块错缝石板
    d.rectangle([0, WY, W, H], fill=grout)
    row_h = [62, 68, 60, 70, 64, 64]
    y = WY
    for ri, rh in enumerate(row_h):
        if y >= H - 4:
            break
        y1 = min(H, y + rh)
        x = -((ri % 2) * 48 + rng.randint(0, 20))
        while x < W:
            w = rng.uniform(84, 156)
            x0, x1 = max(0, int(x + 2)), min(W, int(x + w - 2))
            if x1 - x0 > 30:
                base = shift(hx(pal["floor"][rng.randrange(len(pal["floor"]))]), rng.randint(-5, 6))
                dark = mix(base, hx(pal["floor_dark"]), 0.62)
                lite = mix(base, hx(pal["floor_hi"]), 0.46)
                a0, a1, b0, b1 = x0 + 1, x1 - 1, y + 1, y1 - 1
                d.polygon([(a0 + rng.randint(-1, 1), b0 + rng.randint(-1, 1)), (a1 + rng.randint(-1, 1), b0 + rng.randint(-1, 1)),
                           (a1 + rng.randint(-1, 1), b1 + rng.randint(-1, 1)), (a0 + rng.randint(-1, 1), b1 + rng.randint(-1, 1))], fill=base)
                d.line([(a0 + 2, b1 - 1), (a1 - 1, b1 - 1)], fill=dark)
                d.line([(a1 - 1, b0 + 2), (a1 - 1, b1 - 1)], fill=dark)
                if rng.random() < 0.55:
                    d.line([(a0 + 1, b1 - 3), (a0 + 1, b0 + 1), (a1 - 3, b0 + 1)], fill=lite)
                for _ in range(rng.randint(5, 10)):
                    sx, sy = rng.randint(a0 + 4, max(a0 + 5, a1 - 4)), rng.randint(b0 + 4, max(b0 + 5, b1 - 4))
                    px[sx, sy] = shift(base, rng.choice((-12, -8, 8, 11)))
                if rng.random() < 0.22:
                    draw_crack(d, rng, rng.randint(a0 + 10, max(a0 + 11, a1 - 18)), rng.randint(b0 + 8, max(b0 + 9, b1 - 10)), rng.randint(14, 24), mix(ink, base, 0.18), lite)
            x += w
        y += rh
    # 两侧厚石柱
    for side in (0, 1):
        px0, px1 = (0, 54) if side == 0 else (W - 54, W)
        d.rectangle([px0, WY, px1 - 1, H - 1], fill=ink)
        yy = WY
        while yy < H:
            h = rng.randint(36, 52)
            ya, yb = yy + 1, min(H - 1, yy + h - 1)
            base = shift(hx(pal["corner"]), rng.randint(-5, 5))
            block(px0 + 1, ya, px1 - 2, yb, base, hi_k=0.32, lo_k=0.5)
            for k in range(5):
                xx = (px1 - 3 - k) if side == 0 else (px0 + 1 + k)
                d.line([(xx, ya + 1), (xx, yb - 1)], fill=mix(base, hx(pal["corner_hi"]), 0.5 - k * 0.1))
            yy += h
    # 贴花（复用 art_v2）
    def stamp(name, sx, sy):
        src = load_env(name)
        if src is not None:
            img.paste(src, (sx, sy), src)
    stamp("decal_puddle_0", 132, 438); stamp("decal_puddle_1", 700, 468)
    stamp("decal_moss_0", 72, 196); stamp("decal_moss_1", 818, 296); stamp("decal_moss_0", 640, 180)
    stamp("decal_bones_0", 150, 316); stamp("decal_mushroom_0", 62, 462); stamp("decal_mushroom_0", 852, 196)
    stamp("decal_rubble_0", 800, 420); stamp("decal_crack_1", 690, 350); stamp("decal_grate_0", 456, 452)
    # 垂藤
    for vx in (188, 372, 590, 772):
        xx = vx
        for k in range(rng.randint(26, 44)):
            yy = WY + 2 + k
            xx += rng.choice((-1, 0, 0, 1))
            if 0 <= xx < W and yy < H:
                px[xx, yy] = hx(pal["moss"][0])
                if k % 4 == 0:
                    for dx, dy, ci in ((1, 0, 1), (-1, 0, 1), (2, 1, 2), (-2, 1, 2)):
                        if 0 <= xx + dx < W and yy + dy < H:
                            px[xx + dx, yy + dy] = hx(pal["moss"][ci])
    # 烘焙光照（抖动）
    arr = np.array(img, dtype=np.float32)
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0 - 0.5
    bmat = np.tile(bayer, (H // 4 + 1, W // 4 + 1))[:H, :W]

    def pool(gx, gy, sg):
        return np.exp(-(((xs - gx) ** 2 + (ys - gy) ** 2) / (2.0 * sg * sg)))

    go, gi = pal["glow"]
    g_all = np.maximum(pool(120, 118, 142.0) * 0.85 + pool(120, 112, 52.0) * 0.5, pool(840, 118, 142.0) * 0.85 + pool(840, 112, 52.0) * 0.5)
    g_all = np.maximum(g_all, pool(480, 300, 240.0) * 0.42)
    q = np.clip(np.floor((g_all * 0.95 + bmat * 0.14) * 8) / 8, 0.0, 1.0)
    for i in range(3):
        arr[..., i] += (go[i] * 0.5 + gi[i] * 0.22) * q * pal["glow_k"]
    cool = np.clip(1.0 - g_all, 0.0, 1.0)
    arr[..., 0] *= 1.0 - 0.16 * cool
    arr[..., 1] *= 1.0 - 0.09 * cool
    vd = ((xs - 480) / 560.0) ** 2 + ((ys - 280) / 330.0) ** 2
    vig = 1.0 - np.clip((vd - 0.30) / 0.9, 0.0, 1.0) * 0.62
    arr *= vig[..., None]
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def main():
    args = sys.argv[1:] or ["c", "all_sizes"]
    if args[0] == "all":
        for v in ("a", "b", "c"):
            generate_variant(v, [(17, 11)], doors=True)
    else:
        v = args[0]
        full = len(args) > 1 and args[1] == "all_sizes"
        sizes = ROOM_SIZES if full else [(17, 11)]
        generate_variant(v, sizes, doors=True)
        if full:
            d = OUT / v
            for kind in ("rock", "rock2", "grass", "mud"):
                paint_overlay(kind, v).save(d / f"ov_{kind}.png", optimize=True)
            paint_title_bg(v).save(d / "title_bg.png", optimize=True)
            print(f"[scene_v3] {v} overlays + title_bg written")


if __name__ == "__main__":
    main()
