class_name SeedCodec
## P3-D 种子码：内部 31 位非负整数 <-> DD-XXXX-XXXX。
## 字符集 32 位（去掉易混淆 I/L/O/U），7 位载荷 + 1 位校验（前 7 位字符值之和 mod 32）。

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const PREFIX := "DD"

static func encode(seed: int) -> String:
	var n := clampi(seed, 0, 0x7fffffff)
	var chars: Array = []
	for i in range(7):
		chars.push_front(ALPHABET.substr(n & 31, 1))
		n = n >> 5
	var sum := 0
	for ch in chars:
		sum += ALPHABET.find(str(ch))
	chars.append(ALPHABET.substr(sum % 32, 1))
	var all := "".join(chars)
	return "%s-%s-%s" % [PREFIX, all.substr(0, 4), all.substr(4, 4)]

static func decode(code: String) -> Dictionary:
	var s := code.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if s.begins_with(PREFIX):
		s = s.substr(PREFIX.length())
	if s.length() != 8:
		return {"ok": false, "seed": -1, "error": "种子码长度应为 DD-XXXX-XXXX"}
	var vals: Array = []
	for i in range(8):
		var idx := ALPHABET.find(s.substr(i, 1))
		if idx < 0:
			return {"ok": false, "seed": -1, "error": "种子码包含非法字符"}
		vals.append(idx)
	var sum := 0
	for i in range(7):
		sum += int(vals[i])
	if int(vals[7]) != sum % 32:
		return {"ok": false, "seed": -1, "error": "种子码校验位错误"}
	var n := 0
	for i in range(7):
		n = (n << 5) | int(vals[i])
	if n > 0x7fffffff:
		return {"ok": false, "seed": -1, "error": "种子码数值超出范围"}
	return {"ok": true, "seed": n, "error": ""}
