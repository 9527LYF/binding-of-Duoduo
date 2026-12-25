// P1 Web QA Bridge 验收：
// 1) 生产构建 game/build/web：window.__TUANZI_QA__ 始终为 undefined；
// 2) QA 构建 game/build/web-qa（导出预设 WebQA，custom_features="qa"）：仅 localhost 启用只读 Bridge，
//    isReady / getBuildInfo / getState 可用，真实键盘开始游戏可观测，暂停期间 tick 不增长。
// 前置：CHROME_PATH 已设置，且已执行 npm run build:web 与 npm run build:web:qa。
// 用法: node qa/tools/web_bridge_check.mjs
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { browserEnv, outDir, GAME_DIR, REPO_ROOT, openGame } from './env.mjs';

const { chromePath: CHROME, outDir: SHOTS } = browserEnv('web_bridge_check');
const { default: puppeteer } = await import('puppeteer-core');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const SERVE = path.join(GAME_DIR, 'web', 'serve.mjs');
const PROD_DIR = path.join(GAME_DIR, 'build', 'web');
const QA_DIR = path.join(GAME_DIR, 'build', 'web-qa');

if (!fs.existsSync(path.join(PROD_DIR, 'index.html')) || !fs.existsSync(path.join(QA_DIR, 'index.html'))) {
	console.error('[web_bridge] 缺少 Web 构建产物：请先执行 npm run build:web 与 npm run build:web:qa。');
	process.exit(2);
}

function startServer(dirRel) {
	return new Promise((resolve, reject) => {
		const proc = spawn(process.execPath, [SERVE, '0', `--dir=${dirRel}`], { cwd: REPO_ROOT, stdio: ['ignore', 'pipe', 'pipe'] });
		let out = '';
		let err = '';
		const timer = setTimeout(() => { proc.kill(); reject(new Error(`静态服务器启动超时: ${dirRel}\n${err}`)); }, 10000);
		proc.stdout.on('data', (d) => {
			out += String(d);
			const m = /http:\/\/localhost:(\d+)\//.exec(out);
			if (m) { clearTimeout(timer); resolve({ proc, url: m[0] }); }
		});
		proc.stderr.on('data', (d) => { err += String(d); });
		proc.on('exit', (code) => { clearTimeout(timer); reject(new Error(`静态服务器提前退出 code=${code}: ${err}`)); });
	});
}

const checks = [];
function check(name, ok, detail = '') {
	checks.push({ name, ok: !!ok, detail: String(detail) });
	console.log(`${ok ? 'OK  ' : 'FAIL'} ${name}${detail ? '  [' + detail + ']' : ''}`);
}

let prodServer = null;
let qaServer = null;
let browser = null;
const logs = [];
let shotPage = null;
let bundleDir = '';

async function attachLogs(page, tag) {
	page.on('console', (m) => logs.push(`[${tag}][${m.type()}] ${m.text()}`));
	page.on('pageerror', (e) => logs.push(`[${tag}][pageerror] ${e.message}`));
	page.on('requestfailed', (r) => logs.push(`[${tag}][requestfailed] ${r.url()}`));
}

function errorCount(tag) {
	return logs.filter((l) => l.startsWith(`[${tag}][error]`) || l.startsWith(`[${tag}][pageerror]`) || l.startsWith(`[${tag}][requestfailed]`)).length;
}

async function waitFor(fn, timeoutMs, interval = 150) {
	const start = Date.now();
	while (Date.now() - start < timeoutMs) {
		try { const v = await fn(); if (v) return v; } catch { /* 重试 */ }
		await wait(interval);
	}
	return null;
}

