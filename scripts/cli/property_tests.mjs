// P2 属性测试：读取 Godot 500 种子属性数据集（qa/reports/p2/property-seeds.jsonl），
// 用 fast-check 对每个随机抽样的种子执行不变量属性断言，并做全量扫描。
// 说明：原计划 Python + Hypothesis 因本机 pip 构建依赖失败未采用，改用 Node fast-check 驱动同一批 500 种子实测数据。
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import * as fc from 'fast-check';
import { ROOT } from './common.mjs';

const REPORT_DIR = path.join(ROOT, 'qa', 'reports', 'p2');
const DATASET = path.join(REPORT_DIR, 'property-seeds.jsonl');
fs.mkdirSync(REPORT_DIR, { recursive: true });

function ensureDataset() {
	if (!fs.existsSync(DATASET)) {
		const r = spawnSync(process.execPath, [path.join(ROOT, 'scripts/cli/p2_runtime_tests.mjs'), '--suite=prop'], {
			cwd: ROOT, stdio: 'inherit',
		});
		if (r.status !== 0) throw new Error('prop runtime suite failed');
	}
}
function loadRows() {
	return fs.readFileSync(DATASET, 'utf8').split(/\r?\n/).filter((l) => l.trim()).map((l) => JSON.parse(l));
}
function checkRow(row) {
	const errs = [];
	if (!row || typeof row.seed !== 'number') errs.push('seed missing');
	if (row.violations !== 0) errs.push(`violations=${row.violations}`);
	if (row.nonfinite !== false) errs.push('nonfinite snapshot');
	if (row.negative !== false) errs.push('negative/invalid player resource');
	if (row.poolBad !== false) errs.push('invalid item pool');
	if (!Array.isArray(row.floors) || row.floors.length !== 6) errs.push('floor count != 6');
	else for (const f of row.floors) {
		if (!(f.rooms > 0)) errs.push(`floor ${f.floor} rooms=${f.rooms}`);
		if (f.violations !== 0) errs.push(`floor ${f.floor} violations=${f.violations}`);
		if (f.branchExtra < 0) errs.push('branchExtra<0');
		if (f.finalized !== true) errs.push(`floor ${f.floor} not finalized`);
		if (f.secretFallback) errs.push(`floor ${f.floor} secretFallback=${f.secretFallback}`);
		if (!Array.isArray(f.generationFallbacks) || f.generationFallbacks.length !== 0) errs.push(`floor ${f.floor} generationFallbacks`);
		if (typeof f.code !== 'string' || f.code.length < 3) errs.push(`floor ${f.floor} code missing`);
	}
	return errs;
}

ensureDataset();
const rows = loadRows();
const issues = [];
if (rows.length !== 500) issues.push(`dataset rows=${rows.length}, expected 500`);
if (new Set(rows.map((r) => r.seed)).size !== rows.length) issues.push('duplicate seeds in dataset');
for (const row of rows) {
	const e = checkRow(row);
	if (e.length) issues.push(`seed=${row.seed}: ${e.join('; ')}`);
}

// 1) 全量 500 种子不变量扫描
const fullScan = {
	name: 'all-500-seeds-invariants', passed: issues.length === 0, checked: rows.length, issues: issues.slice(0, 10),
};

// 2) fast-check 抽样属性（500 次运行；每次随机挑一个种子）
let fastCheck = { name: 'fast-check-per-seed-invariants', runs: 500, passed: true };
try {
	fc.assert(
		fc.property(fc.integer({ min: 0, max: Math.max(0, rows.length - 1) }), (idx) => {
			const row = rows[idx];
			return checkRow(row).length === 0;
		}),
		{ numRuns: 500, verbose: false },
	);
} catch (err) {
	fastCheck = { name: 'fast-check-per-seed-invariants', runs: 500, passed: false, error: String(err && err.message ? err.message : err) };
}

// 3) 聚合不变量
const floors = rows.reduce((n, r) => n + (Array.isArray(r.floors) ? r.floors.length : 0), 0);
const branchFloors = rows.reduce((n, r) => n + (Array.isArray(r.floors) ? r.floors.filter((f) => f.branchExtra > 0).length : 0), 0);
const agg = {
	name: 'aggregate-invariants',
	passed: rows.length === 500 && floors === 3000 && branchFloors >= 0,
	seeds: rows.length, floors, branchFloors,
};
const passed = fullScan.passed && fastCheck.passed && agg.passed;
const report = {
	generatedAt: new Date().toISOString(),
	tool: 'fast-check',
	fastCheckVersion: JSON.parse(fs.readFileSync(path.join(ROOT, 'node_modules/fast-check/package.json'), 'utf8')).version,
	dataset: 'qa/reports/p2/property-seeds.jsonl',
	passed, properties: [fullScan, fastCheck, agg],
};
fs.writeFileSync(path.join(REPORT_DIR, 'property.json'), JSON.stringify(report, null, 2));
console.log(`[property] ${passed ? 'PASS' : 'FAIL'} seeds=${rows.length} floors=${floors} branchFloors=${branchFloors} fast-check-runs=${fastCheck.runs}`);
if (!passed) {
	for (const i of issues.slice(0, 5)) console.log('  ' + i);
	if (!fastCheck.passed) console.log('  fast-check: ' + fastCheck.error);
	if (!agg.passed) console.log('  aggregate failed');
}
process.exit(passed ? 0 : 1);
