// 共享路径与运行环境解析：不写死个人路径，统一从环境变量/仓库相对路径取。
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const TOOLS_DIR = path.dirname(fileURLToPath(import.meta.url));
export const REPO_ROOT = path.resolve(TOOLS_DIR, '../..');
export const GAME_DIR = path.join(REPO_ROOT, 'game');
export const REPORTS_DIR = path.join(REPO_ROOT, 'qa', 'reports');

export function ensureDir(dir) {
	fs.mkdirSync(dir, { recursive: true });
	return dir;
}

/** 输出目录：优先 QA_OUT_DIR；否则落到被忽略的 qa/reports/<name>/。 */
export function outDir(name) {
	const env = (process.env.QA_OUT_DIR || '').trim();
	const dir = env ? path.resolve(env) : path.join(REPORTS_DIR, name);
	return ensureDir(dir);
}

/** 浏览器测试统一环境：CHROME_PATH 必填，GAME_URL 可选（默认 http://localhost:8080/）。 */
export function browserEnv(scriptName, reportSubdir) {
	const chromePath = (process.env.CHROME_PATH || '').trim();
	if (!chromePath) {
		console.error(`[${scriptName}] 缺少环境变量 CHROME_PATH：请将其设为 Chrome/Chromium 可执行文件的绝对路径。`);
		console.error(`  示例（PowerShell）：$env:CHROME_PATH="C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe"`);
		process.exit(1);
	}
	if (!fs.existsSync(chromePath)) {
		console.error(`[${scriptName}] CHROME_PATH 指向的文件不存在: ${chromePath}`);
		process.exit(1);
	}
	const cliUrl = process.argv[2] && /^https?:\/\//.test(process.argv[2]) ? process.argv[2] : '';
	const url = cliUrl || (process.env.GAME_URL || '').trim() || 'http://localhost:8080/';
	const dir = outDir(reportSubdir || scriptName);
	return { chromePath, url, outDir: dir };
}

/**
 * 打开导出的 Godot Web 页面并等到真正可交互（Puppeteer Page）。
 * 不要用 waitUntil:'networkidle2'：慢的 GitHub-hosted runner 上 goto 会一直等到 90s 超时
 * （2026-12-22 远端 web-visual-qa 的 TimeoutError 即由此而来）。
 * index.html 在 engine.startGame() resolve 后移除 #status 遮罩，这里以它作为引擎就绪信号，
 * 再用 warmupMs 让首帧/标题动画稳定；本地与 CI 共用同一等待逻辑。
 */
export async function openGame(page, url, { timeout = 120000, warmupMs = 5000 } = {}) {
	await page.goto(url, { waitUntil: 'load', timeout });
	await page.waitForSelector('canvas', { timeout });
	await page.waitForFunction(() => !document.getElementById('status'), { timeout, polling: 250 });
	if (warmupMs > 0) await new Promise((resolve) => setTimeout(resolve, warmupMs));
}
