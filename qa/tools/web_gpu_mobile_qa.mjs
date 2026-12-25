// 真实 GPU + 移动端视口视觉 QA（Playwright + 本机 Chrome，D3D11 硬件渲染，不启用 SwiftShader）：
// 用法: CHROME_PATH=... node qa/tools/web_gpu_mobile_qa.mjs [URL]（默认 http://localhost:8080/）
// 检查：WebGL 渲染器为硬件 GPU、桌面 960x540 标题+游玩截图、rAF 采样、375x667 触屏视口截图、0 控制台错误。
import fs from 'node:fs';
import path from 'node:path';
import { chromium } from 'playwright-core';
import { browserEnv } from './env.mjs';

const { chromePath: CHROME, outDir: OUT, url: URL } = browserEnv('web_gpu_mobile');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const browser = await chromium.launch({
	executablePath: CHROME,
	headless: true,
	args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-angle=d3d11', '--ignore-gpu-blocklist',
		'--enable-gpu', '--enable-webgl', '--autoplay-policy=no-user-gesture-required'],
});
const logs = [];
const errors = [];

async function newPage(viewport, mobile) {
	const ctx = await browser.newContext({ viewport, isMobile: mobile, hasTouch: mobile, deviceScaleFactor: 1 });
	const page = await ctx.newPage();
	page.on('console', (m) => { logs.push(`[${m.type()}] ${m.text()}`); if (m.type() === 'error') errors.push(m.text()); });
	page.on('pageerror', (e) => { logs.push('[pageerror] ' + e.message); errors.push('pageerror: ' + e.message); });
	return { ctx, page };
}
async function fpsSample(page, ms) {
	return await page.evaluate((duration) => new Promise((resolve) => {
		let frames = 0;
		const start = performance.now();
		function tick(now) {
			frames++;
			if (now - start < duration) requestAnimationFrame(tick);
			else resolve({ frames, ms: Math.round(now - start), fps: +(frames * 1000 / (now - start)).toFixed(1) });
		}
		requestAnimationFrame(tick);
	}), ms);
}

// ---- 桌面 960x540 真实 GPU
const { ctx: deskCtx, page: desk } = await newPage({ width: 960, height: 540 }, false);
await desk.goto(URL, { waitUntil: 'load', timeout: 120000 });
await desk.waitForSelector('canvas', { timeout: 90000 });
await wait(4500);
const glInfo = await desk.evaluate(() => {
	const c = document.createElement('canvas');
	const gl = c.getContext('webgl2') || c.getContext('webgl');
	if (!gl) return { error: 'no webgl' };
	const ext = gl.getExtension('WEBGL_debug_renderer_info');
	return {
		renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
		vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR),
		version: gl.getParameter(gl.VERSION),
	};
});
const hardware = !!glInfo.renderer && !/swiftshader|llvmpipe|software/i.test(String(glInfo.renderer));
await desk.screenshot({ path: path.join(OUT, 'gpu_title.png') });
await desk.mouse.click(20, 20);
await wait(700);
const idleFps = await fpsSample(desk, 1500);
await desk.keyboard.press('KeyX'); // 测试模式直接开局，便于采游玩帧率与 HUD 图标
await wait(2600);
await desk.screenshot({ path: path.join(OUT, 'gpu_play.png') });
const playFps = await fpsSample(desk, 2000);
const deskState = await desk.evaluate(() => ({ title: document.title, canvas: !!document.querySelector('canvas') }));
await deskCtx.close();

// ---- 手机视口 375x667（触屏模拟）
const { ctx: mobCtx, page: mob } = await newPage({ width: 375, height: 667 }, true);
await mob.goto(URL, { waitUntil: 'load', timeout: 120000 });
await mob.waitForSelector('canvas', { timeout: 90000 });
await wait(4000);
await mob.screenshot({ path: path.join(OUT, 'gpu_mobile.png') });
{ const mel = await mob.$('canvas'); const mbox = mel ? await mel.boundingBox() : null; await mob.mouse.click((mbox ? mbox.x : 0) + 12, (mbox ? mbox.y : 0) + 12); }
await wait(400);
await mob.screenshot({ path: path.join(OUT, 'gpu_mobile_tap.png') });
const mobBox = await mob.locator('canvas').boundingBox();
await mobCtx.close();
await browser.close();

const shotInfo = (name) => {
	const p = path.join(OUT, name);
	return fs.existsSync(p) ? fs.statSync(p).size : 0;
};
const shots = Object.fromEntries(['gpu_title.png', 'gpu_play.png', 'gpu_mobile.png', 'gpu_mobile_tap.png'].map((n) => [n, shotInfo(n)]));
const shotsOK = Object.values(shots).every((n) => n > 1000);
const ok = hardware && errors.length === 0 && shotsOK && playFps.fps >= 50 && !!deskState.canvas;
const report = {
	generatedAt: new Date().toISOString(), tool: 'playwright-core',
	url: URL, webgl: glInfo, hardwareGpu: hardware, idleFps, playFps,
	note: 'title-screen idleFps in headless D3D11 is informational only (observed 23.8–34.7 with p90 stalls); playFps on GPU is gated >=50',
	desktopCanvas: deskState.canvas, mobileCanvasBox: mobBox, shots, errors, ok,
};
fs.writeFileSync(path.join(OUT, 'gpu_mobile.json'), JSON.stringify(report, null, 2));
console.log(`webgl renderer: ${glInfo.renderer}`);
console.log(`hardwareGpu=${hardware} idleFps=${idleFps.fps} playFps=${playFps.fps} errors=${errors.length} shots=${JSON.stringify(shots)}`);
console.log(`gpu/mobile QA: ${ok ? 'PASS' : 'FAIL'}`);
process.exit(ok ? 0 : 1);
