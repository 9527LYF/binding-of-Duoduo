// 录制真实浏览器运行画面（CDP screencast + ffmpeg），非剪辑/非生成视频。
// 用法: node qa/tools/record_demo.mjs [秒数，默认 90]（需 CHROME_PATH，可选 GAME_URL / FFMPEG_PATH / QA_OUT_DIR）
import path from 'node:path';
import fs from 'node:fs';
import os from 'node:os';
import { spawnSync } from 'node:child_process';
import { browserEnv } from './env.mjs';

const { chromePath: CHROME, outDir: OUT_DIR, url: URL } = browserEnv('record_demo');
const { default: puppeteer } = await import('puppeteer-core');
const SECONDS = Number(process.argv.find((a) => /^\d+$/.test(a)) || 90);
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'duoduo-demo-'));

const browser = await puppeteer.launch({
  executablePath: CHROME,
  headless: true,
  args: [
    '--no-sandbox', '--disable-setuid-sandbox',
    '--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl',
    '--autoplay-policy=no-user-gesture-required',
  ],
});
const page = await browser.newPage();
await page.setViewport({ width: 960, height: 540 });
const errors = [];
page.on('pageerror', (e) => errors.push(e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
await page.waitForSelector('canvas', { timeout: 90000 });
await wait(2500);

const client = await page.createCDPSession();
const frames = [];
client.on('Page.screencastFrame', async (evt) => {
  frames.push(Buffer.from(evt.data, 'base64'));
  try { await client.send('Page.screencastFrameAck', { sessionId: evt.sessionId }); } catch { /* 忽略收尾帧 */ }
});
await client.send('Page.startScreencast', {
  format: 'jpeg', quality: 85, maxWidth: 960, maxHeight: 540, everyNthFrame: 5,
});

async function tap(key, ms) {
  await page.keyboard.down(key);
  await wait(ms);
  await page.keyboard.up(key);
}
async function drive() {
  await page.mouse.click(20, 20);
  await wait(800);
  // 主菜单 -> 角色选择：左右切换三名角色，展示选人
  await page.keyboard.press('Enter');
  await wait(600);
  await tap('ArrowLeft', 180);
  await wait(1200);
  await tap('ArrowRight', 180);
  await wait(1200);
  await tap('ArrowRight', 180);
  await wait(1200);
  await page.keyboard.press('Enter');
  await wait(3000);
  const moves = ['KeyW', 'KeyA', 'KeyS', 'KeyD'];
  const shoots = ['ArrowUp', 'ArrowLeft', 'ArrowDown', 'ArrowRight'];
  const until = Date.now() + (SECONDS - 3) * 1000;
  let testMode = false;
  while (Date.now() < until) {
    const move = moves[Math.floor(Math.random() * moves.length)];
    const shoot = shoots[Math.floor(Math.random() * shoots.length)];
    await page.keyboard.down(move);
    await page.keyboard.down(shoot);
    await wait(450 + Math.floor(Math.random() * 650));
    await page.keyboard.up(move);
    await page.keyboard.up(shoot);
    await wait(120);
    if (!testMode && Date.now() > until - (SECONDS * 1000) / 2) {
      await page.keyboard.press('KeyX');
      testMode = true;
      await wait(800);
    }
  }
}
await drive();
await wait(600);
await client.send('Page.stopScreencast');
await browser.close();

for (let i = 0; i < frames.length; i++) {
  fs.writeFileSync(path.join(tmp, `f_${String(i).padStart(5, '0')}.jpg`), frames[i]);
}
const out = path.join(OUT_DIR, 'demo.mp4');
const fps = 12;
const r = spawnSync(process.env.FFMPEG_PATH || 'ffmpeg', [
  '-y', '-framerate', String(fps), '-i', path.join(tmp, 'f_%05d.jpg'),
  '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '23',
  '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out,
], { encoding: 'utf8' });
if (r.error || r.status !== 0) {
  console.error(r.error ? `无法启动 ffmpeg：${r.error.message}（可通过 FFMPEG_PATH 指定）` : (r.stderr?.slice(-2000) || 'ffmpeg failed'));
  process.exitCode = 1;
} else {
  console.log(`demo video -> ${out}`);
  console.log(`frames=${frames.length} duration≈${(frames.length / fps).toFixed(1)}s size=${fs.statSync(out).size}B`);
}
console.log('console errors:', errors.length);
fs.rmSync(tmp, { recursive: true, force: true });
