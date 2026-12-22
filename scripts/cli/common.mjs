// CLI 包装器公共函数：查找 Godot、调用无头主场景、扫描未预期引擎错误、写包装层失败包。
// 这些脚本不参与游戏运行，只负责把 Godot 的 stdout/stderr、退出码和失败现场传回调用者。
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
export const GAME_DIR = path.join(ROOT, 'game');
export const DEFAULT_FAILURE_DIR = path.join(ROOT, 'qa', 'reports', 'failures');
export const EXPECTED_GODOT = '4.7.2';

function run(cmd, args, opts = {}) {
	const r = spawnSync(cmd, args, { encoding: 'utf8', maxBuffer: 32 * 1024 * 1024, ...opts });
	return { status: r.status, stdout: r.stdout || '', stderr: r.stderr || '', error: r.error };
}

export function findGodot() {
	const envBin = (process.env.GODOT_BIN || '').trim();
	if (envBin) {
		const p = path.resolve(envBin);
		if (!fs.existsSync(p)) fail(`GODOT_BIN 指向的文件不存在: ${p}`);
		return maybeConsole(p);
	}
	const names = process.platform === 'win32' ? ['godot.exe', 'godot4.exe', 'godot'] : ['godot', 'godot4', 'godot4.7.2'];
	for (const name of names) {
		const probe = run(name, ['--version']);
		if (!probe.error && probe.status === 0 && probe.stdout.trim()) return maybeConsole(name);
	}
	fail('找不到 Godot 可执行文件。请把 Godot 4.7.2 加入 PATH，或设置环境变量 GODOT_BIN 为可执行文件绝对路径（Windows 建议 *_console.exe）。');
}

function maybeConsole(cmd) {
	if (process.platform !== 'win32' || !/\.exe$/i.test(cmd) || /_console\.exe$/i.test(cmd)) return cmd;
	const sibling = cmd.replace(/\.exe$/i, '_console.exe');
	return fs.existsSync(sibling) ? sibling : cmd;
}

export function fail(msg) {
	console.error(msg);
	process.exit(2);
}

export function godotVersion(godot) {
	const r = run(godot, ['--version']);
	if (r.error) fail(`无法执行 Godot: ${r.error.message}`);
	const v = r.stdout.trim().split(/\r?\n/).pop()?.trim() || '';
	if (!v) fail(`Godot --version 无输出（exit=${r.status}）: ${r.stderr.trim()}`);
	return v;
}

export function ensureGodotMajor(godot) {
	const v = godotVersion(godot);
	if (!v.startsWith(EXPECTED_GODOT + '.')) {
		fail(`需要 Godot ${EXPECTED_GODOT} stable，实际为: ${v}。请设置 GODOT_BIN 指向 4.7.2。`);
	}
	return v;
}

export function buildId() {
	const envId = (process.env.P1_BUILD_ID || '').trim();
	if (envId) return envId.replace(/[^A-Za-z0-9_.-]/g, '-');
	const r = run('git', ['rev-parse', '--short', 'HEAD'], { cwd: ROOT });
	const commit = !r.error && r.status === 0 ? r.stdout.trim() : '';
	if (!commit) return 'local';
	const st = run('git', ['status', '--porcelain', '--untracked-files=no'], { cwd: ROOT });
	const dirty = !st.error && st.status === 0 && st.stdout.trim().length > 0;
	return dirty ? `${commit}-dirty` : commit;
}

export function usageExit(lines) {
	console.error(lines.join('\n'));
	process.exit(2);
}

// 把 "--out foo" 规范成 "--out=foo"；可选的 --trace-digest 仅在下一个 token 不是 -- 开头时吞并。
export function normalizeArgs(argv, valueOpts, optionalValueOpts = new Set()) {
	const out = [];
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		if (!a.startsWith('--')) { out.push(a); continue; }
		if (a.includes('=')) { out.push(a); continue; }
		const name = a.slice(2);
		if (valueOpts.has(name)) {
			if (i + 1 >= argv.length) usageExit([`[cli] ${a} 需要一个值`]);
			out.push(`${a}=${argv[++i]}`);
		} else if (optionalValueOpts.has(name)) {
			if (i + 1 < argv.length && !argv[i + 1].startsWith('--')) out.push(`${a}=${argv[++i]}`);
			else out.push(a);
		} else {
			out.push(a);
		}
	}
	return out;
}

export function getOpt(argv, name) {
	const prefix = `--${name}=`;
	for (const a of argv) if (a.startsWith(prefix)) return a.slice(prefix.length);
	return undefined;
}

export function hasFlag(argv, name) {
	return argv.includes(`--${name}`) || argv.some((a) => a.startsWith(`--${name}=`));
}

export function setOpt(argv, name, value) {
	const prefix = `--${name}=`;
	const out = argv.filter((a) => a !== `--${name}` && !a.startsWith(prefix));
	out.push(`${prefix}${value}`);
	return out;
}

export function absFromCwd(p) {
	return path.isAbsolute(p) ? path.normalize(p) : path.resolve(process.cwd(), p);
}

export function relToRoot(p) {
	const rel = path.relative(ROOT, p).replace(/\\/g, '/');
	return rel.startsWith('..') ? p : rel;
}

const CLI_SCENE = 'res://cli/cli_main.tscn';

