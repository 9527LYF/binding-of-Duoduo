// 诊断：按 X 测试模式在标题页 / 游戏内分别是否生效（截图像素哈希对比 + 控制台）。
// 用法: node qa/tools/web_test_x.mjs [URL]（需 CHROME_PATH；GAME_URL 也可指定地址）
import path from 'node:path';
import crypto from 'node:crypto';
import fs from 'node:fs';
import { browserEnv, openGame } from './env.mjs';

const { chromePath: CHROME, outDir: SHOTS, url: URL } = browserEnv('web_test_x');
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
await wait(300);

const shots = [];
async function shot(name) {
	const p = path.join(SHOTS, name);
	const buf = await page.screenshot({ path: p });
	const h = crypto.createHash('sha1').update(buf).digest('hex').slice(0, 12);
	shots.push({ name, hash: h, bytes: buf.length });
	return buf;
}
async function diffPixels(a, b) {
	// PNG 字节不同不足以说明画面变化（时间戳/压缩），这里用文件大小 + 哈希做粗判，
	// 精确判断由两张截图人工/工具查看完成。
	return a.equals(b) ? 'IDENTICAL' : 'DIFFERENT';
}

const testLogs = () => logs.filter((l) => l.includes('[test]'));
// 等“测试模式”日志真的出现再截图，而不是固定睡 N 毫秒后数一次日志：
// 2026-12-23 本机一次 quick 里第二次 X 的日志偶发没出现（随后单跑 10 次均通过）。
// 同一状态重按 X 是幂等的（测试模式已开启 → 就地刷新），所以对没观察到日志的按键重试，
// 最终仍断言标题页与游戏内两次 X 的日志都出现（少了就 exit 1）。
async function pressXUntilTestLogs(min, attempts = 3, perTryMs = 5000) {
	for (let attempt = 1; attempt <= attempts; attempt++) {
		await page.keyboard.press('KeyX');
		const t0 = Date.now();
		while (Date.now() - t0 < perTryMs) {
			if (testLogs().length >= min) return true;
			await wait(100);
		}
	}
	return testLogs().length >= min;
}

const a = await shot('x_0_title.png');
const titleOk = await pressXUntilTestLogs(1);
await wait(2000);
const b = await shot('x_1_after_title_x.png');
const playOk = await pressXUntilTestLogs(2);
await wait(1200);
const c = await shot('x_2_after_play_x.png');

for (const s of shots) console.log(`shot ${s.name}: ${s.hash} ${s.bytes} bytes`);
console.log('title -> after X@TITLE :', await diffPixels(a, b));
console.log('after X@TITLE -> X@PLAY:', await diffPixels(b, c));
const seenTestLogs = testLogs();
console.log('console lines:', logs.length);
console.log('test-mode prints:', seenTestLogs.length, `titleOk=${titleOk} playOk=${playOk}`);
for (const l of seenTestLogs) console.log('  ' + l);
const errors = logs.filter((l) => l.startsWith('[error]') || l.startsWith('[pageerror]'));
console.log('errors:', errors.length);
for (const l of errors.slice(0, 10)) console.log('  ' + l);
await browser.close();
process.exitCode = (titleOk && playOk && seenTestLogs.length >= 2 && errors.length === 0) ? 0 : 1;
