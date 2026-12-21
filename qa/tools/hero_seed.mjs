// 三角色剪影种子对照图：3 角色 × 2 帧 × 左右朝向，6 倍放大，确认后才量产 12 张 PNG。
import fs from 'node:fs';
import path from 'node:path';
import {
  canvas, ink, encodePNG, drawDuoduo, drawLandou, drawJuanjuan,
} from './icon_art.mjs';
import { outDir } from './env.mjs';

const OUT = outDir('hero-seed');

const S = 6;
const CELL_W = 24 * S + 16;
const CELL_H = 26 * S + 16;
const COLS = 4, ROWS = 3;
const out = canvas(COLS * CELL_W + 16, ROWS * CELL_H + 16);

function put(x, y, c) {
  if (x < 0 || y < 0 || x >= out.w || y >= out.h) return;
  const i = (y * out.w + x) * 4;
  out.px[i] = c[0]; out.px[i + 1] = c[1]; out.px[i + 2] = c[2]; out.px[i + 3] = 255;
}
function box(x, y, w, h, c) {
  for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) put(xx, yy, c);
}

box(0, 0, out.w, out.h, [24, 18, 30]);
const BG = [[72, 40, 48], [40, 56, 78], [72, 62, 58]];
const painters = [drawDuoduo, drawLandou, drawJuanjuan];
const variants = [
  { frame: 0, flip: false },
  { frame: 1, flip: false },
  { frame: 0, flip: true },
  { frame: 1, flip: true },
];

for (let row = 0; row < ROWS; row++) {
  for (let col = 0; col < COLS; col++) {
    const ox = 8 + col * CELL_W;
    const oy = 8 + row * CELL_H;
    box(ox, oy, CELL_W - 8, CELL_H - 8, BG[row]);
    box(ox, oy, CELL_W - 8, 1, [92, 72, 78]);
    const v = variants[col];
    const sp = canvas(24, 26);
    painters[row](sp, 24, 26, v.frame, v.flip);
    ink(sp);
    const sx = ox + 8, sy = oy + 8;
    for (let y = 0; y < 26; y++) {
      for (let x = 0; x < 24; x++) {
        const i = (y * 24 + x) * 4;
        if (!sp.px[i + 3]) continue;
        const col0 = [sp.px[i], sp.px[i + 1], sp.px[i + 2]];
        for (let yy = 0; yy < S; yy++) {
          for (let xx = 0; xx < S; xx++) put(sx + x * S + xx, sy + y * S + yy, col0);
        }
      }
    }
  }
}

const dest = path.join(OUT, 'heroes_silhouette.png');
fs.writeFileSync(dest, encodePNG(out));
console.log('hero seed -> ' + dest);
