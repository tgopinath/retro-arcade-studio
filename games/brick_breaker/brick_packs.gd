class_name BrickPacks
extends RefCounted
## Brick Breaker worlds and the generated level packs (levels 501-1500).
##
## Levels come in worlds of 50. Worlds 1-10 are the original 500 levels
## (BrickLevels, unchanged). Worlds 11-30 are themed packs generated here,
## deterministically from the level number: every candidate wall goes through the
## same quality check as the Level of the day (brick_daily.gd check(): every brick
## reachable past steel, at least 3 kinds of breakable brick, no steel on sliding
## rows, at most a quarter steel, at most 10 bombs, 18-100 breakable bricks, the
## bottom row has something to hit). A wall that fails is dropped and the next
## sub-seed is tried, so every pack level has passed it. Boss levels (every 10th)
## put the boss above a wall that passes the same check.
##
## A world opens when its first level is unlocked (the usual level-by-level
## unlock order), so existing saves keep their progress and stars.

const WORLD_SIZE := 50
const FIRST_PACK := 501          # levels before this are BrickLevels' own
const LAST := 1500
const MAX_TRIES := 96
const LOTD := preload("res://games/brick_breaker/brick_daily.gd")

## Worlds 1-10: the original levels. name, accent colour.
const CLASSIC := [
	["Starter Street", "#3ad1c8"], ["Pattern Park", "#6c8cff"], ["Slider Sands", "#ffc93c"], ["Steel Yard", "#9aa4c7"],
	["Boom Town", "#ff6b3d"], ["Tall Walls", "#b46cff"], ["Triple Trouble", "#ff5a7a"], ["Critter Cove", "#5ee38a"],
	["Rocket Ridge", "#ff8f4a"], ["Summit 500", "#ffd23c"],
]
## Worlds 11-30: the generated packs. Each theme sets the masks (BrickLevels._mask
## patterns), wall height, mirror chance and how often sliders, steel, bombs and
## 3-hit bricks appear (scaled up through the pack and across all 20 packs).
const PACKS := [
	{"name": "Neon Gardens", "accent": "#7dff3d", "masks": [1, 2, 8, 12], "rows": 7, "mirror": 0.9, "slide": 0.10, "steel": 0.03, "bomb": 0.05, "tough": 0.25},
	{"name": "Checker Bay", "accent": "#3dfcff", "masks": [3, 13, 16], "rows": 8, "mirror": 0.8, "slide": 0.12, "steel": 0.04, "bomb": 0.05, "tough": 0.30},
	{"name": "Candy Clouds", "accent": "#ff9ec7", "masks": [2, 8, 10, 17], "rows": 7, "mirror": 0.95, "slide": 0.08, "steel": 0.02, "bomb": 0.06, "tough": 0.28},
	{"name": "Iron Works", "accent": "#c4cce8", "masks": [0, 5, 15], "rows": 8, "mirror": 0.7, "slide": 0.10, "steel": 0.09, "bomb": 0.04, "tough": 0.32},
	{"name": "Firecracker Alley", "accent": "#ff3d3d", "masks": [4, 9, 19], "rows": 8, "mirror": 0.6, "slide": 0.12, "steel": 0.03, "bomb": 0.10, "tough": 0.30},
	{"name": "Glacier Steps", "accent": "#bfefff", "masks": [1, 12, 14], "rows": 9, "mirror": 0.85, "slide": 0.18, "steel": 0.04, "bomb": 0.04, "tough": 0.36},
	{"name": "Temple Run", "accent": "#e0c48e", "masks": [6, 15, 16], "rows": 9, "mirror": 0.9, "slide": 0.10, "steel": 0.07, "bomb": 0.05, "tough": 0.40},
	{"name": "Kolam Court", "accent": "#b5452f", "masks": [2, 13, 16, 17], "rows": 9, "mirror": 1.0, "slide": 0.10, "steel": 0.05, "bomb": 0.05, "tough": 0.40},
	{"name": "Space Critters", "accent": "#b46cff", "masks": [7, 18, 3], "rows": 8, "mirror": 0.8, "slide": 0.14, "steel": 0.05, "bomb": 0.06, "tough": 0.42},
	{"name": "Drift Desert", "accent": "#ffc93c", "masks": [4, 9, 10], "rows": 9, "mirror": 0.5, "slide": 0.30, "steel": 0.04, "bomb": 0.05, "tough": 0.42},
	{"name": "Circuit City", "accent": "#3d8bff", "masks": [5, 13, 19], "rows": 10, "mirror": 0.7, "slide": 0.16, "steel": 0.08, "bomb": 0.06, "tough": 0.46},
	{"name": "Lava Lanes", "accent": "#ff6b3d", "masks": [0, 4, 11], "rows": 9, "mirror": 0.6, "slide": 0.18, "steel": 0.05, "bomb": 0.11, "tough": 0.48},
	{"name": "Crystal Caves", "accent": "#7fe7ff", "masks": [2, 14, 17], "rows": 10, "mirror": 0.9, "slide": 0.16, "steel": 0.07, "bomb": 0.05, "tough": 0.50},
	{"name": "Clockwork Tower", "accent": "#c98f4a", "masks": [6, 15, 16, 19], "rows": 10, "mirror": 0.8, "slide": 0.20, "steel": 0.08, "bomb": 0.06, "tough": 0.52},
	{"name": "Storm Front", "accent": "#9a6bff", "masks": [9, 10, 12], "rows": 10, "mirror": 0.6, "slide": 0.28, "steel": 0.06, "bomb": 0.07, "tough": 0.54},
	{"name": "Fortress Gate", "accent": "#8a93b8", "masks": [0, 6, 11, 15], "rows": 10, "mirror": 0.85, "slide": 0.16, "steel": 0.10, "bomb": 0.05, "tough": 0.56},
	{"name": "Galaxy Rings", "accent": "#ff3df2", "masks": [16, 2, 18], "rows": 10, "mirror": 0.9, "slide": 0.22, "steel": 0.07, "bomb": 0.07, "tough": 0.58},
	{"name": "Thunder Dome", "accent": "#ffe83d", "masks": [1, 8, 14, 17], "rows": 11, "mirror": 0.8, "slide": 0.24, "steel": 0.08, "bomb": 0.08, "tough": 0.60},
	{"name": "Shadow Maze", "accent": "#5f6788", "masks": [3, 5, 13, 19], "rows": 11, "mirror": 0.7, "slide": 0.26, "steel": 0.09, "bomb": 0.07, "tough": 0.62},
	{"name": "Grand Finale", "accent": "#ffd23c", "masks": [0, 2, 7, 8, 12, 16, 18], "rows": 11, "mirror": 0.85, "slide": 0.26, "steel": 0.09, "bomb": 0.08, "tough": 0.66},
]


