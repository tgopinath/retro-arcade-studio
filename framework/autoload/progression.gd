extends Node
## Level progression for level-based games (Brick Breaker, etc.).
## Section "progression"[game_id] = {unlocked: int (highest playable, 1-based), stars: {level: 0..3}}

signal level_completed(game_id: String, level: int, stars: int)


func _g(game_id: String) -> Dictionary:
	var p := SaveManager.section("progression")
	if not p.has(game_id):
		p[game_id] = {"unlocked": 1, "stars": {}}
	return p[game_id]


func unlocked(game_id: String) -> int:
	return max(1, SaveManager.as_int(_g(game_id).get("unlocked", 1)))


func is_unlocked(game_id: String, level: int) -> bool:
	return level <= unlocked(game_id)


func stars(game_id: String, level: int) -> int:
	return SaveManager.as_int(_g(game_id)["stars"].get(str(level), 0))


func total_stars(game_id: String) -> int:
	var n := 0
	for k in _g(game_id)["stars"]:
		n += SaveManager.as_int(_g(game_id)["stars"][k])
	return n


## Records a completed level, keeps the best star rating and unlocks the next level.
func complete(game_id: String, level: int, star_count: int, level_count: int) -> void:
	var g := _g(game_id)
	star_count = clampi(star_count, 0, 3)
	if star_count > stars(game_id, level):
		g["stars"][str(level)] = star_count
	if level >= unlocked(game_id) and level < level_count:
		g["unlocked"] = level + 1
	SaveManager.mark_dirty()
	Analytics.track("level_complete", {"game": game_id, "level": level, "stars": star_count})
	level_completed.emit(game_id, level, star_count)
