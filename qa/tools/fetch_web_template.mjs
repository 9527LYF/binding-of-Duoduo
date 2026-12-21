// 只从 Godot 官方导出模板包(tpz = zip)中远程提取 Web 模板，避免下载 1.28GB 全量包。
// 依赖 GitHub Release 资源支持 HTTP Range。用法:
//   node qa/tools/fetch_web_template.mjs --list
//   node qa/tools/fetch_web_template.mjs
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const URL = 'https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz';
const LIST_ONLY = process.argv.includes('--list');

let TOTAL = 0;

async function range(spec) {
  // GitHub Release 资源不支持 suffix range(bytes=-N)，需换成显式区间
  if (spec.startsWith('-')) {
    const suffix = Number(spec.slice(1));
    if (!TOTAL) {
      const probe = await fetch(URL, { headers: { Range: 'bytes=0-0' } });
      const cr = probe.headers.get('content-range') || '';
      const m = /\/(\d+)$/.exec(cr);
      if (!m) throw new Error('无法获取文件大小: ' + cr);
      TOTAL = Number(m[1]);
      await probe.arrayBuffer();
    }
    spec = `${Math.max(0, TOTAL - suffix)}-${TOTAL - 1}`;
  }
  const res = await fetch(URL, { headers: { Range: `bytes=${spec}` } });
  if (!res.ok) throw new Error(`HTTP ${res.status} for Range ${spec}`);
  const buf = Buffer.from(await res.arrayBuffer());
  const cr = res.headers.get('content-range') || '';
  const m = /\/(\d+)$/.exec(cr);
  return { buf, total: m ? Number(m[1]) : TOTAL };
}

function findEOCD(buf) {
  for (let i = buf.length - 22; i >= 0; i--) {
    if (buf.readUInt32LE(i) === 0x06054B50) return i;
  }
  throw new Error('未找到 ZIP EOCD');
}

function parseCentralDirectory(cd) {
  const entries = [];
  let o = 0;
  while (o + 46 <= cd.length && cd.readUInt32LE(o) === 0x02014B50) {
    const method = cd.readUInt16LE(o + 10);
    const compSize = cd.readUInt32LE(o + 20);
    const uncompSize = cd.readUInt32LE(o + 24);
    const nameLen = cd.readUInt16LE(o + 28);
    const extraLen = cd.readUInt16LE(o + 30);
    const commentLen = cd.readUInt16LE(o + 32);
    const localOff = cd.readUInt32LE(o + 42);
    const name = cd.toString('utf8', o + 46, o + 46 + nameLen);
    entries.push({ name, method, compSize, uncompSize, localOff });
    o += 46 + nameLen + extraLen + commentLen;
  }
  return entries;
}

async function extract(entry) {
  // 本地文件头 + 压缩数据
  const end = entry.localOff + 30 + 512 + entry.compSize;
  const { buf } = await range(`${entry.localOff}-${end}`);
  if (buf.readUInt32LE(0) !== 0x04034B50) throw new Error('本地头无效: ' + entry.name);
  const nameLen = buf.readUInt16LE(26);
  const extraLen = buf.readUInt16LE(28);
  const start = 30 + nameLen + extraLen;
  const data = buf.subarray(start, start + entry.compSize);
  if (entry.method === 0) return data;
  if (entry.method === 8) return zlib.inflateRawSync(data);
  throw new Error('不支持的压缩方法 ' + entry.method + ': ' + entry.name);
}

(async () => {
  const tail = await range('-65536');
  console.log(`模板包总大小: ${(tail.total / 1024 / 1024).toFixed(1)} MB`);
  const eocd = findEOCD(tail.buf);
  const cdSize = tail.buf.readUInt32LE(eocd + 12);
  const cdOffset = tail.buf.readUInt32LE(eocd + 16);
  const cd = (await range(`${cdOffset}-${cdOffset + cdSize - 1}`)).buf;
  const entries = parseCentralDirectory(cd);
  console.log(`中央目录条目数: ${entries.length}`);
  for (const e of entries) {
    console.log(`  ${e.name}  ${(e.compSize / 1024 / 1024).toFixed(2)} MB (method ${e.method})`);
  }
  if (LIST_ONLY) return;

  // 只需线程版/非线程版的 release+debug 与 version.txt；dlink 变体供 GDExtension，本项目不用
  const wanted = entries.filter((e) =>
    /^templates\/(version\.txt|web_(nothreads_)?(release|debug)\.zip)$/.test(e.name));
  if (!wanted.length) throw new Error('未找到 Web 模板条目，请检查中央目录输出');
  const versionEntry = entries.find((e) => e.name === 'templates/version.txt');
  const version = versionEntry
    ? (await extract(versionEntry)).toString('utf8').trim()
    : '4.7.2.stable';
  const dest = path.join(process.env.APPDATA || path.join(os.homedir(), 'AppData', 'Roaming'),
    'Godot', 'export_templates', version);
  fs.mkdirSync(dest, { recursive: true });
  console.log(`安装目录: ${dest} (version=${version})`);
  for (const e of wanted) {
    const out = path.join(dest, path.basename(e.name));
    if (fs.existsSync(out) && fs.statSync(out).size === e.uncompSize) {
      console.log(`  已存在，跳过 ${e.name}`);
      continue;
    }
    process.stdout.write(`  下载 ${e.name} ... `);
    const data = await extract(e);
    fs.writeFileSync(out, data);
    console.log(`${(data.length / 1024 / 1024).toFixed(2)} MB`);
  }
  console.log('Web 导出模板安装完成');
})().catch((err) => { console.error(err); process.exitCode = 1; });