static func world_count() -> int:
	return LAST / WORLD_SIZE


## World number (1..30) of a level.
static func world_of(level: int) -> int:
	return clampi((level - 1) / WORLD_SIZE + 1, 1, world_count())


## {index, name, accent, first, last, pack} for world 1..30 (pack: false for the original levels).
static func world(i: int) -> Dictionary:
	i = clampi(i, 1, world_count())
	var first := (i - 1) * WORLD_SIZE + 1
	var info := {"index": i, "first": first, "last": first + WORLD_SIZE - 1, "pack": i > CLASSIC.size()}
	if i <= CLASSIC.size():
		info["name"] = CLASSIC[i - 1][0]
		info["accent"] = CLASSIC[i - 1][1]
	else:
		var p: Dictionary = PACKS[i - CLASSIC.size() - 1]
		info["name"] = p.name
		info["accent"] = p.accent
	return info


## A world is open once its first level is unlocked.
static func world_open(game_id: String, i: int) -> bool:
	return Progression.is_unlocked(game_id, world(i).first)


static func world_stars(game_id: String, i: int) -> int:
	var w := world(i)
	var n := 0
	for lv in range(w.first, w.last + 1):
		n += Progression.stars(game_id, lv)
	return n


## Rows for a pack level (FIRST_PACK..LAST). Deterministic.
static func rows(level: int) -> Array:
	return level_info(level).rows


## {rows, tries, report}: the first candidate wall for this level that passes the check.
static func level_info(level: int) -> Dictionary:
	var th: Dictionary = PACKS[clampi(world_of(level) - CLASSIC.size() - 1, 0, PACKS.size() - 1)]
	var boss := BrickLevels.is_boss(level)
	var pos := float((level - 1) % WORLD_SIZE) / float(WORLD_SIZE - 1)                 # 0..1 inside the world
	var d := clampf(float(level - FIRST_PACK) / float(LAST - FIRST_PACK), 0.0, 1.0)    # 0..1 over all packs
	for k in MAX_TRIES:
		var s := (level * 7349 + 1299709 + k * 15485863) & 0x7fffffff
		var wall := _wall(s, th, d, pos, boss)
		var rep: Dictionary = LOTD.check(wall)
		if rep.ok:
			var out: Array = (["B.........", ".........."] if boss else []) + wall
			return {"rows": out, "tries": k + 1, "report": rep}
	# Never reached for 501-1500 (the tests check every level), but stay safe.
	var fb := ["1111111111", "2222222222", "3333333333", "1x111111x1"]
	return {"rows": (["B.........", ".........."] if boss else []) + fb, "tries": MAX_TRIES + 1, "report": LOTD.check(fb)}


## Just the wall of a pack level (no boss marker): what the check looks at.
static func wall_rows(rows: Array) -> Array:
	var out := rows.duplicate()
	if not out.is_empty() and str(out[0]).begins_with("B"):
		out.pop_front()
		while not out.is_empty() and str(out[0]).trim_prefix(">").replace(".", "") == "":
			out.pop_front()
	return out


## One candidate wall. d: progress over all packs, pos: progress inside the world.
static func _wall(s: int, th: Dictionary, d: float, pos: float, boss: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var masks: Array = th.masks
	var pattern := int(masks[rng.randi() % masks.size()])
	var n_rows := clampi(int(th.rows) + rng.randi_range(-1, 1) + int(round(pos * 1.5)), 6, LOTD.Codes.MAX_ROWS)
	if boss:
		n_rows = clampi(n_rows - 2, 5, LOTD.Codes.MAX_ROWS - 2)   # room for the boss above
	var mirror := rng.randf() < float(th.mirror)
	var ramp := 0.6 + 0.4 * pos + 0.5 * d
	var out: Array = []
	for r in n_rows:
		var moving := r % 2 == 1 and rng.randf() < float(th.slide) * ramp
		var cells: Array = []
		cells.resize(LOTD.COLS)
		cells.fill(".")
		var width := LOTD.COLS / 2 if mirror else LOTD.COLS
		for c in width:
			if not BrickLevels._mask(pattern, c, r, n_rows):
				continue
			var roll := rng.randf()
			var ch := "1"
			if roll < float(th.steel) * ramp and not moving:
				ch = "#"
			elif roll < (float(th.steel) + float(th.bomb)) * ramp:
				ch = "x"
			elif roll < 0.25 + float(th.tough) * ramp * 0.6:
				ch = "3" if rng.randf() < float(th.tough) * ramp * 0.8 else "2"
			cells[c] = ch
			if mirror:
				cells[LOTD.COLS - 1 - c] = ch
		out.append((">" if moving else "") + "".join(PackedStringArray(cells)))
	return LOTD.Codes.trimmed(out)
