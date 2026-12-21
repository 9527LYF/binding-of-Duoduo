// 配置守卫：把原来的 verify_parity / verify_depth / verify_mechanics / verify_quality
// 合并为不依赖旧版 js/ 的静态守卫，守住当前配置、数据集合、接线点、资产覆盖包与去 IP 卫生。
// 用法: node qa/tools/config-guards.mjs [--perf qa/reports/web-perf/perf.json]
import fs from 'node:fs';
import path from 'node:path';
import { GAME_DIR, REPO_ROOT, TOOLS_DIR } from './env.mjs';
import { ART_TARGETS, REDRAW_KEYS } from './icon_art.mjs';

const fileCache = new Map();
function readRepo(p) {
	const file = path.join(REPO_ROOT, p);
	if (!fileCache.has(file)) fileCache.set(file, fs.readFileSync(file, 'utf8'));
	return fileCache.get(file);
}
const read = (p) => {
	const file = path.join(GAME_DIR, p);
	if (!fileCache.has(file)) fileCache.set(file, fs.readFileSync(file, 'utf8'));
	return fileCache.get(file);
};
const readTool = (name) => readRepo(path.join('qa', 'tools', name));
const exists = (p) => fs.existsSync(path.join(GAME_DIR, p));

const checks = [];
function add(name, ok, detail = '') {
	checks.push({ name, ok: !!ok, detail: String(detail) });
}

/* ---------------- 1. 数据集合与配置（原 parity） ---------------- */
const chars = read('data/characters.gd');
const items = read('data/items.gd');
const enemies = read('data/enemies.gd');
const curses = read('data/curses.gd');
const gameState = read('autoload/game_state.gd');
const cfg = read('autoload/config.gd');
const preset = read('export_presets.cfg');
const project = read('project.godot');

