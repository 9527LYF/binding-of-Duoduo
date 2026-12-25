extends Node
## 运行时合成音效与分层背景音乐（AudioStreamWAV + AudioStreamPlayer 池），不依赖外部音频文件。
## 每个动作由 2–3 层声音叠加（body / transient / noise），并带音高与音量变体；BGM 为 64 步分层循环（约 20 秒）。
## 只用默认的 Master 单总线：Web 单线程导出的 Godot 音频 worklet 在多总线（运行时 add_bus、静态 bus layout、
## 或总线上的混响/限幅效果）下会输出全 0 块，实测导致网页端完全无声，因此所有播放器统一走 Master。

const MIX := 22050
## 0.22 会把所有层再压低约 13 dB，导致音乐 RMS 约 -50 dBFS 听不见；改为 1.0，由各层音量控制峰值。
const MASTER := 1.0
const MUSIC_STEP := 0.32
const MUSIC_STEPS := 64

## 每个音效是若干层的叠加：
## f=起始频率 d=时长 w=波形 v=音量 s=频率滑动 n=噪声比例 lp=低通强度 a=起音秒数
const SFX := {
	"shoot": [
		{"f": 210.0, "d": 0.09, "w": "sine", "v": 0.34, "s": 0.45, "n": 0.08, "lp": 0.22, "a": 0.002},
		{"f": 1500.0, "d": 0.022, "w": "triangle", "v": 0.09, "s": 1.45, "n": 0.25, "lp": 0.75, "a": 0.001},
		{"f": 95.0, "d": 0.11, "w": "sine", "v": 0.20, "s": 0.80, "n": 0.0, "lp": 0.14, "a": 0.002},
	],
	"hit": [
		{"f": 135.0, "d": 0.08, "w": "sine", "v": 0.28, "s": 0.62, "n": 0.10, "lp": 0.25, "a": 0.001},
		{"f": 720.0, "d": 0.025, "w": "triangle", "v": 0.08, "s": 1.30, "n": 0.35, "lp": 0.70, "a": 0.001},
	],
	"kill": [
		{"f": 118.0, "d": 0.18, "w": "sine", "v": 0.24, "s": 0.48, "n": 0.14, "lp": 0.18, "a": 0.001},
		{"f": 430.0, "d": 0.05, "w": "triangle", "v": 0.09, "s": 1.45, "n": 0.30, "lp": 0.62, "a": 0.001},
		{"f": 62.0, "d": 0.14, "w": "sine", "v": 0.15, "s": 0.85, "n": 0.0, "lp": 0.10, "a": 0.002},
	],
	"bounce": [
		{"f": 260.0, "d": 0.055, "w": "triangle", "v": 0.20, "s": 1.55, "n": 0.20, "lp": 0.55, "a": 0.001},
	],
	"hurt": [
		{"f": 175.0, "d": 0.20, "w": "saw", "v": 0.28, "s": 0.55, "n": 0.10, "lp": 0.20, "a": 0.002},
		{"f": 70.0, "d": 0.16, "w": "sine", "v": 0.16, "s": 0.85, "n": 0.0, "lp": 0.12, "a": 0.002},
	],
	"pickup": [
		{"f": 880.0, "d": 0.10, "w": "sine", "v": 0.20, "s": 1.50, "n": 0.0, "lp": 0.9, "a": 0.001},
		{"f": 1320.0, "d": 0.14, "w": "sine", "v": 0.13, "s": 1.20, "n": 0.0, "lp": 0.9, "a": 0.004},
	],
	"door": [
		{"f": 120.0, "d": 0.14, "w": "sine", "v": 0.22, "s": 0.85, "n": 0.15, "lp": 0.18, "a": 0.002},
		{"f": 320.0, "d": 0.10, "w": "triangle", "v": 0.08, "s": 0.70, "n": 0.25, "lp": 0.35, "a": 0.004},
	],
	"clear": [
		{"f": 523.25, "d": 0.18, "w": "triangle", "v": 0.16, "s": 1.0, "n": 0.0, "lp": 0.9, "a": 0.004},
		{"f": 659.25, "d": 0.20, "w": "triangle", "v": 0.14, "s": 1.0, "n": 0.0, "lp": 0.9, "a": 0.010},
		{"f": 783.99, "d": 0.28, "w": "sine", "v": 0.12, "s": 1.0, "n": 0.0, "lp": 0.9, "a": 0.020},
	],
	"boss_dead": [
		{"f": 90.0, "d": 0.50, "w": "saw", "v": 0.28, "s": 0.35, "n": 0.12, "lp": 0.16, "a": 0.002},
		{"f": 55.0, "d": 0.45, "w": "sine", "v": 0.20, "s": 0.80, "n": 0.0, "lp": 0.10, "a": 0.002},
	],
	"boss_intro": [
		{"f": 55.0, "d": 0.55, "w": "saw", "v": 0.30, "s": 0.75, "n": 0.10, "lp": 0.12, "a": 0.004},
		{"f": 110.0, "d": 0.36, "w": "sine", "v": 0.18, "s": 1.45, "n": 0.0, "lp": 0.20, "a": 0.012},
		{"f": 200.0, "d": 0.48, "w": "noise", "v": 0.10, "s": 1.0, "n": 1.0, "lp": 0.32, "a": 0.09},
	],
	"charge_up": [
		{"f": 280.0, "d": 0.26, "w": "sine", "v": 0.16, "s": 2.20, "n": 0.0, "lp": 0.8, "a": 0.020},
	],
	"charge": [
		{"f": 420.0, "d": 0.13, "w": "triangle", "v": 0.16, "s": 1.50, "n": 0.08, "lp": 0.5, "a": 0.002},
	],
	"boss_rage": [
		{"f": 95.0, "d": 0.38, "w": "saw", "v": 0.26, "s": 1.25, "n": 0.12, "lp": 0.16, "a": 0.004},
	],
	"next_floor": [
		{"f": 392.0, "d": 0.20, "w": "triangle", "v": 0.14, "s": 1.50, "n": 0.0, "lp": 0.9, "a": 0.004},
		{"f": 587.33, "d": 0.30, "w": "sine", "v": 0.12, "s": 1.30, "n": 0.0, "lp": 0.9, "a": 0.020},
	],
	"coin": [
		{"f": 1046.5, "d": 0.06, "w": "triangle", "v": 0.15, "s": 1.25, "n": 0.0, "lp": 0.9, "a": 0.001},
		{"f": 1568.0, "d": 0.08, "w": "sine", "v": 0.09, "s": 1.10, "n": 0.0, "lp": 0.9, "a": 0.002},
	],
	"denied": [
		{"f": 150.0, "d": 0.12, "w": "square", "v": 0.14, "s": 0.85, "n": 0.0, "lp": 0.25, "a": 0.001},
	],
	"rage_ready": [
		{"f": 660.0, "d": 0.30, "w": "sine", "v": 0.14, "s": 1.60, "n": 0.0, "lp": 0.9, "a": 0.010},
		{"f": 990.0, "d": 0.24, "w": "triangle", "v": 0.09, "s": 1.30, "n": 0.0, "lp": 0.9, "a": 0.020},
	],
	"boom": [
		{"f": 65.0, "d": 0.34, "w": "sine", "v": 0.30, "s": 0.45, "n": 0.35, "lp": 0.12, "a": 0.001},
		{"f": 180.0, "d": 0.20, "w": "noise", "v": 0.20, "s": 1.0, "n": 1.0, "lp": 0.18, "a": 0.001},
	],
	"thunder": [
		{"f": 1200.0, "d": 0.24, "w": "noise", "v": 0.24, "s": 1.0, "n": 1.0, "lp": 0.55, "a": 0.001},
		{"f": 80.0, "d": 0.26, "w": "sine", "v": 0.16, "s": 0.60, "n": 0.0, "lp": 0.12, "a": 0.002},
	],
	"boss_hurt": [
		{"f": 170.0, "d": 0.22, "w": "saw", "v": 0.24, "s": 0.68, "n": 0.10, "lp": 0.18, "a": 0.002},
		{"f": 90.0, "d": 0.18, "w": "sine", "v": 0.14, "s": 0.85, "n": 0.0, "lp": 0.12, "a": 0.002},
	],
	"explode": [
		{"f": 85.0, "d": 0.28, "w": "sine", "v": 0.28, "s": 0.55, "n": 0.30, "lp": 0.14, "a": 0.001},
	],
	"wall_splat": [
		{"f": 180.0, "d": 0.09, "w": "noise", "v": 0.18, "s": 1.0, "n": 1.0, "lp": 0.28, "a": 0.001},
		{"f": 90.0, "d": 0.10, "w": "sine", "v": 0.10, "s": 0.80, "n": 0.0, "lp": 0.16, "a": 0.002},
	],
	"step": [
		{"f": 240.0, "d": 0.045, "w": "noise", "v": 0.07, "s": 1.0, "n": 1.0, "lp": 0.35, "a": 0.001},
	],
	"ui_move": [
		{"f": 520.0, "d": 0.04, "w": "triangle", "v": 0.09, "s": 1.20, "n": 0.0, "lp": 0.9, "a": 0.001},
	],
	"ui_confirm": [
		{"f": 660.0, "d": 0.08, "w": "triangle", "v": 0.12, "s": 1.45, "n": 0.0, "lp": 0.9, "a": 0.002},
		{"f": 990.0, "d": 0.10, "w": "sine", "v": 0.08, "s": 1.25, "n": 0.0, "lp": 0.9, "a": 0.004},
	],
}

