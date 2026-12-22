// P3-D 批量仿真：读取 matrix.json，调用 scripts/cli/sim.mjs，落原始 JSONL，汇总 JSON/CSV 与报告。
// 用法: node qa/sim/sweep.mjs [--matrix=qa/sim/matrix.json] [--raw=qa/reports/p3/sweep-raw.jsonl]
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { findGodot } from '../../scripts/cli/common.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
process.chdir(ROOT);
const args = process.argv.slice(2);
const opt = (name, fallback) => {
	const p = args.find((a) => a.startsWith(`--${name}=`));
	return p ? p.slice(name.length + 3) : fallback;
};
const matrixPath = path.resolve(ROOT, opt('matrix', 'qa/sim/matrix.json'));
const matrix = JSON.parse(fs.readFileSync(matrixPath, 'utf8'));
const rawPath = path.resolve(ROOT, opt('raw', 'qa/reports/p3/sweep-raw.jsonl'));
const rawDir = path.dirname(rawPath);
fs.mkdirSync(rawDir, { recursive: true });
fs.mkdirSync(path.join(ROOT, 'docs/qa'), { recursive: true });
const simPath = path.join(ROOT, 'scripts/cli/sim.mjs');
const maxTicks = Number(matrix.maxTicks || 2400);
const rows = [];
let runSeq = 0;

function runSim(extra, group, label) {
	const tmp = path.join(rawDir, `_sweep-${runSeq}.jsonl`);
	runSeq += 1;
	if (fs.existsSync(tmp)) fs.unlinkSync(tmp);
	const cmd = [simPath, ...extra, `--max-ticks=${maxTicks}`, `--out=${tmp}`, '--quiet'];
	const r = spawnSync(process.execPath, cmd, { cwd: ROOT, encoding: 'utf8', env: process.env });
	if (r.status !== 0) {
		console.error(`[sweep] sim exit=${r.status} ${label}: ${String(r.stderr || '').slice(-500)}`);
	}
	if (!fs.existsSync(tmp)) return;
	for (const line of fs.readFileSync(tmp, 'utf8').split(/\r?\n/)) {
		if (!line.trim()) continue;
		const row = JSON.parse(line);
		row.group = group;
		row.groupLabel = label;
		rows.push(row);
	}
	fs.unlinkSync(tmp);
}

const base = matrix.baseline;
for (const character of base.characters) {
	runSim([`--seeds=${base.seeds.join(',')}`, `--character=${character}`, `--bot=${base.bot || 'explorer'}`],
		'baseline', `baseline/${character}`);
}
for (const cid of matrix.challenges) {
	runSim([`--challenge=${cid}`], 'challenge', `challenge/${cid}`);
}
for (const contract of matrix.contracts) {
	runSim([`--seed=42`, `--character=duoduo`, `--bot=${base.bot || 'explorer'}`, `--contracts=${contract}`],
		'contract', `contract/${contract}`);
}
for (const date of matrix.dailyDates) {
	runSim([`--daily=${date}`], 'daily', `daily/${date}`);
}

if (rows.length === 0) {
	console.error('[sweep] no rows produced');
	process.exit(1);
}
rows.forEach((r, i) => { r.sweepIndex = i; });
fs.writeFileSync(rawPath, rows.map((r) => JSON.stringify(r)).join('\n') + '\n', 'utf8');