export function runGodot(userArgs, opts = {}) {
	const godot = opts.godot || findGodot();
	const r = spawnSync(godot, ['--headless', '--path', GAME_DIR, CLI_SCENE, '--', ...userArgs], {
		cwd: opts.cwd || ROOT,
		encoding: 'utf8',
		maxBuffer: opts.maxBuffer || 256 * 1024 * 1024,
		timeout: opts.timeout || 600000,
	});
	return {
		status: r.status,
		signal: r.signal,
		error: r.error,
		stdout: r.stdout || '',
		stderr: r.stderr || '',
	};
}

const ENGINE_ERROR_RE = /^(SCRIPT ERROR:|ERROR:|Parse Error:|USER ERROR:|Failed to load script)/;

export function findEngineErrors(stderr) {
	const lines = String(stderr || '').split(/\r?\n/);
	const hits = [];
	for (let i = 0; i < lines.length; i++) {
		if (ENGINE_ERROR_RE.test(lines[i])) {
			hits.push(lines.slice(i, Math.min(lines.length, i + 4)).join('\n'));
		}
	}
	return hits;
}

export function findBundleDir(stdout) {
	const m = /^\[failure-bundle\]\s+(.+)$/m.exec(String(stdout || ''));
	return m ? m[1].trim() : '';
}

function stamp() {
	const d = new Date();
	const p = (n, w = 2) => String(n).padStart(w, '0');
	return `${d.getUTCFullYear()}${p(d.getUTCMonth() + 1)}${p(d.getUTCDate())}-${p(d.getUTCHours())}${p(d.getUTCMinutes())}${p(d.getUTCSeconds())}-${p(d.getUTCMilliseconds(), 3)}`;
}

function truncateLog(text, max = 64000) {
	if (text.length <= max) return text;
	const head = Math.floor(max / 2);
	return `${text.slice(0, head)}\n...[log truncated: kept head+tail ${max} chars of ${text.length}]...\n${text.slice(text.length - (max - head))}`;
}

// 包装层失败包：Godot 自身未创建失败包（例如引擎级 ERROR/崩溃/超时）时兜底。
export function writeWrapperBundle({ mode, rawArgs, seed = 0, stdout, stderr, reason, existingDir = '' }) {
	if (existingDir && fs.existsSync(existingDir)) {
		appendBundleLog(existingDir, `\n--- wrapper appended stderr (${reason}) ---\n${stderr || ''}\n--- wrapper appended stdout tail ---\n${String(stdout || '').slice(-8000)}\n`);
		return existingDir;
	}
	const base = absFromCwd(getOpt(rawArgs, 'failure-dir') || DEFAULT_FAILURE_DIR);
	const build = buildId();
	const caseId = `${mode}-${String(reason).replace(/[^A-Za-z0-9_.-]+/g, '-')}`;
	const dir = path.join(base, `${caseId}-${seed}-${build}-${stamp()}`);
	fs.mkdirSync(dir, { recursive: true });
	const meta = {
		caseId, seed, buildId: build, mode, failureType: reason,
		command: `node scripts/cli/${mode}.mjs ${rawArgs.map((a) => (/\s/.test(a) ? JSON.stringify(a) : a)).join(' ')}`,
		args: rawArgs, generatedAt: new Date().toISOString(), node: process.version, os: process.platform,
	};
	fs.writeFileSync(path.join(dir, 'meta.json'), JSON.stringify(meta, null, 2) + '\n', 'utf8');
	fs.writeFileSync(path.join(dir, 'log.txt'), truncateLog(`--- stdout ---\n${stdout || ''}\n--- stderr ---\n${stderr || ''}\n`), 'utf8');
	fs.writeFileSync(path.join(dir, 'digest.json'), JSON.stringify({ schemaVersion: 'digest-v5', kind: reason, expected: null, actual: null, mismatches: [], diff: [] }, null, 2) + '\n', 'utf8');
	const replayArg = getOpt(rawArgs, 'replay');
	if (replayArg) {
		const rp = absFromCwd(replayArg);
		if (fs.existsSync(rp)) fs.copyFileSync(rp, path.join(dir, 'replay.json'));
	}
	const report = [
		'# CLI 包装层失败现场包',
		'',
		`- 模式：\`${mode}\``,
		`- 失败原因：\`${reason}\``,
		`- 种子：\`${seed}\``,
		`- 关联文件：\`meta.json\` / \`log.txt\` / \`digest.json\`${replayArg ? ' / `replay.json`' : ''}`,
		'',
		'## 复现命令（仓库根目录执行）',
		'',
		'```powershell',
		meta.command,
		'```',
		'',
	].join('\n');
	fs.writeFileSync(path.join(dir, 'report.md'), report, 'utf8');
	return dir;
}

export function appendBundleLog(dir, text) {
	try {
		const file = path.join(dir, 'log.txt');
		fs.appendFileSync(file, text, 'utf8');
	} catch { /* 忽略追加日志失败 */ }
}

export function parseSeedsForMeta(rawArgs) {
	const s = getOpt(rawArgs, 'seed');
	if (s && /^\d+$/.test(s)) return Number(s);
	const ss = getOpt(rawArgs, 'seeds');
	if (ss) {
		const m = /^(\d+)/.exec(ss);
		if (m) return Number(m[1]);
	}
	return 0;
}

export function printFailureTail(stdout, stderr) {
	if (stdout) process.stdout.write(stdout.endsWith('\n') ? stdout : stdout + '\n');
	if (stderr) process.stderr.write(stderr.endsWith('\n') ? stderr : stderr + '\n');
}
