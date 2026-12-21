// 把程序化重画的关键道具 / 房间元素写进 sprites_hd 覆盖包。
// 用法: node qa/tools/redraw_icons.mjs
import fs from 'node:fs';
import path from 'node:path';
import { REDRAW_KEYS, drawIcon, decodePNG, encodePNG } from './icon_art.mjs';
import { GAME_DIR } from './env.mjs';

const ROOT = GAME_DIR;
const BASE = path.join(ROOT, 'assets', 'sprites');
const OUT = path.join(ROOT, 'assets', 'sprites_hd');
fs.mkdirSync(OUT, { recursive: true });

const baseMap = JSON.parse(fs.readFileSync(path.join(BASE, 'sprites.json'), 'utf8'));
const hdPath = path.join(OUT, 'sprites.json');
const hdMap = fs.existsSync(hdPath)
  ? JSON.parse(fs.readFileSync(hdPath, 'utf8'))
  : JSON.parse(JSON.stringify(baseMap));

const report = [];
for (const key of REDRAW_KEYS) {
  const meta = baseMap[key];
  if (!meta) throw new Error(`[redraw_icons] 基线缺少 ${key}`);
  const src = decodePNG(fs.readFileSync(path.join(BASE, meta.file)));
  const art = drawIcon(key, src.w, src.h);
  if (!art) throw new Error(`[redraw_icons] 没有 ${key} 的画法`);
  fs.writeFileSync(path.join(OUT, `${key}.png`), encodePNG(art));
  hdMap[key] = { file: `${key}.png`, w: art.w, h: art.h };
  const colors = new Set();
  for (let i = 0; i < art.px.length; i += 4) {
    if (art.px[i + 3]) colors.add((art.px[i] << 16) | (art.px[i + 1] << 8) | art.px[i + 2]);
  }
  report.push({ key, size: `${src.w}x${src.h} -> ${art.w}x${art.h}`, colors: colors.size });
}

fs.writeFileSync(hdPath, JSON.stringify(hdMap, null, 2));
fs.writeFileSync(path.join(OUT, 'redraw_report.json'), JSON.stringify({
  strategy: 'PD-16 soft pixel: 1px outline + bounded palette + 135-degree highlight',
  total: report.length, rows: report,
}, null, 2));
console.log(`[redraw_icons] ${report.length} icons -> ${OUT}`);
