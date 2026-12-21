// 程序化精灵精修：保持 alpha 轮廓与尺寸，叠加左上亮 / 右下暗的柔和层次。
// 输出独立覆盖包 assets/sprites_hd，原 assets/sprites 作为 1:1 回退基线不被触碰。
// 用法: node qa/tools/refine_sprites.mjs
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { REDRAW_KEYS, drawIcon } from './icon_art.mjs';
import { GAME_DIR } from './env.mjs';

const ROOT = GAME_DIR;
const SRC = path.join(ROOT, 'assets', 'sprites');
const OUT = path.join(ROOT, 'assets', 'sprites_hd');
fs.mkdirSync(OUT, { recursive: true });

function decodePNG(buf) {
  let off = 8, w = 0, h = 0, bd = 0, ct = 0, il = 0;
  const idat = [];
  while (off + 12 <= buf.length) {
    const len = buf.readUInt32BE(off);
    const type = buf.toString('ascii', off + 4, off + 8);
    const data = buf.subarray(off + 8, off + 8 + len);
    if (type === 'IHDR') {
      w = data.readUInt32BE(0); h = data.readUInt32BE(4);
      bd = data[8]; ct = data[9]; il = data[12];
    } else if (type === 'IDAT') idat.push(data);
    else if (type === 'IEND') break;
    off += 12 + len;
  }
  if (bd !== 8 || ct !== 6 || il !== 0) throw new Error(`unsupported PNG bd=${bd} ct=${ct} il=${il}`);
  const raw = zlib.inflateSync(Buffer.concat(idat));
  const stride = w * 4;
  const px = Buffer.alloc(stride * h);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)];
    const rowStart = y * (stride + 1) + 1;
    for (let x = 0; x < stride; x++) {
      const v = raw[rowStart + x];
      const a = x >= 4 ? px[y * stride + x - 4] : 0;
      const b = y > 0 ? px[(y - 1) * stride + x] : 0;
      const c = (y > 0 && x >= 4) ? px[(y - 1) * stride + x - 4] : 0;
      let pred = 0;
      if (f === 1) pred = a;
      else if (f === 2) pred = b;
      else if (f === 3) pred = (a + b) >> 1;
      else if (f === 4) {
        const p = a + b - c;
        const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
        pred = (pa <= pb && pa <= pc) ? a : (pb <= pc ? b : c);
      } else if (f !== 0) throw new Error(`bad filter ${f}`);
      px[y * stride + x] = (v + pred) & 255;
    }
  }
  return { w, h, px };
}

const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = (c & 1) ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    t[n] = c >>> 0;
  }
  return t;
})();
function crc32(buf) {
  let c = 0xFFFFFFFF;
  for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xFF] ^ (c >>> 8);
  return (c ^ 0xFFFFFFFF) >>> 0;
}
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length, 0);
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(body), 0);
  return Buffer.concat([len, body, crc]);
}
function encodePNG(img) {
  const stride = img.w * 4;
  const raw = Buffer.alloc((stride + 1) * img.h);
  for (let y = 0; y < img.h; y++) {
    img.px.copy(raw, y * (stride + 1) + 1, y * stride, y * stride + stride);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(img.w, 0); ihdr.writeUInt32BE(img.h, 4);
  ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

const clamp255 = (v) => Math.max(0, Math.min(255, Math.round(v)));
function colors(img) {
  const seen = new Set();
  for (let i = 0; i < img.px.length; i += 4) {
    if (img.px[i + 3] === 0) continue;
    seen.add((img.px[i] << 16) | (img.px[i + 1] << 8) | img.px[i + 2]);
  }
  return seen.size;
}

const FOCUS_RE = /^(hero|heart|tear|bullet|boss|piglet|ducky|bird|frog|imp|golem|cinder|bat|wolf|snail|spider|wraith|magma|itemIcons_|coin|key|bombPickup)/;
const ACTOR_LIFT_RE = /^(hero|piglet|ducky|wolf|boss)/;
const HEART_PAL = {
  K: [43, 34, 51],
  D: [142, 43, 69],
  M: [216, 74, 106],
  L: [255, 143, 163],
  H: [255, 227, 234],
};

function shade(img) {
  const out = Buffer.from(img.px);
  const { w, h, px } = img;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      if (px[i + 3] === 0) continue;
      const r = px[i], g = px[i + 1], b = px[i + 2];
      const lum = 0.299 * r + 0.587 * g + 0.114 * b;
      const grad = (x / Math.max(1, w - 1) + y / Math.max(1, h - 1)) * 0.5;
      const target = Math.max(0, Math.min(255, Math.round((lum + (0.5 - grad) * 20) / 12) * 12));
      const scale = lum > 1 ? target / lum : 1;
      out[i] = clamp255(r * scale);
      out[i + 1] = clamp255(g * scale);
      out[i + 2] = clamp255(b * scale);
    }
  }
  return { w, h, px: out };
}

