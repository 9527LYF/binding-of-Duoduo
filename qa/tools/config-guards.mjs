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
const floorsGd = read('data/floors.gd');
const roomsGd = read('data/rooms.gd');
const preset = read('export_presets.cfg');
const project = read('project.godot');
const quickCi = readRepo('scripts/ci/quick.mjs');

const charIds = [...chars.matchAll(/"id":\s*"([a-z]+)",\s*"name"/g)].map((m) => m[1]);
add('角色集合 = 朵朵/蓝豆/卷卷/糖糖（隐藏）', JSON.stringify(charIds) === JSON.stringify(['duoduo', 'landou', 'juanjuan', 'tangtang']), charIds.join(','));
const godotImportStep = quickCi.indexOf("push(runStep('godot-import', 'scripts/cli/godot_import.mjs'));");
const runtimeSuites = quickCi.indexOf("for (const suite of ['unit', 'scene', 'boss', 'perf'])");
add('quick CI imports Godot before runtime suites', godotImportStep >= 0 && runtimeSuites > godotImportStep);
add('角色显示名与旧 IP 名称清零',
	/\"name\":\s*\"朵朵\"/.test(chars) && /\"name\":\s*\"蓝豆\"/.test(chars) && /\"name\":\s*\"卷卷\"/.test(chars) && /\"name\":\s*\"糖糖\"/.test(chars));

const itemIds = [...items.matchAll(/\{"id":\s*"([a-zA-Z]+)"/g)].map((m) => m[1]);
add('道具集合 = 80 且 id 唯一（P6 扩充池道具）', itemIds.length === 80 && new Set(itemIds).size === 80, itemIds.length);

const enemyKeys = [...enemies.matchAll(/^\s*"([a-z0-9]+)":\s*\{/gm)].map((m) => m[1]);
add('敌人集合 = 19', enemyKeys.length === 19 && new Set(enemyKeys).size === 19, enemyKeys.length);
add('Boss 名称 = 泥沼巨像/霜铃守卫/熔核暴君/腐沼巨蟾/霜羽雪鸮/熔心炎兽',
	['泥沼巨像', '霜铃守卫', '熔核暴君', '腐沼巨蟾', '霜羽雪鸮', '熔心炎兽'].every((n) => enemies.includes(`"${n}"`)));
const curseKeys = [...curses.matchAll(/^\s*"([a-z]+)":\s*\{/gm)].map((m) => m[1]);
add('楼层诅咒 = 4', curseKeys.length === 4, curseKeys.length);

const states = ['TITLE', 'SELECT', 'PLAY', 'PAUSE', 'FLOOR', 'DEATH', 'WIN'];
const missingStates = states.filter((s) => !gameState.includes('ST_' + s + ' :='));
add('游戏状态 = 7', missingStates.length === 0, missingStates.join(','));

const baselineConsts = {
	RAGE_MAX: 100, DINO_DURATION: 5, BOMB_FUSE: 1.25, BOMB_RADIUS: 52,
	BOMB_DMG: 6, CHEST_OPEN_DIST: 30, MAX_HEARTS: 12, MAX_RED_HALF: 24, SOUL_CAP_HALF: 12, ROOM_COLS: 17, ROOM_ROWS: 11,
	RUN_POOL_SIZE: 36, SOUL_DROP_ROOM_CLEAR_CHANCE: 0.08, SOUL_DROP_ELITE_CHANCE: 0.35, SHOP_REROLL_COST: 5,
};
const badConsts = [];
for (const [name, want] of Object.entries(baselineConsts)) {
	const m = new RegExp('const\\s+' + name + '\\s*:=\\s*([0-9.]+)').exec(cfg);
	if (!m || Number(m[1]) !== want) badConsts.push(`${name}=${m ? m[1] : '缺失'}`);
}
add('关键常量冻结基线一致', badConsts.length === 0, badConsts.join(','));
add('P3-A 楼层总数从 Floors 表派生 = 6',
	/const MAX_FLOOR := Floors\.MAX_FLOOR/.test(cfg) && /const MAX_FLOOR := 6/.test(floorsGd)
	&& (floorsGd.match(/"floorIndex":/g) || []).length === 6, `Floors=${(floorsGd.match(/"floorIndex":/g) || []).length}`);
add('项目名为《朵朵的结合》', /config\/name="朵朵的结合"/.test(project));
add('Web 导出预设存在且输出到 build/web', /name="Web"/.test(preset)
	&& /platform="Web"/.test(preset) && /export_path="build\/web\/index\.html"/.test(preset));

/* ---------------- 2. 深潜四系统配置与接线（原 depth） ---------------- */
const syn = read('data/synergies.gd');
const aff = read('data/room_affixes.gd');
const trait = read('data/elite_traits.gd');
const keysOf = (s) => [...s.matchAll(/\{"key":\s*"([a-z_]+)"/g)].map((m) => m[1]);
add('协同组数 = 36', keysOf(syn).length === 36, keysOf(syn).length);
add('房间词缀数 = 7', keysOf(aff).length === 7, keysOf(aff).length);
add('精英词缀数 = 4', keysOf(trait).length === 4, keysOf(trait).length);
const needs = [...syn.matchAll(/"need":\s*\[([^\]]+)\]/g)]
	.flatMap((m) => [...m[1].matchAll(/"([a-zA-Z]+)"/g)].map((x) => x[1]));
const badNeed = [...new Set(needs)].filter((id) => !itemIds.includes(id));
add('协同引用的道具 id 全部存在', badNeed.length === 0, badNeed.join(',') || `${new Set(needs).size} 个`);

const wires = [
	['systems/item_effects.gd', 'Depth.on_item_picked(p, info)'],
	['systems/item_effects.gd', 'BuildResolver.resolve(p)'],
	['systems/combat.gd', 'BuildResolver.dispatch'],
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
	&& depth.includes('Combat.spawn_draw("red"') && depth.includes('Combat.spawn_pickup("key"'));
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
	chars.includes('"heroLandou"') && chars.includes('"heroJuanjuan"') && chars.includes('"heroTangtang"')
	&& world.includes('Characters.hero_key(String(p["id"]))')
	&& hud.includes('Characters.hero_key(String(c["id"]))'));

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
add('基线索引 = 338 且键唯一（含 8 组角色 12 帧/19 组敌人 6 帧、80 个池道具图标与契约商人 NPC）', baseKeys.length === 338 && new Set(baseKeys).size === 338, baseKeys.length);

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
const NEW_ITEM_ICON_KEYS = ['itemIcons_blink', 'itemIcons_purify', 'itemIcons_nova', 'itemIcons_sprout', 'itemIcons_orbit', 'itemIcons_souljar',
	'itemIcons_mint', 'itemIcons_turret', 'itemIcons_lullaby', 'itemIcons_snowbloom', 'itemIcons_luckycat', 'itemIcons_magnet',
	'itemIcons_soulshard', 'itemIcons_knockback', 'itemIcons_battery', 'itemIcons_guard', 'itemIcons_spike', 'itemIcons_coil', 'dealKeeper',
	'itemIcons_echo', 'itemIcons_splash', 'itemIcons_ricochet', 'itemIcons_bigtear', 'itemIcons_soulbloom', 'itemIcons_soulprism',
	'itemIcons_soulcage', 'itemIcons_frenzy', 'itemIcons_jackpot', 'itemIcons_moss', 'itemIcons_slowfield', 'itemIcons_greedy',
	'itemIcons_slingshot', 'itemIcons_luckyboot', 'itemIcons_bandage', 'itemIcons_soulamber', 'itemIcons_crit', 'itemIcons_claw',
	'itemIcons_syrup', 'itemIcons_pepper', 'itemIcons_frostskin', 'itemIcons_blastpowder', 'itemIcons_keyring', 'itemIcons_scrapmetal',
	'itemIcons_meat', 'itemIcons_miser', 'itemIcons_berserk', 'itemIcons_focus', 'itemIcons_fan', 'itemIcons_spikeball',
	'itemIcons_boulder', 'itemIcons_magnetite', 'itemIcons_leech', 'itemIcons_gilded', 'itemIcons_capacitor', 'itemIcons_aegis',
	'itemIcons_sprayfan', 'itemIcons_syrupspeed', 'itemIcons_mudtrap', 'itemIcons_holywater', 'itemIcons_ironhide', 'itemIcons_goldmagnet',
	'itemIcons_bombfruit', 'itemIcons_soulpact'];
const oldRedrawRows = redraw.rows.filter((r) => !NEW_ITEM_ICON_KEYS.includes(r.key));
const oldChanged = changed.filter((r) => !NEW_ITEM_ICON_KEYS.includes(r.key));
add('关键图标与角色门已重画且尺寸合规', redraw.rows.length >= 84 && oldChanged.length === oldRedrawRows.length && sizeOK,
	`报告 ${redraw.rows.length} / 旧键实际变更 ${oldChanged.length}/${oldRedrawRows.length} / 新图标 63（基线即 PD-16 画法，与 HD 字节相同）`);
add('重画清单覆盖全部重画键', [...REDRAW_KEYS].every((k) => redraw.rows.some((r) => r.key === k)), REDRAW_KEYS.size);

const heroKeys = Object.keys(ART_TARGETS).filter((k) => k.startsWith('hero'));
const heroOK = heroKeys.length === 96 && heroKeys.every((k) => redraw.rows.some((r) => r.key === k)
	&& hdMap[k] && hdMap[k].w === 24 && hdMap[k].h === 26);
const doorOK = ['doorClosed', 'doorOpen'].every((k) => redraw.rows.some((r) => r.key === k)
	&& hdMap[k] && hdMap[k].w === 28 && hdMap[k].h === 60);
add('角色 24x26（12 帧/朝向）与门 28x60 高分辨率资产', heroOK && doorOK, `角色 ${heroKeys.length} / 门 2`);
add('角色 12 帧 / 敌人 6 帧序列帧资产（角色含待机/攻击蓄力/倒地扩展帧）', (() => {
	const bases = ['heroDuoduo', 'heroDuoduoF', 'heroLandou', 'heroLandouF', 'heroJuanjuan', 'heroJuanjuanF', 'heroTangtang', 'heroTangtangF',
		'piglet', 'ducky', 'bird', 'wolf', 'snail', 'frog', 'spider', 'bat', 'wraith', 'golem',
		'cinder', 'imp', 'magma', 'boss', 'boss2', 'boss3', 'boss4', 'boss5', 'boss6'];
	const missing = [];
	const dup = [];
	for (const base of bases) {
		const set = new Set();
		const fcount = base.startsWith('hero') ? 12 : 6;
		for (const f of Array.from({ length: fcount }, (_, i) => i)) {
			const key = `${base}_${f}`;
			if (!baseMap[key] || !hdMap[key]) { missing.push(key); continue; }
			const p1 = path.join(GAME_DIR, 'assets', 'sprites', baseMap[key].file);
			const p2 = path.join(hdDir, hdMap[key].file);
			if (!fs.existsSync(p1) || !fs.existsSync(p2)) { missing.push(key); continue; }
			set.add(fs.readFileSync(p2).toString('base64'));
		}
		if (set.size < fcount) dup.push(`${base}:${set.size}/${fcount}`);
	}
	add._actorFrames = { missing, dup };
	return missing.length === 0 && dup.length === 0;
})(), `${(add._actorFrames || {}).missing?.length || 0} 缺失 / ${(add._actorFrames || {}).dup?.length || 0} 重复`);
add('角色/敌人序列帧播放接线（角色 0..11 / 敌人 0..5）',
	world.includes('func _enemy_frame') && world.includes('func _player_frame')
	&& world.includes('dead_f > 0.0 or flash > 0.35') && world.includes('return 4') && world.includes('% 4'));

const alphaMask = (key) => {
	const buf = fs.readFileSync(path.join(hdDir, `${key}.png`));
	// 直接按 PNG 解析太重，这里读取覆盖包文件的 IHDR + 索引记录，剪影对比由 hero_art_qa.mjs 实测。
	return buf.length;
};
const heroMasks = ['heroDuoduo_0', 'heroLandou_0', 'heroJuanjuan_0', 'heroTangtang_0'].map(alphaMask);
add('四角色覆盖包文件存在且非空', heroMasks.every((n) => n > 80), heroMasks.join('/'));

const iconArt = readTool('icon_art.mjs');
const redrawTool = readTool('redraw_icons.mjs');
const refine = readTool('refine_sprites.mjs');
add('重画资产可复现', iconArt.includes('export function drawIcon')
	&& iconArt.includes('heroDuoduo') && iconArt.includes('heroLandou') && iconArt.includes('heroJuanjuan')
	&& iconArt.includes('heroTangtang')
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
		// GitHub-hosted runner 无 GPU、SwiftShader 软件渲染且 CPU 共享：web_perf.mjs 在该环境
		// 写 gateAdvisory=true，不套用开发机参考环境的绝对 50fps 阈值，但仍要求 0 错误、
		// 三种模式都采到帧（见 docs/qa/quality-report.md §12）。
		if (data.gateAdvisory === true) {
			const noFrames = modes.filter((m) => !data[m] || !(Number(data[m].frames) > 0));
			add('hosted CI 帧率仅记录（不作绝对门禁）',
				data.pass === true && data.errors === 0 && noFrames.length === 0,
				noFrames.length ? noFrames.join(',') + ' 未采到帧'
					: modes.map((m) => `${m}=${Number(data[m].fps).toFixed(1)}`).join(' '));
		} else {
			const bad = modes.filter((m) => !data[m] || Number(data[m].fps) < 50);
			add('帧率阈值 ≥50fps', bad.length === 0,
				bad.length ? bad.map((m) => `${m}=${data[m] && data[m].fps}`).join(',')
					: modes.map((m) => `${m}=${Number(data[m].fps).toFixed(1)}`).join(' '));
		}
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

/* ---------------- 6. P1 确定性核心 / 回放 / QA Bridge ---------------- */
const GD_FILES = [];
(function walkGame(dir) {
	for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
		if (ent.isDirectory()) {
			if (['.godot', 'build', 'node_modules'].includes(ent.name)) continue;
			walkGame(path.join(dir, ent.name));
		} else if (ent.name.endsWith('.gd')) {
			GD_FILES.push(path.join(dir, ent.name));
		}
	}
})(GAME_DIR);
const gdText = new Map(GD_FILES.map((f) => [path.relative(GAME_DIR, f).replace(/\\/g, '/'), fs.readFileSync(f, 'utf8')]));
const gdLines = (rel) => (gdText.get(rel) || '').split(/\r?\n/);
const hasGd = (rel) => gdText.has(rel);
const readFile = (p) => fs.readFileSync(p, 'utf8');
function countMatches(re) {
	let n = 0;
	for (const txt of gdText.values()) {
		const m = txt.match(re);
		if (m) n += m.length;
	}
	return n;
}
function linesMatching(source) {
	const out = [];
	for (const [rel, txt] of gdText) {
		txt.split(/\r?\n/).forEach((line, i) => {
			const re = new RegExp(source.source, source.flags.replace('g', ''));
			if (re.test(line)) out.push({ rel, line: i + 1, text: line.trim().slice(0, 100) });
		});
	}
	return out;
}
const mainGd = gdText.get('scenes/main.gd') || '';
const controlsGd = gdText.get('autoload/controls.gd') || '';
const rngGd = gdText.get('autoload/rng.gd') || '';
const stateGd = gdText.get('autoload/game_state.gd') || '';
const bridgeGd = gdText.get('autoload/qa_bridge.gd') || '';

add('P1 随机：math_random / seed_run 已清除', countMatches(/math_random|seed_run/g) === 0, `命中 ${countMatches(/math_random|seed_run/g)}`);
add('P1 随机：玩法代码无引擎直接随机调用（仅 rng.gd 白名单）',
	linesMatching(/(?<![.\w])(randf|randi|randi_range|randomize)\s*\(|RandomNumberGenerator\.new\s*\(/).filter((h) => h.rel !== 'autoload/rng.gd').length === 0,
	linesMatching(/(?<![.\w])(randf|randi|randi_range|randomize)\s*\(|RandomNumberGenerator\.new\s*\(/).filter((h) => h.rel !== 'autoload/rng.gd').slice(0, 3).map((h) => `${h.rel}:${h.line}`).join(','));
const noStreamRand = linesMatching(/Rng\.(?:rand|randf|chance|frnd|rnd|irnd|randi_range|pick)\(\s*(?!")/);
add('P1 随机：所有 Rng 随机调用显式传入命名流', noStreamRand.length === 0, noStreamRand.slice(0, 3).map((h) => `${h.rel}:${h.line}`).join(','));
const PRESENTATION_FILES = new Set(['autoload/rng.gd', 'autoload/audio_director.gd', 'autoload/game_state.gd', 'scenes/fx/effects.gd']);
const presentationHits = linesMatching(/"presentation"/).filter((h) => !PRESENTATION_FILES.has(h.rel));
add('P1 随机：presentation 流只出现在表现白名单文件', presentationHits.length === 0, presentationHits.slice(0, 3).map((h) => `${h.rel}:${h.line}`).join(','));
add('P1 随机：命名流清单与 SHA-256 域分隔派生',
	/const STREAMS := \["generation", "combat", "loot", "bot", "presentation"\]/.test(rngGd)
	&& rngGd.includes('const DIGEST_STREAMS := ["generation", "combat", "loot"]')
	&& rngGd.includes('"duoduo/rng/v1/"') && rngGd.includes('HashingContext.new()')
	&& rngGd.includes('func reset_run(seed_value: int)') && rngGd.includes('func state_snapshot()')
	&& rngGd.includes('func churn_presentation(count: int)'));

add('P1 开局：显式种子入口 + 每局重置逻辑 ID/计数器',
	stateGd.includes('func new_run(char_id: String, run_seed: int = -1, cfg: Dictionary = {})')
	&& stateGd.includes('Rng.reset_run(seed)') && stateGd.includes('func next_id() -> int')
	&& stateGd.includes('next_id_counter = 0') && stateGd.includes('Depth.reset_run()')
	&& stateGd.includes('Rng.generate_seed()'));
add('P3 改牌：roll_item 走权重池（获取才消耗/子池空借用/全部获得后余烬，不再逆序发牌）',
	stateGd.includes('func roll_item(where: String = "", exclude: Array = []) -> Dictionary')
	&& stateGd.includes('ItemPools.weighted_index("treasure" if fallback_pool else pool_id, candidates, Rng.randf("loot"))')
	&& stateGd.includes('var fallback_pool := false') && stateGd.includes('func mark_item_used(id: String) -> void')
	&& stateGd.includes('Items.FALLBACK.duplicate(true)') && stateGd.includes('poolExhausted += 1')
	&& (gdText.get('systems/item_effects.gd') || '').includes('GameState.mark_item_used(id)')
	&& !stateGd.includes('avail[avail.size() - 1]'));

const inputHits = linesMatching(/Input\.(?:is_action_pressed|is_action_just_pressed|is_action_just_released|is_physical_key_pressed|is_key_pressed)\b/).filter((h) => h.rel !== 'autoload/controls.gd');
add('P1 输入：玩法代码直接 Input 读取 = 0（仅 Controls 白名单）', inputHits.length === 0, inputHits.slice(0, 4).map((h) => `${h.rel}:${h.line}`).join(','));
add('P1 输入：Controls 三种来源与事件缓冲/回放事件表',
	controlsGd.includes('const MODE_LIVE := "LIVE"') && controlsGd.includes('const MODE_SCRIPT := "SCRIPT"')
	&& controlsGd.includes('const MODE_REPLAY := "REPLAY"') && controlsGd.includes('func capture_live_frame()')
	&& controlsGd.includes('func _input(event: InputEvent)') && controlsGd.includes('func set_script_state(state: Dictionary)')
	&& controlsGd.includes('func load_replay_events(events: Array)') && controlsGd.includes('func begin_tick(tick_index: int)')
	&& controlsGd.includes('func action_trace_line(tick_index: int)'));
const inputSection = (project.match(/\[input\]([\s\S]*?)(?:\n\[|$)/) || ['', ''])[1];
const actionNames = [...inputSection.matchAll(/^([a-z_]+)=\{$/gm)].map((m) => m[1]);
const controlsAllMatch = /const ALL_ACTIONS := \[([\s\S]*?)\]/.exec(controlsGd);
const controlsGameplayMatch = /const GAMEPLAY_ACTIONS := \[([\s\S]*?)\]/.exec(controlsGd);
const allActions = controlsAllMatch ? [...controlsAllMatch[1].matchAll(/"([a-z_]+)"/g)].map((m) => m[1]) : [];
const gameplayActions = controlsGameplayMatch ? [...controlsGameplayMatch[1].matchAll(/"([a-z_]+)"/g)].map((m) => m[1]) : [];
add('P1 输入：project.godot Input Map 覆盖 Controls 全部动作',
	allActions.length >= 20 && allActions.every((a) => actionNames.includes(a)) && gameplayActions.length >= 12,
	`project=${actionNames.length} controlsAll=${allActions.length} gameplay=${gameplayActions.length}`);

add('P1 tick：固定 60Hz 累积器 / tick 边界采样 / 暂停不推进',
	mainGd.includes('const TICK_RATE := 60') && mainGd.includes('const TICK_DT := 1.0 / 60.0')
	&& mainGd.includes('const MAX_TICKS_PER_FRAME := 8')
	&& mainGd.includes('_accum += clampf(delta, 0.0, MAX_FRAME_DELTA)')
	&& mainGd.includes('while _accum >= TICK_DT') && mainGd.includes('Controls.capture_live_frame()')
	&& mainGd.includes('Controls.begin_tick(_live_step_index)') && mainGd.includes('GameState.tick += 1')
	&& mainGd.includes('func _is_active_state(s: String) -> bool'));
add('P1 tick：Config 版本/时间基线', /const GAME_VERSION := "/.test(cfg) && /const RULESET_VERSION := "/.test(cfg)
	&& /const CONTENT_VERSION := "/.test(cfg) && /const TICK_RATE := 60/.test(cfg));

const digestGd = gdText.get('systems/digest.gd') || '';
add('P3 摘要：snapshot-v6 / digest-v6 规范化与字段级 diff',
	hasGd('systems/digest.gd')
	&& digestGd.includes('const SNAPSHOT_VERSION := "snapshot-v6"') && digestGd.includes('const DIGEST_VERSION := "digest-v6"')
	&& digestGd.includes('static func canonicalize') && digestGd.includes('sha256_text()')
	&& digestGd.includes('static func diff_snapshots') && digestGd.includes('"rng": Rng.state_snapshot()'));
add('P1 摘要：快照排除表现/提示/相机字段', digestGd.includes('for pk in ["deadAt", "flash", "telegraph", "telegraphKind", "telegraphAim"]') && digestGd.includes('e.erase("room")')
	&& !digestGd.includes('"parts": GameState.parts') && !digestGd.includes('"cam_x"') );
add('P1 事件：进房/清房/Boss/宝箱/商店/结局信号接线',
	gdText.get('autoload/event_bus.gd').includes('signal chest_opened(chest)')
	&& gdText.get('autoload/event_bus.gd').includes('signal shop_purchased(shop_item)')
	&& gdText.get('autoload/event_bus.gd').includes('signal boss_phase_changed(enemy)')
	&& gdText.get('scenes/entities/pickups.gd').includes('EventBus.chest_opened.emit(c)')
	&& gdText.get('scenes/entities/pickups.gd').includes('EventBus.shop_purchased.emit(it)')
	&& gdText.get('scenes/entities/enemy.gd').includes('EventBus.boss_phase_changed.emit(e)'));

let replaySchemaOK = false; let replayExampleOK = false; let replayDetail = '';
try {
	const schema = JSON.parse(readRepo('qa/replay/replay-v6.schema.json'));
	const ex = JSON.parse(readRepo('qa/replay/example-replay-v6.json'));
	replaySchemaOK = schema.$schema && schema.type === 'object' && Array.isArray(schema.required) && schema.properties?.final?.properties?.result?.enum?.length === 3;
	const hex64 = /^[0-9a-f]{64}$/;
	const req = ['schemaVersion', 'gameVersion', 'rulesetVersion', 'contentVersion', 'godotVersion', 'digestVersion', 'snapshotVersion', 'tickRate', 'seed', 'character', 'contracts', 'challenge', 'modifiers', 'unlockSetHash', 'settings', 'inputs', 'initialDigest', 'checkpoints', 'final'];
	const inputsOK = ex.inputs.every((e) => Number.isInteger(e.tick) && e.tick >= 0 && gameplayActions.includes(e.action) && typeof e.pressed === 'boolean');
	const cpOK = ex.checkpoints.length >= 1 && ex.checkpoints.every((c, i) => Number.isInteger(c.tick) && hex64.test(c.digest) && (i === 0 || c.tick > ex.checkpoints[i - 1].tick));
	replayExampleOK = req.every((k) => k in ex) && ex.schemaVersion === 'replay-v6' && ex.digestVersion === 'digest-v6'
		&& ex.snapshotVersion === 'snapshot-v6' && ex.tickRate === 60 && /^4\.7\.2\.stable\./.test(ex.godotVersion)
		&& ex.rulesetVersion === 'ruleset-p6-1' && ex.contentVersion === 'content-p6-1'
		&& hex64.test(ex.initialDigest) && hex64.test(ex.final.digest) && inputsOK && cpOK;
	replayDetail = `${ex.inputs.length} inputs / ${ex.checkpoints.length} checkpoints`;
} catch (e) { replayDetail = `解析失败: ${e.message}`; }
add('P3 回放：replay-v6 schema 与示例文件合法', replaySchemaOK && replayExampleOK && /"const": "replay-v6"/.test(readRepo('qa/replay/replay-v6.schema.json')), replayDetail);

const cliFiles = ['scripts/cli/sim.mjs', 'scripts/cli/replay.mjs', 'scripts/cli/trace_diff.mjs', 'scripts/cli/verify_p1.mjs',
	'scripts/cli/common.mjs', 'game/cli/cli_runner.gd', 'game/cli/run_session.gd', 'game/cli/bots.gd',
	'game/systems/replay.gd', 'game/systems/failure_bundle.gd'];
const missingCli = cliFiles.filter((p) => !fs.existsSync(path.join(REPO_ROOT, p)));
add('P1 CLI/回放/失败包/机器人文件齐备', missingCli.length === 0, missingCli.join(',') || `${cliFiles.length} 个文件`);
const fbGd = gdText.get('systems/failure_bundle.gd') || '';
add('P1 失败包：六类现场文件 + 目录命名约定',
	['meta.json', 'replay.json', 'snapshot.json', 'digest.json', 'log.txt', 'report.md'].every((f) => fbGd.includes(f))
	&& fbGd.includes('_truncate_log') && fbGd.includes('{BUNDLE_REL}'));
const botsGd = gdText.get('cli/bots.gd') || '';
add('P1/P3-D Bot：ScriptedBot + GreedyBot + ExplorerBot 实现',
	botsGd.includes('class ScriptedBot') && botsGd.includes('class GreedyBot') && botsGd.includes('Rng.randf("bot")')
	&& botsGd.includes('class ExplorerBot') && botsGd.includes('func _choose_exit_dir'));
add('P1 回放运行器：版本不匹配退出码 3 / 强制 REPLAY / 首错 tick 定位',
	gdText.get('systems/replay.gd').includes('"code": 3') && gdText.get('cli/run_session.gd').includes('Controls.set_replay_mode(replay_events)')
	&& gdText.get('cli/cli_runner.gd').includes('return 3') && gdText.get('cli/cli_runner.gd').includes('"firstMismatch": first'));

const presetBlocks = preset.split(/^\[preset\.\d+\]\s*$/m);
const webBlock = presetBlocks.find((b) => /^\s*name="Web"\s*$/m.test(b)) || '';
const qaBlock = presetBlocks.find((b) => /^\s*name="WebQA"\s*$/m.test(b)) || '';
add('P1 Web：生产预设无 qa，WebQA 预设启用 qa 特性',
	/^\s*custom_features=""\s*$/m.test(webBlock) && /^\s*custom_features="qa"\s*$/m.test(qaBlock)
	&& qaBlock.includes('export_path="build/web-qa/index.html"'));
add('P1 QA Bridge：只读三方法 + 双保险（qa 特性 + 本地地址）并冻结对象',
	hasGd('autoload/qa_bridge.gd') && bridgeGd.includes('OS.has_feature("web")') && bridgeGd.includes('OS.has_feature("qa")')
	&& bridgeGd.includes('func _is_local_host()') && bridgeGd.includes('__TUANZI_QA__')
	&& bridgeGd.includes('Object.freeze') && !/set_hp|teleport|set_seed|god_mode|speed_up/i.test(bridgeGd)
	&& project.includes('QaBridge="*res://autoload/qa_bridge.gd"'));
const buildWebJs = readRepo('scripts/build_web.mjs');
const serveJs = readFile(path.join(GAME_DIR, 'web', 'serve.mjs'));
add('P1 构建/服务：WebQA 构建入口与可指定目录的本地服务',
	buildWebJs.includes("QA_MODE = process.argv.includes('--qa')") && buildWebJs.includes("preset: PRESET") && buildWebJs.includes('qaBuild: QA_MODE')
	&& serveJs.includes('--dir='));

const p1Docs = ['docs/determinism.md', 'qa/replay/replay-v6.schema.json', 'qa/replay/example-replay-v6.json', 'qa/tools/web_bridge_check.mjs'];
const missingP1Docs = p1Docs.filter((p) => !fs.existsSync(path.join(REPO_ROOT, p)));
add('P1 文档/规范/示例/浏览器验收脚本存在', missingP1Docs.length === 0, missingP1Docs.join(',') || `${p1Docs.length} 项`);

/* ---------------- 6. P3-S：权重池 / 构筑 / 半心 / 商店 / 挑战 / 交易 ---------------- */
const itemPools = read('data/item_pools.gd');
const setsGd = read('data/sets.gd');
const bossGd = read('data/bosses.gd');
const roomRulesGd = read('data/room_rules.gd');
const economyGd = gdText.get('systems/economy.gd') || '';
const resolverGd = gdText.get('systems/build_resolver.gd') || '';
const shopGd = gdText.get('systems/shop_system.gd') || '';
const genGd = gdText.get('systems/dungeon_generator.gd') || '';
const combatGd = gdText.get('systems/combat.gd') || '';
const pickupsGd = gdText.get('scenes/entities/pickups.gd') || '';
const itemFxGd = gdText.get('systems/item_effects.gd') || '';
const depthGd = gdText.get('systems/depth.gd') || '';
const enemyGd = gdText.get('scenes/entities/enemy.gd') || '';
const projGd = gdText.get('scenes/entities/projectiles.gd') || '';
const playerGd = gdText.get('scenes/entities/player.gd') || '';
const qaBridgeGd = gdText.get('autoload/qa_bridge.gd') || '';
const dealsGd = gdText.get('data/deals.gd') || '';
const contractsGd = gdText.get('data/contracts.gd') || '';
const challengesGd = gdText.get('data/challenges.gd') || '';
const modifiersGd = gdText.get('systems/modifiers.gd') || '';
const endingsGd = gdText.get('systems/endings.gd') || '';
const seedCodecGd = gdText.get('systems/seed_codec.gd') || '';
const dailyGd = gdText.get('systems/daily.gd') || '';
const metaGd = gdText.get('systems/meta_store.gd') || '';
const cliRunnerGd = gdText.get('cli/cli_runner.gd') || '';

const poolIds = [...itemPools.matchAll(/^\s*"([a-z_]+)":\s*\{"cn":/gm)].map((m) => m[1]);
add('P3 池：5 主池（treasure/shop/boss/deal/risk）',
	JSON.stringify(poolIds) === JSON.stringify(['treasure', 'shop', 'boss', 'deal', 'risk'])
	&& itemPools.includes('"deal_devil", "deal_angel"') && itemPools.includes('static func weighted_index')
	&& itemPools.includes('static func pool_for'), poolIds.join(','));
const activeIds = [...items.matchAll(/\{"id":\s*"([a-zA-Z]+)",\s*"kind":\s*"active"/g)].map((m) => m[1]);
const poolCount = (poolId) => (items.match(new RegExp('"' + poolId + '"', 'g')) || []).length;
add('P3 池：80 件池道具/17 主动/池成员引用与图标',
	activeIds.length === 17 && itemIds.length === 80 && ['blink', 'purify', 'nova', 'sprout', 'orbit', 'souljar', 'mint', 'turret', 'lullaby', 'frenzy',
		'sprayfan', 'syrupspeed', 'mudtrap', 'holywater', 'ironhide', 'goldmagnet', 'bombfruit', 'soulpact'].every((id) => itemIds.includes(id))
	&& itemIds.every((id) => baseMap[`itemIcons_${id}`] && hdMap[`itemIcons_${id}`])
	&& poolCount('treasure') >= 50 && poolCount('deal_devil') >= 10 && poolCount('deal_angel') >= 10 && poolCount('risk') >= 8,
	`池道具 ${itemIds.length} / 主动 ${activeIds.length} / devil=${poolCount('deal_devil')} angel=${poolCount('deal_angel')} risk=${poolCount('risk')}`);

const setKeys = [...setsGd.matchAll(/"key":\s*"([a-z_]+)"/g)].map((m) => m[1]);
const setPieceIds = [...setsGd.matchAll(/"pieces":\s*\[([^\]]+)\]/g)]
	.flatMap((m) => [...m[1].matchAll(/"([a-zA-Z]+)"/g)].map((x) => x[1]));
add('P3 套装：6 套各 3 件且套件均为池道具',
	setKeys.length === 6 && ['sticky_family', 'froststar', 'glutton', 'storm', 'soul_weave', 'blast_expert'].every((k) => setKeys.includes(k))
	&& setPieceIds.length === 18 && new Set(setPieceIds).size === 18
	&& setPieceIds.every((id) => itemIds.includes(id)) && setsGd.includes('static func active_for')
	&& resolverGd.includes('Sets.active_for(owned)'), setPieceIds.join(','));

add('P3 BuildResolver：固定顺序派生 + 9 类 hook + 预算/深度封顶 + 旧道具迁移',
	resolverGd.includes('const MAX_CHAIN_PER_TICK := 24') && resolverGd.includes('const MAX_HOOK_DEPTH := 2')
	&& resolverGd.includes('class_name BuildResolver') && resolverGd.includes('static func resolve(p: Dictionary)')
	&& resolverGd.includes('static func dispatch') && resolverGd.includes('_sorted_keys(owned)')
	&& ['on_run_start', 'on_room_enter', 'on_shoot', 'on_hit_enemy', 'on_kill', 'on_hurt', 'on_pickup', 'on_price'].every((h) => resolverGd.includes('"' + h + '"'))
	&& ['"dmg"', '"speed"', '"rate"', '"range"', '"homing"', '"triple"', '"pierce"', '"explosive"', '"lifesteal"', '"freeze"', '"lucky"', '"wings"', '"glass"', '"bounce"', '"farsight"'].every((id) => resolverGd.includes(id))
	&& itemFxGd.includes('BuildResolver.resolve(p)') && itemFxGd.includes('GameState.equip_active(p, def)')
	&& depthGd.includes('func on_item_picked(p: Dictionary, info: Dictionary = {})'),
	`hook=${resolverGd.includes('HOOKS')} budget=${resolverGd.includes('MAX_CHAIN_PER_TICK')}`);

add('P3 半心模型：redContainers/redHp/soulHp 整数字段贯穿战斗/拾取/HUD/Bridge',
	stateGd.includes('"redContainers": whole * 2') && stateGd.includes('"redHp": whole * 2') && stateGd.includes('"soulHp": 0')
	&& combatGd.includes('Economy.hurt_player_half(p, d)') && combatGd.includes('int(p["redHp"]) <= 0 and int(p["soulHp"]) <= 0')
	&& pickupsGd.includes('Economy.consume_red_heart(p)') && pickupsGd.includes('Economy.consume_soul_heart(p)')
	&& hud.includes('int(p["redHp"])') && hud.includes('int(p["soulHp"])') && qaBridgeGd.includes('redContainersHalf')
	&& !/p\["hearts"\]|p\["maxHearts"\]/.test(combatGd + pickupsGd + itemFxGd + playerGd + projGd + enemyGd + hud + stateGd + depthGd),
	`残留 hearts 字面量 = ${(combatGd + pickupsGd + itemFxGd + playerGd + projGd + enemyGd + hud + stateGd).match(/p\["hearts"\]|p\["maxHearts"\]/g)?.length || 0}`);

add('P3 经济：统一价格/支付/消耗品函数与商店 3 格',
	economyGd.includes('static func shop_price') && economyGd.includes('static func pay_half_heart')
	&& economyGd.includes('static func pay_containers') && economyGd.includes('static func apply_consumable')
	&& economyGd.includes('SHOP_DISCOUNT_CAP := 0.35') && shopGd.includes('Config.SHOP_ITEM_SLOTS')
	&& shopGd.includes('Consumables.SHOP_IDS') && mainGd.includes('ShopSystem.populate_shop(room, GameState.player)')
	&& pickupsGd.includes('Economy.can_use_consumable(p, item)') && pickupsGd.includes('Economy.pay_containers(p, cost)'),
	'price/pay/consume 单一路径');

add('P3 房间：安全宝藏/挑战 2 波/交易房 sealed 与 Boss 清场开启',
	roomRulesGd.includes('const CHALLENGE_WAVES := [') && roomRulesGd.includes('static func init_challenge')
	&& roomRulesGd.includes('static func tick_between') && roomRulesGd.includes('static func grant_challenge_reward')
	&& mainGd.includes('RoomRules.init_challenge(room)') && mainGd.includes('RoomRules.tick_between(GameState.room, dt)')
	&& combatGd.includes('RoomRules.advance_wave_or_finish(r)') && combatGd.includes('dr["sealed"] = false')
	&& genGd.includes('static func _free_dir') && genGd.includes('deal_room["sealed"] = true')
	&& !genGd.includes('roll_item') && mainGd.includes('ShopSystem.populate_deal(room, GameState.player)')
	&& pickupsGd.includes('func try_buy_deal') && mainGd.includes('if type == "treasure":') === false
	&& mainGd.includes('安全宝藏房')
	&& shopGd.includes('room["dealKeeper"] = {"x": cx, "y": cy - 40.0}') && world.includes('func _draw_deal_keeper')
	&& world.includes('func _draw_offer_tooltips') && world.includes('_draw_deal_keeper()') && world.includes('_draw_offer_tooltips()')
	&& world.includes('String(item.get("desc", ""))') && world.includes('"契约商人"')
	&& world.includes('for pe in room.get("pedestals", [])') && world.includes('for di in room.get("droppedItems", [])')
	&& combatGd.includes('static func spawn_draw') && combatGd.includes('DungeonGenerator.safe_point(GameState.room, x, y)')
	&& genGd.includes('static func safe_point(room: Dictionary, x: float, y: float, margin: float = 24.0) -> Vector2')
	&& stateGd.includes('var spot := DungeonGenerator.safe_point(room, x, float(p["y"]))'),
	`treasure-populate=${mainGd.includes('安全宝藏房')} / dealKeeper+tooltip=${world.includes('_draw_deal_keeper') && world.includes('_draw_offer_tooltips')} / safeSpot=${combatGd.includes('safe_point')}`);

add('P3 Boss：6 Boss（3 原 + 3 新）各 3 个数据表招式且走权重/冷却/预警',
	(bossGd.match(/"cdMin":/g) || []).length >= 18
	&& ['boss', 'boss2', 'boss3', 'boss4', 'boss5', 'boss6'].every((b) => bossGd.includes(`"${b}":`))
	&& /"boss":\s*"mire"/.test(bossGd) && /"boss2":\s*"shards"/.test(bossGd) && /"boss3":\s*"pulse"/.test(bossGd)
	&& /"boss4":\s*"spawn"/.test(bossGd) && /"boss5":\s*"dive"/.test(bossGd) && /"boss6":\s*"charge"/.test(bossGd)
	&& bossGd.includes('Rng.randf("combat")') && enemyGd.includes('BossPatterns.pick(') && enemyGd.includes('BossPatterns.cooldown(')
	&& enemyGd.includes('state == "mire"') && enemyGd.includes('state == "shards"') && enemyGd.includes('state == "pulse"')
	&& enemyGd.includes('static func _update_boss4') && enemyGd.includes('static func _update_boss5') && enemyGd.includes('static func _update_boss6')
	&& projGd.includes('"novaHasteT"') && playerGd.includes('func _update_orbit'), `cdMin=${(bossGd.match(/"cdMin":/g) || []).length}`);

add('P3 版本与快照：ruleset-p6-1 / content-p6-1 / snapshot-v6 / digest-v6',
	/const GAME_VERSION := "0\.8\.0"/.test(cfg) && /const RULESET_VERSION := "ruleset-p6-1"/.test(cfg) && /const CONTENT_VERSION := "content-p6-1"/.test(cfg)
	&& gdText.get('systems/replay.gd').includes('const Schema := "replay-v6"') && gdText.get('cli/run_session.gd').includes('"schemaVersion": "replay-v6"')
	&& digestGd.includes('"sealed", "challenge", "dealType"') && digestGd.includes('"devilDealsTaken": GameState.devilDealsTaken')
	&& digestGd.includes('"dealsSkipped": GameState.dealsSkipped') && digestGd.includes('"ending": GameState.ending')
	&& digestGd.includes('"vaultPaid"') && digestGd.includes('"deepMode": GameState.deep_mode'), 'v0.8.0');

/* ---------------- 7. P3-A：3 章 6 层 / 生成器 v2 / 房间生态 ---------------- */
const floorsCount = (floorsGd.match(/"floorIndex":/g) || []).length;
const encounterIds = [...floorsGd.matchAll(/"bossEncounter":\s*"([a-z_]+)"/g)].map((m) => m[1]);
const floorBossIds = [...floorsGd.matchAll(/"boss":\s*"([a-z0-9]+)"/g)].map((m) => m[1]);
add('P3-A 楼层表：6 层 3 章、编码 1-1..3-2、6 层 Boss 各不相同',
	floorsCount === 6 && ['1-1', '1-2', '2-1', '2-2', '3-1', '3-2'].every((c) => floorsGd.includes(`"code": "${c}"`))
	&& new Set(encounterIds).size === 6 && new Set(floorBossIds).size === 6
	&& ['boss4', 'boss5', 'boss6'].every((b) => floorBossIds.includes(b))
	&& /static func theme_for/.test(floorsGd) && /static func boss_for/.test(floorsGd)
	&& /static func is_chapter_start/.test(floorsGd) && enemyGd.includes('Enemies.boss_for_floor') && /Floors\.theme_for/.test(enemies),
	`${floorsCount} 层 / ${new Set(floorBossIds).size} 个独立 Boss`);
add('P3-A 生成器 v2：显式主干+岔路、重试布局、隐藏门候选、Boss 最远、统一 finalize',
	gen.includes('static func _build_trunk') && gen.includes('static func _add_branches')
	&& gen.includes('static func _secret_pockets') && gen.includes('static func _select_boss')
	&& gen.includes('static func _link_rooms') && gen.includes('for _attempt in range(64)')
	&& gen.includes('secretCandidate') && gen.includes('secretFallback')
	&& gen.includes('resize_room(farthest, Config.ROOM_COLS, Config.ROOM_ROWS)')
	&& gen.includes('r3["finalized"] = true') && gen.includes('deal_room["sealed"] = true')
	&& !gen.includes('static func _connect(') && !gen.includes('static func _ensure_connected(')
	&& gen.includes('RoomRules.should_spawn_curse') && gen.includes('RoomRules.should_spawn_sacrifice'),
	'trunk/branch/secret/finalize');
add('P3-A 房间约束与骨架：必选/概率上限、诅咒/牺牲入口、4 档牺牲表',
	roomRulesGd.includes('const REQUIRED_ONCE := ["start", "boss", "item", "treasure", "shop", "secret"]')
	&& roomRulesGd.includes('const CURSE_CHANCE := 0.35') && roomRulesGd.includes('const SACRIFICE_CHANCE := 0.35')
	&& roomRulesGd.includes('static func init_curse_room') && roomRulesGd.includes('static func init_sacrifice_room')
	&& roomsGd.includes('"curse": {"label": "诅咒房"') && roomsGd.includes('"sacrifice": {"label": "牺牲房"')
	&& roomsGd.includes('const SACRIFICE_MAX_TIER := 4') && roomsGd.includes('static func init_state')
	&& mainGd.includes('"curse", "sacrifice":') && mainGd.includes('Rooms.init_state(room)')
	&& mainGd.includes('Rooms.entry_text') && stateGd.includes('Config.DEEP_MAX_FLOOR if deep_mode else Config.MAX_FLOOR'),
	'constraints+skeleton');
add('P3-A 摘要 v3：finalized 与 world.floorIndex/code/bossKey/mainPath/secretCandidate/generation',
	digestGd.includes('"cursePaid"') && digestGd.includes('"sacrifice", "finalized"')
	&& digestGd.includes('"floorIndex": int(GameState.world.get("floorIndex", GameState.floor))')
	&& digestGd.includes('"bossEncounter": str(GameState.world.get("bossEncounter", ""))')
	&& digestGd.includes('"mainPath": (GameState.world.get("mainPath", []) as Array).duplicate()')
	&& digestGd.includes('"secretCandidate": (GameState.world.get("secretCandidate", {}) as Dictionary).duplicate(true)')
	&& digestGd.includes('"generation": (GameState.world.get("generation", {}) as Dictionary).duplicate(true)'),
	'v3 fields');
add('P3-A 可读性：章节横幅、楼层码、小地图图例与新房型颜色、主题映射',
	hud.includes('Floors.def(GameState.floor)') && hud.includes('Floors.is_chapter_start(GameState.floor)')
	&& hud.includes('func _draw_minimap_legend') && hud.includes('Floors.code_for(GameState.floor)')
	&& cfg.includes('"curse": Color(0.68, 0.38, 0.88)') && cfg.includes('"sacrifice": Color(0.88, 0.25, 0.35)')
	&& world.includes('Floors.theme_for(GameState.floor)') && !/match GameState\.floor:/.test(world),
	'banner+legend+theme');
add('P3-A 文档：ADR 0004 地图生成规则与楼层表存在',
	fs.existsSync(path.join(REPO_ROOT, 'docs/adr/0004-map-generation-rules.md')));

add('P3-C 完整：天使/恶魔概率、炸弹清岩与隐藏门、诅咒/牺牲支付',
	dealsGd.includes('static func angel_chance') && dealsGd.includes('SKIP_ANGEL_BONUS := 0.15')
	&& dealsGd.includes('BASE_ANGEL_CHANCE := 0.40') && dealsGd.includes('NO_HIT_BONUS := 0.04')
	&& dealsGd.includes('DEVIL_PENALTY := 0.18') && dealsGd.includes('HIT_PENALTY := 0.06')
	&& dealsGd.includes('MAX_ANGEL_CHANCE := 0.95') && shopGd.includes('deal_angel')
	&& pickupsGd.includes('dealPicked') && pickupsGd.includes('angelDealsTaken')
	&& shopGd.includes('Deals.roll_type') && combatGd.includes('Deals.roll_type')
	&& gen.includes('static func clear_rocks') && gen.includes('static func open_secret_if_bomb')
	&& combatGd.includes('clear_rocks(room, bx, by, bomb_r)') && combatGd.includes('bombDmgMul')
	&& roomsGd.includes('static func try_sacrifice') && roomsGd.includes('static func grant_curse_rewards')
	&& mainGd.includes('Rooms.grant_curse_rewards(room)') && mainGd.includes('Economy.pay_half_heart(p)'),
	'deals+bomb+curse+sacrifice');

add('P3-D 元系统：契约/挑战/修正器/结局/种子码/每日/档案/ExplorerBot',
	contractsGd.includes('"CT-05"') && challengesGd.includes('"eliterush"')
	&& modifiersGd.includes('static func resolve') && endingsGd.includes('const UNITY := "归一"')
	&& endingsGd.includes('const INNOCENT := "清白者"') && endingsGd.includes('const ESCAPE := "逃出地牢"')
	&& seedCodecGd.includes('static func encode') && seedCodecGd.includes('static func decode')
	&& dailyGd.includes('static func seed_for') && metaGd.includes('static func record_run')
	&& botsGd.includes('class ExplorerBot') && cliRunnerGd.includes('"explorer"')
	&& mainGd.includes('MetaStore.record_run(entry)') && mainGd.includes('titleContracts'),
	'contracts+challenges+endings+seed+daily+profile+explorer');

add('P3-D 界面：标题元信息/种子码输入/档案/结局显示',
	controlsGd.includes('start_text_input') && project.includes('meta_contract={')
	&& hud.includes('_draw_seed_input') && hud.includes('_draw_meta_archive')
	&& hud.includes('Endings.desc(GameState.ending)') && mainGd.includes('meta_challenge')
	&& stateGd.includes('titleDaily'),
	'title-meta+seed-input+archive+ending');

const p3Docs = ['docs/adr/0001-p3-s-item-pools-and-build.md', 'docs/adr/0002-p3-s-half-heart-shop-and-deal.md', 'docs/qa/balance-report.md'];
const missingP3Docs = p3Docs.filter((p) => !fs.existsSync(path.join(REPO_ROOT, p)));
add('P3 文档：ADR / 汇总报告存在', missingP3Docs.length === 0, missingP3Docs.join(',') || `${p3Docs.length} 项`);

/* ---------------- 9. P4 改进：缺陷修复与玩家可见文案 ---------------- */
const itemData = read('data/items.gd');
const charData = read('data/characters.gd');
const setData = read('data/sets.gd');
const synthData = read('data/synergies.gd');
const playerTexts = [roomsGd, itemData, charData, setData, synthData, curses, aff].join('\n');
const devLiteral = /"[^"\n]*P[0-9]-[A-Z][^"\n]*"/.exec(playerTexts);
add('P4 玩家可见文案无开发阶段占位（P3-C 等）', !devLiteral && !/开放结算|占位文案/.test(playerTexts), devLiteral ? devLiteral[0] : 'clean');
add('P4 每日固定全 36 件池且不被档案解锁哈希覆盖',
	mainGd.includes('use_cfg["unlockedItems"] = Items.all_ids()')
	&& stateGd.includes('if daily_date.is_empty() and cfg.has("unlockedItems")')
	&& stateGd.includes('"deep": bool(cfg.get("deep", false))'),
	'daily fixed pool + deep config');
add('P4 死亡判定同时看红心与魂心；半心支付至少保留 1 半格',
	combatGd.includes('if int(p["redHp"]) <= 0 and int(p["soulHp"]) <= 0:')
	&& economyGd.includes('return int(p.get("soulHp", 0)) + int(p.get("redHp", 0)) >= 2')
	&& combatGd.includes('if d > soul_before:'),
	'death + pay floor + soul combo');
add('P4 拾魂罐仅清房回魂心（on_kill 无 souljar）；挑战初始道具标记 used',
	(resolverGd.match(/if key == "souljar":/g) || []).length === 1
	&& resolverGd.includes('"on_room_clear":') && resolverGd.includes('if key == "souljar":')
	&& stateGd.includes('mark_item_used(String(sid))'),
	'souljar only on_room_clear + startItems used');
add('P4 界面：Q 返回主菜单 / 限时倒计时 / 固定角色选择页 / 房间提示自适应',
	hud.includes('Q 返回主菜单') && !hud.includes('Q 返回角色选择')
	&& hud.includes('剩余 %dS') && mainGd.includes('_forced_mode_character')
	&& hud.includes('BitmapFont.text_width(txt, 1.4) + 36.0'),
	'ui copy + countdown + select lock + toast width');
add('P4 档案解锁提示与深潜模式配置入口',
	metaGd.includes('static func unlock_hints') && hud.includes('MetaStore.unlock_hints(prof)')
	&& stateGd.includes('var titleDeep: bool'),
	'unlock hints in archive');

const audioGd = gdText.get('autoload/audio_director.gd') || '';
const audioIncl = (n) => audioGd.includes(n);
add('P4 外包：设置页/暂停构筑页/图鉴分页/新手提示/鼠标与手柄输入/音频分区',
	fs.existsSync(path.join(REPO_ROOT, 'game/systems/settings_store.gd'))
	&& mainGd.includes('SettingsStore.reload_settings()') && mainGd.includes('SettingsStore.apply_current()')
	&& controlsGd.includes('func _install_joypad_defaults') && controlsGd.includes('func live_mouse_aim')
	&& controlsGd.includes('func live_mouse_angle') && playerGd.includes('Controls.live_mouse_aim')
	&& project.includes('pause_page={') && project.includes('meta_settings={')
	&& hud.includes('func _draw_pause_build') && hud.includes('func _draw_settings')
	&& hud.includes('func _draw_tutorial') && hud.includes('_draw_archive_items')
	&& audioIncl('MUSIC_THEMES') && audioIncl('func set_zone') && audioIncl('func set_volumes')
	&& !audioIncl('add_bus('),
	'settings+pause build+gallery+tutorial+mouse/gamepad+audio zones');

add('P4 内容扩充：12 件新道具/6 组新协同/魂织套装/深层模式与章节地形',
	['echo', 'splash', 'ricochet', 'bigtear', 'soulbloom', 'soulprism', 'soulcage', 'frenzy', 'jackpot', 'moss', 'slowfield', 'greedy'].every((id) => itemIds.includes(id))
	&& ['echoes', 'bigbang', 'slippery', 'bloodgreed', 'overdrive', 'soul_fortress'].every((k) => syn.includes(`"key": "${k}"`))
	&& setsGd.includes('"key": "soul_weave"')
	&& fs.existsSync(path.join(REPO_ROOT, 'game/data/room_layouts.gd'))
	&& cfg.includes('const G_ICE := 8') && cfg.includes('const G_LAVA := 9')
	&& cfg.includes('const DEEP_MAX_FLOOR := 12')
	&& floorsGd.includes('posmod(floor_index - 1, MAX_FLOOR)')
	&& stateGd.includes('deep_mode = bool(cfg.get("deep", false))')
	&& mainGd.includes('meta_deep') && hud.includes('7 深层')
	&& enemyGd.includes('"orbiter"') && enemyGd.includes('"slammer"') && enemyGd.includes('"phaser"')
	&& enemyGd.includes('"bomber"') && enemyGd.includes('"shielded"') && enemyGd.includes('"charger"')
	&& resolverGd.includes('soul_weave') && itemFxGd.includes('"frenzy"')
	&& project.includes('meta_deep={'),
	'48 items + 30 synergies + 5 sets + layouts + deep + new behaviors');

add('P4 鼠标 UI：主菜单/选角/档案图鉴/设置布局与鼠标输入接线',
	fs.existsSync(path.join(REPO_ROOT, 'game/systems/ui_layout.gd'))
	&& controlsGd.includes('func live_mouse_pos') && controlsGd.includes('func live_mouse_clicked')
	&& controlsGd.includes('func live_mouse_wheel') && mainGd.includes('func _title_activate')
	&& mainGd.includes('func _update_archive_input') && mainGd.includes('UiLayout.title_hit')
	&& mainGd.includes('UiLayout.archive_item_slot_at') && mainGd.includes('UiLayout.settings_row_at')
	&& hud.includes('UiLayout.TITLE_START') && hud.includes('UiLayout.archive_item_cell')
	&& hud.includes('func _draw_archive_items') && hud.includes('已发现') && hud.includes('未解锁')
	&& hud.includes('UiLayout.archive_ending_rect') && mainGd.includes('UiLayout.select_hit')
	&& enemies.includes('const CN_NAMES') && enemies.includes('const BEHAVIOR_DESC'),
	'mouse UI: title/select/archive/gallery/settings + enemy CN names');

add('P5-M1：整数像素缩放 / 章节调色 shader / 画质档位 / 环境粒子与动态光源',
	/const ENEMY_SCALE := 4\.0/.test(cfg) && /const TEAR_SCALE := 4\.0/.test(cfg)
	&& cfg.includes('const RENDER_DENSITY := 2') && cfg.includes('const THEME_GRADES :=')
	&& fs.existsSync(path.join(REPO_ROOT, 'game/shaders/post_grade.gdshader'))
	&& world.includes('func _setup_post') && world.includes('res://shaders/post_grade.gdshader')
	&& world.includes('func _update_post') && world.includes('func _draw_ambient')
	&& world.includes('func _draw_hazard_anim') && world.includes('_lava_centers')
	&& fs.readFileSync(path.join(REPO_ROOT, 'game/shaders/post_grade.gdshader'), 'utf8').includes('hint_screen_texture')
	&& (gdText.get('systems/settings_store.gd') || '').includes('func quality_level')
	&& (gdText.get('systems/settings_store.gd') || '').includes('QUALITY_NAMES')
	&& mainGd.includes('"quality"') && hud.includes('SettingsStore.quality()')
	&& (gdText.get('scenes/fx/effects.gd') || '').includes('func _particle_cap'),
	'integer scales + post grade shader + quality presets + ambient/hazard/lights');

add('P5-M2～M5：角色 12 帧 / 场景道具与房型纹章 / 2× 资产与 2× 缓存 / 1920×1080 输出',
	heroKeys.length === 96 && baseKeys.length === 338
	&& fs.existsSync(path.join(GAME_DIR, 'assets/sprites_2x/sprites.json'))
	&& Object.keys(JSON.parse(fs.readFileSync(path.join(GAME_DIR, 'assets/sprites_2x/sprites.json'), 'utf8'))).length === 338
	&& fs.existsSync(path.join(REPO_ROOT, 'qa/tools/build_2x_assets.mjs'))
	&& readTool('icon_art.mjs').includes('HERO_EXTRA')
	&& readTool('extend_actor_frames.mjs').includes('6, 7, 8, 9, 10, 11')
	&& world.includes('func _draw_hero_motes') && world.includes('func _draw_elite_crown')
	&& world.includes('func _draw_room_dressing') && world.includes('func _draw_room_props')
	&& world.includes('func _draw_wall_decor') && world.includes('func _draw_foreground')
	&& world.includes('func _epx_upscale_img') && world.includes('_b%d')
	&& world.includes('Config.RENDER_DENSITY') && factory.includes('HD2_DIR')
	&& factory.includes('func pixel_size_of') && factory.includes('func density')
	&& project.includes('window_width_override=1920') && project.includes('window_height_override=1080')
	&& fx.includes('Color(0.80, 0.90, 0.98)') && fx.includes('SettingsStore.quality_level()'),
	'hero 12 frames + 2x pack(338) + room props/foreground + 1920 output');

add('P5-M6：探索式小地图（大面板 + 房型图标 + 邻房轮廓揭示 + 连廊）',
	fs.existsSync(path.join(GAME_DIR, 'systems/minimap_view.gd'))
	&& read('systems/minimap_view.gd').includes('SAFE_TYPES')
	&& read('systems/minimap_view.gd').includes('static func is_anchor')
	&& read('systems/minimap_view.gd').includes('hiddenFromMap')
	&& read('systems/minimap_view.gd').includes('"chest"') && read('systems/minimap_view.gd').includes('"skull"')
	&& read('systems/minimap_view.gd').includes('"angel"') && read('systems/minimap_view.gd').includes('"devil"')
	&& read('systems/minimap_view.gd').includes('PANEL_W := 188.0') && read('systems/minimap_view.gd').includes('PANEL_H := 142.0')
	&& hud.includes('MinimapView.build') && hud.includes('MinimapView.links')
	&& hud.includes('func _draw_map_icon') && hud.includes('"chest"') && hud.includes('"skull"')
	&& hud.includes('已探 %d') && hud.includes('MinimapView.icon_for')
	&& !hud.includes('148.0 / cols') && !hud.includes('52.0 / rows'),
	'large panel + room glyphs(chest/skull/coin/key...) + reveal anchors + hidden guard + links');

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
