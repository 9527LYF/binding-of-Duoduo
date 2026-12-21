// 可复现 Web 构建入口：
// 1) 校验 Godot 版本与 Web 导出模板；2) 无头导出到 game/build/web；
// 3) 生成 game/build/web/build-info.json（版本/commit/时间/产物 SHA-256）。
// 用法: GODOT_BIN=<Godot 4.7.2 可执行文件> npm run build:web
// 可选环境变量: GODOT_TEMPLATES_DIR / GIT_COMMIT
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const GAME_DIR = path.join(ROOT, 'game');
const QA_MODE = process.argv.includes('--qa') || process.argv.includes('--preset=WebQA');
const PRESET = QA_MODE ? 'WebQA' : 'Web';
const OUT_REL = QA_MODE ? 'build/web-qa' : 'build/web';
const OUT_DIR = path.join(GAME_DIR, ...OUT_REL.split('/'));
const EXPECTED_VERSION = '4.7.2';
const REQUIRED_TEMPLATE = 'web_nothreads_release.zip';

function fail(message) {
  console.error(`[build:web] ${message}`);
  process.exit(1);
}

function run(cmd, args, opts = {}) {
  const r = spawnSync(cmd, args, {
    encoding: 'utf8',
    maxBuffer: 16 * 1024 * 1024,
    ...opts,
  });
  return {
    status: r.status,
    signal: r.signal,
    error: r.error,
    stdout: r.stdout || '',
    stderr: r.stderr || '',
  };
}

function findGodot() {
  const envBin = (process.env.GODOT_BIN || '').trim();
  if (envBin) {
    const resolved = path.resolve(envBin);
    if (!fs.existsSync(resolved)) {
      fail(`GODOT_BIN 指向的文件不存在: ${resolved}`);
    }
    return { cmd: resolved, source: 'GODOT_BIN' };
  }
  const names = process.platform === 'win32' ? ['godot.exe', 'godot4.exe', 'godot'] : ['godot', 'godot4'];
  for (const name of names) {
    const probe = run(name, ['--version']);
    if (!probe.error && probe.status === 0 && probe.stdout.trim()) {
      return { cmd: name, source: 'PATH' };
    }
  }
  fail([
    '找不到 Godot 可执行文件。',
    '请安装 Godot 4.7.2（标准版即可，导出 Web 不需要 .NET），然后二选一：',
    '  1) 将 godot 加入 PATH；',
    '  2) 设置 GODOT_BIN 为 Godot 4.7.2 可执行文件的绝对路径。',
    'Windows 建议指向带 _console.exe 的版本，便于捕获导出日志。',
  ].join('\n'));
}

// Windows 上 GUI 子系统的 Godot 主程序可能不向管道输出 --version；
// 若用户指向 *_win64.exe 且同目录存在 *_win64_console.exe，则自动改用 console 包装器。
function maybeUseWindowsConsole(cmd) {
  if (process.platform !== 'win32') return cmd;
  if (!/\.exe$/i.test(cmd)) return cmd;
  if (/_console\.exe$/i.test(cmd)) return cmd;
  const sibling = cmd.replace(/\.exe$/i, '_console.exe');
  return fs.existsSync(sibling) ? sibling : cmd;
}

function detectGodotVersion(godot) {
  const r = run(godot, ['--version']);
  if (r.error) fail(`无法执行 Godot: ${r.error.message}`);
  const version = r.stdout.trim().split(/\r?\n/).pop()?.trim() || '';
  if (r.status !== 0 || !version) {
    fail(`Godot --version 失败（exit=${r.status}）: ${(r.stderr || r.stdout || '无输出').trim()}`);
  }
  const m = /^(\d+\.\d+\.\d+)\.(stable|beta\d*|rc\d*)/.exec(version);
  if (!m) fail(`无法识别的 Godot 版本字符串: ${version}`);
  if (m[1] !== EXPECTED_VERSION) {
    fail(`Godot 版本不匹配：需要 ${EXPECTED_VERSION}，实际 ${version}。请安装 Godot ${EXPECTED_VERSION} stable。`);
  }
  return { version, templateVersion: `${m[1]}.${m[2]}` };
}

