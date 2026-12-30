// 三章场景实机截图（1920×1080）：用 WebQA 预览构建（custom_features=qa，含 ?qaFloor=N 预览参数）
// 依次打开 1 层（青苔遗迹）、3 层（霜铃回廊）、5 层（熔核深渊）的起始房，等待新手提示过期后抓图。
// 用法: CHROME_PATH=... node qa/tools/scene_theme_shots.mjs [outDir] [dark|bright]
//   dark（默认）：?qaDark=1 强制低照度，输出 theme1_moss.png / theme2_frost.png / theme3_magma.png；
//   bright：?qaDark=0 强制正常亮度，输出 theme1_moss_bright.png / theme2_frost_bright.png / theme3_magma_bright.png。
// 依赖：已导出 game/build/web-qa（npm run build:web:qa）；渲染代码与生产构建一致，仅多一个 QA 预览参数。
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR, ensureDir } from './env.mjs';

const chromePath = (process.env.CHROME_PATH || '').trim();
if (!chromePath) { console.error('缺少环境变量 CHROME_PATH'); process.exit(1); }
const webRoot = path.join(GAME_DIR, 'build', 'web-qa');
if (!fs.existsSync(path.join(webRoot, 'index.html'))) { console.error('缺少 WebQA 构建：先运行 npm run build:web:qa'); process.exit(1); }
const outArg = process.argv[2] || path.join(GAME_DIR, '..', 'qa', 'reports', 'scene_theme');
const outDir = ensureDir(path.resolve(outArg));
const mode = (process.argv[3] || 'dark').toLowerCase() === 'bright' ? 'bright' : 'dark';
const floors = [
  { floor: 1, name: 'theme1_moss' },
  { floor: 3, name: 'theme2_frost' },
  { floor: 5, name: 'theme3_magma' },
];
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
  args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader',
    '--enable-webgl', '--autoplay-policy=no-user-gesture-required', '--window-size=1920,1080'],
});
let errTotal = 0;
for (const f of floors) {
  const page = await browser.newPage();
  await page.setViewport({ width: 1920, height: 1080, deviceScaleFactor: 1 });
  const errors = [];
  page.on('console', (msg) => { if (msg.type() === 'error') errors.push('console: ' + msg.text()); });
  page.on('pageerror', (err) => errors.push('pageerror: ' + err.message));
  await page.goto(`http://127.0.0.1:${port}/?qaFloor=${f.floor}&qaDark=${mode === 'dark' ? 1 : 0}`, { waitUntil: 'load', timeout: 120000 });
  await page.waitForSelector('canvas', { timeout: 120000 });
  await page.waitForFunction(() => !document.getElementById('status'), { timeout: 120000, polling: 250 });
  await wait(3500);
  await page.mouse.click(30, 30);
  await page.keyboard.press('Enter');
  await wait(950);
  await page.keyboard.press('Enter');
  // 等待首次新手提示（PLAY 状态 14 游戏秒）自然过期，避免遮住顶墙/壁灯。
  await wait(1600 + 25000);
  await page.keyboard.down('KeyW');
  await wait(200);
  await page.keyboard.up('KeyW');
  await wait(800);
  const out = path.join(outDir, mode === 'dark' ? `${f.name}.png` : `${f.name}_bright.png`);
  await page.screenshot({ path: out });
  console.log(`${f.name} (floor ${f.floor}): ${out} errors=${errors.length}`);
  for (const e of errors.slice(0, 5)) console.log('  ' + e);
  errTotal += errors.length;
  await page.close();
}
await browser.close();
server.close();
process.exit(errTotal ? 1 : 0);
