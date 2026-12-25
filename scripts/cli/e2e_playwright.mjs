// P2 Playwright 关键路径 E2E（使用 playwright-core + 本机 Chrome，不下载浏览器）：
// 用法: CHROME_PATH=... GODOT_BIN=... node scripts/cli/e2e_playwright.mjs [--repeat=3]
// 前置: 已构建 game/build/web-qa（npm run build:web:qa）。
// 覆盖：换角色+开局、暂停/恢复 tick 冻结、过门、X 测试模式；关键路径默认连续 3 次。
// 失败现场：screenshot.png + console.log + meta.json + trace.zip 写入 qa/reports/p2/e2e-failures/。
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawn, spawnSync } from 'node:child_process';
import { chromium } from 'playwright-core';
import { ROOT, GAME_DIR } from './common.mjs';

const CHROME = (process.env.CHROME_PATH || '').trim();
if (!CHROME || !fs.existsSync(CHROME)) {
	console.error('[e2e] 缺少 CHROME_PATH 或文件不存在');
	process.exit(1);
}
let repeat = 3;
let suite = 'all';
let caseFilter = '';
for (const a of process.argv.slice(2)) {
	if (a.startsWith('--repeat=')) repeat = Math.max(1, Number(a.slice(9)) || 1);
	else if (a.startsWith('--suite=')) suite = a.slice(8);
	else if (a.startsWith('--case=')) caseFilter = a.slice(7);
}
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
async function boot(page, query = '') {
	await page.goto(URL + query, { waitUntil: 'load', timeout: 120000 });
	await page.waitForSelector('canvas', { timeout: 90000 });
	await page.waitForFunction(() => window.__TUANZI_QA__ && window.__TUANZI_QA__.isReady(), null, { timeout: 90000 });
	await wait(3500);
	await page.locator('canvas').click({ position: { x: 20, y: 20 } });
	await wait(350);
}
async function enterCharacterSelect(page) {
	await page.keyboard.press('Enter');
	const st = await waitState(page, (s) => s.state === 'SELECT', 5000);
	await wait(500);
	return st;
}
async function startRunFromMenu(page) {
	await enterCharacterSelect(page);
	await page.keyboard.press('Enter');
	return await waitState(page, (s) => s.state === 'PLAY', 25000);
}

