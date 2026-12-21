// 种子房间预览：暖石地窖视觉系统方向稿（未进游戏，仅用于批准方向）
// 960x540 画布，17x9 房间，TILE=16，SCALE=3（与游戏一致的整数倍缩放）
import fs from 'node:fs';
import path from 'node:path';
import { decodePNG, encodePNG } from './icon_art.mjs';
import { GAME_DIR, outDir } from './env.mjs';

const OUT = outDir('visual-seed');

const W = 960, H = 540, S = 3;
const TILE = 16, COLS = 17, ROWS = 9;
const HUD_H = 64;
const RW = COLS * TILE, RH = ROWS * TILE;
const RX = Math.round((W / S - RW) / 2);
const RY = Math.round((HUD_H / S + (H / S - HUD_H / S - RH) / 2));

const C = {
  bg: [18, 15, 22],
  hudBg: [24, 19, 28],
  hudDim: [58, 48, 54],
  outline: [23, 16, 23],
  wall: [74, 59, 60], wallHi: [123, 98, 86], wallDk: [46, 36, 44],
  face: [86, 68, 64], faceHi: [104, 82, 72], faceDk: [52, 41, 46],
  corner: [96, 84, 76],
  floor: [138, 106, 72], floorHi: [176, 139, 94], floorDk: [110, 84, 58],
  seam: [64, 47, 38], junction: [40, 30, 34],
  wood: [107, 63, 53], woodHi: [155, 106, 78], woodDk: [47, 33, 31],
  recess: [30, 24, 32], recessDk: [20, 15, 24],
  gold: [232, 184, 90], goldHi: [255, 236, 176],
  lockRed: [224, 69, 79],
  heart: [224, 69, 79], heartDk: [150, 40, 52],
  shadow: [44, 34, 44], shadowIn: [28, 22, 32],
};

const img = { w: W / S, h: H / S, px: Buffer.alloc((W / S) * (H / S) * 4) };

function put(x, y, c) {
  x = Math.round(x); y = Math.round(y);
  if (x < 0 || y < 0 || x >= img.w || y >= img.h) return;
  const i = (y * img.w + x) * 4;
  img.px[i] = c[0]; img.px[i + 1] = c[1]; img.px[i + 2] = c[2]; img.px[i + 3] = 255;
}
function box(x, y, w, h, c) {
  for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) put(xx, yy, c);
}
function frame(x, y, w, h, c) {
  box(x, y, w, 1, c); box(x, y + h - 1, w, 1, c);
  box(x, y, 1, h, c); box(x + w - 1, y, 1, h, c);
}
function ellipse(cx, cy, rx, ry, c) {
  for (let y = -ry; y <= ry; y++) for (let x = -rx; x <= rx; x++) {
    if ((x / rx) ** 2 + (y / ry) ** 2 <= 1.05) put(cx + x, cy + y, c);
  }
}
function hash(x, y) {
  let h = (x * 374761393 + y * 668265263) | 0;
  h = (h ^ (h >> 13)) * 1274126177 | 0;
  return ((h ^ (h >> 16)) >>> 0) / 4294967295;
}

// ---- 背景 + HUD 底 ----
box(0, 0, img.w, img.h, C.bg);
box(0, 0, img.w, Math.ceil(HUD_H / S), C.hudBg);
frame(0, 0, img.w, Math.ceil(HUD_H / S), [12, 9, 14]);

