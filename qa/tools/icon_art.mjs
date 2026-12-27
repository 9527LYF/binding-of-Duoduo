// 关键道具与房间元素的程序化像素重画（PD-16 家族）。
// 只输出 sprites_hd 覆盖包，1:1 基线 assets/sprites 永不改动。
// 被 refine_sprites.mjs 复用，保证重新精修时不会把重画成果洗掉。
import zlib from 'node:zlib';

const P = {
  K: [43, 34, 51], S: [92, 58, 74], D: [58, 48, 66],
  W: [255, 244, 222], G: [214, 196, 166], M: [176, 150, 118],
  R: [222, 72, 88], O: [246, 140, 72], Y: [255, 214, 92],
  B: [86, 158, 236], C: [118, 220, 230], N: [92, 158, 112],
  V: [156, 112, 214], P: [236, 140, 190], L: [255, 173, 96],
};

const canvas = (w, h) => ({ w, h, px: Buffer.alloc(w * h * 4) });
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
const ring = (c, cx, cy, r, col, thick = 1) => {
  for (let y = Math.floor(cy - r - 1); y <= Math.ceil(cy + r + 1); y++) {
    for (let x = Math.floor(cx - r - 1); x <= Math.ceil(cx + r + 1); x++) {
      const d = Math.sqrt((x - cx) ** 2 + (y - cy) ** 2);
      if (Math.abs(d - r) < thick) put(c, x, y, col);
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
    for (let oy = 0; oy < t; oy++) for (let ox = 0; ox < t; ox++) put(c, x + ox, y + oy, col);
    if (x === ex && y === ey) break;
    const e2 = 2 * err;
    if (e2 >= dy) { err += dy; x += sx; }
    if (e2 <= dx) { err += dx; y += sy; }
  }
};
const heart = (c, cx, cy, m, l) => {
  const rows = ['0110110', '1111111', '1111111', '0111110', '0011100', '0001000'];
  rows.forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      if (row[x] === '1') put(c, cx - 3 + x, cy - 3 + y, x + y < 5 ? l : m);
    }
  });
};
const ink = (c) => {
  const before = Buffer.from(c.px);
  const alpha = (x, y) => (x < 0 || y < 0 || x >= c.w || y >= c.h)
    ? 0 : before[(y * c.w + x) * 4 + 3];
  for (let y = 0; y < c.h; y++) {
    for (let x = 0; x < c.w; x++) {
      if (!alpha(x, y)) continue;
      if (!alpha(x - 1, y) || !alpha(x + 1, y) || !alpha(x, y - 1) || !alpha(x, y + 1)) {
        put(c, x, y, P.K);
      }
    }
  }
};

