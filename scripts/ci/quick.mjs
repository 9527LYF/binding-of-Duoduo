// PR 快套件（本地与 CI 共用，不依赖 GitHub 环境）：
// guards + 资产 QA + 运行时 unit/scene/boss/perf + 两套 Web 构建 + 生产浏览器回归 + web_bridge + E2E(1 次) + 性能门禁。
import path from 'node:path';
import { runStep, withStaticServer, finish, ROOT } from './lib.mjs';

const results = [];
const push = (r) => { results.push(r); if (!r.ok) { finish('quick', results); } };

push(runStep('guards', 'qa/tools/config-guards.mjs'));
push(runStep('qa-hero-art', 'qa/tools/hero_art_qa.mjs'));
push(runStep('qa-sprites', 'qa/tools/art_qa.mjs'));
push(runStep('godot-import', 'scripts/cli/godot_import.mjs'));
for (const suite of ['unit', 'scene', 'boss', 'perf']) {
	push(runStep(`runtime-${suite}`, 'scripts/cli/p2_runtime_tests.mjs', [`--suite=${suite}`]));
}
push(runStep('build-web', 'scripts/build_web.mjs'));
push(runStep('build-web-qa', 'scripts/build_web.mjs', ['--qa']));
push(runStep('smoke', 'scripts/cli/smoke_run.mjs'));

await withStaticServer('build/web', async (url) => {
	const env = { GAME_URL: url };
	push(runStep('web-smoke', 'qa/tools/web_smoke.mjs', [], { env }));
	push(runStep('web-visual-qa', 'qa/tools/web_visual_qa.mjs', [], { env }));
	push(runStep('web-char-select', 'qa/tools/web_char_select.mjs', [], { env }));
	push(runStep('web-test-x', 'qa/tools/web_test_x.mjs', [], { env }));
	push(runStep('web-perf', 'qa/tools/web_perf.mjs', [], { env }));
});
push(runStep('guards-perf', 'qa/tools/config-guards.mjs', ['--perf', path.join(ROOT, 'qa', 'reports', 'web_perf', 'perf.json')]));
push(runStep('web-bridge', 'qa/tools/web_bridge_check.mjs'));
push(runStep('e2e-critical', 'scripts/cli/e2e_playwright.mjs', ['--repeat=1']));
finish('quick', results);