## 8 个和弦 × 8 步 = 64 步循环；每步 0.32 秒，约 20.5 秒。
const MUSIC_CHORDS := [
	[220.00, 261.63, 329.63],  # Am
	[174.61, 220.00, 261.63],  # F
	[261.63, 329.63, 392.00],  # C
	[196.00, 246.94, 293.66],  # G
	[146.83, 174.61, 220.00],  # Dm
	[116.54, 146.83, 174.61],  # Bb
	[174.61, 220.00, 261.63],  # F
	[164.81, 207.65, 246.94],  # E
]

## 章节/Boss 变奏：同一 64 步轮转结构，换和弦色彩与鼓点密度（纯表现）。
const MUSIC_THEMES := {
	2: [
		[293.66, 349.23, 440.00], [261.63, 311.13, 392.00], [233.08, 293.66, 349.23], [246.94, 311.13, 369.99],
		[293.66, 349.23, 440.00], [220.00, 277.18, 329.63], [261.63, 311.13, 392.00], [246.94, 293.66, 369.99],
	],
	3: [
		[146.83, 174.61, 220.00], [155.56, 185.00, 233.08], [130.81, 155.56, 196.00], [138.59, 164.81, 207.65],
		[146.83, 174.61, 220.00], [123.47, 155.56, 185.00], [130.81, 155.56, 196.00], [110.00, 138.59, 164.81],
	],
	0: [
		[110.00, 130.81, 164.81], [103.83, 123.47, 155.56], [98.00, 116.54, 146.83], [103.83, 123.47, 155.56],
		[110.00, 138.59, 164.81], [98.00, 116.54, 146.83], [92.50, 110.00, 138.59], [98.00, 116.54, 146.83],
	],
}