async function writeFailureBundle(reason) {
	const now = new Date();
	const p = (n, w = 2) => String(n).padStart(w, '0');
	const stamp = `${now.getUTCFullYear()}${p(now.getUTCMonth() + 1)}${p(now.getUTCDate())}-${p(now.getUTCHours())}${p(now.getUTCMinutes())}${p(now.getUTCSeconds())}-${p(now.getUTCMilliseconds(), 3)}`;
	const base = process.env.QA_FAILURE_DIR ? path.resolve(process.env.QA_FAILURE_DIR) : path.join(REPO_ROOT, 'qa', 'reports', 'failures');
	const dir = path.join(base, `web-bridge-${reason}-0-local-${stamp}`);
	fs.mkdirSync(dir, { recursive: true });
	const failed = checks.filter((c) => !c.ok);
	fs.writeFileSync(path.join(dir, 'meta.json'), JSON.stringify({
		case: 'web-bridge', failureType: reason, generatedAt: now.toISOString(), node: process.version, os: process.platform,
		chrome: CHROME, command: 'node qa/tools/web_bridge_check.mjs', urlProd: prodServer?.url, urlQa: qaServer?.url,
	}, null, 2) + '\n');
	fs.writeFileSync(path.join(dir, 'digest.json'), JSON.stringify({
		schemaVersion: 'digest-v6', kind: 'bridge-assert', expected: 'all checks pass', actual: failed.map((c) => `${c.name}: ${c.detail}`), checks,
	}, null, 2) + '\n');
	fs.writeFileSync(path.join(dir, 'log.txt'), logs.join('\n') + '\n');
	fs.writeFileSync(path.join(dir, 'console.log'), logs.join('\n') + '\n');
	fs.writeFileSync(path.join(dir, 'report.md'), [
		'# Web QA Bridge 失败现场包', '',
		`- 失败原因：\`${reason}\``,
		`- 失败检查：${failed.map((c) => `\`${c.name}\``).join('、') || '无'}`,
		'- 产物：`meta.json` / `digest.json` / `log.txt` / `console.log` / `screenshot.png`', '',
		'## 复现命令（仓库根目录执行，需先构建两个 Web 版本）', '',
		'```powershell',
		'node qa/tools/web_bridge_check.mjs',
		'```', '',
	].join('\n'));
	if (shotPage) {
		try { await shotPage.screenshot({ path: path.join(dir, 'screenshot.png') }); } catch { /* 忽略截图失败 */ }
	}
	return dir;
}