const avg = (a) => a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0;
const median = (a) => {
	if (!a.length) return 0;
	const s = [...a].sort((x, y) => x - y);
	return s[Math.floor(s.length / 2)];
};
const groupStats = (list) => {
	const results = { victory: 0, death: 0, timeout: 0 };
	const endings = {};
	const byFloor = {};
	for (const r of list) {
		results[r.result] = (results[r.result] || 0) + 1;
		const e = String(r.ending || r.result);
		endings[e] = (endings[e] || 0) + 1;
		byFloor[r.floor] = (byFloor[r.floor] || 0) + 1;
	}
	const ticks = list.map((r) => Number(r.ticks || 0));
	const items = list.map((r) => (r.items || []).length);
	const sets = list.map((r) => (r.sets || []).length);
	const syn = list.map((r) => (r.completedSynergies || []).length);
	const deals = list.map((r) => Number((r.deal || {}).taken || 0));
	return {
		runs: list.length, victory: results.victory, death: results.death, timeout: results.timeout,
		errors: list.filter((r) => !!r.error).length,
		avgRooms: +avg(list.map((r) => Number(r.roomsSeen || 0))).toFixed(2),
		avgFloor: +avg(list.map((r) => Number(r.floor || 0))).toFixed(2),
		avgKills: +avg(list.map((r) => Number(r.kills || 0))).toFixed(2),
		avgItems: +avg(items).toFixed(2), avgSets: +avg(sets).toFixed(2),
		setRate: +(sets.filter((n) => n > 0).length / list.length).toFixed(3),
		avgSynergies: +avg(syn).toFixed(2),
		synergyRate: +(syn.filter((n) => n > 0).length / list.length).toFixed(3),
		avgTicks: +avg(ticks).toFixed(1), medianTicks: median(ticks),
		avgDealsTaken: +avg(deals).toFixed(2), endings, byFloor,
	};
};
const groups = {};
for (const key of ['baseline', 'challenge', 'contract', 'daily']) {
	groups[key] = groupStats(rows.filter((r) => r.group === key));
}
const byLabel = {};
for (const r of rows) {
	byLabel[r.groupLabel] ||= [];
	byLabel[r.groupLabel].push(r);
}
const labels = {};
for (const [k, v] of Object.entries(byLabel)) labels[k] = groupStats(v);
const overall = groupStats(rows);
let commit = 'unknown';
try { commit = execFileSync('git', ['rev-parse', '--short', 'HEAD'], { cwd: ROOT, encoding: 'utf8' }).trim(); } catch {}
let dirty = false;
try { dirty = execFileSync('git', ['status', '--porcelain'], { cwd: ROOT, encoding: 'utf8' }).trim().length > 0; } catch {}
let godotVersion = '';
let godotPath = '';
try {
	godotPath = findGodot();
	godotVersion = execFileSync(godotPath, ['--version'], { cwd: ROOT, encoding: 'utf8' }).trim();
} catch {}
const rawSha = crypto.createHash('sha256').update(fs.readFileSync(rawPath)).digest('hex');
const generatedAt = new Date().toISOString();
const meta = {
	schemaVersion: 'p3-sweep-v1', generatedAt, commit, dirty, matrix: path.relative(ROOT, matrixPath).replaceAll('\\', '/'),
	maxTicks, rawPath: path.relative(ROOT, rawPath).replaceAll('\\', '/'), rawSha256: rawSha,
	environment: { node: process.version, platform: process.platform, arch: process.arch, os: `${os.type()} ${os.release()}`, godotVersion, godotPath },
};
fs.writeFileSync(path.join(ROOT, 'qa/reports/p3/sweep-summary.json'), JSON.stringify({ meta, groups, overall, labels }, null, 2) + '\n', 'utf8');
fs.writeFileSync(path.join(ROOT, 'docs/qa/p3-sweep-summary.json'), JSON.stringify({ meta, groups, overall }, null, 2) + '\n', 'utf8');
const csvHead = 'sweepIndex,group,groupLabel,seed,character,bot,contracts,challenge,result,ending,floor,ticks,kills,roomsSeen,items,sets,synergies,dealsTaken,error';
const csvRows = rows.map((r) => [r.sweepIndex, r.group, r.groupLabel, r.seed, r.character, r.bot,
	(r.contracts || []).join('|'), r.challenge || '', r.result, r.ending || '', r.floor, r.ticks, r.kills, r.roomsSeen,
	(r.items || []).length, (r.sets || []).length, (r.completedSynergies || []).length,
	Number((r.deal || {}).taken || 0), r.error || ''].map((v) => `"${String(v).replaceAll('"', '""')}"`).join(','));
fs.writeFileSync(path.join(ROOT, 'docs/qa/p3-sweep-runs.csv'), [csvHead, ...csvRows].join('\n') + '\n', 'utf8');