const ITEM = {
  dmg(c) {
    line(c, 4, 10, 9, 4, P.W, 3); line(c, 9, 4, 12, 1, P.Y, 2);
    line(c, 2, 9, 7, 12, P.O, 2); line(c, 2, 11, 4, 13, P.O, 2);
    box(c, 3, 10, 2, 2, P.Y); put(c, 11, 2, P.W);
  },
  speed(c) {
    box(c, 4, 6, 4, 5, P.N); box(c, 6, 9, 6, 3, P.N);
    box(c, 4, 11, 9, 1, P.K); box(c, 5, 7, 2, 3, P.C);
    for (let i = 0; i < 4; i++) {
      line(c, 4, 6 + i, 1, 3 + i, i % 2 ? P.C : P.W);
      line(c, 5, 7 + i, 3, 4 + i, i % 2 ? P.W : P.C);
    }
  },
  rate(c) {
    for (let i = 0; i < 3; i++) {
      const x = 1 + i * 4, col = [P.Y, P.O, P.R][i];
      line(c, x, 4, x + 3, 7, col, 2); line(c, x + 3, 7, x, 10, col, 2);
      put(c, x + 3, 7, P.W);
    }
  },
  range(c) {
    ring(c, 8, 7, 4, P.B); ring(c, 8, 7, 2, P.C);
    line(c, 2, 12, 10, 6, P.Y, 2); line(c, 10, 6, 12, 4, P.W, 2);
    put(c, 8, 7, P.R);
  },
  heartup(c) {
    heart(c, 6, 8, P.R, P.P);
    box(c, 11, 2, 1, 5, P.W); box(c, 9, 4, 5, 1, P.W);
  },
  homing(c) {
    box(c, 2, 3, 4, 7, P.B); box(c, 8, 3, 4, 7, P.B); box(c, 2, 3, 10, 3, P.B);
    box(c, 2, 9, 4, 2, P.C); box(c, 8, 9, 4, 2, P.C);
    box(c, 5, 5, 4, 2, P.W);
  },
  triple(c) {
    for (let i = 0; i < 3; i++) {
      const y = 2 + i * 5, col = [P.R, P.O, P.Y][i];
      line(c, 1, y + 1, 9, y + 1, col, 2);
      line(c, 7, y - 1, 11, y + 1, col, 2); line(c, 7, y + 3, 11, y + 1, col, 2);
      put(c, 10, y + 1, P.W);
    }
  },
  pierce(c) {
    ring(c, 9, 7, 4, P.V); box(c, 9, 4, 1, 7, P.V);
    line(c, 1, 7, 13, 7, P.Y, 2);
    line(c, 11, 5, 13, 7, P.W, 2); line(c, 11, 9, 13, 7, P.W, 2);
  },
  mudspray(c) {
    disc(c, 7, 9, 3, P.M); box(c, 5, 9, 4, 2, P.O);
    [[3, 5], [11, 4], [12, 9], [4, 3]].forEach(([x, y], i) => disc(c, x, y, i % 2 ? 1 : 2, P.O));
    put(c, 7, 7, P.Y);
  },
  explosive(c) {
    disc(c, 6, 8, 4, P.K); disc(c, 5, 7, 2, P.S);
    line(c, 9, 5, 11, 2, P.O, 2);
    [[11, 1], [13, 2], [11, 3], [9, 1]].forEach(([x, y]) => put(c, x, y, P.Y));
    put(c, 11, 2, P.W);
  },
  lifesteal(c) {
    heart(c, 5, 7, P.R, P.P);
    line(c, 10, 3, 11, 8, P.W, 2); line(c, 12, 4, 11, 8, P.W);
    box(c, 11, 9, 2, 3, P.S);
  },
  freeze(c) {
    for (let i = 0; i < 3; i++) {
      const a = i * Math.PI / 3;
      const dx = Math.cos(a) * 5, dy = Math.sin(a) * 5;
      line(c, 7 - dx, 7 - dy, 7 + dx, 7 + dy, P.C, 2);
      for (const s of [-1, 1]) {
        const bx = 7 + dx * 0.65, by = 7 + dy * 0.65;
        line(c, bx, by, bx - dy * 0.4 * s, by + dx * 0.4 * s, P.W);
      }
    }
    put(c, 7, 7, P.W);
  },
  lucky(c) {
    [[5, 5], [9, 5], [5, 9], [9, 9]].forEach(([x, y]) => disc(c, x, y, 2, P.N));
    box(c, 6, 6, 2, 2, P.Y); line(c, 7, 10, 7, 13, P.N, 2);
    put(c, 5, 5, P.W); put(c, 9, 9, P.W);
  },
  thunder(c) {
    line(c, 8, 1, 4, 8, P.Y, 2); line(c, 4, 8, 8, 8, P.Y, 2);
    line(c, 8, 8, 5, 13, P.Y, 2); line(c, 5, 13, 11, 6, P.Y, 2);
    line(c, 9, 3, 6, 7, P.W); line(c, 10, 7, 7, 10, P.W);
  },
  wings(c) {
    for (let i = 0; i < 5; i++) {
      const y = 3 + i * 2;
      line(c, 6, y + 2, 1, y, i % 2 ? P.C : P.W);
      line(c, 7, y + 2, 12, y, i % 2 ? P.C : P.W);
      put(c, 2, y + 1, P.B); put(c, 11, y + 1, P.B);
    }
    box(c, 6, 4, 2, 8, P.B); box(c, 6, 12, 2, 1, P.W);
  },
  glass(c) {
    line(c, 7, 1, 12, 7, P.C, 2); line(c, 12, 7, 7, 13, P.C, 2);
    line(c, 7, 13, 2, 7, P.C, 2); line(c, 2, 7, 7, 1, P.C, 2);
    line(c, 7, 2, 7, 12, P.W); line(c, 7, 6, 11, 8, P.W); line(c, 7, 9, 3, 7, P.W);
  },
  bounce(c) {
    for (let i = 0; i < 5; i++) put(c, 3 + i, 10 - Math.round(Math.sin(i / 4 * Math.PI) * 5), P.C);
    disc(c, 10, 10, 2, P.R); put(c, 10, 9, P.W);
    box(c, 2, 12, 12, 1, P.S);
  },
  farsight(c) {
    for (let x = 1; x <= 12; x++) {
      const d = Math.abs(x - 7) / 6;
      const h = Math.round(4 * Math.sqrt(Math.max(0, 1 - d * d)));
      put(c, x, 7 - h, P.V); put(c, x, 7 + h, P.V);
    }
    disc(c, 7, 7, 3, P.B); disc(c, 7, 7, 1, P.K); put(c, 6, 6, P.W);
  },
  blink(c) {
    // 流萤闪步：斜向箭矢 + 残影拖尾
    for (let i = 0; i < 4; i++) line(c, 1 + i * 2, 12 - i * 0, 2 + i * 2, 12, P.C);
    line(c, 3, 10, 11, 3, P.W, 2); line(c, 8, 2, 11, 3, P.Y, 2); line(c, 11, 3, 10, 6, P.Y, 2);
    put(c, 3, 11, P.B); put(c, 5, 9, P.B); put(c, 1, 12, P.C);
  },
  purify(c) {
    // 净泪铃：铃铛 + 净化光环
    box(c, 6, 1, 2, 2, P.Y); disc(c, 7, 8, 4, P.B); box(c, 3, 9, 9, 2, P.C);
    disc(c, 7, 11, 1, P.Y); box(c, 5, 6, 3, 1, P.W);
    ring(c, 7, 7, 6, P.C);
  },
  nova(c) {
    // 星屑爆裂：四射星芒
    for (let i = 0; i < 4; i++) {
      const a = Math.PI / 2 * i + Math.PI / 4;
      line(c, 7, 7, 7 + Math.cos(a) * 6, 7 + Math.sin(a) * 6, P.O, 2);
    }
    line(c, 7, 1, 7, 13, P.Y, 2); line(c, 1, 7, 13, 7, P.Y, 2);
    disc(c, 7, 7, 3, P.Y); disc(c, 7, 7, 1, P.W);
  },
  sprout(c) {
    // 双叶芽：茎 + 两片叶子
    box(c, 6, 7, 2, 6, P.N); line(c, 7, 8, 3, 4, P.N, 2); line(c, 7, 8, 10, 3, P.N, 2);
    disc(c, 3, 4, 2, P.G); disc(c, 10, 3, 2, P.G);
    put(c, 2, 3, P.W); put(c, 10, 2, P.W); put(c, 7, 12, P.M);
  },
  orbit(c) {
    // 星轨环：中心 + 环绕星点
    ring(c, 7, 7, 5, P.V); ring(c, 7, 7, 3, P.C);
    disc(c, 7, 7, 2, P.Y); put(c, 12, 6, P.B); put(c, 2, 9, P.B);
    put(c, 8, 2, P.W); put(c, 6, 12, P.W);
  },
  souljar(c) {
    // 拾魂罐：罐子 + 蓝色魂火
    box(c, 4, 3, 6, 2, P.G); box(c, 3, 5, 8, 7, P.V); box(c, 4, 6, 6, 5, P.L);
    disc(c, 7, 8, 2, P.B); put(c, 7, 7, P.W); put(c, 5, 4, P.W);
    box(c, 4, 12, 6, 1, P.G);
  },
  potion(c) {
    box(c, 6, 2, 2, 3, P.G); box(c, 5, 1, 4, 1, P.O);
    disc(c, 7, 9, 4, P.G); box(c, 4, 9, 6, 3, P.R);
    put(c, 5, 6, P.W); put(c, 6, 7, P.W);
  },
  mint(c) {
    box(c, 2, 6, 10, 6, P.O); box(c, 3, 5, 8, 1, P.Y); box(c, 4, 8, 6, 2, P.Y);
    disc(c, 7, 4, 2, P.Y); put(c, 7, 3, P.W); put(c, 7, 4, P.O);
    box(c, 4, 12, 6, 1, P.S);
  },
  turret(c) {
    disc(c, 7, 9, 4, P.B); box(c, 6, 5, 2, 4, P.C); box(c, 9, 6, 4, 2, P.C);
    disc(c, 7, 9, 2, P.W); put(c, 12, 6, P.Y); box(c, 4, 12, 6, 1, P.S);
  },
  lullaby(c) {
    disc(c, 7, 8, 4, P.C); box(c, 4, 10, 6, 2, P.B); box(c, 6, 2, 2, 2, P.Y);
    disc(c, 7, 12, 1, P.Y); put(c, 4, 6, P.W); put(c, 10, 8, P.W);
    line(c, 1, 3, 3, 5, P.W); line(c, 11, 4, 13, 2, P.W);
  },
  snowbloom(c) {
    for (let i = 0; i < 3; i++) {
      const a = i * Math.PI / 3;
      line(c, 7 - Math.cos(a) * 5, 7 - Math.sin(a) * 5, 7 + Math.cos(a) * 5, 7 + Math.sin(a) * 5, P.C, 2);
    }
    disc(c, 7, 7, 2, P.W); put(c, 7, 7, P.B); put(c, 3, 3, P.C); put(c, 11, 11, P.C);
  },
  luckycat(c) {
    disc(c, 7, 8, 4, P.Y); disc(c, 4, 4, 2, P.O); disc(c, 10, 4, 2, P.O);
    box(c, 5, 7, 1, 2, P.K); box(c, 8, 7, 1, 2, P.K); put(c, 7, 9, P.R);
    box(c, 3, 12, 8, 1, P.S); put(c, 11, 5, P.W);
  },
  magnet(c) {
    box(c, 3, 3, 3, 7, P.R); box(c, 8, 3, 3, 7, P.R); box(c, 3, 9, 8, 3, P.R);
    box(c, 3, 2, 3, 2, P.W); box(c, 8, 2, 3, 2, P.W); box(c, 5, 10, 4, 2, P.O);
    put(c, 4, 12, P.B); put(c, 10, 12, P.B);
  },
  soulshard(c) {
    line(c, 7, 1, 11, 7, P.C, 2); line(c, 11, 7, 7, 13, P.B, 2);
    line(c, 7, 13, 3, 7, P.V, 2); line(c, 3, 7, 7, 1, P.C, 2);
    disc(c, 7, 7, 2, P.W); put(c, 7, 5, P.C);
  },
  knockback(c) {
    disc(c, 7, 7, 4, P.R); box(c, 3, 5, 3, 4, P.P); box(c, 8, 5, 3, 4, P.P);
    line(c, 1, 11, 4, 8, P.Y, 2); line(c, 10, 8, 13, 11, P.Y, 2);
    put(c, 7, 6, P.W);
  },
  battery(c) {
    box(c, 4, 3, 6, 9, P.N); box(c, 6, 1, 2, 2, P.Y); box(c, 5, 5, 4, 2, P.Y);
    line(c, 7, 6, 5, 9, P.W, 1); line(c, 5, 9, 8, 9, P.W, 1); line(c, 8, 9, 6, 12, P.W, 1);
    box(c, 4, 12, 6, 1, P.S);
  },
  guard(c) {
    line(c, 2, 3, 7, 1, P.B, 2); line(c, 12, 3, 7, 1, P.B, 2);
    box(c, 3, 4, 8, 5, P.B); disc(c, 7, 9, 3, P.B); box(c, 6, 11, 2, 2, P.B);
    line(c, 7, 4, 7, 10, P.C); line(c, 4, 6, 10, 6, P.C); put(c, 7, 6, P.W);
  },
  spike(c) {
    disc(c, 7, 7, 3, P.S); disc(c, 7, 7, 2, P.G);
    for (let i = 0; i < 8; i++) {
      const a = i * Math.PI / 4;
      line(c, 7 + Math.cos(a) * 3, 7 + Math.sin(a) * 3, 7 + Math.cos(a) * 6, 7 + Math.sin(a) * 6, P.Y);
    }
    put(c, 7, 7, P.R);
  },
  coil(c) {
    ring(c, 7, 7, 5, P.B); ring(c, 7, 7, 3, P.C);
    line(c, 6, 2, 4, 6, P.Y, 1); line(c, 4, 6, 7, 6, P.Y, 1);
    line(c, 7, 6, 5, 10, P.Y, 1); line(c, 5, 10, 9, 10, P.Y, 1);
    disc(c, 7, 7, 1, P.W);
  },
  echo(c) {
    ring(c, 6, 7, 4, P.C); ring(c, 6, 7, 2, P.B);
    box(c, 10, 3, 2, 8, P.Y); box(c, 10, 3, 4, 2, P.Y); put(c, 12, 5, P.O);
    put(c, 6, 7, P.W); put(c, 3, 3, P.W); put(c, 4, 11, P.C);
  },
  splash(c) {
    disc(c, 7, 9, 4, P.B); disc(c, 7, 9, 2, P.C);
    [[3, 4], [10, 3], [11, 6], [4, 2]].forEach(([x, y]) => put(c, x, y, P.W));
    box(c, 2, 12, 10, 1, P.B); put(c, 7, 6, P.W);
  },
  ricochet(c) {
    line(c, 1, 10, 4, 6, P.C); line(c, 4, 6, 7, 10, P.C); line(c, 7, 10, 10, 5, P.C); line(c, 10, 5, 13, 4, P.W);
    disc(c, 10, 5, 2, P.Y); put(c, 10, 4, P.W); box(c, 2, 12, 10, 1, P.S);
  },
  bigtear(c) {
    disc(c, 7, 9, 4, P.B); disc(c, 7, 9, 2, P.C); box(c, 6, 2, 2, 4, P.B);
    put(c, 7, 1, P.W); put(c, 5, 5, P.W); put(c, 4, 7, P.W); put(c, 9, 11, P.B);
  },
  soulbloom(c) {
    for (let i = 0; i < 4; i++) {
      const a = i * Math.PI / 2 + Math.PI / 4;
      disc(c, 7 + Math.cos(a) * 4, 7 + Math.sin(a) * 4, 2, i % 2 ? P.C : P.B);
    }
    disc(c, 7, 7, 2, P.W); put(c, 7, 7, P.Y); box(c, 6, 11, 2, 2, P.N);
  },
  soulprism(c) {
    line(c, 7, 1, 12, 6, P.C, 2); line(c, 12, 6, 7, 13, P.B, 2);
    line(c, 7, 13, 2, 6, P.V, 2); line(c, 2, 6, 7, 1, P.C, 2);
    line(c, 7, 3, 7, 11, P.W); line(c, 4, 7, 10, 7, P.C); put(c, 7, 6, P.W);
  },
  soulcage(c) {
    box(c, 2, 4, 10, 2, P.B); box(c, 3, 6, 2, 6, P.B); box(c, 6, 6, 2, 6, P.B);
    box(c, 9, 6, 2, 6, P.B); box(c, 2, 11, 10, 2, P.C);
    disc(c, 7, 2, 1, P.Y); put(c, 7, 8, P.W); put(c, 7, 7, P.C);
  },
  frenzy(c) {
    disc(c, 6, 8, 3, P.R); disc(c, 5, 7, 1, P.P); box(c, 8, 4, 2, 5, P.R);
    line(c, 9, 4, 11, 1, P.N, 2); put(c, 11, 1, P.G); put(c, 12, 3, P.Y);
    put(c, 4, 11, P.O); put(c, 3, 12, P.Y);
  },
  jackpot(c) {
    disc(c, 7, 8, 4, P.Y); ring(c, 7, 8, 3, P.O); disc(c, 7, 8, 1, P.W);
    put(c, 2, 3, P.W); put(c, 11, 3, P.W); put(c, 12, 11, P.C); put(c, 7, 2, P.Y);
  },
  moss(c) {
    disc(c, 5, 10, 3, P.N); disc(c, 9, 9, 3, P.G); disc(c, 7, 11, 2, P.N);
    put(c, 3, 8, P.W); put(c, 10, 6, P.Y); box(c, 2, 12, 10, 1, P.S);
  },
  slowfield(c) {
    ring(c, 7, 7, 5, P.C); ring(c, 7, 7, 3, P.B);
    line(c, 7, 3, 7, 11, P.W, 1); line(c, 3, 7, 11, 7, P.W, 1);
    put(c, 7, 7, P.Y); put(c, 9, 4, P.W); put(c, 4, 10, P.C);
  },
  greedy(c) {
    ellipse(c, 7, 8, 4, 5, P.V); disc(c, 7, 5, 2, P.Y);
    put(c, 6, 5, P.K); put(c, 8, 5, P.K); put(c, 7, 8, P.Y);
    box(c, 4, 10, 6, 2, P.O); put(c, 2, 12, P.Y); put(c, 12, 2, P.Y); put(c, 11, 12, P.W);
  },
  // ---- P6：32 件新池道具图标 ----
  slingshot(c) {
    line(c, 3, 12, 5, 5, P.M, 2); line(c, 10, 12, 8, 5, P.M, 2);
    line(c, 5, 5, 8, 5, P.R, 1); line(c, 3, 12, 4, 7, P.G, 1);
    disc(c, 7, 6, 1, P.Y);
  },
  luckyboot(c) {
    box(c, 3, 5, 4, 6, P.N); box(c, 6, 6, 4, 2, P.N); box(c, 7, 8, 4, 3, P.N);
    box(c, 2, 11, 10, 2, P.K); put(c, 5, 4, P.G); disc(c, 10, 2, 1, P.Y);
  },
  bandage(c) {
    box(c, 3, 6, 8, 3, P.W); box(c, 5, 4, 4, 7, P.G);
    box(c, 6, 7, 2, 2, P.R); box(c, 2, 7, 10, 1, P.D);
  },
  soulamber(c) {
    disc(c, 7, 7, 4, P.B); disc(c, 7, 7, 2, P.C);
    put(c, 5, 5, P.W); put(c, 7, 10, P.V); box(c, 6, 3, 2, 1, P.W);
  },
  crit(c) {
    line(c, 4, 2, 7, 11, P.R, 2); line(c, 7, 11, 10, 2, P.P, 2);
    box(c, 4, 2, 6, 2, P.W); put(c, 7, 7, P.Y);
  },
  claw(c) {
    line(c, 3, 3, 5, 11, P.Y, 1); line(c, 6, 2, 7, 12, P.W, 1);
    line(c, 10, 3, 8, 11, P.O, 1); box(c, 3, 11, 7, 2, P.S);
  },
  syrup(c) {
    box(c, 5, 2, 4, 2, P.M); box(c, 4, 4, 6, 8, P.O); box(c, 5, 5, 4, 4, P.Y);
    put(c, 7, 2, P.W); put(c, 3, 10, P.O); put(c, 11, 11, P.O);
  },
  pepper(c) {
    line(c, 4, 2, 6, 4, P.N, 2); line(c, 5, 4, 8, 10, P.R, 3);
    line(c, 8, 10, 10, 12, P.R, 2); put(c, 4, 2, P.G); put(c, 9, 8, P.P);
  },
  frostskin(c) {
    line(c, 7, 2, 7, 12, P.C, 1); line(c, 2, 7, 12, 7, P.C, 1);
    line(c, 4, 4, 10, 10, P.B, 1); line(c, 10, 4, 4, 10, P.B, 1);
    put(c, 7, 7, P.W);
  },
  blastpowder(c) {
    box(c, 3, 5, 8, 7, P.S); box(c, 4, 6, 6, 5, P.M); box(c, 3, 7, 8, 1, P.K);
    box(c, 3, 9, 8, 1, P.K); line(c, 10, 4, 12, 2, P.Y, 1); put(c, 12, 1, P.O);
  },
  keyring(c) {
    ring(c, 4, 4, 2, P.Y); ring(c, 9, 8, 2, P.B); box(c, 9, 4, 1, 5, P.Y);
    box(c, 10, 6, 2, 1, P.Y); box(c, 10, 8, 2, 1, P.Y); put(c, 4, 4, P.W);
  },
  scrapmetal(c) {
    disc(c, 7, 7, 4, P.M); disc(c, 7, 7, 2, P.K); box(c, 6, 1, 2, 2, P.M);
    box(c, 6, 11, 2, 2, P.M); box(c, 1, 6, 2, 2, P.M); box(c, 11, 6, 2, 2, P.M);
  },
  meat(c) {
    ellipse(c, 6, 8, 4, 3, P.R); disc(c, 10, 5, 2, P.O); line(c, 10, 5, 12, 2, P.W, 2);
    put(c, 12, 1, P.G); put(c, 4, 7, P.P);
  },
  miser(c) {
    ellipse(c, 7, 9, 4, 4, P.M); box(c, 5, 3, 4, 2, P.S); box(c, 5, 5, 4, 1, P.Y);
    disc(c, 7, 9, 1, P.Y); put(c, 3, 11, P.D);
  },
  berserk(c) {
    ellipse(c, 7, 7, 5, 3, P.R); disc(c, 7, 7, 2, P.K); put(c, 7, 7, P.Y);
    line(c, 2, 4, 6, 6, P.P, 1); line(c, 12, 4, 8, 6, P.P, 1);
  },
  focus(c) {
    ring(c, 7, 7, 4, P.B); ring(c, 7, 7, 2, P.C);
    line(c, 10, 10, 12, 12, P.M, 2); put(c, 5, 5, P.W);
  },
  fan(c) {
    ellipse(c, 7, 10, 6, 4, P.Y); line(c, 2, 10, 7, 4, P.O, 1);
    line(c, 5, 7, 7, 3, P.W, 1); line(c, 7, 6, 7, 3, P.O, 1);
    line(c, 9, 7, 7, 3, P.W, 1); line(c, 12, 10, 7, 4, P.O, 1); box(c, 6, 11, 2, 2, P.S);
  },
  spikeball(c) {
    ring(c, 7, 7, 4, P.M); disc(c, 7, 7, 2, P.K); box(c, 6, 1, 2, 2, P.G);
    box(c, 6, 11, 2, 2, P.G); box(c, 1, 6, 2, 2, P.G); box(c, 11, 6, 2, 2, P.G);
  },
  boulder(c) {
    ellipse(c, 6, 9, 5, 4, P.M); ellipse(c, 9, 7, 4, 4, P.G);
    put(c, 5, 6, P.W); put(c, 9, 5, P.W); line(c, 3, 12, 11, 12, P.S);
  },
  magnetite(c) {
    line(c, 3, 3, 5, 8, P.R, 2); line(c, 11, 3, 9, 8, P.B, 2);
    line(c, 5, 8, 9, 8, P.M, 2); put(c, 3, 2, P.W); put(c, 11, 2, P.W);
  },
  leech(c) {
    ellipse(c, 7, 8, 3, 4, P.N); disc(c, 7, 5, 2, P.G);
    put(c, 6, 5, P.K); put(c, 8, 5, P.K); put(c, 7, 7, P.R); box(c, 4, 11, 6, 1, P.N);
  },
  gilded(c) {
    disc(c, 7, 9, 4, P.Y); box(c, 6, 3, 2, 3, P.Y);
    put(c, 7, 2, P.W); put(c, 5, 8, P.W); put(c, 7, 10, P.O);
  },
  capacitor(c) {
    box(c, 4, 3, 6, 9, P.B); box(c, 5, 4, 4, 3, P.C); box(c, 5, 8, 4, 3, P.B);
    box(c, 6, 1, 2, 2, P.Y); box(c, 9, 1, 2, 2, P.Y); put(c, 7, 6, P.Y);
  },
  aegis(c) {
    box(c, 3, 3, 8, 5, P.B); box(c, 4, 4, 6, 3, P.C); box(c, 5, 8, 4, 3, P.B);
    box(c, 7, 9, 2, 3, P.C); put(c, 7, 6, P.Y);
  },
  sprayfan(c) {
    for (let i = 0; i < 5; i++) {
      const a = -Math.PI * 0.9 + i * Math.PI * 0.2;
      put(c, 7 + Math.cos(a) * 5, 10 + Math.sin(a) * 5, i % 2 ? P.C : P.B);
    }
    disc(c, 7, 11, 2, P.O);
  },
  syrupspeed(c) {
    box(c, 5, 3, 4, 8, P.O); box(c, 6, 4, 2, 4, P.Y); box(c, 6, 1, 2, 2, P.M);
    line(c, 1, 5, 3, 5, P.C, 1); line(c, 1, 8, 3, 8, P.C, 1); line(c, 1, 11, 3, 11, P.C, 1);
  },
  mudtrap(c) {
    ellipse(c, 7, 9, 5, 3, P.O); disc(c, 5, 8, 2, P.Y); disc(c, 9, 10, 2, P.M);
    ring(c, 7, 9, 3, P.Y, 1); put(c, 7, 6, P.C);
  },
  holywater(c) {
    box(c, 5, 1, 4, 2, P.M); box(c, 4, 3, 6, 2, P.W); box(c, 3, 5, 8, 7, P.C);
    box(c, 4, 6, 6, 5, P.B); box(c, 6, 7, 2, 5, P.W); box(c, 4, 9, 6, 1, P.W); put(c, 5, 6, P.W);
  },
  ironhide(c) {
    box(c, 3, 2, 8, 7, P.M); box(c, 4, 3, 6, 5, P.G); box(c, 5, 9, 4, 3, P.M);
    box(c, 7, 10, 2, 2, P.G); box(c, 3, 2, 8, 1, P.W); put(c, 7, 5, P.R);
  },
  goldmagnet(c) {
    ellipse(c, 7, 7, 4, 4, P.Y); box(c, 5, 11, 4, 2, P.O); box(c, 6, 3, 2, 1, P.W);
    disc(c, 7, 8, 1, P.O); put(c, 11, 3, P.W); put(c, 2, 4, P.C); put(c, 12, 10, P.Y);
  },
  bombfruit(c) {
    disc(c, 7, 8, 4, P.K); disc(c, 5, 7, 1, P.S); line(c, 9, 5, 11, 3, P.G, 1);
    put(c, 11, 3, P.Y); put(c, 6, 5, P.R); box(c, 9, 9, 2, 2, P.R);
  },
  soulpact(c) {
    box(c, 3, 3, 8, 9, P.W); box(c, 4, 4, 6, 2, P.G); box(c, 4, 7, 6, 1, P.S);
    box(c, 4, 9, 4, 1, P.S); disc(c, 10, 10, 2, P.C); put(c, 10, 9, P.W);
    box(c, 2, 2, 10, 1, P.Y); box(c, 2, 12, 10, 1, P.Y);
  },
  tossglove(c) {
    disc(c, 5, 8, 3, P.O); box(c, 7, 6, 4, 4, P.O); box(c, 5, 10, 6, 2, P.M);
    line(c, 2, 3, 8, 3, P.Y, 2); put(c, 11, 3, P.Y); put(c, 12, 4, P.O); put(c, 4, 6, P.Y);
  },
  minerhelmet(c) {
    ellipse(c, 7, 8, 5, 4, P.Y); box(c, 2, 10, 10, 2, P.O); box(c, 6, 2, 2, 3, P.M);
    disc(c, 7, 5, 2, P.W); put(c, 7, 5, P.C); put(c, 4, 7, P.W);
  },
  thermite(c) {
    line(c, 4, 3, 10, 3, P.Y, 2); box(c, 4, 5, 6, 7, P.O); box(c, 5, 6, 4, 3, P.Y);
    disc(c, 7, 10, 1, P.R); put(c, 3, 12, P.R); put(c, 11, 12, P.R); put(c, 11, 2, P.C);
  },
  shockfuse(c) {
    line(c, 3, 11, 8, 7, P.M, 2); line(c, 8, 7, 5, 5, P.Y, 1); line(c, 5, 5, 9, 3, P.Y, 1);
    line(c, 9, 3, 7, 1, P.W, 1); put(c, 11, 9, P.C); put(c, 12, 8, P.W); put(c, 2, 4, P.C);
  },
  clusterfuse(c) {
    disc(c, 7, 8, 4, P.K); box(c, 5, 2, 4, 3, P.M); box(c, 5, 4, 4, 1, P.S);
    disc(c, 4, 7, 1, P.Y); disc(c, 10, 7, 1, P.Y); disc(c, 7, 10, 1, P.Y);
    line(c, 9, 4, 12, 2, P.O, 1); put(c, 12, 1, P.Y);
  },
};

