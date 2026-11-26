extends Node
## Achievements for every game, plus per-game stat counters.
##
## Games declare achievements in their descriptor:
##   {"id": "first_win", "title": "...", "desc": "...", "coins": 20,
##    "stat": "games_played", "goal": 1}
## Calling add_stat()/set_stat_max() auto-unlocks any achievement whose stat
## reaches its goal. Achievements without a stat are unlocked with unlock().

signal unlocked(game_id: String, def: Dictionary)

var _defs: Dictionary = {}  # game_id -> Array[Dictionary]
var _a: Dictionary


func _ready() -> void:
	_bind()
	SaveManager.reset_done.connect(_bind)


func _bind() -> void:
	_a = SaveManager.section("achievements")
	for k in ["done", "stats"]:
		if not _a.has(k):
			_a[k] = {}


func register(game_id: String, defs: Array) -> void:
	_defs[game_id] = defs


func defs(game_id: String) -> Array:
	return _defs.get(game_id, [])


func all_games() -> Array:
	return _defs.keys()


func is_unlocked(game_id: String, ach_id: String) -> bool:
	return _a["done"].has(game_id + ":" + ach_id)


func unlocked_count(game_id: String) -> int:
	var n := 0
	for d in defs(game_id):
		if is_unlocked(game_id, d.id):
			n += 1
	return n


func stat(game_id: String, stat_name: String) -> int:
	return SaveManager.as_int(_a["stats"].get(game_id + ":" + stat_name, 0))


func add_stat(game_id: String, stat_name: String, amount := 1) -> void:
	_a["stats"][game_id + ":" + stat_name] = stat(game_id, stat_name) + amount
	SaveManager.mark_dirty()
	_check(game_id, stat_name)


## For "best ever" style stats (e.g. longest snake).
func set_stat_max(game_id: String, stat_name: String, value: int) -> void:
	if value <= stat(game_id, stat_name):
		return
	_a["stats"][game_id + ":" + stat_name] = value
	SaveManager.mark_dirty()
	_check(game_id, stat_name)


func unlock(game_id: String, ach_id: String) -> bool:
	if is_unlocked(game_id, ach_id):
		return false
	var def := {}
	for d in defs(game_id):
		if d.id == ach_id:
			def = d
	if def.is_empty():
		push_warning("Achievements: unknown %s:%s" % [game_id, ach_id])
		return false
	_a["done"][game_id + ":" + ach_id] = Time.get_date_string_from_system()
	SaveManager.mark_dirty()
	var reward := int(def.get("coins", 0))
	if reward > 0:
		Economy.add_coins(reward, "achievement")
	Analytics.track("achievement", {"game": game_id, "id": ach_id})
	unlocked.emit(game_id, def)
	return true


func _check(game_id: String, stat_name: String) -> void:
	var v := stat(game_id, stat_name)
	for d in defs(game_id):
		if d.get("stat", "") == stat_name and v >= int(d.get("goal", 1)):
			unlock(game_id, d.id)
