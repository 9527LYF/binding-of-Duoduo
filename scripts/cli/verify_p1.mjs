// P1 验收汇总脚本（本地实测，不是 CI）：按 docs/determinism.md 的口径逐项运行并输出真实结果。
// 用法: node scripts/cli/verify_p1.mjs [--skip-heavy] [--skip-trace] [--skip-web]
// 前置: 设置 GODOT_BIN（Godot 4.7.2）；--web 需要 CHROME_PATH 且已构建 Web 与 WebQA。
// 产物全部落在 gitignore 的 qa/reports/p1/ 下。
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync, spawn } from 'node:child_process';
import { ROOT, GAME_DIR, DEFAULT_FAILURE_DIR, buildId, ensureGodotMajor, findGodot, runGodot, findEngineErrors } from './common.mjs';

const argv = process.argv.slice(2);
const skipHeavy = argv.includes('--skip-heavy');
const skipTrace = argv.includes('--skip-trace');
const skipWeb = argv.includes('--skip-web');
const here = path.join(ROOT, 'qa', 'reports', 'p1');
fs.rmSync(here, { recursive: true, force: true });
fs.mkdirSync(here, { recursive: true });
const NODE = process.execPath;
const SIM = path.join(ROOT, 'scripts', 'cli', 'sim.mjs');
const REPLAY = path.join(ROOT, 'scripts', 'cli', 'replay.mjs');
const TRACE_DIFF = path.join(ROOT, 'scripts', 'cli', 'trace_diff.mjs');

const checks = [];
function addCheck(id, ok, detail) {
	checks.push({ id, ok: !!ok, detail: String(detail) });
	console.log(`${ok ? 'PASS' : 'FAIL'} ${id}  ${detail}`);
}

function run(label, args, opts = {}) {
	const started = Date.now();
	const r = spawnSync(NODE, args, {
		cwd: ROOT, encoding: 'utf8', maxBuffer: 128 * 1024 * 1024, timeout: opts.timeout || 600000, env: process.env,
	});
	const item = { label, cmd: `node ${args.map((a) => (/[\s"]/.test(a) ? JSON.stringify(a) : a)).join(' ')}`, status: r.status, signal: r.signal, error: r.error ? String(r.error) : '', stdout: r.stdout || '', stderr: r.stderr || '', ms: Date.now() - started };
	if (opts.log !== false) fs.writeFileSync(path.join(here, `${label}.log`), `${item.cmd}\nexit=${item.status} ms=${item.ms}\n--- stdout ---\n${item.stdout}\n--- stderr ---\n${item.stderr}\n`);
	return item;
}