const charIds = [...chars.matchAll(/"id":\s*"([a-z]+)",\s*"name"/g)].map((m) => m[1]);
add('角色集合 = 朵朵/蓝豆/卷卷', JSON.stringify(charIds) === JSON.stringify(['duoduo', 'landou', 'juanjuan']), charIds.join(','));
add('角色显示名与旧 IP 名称清零',
	/\"name\":\s*\"朵朵\"/.test(chars) && /\"name\":\s*\"蓝豆\"/.test(chars) && /\"name\":\s*\"卷卷\"/.test(chars));

const itemIds = [...items.matchAll(/\{"id":\s*"([a-zA-Z]+)"/g)].map((m) => m[1]);
add('道具集合 = 18 且 id 唯一', itemIds.length === 18 && new Set(itemIds).size === 18, itemIds.length);

const enemyKeys = [...enemies.matchAll(/^\s*"([a-z0-9]+)":\s*\{/gm)].map((m) => m[1]);
add('敌人集合 = 16', enemyKeys.length === 16 && new Set(enemyKeys).size === 16, enemyKeys.length);
add('Boss 名称 = 泥沼巨像/霜铃守卫/熔核暴君',
	/"boss":\s*"泥沼巨像"/.test(enemies) && /"boss2":\s*"霜铃守卫"/.test(enemies) && /"boss3":\s*"熔核暴君"/.test(enemies));
const curseKeys = [...curses.matchAll(/^\s*"([a-z]+)":\s*\{/gm)].map((m) => m[1]);
add('楼层诅咒 = 4', curseKeys.length === 4, curseKeys.length);

const states = ['TITLE', 'PLAY', 'PAUSE', 'FLOOR', 'DEATH', 'WIN'];
const missingStates = states.filter((s) => !gameState.includes('ST_' + s + ' :='));
add('游戏状态 = 6', missingStates.length === 0, missingStates.join(','));

const baselineConsts = {
	MAX_FLOOR: 3, RAGE_MAX: 100, DINO_DURATION: 8, BOMB_FUSE: 1.25, BOMB_RADIUS: 52,
	BOMB_DMG: 6, CHEST_OPEN_DIST: 30, MAX_HEARTS: 12, ROOM_COLS: 17, ROOM_ROWS: 11,
};
const badConsts = [];
for (const [name, want] of Object.entries(baselineConsts)) {
	const m = new RegExp('const\\s+' + name + '\\s*:=\\s*([0-9.]+)').exec(cfg);
	if (!m || Number(m[1]) !== want) badConsts.push(`${name}=${m ? m[1] : '缺失'}`);
}
add('关键常量冻结基线一致', badConsts.length === 0, badConsts.join(','));
add('项目名为《朵朵的结合》', /config\/name="朵朵的结合"/.test(project));
add('Web 导出预设存在且输出到 build/web', /name="Web"/.test(preset)
	&& /platform="Web"/.test(preset) && /export_path="build\/web\/index\.html"/.test(preset));

/* ---------------- 2. 深潜四系统配置与接线（原 depth） ---------------- */
const syn = read('data/synergies.gd');
const aff = read('data/room_affixes.gd');
const trait = read('data/elite_traits.gd');
const keysOf = (s) => [...s.matchAll(/\{"key":\s*"([a-z]+)"/g)].map((m) => m[1]);
add('协同组数 = 8', keysOf(syn).length === 8, keysOf(syn).length);
add('房间词缀数 = 6', keysOf(aff).length === 6, keysOf(aff).length);
add('精英词缀数 = 4', keysOf(trait).length === 4, keysOf(trait).length);
const needs = [...syn.matchAll(/"need":\s*\[([^\]]+)\]/g)]
	.flatMap((m) => [...m[1].matchAll(/"([a-zA-Z]+)"/g)].map((x) => x[1]));
const badNeed = [...new Set(needs)].filter((id) => !itemIds.includes(id));
add('协同引用的道具 id 全部存在', badNeed.length === 0, badNeed.join(',') || `${new Set(needs).size} 个`);

const wires = [
	['systems/item_effects.gd', 'Depth.on_item_picked(p)'],
	['systems/combat.gd', 'Depth.on_kill(e)'],
	['systems/combat.gd', 'Depth.on_hurt()'],
	['systems/combat.gd', 'Depth.loot_mult()'],
	['scenes/entities/projectiles.gd', 'Depth.damage_mult()'],
	['scenes/entities/player.gd', 'Depth.move_mult()'],
	['scenes/entities/enemy.gd', 'EliteTraits.roll()'],
	['scenes/entities/enemy.gd', 'RoomAffixes.apply_spawn(room, e)'],
	['systems/dungeon_generator.gd', 'RoomAffixes.roll(floor_n)'],
	['scenes/main.gd', 'Depth.tick(dt)'],
	['scenes/main.gd', 'Depth.on_room_enter(room)'],
	['scenes/world_view.gd', 'EliteTraits.color(tr)'],
	['scenes/ui/hud.gd', 'Depth.grade()'],
	['autoload/game_state.gd', 'var bestCombo: int'],
];
for (const [f, needle] of wires) add(`接线 ${f} :: ${needle}`, read(f).includes(needle));

/* ---------------- 3. 玩法机制静态守卫（原 mechanics） ---------------- */
const mechConsts = ['LOCKED_CHEST_KEY_COST', 'SHOP_INTERACT_DIST',
	'BOSS_CORE_HP_RATIO', 'BOSS_CORE_DAMAGE_MULT', 'BOSS_WEAK_DURATION',
	'BOSS_PHASE_INVULN', 'BOSS_CORE_RESPAWN',
	'ROOM_COLS_VARIANTS', 'ROOM_ROWS_VARIANTS', 'ROOM_SIZE_BASE_CHANCE',
	'DOOR_T', 'DOOR_UNLOCK_T', 'DOOR_HINT_DIST',
	'QUALITY_PSEUDO_3D', 'DOOR_RECESS_W', 'RECESS_SPILL',
	'SHELL_FOOT_DARK', 'FLOOR_WARM', 'FLOOR_EDGE_DIM',
	'VIGNETTE_STRENGTH', 'AMBIENT_WARM'];
const missConst = mechConsts.filter((n) => !new RegExp('const\\s+' + n + '\\s*:=').test(cfg));
add('机制常量完整', missConst.length === 0, missConst.join(','));
add('推箱与生存房常量已移除', !cfg.includes('BOX_RADIUS') && !cfg.includes('PLATE_RADIUS') && !cfg.includes('SURVIVAL_'));

const pick = read('scenes/entities/pickups.gd');
add('统一交互与商店 E 确认', pick.includes('func try_interact') && pick.includes('func try_buy_shop_item')
	&& pick.includes('Config.SHOP_INTERACT_DIST'));
add('商店无自动扣款', !pick.includes('p["coins"] = int(p["coins"]) - int(it["price"])'));
add('上锁箱消费钥匙与奖励升级', pick.includes('"locked", false') && pick.includes('Config.LOCKED_CHEST_KEY_COST')
	&& pick.includes('需要 %d 把钥匙'));
add('压板机关已移除', !pick.includes('func update_mechanism'));

const player = read('scenes/entities/player.gd');
add('统一交互接线', player.includes('PickupSystem.try_interact(p)'));
add('推箱逻辑已移除', !player.includes('func _try_push'));

const gen = read('systems/dungeon_generator.gd');
add('房间尺寸下沉与固定基线', gen.includes('static func room_cols') && gen.includes('static func room_rows')
	&& gen.includes('"cols": cols') && gen.includes('"rows": rows')
	&& gen.includes('type == "start" or type == "boss"')
	&& gen.includes('Config.ROOM_COLS_VARIANTS') && gen.includes('Config.ROOM_ROWS_VARIANTS')
	&& gen.includes('resize_room(farthest, Config.ROOM_COLS, Config.ROOM_ROWS)'));
add('门格按房间尺寸计算', gen.includes('static func door_cell') && !gen.includes('const DOOR_CELLS'));
add('生存房与推箱房生成已移除', !gen.includes('"survival"') && !gen.includes('"pushbox"')
	&& !gen.includes('"boxes": []') && !gen.includes('"mechanism": {'));
add('精英房仍保留', gen.includes('"elite"'));

const main = read('scenes/main.gd');
add('生存房逻辑已彻底移除', !main.includes('_update_survival') && !main.includes('"survival"') && !main.includes('生存'));
add('过门两段式时序', main.includes('func _begin_room_transition') && main.includes('func _advance_door_transition')
	&& main.includes('GameState.doorPhase = "out"') && main.includes('GameState.doorPhase = "in"'));
add('进房布置按房间尺寸取用', main.includes('DungeonGenerator.room_w(room)') && main.includes('DungeonGenerator.room_h(room)'));
add('精英房布置', main.includes('EliteTraits.init_traits(ee)'));
add('推箱房布置已移除', !main.includes('"pushbox":') && !main.includes('update_mechanism(dt)'));
add('主循环保持单步 _process', main.includes('func _process(delta: float)') && !main.includes('func _physics_process'));

const depth = read('systems/depth.gd');
add('连击里程碑 5/10/20', depth.includes('func _grant_milestone') && depth.includes('c != 5 and c != 10 and c != 20')
	&& depth.includes('GameState.draws.append') && depth.includes('"kind": "key"'));
add('连击断裂反馈', depth.includes('func _break_feedback') && depth.includes('连击超时') && depth.includes('连击中断'));

const combat = read('systems/combat.gd');
add('Boss 核心与无敌闸门', combat.includes('phaseInvuln') && combat.includes('coreActive')
	&& combat.includes('BOSS_CORE_DAMAGE_MULT') && combat.includes('weakT'));
add('清房解锁与生存房闸门移除', combat.includes('r["unlockT"] = Config.DOOR_UNLOCK_T') && !combat.includes('survival'));

const enemy = read('scenes/entities/enemy.gd');
add('Boss 核心初始化与预警驱动', enemy.includes('func _update_boss_telegraph') && enemy.includes('coreMaxHp')
	&& enemy.includes('BOSS_PHASE_INVULN') && enemy.includes('telegraphKind'));

const world = read('scenes/world_view.gd');
add('Boss 读招绘制接线', ['_draw_boss_telegraph()', '_draw_boss_core()'].every((f) => world.includes(f)));
add('推箱绘制已移除', !world.includes('func _draw_boxes') && !world.includes('func _draw_mechanism'));
add('门框与过门视觉接线', world.includes('func _draw_doors') && world.includes('func _draw_one_door')
	&& world.includes('func _draw_wall_lip') && world.includes('_draw_door_wipe')
	&& world.includes('GameState.doorPhase') && world.includes('Config.DOOR_HINT_DIST'));
add('地板底图按房间尺寸缓存', world.includes('func _floor_bg(floor_n: int, dv: int, cols: int, rows: int)'));
add('暖石地窖外壳与嵌入式门洞接线', world.includes('func _room_shell') && world.includes('func _door_recess')
	&& world.includes('_shell_bgs') && world.includes('_recess_bgs')
	&& world.includes('Config.QUALITY_PSEUDO_3D')
	&& !world.includes('_draw_door_bars') && !world.includes('TUNNEL_W'));
add('换层视觉缓存失效接线', world.includes('EventBus.floor_enter.connect(_on_floor_enter)')
	&& world.includes('func _on_floor_enter'));
add('全局箱子数组已移除', !gameState.includes('var boxes: Array = []') && !gameState.includes('boxes = []'));

const hud = read('scenes/ui/hud.gd');
add('生存倒计时已移除', !hud.includes('生存挑战') && !hud.includes('survival'));
add('进房房型提示接线', hud.includes('func _draw_room_toast') && hud.includes('_draw_room_toast()'));
add('标题画面使用新名《朵朵的结合》', hud.includes('_outline("朵朵的结合"'));
add('玩家精灵键随角色 id 切换',
	world.includes('key = "heroLandou"') && world.includes('key = "heroJuanjuan"')
	&& hud.includes('key = "heroLandou"') && hud.includes('key = "heroJuanjuan"'));

/* ---------------- 4. 画质资产与接线（原 quality） ---------------- */
add('Web canvas 像素锐化注入', /head_include=.*image-rendering:pixelated/.test(preset));
const qc = ['QUALITY_ENABLED', 'QUALITY_HD_SPRITES', 'QUALITY_PIXEL_SNAP',
	'QUALITY_GLOW_RES', 'QUALITY_TRAIL_GAP', 'QUALITY_TRAIL_CAP',
	'QUALITY_TINT_ALPHA', 'QUALITY_HITSTOP', 'QUALITY_ACTOR_ANIM',
	'QUALITY_PSEUDO_3D', 'VIGNETTE_STRENGTH', 'AMBIENT_WARM'];
const missingQc = qc.filter((n) => !new RegExp('const\\s+' + n + '\\s*:=').test(cfg));
add('画质常量', missingQc.length === 0, missingQc.join(','));

const baseMap = JSON.parse(read('assets/sprites/sprites.json'));
const hdMap = JSON.parse(read('assets/sprites_hd/sprites.json'));
const baseKeys = Object.keys(baseMap);
const missingHd = baseKeys.filter((k) => !hdMap[k]);
add('精修覆盖包索引完整', missingHd.length === 0, `基线 ${baseKeys.length} / 覆盖 ${Object.keys(hdMap).length} / 缺失 ${missingHd.length}`);
add('基线索引 = 109 且键唯一', baseKeys.length === 109 && new Set(baseKeys).size === 109, baseKeys.length);

const hdDir = path.join(GAME_DIR, 'assets/sprites_hd');
const hearts = ['heartFull', 'heartEmpty', 'heartItem'];
const missingHeart = hearts.filter((k) => !hdMap[k] || !exists(path.join('assets/sprites_hd', hdMap[k].file)));
add('心形三态资产', missingHeart.length === 0, missingHeart.join(','));

const redraw = JSON.parse(read('assets/sprites_hd/redraw_report.json'));
const changed = redraw.rows.filter((r) => {
	if (!baseMap[r.key] || !hdMap[r.key]) return false;
	const a = path.join(GAME_DIR, 'assets', 'sprites', baseMap[r.key].file);
	const b = path.join(hdDir, hdMap[r.key].file);
	return fs.existsSync(a) && fs.existsSync(b) && !fs.readFileSync(a).equals(fs.readFileSync(b));
});
const sizeOK = redraw.rows.every((r) => baseMap[r.key] && hdMap[r.key] && (() => {
	const target = ART_TARGETS[r.key] || [baseMap[r.key].w, baseMap[r.key].h];
	return hdMap[r.key].w === target[0] && hdMap[r.key].h === target[1];
})());
add('关键图标与角色门已重画且尺寸合规', redraw.rows.length >= 41 && changed.length === redraw.rows.length && sizeOK,
	`报告 ${redraw.rows.length} / 实际变更 ${changed.length}`);
add('重画清单覆盖全部重画键', [...REDRAW_KEYS].every((k) => redraw.rows.some((r) => r.key === k)), REDRAW_KEYS.size);

const heroKeys = Object.keys(ART_TARGETS).filter((k) => k.startsWith('hero'));
const heroOK = heroKeys.length === 12 && heroKeys.every((k) => redraw.rows.some((r) => r.key === k)
	&& hdMap[k] && hdMap[k].w === 24 && hdMap[k].h === 26);
const doorOK = ['doorClosed', 'doorOpen'].every((k) => redraw.rows.some((r) => r.key === k)
	&& hdMap[k] && hdMap[k].w === 28 && hdMap[k].h === 60);
add('角色 24x26 与门 28x60 高分辨率资产', heroOK && doorOK, `角色 ${heroKeys.length} / 门 2`);

const alphaMask = (key) => {
	const buf = fs.readFileSync(path.join(hdDir, `${key}.png`));
	// 直接按 PNG 解析太重，这里读取覆盖包文件的 IHDR + 索引记录，剪影对比由 hero_art_qa.mjs 实测。
	return buf.length;
};
const heroMasks = ['heroDuoduo_0', 'heroLandou_0', 'heroJuanjuan_0'].map(alphaMask);
add('三角色覆盖包文件存在且非空', heroMasks.every((n) => n > 80), heroMasks.join('/'));

const iconArt = readTool('icon_art.mjs');
const redrawTool = readTool('redraw_icons.mjs');
const refine = readTool('refine_sprites.mjs');
add('重画资产可复现', iconArt.includes('export function drawIcon')
	&& iconArt.includes('heroDuoduo') && iconArt.includes('heroLandou') && iconArt.includes('heroJuanjuan')
	&& redrawTool.includes('REDRAW_KEYS') && refine.includes('./icon_art.mjs'));

const factory = read('autoload/sprite_factory.gd');
add('精灵工厂覆盖与回退', factory.includes('HD_DIR') && factory.includes('BASE_DIR') && factory.includes('_dir = BASE_DIR'));

add('世界层柔光与光晕接线', world.includes('QUALITY_GLOW_RES') && world.includes('"glow":') && world.includes('EliteTraits.color(tr)'));
add('角色与敌人生动动效接线', world.includes('func _actor_bob') && world.includes('func _actor_stretch')
	&& world.includes('func _draw_blink') && world.includes('deadAt'));
add('伪三维暖光暗角接线', world.includes('_vignette3d') && world.includes('Config.VIGNETTE_STRENGTH')
	&& world.includes('Config.AMBIENT_WARM') && world.includes('func _draw_lights'));
const fx = read('scenes/fx/effects.gd');
add('特效工厂接线', fx.includes('func tear_trail') && fx.includes('func hit_impact'));
add('顿帧主循环接线', main.includes('GameState.hitstop > 0.0'));
add('心形整数像素绘制', hud.includes('roundf(13.0 * 2.3)') && hud.includes('roundf(12.0 * 2.3)'));

const perfArg = process.argv.indexOf('--perf');
if (perfArg >= 0) {
	const perfPath = path.resolve(process.argv[perfArg + 1] || '');
	if (!fs.existsSync(perfPath)) {
		add('帧率阈值', false, `文件不存在: ${perfPath}`);
	} else {
		const data = JSON.parse(fs.readFileSync(perfPath, 'utf8'));
		const modes = ['idle', 'play', 'testmode'];
		const bad = modes.filter((m) => !data[m] || Number(data[m].fps) < 50);
		add('帧率阈值 ≥50fps', bad.length === 0,
			bad.length ? bad.map((m) => `${m}=${data[m] && data[m].fps}`).join(',')
				: modes.map((m) => `${m}=${Number(data[m].fps).toFixed(1)}`).join(' '));
	}
}

/* ---------------- 5. 去 IP 与仓库卫生 ---------------- */
// 旧 IP 词以 base64 存放，避免扫描器/仓库文本里出现可被检索的旧词本身；命中即失败。
const OLD_IP_B64 = [
	'cGVwcGE=', 'Z2Vvcmdl', 'c3V6eQ==', 'cGlnXHMqZHVuZ2Vvbg==', 'cGlnLWR1bmdlb24=',
	'5L2p5aWH', '5LmU5rK7', '6IuP6KW/', '5oGQ6b6Z5YWI55Sf', '54yq5aaI5aaI',
	'5rOw6L+q', '5bCP54yq5Zyw54mi', '5L2p5aWH5Zyw54mi',
];
const forbiddenRe = new RegExp(OLD_IP_B64.map((b) => Buffer.from(b, 'base64').toString('utf8')).join('|'), 'i');
const SKIP_DIRS = new Set(['.git', 'node_modules', '.godot', 'build', 'reports']);
const TEXT_EXT = new Set(['.gd', '.mjs', '.js', '.json', '.md', '.txt', '.cfg', '.godot', '.svg', '.yml', '.yaml', '.gitignore', '.gitattributes']);
const hits = [];
const nameHits = [];
const isaacHits = [];
// 致敬短语只在这里以 base64 出现，避免公开源码中检索到该英文名。
const ISAAC_PHRASE = Buffer.from('aW5zcGlyZWQgYnkgVGhlIEJpbmRpbmcgb2YgSXNhYWM=', 'base64').toString('utf8');
const ISAAC_RE = new RegExp('\\b' + Buffer.from('SXNhYWM=', 'base64').toString('utf8') + '\\b|\\u4ee5\\u6492', 'i');
function scanDir(dir) {
	for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
		if (SKIP_DIRS.has(ent.name)) continue;
		const full = path.join(dir, ent.name);
		const rel = path.relative(REPO_ROOT, full).replace(/\\/g, '/');
		if (ent.isDirectory()) { scanDir(full); continue; }
		if (forbiddenRe.test(rel)) nameHits.push(rel);
		const ext = path.extname(ent.name).toLowerCase();
		const isDot = ent.name === '.gitignore' || ent.name === '.gitattributes';
		if (!TEXT_EXT.has(ext) && !isDot) continue;
		if (ext === '.json' && /assets\/(sprites|sprites_hd)\//.test(rel)) continue; // 键名已由下方资产检查覆盖
		const txt = fs.readFileSync(full, 'utf8');
		if (rel !== 'README.md' && ISAAC_RE.test(txt)) isaacHits.push(rel);
		txt.split(/\r?\n/).forEach((line, i) => {
			if (forbiddenRe.test(line)) hits.push(`${rel}:${i + 1}: ${line.trim().slice(0, 120)}`);
		});
	}
}
for (const ent of fs.readdirSync(REPO_ROOT, { withFileTypes: true })) {
	if (SKIP_DIRS.has(ent.name)) continue;
	const full = path.join(REPO_ROOT, ent.name);
	if (ent.isDirectory()) scanDir(full);
	else {
		if (forbiddenRe.test(ent.name)) nameHits.push(ent.name);
		const ext = path.extname(ent.name).toLowerCase();
		if (TEXT_EXT.has(ext) || ent.name === '.gitignore' || ent.name === '.gitattributes') {
			const txt = fs.readFileSync(full, 'utf8');
			if (ent.name !== 'README.md' && ISAAC_RE.test(txt)) isaacHits.push(ent.name);
			txt.split(/\r?\n/).forEach((line, i) => {
				if (forbiddenRe.test(line)) hits.push(`${ent.name}:${i + 1}: ${line.trim().slice(0, 120)}`);
			});
		}
	}
}
add('公开文本旧 IP 关键词命中 = 0', hits.length === 0, hits.slice(0, 8).join(' | '));
add('公开文件名旧 IP 关键词命中 = 0', nameHits.length === 0, nameHits.slice(0, 8).join(' | '));
const assetKeys = [...Object.keys(baseMap), ...Object.keys(hdMap)];
add('精灵索引键旧 IP 关键词命中 = 0', !assetKeys.some((k) => forbiddenRe.test(k)));

const requiredDocs = ['README.md', 'docs/ai-usage.md', 'docs/asset-sources.md', 'docs/architecture.md',
	'docs/qa/test-plan.md', 'docs/qa/test-cases.md', 'docs/qa/bug-report.md', 'docs/qa/quality-report.md',
	'docs/determinism.md', 'scripts/build_web.mjs', 'package.json', '.gitignore', '.gitattributes'];
const missingDocs = requiredDocs.filter((p) => !fs.existsSync(path.join(REPO_ROOT, p)));
add('文档与构建入口存在', missingDocs.length === 0, missingDocs.join(','));

const readmePath = path.join(REPO_ROOT, 'README.md');
const readmeTxt = fs.existsSync(readmePath) ? fs.readFileSync(readmePath, 'utf8') : '';
const phraseCount = readmeTxt.split(ISAAC_PHRASE).length - 1;
const readmeRest = readmeTxt.split(ISAAC_PHRASE).join('');
add('README 致敬仅一句 inspired by', phraseCount === 1 && !ISAAC_RE.test(readmeRest), `出现 ${phraseCount} 次`);
add('致敬词仅出现在 README 致敬句', isaacHits.length === 0, isaacHits.slice(0, 8).join(' | '));

const fontDir = path.join(GAME_DIR, 'assets', 'font');
const fontFiles = fs.readdirSync(fontDir);
const FONT_FILE = 'fusion-pixel-12px-proportional-zh_hans.ttf';
const badFonts = fontFiles.filter((n) => n.toLowerCase().endsWith('.ttf') && n !== FONT_FILE);
const fontGd = read('systems/bitmap_font.gd');
add('字体：SimHei 已移除且使用 Fusion Pixel 开源字体',
	badFonts.length === 0 && fontFiles.includes(FONT_FILE) && fontFiles.includes('FusionPixel-OFL.txt')
	&& fs.existsSync(path.join(fontDir, 'NOTICE.md'))
	&& fontGd.includes(FONT_FILE) && !fontGd.includes('SimHei'),
	badFonts.length ? `多余字体: ${badFonts.join(',')}` : FONT_FILE);

/* ---------------- 输出 ---------------- */
let failed = 0;
for (const c of checks) {
	console.log(`${c.ok ? 'OK  ' : 'FAIL'} ${c.name}${c.detail ? '  [' + c.detail + ']' : ''}`);
	if (!c.ok) failed++;
}
console.log(failed === 0
	? `\n配置守卫通过：${checks.length}/${checks.length}`
	: `\n配置守卫失败 ${failed} 项`);
process.exitCode = failed ? 1 : 0;