function heart(x, y, fill) {
  box(x + 1, y, 5, 1, fill); box(x, y + 1, 7, 3, fill);
  put(x, y + 1, C.heartDk); put(x + 6, y + 1, C.heartDk);
  box(x + 1, y + 4, 5, 1, fill); box(x + 2, y + 5, 3, 1, C.heartDk);
  put(x + 1, y + 1, [255, 160, 170]);
}
heart(6, 4, C.heart); heart(15, 4, C.heart); heart(24, 4, C.hudDim); // 空心
// 金币 / 钥匙 / 炸弹 + 数量横杠
ellipse(8, 13, 3, 3, C.gold); put(7, 12, C.goldHi);
box(13, 12, 8, 2, C.hudDim);
box(28, 11, 2, 4, C.gold); box(27, 15, 4, 1, C.gold); // 钥匙
box(33, 15, 8, 2, C.hudDim);
ellipse(49, 13, 3, 3, [90, 96, 110]); put(48, 12, [200, 206, 220]);
box(54, 12, 8, 2, C.hudDim);
box(150, 4, 60, 3, C.hudDim); box(150, 4, 42, 3, [220, 200, 150]); // 计时条
box(216, 3, 10, 5, C.hudDim); box(217, 4, 8, 3, C.gold); // 楼层徽记

// ---- 地板：2x2 砖组 + 弱缝 + 磨损 + 中心暖光 ----
const FX0 = RX + TILE, FY0 = RY + TILE, FW = RW - TILE * 2, FH = RH - TILE * 2;
box(FX0, FY0, FW, FH, C.floor);
for (let by = FY0; by < FY0 + FH; by += 16) {
  for (let bx = FX0; bx < FX0 + FW; bx += 16) {
    const v = hash(bx, by);
    const tone = v < 0.28 ? C.floorDk : (v > 0.78 ? [150, 116, 80] : C.floor);
    box(bx, by, 16, 16, tone);
    box(bx, by, 16, 1, [Math.min(tone[0] + 18, 255), Math.min(tone[1] + 14, 255), Math.min(tone[2] + 10, 255)]);
    box(bx, by + 15, 16, 1, C.seam);
    box(bx + 15, by, 1, 16, C.seam);
  }
}
// 确定性磨损斑点
for (let i = 0; i < 46; i++) {
  const x = FX0 + 2 + Math.floor(hash(i * 7 + 1, 3) * (FW - 5));
  const y = FY0 + 2 + Math.floor(hash(5, i * 11 + 2) * (FH - 5));
  put(x, y, hash(x, y) > 0.5 ? C.seam : [98, 74, 52]);
}
// 中心暖光 + 墙脚压暗
const fcx = FX0 + FW / 2, fcy = FY0 + FH / 2;
for (let y = FY0; y < FY0 + FH; y++) {
  for (let x = FX0; x < FX0 + FW; x++) {
    const i = (y * img.w + x) * 4;
    let r = img.px[i], g = img.px[i + 1], b = img.px[i + 2];
    const d = Math.hypot(x - fcx, y - fcy) / (FW / 2);
    if (d < 0.9) { // 暖光：偏黄提亮
      const k = (1 - d) * 0.16;
      r = Math.min(255, r + 30 * k); g = Math.min(255, g + 20 * k); b = Math.min(255, b - 6 * k);
    }
    const edge = Math.min(
      (x - FX0) / 6, (FX0 + FW - 1 - x) / 6,
      (y - FY0) / 5, (FY0 + FH - 1 - y) / 5, 1);
    if (edge < 1) { const k = (1 - edge) * 0.22; r *= (1 - k); g *= (1 - k); b *= (1 - k); }
    img.px[i] = r; img.px[i + 1] = g; img.px[i + 2] = b;
  }
}

