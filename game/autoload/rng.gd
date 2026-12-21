extends Node
## 命名流随机源（P1 确定性核心）：
## - 每个领域一条独立 RandomNumberGenerator，流种子由主种子经 SHA-256 域分隔派生；
## - 流之间互不消耗：表现层调用不会改变 generation/combat/loot/bot 的序列；
## - 玩法代码只能显式传入流名；未知流名会报错，不做静默回退；
## - state_snapshot() 只导出玩法流的 seed/state，presentation 不进玩法摘要。

const STREAMS := ["generation", "combat", "loot", "bot", "presentation"]
## 进入逻辑摘要的玩法流；bot 是仿真输入源的私有随机（回放时输入已固化）、presentation 是纯表现，
## 两者都不进 digest/snapshot，保证「多调用表现随机 / 录制回放 Bot 输入」不改变玩法摘要。
const DIGEST_STREAMS := ["generation", "combat", "loot"]
const DERIVATION_DOMAIN := "duoduo/rng/v1/"

var run_seed: int = 0
var _rng: Dictionary = {}

func _ready() -> void:
	reset_run(0)

## 开局/重开唯一入口：主种子显式传入，所有流同步重置。
func reset_run(seed_value: int) -> void:
	run_seed = seed_value
	for stream in STREAMS:
		var r := RandomNumberGenerator.new()
		r.seed = _derive_seed(String(stream), seed_value)
		_rng[stream] = r

func _derive_seed(stream: String, seed_value: int) -> int:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((DERIVATION_DOMAIN + stream + ":" + str(seed_value)).to_utf8_buffer())
	var h: PackedByteArray = ctx.finish()
	var hi: int = int(h.decode_u32(0))
	var lo: int = int(h.decode_u32(4))
	return (hi << 32) | lo

func _stream(stream: String) -> RandomNumberGenerator:
	if _rng.has(stream):
		return _rng[stream]
	push_error("Rng: 未知随机流 '%s'（允许: %s）" % [stream, ", ".join(STREAMS)])
	return _rng["presentation"]

## 仅在“新开一局且未显式给种子”时调用一次；之后种子作为整数保存与显示。
func generate_seed() -> int:
	var c := Crypto.new()
	var bytes: PackedByteArray = c.generate_random_bytes(4)
	return int(bytes.decode_u32(0) & 0xFFFFFF)

func randf(stream: String) -> float:
	return _stream(stream).randf()

## 兼容旧调用名：rand(stream)
func rand(stream: String) -> float:
	return _stream(stream).randf()

func chance(stream: String, p: float) -> bool:
	return _stream(stream).randf() < p

func frnd(stream: String, a: float, b: float) -> float:
	return a + (b - a) * _stream(stream).randf()

func rnd(stream: String, a: float, b: float) -> float:
	return frnd(stream, a, b)

func irnd(stream: String, a: int, b: int) -> int:
	return int(floor(float(a) + float(b - a + 1) * _stream(stream).randf()))

func randi_range(stream: String, a: int, b: int) -> int:
	return _stream(stream).randi_range(a, b)

func pick(stream: String, arr: Array):
	if arr.is_empty():
		return null
	return arr[int(floor(_stream(stream).randf() * float(arr.size())))]

## 玩法摘要/快照使用的随机状态：仅 generation/combat/loot；不含 bot 与 presentation。
func state_snapshot() -> Dictionary:
	var out: Dictionary = {}
	for stream in DIGEST_STREAMS:
		var r: RandomNumberGenerator = _stream(String(stream))
		out[stream] = {"seed": r.seed, "state": r.state}
	return out

func state_snapshot_all() -> Dictionary:
	var out: Dictionary = {}
	for stream in STREAMS:
		var r: RandomNumberGenerator = _stream(String(stream))
		out[stream] = {"seed": r.seed, "state": r.state}
	return out

## 验收用：额外消耗 N 次表现流随机；不得影响任何玩法摘要。
func churn_presentation(count: int) -> void:
	var r := _stream("presentation")
	for _i in range(count):
		r.randf()

func clamp_num(v: float, a: float, b: float) -> float:
	return clampf(v, a, b)

func clamp01(v: float) -> float:
	return clampf(v, 0.0, 1.0)

func lerp_num(a: float, b: float, t: float) -> float:
	return lerpf(a, b, t)

func dist(ax: float, ay: float, bx: float, by: float) -> float:
	return Vector2(ax - bx, ay - by).length()

func ang_to(ax: float, ay: float, bx: float, by: float) -> float:
	return atan2(by - ay, bx - ax)
