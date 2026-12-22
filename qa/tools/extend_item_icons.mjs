// 为新增池道具补齐 14x14 基线图标（itemIcons_<id>），随后由 redraw_icons / refine_sprites 生成 HD 覆盖。
// 幂等：只补基线索引中缺失的 itemIcons_*；已存在的基线图标不改动。
// 用法: node qa/tools/extend_item_icons.mjs
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR } from './env.mjs';
import { drawIcon, encodePNG } from './icon_art.mjs';

const SPR = path.join(GAME_DIR, 'assets', 'sprites');
const mapPath = path.join(SPR, 'sprites.json');
const map = JSON.parse(fs.readFileSync(mapPath, 'utf8'));
const itemsSrc = fs.readFileSync(path.join(GAME_DIR, 'data', 'items.gd'), 'utf8');
const ids = [...itemsSrc.matchAll(/\{"id":\s*"([a-zA-Z]+)"/g)].map((m) => m[1]);
let added = 0;
for (const id of ids) {
  const key = `itemIcons_${id}`;
  if (map[key]) continue;
  const art = drawIcon(key, 14, 14);
  if (!art) throw new Error(`icon_art 缺少 ${key} 的画法`);
  fs.writeFileSync(path.join(SPR, `${key}.png`), encodePNG(art));
  map[key] = { file: `${key}.png`, w: art.w, h: art.h };
  added++;
}
// 房间 NPC 图标（与 HD 重画同画法；用于新增的恶魔交易房商人）
const EXTRA_ICONS = [['dealKeeper', 16, 20]];
for (const [key, w, h] of EXTRA_ICONS) {
  if (map[key]) continue;
  const art = drawIcon(key, w, h);
  if (!art) throw new Error(`icon_art 缺少 ${key} 的画法`);
  fs.writeFileSync(path.join(SPR, `${key}.png`), encodePNG(art));
  map[key] = { file: `${key}.png`, w: art.w, h: art.h };
  added++;
}

fs.writeFileSync(mapPath, JSON.stringify(map, null, 2) + '\n', 'utf8');
console.log(`[extend-item-icons] 池道具 ${ids.length} 件，新增基线图标 ${added}，总键数 ${Object.keys(map).length}`);
