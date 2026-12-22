class_name Daily
## P3-D 每日种子：只依赖日期字符串与当前规则版本，不读取时钟；界面/CLI 显式传入日期。

const SALT := "duoduo-daily-v1:"

static func seed_for(date_utc: String) -> int:
	var h := (SALT + Config.RULESET_VERSION + ":" + date_utc).sha256_text()
	return h.substr(0, 8).hex_to_int() & 0x7fffffff

static func character_for(date_utc: String) -> String:
	var h := (SALT + "character:" + Config.RULESET_VERSION + ":" + date_utc).sha256_text()
	var base := Characters.base_ids()
	var idx := h.substr(0, 2).hex_to_int() % base.size()
	return String(base[idx])

static func config_for(date_utc: String) -> Dictionary:
	return {
		"seed": seed_for(date_utc),
		"character": character_for(date_utc),
		"dailyDate": date_utc,
		"unlockSetHash": "daily:" + Config.RULESET_VERSION,
	}