const blitHero = (c, tmp, w, h, flip) => {
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const sx = flip ? w - 1 - x : x;
      const i = (y * w + sx) * 4;
      if (!tmp.px[i + 3]) continue;
      const o = (y * w + x) * 4;
      c.px[o] = tmp.px[i]; c.px[o + 1] = tmp.px[i + 1];
      c.px[o + 2] = tmp.px[i + 2]; c.px[o + 3] = 255;
    }
  }
};
const heroEyes = (c, frame, bob, left, right, y) => {
  if (frame === 1) {
    line(c, left, y + 1 + bob, left + 2, y + 1 + bob, P.K);
    line(c, right, y + 1 + bob, right + 2, y + 1 + bob, P.K);
    return;
  }
  box(c, left, y + bob, 2, 2, P.K);
  box(c, right, y + bob, 2, 2, P.K);
};

// 朵朵：正面花朵粉猪——圆脸 + 居中圆鼻 + 头顶金色小花 + 青绿背带裤（区别于侧面长鼻红裙旧形象）。
// 6 帧：0..3 四帧行走，4 攻击，5 受击。
function drawDuoduo(c, w, h, frame, flip) {
  const t = canvas(w, h);
  const atk = frame === 4;
  const hurt = frame === 5;
  const b = (frame === 1 || frame === 3 || hurt) ? 1 : 0;
  const lf = frame === 2 ? 1 : 0;
  const rf = frame === 3 ? 1 : 0;
  const skin = [238, 142, 164], skinHi = [255, 184, 198], skinDk = [214, 108, 136];
  const snout = [255, 162, 182], nostril = [112, 58, 80];
  const petal = [255, 206, 92], petalHi = [255, 236, 164];
  const outfit = [64, 154, 154], outfitDk = [38, 100, 112];
  const blush = [255, 150, 154];
  // 短腿与小靴（行走交替抬脚，攻击跨步，受击并拢）
  const fl = atk ? 6 : (hurt ? 8 : 7);
  const fr = atk ? 15 : (hurt ? 13 : 14);
  box(t, fl, 22 + b - lf, 3, 3, outfitDk);
  box(t, fr, 22 + b - rf, 3, 3, outfitDk);
  // 青绿背带裤与背带
  box(t, 6, 17 + b, 12, 5, outfit); box(t, 5, 20 + b, 14, 3, outfit);
  box(t, 5, 22 + b, 14, 1, outfitDk);
  box(t, 7, 15 + b, 2, 3, outfit); box(t, 15, 15 + b, 2, 3, outfit);
  put(t, 8, 18 + b, petal); put(t, 15, 18 + b, petal);
  // 手臂：行走摆臂 / 攻击前伸 / 受击上抬
  if (atk) {
    box(t, 3, 18 + b, 3, 3, skin);
    box(t, 19, 15 + b, 4, 3, skin);
    put(t, 22, 15 + b, skinHi);
    put(t, 3, 20 + b, skinDk);
  } else if (hurt) {
    box(t, 3, 16, 3, 3, skin); box(t, 18, 16, 3, 3, skin);
    put(t, 3, 16, skinHi); put(t, 20, 16, skinHi);
  } else {
    const sw = frame === 2 ? 1 : (frame === 3 ? -1 : 0);
    box(t, 3, 18 + b + sw, 3, 3, skin); box(t, 18, 18 + b - sw, 3, 3, skin);
    put(t, 3, 20 + b + sw, skinDk); put(t, 20, 20 + b - sw, skinDk);
  }
  // 圆脸与右耳（左耳位置让给花朵）
  disc(t, 12, 10 + b, 7, skin);
  box(t, 5, 6 + b, 5, 2, skin); box(t, 4, 8 + b, 4, 4, skin);
  disc(t, 18, 4 + b, 2, skin); put(t, 18, 9 + b, skinDk);
  // 头顶小花：四瓣 + 花心，改变整体剪影
  disc(t, 4, 3 + b, 2, petal); disc(t, 2, 6 + b, 2, petal);
  disc(t, 6, 6 + b, 2, petal); disc(t, 4, 8 + b, 2, petal);
  disc(t, 4, 6 + b, 1, petalHi); put(t, 4, 6 + b, [214, 128, 44]);
  // 居中圆鼻、眼睛与腮红
  ellipse(t, 12, 12 + b, 4, 3, snout);
  box(t, 10, 11 + b, 1, 2, nostril); box(t, 13, 11 + b, 1, 2, nostril);
  if (hurt) {
    line(t, 8, 8 + b, 10, 8 + b, P.K);
    line(t, 14, 8 + b, 16, 8 + b, P.K);
  } else if (atk) {
    box(t, 8, 8 + b, 2, 1, P.K); box(t, 14, 8 + b, 2, 1, P.K);
    put(t, 9, 8 + b, P.W); put(t, 15, 8 + b, P.W);
  } else {
    box(t, 8, 8 + b, 2, 2, P.K); box(t, 14, 8 + b, 2, 2, P.K);
    if (frame === 1 || frame === 3) { put(t, 9, 8 + b, P.W); put(t, 15, 8 + b, P.W); }
  }
  if (atk) {
    ellipse(t, 12, 13 + b, 2, 1.5, [98, 46, 66]);
    put(t, 12, 13 + b, skinHi);
  } else if (hurt) {
    box(t, 11, 13 + b, 2, 2, [98, 46, 66]);
  }
  box(t, 5, 12 + b, 2, 2, blush); box(t, 17, 12 + b, 2, 2, blush);
  // 卷尾
  put(t, 21, 20 + b, skin); put(t, 22, 19 + b, skin); put(t, 22, 20 + b, skinDk);
  blitHero(c, t, w, h, flip);
}

