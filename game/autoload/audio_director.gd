extends Node
## 运行时合成音效与背景音乐（AudioStreamWAV + AudioStreamPlayer 池），不依赖外部音频文件。

const MIX := 22050
const MASTER := 0.22

const SFX := {
	"shoot": [620.0, 0.07, "square", 0.20, 0.72],
	"hit": [220.0, 0.06, "triangle", 0.22, 0.60],
	"bounce": [880.0, 0.06, "sine", 0.18, 1.40],
	"hurt": [160.0, 0.18, "saw", 0.26, 0.55],
	"pickup": [720.0, 0.10, "square", 0.20, 1.55],
	"door": [300.0, 0.12, "triangle", 0.18, 0.80],
	"clear": [560.0, 0.22, "sine", 0.20, 1.60],
	"boss_dead": [120.0, 0.42, "saw", 0.28, 0.40],
	"charge_up": [300.0, 0.24, "sine", 0.20, 2.60],
	"charge": [420.0, 0.14, "saw", 0.20, 1.70],
	"boss_rage": [90.0, 0.36, "saw", 0.26, 1.30],
	"next_floor": [440.0, 0.26, "triangle", 0.22, 1.90],
	"coin": [980.0, 0.07, "square", 0.16, 1.25],
	"denied": [140.0, 0.12, "square", 0.18, 0.80],
	"rage_ready": [760.0, 0.30, "sine", 0.22, 1.80],
	"boom": [70.0, 0.34, "noise", 0.30, 0.35],
	"thunder": [1400.0, 0.22, "noise", 0.26, 0.45],
	"boss_hurt": [190.0, 0.20, "saw", 0.24, 0.70],
	"explode": [90.0, 0.26, "noise", 0.26, 0.40],
}

const BASS := [131.0, 131.0, 196.0, 196.0, 175.0, 147.0, 147.0, 110.0]
const LEAD := [523.0, 659.0, 784.0, 698.0, 659.0, 587.0, 523.0, 440.0]

var _cache: Dictionary = {}
var _players: Array = []
var _muted := false
var _music_on := true
var _music_playing := false
var _music_t := 0.0
var _music_step := 0
var _unlocked := false

func _ready() -> void:
	for i in range(16):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

## 浏览器要求首次用户手势后才能启动音频上下文
func on_first_key() -> void:
	_unlocked = true
	if _music_on and not _music_playing:
		start_music()

func _make_wav(freq: float, dur: float, wave: String, vol: float, slide: float) -> AudioStreamWAV:
	var n: int = maxi(1, int(MIX * dur))
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := freq * (1.0 + (slide - 1.0) * u)
		phase += TAU * f / float(MIX)
		var s := 0.0
		match wave:
			"sine": s = sin(phase)
			"square": s = 1.0 if sin(phase) >= 0.0 else -1.0
			"triangle": s = 2.0 / PI * asin(sin(phase))
			"saw": s = 2.0 * (fmod(phase / TAU, 1.0) - 0.5)
			"noise": s = Rng.randf("presentation") * 2.0 - 1.0
			_: s = sin(phase)
		var env := pow(1.0 - u, 2.2)
		var v := int(clampf(s * env * vol * MASTER * 32767.0, -32767.0, 32767.0))
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX
	w.stereo = false
	w.data = data
	return w

func _stream(freq: float, dur: float, wave: String, vol: float, slide: float) -> AudioStreamWAV:
	var key := "%d_%.3f_%s_%.2f_%.2f" % [int(freq), dur, wave, vol, slide]
	if not _cache.has(key):
		_cache[key] = _make_wav(freq, dur, wave, vol, slide)
	return _cache[key]

func _play(freq: float, dur: float, wave: String, vol: float, slide: float) -> void:
	if _muted or not _unlocked:
		return
	var stream := _stream(freq, dur, wave, vol, slide)
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.play()
			return

func play(kind: String) -> void:
	if not SFX.has(kind):
		return
	var a: Array = SFX[kind]
	_play(float(a[0]), float(a[1]), String(a[2]), float(a[3]), float(a[4]))

func shoot() -> void: play("shoot")
func hit() -> void: play("hit")
func bounce() -> void: play("bounce")
func hurt() -> void: play("hurt")
func pickup() -> void: play("pickup")
func door() -> void: play("door")
func clear() -> void: play("clear")
func boss_dead() -> void: play("boss_dead")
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

func start_music() -> void:
	_unlocked = true
	_music_playing = true
	_music_t = 0.0
	_music_step = 0

func stop_music() -> void:
	_music_playing = false

func toggle_mute() -> void:
	_muted = not _muted

func toggle_music() -> void:
	_music_on = not _music_on
	if not _music_on:
		_music_playing = false
	elif _unlocked:
		start_music()

func is_muted() -> bool: return _muted
func music_enabled() -> bool: return _music_on

func _process(delta: float) -> void:
	if not _music_playing or _muted or not _music_on or not _unlocked:
		return
	_music_t += delta
	if _music_t < 0.22:
		return
	_music_t = 0.0
	var i := _music_step % 8
	_play(BASS[i], 0.18, "triangle", 0.16, 1.0)
	_play(LEAD[i], 0.16, "square", 0.09, 1.0)
	_music_step += 1
