// 扩展角色与敌人为 6 帧序列（0..3 行走、4 攻击、5 受击）：
// - 角色：调用 icon_art 的 24x26 重绘后最近邻缩到基线 16x21 写入 assets/sprites；
// - 敌人/Boss：由基线 0/1 帧做确定性整体位移 / 上半身倾斜 / 水平镜像，生成 2..5 帧（不引入新颜色）。
// 生成后仍按 assets:redraw → assets:refine 产出 sprites_hd 覆盖包。
// 用法: node qa/tools/extend_actor_frames.mjs
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR } from './env.mjs';
import { ART_TARGETS, drawIcon, decodePNG, encodePNG } from './icon_art.mjs';

const SPR = path.join(GAME_DIR, 'assets', 'sprites');
const mapPath = path.join(SPR, 'sprites.json');
const map = JSON.parse(fs.readFileSync(mapPath, 'utf8'));

const HERO_BASES = ['heroDuoduo', 'heroDuoduoF', 'heroLandou', 'heroLandouF', 'heroJuanjuan', 'heroJuanjuanF', 'heroTangtang', 'heroTangtangF'];
const ENEMY_BASES = ['piglet', 'ducky', 'bird', 'wolf', 'snail', 'frog', 'spider', 'bat',
  'wraith', 'golem', 'cinder', 'imp', 'magma', 'boss', 'boss2', 'boss3', 'boss4', 'boss5', 'boss6'];

function downsampleNearest(img, w, h) {
  const out = { w, h, px: Buffer.alloc(w * h * 4) };
  for (let y = 0; y < h; y++) {
    const sy = Math.min(img.h - 1, Math.floor((y * img.h) / h));
    for (let x = 0; x < w; x++) {
      const sx = Math.min(img.w - 1, Math.floor((x * img.w) / w));
      const si = (sy * img.w + sx) * 4;
      const di = (y * w + x) * 4;
      out.px[di] = img.px[si];
      out.px[di + 1] = img.px[si + 1];
      out.px[di + 2] = img.px[si + 2];
      out.px[di + 3] = img.px[si + 3];
    }
  }
  return out;
}

const opaque = (img, x, y) => x >= 0 && y >= 0 && x < img.w && y < img.h
  && img.px[(y * img.w + x) * 4 + 3] !== 0;

function shiftWhole(img, dx, dy) {
  const out = { w: img.w, h: img.h, px: Buffer.alloc(img.px.length) };
  for (let y = 0; y < img.h; y++) {
    for (let x = 0; x < img.w; x++) {
      if (!opaque(img, x, y)) continue;
      const nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= img.w || ny >= img.h) return null;
      const si = (y * img.w + x) * 4, di = (ny * img.w + nx) * 4;
      img.px.copy(out.px, di, si, si + 4);
    }
  }
  return out;
}

function leanRows(img, dx, split) {
  const cut = Math.ceil(img.h * split);
  const out = { w: img.w, h: img.h, px: Buffer.alloc(img.px.length) };
  for (let y = 0; y < img.h; y++) {
    for (let x = 0; x < img.w; x++) {
      if (!opaque(img, x, y)) continue;
      const nx = y < cut ? x + dx : x;
      if (nx < 0 || nx >= img.w) return null;
      const si = (y * img.w + x) * 4, di = (y * img.w + nx) * 4;
      img.px.copy(out.px, di, si, si + 4);
    }
  }
  return out;
}

function flipX(img) {
  const out = { w: img.w, h: img.h, px: Buffer.alloc(img.px.length) };
  for (let y = 0; y < img.h; y++) {
    for (let x = 0; x < img.w; x++) {
      const si = (y * img.w + x) * 4;
      if (!img.px[si + 3]) continue;
      const di = (y * img.w + (img.w - 1 - x)) * 4;
      img.px.copy(out.px, di, si, si + 4);
    }
  }
  return out;
}

const same = (a, b) => a.w === b.w && a.h === b.h && a.px.equals(b.px);

function makeEnemyFrames(f0, f1) {
  const used = [f0, f1];
  const pick = (cands) => {
    for (const c of cands) {
      if (!c) continue;
      if (used.some((u) => same(u, c))) continue;
      used.push(c);
      return c;
    }
    return null;
  };
  const f2 = pick([
    shiftWhole(f0, 0, 1), shiftWhole(f0, 0, -1), shiftWhole(f0, -1, 0), shiftWhole(f0, 1, 0),
    leanRows(f0, 1, 0.60), leanRows(f0, -1, 0.60), flipX(f0),
  ]);
  const f3 = pick([
    shiftWhole(f1, 0, -1), shiftWhole(f1, 0, 1), shiftWhole(f1, 1, 0), shiftWhole(f1, -1, 0),
    leanRows(f1, -1, 0.60), leanRows(f1, 1, 0.60), flipX(f1),
  ]);
  const f4 = pick([
    leanRows(f1, 1, 0.58), leanRows(f1, -1, 0.58), leanRows(f1, 1, 0.72), leanRows(f1, -1, 0.72),
    shiftWhole(f1, 1, 0), shiftWhole(f1, -1, 0), shiftWhole(f1, 0, -1), shiftWhole(f1, 0, 1),
    flipX(f1),
  ]);
  const f5 = pick([
    leanRows(f0, -1, 0.55), leanRows(f0, 1, 0.55), leanRows(f0, -1, 0.70), leanRows(f0, 1, 0.70),
    shiftWhole(f0, -1, 0), shiftWhole(f0, 1, 0), shiftWhole(f0, 0, -1), shiftWhole(f0, 0, 1),
    flipX(f0),
  ]);
  return [f0, f1, f2, f3, f4, f5];
}

function saveSprite(key, img) {
  fs.writeFileSync(path.join(SPR, `${key}.png`), encodePNG(img));
  map[key] = { file: `${key}.png`, w: img.w, h: img.h };
}

let heroAdded = 0;
let enemyAdded = 0;
const heroRef = map['heroDuoduo_0'];
if (!heroRef) throw new Error('缺少角色参考尺寸 heroDuoduo_0');

for (const base of HERO_BASES) {
  for (const frame of [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]) {
    const key = `${base}_${frame}`;
    if (!ART_TARGETS[key]) throw new Error(`ART_TARGETS 缺少 ${key}`);
    if (frame < 2 && map[key]) continue;
    const hd = drawIcon(key, ART_TARGETS[key][0], ART_TARGETS[key][1]);
    if (!hd) throw new Error(`drawIcon 无输出: ${key}`);
    const ref = map[`${base}_0`] || heroRef;
    const baseImg = downsampleNearest(hd, ref.w, ref.h);
    saveSprite(key, baseImg);
    heroAdded++;
  }
}

for (const base of ENEMY_BASES) {
  const m0 = map[`${base}_0`], m1 = map[`${base}_1`];
  if (!m0 || !m1) throw new Error(`缺少敌人基础帧: ${base}`);
  const f0 = decodePNG(fs.readFileSync(path.join(SPR, m0.file)));
  const f1 = decodePNG(fs.readFileSync(path.join(SPR, m1.file)));
  const frames = makeEnemyFrames(f0, f1);
  for (const frame of [2, 3, 4, 5]) {
    if (!frames[frame]) throw new Error(`无法为 ${base} 生成唯一帧 ${frame}`);
    saveSprite(`${base}_${frame}`, frames[frame]);
    enemyAdded++;
  }
}

fs.writeFileSync(mapPath, JSON.stringify(map, null, 2) + '\n', 'utf8');
console.log(`[extend-frames] hero +${heroAdded}, enemy +${enemyAdded}, total keys=${Object.keys(map).length}`);