// 蓝豆：蓝色豆子精灵——椭圆豆身 + 头顶双叶嫩芽 + 橙色围巾（不再使用小猪造型）。
// 6 帧：0..3 四帧行走，4 攻击，5 受击。
function drawLandou(c, w, h, frame, flip) {
  const t = canvas(w, h);
  const atk = frame === 4;
  const hurt = frame === 5;
  const b = (frame === 1 || frame === 3 || hurt) ? 1 : 0;
  const lf = frame === 2 ? 1 : 0;
  const rf = frame === 3 ? 1 : 0;
  const bean = [74, 142, 224], beanHi = [128, 190, 248], beanDk = [40, 92, 168];
  const leaf = [112, 206, 132], leafDk = [62, 146, 94], leafHi = [186, 240, 188];
  const scarf = [246, 158, 72], scarfDk = [204, 106, 48];
  const shoe = [44, 60, 96];
  // 小脚
  box(t, 8, 22 + b - lf, 3, 3, shoe);
  box(t, 13, 22 + b - rf, 3, 3, shoe);
  // 椭圆豆身与小手臂（攻击前伸，受击上抬）
  ellipse(t, 12, 12.5 + b, 7, 8.5, bean);
  if (atk) {
    box(t, 19, 14 + b, 4, 3, bean); put(t, 22, 14 + b, beanHi);
    box(t, 3, 16 + b, 3, 2, bean);
  } else if (hurt) {
    box(t, 3, 15 + b, 3, 2, bean); box(t, 18, 15 + b, 3, 2, bean);
  } else {
    disc(t, 4, 15 + b, 2, bean); disc(t, 20, 15 + b, 2, bean);
  }
  // 高光与暗部
  box(t, 8, 7 + b, 2, 5, beanHi); put(t, 8, 7 + b, P.W);
  box(t, 16, 18 + b, 2, 2, beanDk);
  // 头顶嫩芽与双叶（受击压低）
  const tilt = hurt ? 1 : 0;
  line(t, 12, 5 + b, 12 + tilt, 2 + b, leafDk, 1);
  ellipse(t, 8 - tilt, 3 + b, 3, 1.5, leaf); ellipse(t, 16 + tilt, 3 + b, 3, 1.5, leaf);
  put(t, 7 - tilt, 3 + b, leafHi); put(t, 15 + tilt, 3 + b, leafHi);
  put(t, 6 - tilt, 4 + b, leafDk); put(t, 18 + tilt, 4 + b, leafDk);
  // 面部：大眼 + 小笑嘴 / 攻击张口 / 受击眯眼
  if (hurt) {
    line(t, 8, 11 + b, 10, 11 + b, P.K);
    line(t, 15, 11 + b, 17, 11 + b, P.K);
    line(t, 11, 15 + b, 13, 15 + b, beanDk);
  } else {
    box(t, 8, 10 + b, 2, 2, P.K); box(t, 15, 10 + b, 2, 2, P.K);
    if (frame !== 2) { put(t, 8, 10 + b, P.W); put(t, 15, 10 + b, P.W); }
    if (atk) {
      box(t, 11, 14 + b, 3, 2, beanDk); put(t, 12, 14 + b, beanHi);
    } else {
      line(t, 11, 14 + b, 13, 14 + b, beanDk, 1); put(t, 10, 13 + b, beanDk); put(t, 14, 13 + b, beanDk);
    }
  }
  box(t, 6, 12 + b, 1, 1, [128, 190, 248]); box(t, 17, 12 + b, 1, 1, [128, 190, 248]);
  // 橙色围巾与小尾巴
  box(t, 5, 17 + b, 14, 2, scarf); box(t, 17, 18 + b, 3, 2, scarfDk);
  put(t, 13, 18 + b, scarf); put(t, 13, 19 + b, scarfDk);
  blitHero(c, t, w, h, flip);
}

