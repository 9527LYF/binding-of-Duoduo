// P3 完整版 小样本平衡/健壮性冒烟（P3-D 批量仿真报告的轻量前置版本，不编造结论）。
// 用法: node scripts/cli/p3_balance_sample.mjs [--seeds=1-12] [--max-ticks=1800] [--out=docs/qa/balance-report.md]
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const opts = Object.fromEntries(process.argv.slice(2).map((a) => {
	const m = /^--([a-z-]+)=(.*)$/.exec(a);
	return m ? [m[1], m[2]] : [a.replace(/^--/, ''), true];
}));
const seeds = String(opts.seeds || '1-12');
const maxTicks = Number(opts['max-ticks'] || 18000);
const outMd = path.resolve(ROOT, String(opts.out || 'docs/qa/balance-report.md'));
const reportDir = path.join(ROOT, 'qa', 'reports', 'p3');
fs.mkdirSync(reportDir, { recursive: true });
const jsonl = path.join(reportDir, 'balance-sample.jsonl');
const simScript = path.join(ROOT, 'scripts', 'cli', 'sim.mjs');
const started = Date.now();
const r = spawnSync(process.execPath, [simScript, `--seeds=${seeds}`, '--character=rotate', '--bot=greedy',
	`--max-ticks=${maxTicks}`, `--out=${jsonl}`, '--quiet'], {
	cwd: ROOT, env: process.env, encoding: 'utf8', timeout: 1800000,
});
if (r.status !== 0) {
	console.error('[p3-balance] sim failed', r.status, (r.stderr || '').slice(-400));
	process.exit(1);
}
const rows = fs.existsSync(jsonl) ? fs.readFileSync(jsonl, 'utf8').trim().split(/\r?\n/).filter(Boolean).map((l) => JSON.parse(l)) : [];
const count = rows.length;
const byResult = {};
const byFloor = {};
const byCharacter = {};
const itemFreq = {};
const synFreq = {};
let errors = 0;
let timeouts = 0;
let wins = 0;
let setsFormed = 0;
let deals = 0;
for (const row of rows) {
	const res = String(row.result || '');
	byResult[res] = (byResult[res] || 0) + 1;
	byFloor[`floor${row.floor}`] = (byFloor[`floor${row.floor}`] || 0) + 1;
	byCharacter[row.character] = (byCharacter[row.character] || 0) + 1;
	if (res === 'timeout') timeouts++;
	if (res === 'victory') wins++;
	if (row.error) errors++;
	for (const id of row.items || []) itemFreq[id] = (itemFreq[id] || 0) + 1;
	for (const k of row.completedSynergies || []) synFreq[k] = (synFreq[k] || 0) + 1;
	if ((row.sets || []).length > 0) setsFormed++;
	if (row.deal && Number(row.deal.taken) > 0) deals += Number(row.deal.taken);
}
const sortObj = (o) => Object.fromEntries(Object.entries(o).sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])));
const elapsedS = ((Date.now() - started) / 1000).toFixed(1);
const pct = (n) => count ? `${((n / count) * 100).toFixed(1)}%` : '0%';
const summary = {
	schema: 'p3-balance-sample-v1', generatedAt: new Date().toISOString(), seeds, maxTicks,
	bot: 'greedy', character: 'rotate', rulesetVersion: 'ruleset-p6-2', runs: count,
	elapsedSeconds: Number(elapsedS), errors, byResult, byFloor, byCharacter, wins, timeouts,
	setsFormed, devilDealsTaken: deals, itemFreq: sortObj(itemFreq), synFreq: sortObj(synFreq),
	note: 'GreedyBot 是规则代理，只说明确定性与健壮性/大致经济分布；不代表人类通关率、难度或手感。',
};
fs.writeFileSync(path.join(reportDir, 'balance-sample-summary.json'), JSON.stringify(summary, null, 2) + '\n');
const lines = [
	'# 平衡 / 健壮性样本报告（P6 小样本）',
	'',
	`> 生成时间：${summary.generatedAt} ｜ 脚本：\`scripts/cli/p3_balance_sample.mjs\` ｜ 规则版本：\`ruleset-p6-1\` ｜ 原始日志：\`qa/reports/p3/balance-sample.jsonl\`（被忽略）`,
	'> **口径**：GreedyBot 只是确定性规则代理，**不是人类通关率/难度/体验结论**；样本小，仅用于确认 P6 阶段规则（6 层/6 独立 Boss/生成器 v2 房间/80 件池+36 本局池/36 协同/6 套装/新协同与主动/交易概率与魂心来源/敌人逐层成长/商店刷新/挑战/契约/结局/深层模式）在连续对局中不崩溃、不产生非法值。更大矩阵见 `docs/qa/p3-sweep-report.md`。',
	'',
	'## 矩阵与环境',
	'',
	`- 种子：\`${seeds}\`（\`--character=rotate\`，3 角色轮换）｜ Bot：\`greedy\` ｜ 最大 tick：${maxTicks} ｜ 局数：${count} ｜ 用时：${elapsedS}s`,
	`- 环境：win32 x64，Node ${process.version}，Godot 4.7.2；渲染层无头跳过（CLI）。`,
	'',
	'## 实测汇总',
	'',
	'| 指标 | 实测 |',
	'|---|---|',
	`| 对局数 / 运行错误 | ${count} / ${errors} |`,
	`| 结果分布 | ${Object.entries(byResult).map(([k, v]) => `${k}=${v}（${pct(v)}）`).join('；') || '—'} |`,
	`| 结束楼层分布 | ${Object.entries(byFloor).map(([k, v]) => `${k}=${v}`).join('；') || '—'} |`,
	`| 击败最终 Boss（胜利） | ${wins}（${pct(wins)}） |`,
	`| 到时超时 | ${timeouts}（${pct(timeouts)}） |`,
	`| 集齐任意套装的局数 | ${setsFormed} |`,
	`| 交易成交次数（恶魔+天使） | ${deals} |`,
	'',
	'## 道具与协同出现频次（按持有/达成次数）',
	'',
	`- 道具：${Object.entries(sortObj(itemFreq)).slice(0, 12).map(([k, v]) => `${k}×${v}`).join(' / ') || '—'}`,
	`- 协同：${Object.entries(sortObj(synFreq)).slice(0, 12).map(([k, v]) => `${k}×${v}`).join(' / ') || '—'}`,
	'',
	'## 限制（不得写成已验证）',
	'',
	'- GreedyBot 已加入基础弹幕/Boss 预警规避与部分主动使用，但仍不会做最优交易/挑战策略；`timeout` 不代表人类无法通关，本样本不对难度、胜率或 Build 平衡下结论。',
	'- 样本量小（P3 完整版冒烟）；无真人试玩、人耳听感或盲测数据。',
	'- 未做跨平台（Linux/macOS）仿真与实体手机验证。',
];
fs.mkdirSync(path.dirname(outMd), { recursive: true });
fs.writeFileSync(outMd, lines.join('\n') + '\n');
console.log(`[p3-balance] runs=${count} errors=${errors} byResult=${JSON.stringify(byResult)} timeouts=${timeouts} wins=${wins} elapsed=${elapsedS}s -> ${path.relative(ROOT, outMd)}`);
