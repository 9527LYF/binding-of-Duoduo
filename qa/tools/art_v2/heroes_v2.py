"""art_v2 角色新形象（2026-12-29 需求更新）：

- 紫黄（原蓝豆槽位 heroLandou）：黑牛 —— 炭黑壮实身躯、紫色额发/尾穗、金色弯角、金鼻环、黄领巾；
- 公爵（原卷卷槽位 heroJuanjuan）：海星公爵 —— 珊瑚粉五角星身体 + 紫色貂皮披风 + 三角帽与白羽 + 金边单片眼镜 + 领结；
- 阳阴（原糖糖槽位 heroTangtang）：戴黑框眼镜的奶龙 —— 奶黄色圆滚小龙、小角小翅小尾巴、粗黑框眼镜。

造型均为项目原创程序化像素绘制，仅保留通用视觉母题（牛/星形/小龙）；帧规格与 actors.hero_pose 一致（24 帧，78×84）。
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageDraw

from .core import layer, comp, pixel, rgba, mix, lighten, darken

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
    """在当前剪影内叠一层带透明度的色块（阴影/高光/腮红/镜片）。"""
    lay = layer(img.width, img.height)
    fn(ImageDraw.Draw(lay))
    arr = np.array(lay, dtype=np.float32)
    base = np.array(img, dtype=np.float32)
    arr[..., 3] = arr[..., 3] * (base[..., 3] / 255.0) * (alpha / 255.0)
    return comp(img, Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA"))


def _eyes(d, img, cx_l, cx_r, cy, kind, eye_col=INK, white=(255, 248, 240, 255), w=6, h=8):
    if kind == "open":
        for cx in (cx_l, cx_r):
            E(d, cx, cy, w / 2, h / 2, eye_col)
            R(d, cx - w / 2 + 1, cy - h / 2 + 1, cx - w / 2 + 2, cy - h / 2 + 2, white)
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


# ====================================================================== 紫黄：黑牛

def draw_zihuang(img, po):
    """紫黄：黑牛 —— 炭黑壮实身躯 + 紫色额发/尾穗 + 金色弯角 + 金鼻环 + 黄色领巾。"""
    d = ImageDraw.Draw(img)
    FUR, FUR_L, FUR_D = rgba("#3b3249"), rgba("#5e5378"), rgba("#251e30")
    BELLY = rgba("#52466a")
    PUR, PUR_L, PUR_D = rgba("#9a6cff"), rgba("#c9a6ff"), rgba("#6a3fd0")
    GOLD, GOLD_L, GOLD_D = rgba("#ffd75a"), rgba("#fff0a0"), rgba("#c98a2e")
    MUZ, MUZ_L, NOSE = rgba("#8f7fa8"), rgba("#b7a6c9"), rgba("#33263f")
    WHITE = (255, 248, 235, 255)
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    # 尾巴（深色尾 + 紫色尾穗）
    tail = math.sin(po.get("k", 0) * 1.1 + (1.0 if po["mode"] == "walk" else 0.2)) * 3.5
    L(d, [(cx - 19, 66 + by), (cx - 29, 66 + by + tail * 0.4), (cx - 33, 58 + by + tail)], FUR_D, 4)
    L(d, [(cx - 19, 64 + by), (cx - 28, 64 + by + tail * 0.4), (cx - 32, 56 + by + tail)], FUR, 2)
    E(d, cx - 34, 54 + by + tail, 5.5, 5.5, PUR)
    E(d, cx - 35, 52.5 + by + tail, 3.0, 2.6, PUR_L)
    # 脚（深色蹄 + 金色蹄尖）
    for fx, off in ((cx - 11, -leg), (cx + 11, leg)):
        px = fx + off * 0.4
        E(d, px, 77.5, 7, 5, FUR_D)
        E(d, px - 1, 76, 4.5, 2.2, FUR)
        E(d, px, 80.5, 5, 2.2, GOLD_D)
        R(d, px - 4, 79, px + 4, 80, GOLD)
    # 手（深色臂 + 紫蹄）
    lhx, lhy = cx - 22 - arm * 0.5, 58 + by + arm * 0.6
    rhx, rhy = cx + 22 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 57 + by - max(0, arm) * 1.1
    E(d, lhx, lhy, 6.2, 5.6, FUR)
    E(d, rhx, rhy, 6.2, 5.6, FUR)
    E(d, lhx - 1, lhy + 2, 4.4, 2.6, FUR_D)
    E(d, rhx + 1, rhy + 2, 4.4, 2.6, FUR_D)
    E(d, lhx - 1, lhy + 2, 2.2, 1.4, PUR_D)
    E(d, rhx + 1, rhy + 2, 2.2, 1.4, PUR_D)
    # 身体（炭黑壮实豆形）
    E(d, cx, 54 + by, 24, 25, FUR)
    E(d, cx - 1, 61 + by, 14.5, 13, BELLY)
    img = tint(img, FUR_D, 130, lambda dd: dd.ellipse([cx - 10, 58 + by, cx + 28, 84], fill=rgba(FUR_D)))
    img = tint(img, FUR_L, 115, lambda dd: dd.ellipse([cx - 23, 32 + by, cx - 8, 52 + by], fill=rgba(FUR_L)))
    d = ImageDraw.Draw(img)
    # 耳朵
    E(d, cx - 21, 29 + by, 6, 5, FUR_D)
    E(d, cx - 21, 29 + by, 3.4, 2.8, PUR_D)
    E(d, cx + 21, 29 + by, 6, 5, FUR_D)
    E(d, cx + 21, 29 + by, 3.4, 2.8, PUR_D)
    # 头
    hy = 36 + by
    E(d, cx, hy, 22, 19.5, FUR)
    img = tint(img, FUR_L, 125, lambda dd: dd.ellipse([cx - 20, hy - 18, cx - 4, hy - 4], fill=rgba(FUR_L)))
    img = tint(img, FUR_D, 110, lambda dd: dd.ellipse([cx - 2, hy + 4, cx + 24, hy + 22], fill=rgba(FUR_D)))
    d = ImageDraw.Draw(img)
    # 紫色额发（蓬松三簇）
    for ox, oy, r in ((-8, -18, 6.5), (0, -21, 7.5), (8, -18, 6.5), (-3, -16, 6.0), (4, -16, 6.0)):
        E(d, cx + ox, hy + oy, r, r, PUR)
    for ox, oy, r in ((-8, -20, 2.6), (-1, -23, 3.0), (6, -21, 2.4)):
        E(d, cx + ox, hy + oy, r, r, PUR_L)
    # 金色弯角（左右对称，向外上方弯起）
    for sgn in (-1, 1):
        hx = cx + sgn * 14
        pts = [(hx, hy - 11), (hx + sgn * 8, hy - 13), (hx + sgn * 15, hy - 20), (hx + sgn * 18, hy - 31),
               (hx + sgn * 13, hy - 30), (hx + sgn * 10, hy - 22), (hx + sgn * 4, hy - 17), (hx - sgn * 1, hy - 15)]
        POLY(d, pts, GOLD)
        L(d, [(hx + sgn * 3, hy - 14), (hx + sgn * 9, hy - 18), (hx + sgn * 14, hy - 27)], GOLD_L, 2)
        L(d, [(hx + sgn * 15, hy - 22), (hx + sgn * 18, hy - 30)], GOLD_D, 1)
        E(d, hx + sgn * 1, hy - 12, 4.2, 3.2, GOLD_D)
        E(d, hx + sgn * 1, hy - 12.6, 2.8, 2.0, GOLD)
    # 腮红（暗紫粉）
    img = _blush(img, [(cx - 15, hy + 8), (cx + 15, hy + 8)], col=(190, 100, 170), a=85)
    d = ImageDraw.Draw(img)
    # 眼睛：白眼底 + 金瞳 + 深色瞳仁（或闭眼/受击/倒地）
    ey = hy - 2
    if po["eyes"] == "open":
        for ex in (cx - 8.5, cx + 8.5):
            E(d, ex, ey, 4.8, 5.6, WHITE)
            E(d, ex + 0.4, ey + 0.4, 3.4, 4.4, GOLD)
            E(d, ex + 0.4, ey + 0.6, 2.1, 3.2, INK)
            pixel(img, int(ex - 1.6), int(ey - 2.4), (255, 255, 255, 255))
            pixel(img, int(ex - 0.6), int(ey - 1.4), (255, 255, 255, 255))
    else:
        _eyes(d, img, cx - 8.5, cx + 8.5, ey, po["eyes"], w=6, h=8)
    # 紫色浓眉（英气）
    L(d, [(cx - 14, ey - 8), (cx - 4, ey - 6)], PUR_D, 2)
    L(d, [(cx + 14, ey - 8), (cx + 4, ey - 6)], PUR_D, 2)
    # 鼻吻（浅灰紫）
    my = hy + 10
    E(d, cx, my, 11, 7.6, MUZ)
    E(d, cx, my + 2.4, 9, 4.2, rgba("#6f5f88"))
    E(d, cx, my - 0.6, 10, 6, MUZ)
    R(d, cx - 5, my - 1.5, cx - 3, my + 1.5, NOSE)
    R(d, cx + 3, my - 1.5, cx + 5, my + 1.5, NOSE)
    E(d, cx - 4, my - 3.4, 2.6, 1.2, MUZ_L)
    # 金色鼻环（垂在鼻下）
    d.arc([cx - 5, my + 1, cx + 5, my + 11], 15, 165, fill=GOLD_D, width=3)
    d.arc([cx - 5, my + 1, cx + 5, my + 11], 15, 165, fill=GOLD, width=2)
    d.arc([cx - 3, my + 3, cx + 3, my + 9], 40, 120, fill=GOLD_L, width=1)
    # 黄色领巾（飘带随风）
    k = po.get("k", 0)
    tail2 = math.sin(k * 1.1 + 0.3) * 3.0
    sy = 59 + by
    POLY(d, [(cx + 12, sy), (cx + 25, sy + 3 + tail2), (cx + 24, sy + 9 + tail2), (cx + 11, sy + 6)], GOLD_D)
    POLY(d, [(cx + 12, sy), (cx + 24, sy + 2 + tail2), (cx + 23, sy + 5 + tail2), (cx + 11, sy + 3)], GOLD)
    R(d, cx - 17, sy - 2, cx + 17, sy + 4, GOLD)
    R(d, cx - 16, sy - 2, cx + 16, sy, GOLD_L)
    R(d, cx - 16, sy + 4, cx + 16, sy + 5, GOLD_D)
    E(d, cx + 13, sy + 1, 4.6, 4.2, GOLD)
    E(d, cx + 12, sy, 2.4, 2.0, GOLD_L)
    return img


# ====================================================================== 公爵：海星公爵

def draw_duke(img, po):
    """公爵：珊瑚粉五角星 + 紫貂皮披风 + 紫金三角帽白羽 + 金边单片眼镜 + 紫色领结。"""
    STAR, STAR_L, STAR_D, STAR_DD = rgba("#ff9fb8"), rgba("#ffc6d6"), rgba("#e06a8c"), rgba("#b84a6e")
    SPOT = rgba("#e87d9c")
    PUR, PUR_L, PUR_D = rgba("#6a4bc8"), rgba("#9a7cf0"), rgba("#46309a")
    ERM, ERM_D = rgba("#fff4e8"), rgba("#d9c9d0")
    GOLD, GOLD_L, GOLD_D = rgba("#ffd45a"), rgba("#fff0a0"), rgba("#b9862e")
    WHITE = (255, 248, 240, 255)
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    cy = 47 + by
    # ---- 披风（垫在星体后面，随走动轻摆）
    cape = layer(78, 84)
    cd = ImageDraw.Draw(cape)
    sway = math.sin(po.get("k", 0) * 0.8 + 0.4) * 2.0
    POLY(cd, [(cx - 16, cy - 6), (cx - 31 - sway, 57 + by), (cx - 29 - sway, 75 + by), (cx - 13, 69 + by)], PUR_D)
    POLY(cd, [(cx + 16, cy - 6), (cx + 31 + sway, 57 + by), (cx + 29 + sway, 75 + by), (cx + 13, 69 + by)], PUR)
    L(cd, [(cx - 30 - sway, 72 + by), (cx - 15, 67 + by)], GOLD_D, 2)
    L(cd, [(cx + 30 + sway, 72 + by), (cx + 15, 67 + by)], GOLD, 2)
    for (ex, ey) in ((cx - 24 - sway, 63 + by), (cx - 20 - sway, 70 + by), (cx + 24 + sway, 63 + by), (cx + 20 + sway, 70 + by)):
        R(cd, ex, ey, ex + 2, ey + 2, ERM)
    # ---- 星形身体（单独图层，便于只给星体上明暗）
    star = layer(78, 84)
    sd = ImageDraw.Draw(star)
    top = (cx, cy - 36.0)
    r_tip = (cx + 34.5 + max(0, arm) * 1.2, 36 + by - max(0, arm) * 0.9 - max(0, -arm) * 1.2)
    l_tip = (cx - 34.5 - max(0, -arm) * 1.2, 36 + by - max(0, -arm) * 1.2 - max(0, arm) * 0.15)
    br_tip = (cx + 21 + leg * 0.5, 75.5 + by - abs(leg) * 0.35)
    bl_tip = (cx - 21 - leg * 0.5, 75.5 + by - abs(leg) * 0.35)

    def inner(angle_deg, r=17.0):
        a = math.radians(angle_deg)
        return (cx + math.cos(a) * r, cy + math.sin(a) * r)

    # 头部两处内凹半径放大，让星形上端更宽（容纳脸和单片眼镜）
    head_l = (cx + math.cos(math.radians(-60)) * 20.5, cy + math.sin(math.radians(-60)) * 20.5)
    head_r = (cx + math.cos(math.radians(240)) * 20.5, cy + math.sin(math.radians(240)) * 20.5)
    pts = [top, head_l, r_tip, inner(18), br_tip, inner(90), bl_tip, inner(162), l_tip, head_r]
    POLY(sd, pts, STAR)
    # 圆润尖端 + 头部加宽
    for (tx, ty), r in ((top, 5.5), (r_tip, 5.5), (l_tip, 5.5), (br_tip, 5.5), (bl_tip, 5.5)):
        E(sd, tx, ty, r, r, STAR)
    E(sd, cx, cy - 24, 12.5, 11.0, STAR)
    # 明暗与斑点
    star = tint(star, STAR_D, 115, lambda dd: dd.ellipse([cx - 6, cy + 2, cx + 46, cy + 46], fill=rgba(STAR_D)))
    star = tint(star, STAR_L, 150, lambda dd: dd.ellipse([cx - 28, cy - 36, cx + 2, cy - 6], fill=rgba(STAR_L)))
    star = tint(star, STAR_D, 85, lambda dd: dd.ellipse([cx - 35, 34 + by, cx - 21, 44 + by], fill=rgba(STAR_D)))
    sd = ImageDraw.Draw(star)
    for (sx, sy2, r) in ((cx - 25, 37 + by, 2.4), (cx + 25, 39 + by, 2.0), (cx - 15, 66 + by, 2.6), (cx + 14, 69 + by, 2.2), (cx + 6, 21 + by, 1.8), (cx - 9, 58 + by, 1.6)):
        E(sd, sx, sy2, r, r, SPOT)
    img = comp(cape, star)
    d = ImageDraw.Draw(img)
    # ---- 脸
    ey = 32 + by
    img = _blush(img, [(cx - 13, 39 + by), (cx + 13, 39 + by)])
    d = ImageDraw.Draw(img)
    lx, rx = cx - 6.2, cx + 6.8
    if po["eyes"] == "open":
        # 左眼
        E(d, lx, ey, 4.0, 4.8, WHITE)
        E(d, lx + 0.4, ey + 0.5, 2.8, 3.6, INK)
        pixel(img, int(lx - 1.2), int(ey - 2), (255, 255, 255, 255))
        # 右眼（镜片内）
        E(d, rx, ey, 3.6, 4.4, WHITE)
        E(d, rx + 0.4, ey + 0.5, 2.6, 3.4, INK)
        pixel(img, int(rx - 1.0), int(ey - 2), (255, 255, 255, 255))
    else:
        _eyes(d, img, lx, rx, ey, po["eyes"], w=5, h=7)
    # 单片眼镜（金框 + 淡蓝镜片反光 + 垂链）
    d.ellipse([rx - 6.4, ey - 6.4, rx + 6.4, ey + 6.4], outline=GOLD_D, width=3)
    d.ellipse([rx - 6.4, ey - 6.4, rx + 6.4, ey + 6.4], outline=GOLD, width=2)
    d.arc([rx - 5.4, ey - 5.4, rx + 5.4, ey + 5.4], 195, 265, fill=GOLD_L, width=1)
    L(d, [(rx - 4, ey - 1), (rx - 1, ey - 4)], rgba("#ffffff", 165), 1)
    L(d, [(rx - 1, ey + 1), (rx + 2, ey - 2)], rgba("#ffffff", 95), 1)
    d.arc([rx + 5, ey + 4, rx + 13, ey + 19], 255, 70, fill=GOLD, width=1)
    # 嘴：自信微笑 + 小虎牙
    if po["mode"] in ("hurt", "die") or po["eyes"] == "hurt":
        E(d, cx + 0.5, 42 + by, 2.4, 2.8, rgba("#5a1f38"))
    else:
        d.arc([cx - 6, 37 + by, cx + 6, 45 + by], 20, 160, fill=STAR_DD, width=2)
        L(d, [(cx - 6, 41 + by), (cx - 8, 39 + by)], STAR_DD, 1)
        L(d, [(cx + 6, 41 + by), (cx + 8, 39 + by)], STAR_DD, 1)
        POLY(d, [(cx + 2, 41 + by), (cx + 4, 41 + by), (cx + 3, 44 + by)], WHITE)
    # 领结（胸前）
    byy = 54 + by
    POLY(d, [(cx, byy), (cx - 9, byy - 5), (cx - 9, byy + 5)], PUR)
    POLY(d, [(cx, byy), (cx + 9, byy - 5), (cx + 9, byy + 5)], PUR_L)
    L(d, [(cx - 8, byy - 4), (cx - 2, byy)], PUR_D, 1)
    L(d, [(cx + 8, byy - 4), (cx + 2, byy)], PUR_D, 1)
    E(d, cx, byy, 3.2, 3.4, GOLD)
    E(d, cx - 0.8, byy - 0.8, 1.4, 1.4, GOLD_L)
    # ---- 公爵三角帽 + 白羽
    hy = 11 + by
    POLY(d, [(cx + 6, hy - 2), (cx + 16, hy - 12), (cx + 25, hy - 9), (cx + 21, hy - 2), (cx + 12, hy + 2)], ERM)
    L(d, [(cx + 9, hy - 3), (cx + 21, hy - 9)], ERM_D, 1)
    L(d, [(cx + 12, hy - 1), (cx + 17, hy - 5)], ERM_D, 1)
    POLY(d, [(cx - 17, hy + 4), (cx - 12, hy - 5), (cx, hy - 9), (cx + 12, hy - 5), (cx + 17, hy + 4), (cx + 8, hy + 1), (cx, hy + 3), (cx - 8, hy + 1)], PUR)
    POLY(d, [(cx - 15, hy + 2), (cx - 10, hy - 3), (cx, hy - 6), (cx + 3, hy - 5), (cx - 6, hy - 1)], PUR_L)
    L(d, [(cx - 17, hy + 4), (cx - 8, hy + 1), (cx, hy + 3), (cx + 8, hy + 1), (cx + 17, hy + 4)], GOLD, 2)
    L(d, [(cx - 11, hy - 4), (cx, hy - 7), (cx + 11, hy - 4)], GOLD_D, 1)
    POLY(d, [(cx, hy - 5), (cx + 4, hy - 1), (cx, hy + 3), (cx - 4, hy - 1)], GOLD)
    E(d, cx, hy - 1, 1.6, 1.6, GOLD_L)
    return img


# ====================================================================== 阳阴：戴黑框眼镜的奶龙

def draw_yangyin(img, po):
    """阳阴：奶黄色圆滚小龙 + 小角/小翅膀/小胖尾 + 粗黑框眼镜。"""
    d = ImageDraw.Draw(img)
    YEL, YEL_L, YEL_D, YEL_DD = rgba("#ffe7a0"), rgba("#fff7d8"), rgba("#e8bf62"), rgba("#c4953e")
    BELLY, BELLY_D = rgba("#fff9e6"), rgba("#efd79c")
    HORN, HORN_L, HORN_D = rgba("#d9a05a"), rgba("#f5cd8e"), rgba("#96652f")
    WING, WING_D = rgba("#ffe9a8"), rgba("#ffc59a")
    FRAME = rgba("#1a1320")
    WHITE = (255, 250, 240, 255)
    by, dx, arm, leg = po["bob"], po.get("dx", 0), po.get("arm", 0), po.get("leg", 0)
    cx = 39 + dx
    # 尾巴（小胖尾，尖端翘起）
    tail = math.sin(po.get("k", 0) * 1.0 + 0.4) * 3.0
    L(d, [(cx - 14, 70 + by), (cx - 27, 70 + by + tail * 0.5), (cx - 32, 63 + by + tail)], YEL_D, 7)
    E(d, cx - 33, 62 + by + tail, 5.2, 5.2, YEL)
    E(d, cx - 34, 60.5 + by + tail, 2.6, 2.4, YEL_L)
    # 小翅膀（背后，随行走轻扇）
    flap = -abs(math.sin(po.get("k", 0) * 0.8)) * 3.0 if po["mode"] == "walk" else (arm * 0.4)
    for sgn in (-1, 1):
        wx, wy = cx + sgn * 22, 47 + by + (flap if sgn == 1 else flap * 0.6)
        POLY(d, [(wx, wy), (wx + sgn * 10, wy - 10), (wx + sgn * 13, wy - 2), (wx + sgn * 11, wy + 5), (wx + sgn * 5, wy + 6)], WING)
        POLY(d, [(wx + sgn * 3, wy - 1), (wx + sgn * 9, wy - 7), (wx + sgn * 10, wy + 1)], WING_D)
        L(d, [(wx + sgn * 2, wy + 1), (wx + sgn * 10, wy - 8)], YEL_D, 1)
    # 脚（圆滚滚小脚 + 小爪）
    for fx, off in ((cx - 10, -leg), (cx + 10, leg)):
        px = fx + off * 0.4
        E(d, px, 77.5, 7, 5, YEL_D)
        E(d, px - 1, 76, 4.6, 2.4, YEL)
        R(d, px - 6, 80, px + 6, 81, YEL_DD)
        for tx in (px - 4, px + 1):
            R(d, tx, 80, tx + 1, 81, WHITE)
    # 手（奶黄色小胖手）
    lhx, lhy = cx - 22 - arm * 0.5, 58 + by + arm * 0.6
    rhx, rhy = cx + 22 + max(0, arm) * 1.2 - max(0, -arm) * 0.4, 57 + by - max(0, arm) * 1.1
    E(d, lhx, lhy, 6.2, 5.6, YEL)
    E(d, rhx, rhy, 6.2, 5.6, YEL)
    E(d, lhx - 1, lhy + 2, 4.4, 2.6, YEL_D)
    E(d, rhx + 1, rhy + 2, 4.4, 2.6, YEL_D)
    # 身体（圆滚滚奶龙肚）
    E(d, cx, 59 + by, 21.5, 20, YEL)
    E(d, cx, 62 + by, 14.5, 14.5, BELLY)
    img = tint(img, YEL_D, 120, lambda dd: dd.ellipse([cx - 8, 58 + by, cx + 28, 84], fill=rgba(YEL_D)))
    img = tint(img, YEL_L, 140, lambda dd: dd.ellipse([cx - 21, 46 + by, cx - 6, 62 + by], fill=rgba(YEL_L)))
    d = ImageDraw.Draw(img)
    # 肚皮横纹
    for ly, hw in ((58, 8), (63, 10), (68, 8)):
        d.arc([cx - hw, ly + by - 3, cx + hw, ly + by + 4], 20, 160, fill=BELLY_D, width=1)
    # 小角（金棕色圆钝小角）
    hy = 34 + by
    for sgn in (-1, 1):
        bx = cx + sgn * 11
        E(d, bx + sgn * 2, hy - 20, 4.4, 5.4, HORN_D)
        E(d, bx + sgn * 2, hy - 20, 3.2, 4.2, HORN)
        E(d, bx + sgn * 3, hy - 21.5, 1.6, 1.6, HORN_L)
    # 头顶小呆毛/小脊刺
    POLY(d, [(cx - 4, hy - 17), (cx - 2, hy - 24), (cx + 1, hy - 18)], YEL_D)
    POLY(d, [(cx, hy - 18), (cx + 3, hy - 25), (cx + 5, hy - 17)], YEL)
    # 头
    E(d, cx, hy, 23, 20.5, YEL)
    img = tint(img, YEL_D, 105, lambda dd: dd.ellipse([cx - 4, hy + 4, cx + 26, hy + 24], fill=rgba(YEL_D)))
    img = tint(img, YEL_L, 150, lambda dd: dd.ellipse([cx - 21, hy - 19, cx - 4, hy - 7], fill=rgba(YEL_L)))
    d = ImageDraw.Draw(img)
    img = _blush(img, [(cx - 16, hy + 10), (cx + 16, hy + 10)])
    d = ImageDraw.Draw(img)
    # 吻部（奶白）
    my = hy + 9
    E(d, cx, my, 12.5, 8.2, BELLY)
    img = tint(img, YEL_D, 65, lambda dd: dd.ellipse([cx - 8, my + 3, cx + 12, my + 11], fill=rgba(YEL_D)))
    d = ImageDraw.Draw(img)
    R(d, cx - 4, my - 2, cx - 3, my, YEL_DD)
    R(d, cx + 3, my - 2, cx + 4, my, YEL_DD)
    # 嘴与小虎牙
    if po["eyes"] == "hurt" or po["mode"] == "hurt":
        E(d, cx, my + 3, 2.6, 3.0, rgba("#7a3a3a"))
    else:
        d.arc([cx - 5, my, cx + 5, my + 7], 20, 160, fill=YEL_DD, width=1)
        POLY(d, [(cx - 5, my + 3), (cx - 3, my + 3), (cx - 4, my + 6)], WHITE)
        POLY(d, [(cx + 3, my + 3), (cx + 5, my + 3), (cx + 4, my + 6)], WHITE)
    # 镜片底色（先铺淡蓝反光，再画眼睛与黑框）
    ey = hy - 1
    exs = (cx - 9.5, cx + 9.5)
    for ex in exs:
        img = tint(img, (175, 224, 255), 62, lambda dd, ex=ex: dd.ellipse([ex - 7, ey - 7, ex + 7, ey + 7], fill=(175, 224, 255, 255)))
    d = ImageDraw.Draw(img)
    # 眼睛
    if po["eyes"] == "open":
        for ex in exs:
            E(d, ex, ey, 3.6, 4.6, INK)
            pixel(img, int(ex - 1.5), int(ey - 2), (255, 255, 255, 255))
            pixel(img, int(ex - 0.5), int(ey - 1), (255, 255, 255, 255))
    else:
        _eyes(d, img, exs[0], exs[1], ey, po["eyes"], w=6, h=8)
    # 粗黑框眼镜：圆角矩形镜框 + 鼻梁 + 镜腿 + 镜片斜高光
    for ex in exs:
        d.rounded_rectangle([ex - 8.5, ey - 8.5, ex + 8.5, ey + 8.5], radius=5, outline=FRAME, width=3)
        L(d, [(ex - 5, ey - 3), (ex - 1, ey - 6)], rgba("#ffffff", 165), 1)
        L(d, [(ex - 2, ey - 2), (ex + 1, ey - 4)], rgba("#ffffff", 105), 1)
    L(d, [(cx - 1, ey - 2), (cx + 1, ey - 2)], FRAME, 2)
    L(d, [(cx - 1, ey + 1), (cx + 1, ey + 1)], FRAME, 1)
    L(d, [(cx - 18, ey - 3), (cx - 22, ey - 1)], FRAME, 2)
    L(d, [(cx + 18, ey - 3), (cx + 22, ey - 1)], FRAME, 2)
    return img