// 卷卷：淡紫云朵小羊——大团紫云卷毛 + 金色弯角 + 绿色背带裤（区别于白色卷毛粉裙旧形象）。
// 6 帧：0..3 四帧行走，4 攻击，5 受击。
function drawJuanjuan(c, w, h, frame, flip) {
  const t = canvas(w, h);
  const atk = frame === 4;
  const hurt = frame === 5;
  const b = (frame === 1 || frame === 3 || hurt) ? 1 : 0;
  const lf = frame === 2 ? 1 : 0;
  const rf = frame === 3 ? 1 : 0;
  const wool = [176, 148, 236], woolHi = [214, 194, 252], woolDk = [112, 86, 176];
  const face = [255, 228, 204], faceDk = [214, 154, 142], rose = [255, 154, 172];
  const horn = [244, 194, 92], hornHi = [255, 228, 152], hornDk = [188, 128, 56];
  const outfit = [64, 162, 122], outfitDk = [36, 104, 82];
  const shoe = [56, 48, 78];
  // 小蹄
  box(t, 7, 22 + b - lf, 3, 3, shoe);
  box(t, 14, 22 + b - rf, 3, 3, shoe);
  // 绿色背带裤与手臂
  box(t, 6, 17 + b, 12, 5, outfit); box(t, 5, 20 + b, 14, 3, outfit);
  box(t, 5, 22 + b, 14, 1, outfitDk);
  box(t, 7, 15 + b, 2, 3, outfit); box(t, 15, 15 + b, 2, 3, outfit);
  put(t, 8, 18 + b, horn); put(t, 15, 18 + b, horn);
  if (atk) {
    box(t, 3, 18 + b, 3, 3, face);
    box(t, 19, 15 + b, 4, 3, wool); put(t, 22, 15 + b, woolHi);
  } else if (hurt) {
    box(t, 3, 16, 3, 3, wool); box(t, 18, 16, 3, 3, wool);
    put(t, 3, 16, woolHi); put(t, 20, 16, woolHi);
  } else {
    box(t, 3, 18 + b, 3, 3, face); box(t, 18, 18 + b, 3, 3, face);
  }
  // 淡紫云朵卷毛（蓬松外轮廓）
  for (const [cx, cy, r, col] of [
    [6, 6, 4, wool], [11, 4, 4, wool], [17, 5, 4, wool],
    [20, 10, 4, wool], [4, 11, 4, wool], [8, 15, 3, wool], [16, 15, 3, wool],
  ]) disc(t, cx, cy + b, r, col);
  disc(t, 5, 6 + b, 2, woolHi); disc(t, 11, 3 + b, 2, woolHi); disc(t, 17, 5 + b, 2, woolHi);
  disc(t, 4, 12 + b, 1, woolDk); disc(t, 20, 11 + b, 1, woolDk); disc(t, 14, 5 + b, 1, woolDk);
  // 金色弯角
  disc(t, 4, 5 + b, 2, horn); put(t, 2, 3 + b, hornHi); put(t, 3, 2 + b, horn);
  disc(t, 20, 4 + b, 2, horn); put(t, 22, 2 + b, hornHi); put(t, 21, 2 + b, horn);
  put(t, 3, 6 + b, hornDk); put(t, 21, 5 + b, hornDk);
  // 脸与刘海
  ellipse(t, 12, 12.5 + b, 6, 5, face);
  disc(t, 8, 7 + b, 2, woolHi); disc(t, 12, 6 + b, 2, woolHi); disc(t, 16, 7 + b, 2, woolHi);
  // 眼睛、鼻嘴与腮红
  if (hurt) {
    line(t, 8, 11 + b, 10, 11 + b, P.K);
    line(t, 14, 11 + b, 16, 11 + b, P.K);
    box(t, 11, 14 + b, 2, 2, faceDk);
  } else if (atk) {
    box(t, 8, 11 + b, 2, 1, P.K); box(t, 14, 11 + b, 2, 1, P.K);
    put(t, 9, 11 + b, P.W); put(t, 15, 11 + b, P.W);
    box(t, 11, 14 + b, 3, 2, faceDk); put(t, 12, 14 + b, [120, 60, 70]);
  } else {
    box(t, 8, 11 + b, 2, 2, P.K); box(t, 14, 11 + b, 2, 2, P.K);
    if (frame === 1 || frame === 3) { put(t, 9, 11 + b, P.W); put(t, 15, 11 + b, P.W); }
    put(t, 12, 14 + b, faceDk); put(t, 11, 15 + b, faceDk); put(t, 13, 15 + b, faceDk);
  }
  box(t, 6, 14 + b, 2, 2, rose); box(t, 16, 14 + b, 2, 2, rose);
  blitHero(c, t, w, h, flip);
}