function dailyExpected(ruleset, date) {
	const seedHex = crypto.createHash('sha256').update(`duoduo-daily-v1:${ruleset}:${date}`).digest('hex');
	const charHex = crypto.createHash('sha256').update(`duoduo-daily-v1:character:${ruleset}:${date}`).digest('hex');
	const chars = ['duoduo', 'landou', 'juanjuan'];
	return { seed: parseInt(seedHex.slice(0, 8), 16) & 0x7fffffff, character: chars[parseInt(charHex.slice(0, 2), 16) % chars.length] };
}
const DIR_KEYS = { n: 'KeyW', s: 'KeyS', e: 'KeyD', w: 'KeyA' };
async function pressTimes(page, key, n, ms = 180) {
	for (let i = 0; i < n; i++) {
		await page.keyboard.press(key);
		await wait(ms);
	}
}
const KEY_DIR = { KeyW: 'n', KeyS: 's', KeyA: 'w', KeyD: 'e' };
const doorMemory = new Map();
const navLog = (...a) => { if (process.env.E2E_DEBUG) console.log('[nav]', ...a); };
const DOOR_CELL = (cols, rows, d) => {
	const mc = (cols - 1) / 2, mr = (rows - 1) / 2;
	if (d === 'n') return [mc, 0];
	if (d === 's') return [mc, rows - 1];
	if (d === 'w') return [0, mr];
	return [cols - 1, mr];
};
function bfsPath(grid, cols, rows, from, to) {
	const passable = (c, r) => {
		if (c < 0 || r < 0 || c >= cols || r >= rows) return false;
		const t = grid[c] && grid[c][r];
		return t !== 1 && t !== 2; // 墙 / 岩石
	};
	const q = [from]; const prev = new Map([[from[0] + ',' + from[1], null]]);
	const dirs = [[1, 0], [0, 1], [-1, 0], [0, -1]];
	let head = 0;
	while (head < q.length) {
		const [c, r] = q[head++];
		if (c === to[0] && r === to[1]) break;
		for (const [dc, dr] of dirs) {
			const nc = c + dc, nr = r + dr, k = nc + ',' + nr;
			if (prev.has(k) || !passable(nc, nr)) continue;
			prev.set(k, [c, r]); q.push([nc, nr]);
		}
	}
	if (!prev.has(to[0] + ',' + to[1])) return null;
	const path = []; let cur = to;
	while (cur) { path.push(cur); const p = prev.get(cur[0] + ',' + cur[1]); if (!p) break; cur = p; }
	path.reverse();
	return path;
}
async function keySet(page, want, cur) {
	const all = new Set([...Object.keys(want), ...cur]);
	for (const k of all) {
		if (want[k] && !cur.has(k)) { await page.keyboard.down(k); cur.add(k); }
		else if (!want[k] && cur.has(k)) { await page.keyboard.up(k); cur.delete(k); }
	}
}
async function moveThroughDoor(page, st, visitedKeys = new Set()) {
	const startKey = st.room?.key;
	const doors = Array.isArray(st.room?.doors) ? [...st.room.doors] : [];
	if (!startKey || !doors.length) return null;
	const keys = Object.keys(KEY_DIR);
	const cur = new Set();
	const t0 = Date.now();
	let lastRoom = st;
	try {
		// 轮流尝试各扇门；优先“未在本次探索中访问过”的门。
		for (const d of doors) {
			const doorKey = startKey + '|' + d;
			const known = doorMemory.get(doorKey);
			if (known && visitedKeys.has(known)) continue;
			const grid = lastRoom.room.grid || [];
			navLog('room', startKey, 'type', lastRoom.room.type, 'try door', d, 'visited', [...visitedKeys].join(','));
			const cols = lastRoom.room.cols || 0, rows = lastRoom.room.rows || 0, tile = lastRoom.room.tile || 16;
			const target = DOOR_CELL(cols, rows, d);
			let s = lastRoom;
			let stuckT = 0, lastX = s.player?.x ?? 0, lastY = s.player?.y ?? 0;
			const stepT0 = Date.now();
			while (Date.now() - stepT0 < 3200) {
				const px = s.player?.x ?? 0, py = s.player?.y ?? 0;
				const cc = Math.floor(px / tile), cr = Math.floor(py / tile);
				if (s.room.key !== startKey) {
					navLog('  -> entered', s.room.key, s.room.type, 'enemies', s.enemies);
					doorMemory.set(doorKey, s.room.key);
					return s;
				}
				if (s.state !== 'PLAY') break;
				if (s.room.locked) { await wait(120); s = await bridgeState(page); continue; }
				const path = bfsPath(grid, cols, rows, [cc, cr], target);
				let want = {};
				if (cc === target[0] && cr === target[1]) {
					// 已在门口：持续朝门外推（门格在边界）
					const k = d === 'n' ? 'KeyW' : d === 's' ? 'KeyS' : d === 'w' ? 'KeyA' : 'KeyD';
					want[k] = true;
				} else if (path && path.length > 1) {
					if (process.env.E2E_DEBUG && path.length === 2) navLog('  path', JSON.stringify(path), 'px', px, 'py', py, 'target', JSON.stringify(target));
					const nxt = path[1];
					const tx = (nxt[0] + 0.5) * tile, ty = (nxt[1] + 0.5) * tile;
					if (tx - px > 2.5) want.KeyD = true; else if (tx - px < -2.5) want.KeyA = true;
					if (ty - py > 2.5) want.KeyS = true; else if (ty - py < -2.5) want.KeyW = true;
					if (Object.keys(want).length === 0) {
						// 已到格子中心，下一步按下一格方向
						const key = DIR_KEYS[d];
						want = {};
					}
				} else {
					// 无路：用旧的方向键尝试
					const k = d === 'n' ? 'KeyW' : d === 's' ? 'KeyS' : d === 'w' ? 'KeyA' : 'KeyD';
					want[k] = true;
				}
				if (Math.abs(px - lastX) < 0.2 && Math.abs(py - lastY) < 0.2) stuckT += 90; else stuckT = 0;
				lastX = px; lastY = py;
				if (stuckT > 500) {
					// 卡住：侧向轻推
					const sideK = (d === 'n' || d === 's') ? ['KeyA', 'KeyD'] : ['KeyW', 'KeyS'];
					await keySet(page, want, cur);
					await page.keyboard.down(sideK[Math.floor((Date.now() / 500) % 2)]); await wait(160); await page.keyboard.up(sideK[Math.floor((Date.now() / 500) % 2)]);
					stuckT = 0;
				} else {
					await keySet(page, want, cur);
				}
				await wait(80);
				s = await bridgeState(page);
			}
			await keySet(page, {}, cur);
			await wait(150);
			lastRoom = await bridgeState(page);
			if (lastRoom.room?.key !== startKey) return lastRoom;
			if (Date.now() - t0 > 9000) { navLog('  timeout room', startKey, 't0 over'); break; }
		}
	} finally {
		await keySet(page, {}, cur);
	}
	return null;
}
async function reachEnemyRoom(page) {
	let st = await bridgeState(page);
	const visited = new Set();
	if (st.room?.key) visited.add(st.room.key);
	for (let i = 0; i < 24; i++) {
		if (st.state !== 'PLAY') break;
		if (st.enemies > 0) return st;
		const next = await moveThroughDoor(page, st, visited);
		if (!next) break;
		await wait(350);
		st = await bridgeState(page);
		if (st.room?.key) visited.add(st.room.key);
	}
	throw new Error(`无法走到有敌人的房间: state=${st.state} room=${JSON.stringify(st.room)} enemies=${st.enemies}`);
}
async function waitForDeath(page, timeout = 120000) {
	return await waitState(page, (s) => s.state === 'DEATH', timeout);
}
async function returnToTitle(page) {
	for (let i = 0; i < 4; i++) {
		const s = await bridgeState(page);
		if (s.state === 'TITLE') return;
		if (s.state === 'PAUSE') {
			await page.keyboard.press('KeyQ');
			await wait(450);
		} else if (s.state === 'PLAY' || s.state === 'FLOOR') {
			await page.keyboard.press('Escape');
			await wait(300);
			if ((await bridgeState(page)).paused) {
				await page.keyboard.press('KeyQ');
				await wait(450);
			}
		} else {
			await wait(300);
		}
	}
	await waitState(page, (s) => s.state === 'TITLE', 5000);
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
	await enterCharacterSelect(page);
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
	const st0 = await startRunFromMenu(page);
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

// P3-D 专项 E2E-09～13
async function caseP3DailyHistory(page) {
	await boot(page, '?qaDate=2026-12-23');
	const build = await page.evaluate(() => window.__TUANZI_QA__.getBuildInfo());
	const exp = dailyExpected(build.rulesetVersion, '2026-12-23');
	await page.keyboard.press('3');
	await waitState(page, (s) => s.title?.dailyDate === '2026-12-23', 5000);
	let st = await startRunFromMenu(page);
	if (st.seed !== exp.seed || st.character !== exp.character) {
		throw new Error(`每日配置不符 seed=${st.seed}/${exp.seed} character=${st.character}/${exp.character}`);
	}
	await reachEnemyRoom(page);
	await waitForDeath(page);
	await wait(1500);
	let meta = (await bridgeState(page)).meta;
	if (meta.historyCount < 1 || meta.lastHistory.mode !== 'daily') {
		throw new Error(`每日死亡后历史未写入 ${JSON.stringify(meta.lastHistory)} count=${meta.historyCount}`);
	}
	await boot(page);
	meta = (await bridgeState(page)).meta;
	if (meta.historyCount < 1) throw new Error('刷新后每日历史丢失');
	await boot(page, '?qaDate=2026-12-24');
	const exp2 = dailyExpected(build.rulesetVersion, '2026-12-24');
	await page.keyboard.press('3');
	await waitState(page, (s) => s.title?.dailyDate === '2026-12-24', 5000);
	st = await startRunFromMenu(page);
	if (st.seed !== exp2.seed || st.character !== exp2.character) {
		throw new Error(`切换日期后每日配置不符 seed=${st.seed}/${exp2.seed}`);
	}
}

async function caseP3SeedCode(page) {
	await boot(page);
	await page.keyboard.press('5');
	await waitState(page, (s) => s.title?.textMode === true, 5000);
	await pressTimes(page, 'Backspace', 12, 25);
	await page.keyboard.type('DD-0000-01AB');
	await wait(200);
	await page.keyboard.press('Enter');
	await waitState(page, (s) => s.state === 'TITLE' && s.title?.textMode === false && s.title?.seedOverride === 42, 5000);
	await wait(500);
	let st = await startRunFromMenu(page);
	if (st.seed !== 42) throw new Error(`合法种子码应进入 seed=42，实际 ${st.seed}`);
	await boot(page);
	await page.keyboard.press('5');
	await waitState(page, (s) => s.title?.textMode === true, 5000);
	await pressTimes(page, 'Backspace', 12, 25);
	await page.keyboard.type('DD-0000-0001');
	await wait(200);
	await page.keyboard.press('Enter');
	st = await waitState(page, (s) => s.state === 'TITLE' && !!s.title?.seedError, 5000);
	if (st.state !== 'TITLE' || !st.title.seedError) throw new Error('非法种子码没有原地报错');
	await page.keyboard.press('Escape');
	await waitState(page, (s) => s.title?.textMode === false && s.title?.seedError === '', 5000);
}

async function caseP3ContractsChallenges(page) {
	await boot(page);
	await pressTimes(page, '1', 6, 180);
	let st = await bridgeState(page);
	if (JSON.stringify(st.title.contracts) !== JSON.stringify(['CT-01', 'CT-02'])) {
		throw new Error(`契约选择异常 ${JSON.stringify(st.title.contracts)}`);
	}
	if (st.title.contractPoints !== 3) throw new Error(`契约点应为 3，实际 ${st.title.contractPoints}`);
	st = await startRunFromMenu(page);
	if (JSON.stringify(st.contracts) !== JSON.stringify(['CT-01', 'CT-02'])) {
		throw new Error(`开局契约不符 ${JSON.stringify(st.contracts)}`);
	}
	await returnToTitle(page);
	const chs = ['barehand', 'glasscannon', 'chainreaction', 'notrade', 'timed', 'eliterush'];
	const seeds = [20261222, 20261223, 20261224, 20261225, 20261226, 20261227];
	for (let i = 0; i < chs.length; i++) {
		await page.keyboard.press('2');
		await wait(200);
		st = await bridgeState(page);
		if (st.title.challenge !== chs[i]) throw new Error(`挑战入口异常 ${i}:${st.title.challenge}`);
		st = await startRunFromMenu(page);
		if (st.challenge !== chs[i] || st.seed !== seeds[i] || st.character !== 'duoduo') {
			throw new Error(`挑战配置不符 ${chs[i]}: challenge=${st.challenge} seed=${st.seed} character=${st.character}`);
		}
		await returnToTitle(page);
	}
}

async function caseP3MetaPersistence(page) {
	await boot(page);
	await pressTimes(page, '2', 2, 180);
	let st = await bridgeState(page);
	if (st.title.challenge !== 'glasscannon') throw new Error(`未选到玻璃大炮: ${st.title.challenge}`);
	st = await startRunFromMenu(page);
	for (let run = 0; run < 3; run++) {
		if (run > 0) {
			await page.keyboard.press('Enter');
			st = await waitState(page, (s) => s.state === 'PLAY', 25000);
		}
		await reachEnemyRoom(page);
		await waitForDeath(page);
		await wait(1000);
	}
	await wait(1500);
	let state = await bridgeState(page);
	let meta = state.meta;
	if (meta.runs < 3 || meta.historyCount < 3 || !meta.unlockedItems.includes('lullaby')) {
		throw new Error(`三次死亡后档案/解锁不符 runs=${meta.runs} history=${meta.historyCount} unlock=${meta.unlockedItems.includes('lullaby')}`);
	}
	if (!(meta.discoveredRooms.length > 0 && meta.discoveredEnemies.length > 0)) {
		throw new Error('档案没有记录发现项');
	}
	await boot(page);
	state = await bridgeState(page);
	if (state.meta.historyCount < 3) throw new Error(`刷新后档案/历史丢失 count=${state.meta.historyCount} runs=${state.meta.runs}`);
	await page.keyboard.press('4');
	state = await waitState(page, (s) => s.title?.archiveOpen === true, 5000);
	const before = state.meta.historyCount;
	await page.keyboard.press('KeyC');
	state = await waitState(page, (s) => s.title?.clearHistoryConfirm === true, 5000);
	await wait(300);
	await page.keyboard.press('Escape');
	state = await waitState(page, (s) => s.title?.clearHistoryConfirm === false, 5000);
	if (state.meta.historyCount !== before) throw new Error('取消清空仍改变了历史');
	await wait(300);
	await page.keyboard.press('KeyC');
	await waitState(page, (s) => s.title?.clearHistoryConfirm === true, 5000);
	await page.keyboard.press('Enter');
	state = await waitState(page, (s) => s.title?.clearHistoryConfirm === false && s.meta?.historyCount === 0, 5000);
	if (state.meta.historyCount !== 0) throw new Error('二次确认清空历史失败');
}

async function caseP3HudReadability(page) {
	await boot(page);
	await page.keyboard.press('KeyX');
	let st = await waitState(page, (s) => s.state === 'PLAY', 25000);
	for (const k of ['redHpHalf', 'soulHpHalf', 'coins', 'bombs', 'keys', 'floor', 'seed', 'setProgress']) {
		if (!(k in st)) throw new Error(`HUD Bridge 缺字段 ${k}`);
	}
	if (!Array.isArray(st.setProgress) || st.setProgress.length !== 5) throw new Error('setProgress 不是 5 套装进度');
	if (typeof st.seed !== 'number') throw new Error('seed 不可见/不是数字');
	await page.keyboard.press('KeyP');
	st = await waitState(page, (s) => s.paused === true, 5000);
	if (st.state !== 'PAUSE') throw new Error(`暂停页状态异常 ${st.state}`);
	await page.keyboard.press('KeyP');
	await waitState(page, (s) => s.paused === false, 5000);
}

async function caseP4MouseUi(page) {
	await boot(page);
	// 主菜单：点击“4 档案”
	await page.mouse.click(480, 308);
	let st = await waitState(page, (s) => s.title?.archiveOpen === true, 5000);
	if (st.title.archivePage !== 0) throw new Error(`档案初始页签异常 ${st.title.archivePage}`);
	// 点击“道具图鉴”页签
	await page.mouse.click(480, 81);
	st = await waitState(page, (s) => s.title?.archivePage === 1, 5000);
	// 点击第 5 个道具格（slot 4 中心）
	const cell4 = { x: 116 + 160 + 78, y: 108 + 36 + 17 };
	await page.mouse.click(cell4.x, cell4.y);
	st = await waitState(page, (s) => s.title?.archiveSelected === 4, 5000);
	// 下一页
	await page.mouse.click(459, 417);
	st = await waitState(page, (s) => s.title?.archiveListPage === 1, 5000);
	if (st.title.archiveSelected !== 24) throw new Error(`翻页后选中项异常 ${st.title.archiveSelected}`);
	// 切到“敌人与结局”并选择第 8 个敌人，再关闭
	await page.mouse.click(670, 81);
	st = await waitState(page, (s) => s.title?.archivePage === 2, 5000);
	const e7 = { x: 116 + 242 + 118, y: 108 + 3 * 32 + 15 };
	await page.mouse.click(e7.x, e7.y);
	st = await waitState(page, (s) => s.title?.archiveSelected === 7, 5000);
	await page.mouse.click(805, 46);
	await waitState(page, (s) => s.title?.archiveOpen === false, 5000);
	// 主菜单：点击“6 设置”，再点“返回”关闭
	await page.mouse.click(480, 350);
	st = await waitState(page, (s) => s.title?.settingsOpen === true, 5000);
	await page.mouse.click(480, 132 + 6 * 38);
	await waitState(page, (s) => s.title?.settingsOpen === false, 5000);
	// 点击“开始游戏” → 选角；点击右箭头切角色；点击中间角色区开始
	await page.mouse.click(480, 203);
	await waitState(page, (s) => s.state === 'SELECT', 5000);
	const before = (await bridgeState(page)).title.selChar;
	await page.mouse.click(920, 245);
	st = await waitState(page, (s) => s.state === 'SELECT' && s.title?.selChar !== before, 5000);
	await page.mouse.click(480, 240);
	st = await waitState(page, (s) => s.state === 'PLAY', 25000);
	if (!st.character) throw new Error('鼠标开始游戏后角色为空');
}

for (const c of [
	{ name: 'start_and_character_switch', fn: caseStartSwitch, group: 'critical' },
	{ name: 'pause_resume_tick_freeze', fn: casePauseResume, group: 'critical' },
	{ name: 'door_transition', fn: caseDoor, group: 'critical' },
	{ name: 'test_mode_shoot_move', fn: caseTestMode, group: 'critical' },
	{ name: 'p3d_daily_history', fn: caseP3DailyHistory, group: 'p3d' },
	{ name: 'p3d_seed_code', fn: caseP3SeedCode, group: 'p3d' },
	{ name: 'p3d_contracts_challenges', fn: caseP3ContractsChallenges, group: 'p3d' },
	{ name: 'p3d_meta_persistence', fn: caseP3MetaPersistence, group: 'p3d' },
	{ name: 'p3d_hud_readability', fn: caseP3HudReadability, group: 'p3d' },
	{ name: 'p4_mouse_ui', fn: caseP4MouseUi, group: 'p3d' },
]) {
	if (suite !== 'all' && suite !== c.group) continue;
	if (caseFilter && c.name !== caseFilter) continue;
	const caseRepeat = c.group === 'p3d' ? 1 : repeat;
	if (caseRepeat > 1) console.log(`--- case ${c.name} x${caseRepeat} ---`);
	await runCase(c.name, c.fn, { repeat: caseRepeat });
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
		const st = await startRunFromMenu(page);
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
	url: URL, suite, repeat, passed, failed, ok, failureProbe, results,
}, null, 2));
console.log(`[e2e] ${ok ? 'PASS' : 'FAIL'} critical=${passed}/${critical.length} repeat=${repeat} failureProbe=${failureProbe.ok}`);
await browser.close();
server.kill();
process.exit(ok ? 0 : 1);