function readJsonl(file) {
	return fs.readFileSync(file, 'utf8').split(/\r?\n/).filter((l) => l.trim()).map((l) => JSON.parse(l));
}
function dirsIn(dir) {
	if (!fs.existsSync(dir)) return [];
	return fs.readdirSync(dir, { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name);
}
function deepEqual(a, b) {
	return JSON.stringify(a) === JSON.stringify(b);
}

function checkGodot() {
	const godot = findGodot();
	ensureGodotMajor(godot);
	return godot;
}

async function main() {
	const godot = checkGodot();
	console.log(`[verify_p1] godot=${godot} buildId=${buildId()}`);

	// A. 同种子 + 同脚本连续 3 次（ScriptedBot）与 表现流隔离
	{
		const out = path.join(here, 'scripted-repeat.jsonl');
		const r = run('scripted-repeat', [SIM, '--seed=20261222', '--character=duoduo', '--bot=scripted', '--max-ticks=600', '--repeat=3', `--out=${out}`, '--quiet']);
		const rows = fs.existsSync(out) ? readJsonl(out) : [];
		const sameFinal = rows.length === 3 && new Set(rows.map((x) => x.finalDigest)).size === 1;
		const sameInit = rows.length === 3 && new Set(rows.map((x) => x.initialDigest)).size === 1;
		addCheck('P1-DET-01 同种子+同脚本连续 3 次摘要一致', r.status === 0 && sameInit && sameFinal, `runs=${rows.length} initial相同=${sameInit} final相同=${sameFinal} final=${rows[0]?.finalDigest?.slice(0, 16)} ticks=${rows[0]?.ticks}`);
		const out2 = path.join(here, 'scripted-churn.jsonl');
		const r2 = run('scripted-churn', [SIM, '--seed=20261222', '--character=duoduo', '--bot=scripted', '--max-ticks=600', '--presentation-churn=100', `--out=${out2}`, '--quiet']);
		const rows2 = fs.existsSync(out2) ? readJsonl(out2) : [];
		const equal = rows.length > 0 && rows2.length === 1 && rows2[0].finalDigest === rows[0].finalDigest && rows2[0].initialDigest === rows[0].initialDigest;
		addCheck('P1-DET-02 每 tick 额外消耗 100 次 presentation 随机后玩法摘要不变', r.status === 0 && r2.status === 0 && equal, `base=${rows[0]?.finalDigest?.slice(0, 16)} churn=${rows2[0]?.finalDigest?.slice(0, 16)}`);
	}
	{
		const out = path.join(here, 'greedy-repeat.jsonl');
		const r = run('greedy-repeat', [SIM, '--seed=42', '--character=duoduo', '--bot=greedy', '--max-ticks=2500', '--repeat=3', `--out=${out}`, '--quiet']);
		const rows = fs.existsSync(out) ? readJsonl(out) : [];
		const sameFinal = rows.length === 3 && new Set(rows.map((x) => x.finalDigest)).size === 1;
		const sameInit = rows.length === 3 && new Set(rows.map((x) => x.initialDigest)).size === 1;
		addCheck('P1-DET-03 GreedyBot 同种子连续 3 次摘要一致', r.status === 0 && sameInit && sameFinal && rows[0].ticks > 120, `runs=${rows.length} final相同=${sameFinal} result=${rows[0]?.result} ticks=${rows[0]?.ticks} final=${rows[0]?.finalDigest?.slice(0, 16)}`);
	}

	// B. 录制 → 回放 3 次 + 逐 tick 动作快照一致 + 通过用例不产生失败包
	let recordedReplay = '';
	{
		const recDir = path.join(here, 'rec');
		const simOut = path.join(here, 'record-sim.jsonl');
		const actionsSim = path.join(here, 'actions-sim.txt');
		const eventsFile = path.join(here, 'events.jsonl');
		const r = run('record-scripted', [SIM, '--seed=777', '--character=landou', '--bot=scripted', '--max-ticks=480', `--out=${simOut}`, `--record-dir=${recDir}`, `--events=${eventsFile}`, `--dump-actions=${actionsSim}`, '--quiet']);
		const recs = fs.existsSync(recDir) ? fs.readdirSync(recDir).filter((f) => f.endsWith('.json')) : [];
		recordedReplay = recs.length ? path.join(recDir, recs[0]) : '';
		const simRow = fs.existsSync(simOut) ? readJsonl(simOut)[0] : null;
		const events = fs.existsSync(eventsFile) ? readJsonl(eventsFile) : [];
		addCheck('P1-CAP-01 sim 录制产出 replay-v1 与事件日志', r.status === 0 && !!recordedReplay && events.length > 0, `replay=${path.basename(recordedReplay)} events=${events.length}`);
		if (recordedReplay && simRow) {
			const cleanFail = path.join(here, 'fail-clean');
			let allOk = true;
			const results = [];
			for (let i = 0; i < 3; i++) {
				const out = path.join(here, `replay-${i}.json`);
				const act = path.join(here, `actions-replay-${i}.txt`);
				const rr = run(`replay-${i}`, [REPLAY, recordedReplay, `--out=${out}`, `--failure-dir=${cleanFail}`, `--dump-actions=${act}`, '--build-id=p1-verify']);
				const res = fs.existsSync(out) ? JSON.parse(fs.readFileSync(out, 'utf8')) : null;
				results.push({ status: rr.status, res });
				const sameActions = fs.existsSync(actionsSim) && fs.existsSync(act) && fs.readFileSync(actionsSim).equals(fs.readFileSync(act));
				if (rr.status !== 0 || !res || !res.ok || res.actual.final.digest !== simRow.finalDigest || res.actual.initialDigest !== simRow.initialDigest || !sameActions) allOk = false;
			}
			const allSameFinal = new Set(results.map((x) => x.res?.actual?.final?.digest)).size === 1;
			addCheck('P1-REPLAY-01 录制的 ScriptedBot 回放 3 次全部通过且摘要一致', allOk && allSameFinal, `3/3 ok=${allOk} final=${simRow.finalDigest.slice(0, 16)}`);
			addCheck('P1-IN-01 SCRIPT 与 REPLAY 逐 tick 动作快照文件完全一致', allOk, `actions-sim.txt ${fs.existsSync(actionsSim) ? fs.statSync(actionsSim).size : 0} bytes`);
			addCheck('P1-FAIL-00 正常通过用例不产生失败包', dirsIn(cleanFail).length === 0, `bundleDirs=${dirsIn(cleanFail).length}`);
		} else {
			addCheck('P1-REPLAY-01 录制的 ScriptedBot 回放 3 次全部通过且摘要一致', false, '没有可回放的录制');
			addCheck('P1-IN-01 SCRIPT 与 REPLAY 逐 tick 动作快照文件完全一致', false, '没有可回放的录制');
		}
	}
	{
		const recDir = path.join(here, 'rec-greedy');
		const simOut = path.join(here, 'record-greedy.jsonl');
		const r = run('record-greedy', [SIM, '--seed=42', '--character=duoduo', '--bot=greedy', '--max-ticks=2500', `--out=${simOut}`, `--record-dir=${recDir}`, '--quiet']);
		const recs = fs.existsSync(recDir) ? fs.readdirSync(recDir).filter((f) => f.endsWith('.json')) : [];
		const rp = recs.length ? path.join(recDir, recs[0]) : '';
		if (rp) {
			const out = path.join(here, 'replay-greedy.json');
			const rr = run('replay-greedy', [REPLAY, rp, `--out=${out}`, `--failure-dir=${path.join(here, 'fail-clean')}`, '--build-id=p1-verify']);
			const res = fs.existsSync(out) ? JSON.parse(fs.readFileSync(out, 'utf8')) : null;
			addCheck('P1-REPLAY-02 录制 GreedyBot 回放通过（bot 流不进摘要）', r.status === 0 && rr.status === 0 && !!res && res.ok, `status=${rr.status} final=${res?.actual?.final?.digest?.slice(0, 16)} result=${res?.actual?.final?.result}`);
		} else {
			addCheck('P1-REPLAY-02 录制 GreedyBot 回放通过（bot 流不进摘要）', false, '没有录制文件');
		}
	}

	// C. 变异回放：改种子 / 改 1 个输入事件 / 版本不匹配；失败包字段与复现命令
	if (recordedReplay) {
		const base = JSON.parse(fs.readFileSync(recordedReplay, 'utf8'));
		const failDir = path.join(here, 'failures');
		const mutSeed = path.join(here, 'mut-seed.json');
		const mutInput = path.join(here, 'mut-input.json');
		const mutVer = path.join(here, 'mut-version.json');
		const m1 = JSON.parse(JSON.stringify(base)); m1.seed += 1;
		fs.writeFileSync(mutSeed, JSON.stringify(m1, null, 2) + '\n', 'utf8');
		const m2 = JSON.parse(JSON.stringify(base)); m2.inputs[0].pressed = !m2.inputs[0].pressed;
		fs.writeFileSync(mutInput, JSON.stringify(m2, null, 2) + '\n', 'utf8');
		const m3 = JSON.parse(JSON.stringify(base)); m3.rulesetVersion = 'ruleset-old';
		fs.writeFileSync(mutVer, JSON.stringify(m3, null, 2) + '\n', 'utf8');
		// seed 变异
		const rSeedOut = path.join(here, 'res-mut-seed.json');
		const rSeed = run('mut-seed', [REPLAY, mutSeed, `--out=${rSeedOut}`, `--failure-dir=${failDir}`, '--build-id=p1-verify']);
		const resSeed = fs.existsSync(rSeedOut) ? JSON.parse(fs.readFileSync(rSeedOut, 'utf8')) : null;
		const bundlesAfterSeed = dirsIn(failDir);
		const b1 = bundlesAfterSeed.length ? path.join(failDir, bundlesAfterSeed[0]) : '';
		const reqFiles = ['meta.json', 'replay.json', 'snapshot.json', 'digest.json', 'log.txt', 'report.md'];
		const filesOk = !!b1 && reqFiles.every((f) => fs.existsSync(path.join(b1, f)) && fs.statSync(path.join(b1, f)).size > 0);
		addCheck('P1-MUT-01 改种子后回放被检测（退出码 1 + 首错 tick 0）', rSeed.status === 1 && !!resSeed && resSeed.ok === false && !!resSeed.firstMismatch && resSeed.firstMismatch.tick === 0, `exit=${rSeed.status} kind=${resSeed?.firstMismatch?.kind} tick=${resSeed?.firstMismatch?.tick}`);
		addCheck('P1-FAIL-01 失败自动生成现场包且六类文件齐全非空', filesOk, `dir=${b1 ? path.basename(b1) : '无'} files=${filesOk ? reqFiles.length : 0}/6`);
		let reproOk = false, reproDetail = '未执行';
		if (filesOk) {
			const report = fs.readFileSync(path.join(b1, 'report.md'), 'utf8');
			const m = /node scripts\/cli\/replay\.mjs (\S+)/.exec(report);
			if (m) {
				const target = m[1];
				const exists = path.isAbsolute(target) ? fs.existsSync(target) : fs.existsSync(path.join(ROOT, target));
				const rr = run('repro-from-report', [REPLAY, path.isAbsolute(target) ? target : path.join(ROOT, target), `--out=${path.join(here, 'repro-result.json')}`, '--build-id=p1-verify']);
				const reproRes = fs.existsSync(path.join(here, 'repro-result.json')) ? JSON.parse(fs.readFileSync(path.join(here, 'repro-result.json'), 'utf8')) : null;
				reproOk = exists && rr.status === 1 && !!reproRes && reproRes.ok === false && reproRes.firstMismatch?.kind === resSeed?.firstMismatch?.kind;
				reproDetail = `target=${target} exists=${exists} exit=${rr.status} kind=${reproRes?.firstMismatch?.kind}`;
			}
		}
		addCheck('P1-FAIL-02 失败包 report.md 的一行命令可复现同一失败', reproOk, reproDetail);
		const bundlesBeforeInput = dirsIn(failDir).length;
		const rInOut = path.join(here, 'res-mut-input.json');
		const rIn = run('mut-input', [REPLAY, mutInput, `--out=${rInOut}`, `--failure-dir=${failDir}`, '--build-id=p1-verify']);
		const resIn = fs.existsSync(rInOut) ? JSON.parse(fs.readFileSync(rInOut, 'utf8')) : null;
		addCheck('P1-MUT-02 改 1 个输入事件后回放被检测并定位首个受影响检查点', rIn.status === 1 && !!resIn && resIn.ok === false && resIn.firstMismatch && resIn.firstMismatch.tick > 0 && ['checkpoint_digest', 'final_digest', 'input_trace'].includes(resIn.firstMismatch.kind), `exit=${rIn.status} kind=${resIn?.firstMismatch?.kind} tick=${resIn?.firstMismatch?.tick} interval=${JSON.stringify(resIn?.firstMismatch?.interval)}`);
		const bundlesBeforeVer = dirsIn(failDir).length;
		const rVer = run('mut-version', [REPLAY, mutVer, `--out=${path.join(here, 'res-mut-version.json')}`, `--failure-dir=${failDir}`, '--build-id=p1-verify']);
		addCheck('P1-MUT-03 版本不匹配回放被明确拒绝（退出码 3，不产生虚假摘要不一致）', rVer.status === 3 && /rulesetVersion/.test(rVer.stderr) && dirsIn(failDir).length === bundlesBeforeVer, `exit=${rVer.status} bundles=${dirsIn(failDir).length} (before=${bundlesBeforeVer}, seed=${bundlesBeforeInput})`);
	}

	// D. trace-digest + 字段级 diff（用变异回放模拟“两次运行”，验证定位工具本身）
	if (!skipTrace && recordedReplay) {
		const traceA = path.join(here, 'trace-a.jsonl');
		const traceB = path.join(here, 'trace-b.jsonl');
		const snapsA = path.join(here, 'snaps-a');
		const snapsB = path.join(here, 'snaps-b');
		const cleanFail = path.join(here, 'fail-clean');
		const rA = run('trace-a', [REPLAY, recordedReplay, `--out=${path.join(here, 'trace-a-result.json')}`, `--failure-dir=${cleanFail}`, `--trace-digest=${traceA}`, `--snapshots-dir=${snapsA}`, '--build-id=p1-verify', '--quiet'], { timeout: 900000 });
		const rB = run('trace-b', [REPLAY, path.join(here, 'mut-input.json'), `--out=${path.join(here, 'trace-b-result.json')}`, `--failure-dir=${cleanFail}`, `--trace-digest=${traceB}`, `--snapshots-dir=${snapsB}`, '--build-id=p1-verify'], { timeout: 900000 });
		const td = run('trace-diff', [TRACE_DIFF, traceA, traceB, snapsA, snapsB, '--max=8']);
		const firstTick = /firstDiffTick=(\d+)/.exec(td.stdout);
		const fieldLines = td.stdout.split(/\r?\n/).filter((l) => /^\s+- .+: A=/.test(l));
		addCheck('P1-TRACE-01 trace-digest 定位首个差异 tick 并输出字段级 diff', fs.existsSync(traceA) && fs.existsSync(traceB) && td.status === 1 && !!firstTick && fieldLines.length >= 1, `diffExit=${td.status} firstDiffTick=${firstTick?.[1]} fieldDiffs=${fieldLines.length}${fieldLines[0] ? ' e.g. ' + fieldLines[0].trim() : ''}`);
		fs.writeFileSync(path.join(here, 'trace-diff.txt'), td.stdout + '\n' + td.stderr);
	}

	// E. 无头单进程 200 局（none/greedy 混合、角色轮换）+ 每局初始快照对照独立新进程
	if (!skipHeavy) {
		const seeds = [];
		for (let s = 1000; s < 1200; s++) seeds.push(s);
		const out200 = path.join(here, 'sim-200.jsonl');
		const fail200 = path.join(here, 'fail-200');
		const cmd = `--seeds=1000-1199`;
		const r200 = run('sim-200', [SIM, cmd, '--character=rotate', '--bots=none,greedy', '--max-ticks=600', `--out=${out200}`, `--failure-dir=${fail200}`, '--build-id=p1-verify', '--quiet'], { timeout: 1800000 });
		const rows = fs.existsSync(out200) ? readJsonl(out200) : [];
		const botSet = [...new Set(rows.map((x) => x.bot))].sort();
		const noErr = rows.every((x) => x.error === '');
		const everyDigest = rows.every((x) => /^[0-9a-f]{64}$/.test(x.initialDigest) && /^[0-9a-f]{64}$/.test(x.finalDigest));
		const counts = {};
		for (const x of rows) counts[x.result] = (counts[x.result] || 0) + 1;
		addCheck('P1-SIM-01 无头单进程连跑 200 局（none+greedy 混合/角色轮换）无错误', r200.status === 0 && rows.length === 200 && noErr && everyDigest && JSON.stringify(botSet) === JSON.stringify(['greedy', 'none']) && dirsIn(fail200).length === 0, `runs=${rows.length} exit=${r200.status} bots=${botSet.join('+')} results=${JSON.stringify(counts)} peakKills=${Math.max(0, ...rows.map((x) => x.kills))} maxFloor=${Math.max(0, ...rows.map((x) => x.floor))}`);
		// 独立新进程基线（max-ticks=0）：并发池 6
		const freshDir = path.join(here, 'fresh');
		fs.mkdirSync(freshDir, { recursive: true });
		const pool = 12;
		let next = 0;
		const mismatches = [];
		let freshFailures = 0;
		async function worker() {
			for (;;) {
				const idx = next++;
				if (idx >= rows.length) return;
				const row = rows[idx];
				const out = path.join(freshDir, `${row.runIndex}.jsonl`);
				const r = await new Promise((resolve) => {
					const p = spawn(NODE, [SIM, `--seed=${row.seed}`, `--character=${row.character}`, '--bot=none', '--max-ticks=0', `--out=${out}`, '--build-id=p1-verify', '--quiet'], { cwd: ROOT, env: process.env, stdio: 'ignore' });
					p.on('exit', (code) => resolve(code));
					p.on('error', () => resolve(-1));
				});
				if (r !== 0 || !fs.existsSync(out)) { freshFailures++; continue; }
				const fresh = readJsonl(out)[0];
				if (!fresh || fresh.initialDigest !== row.initialDigest) mismatches.push({ seed: row.seed, character: row.character, run: row.initialDigest, fresh: fresh?.initialDigest });
			}
		}
		await Promise.all(Array.from({ length: pool }, () => worker()));
		addCheck('P1-DET-04 200 局每局初始快照 == 独立全新进程同种子/同角色初始快照', rows.length === 200 && freshFailures === 0 && mismatches.length === 0, `compared=${rows.length - freshFailures}/${rows.length} freshFailures=${freshFailures} mismatches=${mismatches.length}`);
		fs.writeFileSync(path.join(here, 'fresh-compare.json'), JSON.stringify({ compared: rows.length, freshFailures, mismatches }, null, 2) + '\n');
	}

	// F. Boss 贴墙回归（击退不得把敌人推进墙内；异常进墙可脱困）
	{
		const r = runGodot(['--cli=boss-wall'], { godot, timeout: 180000 });
		const engineErrors = findEngineErrors(r.stderr);
		const line = (r.stdout.match(/^\[boss-wall\] boss_x=.*$/m) || [''])[0];
		const pass = /boss-wall: PASS/.test(r.stdout) && engineErrors.length === 0;
		addCheck('P1-REG-01 Boss 贴墙：击退不进入实心格且异常进墙可脱困', r.status === 0 && pass, `exit=${r.status} ${line}`);
		fs.writeFileSync(path.join(here, 'boss-wall.log'), `exit=${r.status}\n--- stdout ---\n${r.stdout}\n--- stderr ---\n${r.stderr}\n`);
	}

	// G. Web QA Bridge（可选；需预构建 Web/WebQA 与 CHROME_PATH）
	if (!skipWeb) {
		if (!(process.env.CHROME_PATH || '').trim()) {
			addCheck('P1-WEB-01 Web QA Bridge 验收（生产无 Bridge / QA 构建只读 Bridge + 暂停冻结 tick）', false, '跳过：未设置 CHROME_PATH');
		} else {
			const r = run('web-bridge', [path.join(ROOT, 'qa', 'tools', 'web_bridge_check.mjs')], { timeout: 600000 });
			const pass = /web bridge check: PASS/.test(r.stdout);
			const summary = (r.stdout.match(/web bridge check: [^\r\n]+/) || [''])[0];
			addCheck('P1-WEB-01 Web QA Bridge 验收（生产无 Bridge / QA 构建只读 Bridge + 暂停冻结 tick）', r.status === 0 && pass, `exit=${r.status} ${summary}`);
		}
	}

	const failed = checks.filter((c) => !c.ok);
	const summary = {
		schema: 'verify-p1-v1', generatedAt: new Date().toISOString(), buildId: buildId(), godot,
		passed: checks.length - failed.length, total: checks.length, checks,
	};
	fs.writeFileSync(path.join(here, 'verify-summary.json'), JSON.stringify(summary, null, 2) + '\n');
	console.log(`[verify_p1] ${summary.passed}/${summary.total} 通过；结果目录 ${path.relative(ROOT, here).replace(/\\/g, '/')}`);
	process.exitCode = failed.length ? 1 : 0;
}

main().catch((e) => { console.error(e); process.exit(1); });
