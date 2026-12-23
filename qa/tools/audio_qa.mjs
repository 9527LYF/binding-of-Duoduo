// 自动化音频输出 QA（WebAudio 输出端 Analyser 采样，不依赖人耳）：
// 用法: CHROME_PATH=... node qa/tools/audio_qa.mjs [URL]（默认 http://localhost:8080/，需生产构建）
// 验证：点击后再按 Enter、以及纯键盘不点击直接 Enter 两条路径，音乐与射击输出均为非零 RMS、无静音空洞。
import fs from 'node:fs';
import path from 'node:path';
import { chromium } from 'playwright-core';
import { browserEnv } from './env.mjs';

const { chromePath: CHROME, outDir: OUT, url: URL } = browserEnv('audio_qa');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

async function runFlow(browser, label, clickFirst) {
	const ctx = await browser.newContext({ viewport: { width: 960, height: 540 } });
	const page = await ctx.newPage();
	const errors = [];
	page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
	page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
	await page.addInitScript(() => {
		window.__qaAudioCtxs = [];
		const OrigCtx = window.AudioContext;
		window.AudioContext = class extends OrigCtx {
			constructor(...a) { super(...a); window.__qaAudioCtxs.push(this); }
		};
		const origConnect = AudioNode.prototype.connect;
		AudioNode.prototype.connect = function (dest, ...rest) {
			try {
				if (dest === this.context.destination) {
					const c = this.context;
					if (!c.__qaTap) {
						c.__qaTap = c.createAnalyser();
						c.__qaTap.fftSize = 2048;
						c.__qaTap.smoothingTimeConstant = 0;
						origConnect.call(c.__qaTap, dest);
					}
					return origConnect.call(this, c.__qaTap, ...rest);
				}
			} catch { /* ignore */ }
			return origConnect.call(this, dest, ...rest);
		};
	});
	await page.goto(URL, { waitUntil: 'load', timeout: 120000 });
	await page.waitForSelector('canvas', { timeout: 90000 });
	await wait(4500);
	if (clickFirst) {
		await page.locator('canvas').click({ position: { x: 480, y: 270 } });
		await wait(450);
	}
	await page.keyboard.press('Enter');
	await wait(500);
	await page.keyboard.press('Enter');
	await wait(2500);
	const sampleRms = async () => await page.evaluate(() => {
		const c = window.__qaAudioCtxs[0];
		if (!c || !c.__qaTap) return { rms: 0, state: c ? c.state : 'none' };
		const buf = new Float32Array(c.__qaTap.fftSize);
		c.__qaTap.getFloatTimeDomainData(buf);
		let s = 0;
		for (let i = 0; i < buf.length; i++) s += buf[i] * buf[i];
		return { rms: Math.sqrt(s / buf.length), state: c.state };
	});
	const music = [];
	let ctxState = 'unknown';
	for (let i = 0; i < 30; i++) {
		await wait(100);
		const v = await sampleRms();
		music.push(v.rms);
		ctxState = v.state;
	}
	await page.keyboard.down('ArrowLeft');
	const shoot = [];
	for (let i = 0; i < 30; i++) {
		await wait(60);
		const v = await sampleRms();
		shoot.push(v.rms);
		ctxState = v.state;
	}
	await page.keyboard.up('ArrowLeft');
	await ctx.close();
	const stat = (arr) => ({
		min: Math.min(...arr), max: Math.max(...arr),
		avg: arr.reduce((a, b) => a + b, 0) / arr.length,
		zeros: arr.filter((x) => x < 0.001).length,
	});
	const m = stat(music);
	const s = stat(shoot);
	const ok = ctxState === 'running' && errors.length === 0
		&& m.avg >= 0.02 && m.max >= 0.08 && m.zeros <= 3
		&& s.avg >= 0.04 && s.max >= 0.15 && s.zeros <= 3 && s.avg > m.avg * 0.8;
	return { label, clickFirst, ok, contextState: ctxState, music: m, shoot: s, errors };
}

const browser = await chromium.launch({
	executablePath: CHROME,
	headless: true,
	args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader',
		'--enable-webgl', '--autoplay-policy=no-user-gesture-required'],
});
const flows = [];
flows.push(await runFlow(browser, 'click_then_enter', true));
flows.push(await runFlow(browser, 'keyboard_only_enter', false));
await browser.close();
const ok = flows.every((f) => f.ok);
const report = { generatedAt: new Date().toISOString(), url: URL, ok, flows };
fs.writeFileSync(path.join(OUT, 'audio.json'), JSON.stringify(report, null, 2));
for (const f of flows) {
	const n = (x) => Number(x.toFixed(4));
	console.log(`${f.label}: ctx=${f.contextState} music avg=${n(f.music.avg)} max=${n(f.music.max)} zeros=${f.music.zeros} | shoot avg=${n(f.shoot.avg)} max=${n(f.shoot.max)} zeros=${f.shoot.zeros} errors=${f.errors.length} -> ${f.ok ? 'PASS' : 'FAIL'}`);
}
console.log(`audio QA: ${ok ? 'PASS' : 'FAIL'}`);
process.exit(ok ? 0 : 1);
