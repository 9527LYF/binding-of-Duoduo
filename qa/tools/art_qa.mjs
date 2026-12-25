// 零依赖像素 QA：解码 assets/sprites/*.png，输出测量报告、实看拼图、1 个美术种子资产候选。
// 用法: node qa/tools/art_qa.mjs [输出目录]（默认 qa/reports/pixel-qa，可用 QA_OUT_DIR 覆盖）
// 本机无 Pillow，故用 Node 内置 zlib 手写 PNG 解码/编码，不引入任何 npm 依赖。
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { GAME_DIR, outDir } from './env.mjs';

const ROOT = GAME_DIR;
const SPR = path.join(ROOT, 'assets', 'sprites');
const OUT = process.argv[2] ? path.resolve(process.argv[2]) : outDir('pixel-qa');
fs.mkdirSync(OUT, { recursive: true });

/* ---------------- PNG 解码 ---------------- */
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
  const filters = new Set();
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)];
    filters.add(f);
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
  return { w, h, px, filters: [...filters] };
}

/* ---------------- PNG 编码（RGBA8，filter 0） ---------------- */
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
const savePNG = (name, img) => fs.writeFileSync(path.join(OUT, name), encodePNG(img));

/* ---------------- 单图测量 ---------------- */
function measure(img) {
  const { w, h, px } = img;
  const colors = new Set(), alphas = new Set();
  let opaque = 0, transparent = 0, semi = 0;
  for (let i = 0; i < px.length; i += 4) {
    const r = px[i], g = px[i + 1], b = px[i + 2], a = px[i + 3];
    alphas.add(a);
    if (a === 255) opaque++;
    else if (a === 0) transparent++;
    else semi++;
    if (a > 0) colors.add(((r << 24) | (g << 16) | (b << 8) | a) >>> 0);
  }
  return { w, h, colors: colors.size, opaque, transparent, semi, alphaLevels: alphas.size, filters: img.filters };
}

const sorted = (a) => a.slice().sort((x, y) => x - y);
const pct = (a, p) => a[Math.min(a.length - 1, Math.floor(a.length * p))];
const isInt = (v) => Math.abs(v - Math.round(v)) < 0.01;

/* ---------------- 1. 全量精灵实测 ---------------- */
const map = JSON.parse(fs.readFileSync(path.join(SPR, 'sprites.json'), 'utf8'));
const rows = [];
for (const [key, meta] of Object.entries(map)) {
  const img = decodePNG(fs.readFileSync(path.join(SPR, meta.file)));
  const m = measure(img);
  rows.push({ key, ...m, srcW: meta.w, srcH: meta.h, metaOK: m.w === meta.w && m.h === meta.h });
}
const colorArr = sorted(rows.map((r) => r.colors));
const over32 = rows.filter((r) => r.colors > 32);
const withSemi = rows.filter((r) => r.semi > 0);
const binaryAlpha = rows.filter((r) => r.alphaLevels <= 2);
const semiTotal = rows.reduce((s, r) => s + r.semi, 0);
const filterTypes = [...new Set(rows.flatMap((r) => r.filters))].sort();
const metaMismatch = rows.filter((r) => !r.metaOK);

/* ---------------- 1b. 角色 / 敌人 6 帧序列（行走 0..3 / 攻击 4 / 受击 5） ---------------- */
const ACTOR_BASES = ['heroDuoduo', 'heroDuoduoF', 'heroLandou', 'heroLandouF', 'heroJuanjuan', 'heroJuanjuanF', 'heroTangtang', 'heroTangtangF',
  'piglet', 'ducky', 'bird', 'wolf', 'snail', 'frog', 'spider', 'bat', 'wraith', 'golem',
  'cinder', 'imp', 'magma', 'boss', 'boss2', 'boss3', 'boss4', 'boss5', 'boss6'];