var _cache: Dictionary = {}
var _players: Array = []
var _music_players: Array = []
var _vol_master := 1.0
var _vol_music := 1.0
var _vol_sfx := 1.0
var _zone_theme := 1
var _zone_boss := false
var _muted := false
var _music_on := true
var _music_playing := false
var _music_t := 0.0
var _music_step := 0
var _unlocked := false
## 预热队列：标题界面分帧生成波形，避免第一次开枪/换和弦时卡顿。
var _warm: Array = []

func set_volumes(master: float, music: float, sfx: float) -> void:
	_vol_master = clampf(master, 0.0, 1.0)
	_vol_music = clampf(music, 0.0, 1.0)
	_vol_sfx = clampf(sfx, 0.0, 1.0)

func set_zone(theme: int, boss: bool) -> void:
	_zone_theme = theme
	_zone_boss = boss

func _ready() -> void:
	for i in range(24):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_music_players.append(p)
	_queue_warm()

func _queue_warm() -> void:
	for kind in SFX.keys():
		for layer in SFX[kind]:
			_warm.append(layer)
	for chord in MUSIC_CHORDS:
		for note in chord:
			_warm.append({"f": float(note), "d": 3.8, "w": "sine", "v": 0.10,
				"s": 1.0, "n": 0.0, "lp": 0.9, "a": 0.14})
		_warm.append({"f": float(chord[0]) * 0.5, "d": 0.52, "w": "triangle",
			"v": 0.18, "s": 1.0, "n": 0.0, "lp": 0.30, "a": 0.005})
		for note in chord:
			_warm.append({"f": float(note), "d": 0.30, "w": "triangle",
				"v": 0.10, "s": 1.0, "n": 0.0, "lp": 0.62, "a": 0.002})
			_warm.append({"f": float(note) * 2.0, "d": 0.30, "w": "triangle",
				"v": 0.10, "s": 1.0, "n": 0.0, "lp": 0.62, "a": 0.002})
	_warm.append({"f": 72.0, "d": 0.22, "w": "sine", "v": 0.16,
		"s": 0.72, "n": 0.0, "lp": 0.20, "a": 0.002})
	_warm.append({"f": 0.0, "d": 0.035, "w": "noise", "v": 0.04,
		"s": 1.0, "n": 1.0, "lp": 0.90, "a": 0.001})
	_warm.append({"f": 880.0, "d": 0.22, "w": "sine", "v": 0.05,
		"s": 1.4, "n": 0.0, "lp": 0.9, "a": 0.01})