function templateCandidates(templateVersion) {
  const envDir = (process.env.GODOT_TEMPLATES_DIR || '').trim();
  const list = [];
  if (envDir) {
    const resolved = path.resolve(envDir);
    list.push(resolved);
    list.push(path.join(resolved, templateVersion));
  }
  const home = os.homedir();
  if (process.platform === 'win32') {
    const appData = process.env.APPDATA || path.join(home, 'AppData', 'Roaming');
    list.push(path.join(appData, 'Godot', 'export_templates', templateVersion));
  } else if (process.platform === 'darwin') {
    list.push(path.join(home, 'Library', 'Application Support', 'Godot', 'export_templates', templateVersion));
  } else {
    const xdg = process.env.XDG_DATA_HOME || path.join(home, '.local', 'share');
    list.push(path.join(xdg, 'godot', 'export_templates', templateVersion));
  }
  return [...new Set(list)];
}

function findTemplates(templateVersion) {
  const candidates = templateCandidates(templateVersion);
  for (const dir of candidates) {
    const zip = path.join(dir, REQUIRED_TEMPLATE);
    if (fs.existsSync(zip) && fs.statSync(zip).isFile() && fs.statSync(zip).size > 0) {
      return dir;
    }
  }
  fail([
    `找不到 Godot ${templateVersion} 的 Web 导出模板（需要 ${REQUIRED_TEMPLATE}）。`,
    '已检查目录:',
    ...candidates.map((d) => `  - ${d}`),
    '请在 Godot 编辑器中安装 4.7.2 导出模板，或设置 GODOT_TEMPLATES_DIR 指向模板版本目录。',
  ].join('\n'));
}

function checkPreset() {
  const presetPath = path.join(GAME_DIR, 'export_presets.cfg');
  if (!fs.existsSync(presetPath)) fail(`缺少导出预设文件: ${presetPath}`);
  const lines = fs.readFileSync(presetPath, 'utf8').split(/\r?\n/);
  let block = '';
  for (let i = 0; i < lines.length; i++) {
    if (!/^\[preset\.\d+\]\s*$/.test(lines[i].trim())) continue;
    const parts = [];
    for (let j = i; j < lines.length; j++) {
      if (j > i && /^\[preset\.\d+\]\s*$/.test(lines[j].trim())) break;
      parts.push(lines[j]);
    }
    const text = parts.join('\n');
    if (new RegExp('^\\s*name="' + PRESET + '"\\s*$', 'm').test(text)) { block = text; break; }
  }
  if (!block) fail(`game/export_presets.cfg 中缺少名为 "${PRESET}" 的 Web 导出预设。`);
  if (!/^\s*platform="Web"\s*$/m.test(block)) fail(`导出预设 ${PRESET} 的 platform 不是 "Web"。`);
  const wantPath = `${OUT_REL}/index.html`;
  if (!block.includes(`export_path="${wantPath}"`)) {
    fail(`Web 导出预设 ${PRESET} 的 export_path 应为 "${wantPath}"。`);
  }
  if (QA_MODE) {
    if (!/^\s*custom_features="qa"\s*$/m.test(block)) fail('WebQA 导出预设必须声明 custom_features="qa"（只读 QA Bridge 仅在此构建启用）。');
  } else if (/^\s*custom_features="[^"]*qa/m.test(block)) {
    fail('生产 Web 导出预设不得包含 qa 特性；QA Bridge 只允许出现在 WebQA 构建。');
  }
}

function sha256(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

function listFiles(dir, prefix = '') {
  const out = [];
  for (const ent of fs.readdirSync(dir, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name))) {
    const rel = prefix ? `${prefix}/${ent.name}` : ent.name;
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) out.push(...listFiles(full, rel));
    else if (ent.isFile()) out.push(rel);
  }
  return out;
}

