// 只验 12 张角色 HD PNG：尺寸 / RGBA8 / 二值 alpha / 色数 ≤32 / 四角透明 / 三剪影互异。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { ART_TARGETS, decodePNG, encodePNG } from './icon_art.mjs';
import { GAME_DIR, outDir } from './env.mjs';

const ROOT = GAME_DIR;
const HD = path.join(ROOT, 'assets/sprites_hd');
const SHOTS = outDir('hero-art-qa');
const keys = Object.keys(ART_TARGETS).filter((k) => k.startsWith('hero'));
const rows = [];
const masks = {};

for (const key of keys) {
  const file = path.join(HD, `${key}.png`);
  const buf = fs.readFileSync(file);
  const w = buf.readUInt32BE(16), h = buf.readUInt32BE(20);
  const depth = buf[24], colorType = buf[25], interlace = buf[28];
  const img = decodePNG(buf);
  const colors = new Set();
  let semi = 0, opaque = 0;
  const mask = [];
  for (let i = 0; i < img.w * img.h; i++) {
    const a = img.px[i * 4 + 3];
    mask.push(a ? 1 : 0);
    if (a !== 0 && a !== 255) semi++;
    if (a === 255) {
      opaque++;
      colors.add(`${img.px[i * 4]},${img.px[i * 4 + 1]},${img.px[i * 4 + 2]}`);
    }
  }
  const corners = [[0, 0], [img.w - 1, 0], [0, img.h - 1], [img.w - 1, img.h - 1]];
  const cornerAlpha = corners.map(([x, y]) => img.px[(y * img.w + x) * 4 + 3]);
  const ok = w === 24 && h === 26 && depth === 8 && colorType === 6
    && interlace === 0 && semi === 0 && colors.size <= 32
    && cornerAlpha.every((a) => a === 0) && opaque > 80;
  rows.push({ key, w, h, colors: colors.size, semi, opaque, cornerAlpha, ok });
  masks[key] = mask;
}

const diff = (a, b) => {
  let d = 0;
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) d++;
  return d / a.length;
};
const pairs = [
  ['heroDuoduo_0', 'heroLandou_0'],
  ['heroDuoduo_0', 'heroJuanjuan_0'],
  ['heroLandou_0', 'heroJuanjuan_0'],
  ['heroTangtang_0', 'heroDuoduo_0'],
  ['heroTangtang_0', 'heroLandou_0'],
  ['heroTangtang_0', 'heroJuanjuan_0'],
].map(([a, b]) => ({ pair: `${a} vs ${b}`, ratio: +diff(masks[a], masks[b]).toFixed(3) }));
const silhouettesOK = pairs.every((p) => p.ratio > 0.10);
// 12 帧互异：每个角色朝向的 0..11 帧剪影都必须不同（行走 4 + 攻击 2 + 受击 1 + 待机 2 + 特殊/倒地 3）。
const FRAME_BASES = ['heroDuoduo', 'heroDuoduoF', 'heroLandou', 'heroLandouF', 'heroJuanjuan', 'heroJuanjuanF', 'heroTangtang', 'heroTangtangF'];
const frameDiversity = {};
let framesOK = true;
for (const base of FRAME_BASES) {
  const set = new Set();
  for (let f = 0; f < 12; f++) {
    const m = masks[`${base}_${f}`];
    if (!m) { set.add(`missing_${f}`); continue; }
    set.add(m.join(''));
  }
  frameDiversity[base] = set.size;
  if (set.size !== 12 || !masks[`${base}_0`]) framesOK = false;
}
const pass = rows.every((r) => r.ok) && silhouettesOK && framesOK && rows.length === 96;

// 实际 PNG 放大对照图（不是 painter 重画），用于游戏外实看
const S = 6, CW = 24 * S + 16, CH = 26 * S + 16;
const out = { w: keys.length * CW + 16, h: CH + 16, px: Buffer.alloc((keys.length * CW + 16) * (CH + 16) * 4) };
const put = (x, y, c) => {
  if (x < 0 || y < 0 || x >= out.w || y >= out.h) return;
  const i = (y * out.w + x) * 4;
  out.px[i] = c[0]; out.px[i + 1] = c[1]; out.px[i + 2] = c[2]; out.px[i + 3] = 255;
};
for (let y = 0; y < out.h; y++) for (let x = 0; x < out.w; x++) put(x, y, [24, 18, 30]);
for (let k = 0; k < keys.length; k++) {
  const img = decodePNG(fs.readFileSync(path.join(HD, `${keys[k]}.png`)));
  const ox = 8 + k * CW, oy = 8;
  for (let y = 0; y < 26; y++) {
    for (let x = 0; x < 24; x++) {
      const i = (y * 24 + x) * 4;
      if (!img.px[i + 3]) continue;
      const c = [img.px[i], img.px[i + 1], img.px[i + 2]];
      for (let yy = 0; yy < S; yy++) for (let xx = 0; xx < S; xx++) put(ox + x * S + xx, oy + y * S + yy, c);
    }
  }
}
fs.writeFileSync(path.join(SHOTS, 'heroes_actual.png'), encodePNG(out));
fs.writeFileSync(path.join(SHOTS, 'hero_art_qa_report.json'), JSON.stringify({
  pass, frames: { total: rows.length, uniquePerBase: frameDiversity }, rows, pairs,
}, null, 2));
for (const r of rows) console.log(`${r.key}: ${r.w}x${r.h} colors=${r.colors} semi=${r.semi} ${r.ok ? 'OK' : 'FAIL'}`);
for (const p of pairs) console.log(`silhouette ${p.pair}: ${p.ratio}`);
console.log('frame diversity (12/12 required):', FRAME_BASES.map((b) => `${b}=${frameDiversity[b]}`).join(' '));
console.log('hero art QA:', pass ? 'PASS' : 'FAIL');
process.exitCode = pass ? 0 : 1;