const pct = (n, d) => d ? `${(100 * n / d).toFixed(1)}%` : '0.0%';
const tableRow = (name, s) => `| ${name} | ${s.runs} | ${s.victory} (${pct(s.victory, s.runs)}) | ${s.death} | ${s.timeout} | ${s.errors} | ${s.avgFloor} | ${s.avgRooms} | ${s.avgKills} | ${s.avgTicks} / ${s.medianTicks} | ${s.avgItems} | ${s.avgSets} (${pct(Math.round(s.setRate * s.runs), s.runs)}) | ${s.avgSynergies} | ${s.avgDealsTaken} |`;
const cfgSrc = fs.readFileSync(path.join(ROOT, 'game/autoload/config.gd'), 'utf8');
const rulesetFallback = (cfgSrc.match(/const RULESET_VERSION := "([^"]+)"/) || [])[1] || '';
const contentFallback = (cfgSrc.match(/const CONTENT_VERSION := "([^"]+)"/) || [])[1] || '';
const report = [];
report.push('# P3-D 批量仿真报告（小矩阵）');
report.push('');
report.push(`- 生成时间（UTC）：${generatedAt}`);
report.push(`- 代码 commit：\`${commit}\`${dirty ? '（生成时工作区有未提交改动）' : '（工作区干净）'}`);
report.push(`- 规则：\`${rows[0].rulesetVersion || rulesetFallback}\` / 内容：\`${rows[0].contentVersion || contentFallback}\` / Godot：\`${godotVersion || 'unknown'}\``);
report.push(`- 环境：Node ${process.version} · ${os.type()} ${os.release()} · ${process.platform}/${process.arch} · 原始 JSONL：\`${path.relative(ROOT, rawPath).replaceAll('\\', '/')}\`（被忽略，不提交）`);
report.push(`- 原始数据 SHA-256：\`${rawSha}\``);
report.push(`- 矩阵：\`${path.relative(ROOT, matrixPath).replaceAll('\\', '/')}\`；单局最大 tick=${maxTicks}；总 ${rows.length} 局；\`p3-sweep-v1\`。`);
report.push('');
report.push('> 解释限制：Bot 是确定性规则代理，**不代表人类通关率/体验**；超时是达到 maxTicks 后截断，不等于死亡。样本为小矩阵（默认 26 局），结论只能说明“当前样本未观察到 X”，不是平衡结论。');
report.push('');
report.push('## 分组指标');
report.push('');
report.push('| 组 | 局数 | 通关 | 死亡 | 超时 | 错误 | 平均楼层 | 平均房间 | 平均击杀 | 平均/中位 tick | 平均道具 | 平均套装(成形率) | 平均协同 | 平均交易 |');
report.push('|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|');
report.push(tableRow('总体', overall));
for (const key of ['baseline', 'challenge', 'contract', 'daily']) report.push(tableRow(key, groups[key]));
report.push('');
report.push('## 子组（按角色/挑战/契约/每日）');
report.push('');
report.push('| 子组 | 局数 | 通关 | 死亡 | 超时 | 错误 | 平均楼层 | 平均房间 | 平均击杀 | 平均/中位 tick | 平均道具 | 平均套装 | 平均协同 | 平均交易 |');
report.push('|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|');
for (const key of Object.keys(labels)) report.push(tableRow(key, labels[key]));
report.push('');
report.push('## 结局分布（总体）');
report.push('');
report.push('| 结局 | 局数 |');
report.push('|---|---:|');
for (const [k, v] of Object.entries(overall.endings)) report.push(`| ${k} | ${v} |`);
report.push('');
report.push('## 局限与下一步');
report.push('');
report.push('- `ExplorerBot` 复用 GreedyBot 的战斗/交互/寻路，只按房型价值排序选下一个未访问房；复杂 Boss 躲避、资源规划、契约/挑战策略均未优化，超时与死亡主要反映代理策略。');
report.push('- 契约仅覆盖 CT-01/02/03，每日覆盖两个日期；未包含全部 24 协同/3 套装的逐项触发验证（由 unit/scene 断言覆盖）。');
report.push('- 原始逐局行见 `docs/qa/p3-sweep-runs.csv` 与未提交的原始 JSONL；汇总 JSON 见 `docs/qa/p3-sweep-summary.json`。');
report.push('- 复跑：`npm run test:p3-sweep`（或 `node qa/sim/sweep.mjs`）。');
report.push('');
fs.writeFileSync(path.join(ROOT, 'docs/qa/p3-sweep-report.md'), report.join('\n') + '\n', 'utf8');
console.log(`[sweep] runs=${rows.length} victory=${overall.victory} death=${overall.death} timeout=${overall.timeout} errors=${overall.errors}`);
console.log('[sweep] report: docs/qa/p3-sweep-report.md');
