// 无头仿真 CLI 包装器：node scripts/cli/sim.mjs --sim --seeds=1-10 --character=rotate --bot=greedy ...
// 负责：解析路径、调用 Godot 4.7.2 无头主场景、扫描 stderr 的未预期引擎错误、失败时兜底写失败包。
import path from 'node:path';
import {
	absFromCwd, appendBundleLog, buildId, ensureGodotMajor, findBundleDir, findEngineErrors, findGodot,
	getOpt, hasFlag, normalizeArgs, parseSeedsForMeta, relToRoot, runGodot, setOpt, usageExit,
	writeWrapperBundle, DEFAULT_FAILURE_DIR,
} from './common.mjs';

const VALUE_OPTS = new Set([
	'seed', 'seeds', 'character', 'contracts', 'challenge', 'daily', 'seed-code', 'unlock-profile', 'bot', 'bots', 'max-ticks', 'repeat',
	'record-dir', 'failure-dir', 'out', 'events', 'expect-digest', 'presentation-churn', 'dump-actions',
	'snapshots-dir', 'build-id', 'audit', 'cli',
]);
const OPTIONAL_VAL_OPTS = new Set(['trace-digest']);
const PATH_OPTS = ['record-dir', 'failure-dir', 'out', 'events', 'dump-actions', 'snapshots-dir'];
const TRACE_OPTS = ['snapshots-dir'];

function usage() {
	usageExit([
		'用法: node scripts/cli/sim.mjs --seeds=a-b,c --character=rotate|duoduo|landou|juanjuan --bot=none|scripted|greedy|explorer',
		'       [--max-ticks=N] [--repeat=N] [--out=results.jsonl] [--record-dir=DIR] [--trace-digest[=FILE|DIR]]',
		'       [--events=events.jsonl] [--failure-dir=DIR] [--fail-fast] [--quiet] [--unlock-profile=none|fixture]',
		'       [--contracts=CT-01,CT-02] [--challenge=<id>] [--daily=YYYY-MM-DD|today] [--seed-code=DD-XXXX-XXXX]',
		'       [--expect-digest=HEX] [--presentation-churn=N] [--dump-actions=FILE|DIR] [--snapshots-dir=DIR]',
		'       [--audit=generation] [--build-id=ID]',
	]);
}

let rawArgs = process.argv.slice(2);
if (rawArgs.includes('--help') || rawArgs.includes('-h')) usage();
let args = normalizeArgs(rawArgs, VALUE_OPTS, OPTIONAL_VAL_OPTS);
if (!args.some((a) => a === '--sim' || a.startsWith('--seeds=') || a.startsWith('--seed=') || a.startsWith('--audit=') || a.startsWith('--cli=') || a.startsWith('--challenge=') || a.startsWith('--daily=') || a.startsWith('--seed-code='))) {
	usage();
}
for (const name of PATH_OPTS) {
	const v = getOpt(args, name);
	if (v !== undefined) args = setOpt(args, name, absFromCwd(v));
}
const td = getOpt(args, 'trace-digest');
if (td !== undefined && td !== '') {
	// 带值的 --trace-digest 可能是单文件 .jsonl 或目录，统一解析成绝对路径
	args = setOpt(args, 'trace-digest', absFromCwd(td));
}
for (const name of TRACE_OPTS) {
	const v = getOpt(args, name);
	if (v !== undefined) args = setOpt(args, name, absFromCwd(v));
}
if (!hasFlag(args, 'failure-dir')) args = setOpt(args, 'failure-dir', DEFAULT_FAILURE_DIR);
if (!hasFlag(args, 'build-id')) args = setOpt(args, 'build-id', buildId());

const godot = findGodot();
ensureGodotMajor(godot);
const r = runGodot(args, { godot });
const engineErrors = findEngineErrors(r.stderr);
const quiet = hasFlag(args, 'quiet');
let status = r.status === null ? 1 : r.status;

let bundleDir = findBundleDir(r.stdout);
if (engineErrors.length > 0) {
	status = 1;
	if (!quiet) {
		process.stderr.write(`[sim] 检测到 ${engineErrors.length} 条未预期引擎错误:\n`);
		for (const e of engineErrors.slice(0, 5)) process.stderr.write(e.split('\n').map((l) => '  ' + l).join('\n') + '\n');
	}
}
if (status !== 0 && !bundleDir && status === 1) {
	bundleDir = writeWrapperBundle({
		mode: 'sim', rawArgs, seed: parseSeedsForMeta(args), stdout: r.stdout, stderr: r.stderr,
		reason: engineErrors.length > 0 ? 'unexpected-engine-error' : 'process-failed',
	});
	status = 1;
} else if (engineErrors.length > 0 && !bundleDir) {
	bundleDir = writeWrapperBundle({
		mode: 'sim', rawArgs, seed: parseSeedsForMeta(args), stdout: r.stdout, stderr: r.stderr,
		reason: 'unexpected-engine-error',
	});
}
if (bundleDir) {
	const extra = `\n--- wrapper stderr ---\n${r.stderr || ''}\n--- wrapper stdout tail ---\n${String(r.stdout || '').slice(-8000)}\n`;
	if (engineErrors.length > 0) appendBundleLog(bundleDir, extra);
	if (!quiet) process.stderr.write(`[sim] failure bundle: ${relToRoot(bundleDir)}\n`);
}
if (r.stdout) process.stdout.write(r.stdout);
if (r.stderr) process.stderr.write(r.stderr);
if (r.error) process.stderr.write(`[sim] 无法执行 Godot: ${r.error.message}\n`);
if (r.signal) process.stderr.write(`[sim] Godot 被信号终止: ${r.signal}\n`);
process.exit(status);