const actorFrameIssues = [];
const actorFrameDiversity = {};
for (const base of ACTOR_BASES) {
  const hashes = new Set();
  const frameCount = base.startsWith('hero') ? 12 : 6;
  for (let f = 0; f < frameCount; f++) {
    const key = `${base}_${f}`;
    const meta = map[key];
    if (!meta || !fs.existsSync(path.join(SPR, meta.file))) { actorFrameIssues.push(`${key}:missing`); continue; }
    const buf = fs.readFileSync(path.join(SPR, meta.file));
    hashes.add(buf.toString('base64'));
    const img = decodePNG(buf);
    const m = measure(img);
    if (m.opaque === 0) actorFrameIssues.push(`${key}:empty`);
  }
  actorFrameDiversity[base] = hashes.size;
  if (hashes.size !== frameCount) actorFrameIssues.push(`${base}:unique=${hashes.size}/${frameCount}`);
}
const actorFramesOK = actorFrameIssues.length === 0;

/* ---------------- 2. 缩放纪律实测 ---------------- */
const cfg = fs.readFileSync(path.join(ROOT, 'autoload', 'config.gd'), 'utf8');
const scales = [];
for (const m of cfg.matchAll(/const\s+([A-Z_]*SCALE)\s*:=\s*([0-9.]+)/g)) {
  scales.push({ name: m[1], value: Number(m[2]), integer: isInt(Number(m[2])) });
}
const hudSrc = fs.readFileSync(path.join(ROOT, 'scenes', 'ui', 'hud.gd'), 'utf8');
const byKey = new Map(rows.map((r) => [r.key, r]));
const drawScales = [];
for (const m of hudSrc.matchAll(/_icon\(\s*"([^"]+)"\s*,([^)]*)\)/g)) {
  const key = m[1];
  const args = m[2].split(',').map((s) => s.trim());
  if (args.length < 4) continue;
  let dw, dh;
  try {
    dw = Function(`"use strict";return (${args[2]})`)();
    dh = Function(`"use strict";return (${args[3]})`)();
  } catch { continue; }
  const src = byKey.get(key);
  if (!src || typeof dw !== 'number' || typeof dh !== 'number') continue;
  const rx = dw / src.w, ry = dh / src.h;
  if (!Number.isFinite(rx) || !Number.isFinite(ry)) continue;
  drawScales.push({
    key, src: `${src.w}x${src.h}`, draw: `${dw.toFixed(2)}x${dh.toFixed(2)}`,
    rx: Number(rx.toFixed(3)), ry: Number(ry.toFixed(3)),
    integerMultiple: isInt(rx) && isInt(ry), aspectKept: Math.abs(rx - ry) < 0.01,
  });
}
const badScales = drawScales.filter((d) => !d.integerMultiple || !d.aspectKept);

/* ---------------- 3. 种子资产候选（仅 1 个，未量产） ---------------- */
const PAL = {
  K: [43, 34, 51],     // 描边
  D: [142, 43, 69],    // 右下阴影
  M: [216, 74, 106],   // 主色
  L: [255, 143, 163],  // 左上亮部
  H: [255, 227, 234],  // 高光过渡
  W: [255, 255, 255],  // 高光点
};
function makeSeed() {
  const w = 16, h = 16, px = Buffer.alloc(w * h * 4);
  const inside = (x, y) => {
    const cx = x + 0.5, cy = y + 0.5;
    const lobeL = Math.hypot(cx - 4.6, cy - 5.2) <= 3.5;
    const lobeR = Math.hypot(cx - 10.4, cy - 5.2) <= 3.5;
    const tip = cy >= 6.0 && cy <= 14.2 && Math.abs(cx - 7.5) <= (7.3 - (cy - 6.0) * 0.94);
    return lobeL || lobeR || tip;
  };
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      if (!inside(x, y)) continue;
      const edge = !inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1);
      let ch = 'M';
      if (edge) ch = 'K';
      else if (x >= 10 || y >= 10) ch = 'D';
      else if (x <= 6 && y <= 6) ch = (x + y < 7) ? 'H' : 'L';
      if (!edge && x >= 3 && x <= 4 && y >= 3 && y <= 4) ch = 'W';
      const i = (y * w + x) * 4, c = PAL[ch];
      px[i] = c[0]; px[i + 1] = c[1]; px[i + 2] = c[2]; px[i + 3] = 255;
    }
  }
  return { w, h, px };
}
const seed = makeSeed();
const seedM = measure(seed);
const seedPass = seedM.colors <= 32 && seedM.semi === 0 && seedM.alphaLevels <= 2 && isInt(3);
savePNG('seed_hud_heart_full.png', seed);