func _warm_step() -> void:
	if _warm.is_empty():
		return
	var start := Time.get_ticks_usec()
	while not _warm.is_empty() and Time.get_ticks_usec() - start < 4000:
		var layer: Dictionary = _warm.pop_front()
		_stream(float(layer["f"]), float(layer["d"]), String(layer["w"]),
			float(layer["v"]), float(layer["s"]), float(layer["n"]),
			float(layer["lp"]), float(layer["a"]))

## 浏览器要求首次用户手势后才能启动音频上下文
func on_first_key() -> void:
	_unlocked = true
	if _music_on and not _music_playing:
		start_music()

func _make_wav(freq: float, dur: float, wave: String, vol: float,
		slide: float, noise_mix: float, lp: float, attack: float) -> AudioStreamWAV:
	var n: int = maxi(1, int(MIX * dur))
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var lp_state := 0.0
	var atk := maxf(0.001, attack)
	var alpha := clampf(lp, 0.01, 1.0)
	var use_noise := noise_mix > 0.0 or wave == "noise"
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(MIX)
		var f := freq * (1.0 + (slide - 1.0) * u)
		phase += TAU * f / float(MIX)
		var osc := 0.0
		match wave:
			"sine": osc = sin(phase)
			"triangle": osc = 2.0 / PI * asin(sin(phase))
			"saw": osc = 2.0 * (fmod(phase / TAU, 1.0) - 0.5)
			"square": osc = 1.0 if sin(phase) >= 0.0 else -1.0
			"noise": osc = Rng.randf("presentation") * 2.0 - 1.0
			_: osc = sin(phase)
		var raw := osc
		if use_noise and wave != "noise":
			raw = osc * (1.0 - noise_mix) + (Rng.randf("presentation") * 2.0 - 1.0) * noise_mix
		lp_state += (raw - lp_state) * alpha
		var env := minf(1.0, t / atk) * pow(1.0 - u, 2.0)
		var v := int(clampf(lp_state * env * vol * MASTER * 32767.0, -32767.0, 32767.0))
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX
	w.stereo = false
	w.data = data
	return w

func _stream(freq: float, dur: float, wave: String, vol: float,
		slide: float, noise_mix: float, lp: float, attack: float) -> AudioStreamWAV:
	var key := "%.3f_%.3f_%s_%.3f_%.3f_%.3f_%.3f_%.3f" % [
		freq, dur, wave, vol, slide, noise_mix, lp, attack]
	if not _cache.has(key):
		_cache[key] = _make_wav(freq, dur, wave, vol, slide, noise_mix, lp, attack)
	return _cache[key]

func _free_player(players: Array) -> AudioStreamPlayer:
	for p in players:
		if not p.playing:
			return p
	return null

func _play_layer(layer: Dictionary, pitch: float, vol_db: float, music: bool) -> void:
	var p := _free_player(_music_players if music else _players)
	if p == null:
		return
	var stream := _stream(float(layer["f"]), float(layer["d"]), String(layer["w"]),
		float(layer["v"]), float(layer["s"]), float(layer["n"]),
		float(layer["lp"]), float(layer["a"]))
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = vol_db
	p.play()

func _play_layers(kind: String) -> void:
	if _muted or not _unlocked or not SFX.has(kind):
		return
	var vol := _vol_master * _vol_sfx
	if vol <= 0.001:
		return
	var layers: Array = SFX[kind]
	var pitch := 1.0 + Rng.frnd("presentation", -0.045, 0.045)
	var vol_db := Rng.frnd("presentation", -1.5, 1.5) + linear_to_db(vol)
	for layer in layers:
		_play_layer(layer, pitch, vol_db, false)

func play(kind: String) -> void:
	_play_layers(kind)

