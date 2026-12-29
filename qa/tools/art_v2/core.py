"""art_v2 像素绘制核心：PIL 形状绘制 + numpy 剪影/描边/边缘光合成。

所有资产按「1 美术像素 = 1 逻辑像素」绘制，输出到 game/assets/art_v2/，
由 SpriteFactory 覆盖包加载（manifest.json 记录 file / w / h / d）。
"""
from __future__ import annotations

import json
import math
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[3]
OUT_DIR = REPO_ROOT / "game" / "assets" / "art_v2"
PREVIEW_DIR = REPO_ROOT / "qa" / "reports" / "art_v2_preview"

REG: dict[str, dict] = {}


def rgba(col, a: int = 255):
    if isinstance(col, (tuple, list)):
        return (int(col[0]), int(col[1]), int(col[2]), int(a))
    h = col.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(a))


def mix(c1, c2, t: float):
    return tuple(int(round(a + (b - a) * t)) for a, b in zip(c1, c2))


def lighten(c, t: float):
    return mix(c, (255, 255, 255, 255), t)


def darken(c, t: float):
    return mix(c, (10, 6, 14, 255), t)


def rgba_c(c, a: int):
    return (c[0], c[1], c[2], a)


def new(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def layer(w: int, h: int) -> Image.Image:
    """透明绘制层（配合 ImageDraw.Draw(layer) 使用）。"""
    return new(w, h)


def comp(base: Image.Image, top: Image.Image) -> Image.Image:
    return Image.alpha_composite(base, top)


def clip(top: Image.Image, mask: Image.Image) -> Image.Image:
    """按 mask（RGBA 的 alpha 或 L 蒙版）裁剪 top 的透明度。"""
    arr = np.array(top, dtype=np.float32)
    if mask.mode == "RGBA":
        m = np.array(mask, dtype=np.float32)[..., 3:4] / 255.0
    else:
        m = np.array(mask, dtype=np.float32)[..., None] / 255.0
    arr[..., 3:4] *= m
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def over_clipped(base: Image.Image, top: Image.Image) -> Image.Image:
    """把 top 只在 base 已有像素处叠加（用于给已绘制区域上阴影/高光）。"""
    return comp(base, clip(top, base))


def shift_mask(m: np.ndarray, dx: int, dy: int) -> np.ndarray:
    out = np.zeros_like(m)
    h, w = m.shape
    xs0, xs1 = max(0, dx), min(w, w + dx)
    ys0, ys1 = max(0, dy), min(h, h + dy)
    out[ys0:ys1, xs0:xs1] = m[ys0 - dy : ys1 - dy, xs0 - dx : xs1 - dx]
    return out


def outline(img: Image.Image, color=(24, 14, 26), thresh: int = 96, diag: bool = True) -> Image.Image:
    """沿不透明剪影外扩 1px 描边（4/8 邻域）。"""
    arr = np.array(img)
    solid = arr[..., 3] > thresh
    dil = solid.copy()
    offsets = [(-1, 0), (1, 0), (0, -1), (0, 1)]
    if diag:
        offsets += [(-1, -1), (1, -1), (-1, 1), (1, 1)]
    for dx, dy in offsets:
        dil |= shift_mask(solid, dx, dy)
    ring = dil & ~solid
    arr[ring] = (color[0], color[1], color[2], 255)
    return Image.fromarray(arr, "RGBA")


def inner_dark_edge(img: Image.Image, color=(24, 14, 26), a: int = 140, toward=(1, 1)) -> Image.Image:
    """在剪影内侧朝右下（受光背面）压一层暗边，增加体积感。"""
    arr = np.array(img, dtype=np.float32)
    solid = arr[..., 3] > 96
    dx, dy = toward
    shifted = shift_mask(solid, dx, dy)  # 源像素存在 -> 目标位置有此标记
    edge = solid & ~shift_mask(solid, -dx, -dy) & shifted
    # 仅收窄：剪影右下外沿内 1px
    edge = solid & ~shift_mask(solid, dx, dy)
    col = np.array(color, dtype=np.float32)
    t = a / 255.0
    for i in range(3):
        arr[..., i][edge] = arr[..., i][edge] * (1 - t) + col[i] * t
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def rim_light(img: Image.Image, color=(255, 226, 170), strength: float = 0.42, a_min: int = 96) -> Image.Image:
    """在剪影左上受光边缘叠一圈暖色轮廓光（先于 outline 调用）。"""
    arr = np.array(img, dtype=np.float32)
    solid = arr[..., 3] > a_min
    edge = solid & (~shift_mask(solid, 0, 1) | ~shift_mask(solid, 1, 0))
    col = np.array(color, dtype=np.float32)
    for i in range(3):
        arr[..., i][edge] = arr[..., i][edge] * (1 - strength) + col[i] * strength
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def pixel(img: Image.Image, x: int, y: int, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((int(x), int(y)), c if len(c) == 4 else (*c, 255))


def paste_into(dst: Image.Image, src: Image.Image, x: int, y: int):
    """把 src 以 alpha 合成到 dst 的 (x, y)（越界自动裁剪）。"""
    x, y = int(round(x)), int(round(y))
    tmp = new(dst.width, dst.height)
    tmp.paste(src, (x, y))
    return comp(dst, tmp)


def register(key: str, img: Image.Image, d: float = 1.0, subdir: str = "", save: bool = True) -> Image.Image:
    """登记并保存资产；d 为逻辑尺寸除数（size_of = w/d, h/d）。"""
    sub = f"{subdir}/" if subdir else ""
    rel = f"{sub}{key}.png"
    REG[key] = {"file": rel, "w": int(img.width), "h": int(img.height), "d": d}
    if save:
        path = OUT_DIR / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        img.save(path, optimize=True)
    else:
        path = PREVIEW_DIR / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        img.save(path)
    return img


def write_manifest(extra: dict | None = None):
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    mf = OUT_DIR / "manifest.json"
    existing: dict = {}
    if mf.exists():
        try:
            existing = json.loads(mf.read_text(encoding="utf-8"))
        except Exception:
            existing = {}
    payload = {"_meta": {"pipeline": "qa/tools/art_v2_gen.py", "density": "1 art px = 1 logical px", **(extra or {})}}
    payload.update({k: v for k, v in existing.items() if not k.startswith("_")})
    payload.update(dict(sorted(REG.items())))
    mf.write_text(json.dumps(payload, ensure_ascii=False, indent=1), encoding="utf-8")
    return len(REG)


def save_preview(name: str, img: Image.Image, scale: int = 1):
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    if scale != 1:
        img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    img.save(PREVIEW_DIR / f"{name}.png")