function gitInfo() {
  const head = run('git', ['rev-parse', 'HEAD'], { cwd: ROOT });
  const commit = (process.env.GIT_COMMIT || '').trim()
    || (!head.error && head.status === 0 ? head.stdout.trim() : '')
    || 'unknown';
  let dirty = null;
  if (commit !== 'unknown') {
    const st = run('git', ['status', '--porcelain', '--untracked-files=no'], { cwd: ROOT });
    if (!st.error && st.status === 0) dirty = st.stdout.trim().length > 0;
  }
  return { commit, dirty };
}

function main() {
  checkPreset();
  let godot = findGodot();
  godot.cmd = maybeUseWindowsConsole(godot.cmd);
  const { version, templateVersion } = detectGodotVersion(godot.cmd);
  const templatesDir = findTemplates(templateVersion);
  const templateZip = path.join(templatesDir, REQUIRED_TEMPLATE);

  fs.rmSync(OUT_DIR, { recursive: true, force: true });
  fs.mkdirSync(OUT_DIR, { recursive: true });

  const entryPath = path.join(OUT_DIR, 'index.html');
  console.log(`[build:web] Godot ${version} (${godot.source})`);
  console.log(`[build:web] 模板目录: ${templatesDir}`);
  console.log(`[build:web] 预设: ${PRESET}${QA_MODE ? '（QA 构建，含只读 __TUANZI_QA__，仅本地地址启用）' : '（生产构建，无 QA Bridge）'} -> ${path.relative(ROOT, entryPath)}`);
  const started = Date.now();
  const exp = run(godot.cmd, [
    '--headless',
    '--path', GAME_DIR,
    '--export-release', PRESET, entryPath,
  ], { cwd: ROOT, timeout: 600000 });
  if (exp.stdout.trim()) console.log(exp.stdout.trim());
  if (exp.stderr.trim()) console.error(exp.stderr.trim());
  if (exp.error) fail(`Godot 导出无法执行: ${exp.error.message}`);
  if (exp.status !== 0) fail(`Godot 导出失败（exit=${exp.status}）`);

  for (const req of ['index.html', 'index.wasm', 'index.pck']) {
    const p = path.join(OUT_DIR, req);
    if (!fs.existsSync(p) || fs.statSync(p).size === 0) {
      fail(`导出结束但缺少必要产物: ${req}`);
    }
  }

  const infoPath = path.join(OUT_DIR, 'build-info.json');
  const files = listFiles(OUT_DIR).filter((f) => f !== 'build-info.json');
  const artifacts = files.map((file) => {
    const buf = fs.readFileSync(path.join(OUT_DIR, file));
    return { file, bytes: buf.length, sha256: sha256(buf) };
  });
  const manifest = artifacts.map((a) => `${a.sha256}  ${a.file}\n`).join('');
  const { commit, dirty } = gitInfo();
  const info = {
    schema: 1,
    name: '朵朵的结合',
    preset: PRESET,
    qaBuild: QA_MODE,
    godotVersion: version,
    templateVersion,
    templateFile: REQUIRED_TEMPLATE,
    gitCommit: commit,
    gitDirty: dirty,
    builtAt: new Date().toISOString(),
    buildDurationMs: Date.now() - started,
    entry: 'index.html',
    totalBytes: artifacts.reduce((n, a) => n + a.bytes, 0),
    bundleSha256: sha256(manifest),
    artifacts,
  };
  fs.writeFileSync(infoPath, JSON.stringify(info, null, 2) + '\n', 'utf8');
  console.log(`[build:web] 产物 ${artifacts.length} 个，共 ${info.totalBytes} 字节`);
  console.log(`[build:web] bundleSha256=${info.bundleSha256}`);
  console.log(`[build:web] 构建信息: ${infoPath}`);
}

main();