/* ---------------- 4. 实看拼图（整数倍 3x，最近邻，双背景） ---------------- */
const PATTERNS = [
  /^heroDuoduo_0$/, /^heroLandou_0$/, /^heroJuanjuan_0$/, /^heroTangtang_0$/, /heartFull/, /heartEmpty/,
  /coin/, /bombPickup/, /^key/, /itemIcons_/, /boss3_/, /floorThemes_1_floorVars_0/,
];
const picked = [], used = new Set();
for (const re of PATTERNS) {
  const hit = rows.find((r) => re.test(r.key) && !used.has(r.key));
  if (hit) { used.add(hit.key); picked.push(hit.key); }
}
for (const r of rows) {
  if (picked.length >= 10) break;
  if (!used.has(r.key)) { used.add(r.key); picked.push(r.key); }
}
const CW = 120, CH = 120, COLS = 6, ROWS = 2, ZOOM = 3;
const sheet = { w: CW * COLS, h: CH * ROWS, px: Buffer.alloc(CW * COLS * CH * ROWS * 4) };
const BG_DARK = [20, 20, 30], BG_FLOOR = [202, 160, 106];
for (let i = 0; i < sheet.w * sheet.h; i++) {
  const gx = Math.floor((i % sheet.w) / CW);
  const gy = Math.floor(Math.floor(i / sheet.w) / CH);
  const bg = gy === 0 ? BG_DARK : BG_FLOOR;
  const checker = ((Math.floor((i % sheet.w) / 8) + Math.floor(Math.floor(i / sheet.w) / 8)) % 2) === 0 ? 1 : 0.9;
  sheet.px[i * 4] = Math.round(bg[0] * checker);
  sheet.px[i * 4 + 1] = Math.round(bg[1] * checker);
  sheet.px[i * 4 + 2] = Math.round(bg[2] * checker);
  sheet.px[i * 4 + 3] = 255;
}
function blit(dst, src, dx, dy, zoom) {
  for (let y = 0; y < src.h; y++) {
    for (let x = 0; x < src.w; x++) {
      const si = (y * src.w + x) * 4, a = src.px[si + 3];
      if (a === 0) continue;
      const al = a / 255;
      for (let sy = 0; sy < zoom; sy++) {
        for (let sx = 0; sx < zoom; sx++) {
          const px = dx + x * zoom + sx, py = dy + y * zoom + sy;
          if (px < 0 || py < 0 || px >= dst.w || py >= dst.h) continue;
          const di = (py * dst.w + px) * 4;
          for (let c = 0; c < 3; c++) dst.px[di + c] = Math.round(src.px[si + c] * al + dst.px[di + c] * (1 - al));
          dst.px[di + 3] = 255;
        }
      }
    }
  }
}
const cells = [...picked.slice(0, 5), '__SEED__', ...picked.slice(5, 9), '__SEED__', ...picked.slice(9, 10)];
for (let i = 0; i < COLS * ROWS; i++) {
  const key = cells[i];
  if (!key) continue;
  const img = key === '__SEED__' ? seed : decodePNG(fs.readFileSync(path.join(SPR, map[key].file)));
  const gx = i % COLS, gy = Math.floor(i / COLS);
  const dx = Math.round(gx * CW + (CW - img.w * ZOOM) / 2);
  const dy = Math.round(gy * CH + (CH - img.h * ZOOM) / 2);
  blit(sheet, img, dx, dy, ZOOM);
}
savePNG('contact_sheet.png', sheet);

