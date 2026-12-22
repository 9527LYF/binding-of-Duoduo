// 本地 / CI 共用步骤运行器（Node 24）
import fs from 'node:fs';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
export const GAME_DIR = path.join(ROOT, 'game');
const NODE = process.execPath;

export function runStep(name, scriptRel, args = [], opts = {}) {
	const env = { ...process.env, ...(opts.env || {}) };
	const started = Date.now();
	console.log(`\n[ci] >>> ${name}`);
	const r = spawnSync(NODE, [path.join(ROOT, scriptRel), ...args], {
		cwd: ROOT, env, stdio: 'inherit', timeout: opts.timeout || 900000,
	});
	const ms = Date.now() - started;
	const ok = r.status === 0 && !r.error;
	console.log(`[ci] <<< ${name}: ${ok ? 'PASS' : 'FAIL'} (${ms}ms)`);
	return { name, ok, ms, exit: r.status };
}
export function runCmd(name, cmd, args = [], opts = {}) {
	const env = { ...process.env, ...(opts.env || {}) };
	const started = Date.now();
	console.log(`\n[ci] >>> ${name} (${cmd} ${args.join(' ')})`);
	const r = spawnSync(cmd, args, {
		cwd: opts.cwd || ROOT, env, stdio: 'inherit', timeout: opts.timeout || 900000, shell: process.platform === 'win32' && /^npm(\.cmd)?$/.test(cmd),
	});
	const ms = Date.now() - started;
	const ok = r.status === 0 && !r.error;
	console.log(`[ci] <<< ${name}: ${ok ? 'PASS' : 'FAIL'} (${ms}ms)`);
	return { name, ok, ms, exit: r.status };
}
export function startStaticServer(dirRel) {
	return new Promise((resolve, reject) => {
		const proc = spawn(NODE, [path.join(GAME_DIR, 'web', 'serve.mjs'), '0', `--dir=${dirRel}`], {
			cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'],
		});
		let out = '';
		let err = '';
		const timer = setTimeout(() => { proc.kill(); reject(new Error(`static server timeout: ${err}`)); }, 10000);
		proc.stdout.on('data', (d) => {
			out += String(d);
			const m = /http:\/\/localhost:(\d+)\//.exec(out);
			if (m) { clearTimeout(timer); resolve({ proc, url: m[0] }); }
		});
		proc.stderr.on('data', (d) => { err += String(d); });
		proc.on('exit', (code) => { clearTimeout(timer); reject(new Error(`static server exited code=${code}: ${err}`)); });
	});
}
export async function withStaticServer(dirRel, fn) {
	const srv = await startStaticServer(dirRel);
	try {
		await fn(srv.url);
	} finally {
		try { srv.proc.kill(); } catch { /* ignore */ }
	}
}
export function finish(name, results) {
	const outDir = path.join(ROOT, 'qa', 'reports', 'p2');
	fs.mkdirSync(outDir, { recursive: true });
	const failed = results.filter((r) => !r.ok);
	const summary = { name, generatedAt: new Date().toISOString(), pass: failed.length === 0, results };
	fs.writeFileSync(path.join(outDir, `ci-${name}.json`), JSON.stringify(summary, null, 2));
	console.log(`\n[ci] ${name}: ${failed.length === 0 ? 'PASS' : 'FAIL'} steps=${results.length} failed=${failed.length}`);
	for (const f of failed) console.log(`  FAILED: ${f.name} exit=${f.exit}`);
	process.exit(failed.length === 0 ? 0 : 1);
}
export function needEnv(name) {
	const v = (process.env[name] || '').trim();
	if (!v) {
		console.error(`[ci] 缺少环境变量 ${name}`);
		process.exit(2);
	}
	return v;
}
