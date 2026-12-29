"""UI 与可拾取物美术：HUD 图标 / 世界拾取物 / 九宫格面板 / HUD 顶栏 / 标题 Logo 与背景。"""
from __future__ import annotations

import json
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from .core import (
    REPO_ROOT, layer, new, comp, clip, outline, rim_light, pixel, save_preview,
    rgba, mix, lighten, darken, register, OUT_DIR,
)
from .env_art import C as ENV, _noise, T as TILE

INK = rgba("#1c0f1e")


def E(d, cx, cy, rx, ry, fill):
    d.ellipse([round(cx - rx), round(cy - ry), round(cx + rx) - 1, round(cy + ry) - 1], fill=fill)


def R(d, x0, y0, x1, y1, fill):
    d.rectangle([round(x0), round(y0), round(x1), round(y1)], fill=fill)


def POLY(d, pts, fill):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=fill)


def _grad_fill(img: Image.Image, color_top, color_bot):
    arr = np.array(img, dtype=np.float32)
    h = arr.shape[0]
    t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    for i in range(3):
        arr[..., i] = color_top[i] + (color_bot[i] - color_top[i]) * t
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def _outline_color(img, color, thresh=110, diag=True):
    return outline(img, color, thresh=thresh, diag=diag)


# ----------------------------------------------------------------- 心形

def _heart_mask(w: int, h: int, ss: int = 4) -> np.ndarray:
    W, H = w * ss, h * ss
    xs = (np.arange(W, dtype=np.float32) + 0.5) / W * 2.6 - 1.3
    ys = 1.3 - (np.arange(H, dtype=np.float32) + 0.5) / H * 2.6
    X, Y = np.meshgrid(xs, ys)
    # 经典心形曲线：(x^2+y^2-1)^3 - x^2*y^3 <= 0（y 向上）
    Xs = X * 1.08
    Ys = Y * 0.98 + 0.06
    f = (Xs ** 2 + Ys ** 2 - 1.0) ** 3 - Xs ** 2 * Ys ** 3
    m = (f <= 0.0).astype(np.uint8) * 255
    m_img = Image.fromarray(m, "L").resize((w, h), Image.BOX)
    return np.array(m_img) >= 110


PAL_HEART = {
    "top": rgba("#ff9fb6"), "mid": rgba("#ff4d6e"), "bot": rgba("#c2244c"),
    "hi": rgba("#ffd6e0"), "spec": rgba("#fff5f7"), "rim": rgba("#8f1638"), "out": rgba("#2a0f1e"),
}


def _heart(w: int, h: int, empty: bool = False, palette: dict | None = None) -> Image.Image:
    pal = dict(PAL_HEART)
    if palette:
        pal.update(palette)
    img = new(w, h)
    m = _heart_mask(w, h)
    ys, xs = np.nonzero(m)
    if len(xs) == 0:
        return img
    y0, y1 = ys.min(), ys.max()
    arr = np.zeros((h, w, 4), dtype=np.float32)
    base = pal["mid"] if not empty else rgba("#2a2438")
    top = pal["top"] if not empty else rgba("#3a3350")
    bot = pal["bot"] if not empty else rgba("#1a1626")
    for y in range(h):
        for x in range(w):
            if not m[y, x]:
                continue
            t = (y - y0) / max(1, (y1 - y0))
            if t < 0.45:
                col = mix(top, base, t / 0.45)
            else:
                col = mix(base, bot, (t - 0.45) / 0.55)
            arr[y, x] = col
    # 左上高光（椭圆）
    cx, cy = xs.mean(), ys.mean()
    for y in range(h):
        for x in range(w):
            if not m[y, x]:
                continue
            u = (x - (cx - w * 0.19)) / (w * 0.15)
            v = (y - (cy - h * 0.22)) / (h * 0.14)
            if u * u + v * v <= 1.0 and not empty:
                c = arr[y, x]
                arr[y, x] = mix(c, pal["hi"], 0.72)
            u2 = (x - (cx + w * 0.2)) / (w * 0.05)
            v2 = (y - (cy - h * 0.24)) / (h * 0.08)
            if u2 * u2 + v2 * v2 <= 1.0 and not empty:
                arr[y, x] = pal["spec"]
    if empty:
        # 空槽内阴影
        for y in range(h):
            for x in range(w):
                if m[y, x] and 0 <= y + 2 < h and 0 <= x + 2 < w and not m[y + 2, x + 2]:
                    arr[y, x] = rgba("#120f1d")
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    img = _outline_color(img, pal["out"] if not empty else rgba("#120c1c"), thresh=110)
    return img


# ----------------------------------------------------------------- 金币 / 炸弹 / 钥匙 / 泪弹

