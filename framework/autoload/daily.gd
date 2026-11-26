extends Node
## Daily challenge framework.
##
## Each game gets one deterministic challenge per calendar day: a seed (so
## every run that day has the same layout) and a target score derived from
## the descriptor's "daily" config:
##   "daily": {"title": "...", "base_target": 300, "step": 50, "variants": 5, "reward": 40}
## Completing it pays out once per day and extends a studio-wide streak.

signal completed(game_id: String, reward: int)

var _d: Dictionary
var date_override := ""  # tests set this to fake a date


func _ready() -> void:
	_bind()
	SaveManager.reset_done.connect(_bind)


func _bind() -> void:
	_d = SaveManager.section("daily")
	if not _d.has("done"):
		_d["done"] = {}


func today() -> String:
	return date_override if date_override != "" else Time.get_date_string_from_system()


func seed_for(game_id: String, date := "") -> int:
	return abs(hash(game_id + "@" + (date if date != "" else today())))


func challenge(game_id: String) -> Dictionary:
	var g: GameDescriptor = Games.get_game(game_id)
	var cfg: Dictionary = g.daily if g else {}
	var s := seed_for(game_id)
	var variants: int = max(1, int(cfg.get("variants", 5)))
	var target := int(cfg.get("base_target", 100)) + (s % variants) * int(cfg.get("step", 25))
	return {
		"date": today(),
		"seed": s,
		"title": cfg.get("title", "Daily Challenge"),
		"target": target,
		"reward": int(cfg.get("reward", 40)),
		"done": is_done(game_id),
	}


func is_done(game_id: String) -> bool:
	return str(_d["done"].get(game_id, "")) == today()


## Call at game over in daily mode. Returns the reward paid (0 if not met / already done).
func report(game_id: String, score: int) -> int:
	var c := challenge(game_id)
	if c.done or score < c.target:
		return 0
	_d["done"][game_id] = today()
	_update_streak()
	SaveManager.mark_dirty()
	Economy.add_coins(c.reward, "daily")
	Analytics.track("daily_complete", {"game": game_id, "score": score})
	completed.emit(game_id, c.reward)
	return c.reward


var streak: int:
	get: return SaveManager.as_int(_d.get("streak", 0))


func _update_streak() -> void:
	var last := str(_d.get("last_day", ""))
	if last == today():
		return
	var yesterday := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(today()) - 86400)
	_d["streak"] = streak + 1 if last == yesterday else 1
	_d["last_day"] = today()
