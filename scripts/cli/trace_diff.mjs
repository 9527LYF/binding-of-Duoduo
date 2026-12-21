// trace-digest 对比工具：定位两个构建/两次运行的首个差异 tick，并给出该 tick 的字段级 diff。
// 用法: node scripts/cli/trace_diff.mjs <traceA.jsonl> <traceB.jsonl> [snapshotsA] [snapshotsB] [--max=20]
//       或 node scripts/cli/trace_diff.mjs --a= --b= --snaps-a= --snaps-b= [--max=20]
// 退出码: 0 完全一致；1 存在差异（打印首个差异 tick 与字段级 diff）；2 参数/文件错误。
import fs from 'node:fs';
import path from 'node:path';

function opt(name) {
	const p = `--${name}=`;
	const a = process.argv.slice(2).find((x) => x.startsWith(p));
	return a ? a.slice(p.length) : '';
}
function positional() {
	return process.argv.slice(2).filter((a) => !a.startsWith('--'));
}
function readTrace(file) {
	if (!fs.existsSync(file)) { console.error(`[trace_diff] trace 文件不存在: ${file}`); process.exit(2); }
	const map = new Map();
	let count = 0;
	for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
		const t = line.trim();
		if (!t) continue;
		let obj;
		try { obj = JSON.parse(t); } catch { console.error(`[trace_diff] ${file} 含非法 JSON 行: ${t.slice(0, 80)}`); process.exit(2); }
		if (typeof obj.tick !== 'number' || typeof obj.digest !== 'string') { console.error(`[trace_diff] ${file} 行缺少 tick/digest`); process.exit(2); }
		map.set(obj.tick, obj.digest);
		count++;
	}
	return { map, count };
}

function canon(v) {
	if (Array.isArray(v)) return v.map(canon);
	if (v && typeof v === 'object') {
		const o = {};
		for (const k of Object.keys(v).sort()) o[k] = canon(v[k]);
		return o;
	}
	return v;
}
function fmt(v) {
	if (v === undefined) return '<missing>';
	const s = JSON.stringify(v);
	return s.length > 160 ? s.slice(0, 157) + '...' : s;
}
function diff(a, b, p, out, max) {
	if (out.length >= max) return;
	if (a === b) return;
	const ta = Array.isArray(a) ? 'array' : a === null ? 'null' : typeof a;
	const tb = Array.isArray(b) ? 'array' : b === null ? 'null' : typeof b;
	if (ta !== tb) { out.push({ path: p || '$', a, b }); return; }
	if (ta === 'array') {
		if (a.length !== b.length) out.push({ path: `${p}.length`, a: a.length, b: b.length });
		const n = Math.max(a.length, b.length);
		for (let i = 0; i < n && out.length < max; i++) diff(a[i], b[i], `${p}[${i}]`, out, max);
		return;
	}
	if (ta === 'object') {
		const keys = [...new Set([...Object.keys(a), ...Object.keys(b)])].sort();
		for (const k of keys) {
			if (out.length >= max) return;
			diff(a[k], b[k], p ? `${p}.${k}` : k, out, max);
		}
		return;
	}
	out.push({ path: p || '$', a, b });
}

const pos = positional();
const fileA = opt('a') || pos[0] || '';
const fileB = opt('b') || pos[1] || '';
let snapsA = opt('snaps-a') || pos[2] || '';
let snapsB = opt('snaps-b') || pos[3] || '';
if (!fileA || !fileB) {
	console.error('用法: node scripts/cli/trace_diff.mjs <traceA.jsonl> <traceB.jsonl> [snapshotsA] [snapshotsB] [--max=20]');
	process.exit(2);
}
const max = Number(opt('max') || 20) || 20;
const A = readTrace(path.resolve(fileA));
const B = readTrace(path.resolve(fileB));
const ticks = [...new Set([...A.map.keys(), ...B.map.keys()])].sort((x, y) => x - y);
const diffs = [];
for (const t of ticks) {
	const da = A.map.get(t);
	const db = B.map.get(t);
	if (da !== db) diffs.push({ tick: t, a: da, b: db });
}
if (diffs.length === 0) {
	console.log(`[trace_diff] IDENTICAL ticksA=${A.count} ticksB=${B.count}`);
	process.exit(0);
}
const first = diffs[0];
console.log(`[trace_diff] DIFFERENT diffTicks=${diffs.length} firstDiffTick=${first.tick} totalTicksA=${A.map.size} totalTicksB=${B.map.size}`);
console.log(`  digestA=${first.a ?? '<missing>'}`);
console.log(`  digestB=${first.b ?? '<missing>'}`);
if (snapsA && snapsB) {
	const fa = path.join(path.resolve(snapsA), String(first.tick).padStart(6, '0') + '.json');
	const fb = path.join(path.resolve(snapsB), String(first.tick).padStart(6, '0') + '.json');
	if (fs.existsSync(fa) && fs.existsSync(fb)) {
		const sa = canon(JSON.parse(fs.readFileSync(fa, 'utf8')));
		const sb = canon(JSON.parse(fs.readFileSync(fb, 'utf8')));
		const fields = [];
		diff(sa, sb, '', fields, max);
		console.log(`  fieldDiff (${fields.length}${fields.length >= max ? '+' : ''}) at tick ${first.tick}:`);
		for (const f of fields) {
			console.log(`  - ${f.path}: A=${fmt(f.a)} B=${fmt(f.b)}`);
		}
	} else {
		console.log(`  [trace_diff] 未找到快照文件: ${fa} 或 ${fb}`);
	}
}
process.exit(1);
