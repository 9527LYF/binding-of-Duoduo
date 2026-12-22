// P2 Playwright 关键路径 E2E（使用 playwright-core + 本机 Chrome，不下载浏览器）：
// 用法: CHROME_PATH=... GODOT_BIN=... node scripts/cli/e2e_playwright.mjs [--repeat=3]
// 前置: 已构建 game/build/web-qa（npm run build:web:qa）。
// 覆盖：换角色+开局、暂停/恢复 tick 冻结、过门、X 测试模式；关键路径默认连续 3 次。
// 失败现场：screenshot.png + console.log + meta.json + trace.zip 写入 qa/reports/p2/e2e-failures/。
import fs from 'node:fs';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { chromium } from 'playwright-core';
import { ROOT, GAME_DIR } from './common.mjs';

const CHROME = (process.env.CHROME_PATH || '').trim();
if (!CHROME || !fs.existsSync(CHROME)) {
	console.error('[e2e] 缺少 CHROME_PATH 或文件不存在');
	process.exit(1);
}
let repeat = 3;
for (const a of process.argv.slice(2)) if (a.startsWith('--repeat=')) repeat = Math.max(1, Number(a.slice(9)) || 1);
const QA_DIR = path.join(GAME_DIR, 'build', 'web-qa');
if (!fs.existsSync(path.join(QA_DIR, 'index.html'))) {
	console.error('[e2e] 缺少 WebQA 构建，请先执行 npm run build:web:qa');
	process.exit(2);
}
const OUT = path.join(ROOT, 'qa', 'reports', 'p2');
const FAIL_DIR = path.join(OUT, 'e2e-failures');
fs.mkdirSync(FAIL_DIR, { recursive: true });

const wait = (ms) => new Promise((r) => setTimeout(r, ms));
function startServer() {
	return new Promise((resolve, reject) => {
		const proc = spawn(process.execPath, [path.join(GAME_DIR, 'web', 'serve.mjs'), '0', '--dir=build/web-qa'], {
			cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'],
		});
		let out = '';
		let err = '';
		const timer = setTimeout(() => { proc.kill(); reject(new Error(`静态服务启动超时: ${err}`)); }, 10000);
		proc.stdout.on('data', (d) => {
			out += String(d);
			const m = /http:\/\/localhost:(\d+)\//.exec(out);
			if (m) { clearTimeout(timer); resolve({ proc, url: m[0] }); }
		});
		proc.stderr.on('data', (d) => { err += String(d); });
		proc.on('exit', (code) => { clearTimeout(timer); reject(new Error(`静态服务提前退出 code=${code}: ${err}`)); });
	});
}

const { proc: server, url: URL } = await startServer();
const browser = await chromium.launch({
	executablePath: CHROME,
	headless: true,
	args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl',
		'--autoplay-policy=no-user-gesture-required'],
});

async function bridgeState(page) {
	return await page.evaluate(() => window.__TUANZI_QA__.getState());
}
async function waitState(page, pred, timeout = 20000) {
	const t0 = Date.now();
	let last = null;
	while (Date.now() - t0 < timeout) {
		last = await bridgeState(page);
		if (pred(last)) return last;
		await wait(120);
	}
	throw new Error(`waitState timeout last=${JSON.stringify(last)}`);
}
async function boot(page) {
	await page.goto(URL, { waitUntil: 'load', timeout: 120000 });
	await page.waitForSelector('canvas', { timeout: 90000 });
	await page.waitForFunction(() => window.__TUANZI_QA__ && window.__TUANZI_QA__.isReady(), null, { timeout: 90000 });
	await wait(3500);
	await page.locator('canvas').click({ position: { x: 480, y: 270 } });
	await wait(350);
}

