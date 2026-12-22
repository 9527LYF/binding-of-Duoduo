// 触发 Godot 资源导入（assets:extend / redraw / refine 生成新 PNG 后必须执行，生成 .import 并刷新缓存）
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { ROOT, GAME_DIR, findGodot, ensureGodotMajor, findEngineErrors } from './common.mjs';

const godot = findGodot();
ensureGodotMajor(godot);
const r = spawnSync(godot, ['--headless', '--import', '--path', GAME_DIR], { cwd: ROOT, encoding: 'utf8', timeout: 300000, maxBuffer: 32 * 1024 * 1024 });
const engineErrors = findEngineErrors(r.stderr || '');
if (r.error) {
	console.error(`[import] 无法执行 Godot: ${r.error.message}`);
	process.exit(1);
}
if (r.status !== 0 || engineErrors.length > 0) {
	console.error((r.stderr || '').slice(0, 2000));
	console.error(`[import] FAIL exit=${r.status} engineErrors=${engineErrors.length}`);
	process.exit(1);
}
console.log(`[import] PASS godot=${path.basename(godot)}`);