/* ---------------- 5. 报告 ---------------- */
const report = {
  generated: new Date().toISOString(),
  spritesDir: SPR,
  sampleCount: rows.length,
  format: { bitDepth: 8, colorType: 'RGBA', interlace: false, filterTypes },
  spritesMetaMismatch: metaMismatch.map((r) => r.key),
  colors: {
    min: colorArr[0], p50: pct(colorArr, 0.5), p90: pct(colorArr, 0.9), max: colorArr.at(-1),
    over32Count: over32.length,
    over32Ratio: Number((over32.length / rows.length).toFixed(4)),
    top: rows.slice().sort((a, b) => b.colors - a.colors).slice(0, 8).map((r) => ({ key: r.key, colors: r.colors })),
  },
  alpha: {
    filesWithSemi: withSemi.length, semiPixelsTotal: semiTotal,
    binaryAlphaFiles: binaryAlpha.length,
    topSemi: rows.slice().sort((a, b) => b.semi - a.semi).slice(0, 8).map((r) => ({ key: r.key, semi: r.semi })),
  },
  size: {
    minW: Math.min(...rows.map((r) => r.w)), maxW: Math.max(...rows.map((r) => r.w)),
    minH: Math.min(...rows.map((r) => r.h)), maxH: Math.max(...rows.map((r) => r.h)),
  },
  scales,
  hudDrawScales: drawScales,
  badHudDrawScales: badScales,
  seed: { file: 'seed_hud_heart_full.png', ...seedM, pass: seedPass },
  contactSheet: { file: 'contact_sheet.png', w: sheet.w, h: sheet.h, zoom: ZOOM, darkBG: BG_DARK, floorBG: BG_FLOOR, picked },
  actorFrames: { pass: actorFramesOK, bases: ACTOR_BASES.length, heroFrames: 12, enemyFrames: 6, unique: actorFrameDiversity, issues: actorFrameIssues },
};
fs.writeFileSync(path.join(OUT, 'pixel_qa_report.json'), JSON.stringify(report, null, 2));

console.log('=== 像素 QA 实测 ===');
console.log(`样本 ${rows.length} 张 | RGBA8 / 无交错 / filter=${JSON.stringify(filterTypes)} | 元数据不符 ${metaMismatch.length} 张`);
console.log(`尺寸范围 ${report.size.minW}x${report.size.minH} .. ${report.size.maxW}x${report.size.maxH}`);
console.log(`可见色数 min=${report.colors.min} p50=${report.colors.p50} p90=${report.colors.p90} max=${report.colors.max}`);
console.log(`超 32 色: ${over32.length}/${rows.length} (${(report.colors.over32Ratio * 100).toFixed(1)}%)`);
console.log(`半透明(0<a<255): ${withSemi.length} 张含, 合计 ${semiTotal} 像素 | alpha 仅 0/255 的文件 ${binaryAlpha.length}/${rows.length}`);
console.log('色数 Top:', report.colors.top.map((r) => `${r.key}=${r.colors}`).join(', '));
console.log('缩放常量:', scales.map((s) => `${s.name}=${s.value}${s.integer ? '' : '(非整数)'}`).join(', '));
console.log(`HUD _icon 可解析 ${drawScales.length} 处，非整数倍/失比 ${badScales.length} 处`);
for (const d of badScales.slice(0, 8)) console.log(`  - ${d.key}: ${d.src} -> ${d.draw} (rx=${d.rx} ry=${d.ry})`);
console.log(`种子资产: 16x16 色数=${seedM.colors} alphaLevels=${seedM.alphaLevels} semi=${seedM.semi} -> ${seedPass ? 'PASS' : 'FAIL'}`);
console.log(`角色(12 帧)/敌人(6 帧)序列: ${ACTOR_BASES.length} 组 -> ${actorFramesOK ? 'PASS' : 'FAIL ' + actorFrameIssues.slice(0, 6).join(',')}`);
console.log(`输出目录: ${OUT}`);
process.exitCode = actorFramesOK ? 0 : 1;
