// 诊断/回归：标题页角色左右切换是否生效，游戏内是否有换角色入口。
// 用法: node qa/tools/web_char_select.mjs [URL]（需 CHROME_PATH，game/web/serve.mjs 已启动）
import path from 'node:path';
import crypto from 'node:crypto';
import { browserEnv, openGame } from './env.mjs';

const { chromePath: CHROME, outDir: SHOTS, url: URL } = browserEnv('web_char_select');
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

await openGame(page, URL, { warmupMs: 5000 });
await page.mouse.click(20, 20);
await wait(400);

const shots = [];
const shotBufs = [];
async function shot(name) {
	const buf = await page.screenshot({ path: path.join(SHOTS, name) });
	const h = crypto.createHash('sha1').update(buf).digest('hex').slice(0, 12);
	shots.push({ name, hash: h, bytes: buf.length });
	shotBufs.push(buf);
	return buf;
}

// 标题区粉色像素计数：主菜单/选角页顶部有粉色标题字（y≈28..76），游戏内 HUD/房间同一区域没有。
// 不用整张 PNG 字节数作判据（标题改为场景背景后体积会变，且标题带火光/浮尘动画）。
async function titlePinkScore(buf) {
	const data = 'data:image/png;base64,' + buf.toString('base64');
	return await page.evaluate(async (src) => {
		const img = new Image();
		img.src = src;
		await img.decode();
		const c = document.createElement('canvas');
		c.width = img.width;
		c.height = img.height;
		const ctx = c.getContext('2d');
		ctx.drawImage(img, 0, 0);
		const d = ctx.getImageData(340, 28, 280, 48).data;
		let pink = 0;
		for (let i = 0; i < d.length; i += 4) {
			const r = d[i], g = d[i + 1], b = d[i + 2];
			if (r > 170 && r - g > 25 && g < 200) pink++;
		}
		return pink;
	}, data);
}

await page.keyboard.press('Enter');
await wait(700);
await shot('char_0_initial.png');
await page.keyboard.press('ArrowRight');
await wait(900);
await shot('char_1_right.png');
await page.keyboard.press('ArrowRight');
await wait(900);
await shot('char_2_right.png');
await page.keyboard.press('ArrowLeft');
await wait(900);
await shot('char_3_left.png');

// 进入游戏后尝试回标题（Tab / Backspace / Q / Esc），观察画面是否回到角色轮播
await page.keyboard.press('Enter');
await wait(2000);
await shot('char_4_ingame.png');
for (const k of ['Escape', 'Backspace', 'KeyQ']) {
	await page.keyboard.press(k);
	await wait(600);
}
await shot('char_5_after_return_attempt.png');
await page.keyboard.press('Enter');
await wait(700);
await page.keyboard.press('ArrowRight');
await wait(900);
await shot('char_6_reselect.png');

for (const s of shots) console.log(`shot ${s.name}: ${s.hash} ${s.bytes} bytes`);
const unique = new Set(shots.slice(0, 4).map((s) => s.hash)).size;
console.log('title variants (of 4):', unique);
const pinkInGame = await titlePinkScore(shotBufs[4]);
const pinkAfterReturn = await titlePinkScore(shotBufs[5]);
const returned = pinkAfterReturn > 200 && pinkAfterReturn > pinkInGame * 5;
const reselectable = shots[6].hash !== shots[5].hash;
console.log('returned to title:', returned, `| reselectable: ${reselectable} (title pink px inGame=${pinkInGame}, afterReturn=${pinkAfterReturn})`);
const errors = logs.filter((l) => l.startsWith('[error]') || l.startsWith('[pageerror]'));
console.log('console lines:', logs.length, 'errors:', errors.length);
for (const l of errors.slice(0, 10)) console.log('  ' + l);
await browser.close();
process.exitCode = (errors.length === 0 && returned && reselectable) ? 0 : 1;