// 糖糖：棕发小男孩——黄色雨衣 + 斜挎糖纸小包，行走时脚步与围巾摆动。
// 6 帧：0..3 四帧行走，4 攻击，5 受击。
function drawTangtang(c, w, h, frame, flip) {
  const t = canvas(w, h);
  const atk = frame === 4;
  const hurt = frame === 5;
  const b = (frame === 1 || frame === 3 || hurt) ? 1 : 0;
  const lf = frame === 2 ? 1 : 0;
  const rf = frame === 3 ? 1 : 0;
  const coat = [255, 206, 92], coatHi = [255, 234, 164], coatDk = [198, 138, 48];
  const hair = [112, 74, 48], hairHi = [158, 108, 68], hairDk = [74, 46, 34];
  const skin = [255, 226, 198], skinDk = [220, 160, 142];
  const pants = [70, 82, 118], boot = [74, 52, 46];
  const bag = [156, 96, 54], bagHi = [206, 144, 78];
  // 小靴与裤腿（行走交替抬脚，受击并拢）
  box(t, 8, 22 + b - lf, 3, 3, boot);
  box(t, 13, 22 + b - rf, 3, 3, boot);
  box(t, 8, 20 + b, 3, 2, pants);
  box(t, 13, 20 + b, 3, 2, pants);
  // 黄色雨衣
  box(t, 6, 15 + b, 12, 5, coat);
  box(t, 5, 19 + b, 14, 3, coat);
  box(t, 5, 22 + b, 14, 1, coatDk);
  box(t, 12, 15 + b, 1, 5, coatDk);
  put(t, 12, 18 + b, coatHi);
  // 手臂：行走摆臂 / 攻击前伸 / 受击上抬
  if (atk) {
    box(t, 3, 17 + b, 4, 3, coat); put(t, 2, 17 + b, coatHi);
    box(t, 18, 15 + b, 4, 3, coat); put(t, 22, 15 + b, coatHi);
  } else if (hurt) {
    box(t, 3, 15 + b, 3, 3, coat); box(t, 18, 15 + b, 3, 3, coat);
    put(t, 3, 15 + b, coatHi); put(t, 20, 15 + b, coatHi);
  } else {
    const sw = frame === 2 ? 1 : (frame === 3 ? -1 : 0);
    box(t, 3, 17 + b + sw, 3, 3, coat);
    box(t, 18, 17 + b - sw, 3, 3, coat);
    put(t, 3, 19 + b + sw, coatDk); put(t, 20, 19 + b - sw, coatDk);
  }
  // 斜挎糖纸小包与肩带
  line(t, 15, 15 + b, 18, 19 + b, bagHi, 1);
  box(t, 17, 18 + b, 5, 5, bag);
  box(t, 18, 19 + b, 3, 2, bagHi);
  put(t, 17, 22 + b, bagHi); put(t, 19, 20 + b, coatHi);
  // 棕色短发、脸与刘海
  disc(t, 12, 8 + b, 6, hair);
  disc(t, 8, 5 + b, 2, hairHi); disc(t, 13, 4 + b, 2, hairHi); disc(t, 16, 6 + b, 2, hairDk);
  ellipse(t, 12, 11 + b, 5, 4, skin);
  box(t, 7, 7 + b, 2, 2, hairHi); box(t, 11, 6 + b, 3, 2, hair); box(t, 15, 7 + b, 2, 2, hairDk);
  box(t, 5, 10 + b, 2, 2, skin); box(t, 17, 10 + b, 2, 2, skin);
  // 眼睛与表情
  if (hurt) {
    line(t, 8, 11 + b, 10, 11 + b, P.K);
    line(t, 14, 11 + b, 16, 11 + b, P.K);
    box(t, 11, 14 + b, 2, 2, skinDk);
  } else if (atk) {
    box(t, 8, 10 + b, 2, 1, P.K); box(t, 14, 10 + b, 2, 1, P.K);
    put(t, 9, 10 + b, P.W); put(t, 15, 10 + b, P.W);
    box(t, 11, 13 + b, 3, 2, skinDk); put(t, 12, 13 + b, [110, 60, 64]);
  } else {
    box(t, 8, 10 + b, 2, 2, P.K); box(t, 14, 10 + b, 2, 2, P.K);
    if (frame === 1 || frame === 3) { put(t, 9, 10 + b, P.W); put(t, 15, 10 + b, P.W); }
    box(t, 11, 13 + b, 2, 1, skinDk);
  }
  blitHero(c, t, w, h, flip);
}