def _coin(size: int) -> Image.Image:
    s = size
    img = new(s, s)
    d = ImageDraw.Draw(img)
    cx = cy = s / 2 - 0.5
    r = s * 0.36
    E(d, cx, cy, r, r, rgba("#7a4a12"))
    E(d, cx, cy, r - max(1.0, s * 0.045), r - max(1.0, s * 0.045), rgba("#ffcf4a"))
    E(d, cx - r * 0.12, cy - r * 0.12, r * 0.72, r * 0.72, rgba("#ffe680"))
    E(d, cx - r * 0.16, cy - r * 0.18, r * 0.56, r * 0.56, rgba("#ffd452"))
    # 内圈刻线
    d.arc([cx - r * 0.62, cy - r * 0.62, cx + r * 0.62, cy + r * 0.62], 30, 150, fill=rgba("#c98a20"), width=max(1, s // 18))
    # 四叶星纹
    k = max(1.0, s * 0.05)
    R(d, cx - k * 0.5, cy - k * 3.2, cx + k * 0.5, cy + k * 3.2, rgba("#b9781c"))
    R(d, cx - k * 3.2, cy - k * 0.5, cx + k * 3.2, cy + k * 0.5, rgba("#b9781c"))
    E(d, cx, cy, k * 1.3, k * 1.3, rgba("#fff3b0"))
    # 高光
    E(d, cx - r * 0.52, cy - r * 0.52, r * 0.24, r * 0.24, rgba("#fffbe0"))
    if s >= 36:
        E(d, cx - r * 0.18, cy - r * 0.62, r * 0.12, r * 0.1, rgba("#fff6c8"))
    img = _outline_color(img, INK, thresh=100)
    return img


def _bomb(size: int) -> Image.Image:
    s = size
    img = new(s, s)
    d = ImageDraw.Draw(img)
    cx, cy = s * 0.46, s * 0.58
    r = s * 0.31
    # 引线
    d.line([(cx + r * 0.45, cy - r * 0.8), (cx + r * 0.9, cy - r * 1.25), (cx + r * 1.15, cy - r * 1.0)], fill=rgba("#c9a06a"), width=max(2, s // 12))
    # 火花
    fx, fy = cx + r * 1.15, cy - r * 1.05
    E(d, fx, fy, s * 0.10, s * 0.10, rgba("#ff8a2a"))
    E(d, fx, fy, s * 0.06, s * 0.06, rgba("#ffd85a"))
    E(d, fx - 0.5, fy - 0.5, s * 0.03, s * 0.03, rgba("#fff8dc"))
    # 球体
    E(d, cx, cy, r, r, rgba("#2c2b46"))
    E(d, cx - r * 0.12, cy - r * 0.14, r * 0.82, r * 0.82, rgba("#45456e"))
    E(d, cx - r * 0.2, cy - r * 0.24, r * 0.62, r * 0.62, rgba("#3b3b60"))
    # 高光弧
    d.arc([cx - r * 0.74, cy - r * 0.76, cx + r * 0.5, cy + r * 0.44], 175, 262, fill=rgba("#b9c2f0"), width=max(2, s // 12))
    E(d, cx - r * 0.5, cy - r * 0.5, r * 0.12, r * 0.12, rgba("#ffffff"))
    # 金属箍
    R(d, cx - r * 0.42, cy - r * 1.02, cx + r * 0.42, cy - r * 0.8, rgba("#8a8570"))
    R(d, cx - r * 0.42, cy - r * 1.02, cx + r * 0.42, cy - r * 0.97, rgba("#d9d2b0"))
    img = _outline_color(img, INK, thresh=100)
    return img


def _key(size: int) -> Image.Image:
    s = size
    img = new(s, s)
    d = ImageDraw.Draw(img)
    # 斜向钥匙（45°）：环形头在左上，齿在右下
    wd = max(2, round(s / 10))
    gold, hi, dk = rgba("#ffcf4a"), rgba("#fff0a0"), rgba("#a86a1c")
    cx, cy = s * 0.34, s * 0.34
    r = s * 0.19
    # 杆
    d.line([(cx + r * 0.7, cy + r * 0.7), (s * 0.82, s * 0.82)], fill=dk, width=wd + 2)
    d.line([(cx + r * 0.7, cy + r * 0.7), (s * 0.8, s * 0.8)], fill=gold, width=wd)
    d.line([(cx + r * 0.7, cy + r * 0.7), (s * 0.8, s * 0.8 - wd * 0.3)], fill=hi, width=1)
    # 齿
    R(d, s * 0.62, s * 0.66, s * 0.70, s * 0.88, gold)
    R(d, s * 0.74, s * 0.72, s * 0.82, s * 0.94, gold)
    R(d, s * 0.62, s * 0.66, s * 0.70, s * 0.70, hi)
    R(d, s * 0.74, s * 0.72, s * 0.82, s * 0.76, hi)
    # 环头
    E(d, cx, cy, r, r, dk)
    E(d, cx, cy, r - max(1.0, wd * 0.55), r - max(1.0, wd * 0.55), gold)
    E(d, cx, cy, r * 0.62, r * 0.62, hi)
    E(d, cx, cy, r * 0.42, r * 0.42, (0, 0, 0, 0))
    # 环头铲空（透明孔）
    hole = layer(s, s)
    E(ImageDraw.Draw(hole), cx, cy, r * 0.4, r * 0.4, (255, 255, 255, 255))
    arr = np.array(img)
    hm = np.array(hole)[..., 3] > 0
    arr[hm, 3] = 0
    img = Image.fromarray(arr, "RGBA")
    img = _outline_color(img, INK, thresh=100)
    return img


def _orb(size: int, base, mid, hi, spec, out=INK) -> Image.Image:
    s = size
    img = new(s, s)
    d = ImageDraw.Draw(img)
    cx = cy = s / 2 - 0.5
    r = s * 0.36
    E(d, cx, cy, r, r, rgba(out))
    E(d, cx, cy, r - s * 0.06, r - s * 0.06, base)
    E(d, cx - r * 0.1, cy - r * 0.12, r * 0.62, r * 0.62, mid)
    E(d, cx - r * 0.22, cy - r * 0.26, r * 0.32, r * 0.30, hi)
    E(d, cx - r * 0.34, cy - r * 0.4, r * 0.14, r * 0.14, spec)
    return img


# ----------------------------------------------------------------- 拾取物 / 场景物件

def _pedestal() -> Image.Image:
    w, h = 48, 38
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 底座
    POLY(d, [(6, 16), (41, 16), (45, 35), (2, 35)], C_STONE_D := rgba("#3f3239"))
    R(d, 2, 33, 45, 36, rgba("#221823"))
    # 台面（顶面亮）
    POLY(d, [(4, 8), (43, 8), (45, 18), (2, 18)], rgba("#9a8168"))
    POLY(d, [(6, 9), (41, 9), (42, 14), (5, 14)], rgba("#c4a784"))
    d.line([(4, 8), (43, 8)], fill=rgba("#e6cba0"))
    # 金色饰带
    R(d, 3, 18, 44, 21, rgba("#c99a44"))
    R(d, 3, 18, 44, 19, rgba("#ffe08a"))
    R(d, 3, 21, 44, 22, rgba("#7a5524"))
    # 中央浮雕
    POLY(d, [(24, 23), (30, 27), (24, 32), (18, 27)], rgba("#6e5a52"))
    POLY(d, [(24, 24), (28, 27), (24, 31), (20, 27)], rgba("#8f7663"))
    # 侧面高光与阴影
    d.line([(6, 17), (3, 34)], fill=rgba("#6b5850"))
    d.line([(41, 17), (44, 34)], fill=rgba("#221823"))
    # 台面微光
    R(d, 8, 11, 15, 12, rgba("#f2ddb8"))
    return _outline_color(img, rgba("#160e18"), thresh=110)


def _rock(v: int) -> Image.Image:
    rng = random.Random(70 + v)
    img = new(48, 48)
    d = ImageDraw.Draw(img)
    # 不规则大石块轮廓
    if v == 0:
        pts = [(6, 40), (3, 28), (8, 16), (18, 8), (32, 7), (41, 14), (45, 27), (42, 39), (30, 44), (16, 44)]
    else:
        pts = [(5, 38), (4, 24), (11, 12), (24, 6), (37, 10), (44, 22), (43, 36), (34, 43), (18, 43)]
    base, hi, lite, dk, dd = rgba("#6b5a5e"), rgba("#93807c"), rgba("#b7a38f"), rgba("#443740"), rgba("#2a2029")
    POLY(d, pts, base)
    # 顶部受光面
    top = [(8, 18), (18, 9), (32, 8), (41, 15), (30, 20), (16, 21)]
    if v == 1:
        top = [(11, 14), (24, 7), (37, 11), (41, 19), (28, 21), (14, 20)]
    POLY(d, top, hi)
    POLY(d, [(top[0][0] + 4, top[0][1] + 1), (top[1][0], top[1][1] + 1), (top[2][0] - 2, top[2][1] + 1), (top[3][0] - 4, top[3][1] + 2), (top[4][0], top[4][1] - 1)], lite)
    # 右下暗面
    POLY(d, [pts[-4], pts[-3], pts[-2], pts[-1], (26, 34), (36, 28)], dk)
    POLY(d, [pts[-3], pts[-2], (34, 42), (38, 34)], dd)
    # 裂纹
    d.line([(22, 22), (26, 29), (23, 35)], fill=dd)
    d.line([(26, 29), (33, 31)], fill=dd)
    # 苔藓
    for _ in range(7):
        mx = rng.randint(10, 34)
        my = rng.randint(12, 22)
        if img.getpixel((mx, my))[3] > 0:
            pixel(img, mx, my, rng.choice([C_MOSS := rgba("#4f7040"), rgba("#82a356"), rgba("#31492f")]))
    # 底部阴影缝
    R(d, 8, 43, 40, 45, rgba("#160e18", 120))
    img = _outline_color(img, rgba("#160e18"), thresh=110)
    return img


def _mud() -> Image.Image:
    img = new(48, 48)
    d = ImageDraw.Draw(img)
    E(d, 24, 25, 21, 18, rgba("#3a2a26", 235))
    E(d, 23, 24, 19, 15, rgba("#241a1c"))
    E(d, 20, 21, 12, 8, rgba("#47332c"))
    d.arc([8, 11, 36, 30], 200, 300, fill=rgba("#7a5e4a", 210), width=2)
    E(d, 31, 30, 4, 3, rgba("#1a1214"))
    E(d, 14, 30, 3, 2, rgba("#1a1214"))
    pixel(img, 16, 17, rgba("#c9b090", 200))
    pixel(img, 17, 17, rgba("#c9b090", 150))
    pixel(img, 32, 22, rgba("#c9b090", 170))
    return img


def _grass() -> Image.Image:
    img = new(48, 48)
    d = ImageDraw.Draw(img)
    E(d, 24, 37, 15, 5, rgba("#161018", 110))
    g1, g2, g3 = rgba("#3d6a38"), rgba("#5e9648"), rgba("#9ccf62")
    for (bx, by, tx, ty, wd, col) in (
        (14, 38, 8, 18, 3, g1), (19, 39, 17, 12, 3, g2), (24, 39, 25, 9, 3, g2), (29, 39, 34, 13, 3, g1),
        (33, 38, 41, 20, 3, g2), (17, 38, 12, 24, 2, g2), (27, 38, 31, 20, 2, g3), (21, 39, 22, 22, 2, g3),
        (37, 38, 39, 28, 2, g1),
    ):
        d.line([(bx, by), ((bx + tx) / 2 + (1 if tx > bx else -1), (by + ty) / 2), (tx, ty)], fill=col, width=wd)
    for _ in range(5):
        pass
    return img


def _chest(open_: bool) -> Image.Image:
    w, h = 48, 42
    img = new(w, h)
    d = ImageDraw.Draw(img)
    wood, wood_l, wood_d = rgba("#8a5530"), rgba("#bb7c46"), rgba("#4f2c1e")
    gold, gold_l, gold_d = rgba("#ffcf52"), rgba("#fff0a0"), rgba("#9c681e")
    if open_:
        # 掀开的盖子
        POLY(d, [(5, 16), (10, 4), (38, 4), (43, 16)], wood_d)
        POLY(d, [(8, 14), (12, 7), (36, 7), (40, 14)], wood)
        d.line([(10, 4), (38, 4)], fill=wood_l)
        # 发光内部
        POLY(d, [(6, 20), (42, 20), (38, 28), (10, 28)], rgba("#ffe27a"))
        POLY(d, [(12, 21), (36, 21), (34, 26), (14, 26)], rgba("#fff6c8"))
    # 箱体
    R(d, 5, 20 if open_ else 16, 42, 40, wood)
    R(d, 5, 34, 42, 41, wood_d)
    for x in (13, 23, 33):
        d.line([(x, 20 if open_ else 16), (x, 39)], fill=wood_d)
    # 铁箍
    for x in (9, 36):
        R(d, x, 20 if open_ else 16, x + 3, 40, gold_d)
        R(d, x, 20 if open_ else 16, x + 3, 21 if open_ else 17, gold)
    # 锁扣
    if not open_:
        R(d, 20, 20, 27, 29, gold)
        R(d, 20, 20, 27, 22, gold_l)
        R(d, 22, 24, 25, 27, rgba("#3a2218"))
        # 盖子线
        R(d, 5, 18, 42, 20, wood_d)
        d.line([(5, 16), (42, 16)], fill=wood_l)
    else:
        # 星光
        for (sx, sy, r) in ((16, 14, 2), (30, 12, 3), (39, 10, 1)):
            R(d, sx - r, sy, sx + r, sy, rgba("#fff8d8"))
            R(d, sx, sy - r, sx, sy + r, rgba("#fff8d8"))
    return _outline_color(img, INK, thresh=110)


def _exit() -> Image.Image:
    w, h = 48, 42
    img = new(w, h)
    d = ImageDraw.Draw(img)
    # 绿色荧光地窖出口
    E(d, 24, 24, 22, 16, rgba("#1a2a2c"))
    E(d, 24, 22, 18, 12, rgba("#5ef0a0", 60))
    E(d, 24, 23, 15, 10, rgba("#0c1418"))
    # 台阶
    for i, (yy, col) in enumerate(((18, "#2e5a4a"), (23, "#25483d"), (28, "#1a332e"), (33, "#122522"))):
        R(d, 24 - 12 + i * 2, yy, 24 + 11 - i * 2, yy + 5, rgba(col))
        d.line([(24 - 12 + i * 2, yy), (24 + 11 - i * 2, yy)], fill=rgba("#7bf0b0", 140 - i * 24), width=1)
    # 石框
    d.arc([2, 6, 46, 40], 180, 360, fill=rgba("#7a6457"), width=5)
    d.arc([2, 6, 46, 40], 180, 360, fill=rgba("#b69878"), width=2)
    R(d, 2, 24, 6, 33, rgba("#7a6457"))
    R(d, 42, 24, 46, 33, rgba("#5a4a45"))
    return _outline_color(img, INK, thresh=110)


# ----------------------------------------------------------------- 九宫格 UI 面板

def _panel_tex(kind: str) -> Image.Image:
    """64×64 九宫格（margin 16）：石质底 + 金属镶边 + 倒角 + 角饰。"""
    s = 64
    schemes = {
        "panel": dict(bg=(24, 22, 42), bg2=(14, 13, 26), edge=rgba("#0b0814"), trim=rgba("#c99852"), trim_hi=rgba("#ffe2a0"), trim_dk=rgba("#6e4a26"), inner=rgba("#8a6a8f", 90), corner=rgba("#ffd87a"), rivet=rgba("#ffe9b0")),
        "btn": dict(bg=(34, 30, 56), bg2=(21, 19, 38), edge=rgba("#090712"), trim=rgba("#6f6076"), trim_hi=rgba("#a394ab"), trim_dk=rgba("#3a3046"), inner=rgba("#8074a0", 70), corner=rgba("#b9a8b8"), rivet=rgba("#cabfd0")),
        "btn_hover": dict(bg=(74, 46, 78), bg2=(42, 25, 54), edge=rgba("#0d0714"), trim=rgba("#ffcf6a"), trim_hi=rgba("#fff2bc"), trim_dk=rgba("#a8702c"), inner=rgba("#ffe2a0", 130), corner=rgba("#fff3c2"), rivet=rgba("#fff8dc")),
        "btn_active": dict(bg=(88, 44, 62), bg2=(52, 24, 44), edge=rgba("#0d0714"), trim=rgba("#ffe084"), trim_hi=rgba("#fff8d0"), trim_dk=rgba("#b07a30"), inner=rgba("#ffe9b0", 160), corner=rgba("#fff8d8"), rivet=rgba("#ffffff")),
        "chip": dict(bg=(28, 25, 46), bg2=(18, 16, 32), edge=rgba("#0b0814"), trim=rgba("#7a6240"), trim_hi=rgba("#c79a5c"), trim_dk=rgba("#3f2e20"), inner=rgba("#a88a6a", 60), corner=rgba("#d9b070"), rivet=rgba("#f0d090")),
    }
    sc = schemes[kind]
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    arr = np.zeros((s, s, 4), dtype=np.float32)
    # 外轮廓圆角矩形（切 2px 角）
    for y in range(s):
        for x in range(s):
            cxn = min(x, s - 1 - x)
            cyn = min(y, s - 1 - y)
            if cxn + cyn < 2:
                continue
            t = y / (s - 1)
            col = mix((*sc["bg"], 255), (*sc["bg2"], 255), t)
            arr[y, x] = col
    # 石材/木纹噪点
    rng = random.Random(sum(ord(ch) for ch in kind) * 131)
    for _ in range(260):
        x, y = rng.randint(4, s - 5), rng.randint(4, s - 5)
        k = rng.choice((-9, -6, -4, 5, 8))
        arr[y, x, :3] = np.clip(arr[y, x, :3] + k, 0, 255)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)
    edge, trim, trim_hi, trim_dk, inner, corner, rivet = sc["edge"], sc["trim"], sc["trim_hi"], sc["trim_dk"], sc["inner"], sc["corner"], sc["rivet"]
    # 外边深色 + 内缩金属边（双线）
    d.rectangle([1, 1, s - 2, s - 2], outline=edge, width=2)
    d.rectangle([4, 4, s - 5, s - 5], outline=trim_dk, width=3)
    d.rectangle([5, 5, s - 6, s - 6], outline=trim, width=2)
    d.line([(6, 6), (s - 7, 6)], fill=trim_hi)
    d.line([(6, 6), (6, s - 7)], fill=trim_hi)
    d.line([(7, s - 7), (s - 7, s - 7)], fill=trim_dk)
    d.line([(s - 7, 7), (s - 7, s - 7)], fill=trim_dk)
    # 内描线
    d.rectangle([10, 10, s - 11, s - 11], outline=inner, width=1)
    d.line([(11, 11), (s - 12, 11)], fill=(255, 255, 255, 26))
    # 角饰：L 形金线 + 铆钉
    for cx, cy, sx, sy in ((4, 4, 1, 1), (s - 5, 4, -1, 1), (4, s - 5, 1, -1), (s - 5, s - 5, -1, -1)):
        d.line([(cx, cy + sy * 8), (cx, cy), (cx + sx * 8, cy)], fill=corner, width=2)
        px, py = cx + sx * 1, cy + sy * 1
        d.rectangle([min(px, px + sx), min(py, py + sy), max(px, px + sx), max(py, py + sy)], fill=rivet)
        d.point((px + sx, py + sy), fill=trim_dk)
    return img


def _hud_bar() -> Image.Image:
    """960×64 HUD 顶栏底图：暗石质面板 + 铜金双线 + 雕纹分隔。"""
    w, h = 960, 64
    rng = random.Random(4242)
    arr = np.zeros((h, w, 4), dtype=np.float32)
    top, mid, bot = np.array([30, 26, 46]), np.array([20, 18, 34]), np.array([13, 12, 24])
    for y in range(h):
        t = y / (h - 1)
        col = mix(tuple(top) + (255,), tuple(mid) + (255,), t / 0.55) if t < 0.55 else mix(tuple(mid) + (255,), tuple(bot) + (255,), (t - 0.55) / 0.45)
        arr[y, :, :] = col
    # 细微横向石纹
    for _ in range(1300):
        x, y = rng.randint(0, w - 1), rng.randint(2, h - 4)
        k = rng.choice((-7, -5, 5, 7, 10))
        arr[y, x, :3] = np.clip(arr[y, x, :3] + k, 0, 255)
    for _ in range(26):
        x, y = rng.randint(0, w - 40), rng.randint(4, h - 8)
        ln = rng.randint(6, 26)
        arr[y, x:x + ln, :3] = np.clip(arr[y, x:x + ln, :3] + rng.choice((-4, 4)), 0, 255)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)
    # 顶沿高光 & 底沿描边
    d.line([(0, 0), (w - 1, 0)], fill=rgba("#4a4263"))
    d.line([(0, 1), (w - 1, 1)], fill=rgba("#2e2844"))
    d.rectangle([0, 59, w - 1, 61], fill=rgba("#08060f"))
    d.line([(0, 58), (w - 1, 58)], fill=rgba("#8a6a42"))
    d.line([(0, 57), (w - 1, 57)], fill=rgba("#4a3828"))
    d.line([(0, 63), (w - 1, 63)], fill=rgba("#06040a"))
    # 雕纹竖向分隔（与 HUD 信息区对齐）
    for sx in (386, 512, 864):
        d.line([(sx, 5), (sx, 56)], fill=rgba("#3d3557"))
        d.line([(sx + 1, 5), (sx + 1, 56)], fill=rgba("#0d0a18"))
        for yy in (8, 52):
            d.polygon([(sx, yy - 3), (sx + 3, yy), (sx, yy + 3), (sx - 3, yy)], fill=rgba("#b98c4e"))
            d.point((sx, yy), fill=rgba("#ffe6a8"))
    # 底部铜边两端的菱形装饰
    for gx in (6, 480, 954):
        d.polygon([(gx, 56), (gx + 5, 59), (gx, 62), (gx - 5, 59)], fill=rgba("#b98c4e"))
        d.point((gx, 58), fill=rgba("#ffe6a8"))
    return img


# ----------------------------------------------------------------- 标题 Logo / 背景

FONT_PATH = REPO_ROOT / "game" / "assets" / "font" / "fusion-pixel-12px-proportional-zh_hans.ttf"
GLYPH_JSON = REPO_ROOT / "game" / "assets" / "font" / "bitmap5x7.json"


def _text_mask(text: str, font_size: int = 12) -> Image.Image:
    font = ImageFont.truetype(str(FONT_PATH), font_size)
    tmp = Image.new("L", (font_size * len(text) + 24, font_size * 2 + 12), 0)
    d = ImageDraw.Draw(tmp)
    d.text((4, 4), text, font=font, fill=255)
    bbox = tmp.getbbox()
    return tmp.crop(bbox) if bbox else tmp


def _dilate_mask(m: np.ndarray, r: int) -> np.ndarray:
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy > r * r + 1:
                continue
            sh = np.zeros_like(m)
            h, w = m.shape
            ys0, ys1 = max(0, dy), min(h, h + dy)
            xs0, xs1 = max(0, dx), min(w, w + dx)
            sh[ys0:ys1, xs0:xs1] = m[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
            out |= sh
    return out


def _logo() -> Image.Image:
    """标题像素艺术字：Fusion Pixel 12px ×6 最近邻放大 + 描边/投影/渐变/角花/英文副标。"""
    scale = 6
    text = "朵朵的结合"
    m = np.array(_text_mask(text)) > 100
    mh, mw = m.shape
    big = np.kron(m, np.ones((scale, scale), dtype=bool))
    bh, bw = big.shape
    W, H = 540, 132
    ox, oy = (W - bw) // 2, 8
    canvas = np.zeros((H, W, 4), dtype=np.float32)
    # 投影（偏移 +5,+6，深紫黑）
    shadow = np.zeros((H, W), dtype=bool)
    shadow[oy + 6 : oy + 6 + bh, ox + 4 : ox + 4 + bw] = big
    outline_big = _dilate_mask(big, 4)
    outline_canvas = np.zeros((H, W), dtype=bool)
    outline_canvas[oy:oy + bh, ox:ox + bw] = outline_big
    # 渐变字色
    pal = [rgba("#fff4f7"), rgba("#ffd2e0"), rgba("#ff9dbb"), rgba("#f66d96"), rgba("#d94a7c"), rgba("#b23466")]
    ys = np.arange(H)[:, None]
    xs = np.arange(W)[None, :]
    # 字内垂直渐变（相对字区域）
    t = np.clip((ys - oy) / max(1, bh - 1), 0, 1)
    fill_mask = np.zeros((H, W), dtype=bool)
    fill_mask[oy:oy + bh, ox:ox + bw] = big
    # 1) 投影
    canvas[shadow] = (18, 8, 26, 180)
    # 2) 外描边（深梅+内一圈深红）
    canvas[outline_canvas & ~fill_mask] = (44, 16, 42, 255)
    inner_line = np.zeros((H, W), dtype=bool)
    line_big = _dilate_mask(big, 1)
    inner_line[oy:oy + bh, ox:ox + bw] = line_big & ~big
    canvas[inner_line & ~fill_mask] = (120, 31, 70, 255)
    # 3) 填充渐变
    for i, yy in enumerate(np.nonzero(fill_mask.any(axis=1))[0]):
        tt = (yy - oy) / max(1, bh - 1)
        idx = min(len(pal) - 1, int(tt * len(pal)))
        canvas[yy, fill_mask[yy]] = pal[idx]
    # 4) 顶部高光边（字内像素上方为空 → 提亮）
    up_empty = fill_mask & ~np.roll(fill_mask, 1, axis=0)
    canvas[up_empty] = (255, 252, 253, 255)
    # 5) 底部暗边
    dn_empty = fill_mask & ~np.roll(fill_mask, -1, axis=0)
    canvas[dn_empty] = (170, 40, 96, 255)
    img = Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)
    # 6) 装饰：左侧小黄花、右侧小爱心与星星
    def flower(cx, cy, r=5):
        for k in range(5):
            a = -math.pi / 2 + k * math.tau / 5
            E(d, cx + math.cos(a) * r, cy + math.sin(a) * r, r * 0.82, r * 0.82, rgba("#ffd85c"))
        for k in range(5):
            a = -math.pi / 2 + k * math.tau / 5
            pixel(img, int(cx + math.cos(a) * r - 1), int(cy + math.sin(a) * r - 1), rgba("#fff2a6"))
        E(d, cx, cy, r * 0.62, r * 0.62, rgba("#ff9a3a"))
    flower(22, 40, 6)
    flower(516, 46, 5)
    for (sx, sy, r) in ((44, 18, 2), (496, 20, 2), (390, 12, 1), (150, 12, 1), (72, 72, 1), (470, 78, 1)):
        R(d, sx - r, sy, sx + r, sy, rgba("#fff0b8"))
        R(d, sx, sy - r, sx, sy + r, rgba("#fff0b8"))
    # 右侧小红心（像素）
    hx, hy = 498, 86
    heart_px = ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
    for ry, row in enumerate(heart_px):
        for rx, ch in enumerate(row):
            if ch == "1":
                d.point((hx + rx, hy + ry), fill=rgba("#ffd6e0") if ry < 2 else rgba("#ff6d92"))
    # 7) 英文副标题（5×7 位图字 ×2 + 描边）
    glyphs = json.loads(GLYPH_JSON.read_text(encoding="utf-8"))
    sub = "BINDING OF DUODUO"
    px_size = 2
    sub_w = len(sub) * 6 * px_size
    sx0 = (W - sub_w) // 2 + px_size
    sy0 = H - 22
    for i, ch in enumerate(sub):
        if ch == " ":
            continue
        rows = glyphs.get(ch.upper()) or glyphs.get(ch)
        if not rows:
            continue
        for ry, row in enumerate(rows):
            for rx, c in enumerate(row):
                if c != "1":
                    continue
                x = sx0 + i * 6 * px_size + rx * px_size
                y = sy0 + ry * px_size
                R(d, x - 1, y - 1, x + px_size, y + px_size, rgba("#2a1028"))
    for i, ch in enumerate(sub):
        if ch == " ":
            continue
        rows = glyphs.get(ch.upper()) or glyphs.get(ch)
        for ry, row in enumerate(rows):
            for rx, c in enumerate(row):
                if c != "1":
                    continue
                x = sx0 + i * 6 * px_size + rx * px_size
                y = sy0 + ry * px_size
                R(d, x, y, x + px_size - 1, y + px_size - 1, rgba("#ffe08a") if ry < 3 else rgba("#e8a84a"))
    # 副标题两侧菱形
    for dx in (sx0 - 16, sx0 + sub_w + 10):
        d.polygon([(dx, sy0 + 6), (dx + 5, sy0 + 11), (dx, sy0 + 16), (dx - 5, sy0 + 11)], fill=rgba("#ffd46a"))
        d.point((dx, sy0 + 11), fill=rgba("#fff6cc"))
    return img


def _title_bg() -> Image.Image:
    """960×540 标题背景：泥沼地窖大厅（砖墙 + 石地板 + 贴花 + 地面法阵 + 光晕 + 暗角）。"""
    W, H = 960, 540
    img = Image.new("RGBA", (W, H), rgba("#090610"))
    # 顶部 3 行砖墙（144px）
    wall_dir = OUT_DIR / "env"
    if not (wall_dir / "tile_wall_0.png").exists():
        return img
    walls = [Image.open(wall_dir / f"tile_wall_{v}.png").convert("RGBA") for v in range(6)]
    floors = [Image.open(wall_dir / f"tile_floor_{v}.png").convert("RGBA") for v in range(8)]
    rng = random.Random(2026)
    for r in range(3):
        for c in range(20):
            img.paste(walls[(c * 7 + r * 13 + 2) % 6], (c * 48, r * 48))
    # 墙脚压边
    trim_top = Image.open(wall_dir / "trim_top.png").convert("RGBA")
    trim_bottom = Image.open(wall_dir / "trim_bottom.png").convert("RGBA")
    for c in range(20):
        img.alpha_composite(trim_top, (c * 48, 96))
        img.alpha_composite(trim_bottom, (c * 48, 156))
    # 地板
    for r in range(8):
        for c in range(20):
            hv = ((c // 2) * 5 + (r // 2) * 11 + 3) % 8
            if (c + r) % 5 == 0:
                hv = (hv + 3) % 8
            img.paste(floors[hv], (c * 48, 156 + r * 48))
    # 装饰贴花（两侧多，中间留给标题/面板）
    def decal(name, x, y):
        nonlocal img
        src = Image.open(wall_dir / f"{name}.png").convert("RGBA")
        lay = new(W, H)
        lay.paste(src, (x, y))
        img = comp(img, lay)
    for name, x, y in (
        ("decal_puddle_0", 120, 440), ("decal_puddle_1", 700, 470), ("decal_moss_0", 60, 200), ("decal_moss_1", 820, 300),
        ("decal_moss_0", 640, 190), ("decal_crack_0", 200, 300), ("decal_crack_1", 690, 360), ("decal_rubble_0", 810, 430),
        ("decal_bones_0", 150, 340), ("decal_mushroom_0", 56, 470), ("decal_mushroom_0", 850, 214), ("decal_grate_0", 456, 452),
        ("decal_rubble_1", 90, 404),
    ):
        decal(name, x, y)
    # 两侧石柱
    corner_tex = Image.open(wall_dir / "corner_tl.png").convert("RGBA")
    for yy in range(144, 540, 48):
        img.paste(walls[1 if (yy // 48) % 2 else 3], (0, yy))
        img.paste(walls[2 if (yy // 48) % 2 else 0], (912, yy))
    for yy in range(156, 540, 48):
        img.paste(corner_tex if (yy // 48) % 2 else Image.open(wall_dir / "corner_bl.png").convert("RGBA"), (0, yy))
        img.paste(Image.open(wall_dir / "corner_tr.png").convert("RGBA") if (yy // 48) % 2 else Image.open(wall_dir / "corner_br.png").convert("RGBA"), (912, yy))
    # 光照：中心暖光 + 两侧烛光 + 四周暗角
    arr = np.array(img, dtype=np.float32)
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    # 中心地面暖光（椭圆）
    d2 = ((xs - 480) / 330.0) ** 2 + ((ys - 300) / 210.0) ** 2
    glow = np.clip(1.0 - d2, 0.0, 1.0) ** 1.6
    arr[..., 0] += glow * 52
    arr[..., 1] += glow * 34
    arr[..., 2] += glow * 12
    # 两侧火把光
    for tx, ty in ((100, 150), (860, 150)):
        dd = ((xs - tx) / 150.0) ** 2 + ((ys - ty - 40) / 170.0) ** 2
        g2 = np.clip(1.0 - dd, 0.0, 1.0) ** 1.8
        arr[..., 0] += g2 * 70
        arr[..., 1] += g2 * 38
        arr[..., 2] += g2 * 10
    # 暗角
    vd = ((xs - 480) / 540.0) ** 2 + ((ys - 280) / 320.0) ** 2
    vig = np.clip((vd - 0.35) / 0.8, 0.0, 1.0)
    arr[..., :3] *= (1.0 - vig[..., None] * 0.72)
    # 顶部区域压暗一点给 Logo 让位
    arr[:144, :, :3] *= 0.72
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    # 中央法阵（融合石纹的暗金圆环）
    lay = layer(W, H)
    d = ImageDraw.Draw(lay)
    cx, cy = 480, 300
    gold = (255, 196, 110, 58)
    for rr, wd in ((150, 3), (126, 2), (74, 2)):
        d.arc([cx - rr, cy - rr * 0.62, cx + rr, cy + rr * 0.62], 0, 360, fill=gold, width=wd)
    for k in range(12):
        a = k * math.tau / 12 + 0.26
        px, py = cx + math.cos(a) * 138, cy + math.sin(a) * 85.5
        d.rectangle([px - 3, py - 3, px + 3, py + 3], fill=(255, 196, 110, 80))
    img = comp(img, lay)
    return img


# ----------------------------------------------------------------- 生成

def generate() -> dict:
    stat = {"world": 0, "hud": 0, "panels": 0, "logo": 0}
    # 世界拾取物（原生逻辑尺寸，1:1）
    register("coin", _coin(36), subdir="pickups"); stat["world"] += 1
    register("bombPickup", _bomb(36), subdir="pickups"); stat["world"] += 1
    register("key", _key(36), subdir="pickups"); stat["world"] += 1
    register("heartItem", _heart(34, 32, palette={"top": rgba("#ffb4c6"), "mid": rgba("#ff5f80"), "bot": rgba("#d02a52")}), subdir="pickups"); stat["world"] += 1
    register("heartFull", _heart(30, 28), subdir="pickups"); stat["world"] += 1
    register("heartEmpty", _heart(30, 28, empty=True), subdir="pickups"); stat["world"] += 1
    register("tear", _orb(32, rgba("#5fc8ec"), rgba("#8fe4ff"), rgba("#d9f8ff"), rgba("#ffffff")), subdir="pickups"); stat["world"] += 1
    register("bulletPink", _orb(32, rgba("#ff4f96"), rgba("#ff8fbe"), rgba("#ffe0ee"), rgba("#ffffff")), subdir="pickups"); stat["world"] += 1
    register("bullet", _orb(32, rgba("#ff5a3c"), rgba("#ff9248"), rgba("#ffe07a"), rgba("#ffffff")), subdir="pickups"); stat["world"] += 1
    register("pedestal", _pedestal(), subdir="pickups"); stat["world"] += 1
    register("rock", _rock(0), subdir="pickups"); stat["world"] += 1
    register("rock2", _rock(1), subdir="pickups"); stat["world"] += 1
    register("mud", _mud(), subdir="pickups"); stat["world"] += 1
    register("grass", _grass(), subdir="pickups"); stat["world"] += 1
    register("chest", _chest(False), subdir="pickups"); stat["world"] += 1
    register("chestOpen", _chest(True), subdir="pickups"); stat["world"] += 1
    register("exit", _exit(), subdir="pickups"); stat["world"] += 1
    # HUD 专用小图标（24×24 原生）
    register("ui_coin", _coin(24), subdir="ui"); stat["hud"] += 1
    register("ui_bomb", _bomb(24), subdir="ui"); stat["hud"] += 1
    register("ui_key", _key(24), subdir="ui"); stat["hud"] += 1
    # 九宫格面板
    for kind in ("panel", "btn", "btn_hover", "btn_active", "chip"):
        register(f"ui_{kind}", _panel_tex(kind), subdir="ui")
        stat["panels"] += 1
    register("ui_hud_bar", _hud_bar(), subdir="ui"); stat["hud"] += 1
    # 标题
    register("logo_title", _logo(), subdir="ui"); stat["logo"] += 1
    register("ui_title_bg", _title_bg(), subdir="ui"); stat["logo"] += 1
    return stat


def build_preview():
    items = [("coin", "pickups"), ("bombPickup", "pickups"), ("key", "pickups"), ("heartItem", "pickups"), ("heartFull", "pickups"), ("heartEmpty", "pickups"),
             ("tear", "pickups"), ("bulletPink", "pickups"), ("bullet", "pickups"), ("pedestal", "pickups"), ("rock", "pickups"), ("rock2", "pickups"),
             ("mud", "pickups"), ("grass", "pickups"), ("chest", "pickups"), ("chestOpen", "pickups"), ("exit", "pickups"),
             ("ui_coin", "ui"), ("ui_bomb", "ui"), ("ui_key", "ui")]
    sheet = Image.new("RGBA", (10 * 60 + 16, 2 * 60 + 16), (44, 34, 44, 255))
    for i, (k, sub) in enumerate(items):
        src = Image.open(OUT_DIR / sub / f"{k}.png").convert("RGBA")
        sheet.alpha_composite(src, (10 + (i % 10) * 60, 8 + (i // 10) * 60))
    save_preview("preview_ui_icons", sheet, scale=3)
    pan = Image.new("RGBA", (64 * 5 + 24, 64 + 40), (44, 34, 44, 255))
    for i, kind in enumerate(("panel", "btn", "btn_hover", "btn_active", "chip")):
        src = Image.open(OUT_DIR / "ui" / f"ui_{kind}.png").convert("RGBA")
        pan.alpha_composite(src, (8 + i * 68, 8))
    save_preview("preview_ui_panels", pan, scale=3)
    logo = Image.open(OUT_DIR / "ui" / "logo_title.png").convert("RGBA")
    bg = Image.new("RGBA", logo.size, (20, 16, 30, 255))
    bg.alpha_composite(logo)
    save_preview("preview_logo", bg, scale=2)
    bg2 = Image.open(OUT_DIR / "ui" / "ui_title_bg.png").convert("RGBA")
    bg2.alpha_composite(logo, ((960 - logo.width) // 2, 6))
    save_preview("preview_title_bg", bg2)
    bar = Image.open(OUT_DIR / "ui" / "ui_hud_bar.png").convert("RGBA")
    save_preview("preview_hud_bar", bar)
