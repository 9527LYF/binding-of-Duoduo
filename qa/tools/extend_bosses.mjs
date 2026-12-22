// P3-A 扩展：为 1-2/2-2/3-2 生成 3 个原创 Boss 的 32x32 基线帧 0/1。
// 之后 assets:extend 会为它们生成 2..5 帧；assets:refine 会生成 HD 覆盖包。
// 用法: node qa/tools/extend_bosses.mjs
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR } from './env.mjs';
import { canvas, ink, encodePNG } from './icon_art.mjs';

const SPR = path.join(GAME_DIR, 'assets', 'sprites');
const mapPath = path.join(SPR, 'sprites.json');
const map = JSON.parse(fs.readFileSync(mapPath, 'utf8'));

const put = (c, x, y, col) => {
  x = Math.round(x); y = Math.round(y);
  if (x < 0 || y < 0 || x >= c.w || y >= c.h) return;
  const i = (y * c.w + x) * 4;
  c.px[i] = col[0]; c.px[i + 1] = col[1]; c.px[i + 2] = col[2]; c.px[i + 3] = 255;
};
const box = (c, x, y, w, h, col) => {
  for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) put(c, xx, yy, col);
};
const disc = (c, cx, cy, r, col) => {
  for (let y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++) {
    for (let x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++) {
      if ((x - cx) ** 2 + (y - cy) ** 2 <= r * r) put(c, x, y, col);
    }
  }
};
const ellipse = (c, cx, cy, rx, ry, col) => {
  for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) {
    for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
      if (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1) put(c, x, y, col);
    }
  }
};
const line = (c, x0, y0, x1, y1, col, t = 1) => {
  let x = Math.round(x0), y = Math.round(y0);
  const ex = Math.round(x1), ey = Math.round(y1);
  const dx = Math.abs(ex - x), sx = x < ex ? 1 : -1;
  const dy = -Math.abs(ey - y), sy = y < ey ? 1 : -1;
  let err = dx + dy;
  for (;;) {
    box(c, x, y, t, t, col);
    if (x === ex && y === ey) break;
    const e2 = 2 * err;
    if (e2 >= dy) { err += dy; x += sx; }
    if (e2 <= dx) { err += dx; y += sy; }
  }
};

const K = [43, 34, 51];

// boss4 腐沼巨蟾：圆胖苔绿蟾蜍、背部橙色疣、金黄大眼与宽嘴。
function drawBoss4(frame) {
  const c = canvas(32, 32);
  const dark = [44, 86, 64], moss = [78, 142, 86], light = [132, 190, 110], hi = [196, 228, 152];
  const belly = [224, 210, 132], bellyDk = [174, 148, 84];
  const eye = [255, 224, 108], pupil = [38, 34, 48], wart = [222, 112, 78], tongue = [236, 116, 112];
  // 腿与脚掌（留 2px 边距，供 6 帧位移/倾斜不裁切）
  ellipse(c, 8, 27, 4.5, 2.5, dark); ellipse(c, 24, 27, 4.5, 2.5, dark);
  box(c, 4, 28, 8, 1, moss); box(c, 20, 28, 8, 1, moss);
  // 身体与肚皮
  ellipse(c, 16, 19, 12, 10, dark);
  ellipse(c, 16, 18, 11, 8.5, moss);
  ellipse(c, 16, 22, 7, 5.2, belly);
  ellipse(c, 16, 24, 4.2, 2.8, bellyDk);
  // 背部高光与疣
  ellipse(c, 10, 13, 4, 2.2, light);
  put(c, 8, 12, hi); put(c, 9, 12, hi);
  disc(c, 7, 17, 1.5, wart); disc(c, 25, 15, 1.5, wart); disc(c, 22, 10, 1.2, light);
  // 头顶眼包
  disc(c, 10, 9, 4.2, moss); disc(c, 22, 9, 4.2, moss);
  disc(c, 10, 9, 3.1, light); disc(c, 22, 9, 3.1, light);
  if (frame === 1) {
    line(c, 7, 9, 12, 9, pupil, 2); line(c, 19, 9, 24, 9, pupil, 2);
  } else {
    disc(c, 10, 9, 2.2, eye); disc(c, 22, 9, 2.2, eye);
    box(c, 9, 8, 2, 3, pupil); box(c, 21, 8, 2, 3, pupil);
    put(c, 9, 8, [255, 250, 220]); put(c, 21, 8, [255, 250, 220]);
  }
  // 宽嘴：帧 1 张嘴露舌
  if (frame === 1) {
    ellipse(c, 16, 17, 6.5, 2.4, K);
    ellipse(c, 16, 18, 4.2, 1.2, tongue);
    put(c, 12, 16, [255, 236, 208]); put(c, 19, 16, [255, 236, 208]);
  } else {
    line(c, 9, 17, 14, 18, K, 1); line(c, 14, 18, 18, 18, K, 1); line(c, 18, 18, 23, 17, K, 1);
  }
  box(c, 14, 24, 4, 1, bellyDk);
  ink(c);
  return c;
}