const HERO = {};
// 扩展帧 6..11：待机呼吸 2 帧（6/7）、攻击蓄力 2 帧（8/9）、受击/倒地 2 帧（10/11）。
// 以现有 6 帧为底做确定性像素变换（不引入新颜色，保持 24×26 与透明四角）。
const HERO_EXTRA = {
  6: { src: 0, sy: 0.93, shear: 0.0, dx: 0, dy: 0 },
  7: { src: 1, sy: 1.0, shear: 0.0, dx: 0, dy: 1 },
  8: { src: 4, sy: 1.0, shear: 2.5, dx: 0, dy: 0 },
  9: { src: 4, sy: 1.0, shear: -2.5, dx: 0, dy: 0 },
  10: { src: 5, sy: 0.88, shear: -2.0, dx: -1, dy: 0 },
  11: { src: 5, sy: 0.68, shear: 2.0, dx: 1, dy: 0 },
};
function deriveHero(painter, plan, flip, c, w, h) {
  const t = canvas(w, h);
  painter(t, w, h, plan.src, flip);
  const sy = plan.sy || 1.0, shear = plan.shear || 0.0;
  const dx0 = plan.dx || 0, dy0 = plan.dy || 0;
  for (let y = 0; y < h; y++) {
    const nyBase = h - 1 - (h - 1 - y) * sy;
    for (let x = 0; x < w; x++) {
      const si = (y * w + x) * 4;
      if (!t.px[si + 3]) continue;
      
      const sheared = shear * (1 - y / Math.max(1, h - 1));
      const nx = Math.round(x + dx0 + sheared);
      const ny = Math.round(nyBase + dy0);
      if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
      const di = (ny * w + nx) * 4;
      c.px[di] = t.px[si]; c.px[di + 1] = t.px[si + 1]; c.px[di + 2] = t.px[si + 2]; c.px[di + 3] = 255;
    }
  }
}
for (const [base, painter] of Object.entries({
  heroDuoduo: drawDuoduo, heroLandou: drawLandou, heroJuanjuan: drawJuanjuan, heroTangtang: drawTangtang,
})) {
  for (const frame of [0, 1, 2, 3, 4, 5]) {
    HERO[`${base}_${frame}`] = (c, w, h) => painter(c, w, h, frame, false);
    HERO[`${base}F_${frame}`] = (c, w, h) => painter(c, w, h, frame, true);
  }
  for (const frame of Object.keys(HERO_EXTRA)) {
    const plan = HERO_EXTRA[frame];
    const f = Number(frame);
    HERO[`${base}_${f}`] = (c, w, h) => deriveHero(painter, plan, false, c, w, h);
    HERO[`${base}F_${f}`] = (c, w, h) => deriveHero(painter, plan, true, c, w, h);
  }
}

function doorShell(c, w, h) {
  box(c, 0, 0, w, h, P.K);
  for (let y = 11; y < h; y += 7) {
    const col = (Math.floor(y / 7) % 2) ? P.M : P.G;
    box(c, 1, y, 4, 6, col); box(c, w - 5, y, 4, 6, col);
    box(c, 1, y + 6, 4, 1, P.S); box(c, w - 5, y + 6, 4, 1, P.S);
  }
  for (let y = 0; y < 11; y++) {
    const inset = Math.round((10 - y) * 0.8);
    box(c, 5 + inset, y, w - 10 - 2 * inset, 1, (y % 2) ? P.M : P.G);
    box(c, 4 + inset, y, 1, 1, P.S); box(c, w - 5 - inset, y, 1, 1, P.S);
  }
  box(c, 11, 0, 6, 3, [226, 206, 166]);
  for (let y = 10; y < h; y++) box(c, 5, y, w - 10, 1, P.D);
  for (let y = 11; y < h; y++) {
    put(c, 1, y, [220, 202, 172]); put(c, 2, y, P.G);
    put(c, w - 2, y, [72, 56, 52]); put(c, w - 3, y, [108, 82, 68]);
    put(c, 5, y, [24, 20, 26]); put(c, w - 6, y, [28, 22, 28]);
  }
  box(c, 4, h - 7, w - 8, 2, [72, 58, 48]);
  box(c, 4, h - 5, w - 8, 2, [182, 158, 124]);
  box(c, 4, h - 3, w - 8, 3, [58, 46, 40]);
}

function doorPanels(c, x0, x1, top, bottom) {
  for (let x = x0; x < x1; x++) {
    put(c, x, top, [168, 116, 84]);
    put(c, x, bottom - 1, [74, 44, 40]);
  }
  for (let y = top; y < bottom; y++) {
    put(c, x0, y, [156, 104, 76]);
    put(c, x1 - 1, y, [82, 50, 44]);
  }
  box(c, x0 + 1, top + 1, x1 - x0 - 2, bottom - top - 2, [96, 58, 48]);
}