// ---- 墙体：砖带 + 内侧面 + 角石 ----
function brickBand(x0, y0, w, h, base, hi, dk, horizontal) {
  box(x0, y0, w, h, base);
  if (horizontal) {
    for (let y = y0; y < y0 + h; y += 6) {
      box(x0, y, w, 1, dk);
      const off = ((y - y0) / 6) % 2 === 0 ? 0 : 7;
      for (let x = x0 + off; x < x0 + w; x += 14) {
        const vh = Math.min(5, y0 + h - (y + 1));
        const bw = Math.min(13, x0 + w - (x + 1));
        if (vh > 0) box(x, y + 1, 1, vh, dk);
        if (bw > 0) box(x + 1, y + 1, bw, 1, hi);
        if (hash(x, y) > 0.72 && bw > 6 && vh > 3) box(x + 4, y + 2, 4, 2, dk);
      }
    }
  } else {
    for (let x = x0; x < x0 + w; x += 6) {
      box(x, y0, 1, h, dk);
      const off = ((x - x0) / 6) % 2 === 0 ? 0 : 7;
      for (let y = y0 + off; y < y0 + h; y += 14) {
        const bw = Math.min(5, x0 + w - (x + 1));
        const vh = Math.min(13, y0 + h - (y + 1));
        if (bw > 0) box(x + 1, y, bw, 1, dk);
        if (vh > 0) box(x + 1, y + 1, 1, vh, hi);
        if (hash(x, y) > 0.72 && bw > 3 && vh > 6) box(x + 2, y + 4, 2, 4, dk);
      }
    }
  }
}
// 四面墙：统一 1 格厚砖带（厚度一致），墙脚暗缝贴墙、暖高光贴地
brickBand(RX, RY, RW, TILE, C.wall, C.wallHi, C.wallDk, true);
brickBand(RX, RY + RH - TILE, RW, TILE, C.wall, C.wallHi, C.wallDk, true);
brickBand(RX, RY + TILE, TILE, RH - TILE * 2, C.wall, C.wallHi, C.wallDk, true);
brickBand(RX + RW - TILE, RY + TILE, TILE, RH - TILE * 2, C.wall, C.wallHi, C.wallDk, true);
box(RX, RY + TILE - 1, RW, 1, C.junction);
box(RX, RY + TILE, RW, 1, [172, 138, 100]);
box(RX, RY + RH - TILE, RW, 1, C.junction);
box(RX, RY + RH - TILE - 1, RW, 1, [150, 118, 96]);
box(RX + TILE - 1, RY + TILE, 1, RH - TILE * 2, C.junction);
box(RX + TILE, RY + TILE, 1, RH - TILE * 2, [172, 138, 100]);
box(RX + RW - TILE, RY + TILE, 1, RH - TILE * 2, C.junction);
box(RX + RW - TILE - 1, RY + TILE, 1, RH - TILE * 2, [150, 118, 96]);
// 四角 L 形角石
function cornerStone(x, y, topLight, leftLight) {
  box(x, y, TILE, TILE, C.corner);
  frame(x, y, TILE, TILE, C.outline);
  if (topLight) box(x + 1, y + 1, TILE - 2, 2, [130, 114, 100]);
  if (leftLight) box(x + 1, y + 1, 2, TILE - 2, [130, 114, 100]);
  if (!topLight) box(x + 1, y + TILE - 3, TILE - 2, 2, [58, 50, 48]);
  if (!leftLight) box(x + TILE - 3, y + 1, 2, TILE - 2, [58, 50, 48]);
}
cornerStone(RX, RY, true, true);
cornerStone(RX + RW - TILE, RY, true, false);
cornerStone(RX, RY + RH - TILE, false, true);
cornerStone(RX + RW - TILE, RY + RH - TILE, false, false);

