// art_v2 资产包静态 QA：manifest 完整性、PNG 尺寸、帧数/命名规范与关键美术基线。
// 用法: node qa/tools/art_v2_qa.mjs
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR } from './env.mjs';

const DIR = path.join(GAME_DIR, 'assets', 'art_v2');
const fails = [];
const oks = [];
function check(name, cond, detail = '') {
  if (cond) oks.push(`${name}${detail ? '  [' + detail + ']' : ''}`);
  else fails.push(`${name}${detail ? '  [' + detail + ']' : ''}`);
}
function pngSize(file) {
  const b = fs.readFileSync(file);
  if (b.length < 24 || b.toString('ascii', 1, 4) !== 'PNG') return null;
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20), bytes: b.length };
}

const mf = path.join(DIR, 'manifest.json');
check('manifest.json 存在', fs.existsSync(mf));
const manifest = JSON.parse(fs.readFileSync(mf, 'utf8'));
const keys = Object.keys(manifest).filter((k) => !k.startsWith('_'));
check('资产键数量 >= 358（切片：环境 54 + 角色/敌人 276 + UI/拾取 28）', keys.length >= 358, `${keys.length}`);
check('pipeline 元信息', manifest._meta && manifest._meta.pipeline === 'qa/tools/art_v2_gen.py', JSON.stringify(manifest._meta || {}));

let bad = 0;
let bytes = 0;
for (const k of keys) {
  const e = manifest[k];
  const p = path.join(DIR, e.file);
  if (!fs.existsSync(p)) { bad++; fails.push(`缺文件 ${k} -> ${e.file}`); continue; }
  const sz = pngSize(p);
  if (!sz || sz.w !== e.w || sz.h !== e.h) { bad++; fails.push(`尺寸不符 ${k}: manifest ${e.w}x${e.h} vs png ${sz ? sz.w + 'x' + sz.h : 'invalid'}`); continue; }
  if (sz.bytes < 90) { bad++; fails.push(`文件过小（疑似空图）${k}: ${sz.bytes}B`); }
  bytes += sz.bytes;
}
check('全部 PNG 存在、尺寸与 manifest 一致且非空', bad === 0, `${keys.length - bad}/${keys.length}, ${(bytes / 1024).toFixed(1)} KB`);

// 角色：8 组（4 角色 × 正/翻转）× 24 帧，78×84，d=3（显示 78×84 逻辑像素）
const heroIds = ['heroDuoduo', 'heroDuoduoF', 'heroLandou', 'heroLandouF', 'heroJuanjuan', 'heroJuanjuanF', 'heroTangtang', 'heroTangtangF'];
let heroBad = 0;
for (const id of heroIds) for (let f = 0; f < 24; f++) {
  const e = manifest[`${id}_${f}`];
  if (!e || e.w !== 78 || e.h !== 84 || Number(e.d) !== 3) heroBad++;
}
check('角色 8 组 × 24 帧 = 192 张（78×84，d=3 → 原生 1 逻辑像素 = 1 美术像素）', heroBad === 0, `bad=${heroBad}`);

// 敌人：1-1 池 7 种 × 12 帧，d=4
const enemies = ['piglet', 'ducky', 'bird', 'wolf', 'snail', 'frog', 'spider'];
let enemyBad = 0;
for (const id of enemies) for (let f = 0; f < 12; f++) {
  const e = manifest[`${id}_${f}`];
  if (!e || Number(e.d) !== 4 || e.w < 60 || e.h < 56) enemyBad++;
}
check('1-1 敌人池 7 种 × 12 帧 = 84 张（d=4，原生约 60~78px）', enemyBad === 0, `bad=${enemyBad}`);

// 环境：48px 逻辑地砖/砖墙/压边/角柱，96×96 门洞 4 向 × 开/锁
let envBad = 0;
for (let v = 0; v < 8; v++) { const e = manifest[`tile_floor_${v}`]; if (!e || e.w !== 48 || e.h !== 48) envBad++; }
for (let v = 0; v < 6; v++) { const e = manifest[`tile_wall_${v}`]; if (!e || e.w !== 48 || e.h !== 48) envBad++; }
for (const k of ['corner_tl', 'corner_tr', 'corner_bl', 'corner_br']) { const e = manifest[k]; if (!e || e.w !== 48 || e.h !== 48) envBad++; }
for (const d of ['n', 's', 'w', 'e']) for (const st of ['open', 'locked']) { const e = manifest[`doorway_${d}_${st}`]; if (!e || e.w !== 96 || e.h !== 96) envBad++; }
for (const k of ['prop_crate', 'prop_bones', 'prop_mushroom', 'prop_root', 'torch_0', 'torch_1', 'torch_2', 'torch_3', 'fg_vine_0', 'fg_vine_1', 'fg_vine_2', 'fg_vine_3']) { if (!manifest[k]) envBad++; }
check('第 1 章环境套件（8 地砖 / 6 砖墙 / 4 角柱 / 8 门洞 / 道具 / 4 帧火把 / 4 垂藤）', envBad === 0, `bad=${envBad}`);

// UI 与拾取物
let uiBad = 0;
for (const k of ['coin', 'bombPickup', 'key', 'heartItem', 'heartFull', 'heartEmpty', 'tear', 'bulletPink', 'bullet', 'pedestal', 'rock', 'rock2', 'mud', 'grass', 'chest', 'chestOpen', 'exit']) {
  if (!manifest[k]) uiBad++;
}
for (const k of ['ui_coin', 'ui_bomb', 'ui_key', 'ui_panel', 'ui_btn', 'ui_btn_hover', 'ui_btn_active', 'ui_chip']) { const e = manifest[k]; if (!e || e.w !== 64 && e.w !== 24) uiBad++; }
if (!manifest.ui_hud_bar || manifest.ui_hud_bar.w !== 960 || manifest.ui_hud_bar.h !== 64) uiBad++;
if (!manifest.logo_title || manifest.logo_title.w !== 540 || manifest.logo_title.h !== 132) uiBad++;
if (!manifest.ui_title_bg || manifest.ui_title_bg.w !== 960 || manifest.ui_title_bg.h !== 540) uiBad++;
check('UI/拾取物（17 世界拾取 + HUD 图标/九宫格面板/960×64 顶栏/540×132 Logo/960×540 标题背景）', uiBad === 0, `bad=${uiBad}`);

// 源管线存在
for (const f of ['qa/tools/art_v2_gen.py', 'qa/tools/art_v2/core.py', 'qa/tools/art_v2/env_art.py', 'qa/tools/art_v2/actors.py', 'qa/tools/art_v2/ui_art.py']) {
  check(`生成管线存在 ${f}`, fs.existsSync(path.join(GAME_DIR, '..', f)));
}

console.log('=== art_v2 资产 QA ===');
for (const o of oks) console.log('OK  ' + o);
for (const f of fails) console.log('FAIL ' + f);
console.log(`art_v2 QA: ${oks.length} passed, ${fails.length} failed`);
process.exitCode = fails.length ? 1 : 0;
