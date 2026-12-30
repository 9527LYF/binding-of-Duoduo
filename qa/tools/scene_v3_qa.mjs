// 场景 v3 全主题资产静态 QA：三章主题（c 青苔遗迹 / frost 霜铃回廊 / magma 熔核深渊）的
// 9 种房间尺寸底图、8 张门洞、4 张覆盖物、前景与标题背景齐全且尺寸合规。
// 用法: node qa/tools/scene_v3_qa.mjs
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR } from './env.mjs';

const DIR = path.join(GAME_DIR, 'assets', 'scene_v3');
const fails = [];
const oks = [];
function check(name, cond, detail = '') {
  if (cond) oks.push(`${name}${detail ? '  [' + detail + ']' : ''}`);
  else fails.push(`${name}${detail ? '  [' + detail + ']' : ''}`);
}
function pngSize(file) {
  if (!fs.existsSync(file)) return null;
  const b = fs.readFileSync(file);
  if (b.length < 24 || b.toString('ascii', 1, 4) !== 'PNG') return null;
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20), bytes: b.length };
}
const SIZES = [];
for (const cols of [15, 17, 19]) for (const rows of [9, 11, 13]) SIZES.push([cols, rows]);
const THEMES = [
  { key: 'c', label: '第 1 章 · 青苔遗迹', fg: false, titleBg: true },
  { key: 'frost', label: '第 2 章 · 霜铃回廊', fg: true, titleBg: false },
  { key: 'magma', label: '第 3 章 · 熔核深渊', fg: true, titleBg: false },
];
for (const th of THEMES) {
  const dir = path.join(DIR, th.key);
  let shellBad = 0;
  let bytes = 0;
  for (const [cols, rows] of SIZES) {
    const sz = pngSize(path.join(dir, `shell_${cols}x${rows}.png`));
    if (!sz || sz.w !== cols * 48 || sz.h !== rows * 48) shellBad++;
    else bytes += sz.bytes;
  }
  check(`${th.label}：9 种尺寸底图（1 美术像素 = 1 逻辑像素 = 48px/格）`, shellBad === 0, `bad=${shellBad}, ${(bytes / 1024).toFixed(0)} KB`);
  let doorBad = 0;
  for (const d of ['n', 's', 'w', 'e']) for (const st of ['open', 'locked']) {
    const sz = pngSize(path.join(dir, `door_${d}_${st}.png`));
    if (!sz || sz.w !== 96 || sz.h !== 96) doorBad++;
  }
  check(`${th.label}：8 张门洞 96×96（四向 × 开/锁）`, doorBad === 0, `bad=${doorBad}`);
  let ovBad = 0;
  for (const k of ['rock', 'rock2', 'grass', 'mud']) {
    const sz = pngSize(path.join(dir, `ov_${k}.png`));
    if (!sz || sz.w !== 48 || sz.h !== 48) ovBad++;
  }
  check(`${th.label}：4 张覆盖物 48×48（岩石/苔石/草丛/泥潭）`, ovBad === 0, `bad=${ovBad}`);
  if (th.fg) {
    let fgBad = 0;
    for (let i = 0; i < 4; i++) {
      const sz = pngSize(path.join(dir, `fg_${i}.png`));
      if (!sz || sz.w !== 40 || sz.h !== 86) fgBad++;
    }
    check(`${th.label}：4 张前景垂挂物 40×86`, fgBad === 0, `bad=${fgBad}`);
  }
  if (th.titleBg) {
    const sz = pngSize(path.join(dir, 'title_bg.png'));
    check(`${th.label}：标题背景 960×540`, !!sz && sz.w === 960 && sz.h === 540);
  }
}

const gen = fs.readFileSync(path.join(GAME_DIR, '..', 'qa', 'tools', 'scene_v3_gen.py'), 'utf8');
check('生成器含三主题调色板（c / frost / magma）', /"c":\s*\{/.test(gen) && /"frost":\s*\{/.test(gen) && /"magma":\s*\{/.test(gen));
const wv = fs.readFileSync(path.join(GAME_DIR, 'scenes', 'world_view.gd'), 'utf8');
check('world_view 主题映射：第 2/3 章走 frost/magma，v3 不再限定第 1 章',
  wv.includes('func _scene_theme_key') && wv.includes('return "frost"') && wv.includes('return "magma"')
  && !wv.includes('if pseudo and floor_n == 1 and _scene_shell(cols, rows)'));
const sh = fs.readFileSync(path.join(GAME_DIR, 'shaders', 'post_grade.gdshader'), 'utf8');
check('post_grade 含低照度动态光照（lowkey + 8 光源 + 边缘压暗）',
  sh.includes('uniform float lowkey') && sh.includes('uniform vec4 light_pos[8]') && sh.includes('edge_dark'));
check('低照度为随机房间（约 1/3 概率，种子/楼层/房间坐标确定性哈希；非每关必暗）',
  wv.includes('const LOWKEY_ROOM_PCT := 34') && wv.includes('func _lowkey_room_enabled()')
  && wv.includes('if _lowkey_room_enabled():') && wv.includes('func _qa_dark_param()'));

for (const o of oks) console.log('OK  ' + o);
for (const f of fails) console.log('FAIL ' + f);
console.log(`scene_v3 QA: ${oks.length} passed, ${fails.length} failed`);
process.exit(fails.length ? 1 : 0);
