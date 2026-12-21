// 回放运行器 CLI 包装器：node scripts/cli/replay.mjs qa/replay/example-replay-v1.json [--out=...] [--trace-digest[=FILE]] ...
// 退出码：0 通过；1 摘要/输入不一致或运行失败；2 参数/结构错误；3 回放版本不匹配。
import fs from 'node:fs';
import {
	absFromCwd, appendBundleLog, buildId, ensureGodotMajor, findBundleDir, findEngineErrors, findGodot,
	getOpt, hasFlag, normalizeArgs, parseSeedsForMeta, relToRoot, runGodot, setOpt, usageExit,
	writeWrapperBundle, DEFAULT_FAILURE_DIR,
} from './common.mjs';

const VALUE_OPTS = new Set([
	'replay', 'out', 'snapshots-dir', 'dump-actions', 'failure-dir', 'expect-snapshots', 'build-id', 'cli',
]);
const OPTIONAL_VAL_OPTS = new Set(['trace-digest']);
const PATH_OPTS = ['replay', 'out', 'snapshots-dir', 'dump-actions', 'failure-dir', 'expect-snapshots'];

function usage() {
	usageExit([
		'用法: node scripts/cli/replay.mjs <replay.json> [--out=result.json] [--trace-digest[=FILE]]',
		'       [--snapshots-dir=DIR] [--dump-actions=FILE] [--failure-dir=DIR] [--expect-snapshots=DIR] [--build-id=ID]',
		'       或: node scripts/cli/replay.mjs --replay=replay.json ...',
	]);
}

const rawArgs = process.argv.slice(2);
if (rawArgs.includes('--help') || rawArgs.includes('-h')) usage();
let args = normalizeArgs(rawArgs, VALUE_OPTS, OPTIONAL_VAL_OPTS);
const positional = args.filter((a) => !a.startsWith('--'));
args = args.filter((a) => a.startsWith('--'));
if (!getOpt(args, 'replay') && positional.length > 0) args.push(`--replay=${positional[0]}`);
if (!getOpt(args, 'replay')) usage();
for (const name of PATH_OPTS) {
	const v = getOpt(args, name);
	if (v !== undefined && v !== '') args = setOpt(args, name, absFromCwd(v));
}
const td = getOpt(args, 'trace-digest');
if (td !== undefined && td !== '') args = setOpt(args, 'trace-digest', absFromCwd(td));
if (!hasFlag(args, 'failure-dir')) args = setOpt(args, 'failure-dir', DEFAULT_FAILURE_DIR);
if (!hasFlag(args, 'build-id')) args = setOpt(args, 'build-id', buildId());
args.push('--cli=replay');

const godot = findGodot();
ensureGodotMajor(godot);
const replayPath = getOpt(args, 'replay');
if (!fs.existsSync(replayPath)) {
	process.stderr.write(`[replay] 回放文件不存在: ${replayPath}\n`);
	process.exit(2);
}
const r = runGodot(args, { godot });
const engineErrors = findEngineErrors(r.stderr);
let status = r.status === null ? 1 : r.status;
let bundleDir = findBundleDir(r.stdout);
if (engineErrors.length > 0) {
	status = 1;
	process.stderr.write(`[replay] 检测到 ${engineErrors.length} 条未预期引擎错误:\n`);
	for (const e of engineErrors.slice(0, 5)) process.stderr.write(e.split('\n').map((l) => '  ' + l).join('\n') + '\n');
}
if (status !== 0 && !bundleDir && (status === 1 || engineErrors.length > 0)) {
	bundleDir = writeWrapperBundle({
		mode: 'replay', rawArgs, seed: parseSeedsForMeta(args), stdout: r.stdout, stderr: r.stderr,
		reason: engineErrors.length > 0 ? 'unexpected-engine-error' : 'process-failed',
	});
	status = 1;
} else if (engineErrors.length > 0 && !bundleDir) {
	bundleDir = writeWrapperBundle({
		mode: 'replay', rawArgs, seed: parseSeedsForMeta(args), stdout: r.stdout, stderr: r.stderr,
		reason: 'unexpected-engine-error',
	});
}
if (bundleDir) {
	const hasFailure = engineErrors.length > 0 || status === 1;
	if (hasFailure) {
		appendBundleLog(bundleDir, `\n--- wrapper stderr ---\n${r.stderr || ''}\n--- wrapper stdout tail ---\n${String(r.stdout || '').slice(-8000)}\n`);
		if (engineErrors.length > 0 || !/^\[failure-bundle\]/m.test(r.stdout || '')) {
			process.stderr.write(`[replay] failure bundle: ${relToRoot(bundleDir)}\n`);
		}
	}
}
if (r.stdout) process.stdout.write(r.stdout);
if (r.stderr) process.stderr.write(r.stderr);
if (r.error) process.stderr.write(`[replay] 无法执行 Godot: ${r.error.message}\n`);
if (r.signal) process.stderr.write(`[replay] Godot 被信号终止: ${r.signal}\n`);
process.exit(status);
