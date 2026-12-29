// 精修像素场景 v3 对比截图：同一 1-1 起始房（默认角色朵朵，房间恒为 17×11、无敌人，底图与种子无关）
// 依次以 ?scene=a|b|c 打开 Web 构建，等新手提示过期后向上走一小步让相机上移露出完整顶墙再抓 1920×1080 实机图。
// 依赖：CHROME_PATH、已导出 game/build/web（npm run build:web）。
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR, ensureDir } from './env.mjs';

const chromePath = (process.env.CHROME_PATH || '').trim();
if (!chromePath) { console.error('缺少环境变量 CHROME_PATH'); process.exit(1); }
const webRoot = path.join(GAME_DIR, 'build', 'web');
const outArg = process.argv[2] || path.join(GAME_DIR, '..', 'docs', 'art', 'scene-v3');
const outDir = ensureDir(path.resolve(outArg));
const variants = (process.argv[3] || 'a,b,c').split(',').map((s) => s.trim()).filter(Boolean);
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'application/javascript; charset=utf-8', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json; charset=utf-8' };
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
const { default: puppeteer } = await import('puppeteer-core');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const browser = await puppeteer.launch({
  executablePath: chromePath, headless: true,
  args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl', '--autoplay-policy=no-user-gesture-required', '--window-size=1920,1080'],
});
let errTotal = 0;
for (const v of variants) {
  const page = await browser.newPage();
  await page.setViewport({ width: 1920, height: 1080, deviceScaleFactor: 1 });
  const errors = [];
  page.on('console', (msg) => { if (msg.type() === 'error') errors.push('console: ' + msg.text()); });
  page.on('pageerror', (err) => errors.push('pageerror: ' + err.message));
  await page.goto(`http://127.0.0.1:${port}/?scene=${v}`, { waitUntil: 'load', timeout: 120000 });
  await page.waitForSelector('canvas', { timeout: 120000 });
  await page.waitForFunction(() => !document.getElementById('status'), { timeout: 120000, polling: 250 });
  await wait(3500);
  await page.mouse.click(30, 30);
  // 进入选角（默认朵朵）并开始
  await page.keyboard.press('Enter');
  await wait(950);
  await page.keyboard.press('Enter');
  await wait(1600 + 18500); // 等待首次新手提示（PLAY 状态 14s + 楼层横幅）自然过期
  // 向上走一小步（约 30 世界像素），让相机上移到上限露出完整顶墙与壁灯
  await page.keyboard.down('KeyW');
  await wait(200);
  await page.keyboard.up('KeyW');
  await wait(650);
  const out = path.join(outDir, `variant_${v}.png`);
  await page.screenshot({ path: out });
  console.log(`variant ${v}: ${out} errors=${errors.length}`);
  for (const e of errors.slice(0, 5)) console.log('  ' + e);
  errTotal += errors.length;
  await page.close();
}
await browser.close();
server.close();
process.exitCode = errTotal ? 1 : 0;