const ROOM = {
  doorClosed(c, w, h) {
    doorShell(c, w, h);
    box(c, 6, 11, w - 12, h - 18, [122, 78, 60]);
    for (let x = 7; x < w - 7; x += 4) {
      box(c, x, 11, 1, h - 18, [164, 112, 82]);
      box(c, x + 2, 11, 1, h - 18, [88, 54, 46]);
    }
    doorPanels(c, 8, 20, 15, 30);
    doorPanels(c, 8, 20, 34, 48);
    for (const y of [17, 41]) {
      box(c, 6, y, 5, 3, [64, 56, 54]);
      put(c, 7, y + 1, [186, 170, 146]); put(c, 9, y + 1, [186, 170, 146]);
    }
    disc(c, 19, 34, 2, [224, 194, 108]);
    put(c, 19, 33, [255, 236, 176]);
    box(c, 19, 37, 1, 2, [46, 38, 38]);
  },
  doorOpen(c, w, h) {
    doorShell(c, w, h);
    box(c, 6, 11, w - 12, h - 18, [32, 28, 34]);
    box(c, 10, 24, w - 18, h - 34, [66, 56, 50]);
    box(c, 12, 34, w - 22, h - 46, [104, 84, 64]);
    for (let y = 11; y < h - 7; y++) {
      const t = (y - 11) / (h - 18);
      const x = 8 + Math.round(t * 4);
      box(c, x, y, 3, 1, [126, 80, 62]);
      put(c, x, y, [172, 118, 84]);
    }
    box(c, 6, 17, 4, 3, [64, 56, 54]);
    box(c, 6, 41, 5, 3, [64, 56, 54]);
    disc(c, 14, 34, 2, [224, 194, 108]);
    put(c, 14, 33, [255, 236, 176]);
  },
  pedestal(c, w, h) {
    box(c, 0, 2, w, 3, P.K); box(c, 1, 2, w - 2, 2, P.G);
    box(c, 2, 5, w - 4, h - 7, P.K); box(c, 3, 5, w - 6, h - 8, P.M);
    box(c, 3, 5, w - 6, 1, P.G); box(c, 1, h - 2, w - 2, 2, P.S);
  },
  exit(c, w, h) {
    box(c, 0, 6, 2, h - 6, P.K); box(c, w - 2, 6, 2, h - 6, P.K);
    box(c, 1, 3, w - 2, 3, P.K); box(c, 2, 4, w - 4, 1, P.C);
    box(c, 2, 6, w - 4, h - 6, P.B); box(c, 4, 8, w - 8, h - 8, P.N);
    for (let i = 0; i < 3; i++) {
      const y = 6 + i * 3;
      line(c, 5, y + 2, w / 2, y - 1, P.W); line(c, w / 2, y - 1, w - 5, y + 2, P.W);
    }
  },
  chest(c, w, h) {
    box(c, 0, 3, w, h - 3, P.K); box(c, 1, 4, w - 2, h - 5, P.L);
    box(c, 1, 3, w - 2, 4, P.O); box(c, 1, 6, w - 2, 1, P.K);
    box(c, 3, 3, 2, h - 4, P.Y); box(c, w - 5, 3, 2, h - 4, P.Y);
    box(c, w / 2 - 2, 6, 4, 4, P.Y); box(c, w / 2 - 1, 7, 2, 2, P.K);
    box(c, 1, h - 2, w - 2, 1, P.S);
  },
  chestOpen(c, w, h) {
    box(c, 0, 6, w, h - 6, P.K); box(c, 1, 7, w - 2, h - 8, P.L);
    box(c, 2, 7, w - 4, 3, P.D);
    box(c, 1, 1, w - 2, 5, P.O); box(c, 2, 2, w - 4, 2, P.L);
    box(c, 3, 1, 2, 5, P.Y); box(c, w - 5, 1, 2, 5, P.Y);
    box(c, w / 2 - 2, 7, 4, 3, P.Y); box(c, w / 2 - 1, 8, 2, 1, P.W);
  },
  shopKeeper(c, w, h) {
    disc(c, w / 2, 7, 5, P.P); box(c, 3, 8, w - 6, h - 8, P.K);
    box(c, 5, 9, w - 10, h - 10, P.W);
    put(c, 5, 6, P.K); put(c, 11, 6, P.K);
    box(c, 6, 8, 4, 1, P.R);
    disc(c, 2, 5, 2, P.Y); box(c, w - 5, 12, 4, 4, P.O);
  },
  dealKeeper(c, w, h) {
    // 契约商人：双角兜帽 + 紫红斗篷 + 发光黄眼 + 手持契约卷轴
    // 双角（金色）与顶部暗火
    box(c, 2, 2, 2, 4, P.Y); box(c, 12, 2, 2, 4, P.Y);
    put(c, 1, 1, P.O); put(c, 14, 1, P.O); put(c, 1, 2, P.Y); put(c, 14, 2, P.Y);
    // 兜帽
    ellipse(c, 8, 7, 5, 4, P.V); box(c, 4, 7, 8, 3, P.V);
    box(c, 5, 5, 6, 1, P.L);
    // 脸（深色）与发光眼
    box(c, 5, 7, 6, 4, [36, 26, 46]);
    put(c, 6, 8, P.Y); put(c, 9, 8, P.Y); put(c, 6, 9, P.O); put(c, 9, 9, P.O);
    box(c, 7, 10, 2, 1, P.R);
    // 斗篷与肩部
    ellipse(c, 8, 14, 6, 5, [104, 38, 74]); box(c, 5, 11, 6, 2, [132, 52, 88]);
    box(c, 4, 12, 8, 7, P.K); box(c, 5, 12, 6, 6, [96, 34, 68]);
    // 金边与腰带
    box(c, 5, 18, 6, 1, P.Y); box(c, 7, 13, 2, 2, P.O); put(c, 7, 14, P.Y);
    // 右手契约卷轴 + 左手魂火
    box(c, 12, 11, 3, 5, P.W); box(c, 13, 12, 1, 2, P.R); put(c, 12, 15, P.Y);
    disc(c, 2, 12, 1, P.C); put(c, 2, 10, P.B);
  },
  key(c, w, h) {
    ring(c, 3, 4, 2, P.Y); box(c, 4, 5, 7, 2, P.Y);
    box(c, 8, 7, 2, 3, P.Y); box(c, 10, 7, 2, 2, P.Y);
    put(c, 2, 3, P.W); put(c, 7, 5, P.W);
  },
  coin(c, w, h) {
    disc(c, w / 2, h / 2, 4, P.O); ring(c, w / 2, h / 2, 3, P.Y);
    box(c, 4, 4, 2, 2, P.W); box(c, 6, 6, 2, 1, P.W);
  },
  bombPickup(c, w, h) {
    disc(c, 6, 7, 4, P.K); disc(c, 5, 6, 2, P.S);
    line(c, 8, 4, 10, 1, P.M, 2); put(c, 10, 1, P.Y); put(c, 11, 2, P.O);
  },
};

export const ART_TARGETS = {};
for (const base of ['heroDuoduo', 'heroDuoduoF', 'heroLandou', 'heroLandouF', 'heroJuanjuan', 'heroJuanjuanF', 'heroTangtang', 'heroTangtangF']) {
  for (const frame of [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]) ART_TARGETS[`${base}_${frame}`] = [24, 26];
}
ART_TARGETS.doorClosed = [28, 60];
ART_TARGETS.doorOpen = [28, 60];

export const REDRAW_KEYS = new Set([
  ...Object.keys(ITEM).map((id) => 'itemIcons_' + id),
  ...Object.keys(HERO),
  'doorClosed', 'doorOpen', 'pedestal', 'exit', 'chest', 'chestOpen',
  'shopKeeper', 'dealKeeper', 'key', 'coin', 'bombPickup',
]);

const NO_INK = new Set(['doorClosed', 'doorOpen']);

export function drawIcon(key, w, h) {
  const target = ART_TARGETS[key] || [w, h];
  const c = canvas(target[0], target[1]);
  const painter = key.startsWith('itemIcons_') ? ITEM[key.slice(10)]
    : (HERO[key] || ROOM[key]);
  if (!painter) return null;
  painter(c, c.w, c.h);
  if (!NO_INK.has(key)) ink(c);
  return c;
}

export { canvas, ink, drawDuoduo, drawLandou, drawJuanjuan, drawTangtang };

/* ---------------- PNG（RGBA8 / filter 0，零依赖） ---------------- */
const CRC = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let v = n;
    for (let k = 0; k < 8; k++) v = (v & 1) ? (0xEDB88320 ^ (v >>> 1)) : (v >>> 1);
    t[n] = v >>> 0;
  }
  return t;
})();
const crc32 = (buf) => {
  let v = 0xFFFFFFFF;
  for (let i = 0; i < buf.length; i++) v = CRC[(v ^ buf[i]) & 0xFF] ^ (v >>> 8);
  return (v ^ 0xFFFFFFFF) >>> 0;
};
const chunk = (type, data) => {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length, 0);
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(body), 0);
  return Buffer.concat([len, body, crc]);
};
export function decodePNG(buf) {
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
    for (let x = 0; x < stride; x++) {
      const v = raw[y * (stride + 1) + 1 + x];
      const a = x >= 4 ? px[y * stride + x - 4] : 0;
      const b = y > 0 ? px[(y - 1) * stride + x] : 0;
      const cc = (y > 0 && x >= 4) ? px[(y - 1) * stride + x - 4] : 0;
      let pred = 0;
      if (f === 1) pred = a;
      else if (f === 2) pred = b;
      else if (f === 3) pred = (a + b) >> 1;
      else if (f === 4) {
        const p = a + b - cc;
        const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - cc);
        pred = (pa <= pb && pa <= pc) ? a : (pb <= pc ? b : cc);
      }
      px[y * stride + x] = (v + pred) & 255;
    }
  }
  return { w, h, px };
}
export function encodePNG(img) {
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
    chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}