func shoot() -> void: play("shoot")
func hit() -> void: play("hit")
func kill() -> void: play("kill")
func bounce() -> void: play("bounce")
func hurt() -> void: play("hurt")
func pickup() -> void: play("pickup")
func door() -> void: play("door")
func clear() -> void: play("clear")
func boss_dead() -> void: play("boss_dead")
func boss_intro() -> void: play("boss_intro")
func charge_up() -> void: play("charge_up")
func charge() -> void: play("charge")
func boss_rage() -> void: play("boss_rage")
func next_floor() -> void: play("next_floor")
func coin() -> void: play("coin")
func denied() -> void: play("denied")
func rage_ready() -> void: play("rage_ready")
func boom() -> void: play("boom")
func thunder() -> void: play("thunder")
func boss_hurt() -> void: play("boss_hurt")
func explode() -> void: play("explode")
func wall_splat() -> void: play("wall_splat")
func footstep() -> void: play("step")
func ui_move() -> void: play("ui_move")
func ui_confirm() -> void: play("ui_confirm")

func start_music() -> void:
	_unlocked = true
	if _music_playing:
		return
	_music_playing = true
	_music_t = 0.0
	_music_step = 0
	_music_tick(0)

func stop_music() -> void:
	_music_playing = false
	for p in _music_players:
		p.stop()

func toggle_mute() -> void:
	_muted = not _muted
	AudioServer.set_bus_mute(0, _muted)

func toggle_music() -> void:
	_music_on = not _music_on
	if not _music_on:
		stop_music()
	elif _unlocked:
		start_music()

func is_muted() -> bool: return _muted
func music_enabled() -> bool: return _music_on
func volume_data() -> Dictionary: return {"master": _vol_master, "music": _vol_music, "sfx": _vol_sfx}
func zone_data() -> Dictionary: return {"theme": _zone_theme, "boss": _zone_boss}

func _music_play(freq: float, dur: float, wave: String, vol: float,
		slide: float, noise_mix: float, lp: float, attack: float) -> void:
	var layer := {"f": freq, "d": dur, "w": wave, "v": vol,
		"s": slide, "n": noise_mix, "lp": lp, "a": attack}
	# 原 Music 总线 -1 dB 的响度改由播放器自身控制。
	var mv := _vol_master * _vol_music
	if mv <= 0.001:
		return
	_play_layer(layer, 1.0, -1.0 + linear_to_db(mv), true)

func _zone_chords() -> Array:
	if _zone_boss:
		return MUSIC_THEMES[0]
	if _zone_theme == 2:
		return MUSIC_THEMES[2]
	if _zone_theme == 3:
		return MUSIC_THEMES[3]
	return MUSIC_CHORDS

# 音符时长略长于步长，让和弦与琶音交叠，避免小节后半段出现静音空洞。
func _music_tick(step: int) -> void:
	var chords := _zone_chords()
	var chord_i := int(step / 8) % chords.size()
	var chord: Array = chords[chord_i]
	var pos := step % 8
	if pos == 0:
		for note in chord:
			_music_play(float(note), 3.8, "sine", 0.10, 1.0, 0.0, 0.9, 0.14)
	if pos % 2 == 0:
		_music_play(float(chord[0]) * 0.5, 0.52, "triangle", 0.18, 1.0, 0.0, 0.30, 0.005)
	var arp_i := (step + (1 if pos >= 4 else 0)) % chord.size()
	var arp_note := float(chord[arp_i]) * (2.0 if pos % 4 == 2 else 1.0)
	_music_play(arp_note, 0.30, "triangle", 0.10, 1.0, 0.0, 0.62, 0.002)
	if pos % 2 == 0:
		_music_play(0.0, 0.035, "noise", 0.04, 1.0, 1.0, 0.90, 0.001)
	if pos == 0 or pos == 4:
		_music_play(72.0, 0.22, "sine", 0.16, 0.72, 0.0, 0.20, 0.002)
	if _zone_boss:
		if pos == 0 or pos == 4:
			_music_play(0.0, 0.09, "noise", 0.10, 1.0, 1.0, 0.35, 0.001)
		if pos == 2 or pos == 6:
			_music_play(0.0, 0.05, "noise", 0.06, 1.0, 1.0, 0.65, 0.001)
	if pos == 6 and chord_i % 2 == 1:
		_music_play(880.0, 0.22, "sine", 0.05, 1.4, 0.0, 0.9, 0.01)

func _process(delta: float) -> void:
	_warm_step()
	if not _music_playing or _muted or not _music_on or not _unlocked:
		return
	_music_t += delta
	while _music_t >= MUSIC_STEP:
		_music_t -= MUSIC_STEP
		_music_step = (_music_step + 1) % MUSIC_STEPS
		_music_tick(_music_step)
