extends Node
## High scores per game and per mode. Keeps the best score, a top-10 table
## and play counts. Stored in SaveManager section "scores":
##   scores[game_id][mode] = {best, plays, top: [{s, d}]}

signal new_best(game_id: String, mode: String, score: int)

const TABLE_SIZE := 10


func _table(game_id: String, mode: String) -> Dictionary:
	var all := SaveManager.section("scores")
	if not all.has(game_id):
		all[game_id] = {}
	var g: Dictionary = all[game_id]
	if not g.has(mode):
		g[mode] = {"best": 0, "plays": 0, "top": []}
	return g[mode]


func best(game_id: String, mode: String = "") -> int:
	var all := SaveManager.section("scores")
	if not all.has(game_id):
		return 0
	if mode != "":
		return SaveManager.as_int(all[game_id].get(mode, {}).get("best", 0))
	var b := 0
	for m in all[game_id]:
		b = max(b, SaveManager.as_int(all[game_id][m].get("best", 0)))
	return b


func plays(game_id: String) -> int:
	var all := SaveManager.section("scores")
	var n := 0
	for m in all.get(game_id, {}):
		n += SaveManager.as_int(all[game_id][m].get("plays", 0))
	return n


func top(game_id: String, mode: String) -> Array:
	return _table(game_id, mode).get("top", [])


## Records a finished run. Returns {is_best, previous_best, rank} (rank 0 = not in table).
func submit(game_id: String, mode: String, score: int) -> Dictionary:
	var t := _table(game_id, mode)
	var prev := SaveManager.as_int(t.get("best", 0))
	t["plays"] = SaveManager.as_int(t.get("plays", 0)) + 1
	var is_best := score > prev
	if is_best:
		t["best"] = score
	var table: Array = t.get("top", [])
	var rank := 0
	if score > 0:
		var entry := {"s": score, "d": Time.get_date_string_from_system()}
		var inserted := false
		for i in table.size():
			if score > SaveManager.as_int(table[i].get("s", 0)):
				table.insert(i, entry)
				rank = i + 1
				inserted = true
				break
		if not inserted and table.size() < TABLE_SIZE:
			table.append(entry)
			rank = table.size()
		while table.size() > TABLE_SIZE:
			table.pop_back()
	t["top"] = table
	SaveManager.mark_dirty()
	if is_best:
		new_best.emit(game_id, mode, score)
	return {"is_best": is_best, "previous_best": prev, "rank": rank}
