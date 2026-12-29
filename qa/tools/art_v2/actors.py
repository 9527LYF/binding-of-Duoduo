"""角色与敌人像素美术（art_v2）：4 名角色 24 帧 + 1-1 敌人池 12 帧。

画布规范：1 美术像素 = 1 逻辑像素；角色 78×84，d=3（size_of=26×28，×CHAR_SCALE 3 → 78×84）；
敌人 64~80px，d=4（size_of = art/4，×ENEMY_SCALE 4 → 原生 1:1）。
"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image, ImageDraw

from .core import (
    layer, new, comp, clip, over_clipped, outline, rim_light, pixel, save_preview,
    rgba, mix, lighten, darken, register,
)

INK = rgba("#241522")
WARM_RIM = (255, 226, 168)


def E(d, cx, cy, rx, ry, fill):
    d.ellipse([round(cx - rx), round(cy - ry), round(cx + rx) - 1, round(cy + ry) - 1], fill=fill)


def R(d, x0, y0, x1, y1, fill):
    d.rectangle([round(x0), round(y0), round(x1), round(y1)], fill=fill)


def POLY(d, pts, fill):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=fill)


def L(d, pts, fill, width=1):
    d.line([(round(x), round(y)) for x, y in pts], fill=fill, width=width)


def tint(img, color, alpha, fn):
    """在当前剪影内叠一层带透明度的色块（用于阴影/高光/腮红）。"""
    lay = layer(img.width, img.height)
    fn(ImageDraw.Draw(lay))
    arr = np.array(lay, dtype=np.float32)
    base = np.array(img, dtype=np.float32)
    arr[..., 3] = arr[..., 3] * (base[..., 3] / 255.0) * (alpha / 255.0)
    return comp(img, Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA"))


def squash_bottom(img: Image.Image, sx: float, sy: float, baseline: float = 82.0) -> Image.Image:
    w, h = img.size
    rw, rh = max(1, round(w * sx)), max(1, round(h * sy))
    r = img.resize((rw, rh), Image.NEAREST)
    out = new(w, h)
    px = round(w / 2 - rw / 2)
    py = round(baseline - (baseline - h) * sy - rh)
    out.alpha_composite(r, (max(0, px) if px >= 0 else 0, max(0, py) if py >= 0 else 0),
                        (max(0, -px), max(0, -py)))
    return out


def fade(img: Image.Image, a: float) -> Image.Image:
    arr = np.array(img, dtype=np.float32)
    arr[..., 3] *= a
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


# ====================================================================== 角色

def hero_pose(frame: int) -> dict:
    if frame < 4:  # 待机：呼吸 + 第 2 帧眨眼
        return dict(mode="idle", k=frame, bob=[0, -1, 0, 1][frame], eyes="closed" if frame == 2 else "open", arm=0, leg=0, dx=0)
    if frame < 12:  # 行走 8 帧
        w = frame - 4
        ph = w / 8.0 * 2 * math.pi
        s = math.sin(ph)
        return dict(mode="walk", k=w, bob=-round(abs(math.sin(ph)) * 2.2), eyes="open", arm=round(s * 3), leg=round(s * 4.2), s=s, dx=0)
    if frame < 15:  # 攻击/射击 3 帧：后坐 → 回弹
        k = frame - 12
        return dict(mode="shoot", k=k, dx=[-2, -1, 0][k], bob=[0, 1, 0][k], eyes="open", arm=[5, 4, 2][k], leg=0,
                    squash=[(1.07, 0.93), (1.03, 0.97), (0.98, 1.02)][k])
    if frame == 15:  # 受击
        return dict(mode="hurt", k=0, dx=2, bob=1, eyes="hurt", arm=-3, leg=-1, squash=(0.94, 1.06))
    if frame < 20:  # 倒地 4 帧：逐帧压扁下沉
        k = frame - 16
        return dict(mode="die", k=k, dx=1, bob=1, eyes="dead", arm=-2, leg=-2,
                    squash=[(1.08, 0.80), (1.16, 0.56), (1.22, 0.34), (1.24, 0.20)][k], fade=[1.0, 0.96, 0.88, 0.78][k])
    k = frame - 20  # 施放/大招 4 帧
    return dict(mode="cast", k=k, bob=[-1, -2, -1, 0][k], dx=0, eyes="happy" if k == 3 else "open", arm=[-4, -6, -5, -2][k], leg=0,
                squash=[(0.97, 1.04), (0.94, 1.08), (0.97, 1.04), (1.05, 0.96)][k])


def _eyes(d, img, cx_l, cx_r, cy, kind, eye_col=INK, white=(255, 248, 240, 255), gap=20, w=6, h=8):
    """通用大眼睛（带高光/闭眼/笑眼/受击/倒地）。"""
    cx_l, cx_r = cx_l, cx_r
    if kind == "open":
        for cx in (cx_l, cx_r):
            E(d, cx, cy, w / 2, h / 2, eye_col)
            R(d, cx - w / 2 + 1, cy - h / 2 + 1, cx - w / 2 + 2, cy - h / 2 + 2, white)
            pixel(img, cx + w / 2 - 2, cy + h / 2 - 3, (220, 190, 220, 255))
    elif kind == "closed":
        for cx in (cx_l, cx_r):
            L(d, [(cx - w / 2, cy + 1), (cx, cy + 2), (cx + w / 2, cy + 1)], eye_col, 2)
    elif kind == "happy":
        for cx in (cx_l, cx_r):
            L(d, [(cx - w / 2, cy + 1), (cx - w / 4, cy - 2), (cx, cy - 1), (cx + w / 4, cy - 2), (cx + w / 2, cy + 1)], eye_col, 2)
    elif kind == "hurt":
        L(d, [(cx_l - 3, cy - 3), (cx_l + 2, cy), (cx_l - 3, cy + 3)], eye_col, 2)
        L(d, [(cx_r + 3, cy - 3), (cx_r - 2, cy), (cx_r + 3, cy + 3)], eye_col, 2)
    elif kind == "dead":
        for cx in (cx_l, cx_r):
            L(d, [(cx - 3, cy - 3), (cx + 3, cy + 3)], eye_col, 2)
            L(d, [(cx + 3, cy - 3), (cx - 3, cy + 3)], eye_col, 2)


def _blush(img, pts, col=(255, 120, 150), a=95):
    def fn(dd):
        for (bx, by) in pts:
            dd.ellipse([bx - 5, by - 2, bx + 4, by + 2], fill=rgba(col, 255))
    return tint(img, col, a, fn)


def draw_duoduo(img, po):
    """朵朵：粉猪 + 黄花 + 青绿背带裤（朝右，F 变体由镜像生成）。"""
    d = ImageDraw.Draw(img)
    PINK, PINK_L, PINK_D, PINK_DD = rgba("#ff9cbb"), rgba("#ffc6d6"), rgba("#df6f97"), rgba("#b04a76")
    SNOUT, NOSE = rgba("#ffb5c8"), rgba("#a83e68")
    TEAL, TEAL_L, TEAL_D, TEAL_DD = rgba("#2ec0a8"), rgba("#6ce6d0"), rgba("#1d8e82"), rgba("#145f5e")
    YEL, YEL_L, YEL_D = rgba("#ffd85c"), rgba("#fff2a6"), rgba("#e0a138")
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    # 脚（小短靴）
    for i, (fx, off) in enumerate(((cx - 11, -leg), (cx + 11, leg))):
        fy = 78 + min(0, -abs(off) // 2) + (0 if by >= 0 else 0)
        E(d, fx + off * 0.4, fy, 7, 4.6, TEAL_D)
        E(d, fx + off * 0.4 - 1, fy - 1, 5, 2.4, TEAL)
        R(d, fx + off * 0.4 - 6, fy + 3, fx + off * 0.4 + 5, fy + 4, TEAL_DD)
    # 身体（背带裤）
    R(d, cx - 19, 52 + by, cx + 18, 74 + by, TEAL)
    E(d, cx, 74 + by, 19.5, 5.5, TEAL_D)
    E(d, cx - 1, 66 + by, 17, 11, TEAL)
    E(d, cx - 3, 70 + by, 12, 6, TEAL_D)
    R(d, cx - 14, 50 + by, cx - 11, 60 + by, TEAL_D)  # 左背带
    R(d, cx + 11, 50 + by, cx + 14, 60 + by, TEAL_D)  # 右背带
    R(d, cx - 2, 58 + by, cx + 1, 72 + by, TEAL_DD)   # 门襟
    R(d, cx + 3, 64 + by, cx + 11, 66 + by, TEAL_DD)  # 口袋
    R(d, cx + 4, 62 + by, cx + 10, 62 + by, TEAL_L)
    for bx in (cx - 12, cx + 12):  # 黄铜扣
        E(d, bx, 56 + by, 2.2, 2.2, YEL)
        pixel(img, bx - 1, 55 + by, YEL_L)
    R(d, cx - 8, 74 + by, cx + 7, 75 + by, TEAL_L)
    # 手
    E(d, cx - 21 - arm * 0.5, 60 + by + arm * 0.6, 6, 5.2, PINK)
    E(d, cx + 21 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 59 + by - max(0, arm) * 1.1, 6, 5.2, PINK)
    E(d, cx - 22 - arm * 0.5, 62 + by + arm * 0.6, 4, 2.5, PINK_D)
    E(d, cx + 21 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 60.5 + by - max(0, arm) * 1.1, 4, 2.5, PINK_D)
    # 耳朵
    hy = 37 + by
    POLY(d, [(cx - 24, hy - 12), (cx - 23, hy - 29), (cx - 10, hy - 20)], PINK)
    POLY(d, [(cx + 24, hy - 12), (cx + 23, hy - 29), (cx + 10, hy - 20)], PINK)
    POLY(d, [(cx - 21, hy - 16), (cx - 21, hy - 25), (cx - 14, hy - 20)], PINK_D)
    POLY(d, [(cx + 21, hy - 16), (cx + 21, hy - 25), (cx + 14, hy - 20)], PINK_D)
    # 头
    E(d, cx, hy, 26, 23, PINK)
    img = tint(img, PINK_D, 120, lambda dd: dd.ellipse([cx - 12, hy + 3, cx + 27, hy + 24], fill=rgba(PINK_D)))
    img = tint(img, PINK_L, 130, lambda dd: dd.ellipse([cx - 23, hy - 22, cx - 4, hy - 10], fill=rgba(PINK_L)))
    d = ImageDraw.Draw(img)
    # 腮红
    img = _blush(img, [(cx - 18, hy + 9), (cx + 18, hy + 9)])
    d = ImageDraw.Draw(img)
    # 眼睛（朝右略微偏右）
    _eyes(d, img, cx - 9, cx + 10, hy - 1, po["eyes"], gap=19, w=7, h=10)
    # 猪鼻
    E(d, cx + 1, hy + 10, 9.5, 6.8, SNOUT)
    E(d, cx + 1, hy + 12.5, 8, 3.5, PINK_D)
    E(d, cx + 1, hy + 9, 8.5, 5.2, SNOUT)
    R(d, cx - 4, hy + 8, cx - 2, hy + 11, NOSE)
    R(d, cx + 3, hy + 8, cx + 5, hy + 11, NOSE)
    R(d, cx - 2, hy + 6, cx + 2, hy + 6, PINK_L)
    # 黄花（左耳上方，随头部浮动）
    fx, fy = cx - 18, hy - 22
    for k in range(5):
        a = -math.pi / 2 + k * math.tau / 5
        E(d, fx + math.cos(a) * 5.2, fy + math.sin(a) * 5.2, 4.2, 4.2, YEL)
    for k in range(5):
        a = -math.pi / 2 + k * math.tau / 5
        pixel(img, fx + math.cos(a) * 5.2 - 1.4, fy + math.sin(a) * 5.2 - 1.4, YEL_L)
    E(d, fx, fy, 3.6, 3.6, YEL_D)
    E(d, fx - 0.6, fy - 0.8, 1.8, 1.8, rgba("#ff9a3a"))
    return img


def draw_landou(img, po):
    """蓝豆：蓝色豆子 + 叶芽 + 橙围巾。"""
    d = ImageDraw.Draw(img)
    BLUE, BLUE_L, BLUE_D, BLUE_DD = rgba("#59b8ff"), rgba("#a6ddff"), rgba("#2f7fd8"), rgba("#1e57a6")
    BELLY = rgba("#9fe0ff")
    ORANGE, ORANGE_L, ORANGE_D = rgba("#ff9a4a"), rgba("#ffc37a"), rgba("#d96a2a")
    GREEN, GREEN_L, GREEN_D = rgba("#7bd957"), rgba("#b8f284"), rgba("#459a3c")
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    # 脚
    for fx, off in ((cx - 10, -leg), (cx + 10, leg)):
        E(d, fx + off * 0.4, 78, 6.5, 4.4, BLUE_D)
        E(d, fx + off * 0.4 - 1, 77, 4, 2, BLUE)
        R(d, fx + off * 0.4 - 5, 80, fx + off * 0.4 + 5, 81, BLUE_DD)
    # 围巾飘带（在身体后侧/右侧飘动）
    tail = math.sin(po.get("k", 0) * 1.1 + (1.2 if po["mode"] == "walk" else 0.2)) * 3.5
    POLY(d, [(cx + 13, 54 + by), (cx + 27, 58 + by + tail), (cx + 26, 64 + by + tail), (cx + 12, 60 + by)], ORANGE_D)
    POLY(d, [(cx + 13, 54 + by), (cx + 26, 57 + by + tail), (cx + 25, 60 + by + tail), (cx + 12, 57 + by)], ORANGE)
    # 手
    E(d, cx - 22 - arm * 0.5, 56 + by + arm * 0.6, 6, 5.4, BLUE)
    E(d, cx + 22 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 55 + by - max(0, arm) * 1.1, 6, 5.4, BLUE)
    E(d, cx - 23 - arm * 0.5, 58 + by + arm * 0.6, 4, 2.4, BLUE_D)
    # 身体（豆形）
    E(d, cx, 50 + by, 24.5, 29.5, BLUE)
    E(d, cx - 2, 64 + by, 16, 12, BELLY)
    img = tint(img, BLUE_D, 130, lambda dd: dd.ellipse([cx - 10, 54 + by, cx + 27, 84], fill=rgba(BLUE_D)))
    img = tint(img, BLUE_L, 150, lambda dd: dd.ellipse([cx - 24, 26 + by, cx - 6, 52 + by], fill=rgba(BLUE_L)))
    d = ImageDraw.Draw(img)
    # 叶芽
    ty = 22 + by
    R(d, cx - 1, ty - 8, cx + 1, ty, GREEN_D)
    POLY(d, [(cx, ty - 6), (cx - 13, ty - 13), (cx - 17, ty - 8), (cx - 8, ty - 4)], GREEN)
    POLY(d, [(cx, ty - 6), (cx + 13, ty - 14), (cx + 17, ty - 9), (cx + 8, ty - 4)], GREEN)
    L(d, [(cx - 13, ty - 11), (cx - 3, ty - 6)], GREEN_L, 1)
    L(d, [(cx + 13, ty - 12), (cx + 4, ty - 6)], GREEN_L, 1)
    E(d, cx + 14, ty - 12, 1.6, 1.6, GREEN_L)
    # 围巾（脖子）
    R(d, cx - 19, 52 + by, cx + 19, 58 + by, ORANGE)
    R(d, cx - 18, 52 + by, cx + 18, 54 + by, ORANGE_L)
    R(d, cx - 18, 58 + by, cx + 18, 59 + by, ORANGE_D)
    E(d, cx + 14, 56 + by, 5, 4, ORANGE_L)
    img = _blush(img, [(cx - 15, 41 + by), (cx + 15, 41 + by)])
    d = ImageDraw.Draw(img)
    _eyes(d, img, cx - 9, cx + 10, 36 + by, po["eyes"], w=7, h=10)
    # 嘴
    L(d, [(cx - 3, 45 + by), (cx, 47 + by), (cx + 4, 45 + by)], rgba("#173a6e"), 1)
    if po["mode"] in ("hurt", "die"):
        E(d, cx + 1, 46 + by, 2.4, 2.8, rgba("#173a6e"))
    return img


def draw_juanjuan(img, po):
    """卷卷：紫云羊 + 弯角 + 绿背带裤。"""
    d = ImageDraw.Draw(img)
    WOOL, WOOL_L, WOOL_D, WOOL_DD = rgba("#c7a2ff"), rgba("#e9d8ff"), rgba("#9470e2"), rgba("#6c4bc0")
    FACE, FACE_D = rgba("#ffe5d0"), rgba("#ecc0a8")
    HORN, HORN_L, HORN_D = rgba("#f2c25c"), rgba("#ffe59a"), rgba("#b9863c")
    GREEN, GREEN_L, GREEN_D, GREEN_DD = rgba("#46c26c"), rgba("#84e69c"), rgba("#2c8f55"), rgba("#1d6440")
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    # 脚
    for fx, off in ((cx - 10, -leg), (cx + 10, leg)):
        E(d, fx + off * 0.4, 78, 6.5, 4.4, GREEN_D)
        E(d, fx + off * 0.4 - 1, 77, 4, 2, GREEN)
        R(d, fx + off * 0.4 - 5, 80, fx + off * 0.4 + 5, 81, GREEN_DD)
    # 手（紫色小蹄）
    E(d, cx - 21 - arm * 0.5, 62 + by + arm * 0.6, 5.6, 5, WOOL_D)
    E(d, cx + 21 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 61 + by - max(0, arm) * 1.1, 5.6, 5, WOOL_D)
    # 身体（背带裤）
    E(d, cx, 67 + by, 19, 12.5, GREEN)
    E(d, cx, 74 + by, 18, 5.5, GREEN_D)
    R(d, cx - 2, 60 + by, cx + 1, 73 + by, GREEN_DD)
    for bx in (cx - 10, cx + 10):
        E(d, bx, 61 + by, 2.2, 2.2, HORN_L)
        E(d, bx, 61.5 + by, 1.2, 1.2, HORN_D)
    R(d, cx - 14, 59 + by, cx - 11, 64 + by, GREEN_D)
    R(d, cx + 11, 59 + by, cx + 14, 64 + by, GREEN_D)
    # 羊毛云团
    hy = 34 + by
    puffs = [(-21, -6, 10), (-15, -17, 10), (0, -21, 11), (15, -17, 10), (21, -6, 10), (-22, 8, 10), (22, 8, 10), (-11, 11, 10), (11, 11, 10)]
    for ox, oy, r in puffs:
        E(d, cx + ox, hy + oy, r, r, WOOL)
    E(d, cx, hy, 23, 19, WOOL)
    img = tint(img, WOOL_D, 125, lambda dd: dd.ellipse([cx - 8, hy + 6, cx + 34, hy + 32], fill=rgba(WOOL_D)))
    for ox, oy, r in [(-16, -18, 5), (-4, -23, 6), (10, -20, 5), (-22, -6, 4)]:
        img = tint(img, WOOL_L, 190, lambda dd, ox=ox, oy=oy, r=r: dd.ellipse([cx + ox - r, hy + oy - r * 0.8, cx + ox + r, hy + oy + r * 0.5], fill=rgba(WOOL_L)))
    d = ImageDraw.Draw(img)
    # 羊角（两侧螺旋）
    for sgn in (-1, 1):
        hx, hyy = cx + sgn * 25, hy - 10
        E(d, hx, hyy, 8.5, 8.5, HORN_D)
        E(d, hx, hyy, 7, 7, HORN)
        L(d, [(hx + sgn * 4, hyy - 3), (hx, hyy - 1), (hx + sgn * 1, hyy + 3), (hx + sgn * 4, hyy + 1)], HORN_D, 2)
        pixel(img, hx - 2, hyy - 4, HORN_L)
    # 脸
    E(d, cx, hy + 5, 16, 14.5, FACE)
    E(d, cx, hy + 15, 13, 5, FACE_D)
    E(d, cx, hy + 5, 16, 14.5, FACE)
    # 头顶小卷毛
    E(d, cx - 4, hy - 10, 5, 4, WOOL_L)
    E(d, cx + 4, hy - 11, 5, 4, WOOL)
    img = _blush(img, [(cx - 12, hy + 10), (cx + 12, hy + 10)])
    d = ImageDraw.Draw(img)
    _eyes(d, img, cx - 7, cx + 7, hy + 4, po["eyes"], eye_col=rgba("#2a1a3a"), w=5.5, h=8)
    L(d, [(cx - 2, hy + 12), (cx, hy + 13), (cx + 2, hy + 12)], rgba("#8f4a62"), 1)
    return img


def draw_tangtang(img, po):
    """糖糖：棕发男孩 + 黄雨衣 + 斜挎包。"""
    d = ImageDraw.Draw(img)
    HAIR, HAIR_L, HAIR_D = rgba("#8b5a3a"), rgba("#b98355"), rgba("#58351f")
    SKIN, SKIN_D = rgba("#ffe1c4"), rgba("#e8b997")
    COAT, COAT_L, COAT_D, COAT_DD = rgba("#ffd44a"), rgba("#fff0a0"), rgba("#dba52f"), rgba("#a97822")
    BAG, BAG_L, BAG_D = rgba("#a8683f"), rgba("#d1935e"), rgba("#6a3c26")
    BOOT, BOOT_D = rgba("#4f7ed6"), rgba("#2f559e")
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    # 雨靴
    for fx, off in ((cx - 10, -leg), (cx + 10, leg)):
        E(d, fx + off * 0.4, 78, 6.8, 4.6, BOOT)
        E(d, fx + off * 0.4 - 1, 77, 4, 2, rgba("#8fb4ff"))
        R(d, fx + off * 0.4 - 6, 80, fx + off * 0.4 + 6, 81, BOOT_D)
    # 雨衣下摆（A 字）
    POLY(d, [(cx - 15, 52 + by), (cx + 15, 52 + by), (cx + 22, 76 + by), (cx - 22, 76 + by)], COAT)
    E(d, cx, 76 + by, 22, 4, COAT_D)
    POLY(d, [(cx - 2, 54 + by), (cx + 2, 54 + by), (cx + 3, 76 + by), (cx - 3, 76 + by)], COAT_L)
    R(d, cx, 56 + by, cx + 1, 74 + by, COAT_D)
    for byy in (60, 67, 73):
        E(d, cx + 4, byy + by, 1.8, 1.8, COAT_DD)
        pixel(img, cx + 3, byy - 1 + by, COAT_L)
    img = tint(img, COAT_D, 120, lambda dd: dd.polygon([(cx + 6, 52 + by), (cx + 26, 80 + by), (cx + 8, 80 + by)], fill=rgba(COAT_D)))
    d = ImageDraw.Draw(img)
    # 袖子/手
    E(d, cx - 20 - arm * 0.5, 59 + by + arm * 0.6, 6, 6, COAT)
    E(d, cx + 20 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 58 + by - max(0, arm) * 1.1, 6, 6, COAT)
    E(d, cx - 21 - arm * 0.5, 63 + by + arm * 0.6, 4.2, 4.2, SKIN)
    E(d, cx + 21 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 62 + by - max(0, arm) * 1.1, 4.2, 4.2, SKIN)
    # 斜挎包带（从右肩到左胯）
    L(d, [(cx + 12, 50 + by), (cx - 14, 68 + by)], BAG_D, 3)
    L(d, [(cx + 12, 49 + by), (cx - 14, 67 + by)], BAG_L, 1)
    # 包（左胯）
    R(d, cx - 27, 62 + by, cx - 11, 75 + by, BAG)
    R(d, cx - 27, 62 + by, cx - 11, 66 + by, BAG_L)
    R(d, cx - 27, 66 + by, cx - 11, 67 + by, BAG_D)
    R(d, cx - 21, 67 + by, cx - 17, 70 + by, rgba("#ffd46a"))
    E(d, cx - 26, 64 + by, 3, 3, BAG_D)
    img = tint(img, BAG_D, 110, lambda dd: dd.rectangle([cx - 14, 64 + by, cx - 11, 76 + by], fill=rgba(BAG_D)))
    d = ImageDraw.Draw(img)
    # 兜帽（脖子一圈）
    E(d, cx, 52 + by, 19, 6.5, COAT_D)
    E(d, cx, 50 + by, 18, 5, COAT)
    # 头
    hy = 34 + by
    E(d, cx, hy, 18, 17, SKIN)
    E(d, cx - 2, hy + 10, 12, 5, SKIN_D)
    E(d, cx, hy, 18, 17, SKIN)
    # 头发（棕色蘑菇头 + 刘海 + 呆毛）
    POLY(d, [(cx - 19, hy + 2), (cx - 20, hy - 10), (cx - 12, hy - 19), (cx, hy - 22), (cx + 12, hy - 19), (cx + 20, hy - 10), (cx + 19, hy + 2),
             (cx + 13, hy - 5), (cx + 8, hy - 1), (cx + 3, hy - 6), (cx - 3, hy - 2), (cx - 9, hy - 7), (cx - 14, hy - 2)], HAIR)
    L(d, [(cx + 1, hy - 22), (cx + 4, hy - 27), (cx + 8, hy - 25)], HAIR, 2)
    E(d, cx - 10, hy - 15, 6, 3.5, HAIR_L)
    img = tint(img, HAIR_D, 130, lambda dd: dd.ellipse([cx + 2, hy - 16, cx + 24, hy + 6], fill=rgba(HAIR_D)))
    d = ImageDraw.Draw(img)
    img = _blush(img, [(cx - 13, hy + 7), (cx + 12, hy + 7)])
    d = ImageDraw.Draw(img)
    _eyes(d, img, cx - 7, cx + 8, hy + 2, po["eyes"], eye_col=rgba("#2b1a20"), w=6, h=8.5)
    L(d, [(cx - 3, hy + 9), (cx, hy + 11), (cx + 4, hy + 9)], rgba("#a34c52"), 1)
    if po["mode"] in ("hurt", "die"):
        E(d, cx + 1, hy + 10, 2.2, 2.6, rgba("#5a2a30"))
    return img


# 2026-12-29 需求更新：第 2/3/4 名角色换新形象（键名沿用旧 id 以保持确定性/存档/回放兼容）。
# heroLandou → 紫黄（黑牛）；heroJuanjuan → 公爵（海星公爵）；heroTangtang → 阳阴（黑框眼镜奶龙）。
from .heroes_v2 import draw_zihuang, draw_duke, draw_yangyin  # noqa: E402

HERO_SPECS = {
    "heroDuoduo": draw_duoduo,
    "heroLandou": draw_zihuang,
    "heroJuanjuan": draw_duke,
    "heroTangtang": draw_yangyin,
}


def render_hero(fn, frame: int) -> Image.Image:
    po = hero_pose(frame)
    img = new(78, 84)
    img = fn(img, po)
    if po.get("squash"):
        sx, sy = po["squash"]
        img = squash_bottom(img, sx, sy, baseline=83.0)
    if po.get("fade", 1.0) < 1.0:
        img = fade(img, po["fade"])
    img = rim_light(img, WARM_RIM, 0.30)
    img = outline(img, INK, thresh=96)
    # 施放火花（描边后绘制，保证亮色通透）
    if po["mode"] == "cast":
        k = po["k"]
        lay = layer(78, 84)
        dd = ImageDraw.Draw(lay)
        cols = [rgba("#ffe27a"), rgba("#ffb0d0"), rgba("#9fe8ff")]
        count = [2, 4, 5, 8][k]
        rng = random.Random(77 + k)
        for i in range(count):
            ang = i * math.tau / count + k * 0.5
            rr = [26, 30, 34, 38][k]
            sx, sy = 39 + math.cos(ang) * rr, 42 + math.sin(ang) * rr * 0.9
            c = cols[i % 3]
            r = 2 if i % 2 == 0 else 1
            R(dd, sx - r, sy, sx + r, sy, c)
            R(dd, sx, sy - r, sx, sy + r, c)
        img = comp(img, lay)
    return img


# ====================================================================== 敌人

def enemy_pose(frame: int, moving: bool = True) -> dict:
    """12 帧：0-3 待机，4-7 移动，8-9 蓄力/攻击，10 特殊，11 受击/消亡。"""
    if frame < 4:
        return dict(mode="idle", k=frame, bob=[0, -1, 0, 1][frame], eyes="closed" if frame == 2 else "open")
    if frame < 8:
        k = frame - 4
        ph = k / 4.0 * math.tau
        return dict(mode="move", k=k, bob=-round(abs(math.sin(ph)) * 2), s=math.sin(ph), eyes="open")
    if frame < 10:
        return dict(mode="windup", k=frame - 8, bob=1, eyes="angry", s=0.0)
    if frame == 10:
        return dict(mode="special", k=0, bob=-2, eyes="angry", s=0.0)
    return dict(mode="hit", k=0, bob=2, eyes="hurt", s=0.0)


def _enemy_finish(img: Image.Image, po: dict, rim: float = 0.24) -> Image.Image:
    if po["mode"] == "hit":
        img = fade(img, 0.55)
        # 受击闪白
        arr = np.array(img, dtype=np.float32)
        arr[..., 0] = arr[..., 0] * 0.45 + 255 * 0.55
        arr[..., 1] = arr[..., 1] * 0.45 + 235 * 0.55
        arr[..., 2] = arr[..., 2] * 0.45 + 220 * 0.55
        img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    img = rim_light(img, WARM_RIM, rim)
    return outline(img, INK, thresh=96)


def draw_piglet(po):
    """泥沼小猪（64×64）：圆滚野猪 + 小獠牙 + 泥斑；蓄力时前倾喷气。"""
    img = new(64, 64)
    d = ImageDraw.Draw(img)
    PIG, PIG_L, PIG_D, PIG_DD = rgba("#c96d84"), rgba("#f2a3b4"), rgba("#92455f"), rgba("#663046")
    SNOUT, NOSE = rgba("#f4a9b6"), rgba("#7c3550")
    TUSK, TUSK_D = rgba("#fff0d0"), rgba("#d9bf94")
    MUD = rgba("#6f5a3a")
    by = po["bob"]
    s = po.get("s", 0.0)
    lean = 4 if po["mode"] == "windup" else (2 if po["mode"] == "special" else 0)
    cx, cy = 31 + lean + (1 if po["mode"] == "move" else 0), 36 + by
    # 腿（4 条短腿交替）
    for i, lx in enumerate((cx - 16, cx - 7, cx + 9, cx + 17)):
        dy = round(s * 3) * (1 if i % 2 == 0 else -1) if po["mode"] == "move" else 0
        R(d, lx, cy + 13, lx + 5, 56 + dy, PIG_DD if i % 2 else PIG_D)
        R(d, lx, 55 + dy, lx + 5, 57 + dy, rgba("#3f1f30"))
    # 尾巴卷
    d.arc([cx - 34, cy - 6, cx - 22, cy + 6], 60, 330, fill=PIG_D, width=3)
    # 身体
    E(d, cx, cy, 23, 18.5, PIG)
    img = tint(img, PIG_D, 125, lambda dd: dd.ellipse([cx - 8, cy + 2, cx + 30, cy + 26], fill=rgba(PIG_D)))
    img = tint(img, PIG_L, 160, lambda dd: dd.ellipse([cx - 21, cy - 16, cx - 4, cy - 3], fill=rgba(PIG_L)))
    img = tint(img, MUD, 170, lambda dd: (dd.ellipse([cx - 20, cy + 4, cx - 10, cy + 11], fill=rgba(MUD)), dd.ellipse([cx + 9, cy + 9, cx + 17, cy + 14], fill=rgba(MUD))))
    d = ImageDraw.Draw(img)
    # 耳朵
    hy = cy - 10
    POLY(d, [(cx - 13, hy - 8), (cx - 8, hy - 20), (cx - 1, hy - 12)], PIG_D)
    POLY(d, [(cx + 8, hy - 8), (cx + 14, hy - 20), (cx + 19, hy - 10)], PIG_D)
    POLY(d, [(cx - 9, hy - 10), (cx - 7, hy - 17), (cx - 3, hy - 12)], PIG_DD)
    # 头（略偏右前方）
    hx = cx + 8
    E(d, hx, hy + 4, 16, 14.5, PIG)
    E(d, hx - 4, hy + 10, 11, 5, PIG_D)
    E(d, hx, hy + 4, 16, 14.5, PIG)
    # 眼睛（怒眉）
    if po["eyes"] == "closed":
        L(d, [(hx - 9, hy + 1), (hx - 3, hy + 2), (hx - 6, hy + 3)], INK, 2)
        L(d, [(hx + 6, hy + 1), (hx + 10, hy + 2), (hx + 7, hy + 3)], INK, 2)
    else:
        E(d, hx - 5, hy + 3, 3.2, 3.8, INK)
        E(d, hx + 5, hy + 3, 3.2, 3.8, INK)
        pixel(img, hx - 6, hy + 1, (255, 250, 235, 255))
        pixel(img, hx + 4, hy + 1, (255, 250, 235, 255))
        L(d, [(hx - 10, hy - 4), (hx - 2, hy - 1)], PIG_DD, 2)
        L(d, [(hx + 10, hy - 4), (hx + 2, hy - 1)], PIG_DD, 2)
    # 猪鼻
    E(d, hx + 2, hy + 10, 8, 6, SNOUT)
    E(d, hx + 2, hy + 12, 6.5, 3, PIG_D)
    E(d, hx + 2, hy + 9.4, 7, 4.6, SNOUT)
    R(d, hx - 1, hy + 8, hx, hy + 11, NOSE)
    R(d, hx + 4, hy + 8, hx + 5, hy + 11, NOSE)
    # 獠牙
    POLY(d, [(hx - 5, hy + 13), (hx - 8, hy + 16), (hx - 8, hy + 11)], TUSK)
    POLY(d, [(hx + 9, hy + 13), (hx + 12, hy + 16), (hx + 12, hy + 11)], TUSK)
    pixel(img, hx - 7, hy + 15, TUSK_D)
    # 蓄力喷气
    if po["mode"] in ("windup", "special"):
        for i, (px, py, r) in enumerate(((hx + 18, hy + 10, 2.6), (hx + 23, hy + 7, 2.0), (hx + 21, hy + 13, 1.6))):
            E(d, px + (2 if po["mode"] == "special" else 0), py, r, r, rgba("#fff3e0", 230))
    if po["mode"] == "special":
        for k in range(3):
            L(d, [(cx - 26, cy - 8 + k * 7), (cx - 32, cy - 10 + k * 7)], rgba("#ffe2a0"), 2)
    return _enemy_finish(img, po)


def draw_ducky(po):
    """泡泡鸭（66×68）：黄色小鸭 + 头顶泡泡 + 橙色鸭嘴；蓄力时泡泡鼓起。"""
    img = new(66, 68)
    d = ImageDraw.Draw(img)
    YEL, YEL_L, YEL_D, YEL_DD = rgba("#ffd447"), rgba("#fff2a4"), rgba("#e0a12c"), rgba("#b5771e")
    ORANGE, ORANGE_D = rgba("#ff8f3a"), rgba("#c95f24")
    CREAM = rgba("#fff6dc")
    by = po["bob"]
    s = po.get("s", 0.0)
    tilt = round(s * 2)
    cx, cy = 34 + tilt, 43 + by
    # 脚
    for i, fx in enumerate((cx - 10, cx + 10)):
        fy = 58 + (round(s * 2) if i == 0 else -round(s * 2)) * (1 if po["mode"] == "move" else 0)
        POLY(d, [(fx - 6, fy), (fx + 5, fy), (fx + 2, fy + 5), (fx - 2, fy + 5)], ORANGE)
        L(d, [(fx - 5, fy + 4), (fx + 4, fy + 4)], ORANGE_D, 2)
    # 尾羽
    POLY(d, [(cx - 15, cy - 4), (cx - 25, cy - 10), (cx - 21, cy + 1)], YEL_D)
    # 身体
    E(d, cx, cy, 19.5, 16, YEL)
    E(d, cx - 4, cy + 3, 12, 9, CREAM)
    img = tint(img, YEL_D, 130, lambda dd: dd.ellipse([cx - 6, cy + 2, cx + 26, cy + 24], fill=rgba(YEL_D)))
    img = tint(img, CREAM, 150, lambda dd: dd.ellipse([cx - 14, cy - 2, cx + 2, cy + 12], fill=rgba(CREAM)))
    d = ImageDraw.Draw(img)
    # 翅膀
    wy = 0
    if po["mode"] == "windup":
        wy = -6
    elif po["mode"] == "special":
        wy = -9
    E(d, cx - 9, cy - 2 + wy, 8, 6, YEL_D)
    E(d, cx - 10, cy - 4 + wy, 6, 4, rgba("#ffe07a"))
    L(d, [(cx - 14, cy + 1 + wy), (cx - 4, cy + 2 + wy)], YEL_DD, 1)
    # 头
    hx, hy = cx + 9, cy - 15 + (by // 2)
    E(d, hx, hy, 13.5, 12.5, YEL)
    img = tint(img, YEL_L, 170, lambda dd: dd.ellipse([hx - 11, hy - 11, hx - 1, hy - 4], fill=rgba(YEL_L)))
    # 呆毛
    L(d, [(hx - 1, hy - 12), (hx - 3, hy - 18), (hx + 2, hy - 20), (hx + 4, hy - 16)], YEL_D, 2)
    d = ImageDraw.Draw(img)
    # 鸭嘴
    if po["mode"] in ("windup", "special"):
        E(d, hx + 12, hy + 5, 6, 4.5, ORANGE)
        L(d, [(hx + 7, hy + 5), (hx + 16, hy + 5)], ORANGE_D, 1)
    else:
        POLY(d, [(hx + 8, hy + 2), (hx + 20, hy + 4), (hx + 16, hy + 8), (hx + 8, hy + 8)], ORANGE)
        L(d, [(hx + 9, hy + 6), (hx + 16, hy + 6)], ORANGE_D, 1)
        pixel(img, hx + 11, hy + 3, rgba("#ffd08a"))
    # 眼睛
    if po["eyes"] == "closed":
        L(d, [(hx, hy - 1), (hx + 3, hy + 1), (hx + 6, hy - 1)], INK, 2)
    elif po["eyes"] == "angry":
        E(d, hx + 3, hy, 3, 3.6, INK)
        L(d, [(hx - 2, hy - 5), (hx + 7, hy - 2)], YEL_DD, 2)
        pixel(img, hx + 2, hy - 2, (255, 250, 235, 255))
    else:
        E(d, hx + 3, hy, 3.4, 4.2, INK)
        pixel(img, hx + 2, hy - 2, (255, 250, 235, 255))
        pixel(img, hx + 5, hy + 2, (230, 200, 210, 255))
    # 腮红
    img = _blush(img, [(hx - 3, hy + 6)], col=(255, 130, 130), a=80)
    d = ImageDraw.Draw(img)
    # 泡泡
    bub_r = [7, 8, 7, 6][po["k"] if po["mode"] == "idle" else 1]
    if po["mode"] == "windup":
        bub_r = 8 + po["k"] * 2
    elif po["mode"] == "special":
        bub_r = 12
    bx, by2 = 15 + round(math.sin(po.get("k", 0) + 0.5) * 2), 18 + round(math.sin(po.get("k", 0) * 0.9) * 1.5)
    bb = layer(img.width, img.height)
    bd = ImageDraw.Draw(bb)
    E(bd, bx, by2, bub_r, bub_r, rgba("#8fe6ff", 110))
    E(bd, bx, by2, bub_r - 2, bub_r - 2, rgba("#c9f4ff", 55))
    bd.arc([bx - bub_r + 1, by2 - bub_r + 1, bx + bub_r - 1, by2 + bub_r - 1], 190, 300, fill=rgba("#f2fdff", 235), width=2)
    bd.arc([bx - bub_r + 3, by2 - bub_r + 3, bx + bub_r - 3, by2 + bub_r - 3], 20, 90, fill=rgba("#e6fbff", 170), width=1)
    img = comp(img, bb)
    d = ImageDraw.Draw(img)
    if po["mode"] == "special":
        for (sx, sy, r) in ((bx - 10, by2 - 6, 3), (bx + 10, by2 - 4, 2), (bx + 6, by2 - 12, 2)):
            E(d, sx, sy, r, r, rgba("#9fe8ff", 150))
            pixel(img, sx - 1, sy - 1, rgba("#ffffff", 230))
    return _enemy_finish(img, po)


def draw_bird(po):
    """飞羽鸟（68×60）：青色迅鸟，移动帧扇翅，蓄力时张喙俯冲。"""
    img = new(68, 60)
    d = ImageDraw.Draw(img)
    TEAL, TEAL_L, TEAL_D, TEAL_DD = rgba("#55b9dc"), rgba("#a2e6f4"), rgba("#2f7fa8"), rgba("#1e587e")
    BELLY, BEAK, BEAK_D = rgba("#e4f6f2"), rgba("#ffb13d"), rgba("#c97424")
    by = po["bob"]
    s = po.get("s", 0.0)
    cx, cy = 31, 33 + by
    # 尾羽（3 片）
    for k in range(3):
        POLY(d, [(cx - 12, cy - 2), (cx - 26, cy - 8 + k * 6), (cx - 12, cy + 3)], TEAL_D if k != 1 else TEAL)
        L(d, [(cx - 13, cy - 1 + k * 2), (cx - 24, cy - 7 + k * 6)], TEAL_DD, 1)
    # 远侧翅膀（上方/下方随帧变化）
    flap = 0.0
    if po["mode"] == "move":
        flap = math.sin(po["k"] / 4.0 * math.tau)
    elif po["mode"] == "windup":
        flap = 1.0 + po["k"] * 0.2
    elif po["mode"] == "special":
        flap = 1.3
    wing_tip = cy - 12 - flap * 14
    POLY(d, [(cx - 6, cy - 4), (cx + 2, wing_tip), (cx + 14, wing_tip + 5), (cx + 9, cy - 2)], TEAL_D)
    POLY(d, [(cx - 4, cy - 5), (cx + 3, wing_tip + 2), (cx + 12, wing_tip + 6), (cx + 8, cy - 1)], TEAL)
    L(d, [(cx + 2, wing_tip + 2), (cx + 5, wing_tip + 7)], TEAL_L, 1)
    # 身体
    E(d, cx, cy, 17, 12.5, TEAL)
    E(d, cx - 1, cy + 5, 12, 6.5, BELLY)
    img = tint(img, TEAL_D, 120, lambda dd: dd.ellipse([cx - 2, cy + 2, cx + 20, cy + 16], fill=rgba(TEAL_D)))
    img = tint(img, TEAL_L, 150, lambda dd: dd.ellipse([cx - 14, cy - 10, cx, cy - 2], fill=rgba(TEAL_L)))
    d = ImageDraw.Draw(img)
    # 脚
    for fx in (cx - 2, cx + 4):
        L(d, [(fx, cy + 11), (fx - 1, cy + 17), (fx + 3, cy + 18)], BEAK_D, 2)
    # 头
    hx, hy = cx + 15, cy - 7 + (by // 2)
    E(d, hx, hy, 10.5, 10, TEAL)
    img = tint(img, TEAL_L, 140, lambda dd: dd.ellipse([hx - 9, hy - 9, hx - 2, hy - 3], fill=rgba(TEAL_L)))
    d = ImageDraw.Draw(img)
    # 冠羽
    POLY(d, [(hx - 2, hy - 9), (hx - 7, hy - 17), (hx + 2, hy - 10)], TEAL_D)
    POLY(d, [(hx + 3, hy - 9), (hx + 1, hy - 17), (hx + 6, hy - 9)], TEAL)
    # 喙
    if po["mode"] in ("windup", "special"):
        POLY(d, [(hx + 8, hy - 2), (hx + 21, hy - 5), (hx + 11, hy + 1)], BEAK)
        POLY(d, [(hx + 8, hy + 3), (hx + 19, hy + 6), (hx + 10, hy + 1)], BEAK_D)
    else:
        POLY(d, [(hx + 8, hy - 1), (hx + 20, hy + 2), (hx + 9, hy + 5)], BEAK)
        L(d, [(hx + 10, hy + 3), (hx + 18, hy + 3)], BEAK_D, 1)
    # 眼
    if po["eyes"] == "closed":
        L(d, [(hx + 1, hy - 1), (hx + 4, hy), (hx + 7, hy - 1)], INK, 2)
    else:
        E(d, hx + 4, hy - 1, 2.8, 3.2, INK)
        pixel(img, hx + 3, hy - 3, (255, 250, 235, 255))
        if po["eyes"] == "angry":
            L(d, [(hx - 1, hy - 6), (hx + 8, hy - 4)], TEAL_DD, 2)
    # 近侧翅膀（在身体上）
    w2 = cy - 8 - flap * 10
    POLY(d, [(cx - 10, cy - 1), (cx - 6, w2), (cx + 6, w2 + 6), (cx + 3, cy + 3)], TEAL_D)
    POLY(d, [(cx - 8, cy - 1), (cx - 4, w2 + 3), (cx + 4, w2 + 7), (cx + 1, cy + 2)], rgba("#74d2ea"))
    L(d, [(cx - 4, w2 + 4), (cx - 1, cy - 1)], TEAL_L, 1)
    # 速度线（移动/冲刺）
    if po["mode"] in ("move", "special"):
        for k in range(2 + (2 if po["mode"] == "special" else 0)):
            yy = cy - 6 + k * 8
            L(d, [(cx - 28 - k * 3, yy), (cx - 20 - k * 3, yy)], rgba("#c9f4ff", 160), 1)
    return _enemy_finish(img, po)


def draw_wolf(po):
    """荒原狼（78×72）：灰蓝荒原狼，黄眼獠牙，大尾巴；蓄力低伏张口。"""
    img = new(78, 72)
    d = ImageDraw.Draw(img)
    WOLF, WOLF_L, WOLF_D, WOLF_DD = rgba("#7185a6"), rgba("#b4c4dd"), rgba("#43536f"), rgba("#2c3850")
    BELLY = rgba("#cbd6e6")
    EYE, EYE_L = rgba("#ffd54a"), rgba("#fff3b0")
    NOSE = rgba("#1f1a2a")
    by = po["bob"]
    s = po.get("s", 0.0)
    crouch = 4 if po["mode"] == "windup" else 0
    cx, cy = 35, 42 + by + crouch
    # 尾巴
    tw = round(math.sin((po.get("k", 0) + 1) * 0.8) * 4)
    POLY(d, [(cx - 18, cy - 6), (cx - 30, cy - 20 + tw), (cx - 36, cy - 14 + tw), (cx - 26, cy + 2)], WOLF_D)
    POLY(d, [(cx - 20, cy - 8), (cx - 29, cy - 18 + tw), (cx - 32, cy - 14 + tw), (cx - 24, cy - 2)], WOLF)
    POLY(d, [(cx - 30, cy - 20 + tw), (cx - 36, cy - 14 + tw), (cx - 33, cy - 12 + tw)], WOLF_L)
    # 腿（4 条）
    for i, lx in enumerate((cx - 14, cx - 6, cx + 8, cx + 16)):
        back = i < 2
        dy = round(s * 3) * (1 if i % 2 == 0 else -1) if po["mode"] == "move" else 0
        wd = 6 if back else 5
        R(d, lx + dy, cy + 8, lx + wd + dy, 64, WOLF_D if back else WOLF)
        R(d, lx + dy, 62, lx + wd + dy, 66, WOLF_DD)
        pixel(img, lx + dy + 1, 63, WOLF_L)
        pixel(img, lx + dy + wd - 1, 63, WOLF_L)
    # 身体
    E(d, cx, cy, 22, 15.5, WOLF)
    E(d, cx - 2, cy + 5, 14, 8, BELLY)
    img = tint(img, WOLF_D, 130, lambda dd: dd.ellipse([cx - 6, cy + 1, cx + 28, cy + 22], fill=rgba(WOLF_D)))
    img = tint(img, WOLF_L, 150, lambda dd: dd.ellipse([cx - 20, cy - 13, cx - 4, cy - 3], fill=rgba(WOLF_L)))
    d = ImageDraw.Draw(img)
    # 背毛
    for k in range(4):
        mx = cx - 12 + k * 7
        POLY(d, [(mx, cy - 12), (mx + 3, cy - 18), (mx + 6, cy - 12)], WOLF_D if k % 2 else WOLF)
    # 头（朝右）
    hx, hy = cx + 20, cy - 10
    if po["mode"] in ("windup", "special"):
        hy += 3
    # 耳朵
    POLY(d, [(hx - 10, hy - 8), (hx - 11, hy - 23), (hx - 1, hy - 13)], WOLF_D)
    POLY(d, [(hx - 8, hy - 10), (hx - 9, hy - 19), (hx - 3, hy - 13)], rgba("#d98a9a"))
    POLY(d, [(hx + 4, hy - 11), (hx + 8, hy - 24), (hx + 14, hy - 10)], WOLF_D)
    POLY(d, [(hx + 6, hy - 12), (hx + 8, hy - 20), (hx + 11, hy - 11)], rgba("#d98a9a"))
    # 头形
    E(d, hx, hy, 15, 13.5, WOLF)
    POLY(d, [(hx + 6, hy + 1), (hx + 27, hy + 7), (hx + 24, hy + 13), (hx + 6, hy + 13)], WOLF)
    POLY(d, [(hx + 10, hy + 9), (hx + 26, hy + 10), (hx + 23, hy + 13), (hx + 8, hy + 13)], BELLY)
    img = tint(img, WOLF_D, 115, lambda dd: dd.ellipse([hx - 12, hy + 4, hx + 16, hy + 18], fill=rgba(WOLF_D)))
    img = tint(img, WOLF_L, 150, lambda dd: dd.ellipse([hx - 13, hy - 12, hx - 4, hy - 4], fill=rgba(WOLF_L)))
    d = ImageDraw.Draw(img)
    # 鼻
    E(d, hx + 25, hy + 7, 3.6, 3.0, NOSE)
    pixel(img, hx + 24, hy + 6, rgba("#6a6480"))
    # 眼睛
    if po["eyes"] == "closed":
        L(d, [(hx + 3, hy - 1), (hx + 8, hy), (hx + 12, hy - 1)], INK, 2)
    else:
        POLY(d, [(hx + 2, hy - 3), (hx + 10, hy - 2), (hx + 9, hy + 2), (hx + 4, hy + 1)], EYE)
        R(d, hx + 6, hy - 2, hx + 8, hy + 1, INK)
        pixel(img, hx + 5, hy - 1, EYE_L)
        L(d, [(hx - 1, hy - 6), (hx + 11, hy - 3)], WOLF_DD, 3)
    # 嘴/牙
    if po["mode"] in ("windup", "special"):
        # 张口
        POLY(d, [(hx + 6, hy + 10), (hx + 25, hy + 11), (hx + 13, hy + 18)], rgba("#4a1824"))
        POLY(d, [(hx + 10, hy + 11), (hx + 12, hy + 15), (hx + 14, hy + 11)], rgba("#fff4dc"))
        POLY(d, [(hx + 17, hy + 11), (hx + 19, hy + 15), (hx + 21, hy + 11)], rgba("#fff4dc"))
    else:
        L(d, [(hx + 10, hy + 11), (hx + 22, hy + 10)], WOLF_DD, 1)
        POLY(d, [(hx + 14, hy + 11), (hx + 16, hy + 15), (hx + 18, hy + 11)], rgba("#fff4dc"))
    return _enemy_finish(img, po)


def draw_snail(po):
    """慢壳蜗牛（72×64）：薄荷色软体 + 琥珀螺旋壳 + 眼柄；蓄力缩头。"""
    img = new(72, 64)
    d = ImageDraw.Draw(img)
    BODY, BODY_L, BODY_D = rgba("#9fd8bd"), rgba("#d4f2e2"), rgba("#5f9f8a")
    SHELL, SHELL_L, SHELL_D, SHELL_DD = rgba("#c58a52"), rgba("#f0be82"), rgba("#8a5a38"), rgba("#5d3926")
    SPIRAL = rgba("#5d3926")
    by = po["bob"]
    s = po.get("s", 0.0)
    cx, cy = 36, 40 + by
    # 黏液痕迹
    E(d, cx - 14, 57, 20, 3.5, rgba("#8fd8c8", 90))
    # 腹足
    E(d, cx, 53, 30 + abs(s) * 2, 7.5, BODY)
    E(d, cx - 2, 57, 26, 3.2, BODY_D)
    img = tint(img, BODY_L, 150, lambda dd: dd.ellipse([cx - 28, 48, cx + 8, 53], fill=rgba(BODY_L)))
    d = ImageDraw.Draw(img)
    # 壳体
    sx, sy, sr = cx - 5, cy - 3, 19.5
    E(d, sx, sy, sr, sr, SHELL)
    img = tint(img, SHELL_D, 150, lambda dd: dd.ellipse([sx - 2, sy + 2, sx + sr + 4, sy + sr + 4], fill=rgba(SHELL_D)))
    img = tint(img, SHELL_L, 170, lambda dd: dd.ellipse([sx - sr + 2, sy - sr + 2, sx - 2, sy - 5], fill=rgba(SHELL_L)))
    d = ImageDraw.Draw(img)
    # 螺旋
    pts = []
    turns = 2.4
    spin = (po.get("k", 0) * 0.35) if po["mode"] == "special" else 0.0
    for i in range(46):
        t = i / 45.0
        ang = t * turns * math.tau + spin
        r = sr - 2.5 - t * (sr - 5.5)
        pts.append((sx + 1 + math.cos(ang) * r, sy + 1 + math.sin(ang) * r))
    L(d, pts, SPIRAL, 2)
    # 壳口高光
    d.arc([sx - sr + 2, sy - sr + 2, sx + sr - 2, sy + sr - 2], 200, 260, fill=rgba("#ffe9c4", 200), width=2)
    # 头/颈
    retract = 4 if po["mode"] == "windup" else 0
    hx, hy = cx + 22 - retract, cy - 4 + (2 if po["mode"] == "windup" else 0)
    E(d, cx + 12, cy + 6, 11, 8, BODY)
    E(d, hx, hy, 9.5, 8.5, BODY)
    img = tint(img, BODY_L, 160, lambda dd: dd.ellipse([hx - 8, hy - 8, hx, hy - 2], fill=rgba(BODY_L)))
    d = ImageDraw.Draw(img)
    # 眼柄
    eye_dy = [0, -1, 0, 1][po["k"]] if po["mode"] == "idle" else (2 if po["mode"] == "windup" else 0)
    for i, (ex, ey) in enumerate(((hx - 1, hy - 12 + eye_dy), (hx + 8, hy - 13 + eye_dy))):
        L(d, [(hx + (i * 4 - 3), hy - 5), (ex, ey + 3)], BODY_D, 2)
        E(d, ex, ey, 4.6, 4.6, BODY_L)
        if po["eyes"] == "closed":
            L(d, [(ex - 2, ey), (ex + 2, ey)], INK, 1)
        else:
            E(d, ex + 0.5, ey, 2.8, 2.8, INK)
            pixel(img, ex - 1, ey - 2, (255, 250, 240, 255))
    # 嘴
    L(d, [(hx + 1, hy + 3), (hx + 5, hy + 4), (hx + 8, hy + 3)], BODY_D, 1)
    if po["mode"] == "special":
        for k in range(4):
            ang = k * math.tau / 4 + 0.6
            E(d, sx + math.cos(ang) * (sr + 4), sy + math.sin(ang) * (sr + 4), 2, 2, rgba("#ffe27a"))
    return _enemy_finish(img, po)


def draw_frog(po):
    """跳跳蛙（70×64）：亮绿青蛙 + 大金眼 + 浅色肚皮；蓄力下蹲，特殊帧跃起拉长。"""
    img = new(70, 64)
    d = ImageDraw.Draw(img)
    FROG, FROG_L, FROG_D, FROG_DD = rgba("#5cc658"), rgba("#9cec86"), rgba("#2f8a48"), rgba("#1d5f36")
    BELLY = rgba("#e8f5a8")
    GOLD, GOLD_D = rgba("#ffd84a"), rgba("#c9952a")
    by = po["bob"]
    s = po.get("s", 0.0)
    squash = 1.0
    if po["mode"] == "windup":
        squash = 0.80
    elif po["mode"] == "special":
        squash = 1.16
    cx, cy = 35, 40 + by + (4 if po["mode"] == "windup" else (-5 if po["mode"] == "special" else 0))
    rx, ry = 23 * (1.08 - (squash - 0.8) * 0.2), 15 * squash
    # 后腿
    for sgn in (-1, 1):
        lx = cx + sgn * 18
        E(d, lx, cy + ry - 4, 10, 8 * squash, FROG_D)
        E(d, lx + sgn * 3, 57 + (cy - (40 + by)), 8, 4, FROG_D)
        L(d, [(lx + sgn * 1, 60 + (cy - (40 + by))), (lx + sgn * 6, 60 + (cy - (40 + by)))], FROG_DD, 2)
    # 身体
    E(d, cx, cy, rx, ry, FROG)
    E(d, cx, cy + ry * 0.36, rx * 0.74, ry * 0.56, BELLY)
    img = tint(img, FROG_D, 120, lambda dd: dd.ellipse([cx - 6, cy + 2, cx + rx + 4, cy + ry + 5], fill=rgba(FROG_D)))
    img = tint(img, FROG_L, 160, lambda dd: dd.ellipse([cx - rx + 3, cy - ry + 2, cx - 2, cy - ry * 0.2], fill=rgba(FROG_L)))
    d = ImageDraw.Draw(img)
    # 背部斑点
    for (dx2, dy2, r) in ((-13, -8, 3), (-6, -11, 2.2), (8, -10, 2.6), (15, -5, 2.0)):
        E(d, cx + dx2 * (rx / 23), cy + dy2 * squash, r, r * 0.8, FROG_D)
    # 眼睛（头顶鼓包）
    ey = cy - ry + 1
    for sgn, ex in ((-1, cx - 13), (1, cx + 13)):
        E(d, ex, ey, 10.5, 10, FROG)
        E(d, ex, ey, 8.6, 8.4, rgba("#fff6cc"))
        if po["eyes"] == "closed":
            L(d, [(ex - 4, ey + 1), (ex, ey + 3), (ex + 4, ey + 1)], FROG_DD, 2)
        elif po["eyes"] == "angry":
            E(d, ex + sgn * 1, ey + 1, 5.2, 5.6, GOLD)
            E(d, ex + sgn * 1, ey + 1, 3, 4.4, INK)
            L(d, [(ex - sgn * 8, ey - 7), (ex + sgn * 6, ey - 2)], FROG_DD, 2)
            pixel(img, ex + sgn * 1 - 2, ey - 1, (255, 250, 235, 255))
        else:
            E(d, ex + sgn * 1, ey + 1, 5, 5.4, GOLD)
            E(d, ex + sgn * 1, ey + 1, 2.8, 4.2, INK)
            pixel(img, ex + sgn * 1 - 2, ey - 1, (255, 250, 240, 255))
            E(d, ex - sgn * 1, ey + 2, 1.2, 1.2, GOLD_D)
    # 嘴
    my = cy + (2 if po["mode"] != "windup" else 4)
    if po["mode"] in ("windup", "special"):
        E(d, cx, my + 2, 11, 4.6, rgba("#4a1a28"))
        E(d, cx, my + 4, 7, 2.4, rgba("#e8607a"))
    else:
        L(d, [(cx - 14, my - 2), (cx - 7, my + 1), (cx, my + 2), (cx + 7, my + 1), (cx + 14, my - 2)], FROG_DD, 2)
    # 前肢（在肚皮前）
    for sgn in (-1, 1):
        E(d, cx + sgn * 11, cy + ry * 0.72, 5.5, 4.5, FROG)
        L(d, [(cx + sgn * 10, cy + ry * 0.72 + 4), (cx + sgn * 8, cy + ry * 0.72 + 7)], FROG_DD, 2)
    if po["mode"] == "special":
        for k in range(3):
            L(d, [(cx - 26 - k * 2, 56 - k * 8), (cx - 32 - k * 2, 54 - k * 8)], rgba("#c9f4d0", 150), 1)
    return _enemy_finish(img, po)


def draw_spider(po):
    """疾行蛛（68×60）：深紫蜘蛛 + 发光红眼 + 8 条节肢；腿按组交替。"""
    img = new(68, 60)
    d = ImageDraw.Draw(img)
    BODY, BODY_L, BODY_D, BODY_DD = rgba("#5a3f7a"), rgba("#9172bd"), rgba("#35234c"), rgba("#211530")
    MARK = rgba("#ff5a6e")
    by = po["bob"]
    s = po.get("s", 0.0)
    cx, cy = 31, 33 + by
    spread = 0
    if po["mode"] == "windup":
        spread = 3 + po["k"]
    elif po["mode"] == "special":
        spread = 6
    # 腿（每侧 4 条，前两条一组交替）
    for sgn in (-1, 1):
        for i in range(4):
            base_x = cx + sgn * (8 - i * 3)
            base_y = cy - 2 + i * 2
            swing = round(s * 4) * (1 if i % 2 == 0 else -1) if po["mode"] == "move" else 0
            knee_x = base_x + sgn * (16 + i * 2 + spread)
            knee_y = base_y - 12 - i * 1 + swing + spread
            foot_x = knee_x + sgn * (6 + i * 1.5 - spread * 0.6)
            foot_y = 52 + i * 1.5 - swing * 0.4 + (3 if po["mode"] == "windup" else 0)
            L(d, [(base_x, base_y), (knee_x, knee_y), (foot_x, foot_y)], BODY_DD, 3)
            L(d, [(base_x, base_y), (knee_x, knee_y - 1)], BODY, 2)
            L(d, [(knee_x, knee_y - 1), (foot_x, foot_y - 1)], BODY_L, 1)
            pixel(img, foot_x, foot_y, BODY_DD)
    # 腹部
    ax, ay = cx - 6, cy - 2
    E(d, ax, ay, 16, 13.5, BODY)
    img = tint(img, BODY_D, 130, lambda dd: dd.ellipse([ax - 4, ay + 2, ax + 20, ay + 18], fill=rgba(BODY_D)))
    img = tint(img, BODY_L, 150, lambda dd: dd.ellipse([ax - 14, ay - 11, ax - 2, ay - 3], fill=rgba(BODY_L)))
    d = ImageDraw.Draw(img)
    # 腹部纹路（紫色人字纹 + 红色沙漏点）
    for k in range(3):
        yy = ay - 6 + k * 6
        L(d, [(ax - 8 + k, yy), (ax, yy + 4), (ax + 6 - k, yy)], BODY_DD, 2)
    E(d, ax - 1, ay + 1, 2.4, 3.4, MARK)
    pixel(img, ax - 2, ay, rgba("#ffd0c8"))
    # 头胸部
    hx, hy = cx + 11, cy + 2
    E(d, hx, hy, 10.5, 9.5, BODY_D)
    img = tint(img, BODY_L, 130, lambda dd: dd.ellipse([hx - 9, hy - 8, hx - 2, hy - 3], fill=rgba(BODY_L)))
    d = ImageDraw.Draw(img)
    # 螯肢
    for sgn in (-1, 1):
        L(d, [(hx + 7, hy + 4 + sgn * 2), (hx + 12, hy + 7 + sgn * 3), (hx + 10, hy + 10 + sgn * 3)], BODY_DD, 2)
    # 眼睛（红眼）
    eyes_on = po["eyes"] not in ("closed",)
    for (ex, ey, r) in ((hx + 2, hy - 2, 2.6), (hx + 6, hy + 1, 2.2), (hx - 1, hy + 2, 1.8), (hx + 4, hy + 4, 1.6)):
        if eyes_on:
            E(d, ex, ey, r, r, MARK)
            pixel(img, ex - 1, ey - 1, rgba("#fff0e8"))
            if po["eyes"] == "angry":
                pixel(img, ex + 1, ey + 1, rgba("#ffd0c8"))
        else:
            R(d, ex - 1, ey, ex + 1, ey, MARK)
    if po["mode"] == "special":
        for k in range(3):
            L(d, [(cx - 30 - k * 3, cy - 4 + k * 6), (cx - 22 - k * 3, cy - 4 + k * 6)], rgba("#ff8a9a", 170), 1)
    return _enemy_finish(img, po, rim=0.20)


ENEMY_SPECS = {
    "piglet": (draw_piglet, 64, 64),
    "ducky": (draw_ducky, 66, 68),
    "bird": (draw_bird, 68, 60),
    "wolf": (draw_wolf, 78, 72),
    "snail": (draw_snail, 72, 64),
    "frog": (draw_frog, 70, 64),
    "spider": (draw_spider, 68, 60),
}


def render_enemy(name: str, frame: int) -> Image.Image:
    fn, w, h = ENEMY_SPECS[name]
    po = enemy_pose(frame)
    base = fn(po)
    # 统一对齐到底部居中画布（各函数自定画布尺寸 → 反馈布局）
    if base.size != (w, h):
        out = new(w, h)
        out.alpha_composite(base, ((w - base.width) // 2, h - base.height))
        base = out
    return base


def generate() -> dict:
    stat = {"heroes": 0, "enemies": 0}
    for key, fn in HERO_SPECS.items():
        for f in range(24):
            img = render_hero(fn, f)
            register(f"{key}_{f}", img, d=3.0, subdir="heroes")
            register(f"{key}F_{f}", img.transpose(Image.FLIP_LEFT_RIGHT), d=3.0, subdir="heroes")
            stat["heroes"] += 2
    for name in ENEMY_SPECS:
        fn, w, h = ENEMY_SPECS[name]
        for f in range(12):
            # 各 draw_* 返回固定画布；draw_* 内部尺寸可能与声明略有差异，这里做底部居中归一
            img = render_enemy_sized(name, f, w, h)
            register(f"{name}_{f}", img, d=4.0, subdir="enemies")
            stat["enemies"] += 1
    return stat


def render_enemy_sized(name: str, frame: int, w: int, h: int) -> Image.Image:
    fn, _, _ = ENEMY_SPECS[name]
    po = enemy_pose(frame)
    base = fn(po)
    if base.size != (w, h):
        out = new(w, h)
        out.alpha_composite(base, ((w - base.width) // 2, h - base.height))
        base = out
    return base


def build_preview():
    """角色/敌人帧预览板（放大 2×）。"""
    hero_frames = [0, 1, 2, 5, 7, 10, 12, 13, 15, 16, 18, 20, 21, 22, 23]
    sheet = new(len(hero_frames) * 82 + 8, len(HERO_SPECS) * 88 + 8)
    bg = Image.new("RGBA", sheet.size, (52, 40, 46, 255))
    for r, (key, fn) in enumerate(HERO_SPECS.items()):
        for c, f in enumerate(hero_frames):
            img = Image.open(Path(OUT_DIR) / "heroes" / f"{key}_{f}.png") if False else render_hero(fn, f)
            bg.alpha_composite(img, (8 + c * 82, 8 + r * 88))
    save_preview("preview_heroes", bg, scale=2)
    eframes = [0, 1, 4, 5, 6, 8, 9, 10, 11]
    esheet = Image.new("RGBA", (len(eframes) * 84 + 8, len(ENEMY_SPECS) * 78 + 8), (56, 44, 48, 255))
    for r, name in enumerate(ENEMY_SPECS):
        fn, w, h = ENEMY_SPECS[name]
        for c, f in enumerate(eframes):
            img = render_enemy_sized(name, f, w, h)
            esheet.alpha_composite(img, (8 + c * 84 + (80 - w) // 2, 8 + r * 78 + (74 - h) // 2))
    save_preview("preview_enemies", esheet, scale=2)


from pathlib import Path  # noqa: E402
OUT_DIR = __import__("art_v2.core", fromlist=["OUT_DIR"]).OUT_DIR