// ---- 嵌入式门洞（画在墙带内，不跨进可玩区中央）----
// 北门（开）：凹进墙带的横置门洞（墙厚一致），暖光溢出
const nCx = RX + 8 * TILE + 8;
const nY0 = RY;
box(nCx - 13, nY0, 26, TILE, C.recess);
frame(nCx - 13, nY0, 26, TILE, C.outline);
box(nCx - 15, nY0, 2, TILE, C.faceHi); box(nCx + 13, nY0, 2, TILE, C.faceDk);
box(nCx - 14, nY0, 28, 2, C.corner); frame(nCx - 14, nY0, 28, 2, C.outline);
box(nCx - 3, nY0, 6, 1, [150, 134, 112]); // 门楣拱心石
// 开门：暗洞 + 左侧半开门扇（门板凹槽 + 把手）
box(nCx - 12, nY0 + 2, 22, 12, C.recessDk);
box(nCx - 12, nY0 + 2, 6, 12, C.woodDk);
frame(nCx - 12, nY0 + 2, 6, 12, C.outline);
box(nCx - 11, nY0 + 3, 4, 4, [128, 80, 62]); box(nCx - 11, nY0 + 8, 4, 4, [128, 80, 62]);
box(nCx - 11, nY0 + 3, 4, 1, C.woodHi); box(nCx - 11, nY0 + 8, 4, 1, C.woodHi);
ellipse(nCx - 6, nY0 + 8, 1, 1, C.gold);
box(nCx - 12, nY0 + TILE - 1, 24, 1, [216, 172, 100]); // 门槛暖光
for (let y = 0; y < 10; y++) { // 暖光梯形溢出到地板
  const ww = Math.round(10 + y * 0.9);
  for (let x = nCx - ww; x <= nCx + ww; x++) {
    const i = ((nY0 + TILE + y) * img.w + x) * 4;
    if (i < 0 || i + 2 >= img.px.length) continue;
    img.px[i] = Math.min(255, img.px[i] + 20);
    img.px[i + 1] = Math.min(255, img.px[i + 1] + 13);
    img.px[i + 2] = Math.max(0, img.px[i + 2] - 4);
  }
}
ellipse(nCx, nY0 + TILE + 3, 13, 3, [166, 134, 96]);
ellipse(nCx, nY0 + TILE + 3, 7, 2, [198, 158, 106]);
// 南门（开）：与北门同构的暗洞口（去掉奇怪的小木箱），暖光向房间溢出
const sCx = RX + 8 * TILE + 8;
const sY0 = RY + RH - TILE;
box(sCx - 13, sY0, 26, TILE, C.recess);
frame(sCx - 13, sY0, 26, TILE, C.outline);
box(sCx - 15, sY0, 2, TILE, C.faceDk); box(sCx + 13, sY0, 2, TILE, C.faceHi);
box(sCx - 14, sY0 + TILE - 2, 28, 2, C.corner); // 外侧门楣
frame(sCx - 14, sY0 + TILE - 2, 28, 2, C.outline);
box(sCx - 12, sY0 + 2, 22, 12, C.recessDk);
box(sCx + 6, sY0 + 2, 6, 12, C.woodDk); // 右侧半开门扇
frame(sCx + 6, sY0 + 2, 6, 12, C.outline);
box(sCx + 7, sY0 + 3, 4, 4, [128, 80, 62]); box(sCx + 7, sY0 + 8, 4, 4, [128, 80, 62]);
box(sCx + 7, sY0 + 3, 4, 1, C.woodHi); box(sCx + 7, sY0 + 8, 4, 1, C.woodHi);
ellipse(sCx + 6, sY0 + 8, 1, 1, C.gold);
box(sCx - 12, sY0, 24, 1, [216, 172, 100]); // 房间侧门槛暖光
for (let y = 0; y < 10; y++) { // 暖光向房间内溢出
  const ww = Math.round(10 + y * 0.9);
  const yy = sY0 - 1 - y;
  for (let x = sCx - ww; x <= sCx + ww; x++) {
    const i = (yy * img.w + x) * 4;
    if (i < 0 || i + 2 >= img.px.length) continue;
    img.px[i] = Math.min(255, img.px[i] + 20);
    img.px[i + 1] = Math.min(255, img.px[i + 1] + 13);
    img.px[i + 2] = Math.max(0, img.px[i + 2] - 4);
  }
}
ellipse(sCx, sY0 - 4, 13, 3, [166, 134, 96]);
ellipse(sCx, sY0 - 4, 7, 2, [198, 158, 106]);
// 西门（关）：侧向窄立面
const wCy = RY + 4 * TILE + 8;
for (let x = RX; x < RX + TILE + 4; x++) {
  const t = (x - RX) / (TILE + 4);
  const hh = Math.round(13 - 6 * t);
  box(x, wCy - hh, 1, hh * 2, C.recess);
  put(x, wCy - hh, C.recessDk); put(x, wCy + hh - 1, C.recessDk);
  box(x, wCy - hh - 2, 1, 2, C.faceHi); box(x, wCy + hh, 1, 2, C.faceDk);
  put(x, wCy - hh - 3, C.outline); put(x, wCy + hh + 2, C.outline);
}
doorLeafV(RX + 6, wCy - 12, 12, 25, false);
function doorLeafV(x, y, w, h, locked) {
  frame(x, y, w, h, C.outline);
  box(x + 1, y + 1, w - 2, h - 2, C.wood);
  frame(x + 3, y + 3, w - 6, h - 6, C.woodDk);
  box(x + 4, y + 4, w - 8, h - 8, [128, 80, 62]);
  ellipse(x + w - 4, Math.floor(y + h / 2), 1, 1, C.gold);
  box(x + 1, y + 2, 2, 3, [92, 96, 106]);
  if (locked) { // 小号红锁徽记（不是整扇铁栅）
    const ly = Math.floor(y + h / 2) - 3, lx = Math.floor(x + w / 2) - 3;
    box(lx + 1, ly, 5, 2, C.gold); put(lx, ly + 2, C.gold); put(lx + 6, ly + 2, C.gold);
    box(lx, ly + 2, 7, 5, C.lockRed); frame(lx, ly + 2, 7, 5, C.outline);
    put(lx + 3, ly + 4, C.goldHi);
  }
}
box(RX + 4, wCy - 15, 2, 31, C.faceHi); // 侧门楣柱
// 东门（锁）：侧向 + 红锁徽记
const eCy = RY + 4 * TILE + 8;
for (let x = RX + RW - TILE - 4; x < RX + RW; x++) {
  const t = (RX + RW - x) / (TILE + 4);
  const hh = Math.round(13 - 6 * t);
  box(x, eCy - hh, 1, hh * 2, C.recess);
  put(x, eCy - hh, C.recessDk); put(x, eCy + hh - 1, C.recessDk);
  box(x, eCy - hh - 2, 1, 2, C.faceDk); box(x, eCy + hh, 1, 2, C.faceHi);
  put(x, eCy - hh - 3, C.outline); put(x, eCy + hh + 2, C.outline);
}
doorLeafV(RX + RW - 18, eCy - 12, 12, 25, true);
box(RX + RW - 6, eCy - 15, 2, 31, C.faceHi);
put(RX + RW - 22, eCy - 14, C.lockRed); put(RX + RW - 22, eCy + 13, C.lockRed); // 锁门洞口红边

// ---- 角色 / 敌人 + 双层落地阴影 ----
function pasteSprite(file, fx, fy) { // fx,fy = 脚底中心（逻辑像素）
  const sp = decodePNG(fs.readFileSync(path.join(GAME_DIR, 'assets', 'sprites_hd', `${file}.png`)));
  const ox = Math.round(fx - sp.w / 2), oy = Math.round(fy - sp.h);
  ellipse(fx, fy + 1, 10, 3, C.shadow);
  ellipse(fx, fy + 1, 6, 2, C.shadowIn);
  for (let y = 0; y < sp.h; y++) for (let x = 0; x < sp.w; x++) {
    const i = (y * sp.w + x) * 4;
    if (!sp.px[i + 3]) continue;
    put(ox + x, oy + y, [sp.px[i], sp.px[i + 1], sp.px[i + 2]]);
  }
}
pasteSprite('heroDuoduo_0', fcx - 40, fcy + 26);
pasteSprite('spider_0', fcx + 58, fcy - 8);
pasteSprite('frog_0', fcx - 78, fcy - 26);

const dest = path.join(OUT, 'visual_seed.png');
fs.writeFileSync(dest, encodePNG(img));
console.log('seed preview -> ' + dest);
