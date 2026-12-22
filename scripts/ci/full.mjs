// Nightly 全量套件（本地与 CI 共用）：P2 测试金字塔全量 + 两套构建 + P1 验收 + 浏览器/GPU/移动端/音频 + E2E 3 连稳定 + 性能门禁。
import path from 'node:path';
import { runStep, withStaticServer, finish, ROOT } from './lib.mjs';

const results = [];
const push = (r) => { results.push(r); if (!r.ok) finish('full', results); };

push(runStep('guards', 'qa/tools/config-guards.mjs'));
push(runStep('qa-hero-art', 'qa/tools/hero_art_qa.mjs'));
push(runStep('qa-sprites', 'qa/tools/art_qa.mjs'));
push(runStep('build-web', 'scripts/build_web.mjs'));
push(runStep('build-web-qa', 'scripts/build_web.mjs', ['--qa']));
push(runStep('smoke', 'scripts/cli/smoke_run.mjs'));
push(runStep('verify-p1', 'scripts/cli/verify_p1.mjs'));
push(runStep('runtime-all', 'scripts/cli/p2_runtime_tests.mjs', ['--suite=all']));
push(runStep('property', 'scripts/cli/property_tests.mjs'));

await withStaticServer('build/web', async (url) => {
	const env = { GAME_URL: url };
	push(runStep('web-smoke', 'qa/tools/web_smoke.mjs', [], { env }));
	push(runStep('web-visual-qa', 'qa/tools/web_visual_qa.mjs', [], { env }));
	push(runStep('web-char-select', 'qa/tools/web_char_select.mjs', [], { env }));
	push(runStep('web-test-x', 'qa/tools/web_test_x.mjs', [], { env }));
	push(runStep('web-perf', 'qa/tools/web_perf.mjs', [], { env }));
	push(runStep('gpu-mobile-qa', 'qa/tools/web_gpu_mobile_qa.mjs', [], { env }));
	push(runStep('audio-qa', 'qa/tools/audio_qa.mjs', [], { env }));
});
push(runStep('guards-perf', 'qa/tools/config-guards.mjs', ['--perf', path.join(ROOT, 'qa', 'reports', 'web_perf', 'perf.json')]));
push(runStep('web-bridge', 'qa/tools/web_bridge_check.mjs'));
push(runStep('e2e-critical-x3', 'scripts/cli/e2e_playwright.mjs', ['--repeat=3']));
finish('full', results);
