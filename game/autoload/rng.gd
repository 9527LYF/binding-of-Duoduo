extends Node
## 双轨随机封装：显式种子时用 mulberry32 生成可复现序列；math_random() 仍委托引擎随机源。
## 注意：当前 math_random() 调用点尚未纳入确定性范围，现状审计见 docs/determinism.md。

const MASK := 0xFFFFFFFF
var _state: int = 0
var _seeded := false
var _native := RandomNumberGenerator.new()

func _ready() -> void:
	_native.randomize()

func seed_run(s: int) -> void:
	_state = s & MASK
	_seeded = true

func _imul(x: int, y: int) -> int:
	return ((x & MASK) * (y & MASK)) & MASK

func _next_u32() -> int:
	_state = (_state + 0x6D2B79F5) & MASK
	var a: int = _state
	var t: int = _imul(a ^ (a >> 15), 1 | a)
	t = ((t + _imul(t ^ (t >> 7), 61 | t)) ^ t) & MASK
	return (t ^ (t >> 14)) & MASK

func rand() -> float:
	if not _seeded:
		return _native.randf()
	return float(_next_u32()) / 4294967296.0

## 旧版 44 处 Math.random() 的等价入口
func math_random() -> float:
	return _native.randf()

func frnd(a: float, b: float) -> float:
	return a + (b - a) * rand()

func rnd(a: float, b: float) -> float:
	return frnd(a, b)

func irnd(a: int, b: int) -> int:
	return int(floor(a + (b - a + 1) * rand()))

func pick(arr: Array):
	if arr.is_empty():
		return null
	return arr[int(floor(rand() * arr.size()))]

func chance(p: float) -> bool:
	return rand() < p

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
