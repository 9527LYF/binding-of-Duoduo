// 美术升级垂直切片截图（1920×1080）：标题 / 选角 / 1-1 战斗实机。
// 依赖 puppeteer-core 与已导出的 game/build/web；脚本自带静态服务器（随机端口）。
// 用法: CHROME_PATH=... node qa/tools/art_slice_shots.mjs [outDir]
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR, ensureDir } from './env.mjs';

const chromePath = (process.env.CHROME_PATH || '').trim();
if (!chromePath) {
  console.error('缺少环境变量 CHROME_PATH');
  process.exit(1);
}
const webRoot = process.env.ART_SHOTS_DIR
  ? path.resolve(process.env.ART_SHOTS_DIR)
  : path.join(GAME_DIR, 'build', 'web');
const outArg = process.argv[2] && !process.argv[2].startsWith('http') ? process.argv[2] : '';
const outDir = outArg ? ensureDir(path.resolve(outArg)) : ensureDir(path.join(GAME_DIR, '..', 'qa', 'reports', 'art_slice'));
const MIME = {
  '.html': 'text/html; charset=utf-8', '.js': 'application/javascript; charset=utf-8',
  '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png',
  '.svg': 'image/svg+xml', '.json': 'application/json; charset=utf-8',
};
const server = http.createServer((req, res) => {
  let rel = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
  if (rel === '/' || rel.endsWith('/')) rel += 'index.html';
  const file = path.join(webRoot, rel);
  if (!file.startsWith(webRoot) || !fs.existsSync(file)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const port = server.address().port;
const url = `http://127.0.0.1:${port}/`;

const { default: puppeteer } = await import('puppeteer-core');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const browser = await puppeteer.launch({
  executablePath: chromePath,
  headless: true,
  args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader',
    '--enable-webgl', '--autoplay-policy=no-user-gesture-required', '--window-size=1920,1080'],
});
const page = await browser.newPage();
await page.setViewport({ width: 1920, height: 1080, deviceScaleFactor: 1 });
const errors = [];
page.on('console', (msg) => { if (msg.type() === 'error') errors.push('console: ' + msg.text()); });
page.on('pageerror', (err) => errors.push('pageerror: ' + err.message));
await page.goto(url, { waitUntil: 'load', timeout: 120000 });
await page.waitForSelector('canvas', { timeout: 120000 });
await page.waitForFunction(() => !document.getElementById('status'), { timeout: 120000, polling: 250 });
await wait(4500);
await page.screenshot({ path: path.join(outDir, 'v2_title.png') });

await page.mouse.click(30, 30);
await page.keyboard.press('Enter');
await wait(900);
await page.screenshot({ path: path.join(outDir, 'v2_select.png') });

await page.keyboard.press('Enter');
await wait(1600);
// 起始房没有敌人：原地等待首次新手提示（14s）自然过期，保证房间入口位置与相机稳定。
await wait(14400);
// 沿中线向东推进穿过东门进入 1-1 战斗房（边射击边进门，进房后继续向右走位）。
await page.keyboard.down('ArrowRight');
await page.keyboard.down('KeyD');
await wait(3900);
await page.keyboard.up('KeyD');
// 进房后在战斗中走位并连拍多张，挑选角色清晰、有敌人/弹幕/掉落物的实机帧。
const dodges = [['KeyW', 260], ['KeyA', 300], ['KeyS', 280], ['KeyD', 320], ['KeyW', 280], ['KeyA', 260], ['KeyD', 300], ['KeyS', 240]];
for (let i = 0; i < dodges.length; i++) {
  const [key, ms] = dodges[i];
  await page.keyboard.down(key);
  await wait(ms);
  await page.keyboard.up(key);
  await wait(150);
  await page.screenshot({ path: path.join(outDir, `v2_combat_${i}.png`) });
}
await page.keyboard.up('ArrowRight');
await wait(220);
await page.screenshot({ path: path.join(outDir, 'v2_gameplay_idle.png') });
await page.keyboard.press('KeyR');
await wait(180);
await page.screenshot({ path: path.join(outDir, 'v2_gameplay_rage.png') });

const canvasInfo = await page.evaluate(() => {
  const c = document.querySelector('canvas');
  return c ? { w: c.width, h: c.height, cssW: c.getBoundingClientRect().width, cssH: c.getBoundingClientRect().height } : null;
});
console.log('outDir:', outDir);
console.log('canvas:', JSON.stringify(canvasInfo));
console.log('errors:', errors.length);
for (const e of errors.slice(0, 10)) console.log('  ' + e);
await browser.close();
server.close();
process.exitCode = errors.length ? 1 : 0;