try {
	prodServer = await startServer('build/web');
	qaServer = await startServer('build/web-qa');
	browser = await puppeteer.launch({
		executablePath: CHROME,
		headless: true,
		args: ['--no-sandbox', '--disable-setuid-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl', '--autoplay-policy=no-user-gesture-required'],
	});

	// ---- 生产构建：不得存在 Bridge
	const prod = await browser.newPage();
	shotPage = prod;
	await attachLogs(prod, 'prod');
	await prod.setViewport({ width: 960, height: 540 });
	await openGame(prod, prodServer.url, { warmupMs: 5000 });
	const prodBefore = await prod.evaluate(() => typeof window.__TUANZI_QA__);
	await prod.mouse.click(20, 20);
	await prod.keyboard.press('Enter');
	await wait(500);
	await prod.keyboard.press('Enter');
	await wait(2000);
	const prodAfter = await prod.evaluate(() => typeof window.__TUANZI_QA__);
	const prodErrors = errorCount('prod');
	check('生产构建加载后无 __TUANZI_QA__', prodBefore === 'undefined', prodBefore);
	check('生产构建开始游戏后仍无 __TUANZI_QA__', prodAfter === 'undefined', prodAfter);
	check('生产构建控制台错误 = 0', prodErrors === 0, `${prodErrors} 条`);
	await prod.screenshot({ path: path.join(SHOTS, 'prod_started.png') });

	// ---- QA 构建：只读 Bridge 可用
	const qa = await browser.newPage();
	shotPage = qa;
	await attachLogs(qa, 'qa');
	await qa.setViewport({ width: 960, height: 540 });
	await openGame(qa, qaServer.url, { warmupMs: 0 });
	const ready = await waitFor(() => qa.evaluate(() => (window.__TUANZI_QA__ && window.__TUANZI_QA__.isReady()) === true), 20000);
	check('QA 构建挂载 __TUANZI_QA__ 且 isReady()', ready === true);
	if (ready) {
		const api = await qa.evaluate(() => ({
			keys: Object.keys(window.__TUANZI_QA__).sort(),
			frozen: Object.isFrozen(window.__TUANZI_QA__),
		}));
		check('Bridge 仅暴露 3 个只读方法且对象冻结', JSON.stringify(api.keys) === JSON.stringify(['getBuildInfo', 'getState', 'isReady']) && api.frozen === true, JSON.stringify(api));
		const buildInfo = await qa.evaluate(() => window.__TUANZI_QA__.getBuildInfo());
		check('getBuildInfo 返回 QA 构建与版本标识', buildInfo.qaBuild === true && buildInfo.gameVersion === '0.7.0' && buildInfo.rulesetVersion === 'ruleset-p4-1' && buildInfo.contentVersion === 'content-p4-1', JSON.stringify(buildInfo));
		const titleState = await qa.evaluate(() => window.__TUANZI_QA__.getState());
		check('getState 在标题页可读取', titleState.state === 'TITLE' && titleState.runStatus === 'title' && titleState.paused === false, `${titleState.state}/${titleState.runStatus}`);
		await qa.mouse.click(20, 20);
		await qa.keyboard.press('Enter');
		const selecting = await waitFor(() => qa.evaluate(() => {
			const s = window.__TUANZI_QA__.getState();
			return s.state === 'SELECT' ? s : null;
		}), 5000);
		if (!selecting) throw new Error('Enter 后没有进入角色选择');
		await qa.keyboard.press('Enter');
		const playing = await waitFor(() => qa.evaluate(() => {
			const s = window.__TUANZI_QA__.getState();
			return s.state === 'PLAY' && s.tick > 5 ? s : null;
		}), 15000);
		check('真实键盘开始游戏后 getState 报告 PLAY', !!playing, playing ? `state=${playing.state} tick=${playing.tick} seed=${playing.seed}` : '超时');
		if (playing) {
			check('开局状态字段完整', typeof playing.seed === 'number' && playing.character === 'duoduo' && playing.floor === 1 && playing.room && typeof playing.room.type === 'string' && typeof playing.hp === 'number', JSON.stringify({ seed: playing.seed, character: playing.character, floor: playing.floor, room: playing.room }));
		}
		// 暂停：tick 不增长；恢复后继续增长
		await qa.keyboard.press('KeyP');
		const paused = await waitFor(() => qa.evaluate(() => {
			const s = window.__TUANZI_QA__.getState();
			return s.paused === true ? s : null;
		}), 3000);
		check('真实键盘 P 暂停后 paused=true', !!paused, paused ? `tick=${paused.tick}` : '超时');
		if (paused) {
			await wait(700);
			const still = await qa.evaluate(() => window.__TUANZI_QA__.getState());
			check('暂停期间逻辑 tick 不前进', still.paused === true && still.tick === paused.tick, `${paused.tick} -> ${still.tick}`);
			await qa.keyboard.press('KeyP');
			const resumed = await waitFor(() => qa.evaluate((t0) => {
				const s = window.__TUANZI_QA__.getState();
				return s.paused === false && s.tick > t0 ? s : null;
			}, paused.tick), 5000);
			check('恢复后逻辑 tick 继续增长', !!resumed, resumed ? `tick=${paused.tick} -> ${resumed.tick}` : '超时');
		}
		const qaErrors = errorCount('qa');
		check('QA 构建控制台错误 = 0', qaErrors === 0, `${qaErrors} 条`);
		await qa.screenshot({ path: path.join(SHOTS, 'qa_playing.png') });
	}
	if (checks.some((c) => !c.ok)) bundleDir = await writeFailureBundle('bridge-assert');
} catch (e) {
	check('测试脚本未抛异常', false, e && e.message ? e.message : String(e));
	try { if (shotPage) await shotPage.screenshot({ path: path.join(SHOTS, 'error_state.png') }); } catch { /* ignore */ }
} finally {
	try { if (browser) await browser.close(); } catch { /* ignore */ }
	try { if (prodServer) prodServer.proc.kill(); } catch { /* ignore */ }
	try { if (qaServer) qaServer.proc.kill(); } catch { /* ignore */ }
}

const failed = checks.filter((c) => !c.ok);
const report = { schema: 'web-bridge-check-v1', pass: failed.length === 0, checks, logs, generatedAt: new Date().toISOString() };
fs.writeFileSync(path.join(SHOTS, 'bridge_report.json'), JSON.stringify(report, null, 2) + '\n');
if (failed.length > 0) {
	console.log('[failure-bundle]', bundleDir);
	console.log('web bridge check: FAIL');
	process.exitCode = 1;
} else {
	console.log(`web bridge check: PASS (${checks.length}/${checks.length})`);
	process.exitCode = 0;
}
