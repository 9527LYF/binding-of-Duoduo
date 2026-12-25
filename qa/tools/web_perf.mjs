// 帧时测量：静止 / 正常游玩 / 测试模式满配弹幕 三组对比。
// 用法: node qa/tools/web_perf.mjs [URL]（需 CHROME_PATH，game/web/serve.mjs 已启动）
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { browserEnv, openGame } from './env.mjs';

const { chromePath: CHROME, outDir: SHOTS, url: URL } = browserEnv('web_perf');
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

// 页面级 rAF 采样；Godot 的主循环也挂在同一 rAF 上，间隔能反映实际渲染节奏。
await page.evaluateOnNewDocument(() => {
	window.__frames = [];
	let last = 0;
	const tick = (t) => {
		if (last) window.__frames.push(t - last);
		last = t;
		requestAnimationFrame(tick);
	};
	requestAnimationFrame(tick);
});

const logs = [];
page.on('console', (m) => logs.push(`[${m.type()}] ${m.text()}`));
page.on('pageerror', (e) => logs.push('[pageerror] ' + e.message));

await openGame(page, URL, { warmupMs: 5000 });
await page.mouse.click(20, 20);
await wait(300);

async function sample(label, ms) {
	await page.evaluate(() => { window.__frames = []; });
	await wait(ms);
	const frames = await page.evaluate(() => window.__frames.slice());
	return { label, frames };
}

const THRESHOLDS = { idle: 50, play: 50, testmode: 50 };
const perfModes = {};
function report(key, label, s) {
	const a = s.frames.filter((x) => x > 0 && x < 1000).sort((x, y) => x - y);
	if (a.length === 0) {
		console.log(`${label}: no frames`);
		perfModes[key] = { frames: 0, fps: 0, avgMs: null };
		return;
	}
	const p = (q) => a[Math.min(a.length - 1, Math.floor(a.length * q))].toFixed(1);
	const avg = a.reduce((x, y) => x + y, 0) / a.length;
	const slow = a.filter((x) => x > 25).length;
	const fps = 1000 / avg;
	perfModes[key] = {
		frames: a.length, avgMs: +avg.toFixed(2), fps: +fps.toFixed(1),
		p50Ms: +p(0.5), p90Ms: +p(0.9), p99Ms: +p(0.99), slowFrames: slow,
	};
	console.log(`${label}: frames=${a.length} avg=${avg.toFixed(1)}ms fps=${fps.toFixed(1)} p50=${p(0.5)} p90=${p(0.9)} p99=${p(0.99)} slow(>25ms)=${slow}`);
}

await page.keyboard.press('Enter');
await wait(500);
await page.keyboard.press('Enter');
await wait(2500);
report('idle', 'idle     ', await sample('idle     ', 3000));

await page.keyboard.down('KeyD');
await page.keyboard.down('ArrowRight');
report('play', 'play     ', await sample('play     ', 3000));
await page.keyboard.up('ArrowRight');
await page.keyboard.up('KeyD');

await page.keyboard.press('KeyX');
await wait(800);
await page.keyboard.down('KeyD');
await page.keyboard.down('ArrowRight');
report('testmode', 'testmode ', await sample('testmode ', 3000));
await page.keyboard.up('ArrowRight');
await page.keyboard.up('KeyD');
await page.screenshot({ path: path.join(SHOTS, 'perf_testmode.png') });

const errors = logs.filter((l) => l.startsWith('[error]') || l.startsWith('[pageerror]'));
console.log('errors:', errors.length);
for (const l of errors.slice(0, 10)) console.log('  ' + l);
const chromeVersion = await browser.version();
// 绝对 50fps 阈值只对本地参考环境有意义：GitHub-hosted ubuntu runner 无 GPU，Chrome 走
// SwiftShader 软件渲染且 CPU 共享，2026-12-22 的 run 51103366361 实测 idle 29.3 / play 26.6 /
// testmode 19.5fps，属于环境差异而非性能回归。hosted CI 上把帧率阈值降级为 advisory：
// 仍要求 console/page 错误为 0 且三种模式都采到帧；帧率完整写入 perf.json 供趋势比较。
// 本地（非 hosted CI）继续强制 ≥50fps。QA_PERF_ADVISORY=1 可在本地验证 advisory 分支。
const hostedCi = process.env.GITHUB_ACTIONS === 'true' && process.env.RUNNER_ENVIRONMENT === 'github-hosted';
const gateAdvisory = hostedCi || process.env.QA_PERF_ADVISORY === '1';
const gateFails = Object.entries(THRESHOLDS).filter(([k, th]) => !perfModes[k] || !(perfModes[k].fps >= th));
const noFrames = Object.keys(THRESHOLDS).filter((k) => !perfModes[k] || !(perfModes[k].frames > 0));
const pass = errors.length === 0 && (gateAdvisory ? noFrames.length === 0 : gateFails.length === 0);
const perf = {
	schema: 'web-perf-v1',
	generatedAt: new Date().toISOString(),
	url: URL,
	environment: {
		mode: 'headless Chrome + SwiftShader (not real GPU)',
		platform: process.platform, arch: process.arch, node: process.version,
		chrome: chromeVersion, renderer: 'SwiftShader', hostedCi,
	},
	thresholds: THRESHOLDS,
	gateAdvisory,
	pass, errors: errors.length, gateFails: gateFails.map(([k, th]) => `${k}<${th}`),
	noFrames,
	idle: perfModes.idle, play: perfModes.play, testmode: perfModes.testmode,
};
fs.writeFileSync(path.join(SHOTS, 'perf.json'), JSON.stringify(perf, null, 2));
console.log(`perf gate: ${pass ? 'PASS' : 'FAIL'} thresholds=${JSON.stringify(THRESHOLDS)}${gateAdvisory ? ' (advisory: fps recorded only)' : ''}`);
if (gateAdvisory && gateFails.length) console.log(`perf advisory below threshold: ${gateFails.map(([k, th]) => `${k}<${th}`).join(', ')}`);
await browser.close();
process.exitCode = pass ? 0 : 1;
