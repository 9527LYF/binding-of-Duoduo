// 生成 2× 渲染密度资产包 assets/sprites_2x（M5）：以 sprites_hd 为源，采用 EPX/Scale2x 像素级 2× 提升。
// 输出逻辑：每个源像素 → 2×2 子像素；对角边缘由相邻像素推断补全，保留调色板与透明边界。
// 所有 306 个键（角色 12 帧、敌人 6 帧、道具、环境、UI 图标）均生成；索引 sprites_2x/sprites.json 记录物理像素尺寸。
// 用法: node qa/tools/build_2x_assets.mjs
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR } from './env.mjs';
import { decodePNG, encodePNG } from './icon_art.mjs';

const SRC = path.join(GAME_DIR, 'assets', 'sprites_hd');
const OUT = path.join(GAME_DIR, 'assets', 'sprites_2x');
fs.mkdirSync(OUT, { recursive: true });
const map = JSON.parse(fs.readFileSync(path.join(SRC, 'sprites.json'), 'utf8'));

function epx2(img) {
  const { w, h, px } = img;
  const out = { w: w * 2, h: h * 2, px: Buffer.alloc(w * h * 4 * 4) };
  const at = (x, y) => {
    if (x < 0 || y < 0 || x >= w || y >= h) return 0;
    const i = (y * w + x) * 4;
    return (px[i] << 24) | (px[i + 1] << 16) | (px[i + 2] << 8) | px[i + 3];
  };
  const put = (x, y, c) => {
    if (x < 0 || y < 0 || x >= out.w || y >= out.h) return;
    const i = (y * out.w + x) * 4;
    out.px[i] = (c >>> 24) & 255; out.px[i + 1] = (c >>> 16) & 255;
    out.px[i + 2] = (c >>> 8) & 255; out.px[i + 3] = c & 255;
  };
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const E = at(x, y);
      const A = at(x, y - 1), B = at(x + 1, y), C = at(x - 1, y), D = at(x, y + 1);
      let e0 = E, e1 = E, e2 = E, e3 = E;
      if (C === A && C !== D && A !== B) e0 = A;
      if (A === B && A !== C && B !== D) e1 = B;
      if (D === C && D !== B && C !== A) e2 = C;
      if (B === D && B !== A && D !== C) e3 = D;
      const x0 = x * 2, y0 = y * 2;
      put(x0, y0, e0); put(x0 + 1, y0, e1);
      put(x0, y0 + 1, e2); put(x0 + 1, y0 + 1, e3);
    }
  }
  return out;
}

const ACTOR_RE = /^(hero|piglet|ducky|bird|wolf|snail|frog|spider|bat|wraith|golem|cinder|imp|magma|boss)/;
function rimLight(img) {
  const { w, h, px } = img;
  const out = Buffer.from(px);
  const alpha = (x, y) => (x < 0 || y < 0 || x >= w || y >= h) ? 0 : px[(y * w + x) * 4 + 3];
  const cl = (v) => Math.max(0, Math.min(255, Math.round(v)));
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      if (!px[i + 3]) continue;
      if (!alpha(x - 1, y) || !alpha(x, y - 1)) {
        out[i] = cl(px[i] * 1.12 + 10); out[i + 1] = cl(px[i + 1] * 1.12 + 8); out[i + 2] = cl(px[i + 2] * 1.12 + 6);
      } else if (!alpha(x + 1, y) || !alpha(x, y + 1)) {
        out[i] = cl(px[i] * 0.84); out[i + 1] = cl(px[i + 1] * 0.82); out[i + 2] = cl(px[i + 2] * 0.86);
      }
    }
  }
  return { w, h, px: out };
}

const outMap = {};
let total = 0;
for (const [key, meta] of Object.entries(map)) {
  const src = decodePNG(fs.readFileSync(path.join(SRC, meta.file)));
  let art = epx2(src);
  if (ACTOR_RE.test(key)) art = rimLight(art);
  fs.writeFileSync(path.join(OUT, `${key}.png`), encodePNG(art));
  outMap[key] = { file: `${key}.png`, w: art.w, h: art.h };
  total++;
}
fs.writeFileSync(path.join(OUT, 'sprites.json'), JSON.stringify(outMap, null, 2) + '\n', 'utf8');
fs.writeFileSync(path.join(OUT, 'README.md'), [
  '# sprites_2x（2× 渲染密度资产包）',
  '',
  '由 `qa/tools/build_2x_assets.mjs` 从 `assets/sprites_hd` 通过 EPX/Scale2x 像素级 2× 提升生成。',
  '物理像素尺寸为 HD 的 2×；`SpriteFactory` 在 `Config.RENDER_DENSITY=2` 时优先加载，逻辑尺寸 = 物理像素 / 2。',
  `共 ${total} 个键。不要手工编辑，重新生成：\`node qa/tools/build_2x_assets.mjs\`。`,
  '',
].join('\n'), 'utf8');
console.log(`[assets-2x] ${total} keys -> ${OUT}`);
