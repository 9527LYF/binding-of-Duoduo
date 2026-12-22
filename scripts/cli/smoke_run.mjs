// 无头 --smoke 断言冒烟入口（供 CI 使用）：退出码 0 + stdout 含 smoke: PASS + 无引擎 ERROR/SCRIPT ERROR。
import { spawnSync } from 'node:child_process';
import { ROOT, GAME_DIR, findGodot, ensureGodotMajor, findEngineErrors } from './common.mjs';

const godot = findGodot();
ensureGodotMajor(godot);
const r = spawnSync(godot, ['--headless', '--path', GAME_DIR, '--', '--smoke'], {
	cwd: ROOT, encoding: 'utf8', timeout: 180000, maxBuffer: 32 * 1024 * 1024,
});
const out = r.stdout || '';
const err = r.stderr || '';
if (out.trim()) process.stdout.write(out);
const engineErrors = findEngineErrors(err);
const pass = r.status === 0 && out.includes('smoke: PASS') && engineErrors.length === 0;
if (!pass) {
	for (const e of engineErrors.slice(0, 5)) console.log('ENGINE: ' + e.split('\n')[0]);
	console.log(`[smoke] FAIL exit=${r.status} engineErrors=${engineErrors.length}`);
	process.exit(1);
}
console.log('[smoke] PASS');