const FLOOR_TINT = {
  1: [202, 160, 106],
  2: [143, 199, 232],
  3: [255, 106, 60],
};
const TINT_ALPHA = 0.10;
function tintFloor(img, rgb) {
  const out = Buffer.from(img.px);
  for (let i = 0; i < out.length; i += 4) {
    if (out[i + 3] === 0) continue;
    out[i] = Math.round(out[i] * (1 - TINT_ALPHA) + rgb[0] * TINT_ALPHA);
    out[i + 1] = Math.round(out[i + 1] * (1 - TINT_ALPHA) + rgb[1] * TINT_ALPHA);
    out[i + 2] = Math.round(out[i + 2] * (1 - TINT_ALPHA) + rgb[2] * TINT_ALPHA);
  }
  return { w: img.w, h: img.h, px: out };
}

const ALPHA_AT = (img, x, y) =>
  (x < 0 || y < 0 || x >= img.w || y >= img.h) ? 0 : img.px[(y * img.w + x) * 4 + 3];

function liftActor(img) {
  const out = Buffer.from(img.px);
  const { w, h, px } = img;
  const mix = (i, rgb, amount) => {
    out[i] = clamp255(out[i] * (1 - amount) + rgb[0] * amount);
    out[i + 1] = clamp255(out[i + 1] * (1 - amount) + rgb[1] * amount);
    out[i + 2] = clamp255(out[i + 2] * (1 - amount) + rgb[2] * amount);
  };
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      if (px[i + 3] === 0) continue;
      const top = ALPHA_AT(img, x, y - 1) === 0;
      const left = ALPHA_AT(img, x - 1, y) === 0;
      const bottom = ALPHA_AT(img, x, y + 1) === 0;
      const right = ALPHA_AT(img, x + 1, y) === 0;
      if (top || left) {
        const warm = y < h * 0.62 && x < w * 0.62;
        mix(i, warm ? [255, 244, 212] : [232, 224, 220], 0.17);
      } else if (bottom || right) {
        mix(i, [46, 30, 48], 0.13);
      } else if (x < w * 0.46 && y < h * 0.46) {
        mix(i, [255, 232, 188], 0.05);
      }
    }
  }
  return { w, h, px: out };
}

function heart(img, empty) {
  const out = Buffer.from(img.px);
  const { w, h, px } = img;
  const alphaAt = (x, y) => (x < 0 || y < 0 || x >= w || y >= h) ? 0 : px[(y * w + x) * 4 + 3];
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      if (px[i + 3] === 0) continue;
      const edge = !alphaAt(x - 1, y) || !alphaAt(x + 1, y)
        || !alphaAt(x, y - 1) || !alphaAt(x, y + 1);
      let ch;
      if (empty) {
        ch = edge ? 'M' : 'D';
      } else if (edge) {
        ch = 'K';
      } else if (x >= w * 0.58 || y >= h * 0.6) {
        ch = 'D';
      } else if (x <= w * 0.38 && y <= h * 0.38) {
        ch = (x + y < (w + h) * 0.26) ? 'H' : 'L';
      } else {
        ch = 'M';
      }
      const c = HEART_PAL[ch];
      out[i] = c[0]; out[i + 1] = c[1]; out[i + 2] = c[2]; out[i + 3] = 255;
    }
  }
  return { w, h, px: out };
}

const map = JSON.parse(fs.readFileSync(path.join(SRC, 'sprites.json'), 'utf8'));
const outMap = {};
const report = [];
for (const [key, meta] of Object.entries(map)) {
  const srcPath = path.join(SRC, meta.file);
  if (!fs.existsSync(srcPath)) throw new Error(`missing source sprite: ${meta.file}`);
  const src = decodePNG(fs.readFileSync(srcPath));
  let refined = src;
  const redrawn = REDRAW_KEYS.has(key) ? drawIcon(key, src.w, src.h) : null;
  const floorMatch = /^floorThemes_([1-3])_/.exec(key);
  if (redrawn != null) refined = redrawn;
  else if (key === 'heartFull' || key === 'heartItem') refined = heart(src, false);
  else if (key === 'heartEmpty') refined = heart(src, true);
  else if (floorMatch) refined = tintFloor(src, FLOOR_TINT[floorMatch[1]]);
  else if (FOCUS_RE.test(key)) {
    refined = shade(src);
    if (ACTOR_LIFT_RE.test(key)) refined = liftActor(refined);
  }
  const changed = refined !== src;
  if (changed) {
    fs.writeFileSync(path.join(OUT, `${key}.png`), encodePNG(refined));
  } else {
    fs.copyFileSync(srcPath, path.join(OUT, `${key}.png`));
  }
  outMap[key] = { file: `${key}.png`, w: refined.w, h: refined.h };
  report.push({ key, size: `${src.w}x${src.h}`, refined: changed,
    colorsBefore: colors(src), colorsAfter: colors(refined) });
}

fs.writeFileSync(path.join(OUT, 'sprites.json'), JSON.stringify(outMap, null, 2));
fs.writeFileSync(path.join(OUT, 'refine_report.json'), JSON.stringify({
  strategy: 'alpha-preserving luminance shading + actor edge lift + heart palette restore',
  total: report.length,
  refined: report.filter((r) => r.refined).length,
  rows: report,
}, null, 2));
console.log(`[refine] ${report.length} sprites, ${report.filter((r) => r.refined).length} refined -> ${OUT}`);