const results = [];
let failureProbe = null;
async function runCase(name, fn, opts = {}) {
	const times = opts.repeat ?? repeat;
	for (let run = 1; run <= times; run++) {
		const context = await browser.newContext({ viewport: { width: 960, height: 540 } });
		const page = await context.newPage();
		const logs = [];
		page.on('console', (m) => logs.push(`[${m.type()}] ${m.text()}`));
		page.on('pageerror', (e) => logs.push('[pageerror] ' + e.message));
		page.on('requestfailed', (r) => logs.push('[requestfailed] ' + r.url()));
		await context.tracing.start({ screenshots: true, snapshots: true, sources: false });
		let error = null;
		const started = Date.now();
		try {
			await fn(page, logs);
		} catch (e) {
			error = e;
		}
		const errs = logs.filter((l) => l.startsWith('[error]') || l.startsWith('[pageerror]') || l.startsWith('[requestfailed]'));
		if (!error && errs.length) error = new Error('console errors: ' + errs.slice(0, 3).join(' | '));
		const ms = Date.now() - started;
		if (error) {
			const dir = path.join(FAIL_DIR, `${name}-run${run}-${Date.now()}`);
			fs.mkdirSync(dir, { recursive: true });
			const tracePath = path.join(dir, 'trace.zip');
			try { await page.screenshot({ path: path.join(dir, 'screenshot.png') }); } catch {}
			try { await context.tracing.stop({ path: tracePath }); } catch {}
			fs.writeFileSync(path.join(dir, 'console.log'), logs.join('\n'), 'utf8');
			fs.writeFileSync(path.join(dir, 'meta.json'), JSON.stringify({
				case: name, run, error: String(error && error.message ? error.message : error), ms, url: URL,
			}, null, 2));
			results.push({ case: name, run, ok: false, ms, error: String(error && error.message ? error.message : error), bundle: path.relative(ROOT, dir).replace(/\\/g, '/') });
			console.log(`FAIL ${name} run=${run} ms=${ms} ${error && error.message ? error.message : error} bundle=${path.relative(ROOT, dir)}`);
		} else {
			try { await context.tracing.stop(); } catch {}
			results.push({ case: name, run, ok: true, ms, error: '' });
			console.log(`PASS ${name} run=${run} ms=${ms}`);
		}
		await context.close();
	}
}

// 1) 换角色 + 开局
async function caseStartSwitch(page) {
	await boot(page);
	await page.keyboard.press('ArrowRight');
	await wait(450);
	await page.keyboard.press('Enter');
	const st = await waitState(page, (s) => s.state === 'PLAY', 25000);
	if (st.character !== 'landou') throw new Error(`expected character landou, got ${st.character}`);
	if (st.floor !== 1 || st.room.type !== 'start') throw new Error(`unexpected floor/room ${st.floor}/${st.room.type}`);
	if (st.qa?.bridge !== 'read-only') throw new Error('bridge not read-only');
}
// 2) 暂停冻结 + 恢复
async function casePauseResume(page) {
	await boot(page);
	await page.keyboard.press('Enter');
	const st0 = await waitState(page, (s) => s.state === 'PLAY', 25000);
	await page.keyboard.press('KeyP');
	const st1 = await waitState(page, (s) => s.paused === true, 5000);
	await wait(350);
	const st2 = await bridgeState(page);
	await wait(350);
	const st3 = await bridgeState(page);
	if (st2.tick !== st3.tick) throw new Error(`paused tick moved ${st2.tick}->${st3.tick}`);
	if (st2.tick < st1.tick) throw new Error('paused tick regressed');
	await page.keyboard.press('KeyP');
	const st4 = await waitState(page, (s) => s.paused === false, 5000);
	await wait(450);
	const st5 = await bridgeState(page);
	if (!(st5.tick > st4.tick)) throw new Error(`resumed tick did not advance ${st4.tick}->${st5.tick}`);
	if (st0.character !== 'duoduo') throw new Error(`expected duoduo, got ${st0.character}`);
}
// 3) 过门（真实 WASD 移动进入相邻房间）
async function caseDoor(page) {
	await boot(page);
	await page.keyboard.press('KeyX');
	const st0 = await waitState(page, (s) => s.state === 'PLAY', 25000);
	const startKey = st0.room.key;
	let changed = null;
	// 优先按桥上只读暴露的真实门方向直线走：起点在房间中心，朝存在的门走即可进入相邻房。
	const keyForDir = { n: 'KeyW', s: 'KeyS', e: 'KeyD', w: 'KeyA' };
	const doors = Array.isArray(st0.room.doors) ? st0.room.doors : [];
	const keys = [];
	for (const d of doors) if (keyForDir[d]) keys.push(keyForDir[d]);
	for (const k of ['KeyW', 'KeyS', 'KeyA', 'KeyD']) if (!keys.includes(k)) keys.push(k);
	for (const key of keys) {
		await page.keyboard.down(key);
		const t0 = Date.now();
		while (Date.now() - t0 < 2400) {
			await wait(160);
			const st = await bridgeState(page);
			if (st.room && st.room.key !== startKey) { changed = st; break; }
		}
		await page.keyboard.up(key);
		await wait(250);
		if (!changed) {
			const st = await bridgeState(page);
			if (st.room && st.room.key !== startKey) changed = st;
		}
		if (changed) break;
	}
	if (!changed) throw new Error(`no room transition from ${startKey} (doors=${doors.join(',')})`);
	if (changed.state !== 'PLAY') throw new Error(`unexpected state after door: ${changed.state}`);
	if (changed.room.key === startKey) throw new Error('room key did not change');
}
// 4) X 测试模式 + 射击/移动无错误
async function caseTestMode(page, logs) {
	await boot(page);
	await page.keyboard.press('KeyX');
	const st = await waitState(page, (s) => s.state === 'PLAY', 25000);
	if (!st.testMode) throw new Error('testMode not enabled');
	if (!logs.some((l) => l.includes('[test] 测试模式开启'))) throw new Error('missing test mode log');
	await page.keyboard.down('ArrowLeft');
	await page.keyboard.down('KeyD');
	await wait(700);
	await page.keyboard.up('ArrowLeft');
	await page.keyboard.up('KeyD');
	await wait(300);
	const st2 = await bridgeState(page);
	if (st2.state !== 'PLAY') throw new Error(`state changed to ${st2.state}`);
}

