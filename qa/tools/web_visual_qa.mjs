// 视觉五态 QA：实际游戏尺寸 + 实际背景截图，控制台 0 错误，桌面/手机双视口。
// 依赖: puppeteer-core；需先运行 game/web/serve.mjs；需设置 CHROME_PATH。
import path from 'node:path';
import fs from 'node:fs';
import { browserEnv } from './env.mjs';

const { chromePath: CHROME, outDir: SHOTS, url: URL } = browserEnv('web_visual_qa');
const { default: puppeteer } = await import('puppeteer-core');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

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
const logs = [];
page.on('console', (m) => logs.push(`[${m.type()}] ${m.text()}`));
page.on('pageerror', (e) => logs.push('[pageerror] ' + e.message));
page.on('requestfailed', (r) => logs.push('[requestfailed] ' + r.url()));

const shots = [];
async function shot(name) {
	const p = path.join(SHOTS, name);
	const buf = await page.screenshot({ path: p });
	shots.push({ name, bytes: buf.length });
	return buf;
}
async function hold(key, ms) {
	await page.keyboard.down(key);
	await wait(ms);
	await page.keyboard.up(key);
}

await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
await page.waitForSelector('canvas', { timeout: 90000 });
await wait(5000);
await page.click('canvas');
await page.keyboard.press('Enter');
await wait(3000);

// 1) 开门 / 北门：玩家靠近上墙，门洞与墙脚在画面内
await hold('KeyW', 450);
await wait(500);
await shot('visual_open.png');

// 2) 贴墙：靠近左墙，验证墙脚前景遮挡与侧门
await hold('KeyA', 900);
await hold('ArrowLeft', 500);
await wait(400);
await shot('visual_wall.png');

// 3) 过门 / 拒绝：继续朝西门推进，抓过门黑场或拒绝红框
await hold('KeyA', 1400);
await shot('visual_transition.png');
await wait(600);

// 4) 锁门 / 满配弹幕：测试模式生成敌人与弹幕
await page.keyboard.press('KeyX');
await wait(1600);
await shot('visual_locked.png');
await page.keyboard.down('ArrowRight');
await page.keyboard.down('ArrowUp');
await wait(700);
await page.keyboard.up('ArrowRight');
await page.keyboard.up('ArrowUp');
await wait(300);
await shot('visual_bullets.png');

// 5) 手机视口：缩放后 HUD 与门洞不裁切关键结构
await page.setViewport({ width: 375, height: 667 });
await wait(800);
await shot('visual_mobile.png');

const errors = logs.filter((l) => l.startsWith('[error]')
	|| l.startsWith('[pageerror]') || l.startsWith('[requestfailed]'));
const canvas = await page.evaluate(() => {
	const c = document.querySelector('canvas');
	return c ? { w: c.width, h: c.height, visible: c.getBoundingClientRect().width > 0 } : null;
});
const report = {
	url: URL,
	canvas,
	shots,
	consoleErrors: errors,
	pass: errors.length === 0 && shots.every((s) => s.bytes > 1000),
};
fs.writeFileSync(path.join(SHOTS, 'visual_qa_report.json'), JSON.stringify(report, null, 2));
for (const s of shots) console.log(`shot ${s.name}: ${s.bytes} bytes`);
console.log('console errors:', errors.length);
for (const e of errors.slice(0, 20)) console.log('  ' + e);
console.log('visual QA:', report.pass ? 'PASS' : 'FAIL');
await browser.close();
process.exitCode = report.pass ? 0 : 1;
