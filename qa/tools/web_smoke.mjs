// 浏览器实测：启动 Chrome 打开导出的 Web 版，检查控制台错误、画布渲染与键盘交互。
// 依赖: puppeteer-core；需先运行 game/web/serve.mjs；需设置 CHROME_PATH，可选 GAME_URL / QA_OUT_DIR。
import path from 'node:path';
import fs from 'node:fs';
import { browserEnv } from './env.mjs';

const { chromePath: CHROME, outDir: SHOTS, url: URL } = browserEnv('web_smoke');
const { default: puppeteer } = await import('puppeteer-core');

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
page.on('console', (msg) => {
	if (msg.type() === 'error') errors.push('console: ' + msg.text());
});
page.on('pageerror', (err) => errors.push('pageerror: ' + err.message));
page.on('requestfailed', (req) => errors.push('request failed: ' + req.url()));

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
await page.waitForSelector('canvas', { timeout: 90000 });
await wait(5000);
await page.screenshot({ path: path.join(SHOTS, 'web_title.png') });

// 点击画布获得焦点，然后回车开始、移动、射击、放大招
await page.click('canvas');
await page.keyboard.press('Enter');
await wait(3000);
await page.screenshot({ path: path.join(SHOTS, 'web_play.png') });

await page.keyboard.down('KeyD');
await wait(450);
await page.keyboard.up('KeyD');
await page.keyboard.down('ArrowRight');
await wait(1200);
await page.keyboard.up('ArrowRight');
await page.keyboard.down('KeyW');
await wait(300);
await page.keyboard.up('KeyW');
await wait(600);
await page.screenshot({ path: path.join(SHOTS, 'web_action.png') });

const canvasInfo = await page.evaluate(() => {
	const c = document.querySelector('canvas');
	return c ? { w: c.width, h: c.height, visible: c.getBoundingClientRect().width > 0 } : null;
});
console.log('canvas:', JSON.stringify(canvasInfo));
console.log('errors:', errors.length);
for (const e of errors.slice(0, 20)) console.log('  ' + e);
for (const f of ['web_title.png', 'web_play.png', 'web_action.png']) {
	const p = path.join(SHOTS, f);
	if (fs.existsSync(p)) console.log('shot:', f, fs.statSync(p).size, 'bytes');
}
await browser.close();
process.exitCode = errors.length ? 1 : 0;