// boss5 霜羽雪鸮：冰蓝圆身、耳羽、金色大眼、展开的霜翼与额前雪晶。
function drawBoss5(frame) {
  const c = canvas(32, 32);
  const navy = [52, 78, 132], blue = [106, 158, 218], ice = [196, 228, 250], white = [242, 250, 255];
  const gold = [255, 214, 92], amber = [232, 140, 62], pupil = [36, 38, 58], beak = [246, 162, 68];
  const wingY = frame === 1 ? 16 : 20;
  // 双翼（帧 1 抬高）
  ellipse(c, 4, wingY, 4, 7, navy); ellipse(c, 28, wingY, 4, 7, navy);
  ellipse(c, 5, wingY - 1, 2.4, 5, blue); ellipse(c, 27, wingY - 1, 2.4, 5, blue);
  line(c, 3, wingY + 3, 6, wingY + 5, ice); line(c, 26, wingY + 5, 29, wingY + 3, ice);
  // 耳羽与身体
  disc(c, 8, 6, 3.5, navy); disc(c, 24, 6, 3.5, navy);
  disc(c, 8, 6, 2.2, blue); disc(c, 24, 6, 2.2, blue);
  ellipse(c, 16, 18, 10, 11, navy);
  ellipse(c, 16, 18, 8.6, 9.5, ice);
  ellipse(c, 16, 21, 6.2, 6.5, white);
  // 额前雪晶
  put(c, 16, 6, white); box(c, 15, 7, 3, 3, blue); put(c, 16, 8, white);
  // 眼睛（帧 1 眨眼）
  if (frame === 1) {
    line(c, 8, 14, 13, 14, pupil, 2); line(c, 19, 14, 24, 14, pupil, 2);
  } else {
    disc(c, 11, 14, 4, white); disc(c, 21, 14, 4, white);
    disc(c, 11, 14, 2.8, gold); disc(c, 21, 14, 2.8, gold);
    disc(c, 11, 14, 1.4, pupil); disc(c, 21, 14, 1.4, pupil);
    put(c, 10, 13, white); put(c, 20, 13, white);
  }
  // 喙与胸羽
  disc(c, 16, 18, 2, beak); put(c, 16, 17, gold); put(c, 16, 20, amber);
  line(c, 13, 23, 16, 25, blue); line(c, 16, 25, 19, 23, blue);
  line(c, 13, 26, 16, 28, blue); line(c, 16, 28, 19, 26, blue);
  // 足爪
  box(c, 12, 29, 3, 1, beak); box(c, 17, 29, 3, 1, beak);
  ink(c);
  return c;
}

// boss6 熔心炎兽：玄武岩甲、橙红熔核、双角与火焰尾。
function drawBoss6(frame) {
  const c = canvas(32, 32);
  const basalt = [64, 42, 60], stone = [108, 68, 78], stoneHi = [154, 98, 94];
  const lava = [244, 102, 56], orange = [255, 146, 64], yellow = [255, 220, 104];
  const horn = [236, 214, 168], hornDk = [176, 144, 108], claw = [248, 182, 88], pupil = [44, 28, 42];
  // 双腿与双爪
  ellipse(c, 9, 27, 4.5, 3, basalt); ellipse(c, 23, 27, 4.5, 3, basalt);
  box(c, 5, 29, 3, 1, claw); box(c, 10, 29, 3, 1, claw);
  box(c, 19, 29, 3, 1, claw); box(c, 24, 29, 3, 1, claw);
  // 手臂
  ellipse(c, 4, 21, 3.5, 5, basalt); ellipse(c, 28, 21, 3.5, 5, basalt);
  box(c, 2, 24, 3, 2, claw); box(c, 27, 24, 3, 2, claw);
  // 躯干、肩甲
  ellipse(c, 16, 19, 11.5, 10, basalt);
  ellipse(c, 16, 17, 10, 7, stone);
  disc(c, 8, 11, 4.5, stone); disc(c, 24, 11, 4.5, stone);
  disc(c, 9, 10, 2.4, stoneHi); disc(c, 23, 10, 2.4, stoneHi);
  // 双角
  line(c, 7, 7, 4, 3, horn, 2); line(c, 25, 7, 28, 3, horn, 2);
  put(c, 4, 2, hornDk); put(c, 28, 2, hornDk);
  // 熔核（帧 1 更亮并张口）
  const core = frame === 1 ? yellow : orange;
  disc(c, 16, 21, 5.2, lava); disc(c, 16, 21, 3.6, core);
  if (frame === 1) disc(c, 16, 21, 2.0, yellow);
  line(c, 11, 18, 14, 17, orange); line(c, 18, 17, 21, 18, orange);
  // 眼与口
  box(c, 10, 12, 2, 2, yellow); box(c, 20, 12, 2, 2, yellow);
  put(c, 11, 12, pupil); put(c, 21, 12, pupil);
  if (frame === 1) {
    ellipse(c, 16, 15, 4, 2, K); disc(c, 16, 16, 1.6, orange);
  } else {
    line(c, 13, 15, 19, 15, K, 1);
  }
  // 尾巴与火苗
  line(c, 26, 24, 29, 27, basalt, 2);
  disc(c, 29, 26, 1.5, orange); put(c, 29, 24, yellow); put(c, 28, 28, lava);
  // 背甲熔纹
  line(c, 7, 18, 9, 22, lava); line(c, 25, 18, 23, 22, lava);
  ink(c);
  return c;
}

const BOSSES = { boss4: drawBoss4, boss5: drawBoss5, boss6: drawBoss6 };
for (const [base, draw] of Object.entries(BOSSES)) {
  for (const frame of [0, 1]) {
    const img = draw(frame);
    const key = `${base}_${frame}`;
    fs.writeFileSync(path.join(SPR, `${key}.png`), encodePNG(img));
    map[key] = { file: `${key}.png`, w: img.w, h: img.h };
  }
}
fs.writeFileSync(mapPath, JSON.stringify(map, null, 2) + '\n', 'utf8');
console.log('[extend-bosses] boss4/boss5/boss6 base frames 0..1 -> 32x32');
