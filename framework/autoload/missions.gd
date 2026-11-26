extends Node
## Missions: a rotating set of 3 active goals per game. Each mission is either
## per-run ("drive 2000 m in one run": compared against the run's stats) or
## cumulative (uses Achievements stats, e.g. "collect 500 coins in total").
## Completing one pays coins and pulls in the next mission from the list.
##
## Descriptor: "missions": [{id, desc, stat, goal, per_run: bool, coins}]
## Games call Missions.report_run(game_id, {stat: value}) at game over.

signal completed(game_id: String, mission: Dictionary)

const ACTIVE := 3

var _defs: Dictionary = {}
var _m: Dictionary


func _ready() -> void:
	_bind()
	SaveManager.reset_done.connect(_bind)


func _bind() -> void:
	_m = SaveManager.section("missions")


func register(game_id: String, defs: Array) -> void:
	_defs[game_id] = defs


func _state(game_id: String) -> Dictionary:
	if not _m.has(game_id):
		_m[game_id] = {"next": 0, "active": []}
	var s: Dictionary = _m[game_id]
	var defs: Array = _defs.get(game_id, [])
	while s.active.size() < mini(ACTIVE, defs.size()) and SaveManager.as_int(s.next) < defs.size() * 100:
		var idx := SaveManager.as_int(s.next) % defs.size()
		s.next = SaveManager.as_int(s.next) + 1
		var id: String = defs[idx].id
		if not id in s.active:
			s.active.append(id)
	return s


func active(game_id: String) -> Array:
	var out: Array = []
	for id in _state(game_id).active:
		for d in _defs.get(game_id, []):
			if d.id == id:
				out.append(d)
	return out


## Current progress toward a mission (best run value for per-run missions).
func progress(game_id: String, d: Dictionary) -> int:
	if d.get("per_run", false):
		return SaveManager.as_int(_state(game_id).get("best_" + d.id, 0))
	return Achievements.stat(game_id, d.stat)


## Reports a finished run. Returns the missions completed by it.
func report_run(game_id: String, run_stats: Dictionary) -> Array:
	var s := _state(game_id)
	var done: Array = []
	for d in active(game_id):
		var v: int
		if d.get("per_run", false):
			v = int(run_stats.get(d.stat, 0))
			s["best_" + d.id] = maxi(v, SaveManager.as_int(s.get("best_" + d.id, 0)))
		else:
			v = Achievements.stat(game_id, d.stat)
		if v >= int(d.goal):
			done.append(d)
	for d in done:
		s.active.erase(d.id)
		s.erase("best_" + d.id)
		Economy.add_coins(int(d.get("coins", 25)), "mission")
		Analytics.track("mission", {"game": game_id, "id": d.id})
		completed.emit(game_id, d)
	SaveManager.mark_dirty()
	_state(game_id)   # refill
	return done