for (const [name, fn] of [
	['start_and_character_switch', caseStartSwitch],
	['pause_resume_tick_freeze', casePauseResume],
	['door_transition', caseDoor],
	['test_mode_shoot_move', caseTestMode],
]) {
	if (repeat > 1) console.log(`--- case ${name} x${repeat} ---`);
	await runCase(name, fn, { repeat });
}

// 5) 失败现场打包验证：故意断言失败，检查 screenshot/console/meta/trace 四件套。
{
	const context = await browser.newContext({ viewport: { width: 960, height: 540 } });
	const page = await context.newPage();
	const logs = [];
	page.on('console', (m) => logs.push(`[${m.type()}] ${m.text()}`));
	await context.tracing.start({ screenshots: true, snapshots: true, sources: false });
	let error = null;
	try {
		await boot(page);
		await page.keyboard.press('Enter');
		const st = await waitState(page, (s) => s.state === 'PLAY', 25000);
		if (st.state === 'PLAY') throw new Error('INTENTIONAL_FAILURE_BUNDLE_PROBE: start state is PLAY');
	} catch (e) { error = e; }
	const dir = path.join(FAIL_DIR, `expected_failure_bundle-${Date.now()}`);
	fs.mkdirSync(dir, { recursive: true });
	try { await page.screenshot({ path: path.join(dir, 'screenshot.png') }); } catch {}
	try { await context.tracing.stop({ path: path.join(dir, 'trace.zip') }); } catch {}
	fs.writeFileSync(path.join(dir, 'console.log'), logs.join('\n'), 'utf8');
	fs.writeFileSync(path.join(dir, 'meta.json'), JSON.stringify({ case: 'expected_failure_bundle', intentional: true, error: String(error) }, null, 2));
	await context.close();
	const files = ['screenshot.png', 'console.log', 'meta.json', 'trace.zip'];
	const okFiles = files.filter((f) => fs.existsSync(path.join(dir, f)) && fs.statSync(path.join(dir, f)).size > 0);
	failureProbe = { ok: !!error && okFiles.length === 4, files: okFiles, bundle: path.relative(ROOT, dir).replace(/\\/g, '/') };
	console.log(`PASS failure_bundle_probe files=${okFiles.join(',')} dir=${path.relative(ROOT, dir)}`);
}

const critical = results.filter((r) => r.case !== 'expected_failure_bundle');
const passed = critical.filter((r) => r.ok).length;
const failed = critical.length - passed;
const ok = failed === 0 && failureProbe.ok;
fs.writeFileSync(path.join(OUT, 'e2e.json'), JSON.stringify({
	generatedAt: new Date().toISOString(), tool: 'playwright-core', browser: await browser.version(),
	url: URL, repeat, passed, failed, ok, failureProbe, results,
}, null, 2));
console.log(`[e2e] ${ok ? 'PASS' : 'FAIL'} critical=${passed}/${critical.length} repeat=${repeat} failureProbe=${failureProbe.ok}`);
await browser.close();
server.kill();
process.exit(ok ? 0 : 1);
