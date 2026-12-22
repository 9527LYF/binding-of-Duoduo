// P2 运行时测试入口（无头 Godot）：
// node scripts/cli/p2_runtime_tests.mjs [--suite=unit|scene|prop|boss|perf|all] [--seeds=500]
// 运行 res://qa_tests/qa_test_runner.tscn，解析 [qa] PASS/FAIL 行，写 qa/reports/p2/runtime-<suite>.json。
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { ROOT, GAME_DIR, findGodot, ensureGodotMajor, findEngineErrors, buildId } from './common.mjs';

let suite = 'all';
let seeds = '';
for (const a of process.argv.slice(2)) {
	if (a.startsWith('--suite=')) suite = a.slice(8);
	else if (a.startsWith('--seeds=')) seeds = a.slice(8);
}
const outDir = path.join(ROOT, 'qa', 'reports', 'p2');
fs.mkdirSync(outDir, { recursive: true });
const godot = findGodot();
ensureGodotMajor(godot);
const suites = suite === 'all' ? ['unit', 'scene', 'prop', 'boss', 'perf'] : [suite];
let totalPass = 0;
let totalFail = 0;
const reports = [];
for (const name of suites) {
	const args = ['--headless', '--path', GAME_DIR, 'res://qa_tests/qa_test_runner.tscn', '--',
		`--qa-suite=${name}`, `--qa-out=${path.join(outDir, `runtime-${name}-summary.json`)}`];
	if (name === 'prop') {
		args.push(`--qa-prop-out=${path.join(outDir, 'property-seeds.jsonl')}`);
		if (seeds) args.push(`--qa-seeds=${seeds}`);
	}
	const started = Date.now();
	const r = spawnSync(godot, args, { cwd: ROOT, encoding: 'utf8', maxBuffer: 64 * 1024 * 1024, timeout: 600000 });
	const ms = Date.now() - started;
	const stdout = r.stdout || '';
	const stderr = r.stderr || '';
	const engineErrors = findEngineErrors(stderr);
	const passes = stdout.split(/\r?\n/).filter((l) => l.startsWith('[qa] PASS '));
	const fails = stdout.split(/\r?\n/).filter((l) => l.startsWith('[qa] FAIL '));
	let perf = null;
	const perfLine = stdout.split(/\r?\n/).find((l) => l.startsWith('[perf] '));
	if (perfLine) {
		try { perf = JSON.parse(perfLine.slice(7)); } catch { perf = { raw: perfLine }; }
	}
	const ok = r.status === 0 && fails.length === 0 && engineErrors.length === 0;
	const rec = {
		suite: name, ok, exit: r.status, ms, passed: passes.length, failed: fails.length,
		engineErrors, failures: fails, perf, buildId: buildId(),
	};
	if (name === 'perf' && perf) fs.writeFileSync(path.join(outDir, 'logic-perf.json'), JSON.stringify({ ...perf, buildId: rec.buildId, ms }, null, 2));
	reports.push(rec);
	totalPass += passes.length;
	totalFail += fails.length;
	console.log(`${ok ? 'PASS' : 'FAIL'} suite=${name} passed=${passes.length} failed=${fails.length} errors=${engineErrors.length} ms=${ms}`);
	if (name === 'perf' && perf) console.log(`     perf generation100=${perf.generate_100_ms}ms sim600=${perf.sim_600_ms}ms audit50=${perf.audit_50_ms}ms`);
	for (const f of fails.slice(0, 8)) console.log('  ' + f);
	for (const e of engineErrors.slice(0, 4)) console.log('  ENGINE: ' + e.split('\n')[0]);
	if (!ok && name !== 'perf') {
		fs.writeFileSync(path.join(outDir, `runtime-${name}-failure.log`), `exit=${r.status}\n--- stdout ---\n${stdout}\n--- stderr ---\n${stderr}\n`);
	}
}
fs.writeFileSync(path.join(outDir, 'runtime-summary.json'), JSON.stringify({
	generatedAt: new Date().toISOString(), buildId: buildId(), suite, totalPass, totalFail, reports,
}, null, 2));
console.log(`[p2-runtime] passed=${totalPass} failed=${totalFail} suites=${suites.join(',')}`);
process.exit(totalFail === 0 && reports.every((x) => x.ok) ? 0 : 1);
