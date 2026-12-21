// 零依赖本地静态服务器：Godot Web 导出产物不能通过 file:// 打开。
// 用法: node game/web/serve.mjs [端口] [--dir=build/web-qa]
// 端口传 0 时由系统分配空闲端口并打印实际地址；默认从 game/build/web 提供文件。
// 若导出的是线程版模板，会自动附带 COOP/COEP 响应头。
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const GAME_DIR = path.resolve(HERE, '..');
let PORT = 8080;
let dirArg = '';
for (const arg of process.argv.slice(2)) {
  if (/^\d+$/.test(arg)) PORT = Number(arg);
  else if (arg.startsWith('--dir=')) dirArg = arg.slice('--dir='.length);
}
const ROOT = dirArg ? path.resolve(GAME_DIR, dirArg) : path.resolve(GAME_DIR, 'build', 'web');

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.ico': 'image/x-icon',
  '.zip': 'application/zip',
};

if (!fs.existsSync(ROOT)) {
  console.error(`导出目录不存在: ${ROOT}\n请先执行 Web 导出（npm run build:web 或 npm run build:web:qa）。`);
  process.exit(1);
}

const server = http.createServer((req, res) => {
  let rel = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
  if (rel === '/' || rel.endsWith('/')) rel += 'index.html';
  const file = path.join(ROOT, rel);
  if (!file.startsWith(ROOT)) { res.writeHead(403).end('forbidden'); return; }
  fs.readFile(file, (err, data) => {
    if (err) { res.writeHead(404).end('not found: ' + rel); return; }
    const headers = {
      'Content-Type': MIME[path.extname(file).toLowerCase()] || 'application/octet-stream',
      'Cache-Control': 'no-cache',
      'Cross-Origin-Opener-Policy': 'same-origin',
      'Cross-Origin-Embedder-Policy': 'require-corp',
    };
    res.writeHead(200, headers);
    res.end(data);
  });
});
server.listen(PORT, '127.0.0.1', () => {
  const actual = server.address().port;
  console.log(`朵朵的结合 Web 版: http://localhost:${actual}/`);
  console.log(`服务目录: ${ROOT}`);
});
