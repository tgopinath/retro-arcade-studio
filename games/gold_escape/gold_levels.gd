class_name GoldLevels
extends RefCounted
## Level data and movement rules for Gold Escape (side view, gravity).
## 150 levels are generated deterministically (76-150 run at full difficulty
## with capped gold/trap counts and cycle through the worlds again): floors every 3 rows with gaps,
## ladders between floors, rope bars over some gaps, gold on the floors, plus
## traps (crumbling bricks, spikes) and gems hidden inside bricks. Every
## level is validated with the same movement rules the player and guards use,
## so all gold and the exit are reachable without digging.

const EMPTY := 0
const BRICK := 1      # diggable, refills
const STONE := 2      # solid, not diggable
const LADDER := 3
const BAR := 4        # hand-over-hand rope
const CRUMBLE := 5    # looks like brick, collapses after being stood on
const SPIKES := 6     # deadly floor hazard (sits in an empty cell)
const W := 14
const H := 15
const COUNT := 150
const WORLDS := [
	{"name": "Jungle ruins", "sky": "#1f3b2c", "brick": "#c98f4a", "stone": "#5a5f72", "accent": "#5ee38a"},
	{"name": "Desert tomb", "sky": "#3b2a1f", "brick": "#e0b06a", "stone": "#7a6a5a", "accent": "#ffc93c"},
	{"name": "Ice cavern", "sky": "#14283b", "brick": "#8fd3f4", "stone": "#4a6a8a", "accent": "#7fe7ff"},
	{"name": "Lava mine", "sky": "#2a1414", "brick": "#c2623e", "stone": "#4a3a3a", "accent": "#ff8f4a"},
	{"name": "Sky temple", "sky": "#2a2a5a", "brick": "#d9dce8", "stone": "#7a7fa8", "accent": "#b46cff"},
]


static func world(level: int) -> Dictionary:
	if level > 75:
		return WORLDS[((level - 76) / 15) % WORLDS.size()]
	return WORLDS[clampi((level - 1) / 15, 0, WORLDS.size() - 1)]


static func solid(t: int) -> bool:
	return t == BRICK or t == STONE or t == CRUMBLE


## True if an actor in cell c is held up (won't fall).
static func supported(g: Array, c: Vector2i, extra_solid := {}) -> bool:
	var t := GridKit.at(g, c, STONE)
	if t == LADDER or t == BAR:
		return true
	var below := c + Vector2i.DOWN
	var tb := GridKit.at(g, below, STONE)
	return solid(tb) or tb == LADDER or extra_solid.has(below)


## Legal next cells from c under platform rules (used by player, guards and validation).
static func moves(g: Array, c: Vector2i, extra_solid := {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not supported(g, c, extra_solid):
		var d := c + Vector2i.DOWN
		if not solid(GridKit.at(g, d, STONE)):
			out.append(d)
		return out
	for dx in [Vector2i.LEFT, Vector2i.RIGHT]:
		var n: Vector2i = c + dx
		if GridKit.in_bounds(g, n) and not solid(GridKit.at(g, n)):
			out.append(n)
	if GridKit.at(g, c) == LADDER and GridKit.in_bounds(g, c + Vector2i.UP) and not solid(GridKit.at(g, c + Vector2i.UP)):
		out.append(c + Vector2i.UP)
	var dn := c + Vector2i.DOWN
	if GridKit.in_bounds(g, dn) and not solid(GridKit.at(g, dn)) and not extra_solid.has(dn):
		out.append(dn)
	return out


## BFS over the movement graph. Returns {dist, prev}.
static func reach(g: Array, start: Vector2i, extra_solid := {}) -> Dictionary:
	var dist := {start: 0}
	var prev := {}
	var q: Array[Vector2i] = [start]
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		for n in moves(g, c, extra_solid):
			if not dist.has(n):
				dist[n] = dist[c] + 1
				prev[n] = c
				q.append(n)
	return {"dist": dist, "prev": prev}


static func build(level: int, salt := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6700417 * level + 3 + salt
	var d := clampf((level - 1) / 74.0, 0.0, 1.0)
	var g := GridKit.make_grid(W, H, EMPTY)
	for x in W:
		GridKit.set_tile(g, Vector2i(x, H - 1), STONE)
	var floors := [H - 4, H - 7, H - 10, H - 13]
	for fy in floors:
		var x := 0
		while x < W:
			var seg := rng.randi_range(3, 7)
			for k in seg:
				if x + k < W:
					var t := BRICK if rng.randf() > 0.18 + 0.2 * d else STONE
					GridKit.set_tile(g, Vector2i(x + k, fy), t)
			x += seg
			var gap := rng.randi_range(1, 2) if rng.randf() < 0.55 + 0.2 * d else 0
			if gap > 0 and fy != floors[0] and rng.randf() < 0.5:
				for k in gap + 2:   # a rope bar spans the gap one row above
					if x - 1 + k < W:
						GridKit.set_tile(g, Vector2i(x - 1 + k, fy - 1), BAR)
			x += gap
	# Ladders: 2-3 between each pair of levels.
	var levels_y := [H - 1] + floors
	for i in range(levels_y.size() - 1):
		var lower: int = levels_y[i]
		var upper: int = levels_y[i + 1]
		for k in rng.randi_range(2, 3):
			var lx := rng.randi_range(0, W - 1)
			for y in range(upper - 1, lower):
				GridKit.set_tile(g, Vector2i(lx, y), LADDER)
			GridKit.set_tile(g, Vector2i(lx, upper), LADDER)
	var start := Vector2i(1, H - 2)
	GridKit.set_tile(g, start, EMPTY)
	# Exit door on the top floor.
	var top_y: int = floors.back() - 1
	var exit := Vector2i(rng.randi_range(W / 2, W - 2), top_y)
	_ensure_floor(g, exit)
	GridKit.set_tile(g, exit, EMPTY)
	# Make everything reachable by adding ladders where needed.
	_fix_reachability(g, start, rng, exit)
	var r: Dictionary = reach(g, start)
	if not r.dist.has(exit):
		exit = r.dist.keys().reduce(func(a, b): return a if a.y < b.y else b)
	# Gold on supported, reachable empty cells.
	var spots: Array = r.dist.keys().filter(func(c): return GridKit.at(g, c) == EMPTY and supported(g, c) and c != start and c != exit)
	spots = GridKit.shuffled(spots, rng)
	var gold := {}
	for i in mini(6 + mini(level, 90) / 6, spots.size()):
		gold[spots[i]] = true
	# Traps: crumbling bricks and spikes, never under gold, the start or the exit,
	# and only where reachability still holds.
	var traps := 0
	var target_traps := mini(level, 120) / 8
	for attempt in 60:
		if traps >= target_traps:
			break
		var c: Vector2i = Vector2i(rng.randi_range(0, W - 1), floors[rng.randi() % floors.size()])
		if GridKit.at(g, c) != BRICK or gold.has(c + Vector2i.UP) or c + Vector2i.UP == start or c + Vector2i.UP == exit:
			continue
		var kind := CRUMBLE if rng.randf() < 0.6 else SPIKES
		var target := c if kind == CRUMBLE else c + Vector2i.UP
		var old := GridKit.at(g, target)
		if kind == SPIKES and old != EMPTY:
			continue
		GridKit.set_tile(g, target, kind)
		var rr: Dictionary = reach(g, start, {})
		var ok: bool = rr.dist.has(exit) and gold.keys().all(func(gc): return rr.dist.has(gc))
		if kind == SPIKES:
			ok = ok and _spikes_avoidable(g, start, exit, gold)
		if not ok:
			GridKit.set_tile(g, target, old)
		else:
			traps += 1
	# Gems hidden inside bricks (dig to find).
	var gems := {}
	for attempt in 40:
		if gems.size() >= 1 + level / 25:
			break
		var gc2 := Vector2i(rng.randi_range(0, W - 1), floors[rng.randi() % floors.size()])
		if GridKit.at(g, gc2) == BRICK:
			gems[gc2] = true
	# Guards start on upper floors.
	var guards: Array = []
	var gspots: Array = spots.filter(func(c): return c.y <= floors[1] and not gold.has(c))
	for i in mini(1 + level / 10, mini(6, gspots.size())):
		guards.append(gspots[(i * 7 + level) % gspots.size()])
	return {"grid": g, "start": start, "exit": exit, "gold": gold, "gems": gems, "guards": guards,
		"par": 40 + gold.size() * 6, "guard_speed": 2.4 + 1.2 * d}


static func _ensure_floor(g: Array, c: Vector2i) -> void:
	if not solid(GridKit.at(g, c + Vector2i.DOWN)):
		GridKit.set_tile(g, c + Vector2i.DOWN, STONE)


## Gold and the door are only ever placed on reachable cells, so the only thing
## worth fixing is a route to the door's floor: drop a ladder from it until it
## meets ground the player can already reach (at most a few tries).
static func _fix_reachability(g: Array, start: Vector2i, rng: RandomNumberGenerator, exit := Vector2i(-1, -1)) -> void:
	for pass_i in 4:
		var r: Dictionary = reach(g, start)
		if exit.x < 0 or r.dist.has(exit):
			return
		var row: Array[Vector2i] = []
		for x in W:
			var c := Vector2i(x, exit.y)
			if GridKit.at(g, c) == EMPTY and supported(g, c):
				row.append(c)
		if row.is_empty():
			return
		var m: Vector2i = row[rng.randi() % row.size()]
		var y2 := m.y
		while y2 < H - 1:
			GridKit.set_tile(g, Vector2i(m.x, y2), LADDER)
			if r.dist.has(Vector2i(m.x, y2 + 1)):
				break
			y2 += 1


## Spikes must not be the only route: everything stays reachable treating spikes as walls.
static func _spikes_avoidable(g: Array, start: Vector2i, exit: Vector2i, gold: Dictionary) -> bool:
	var copy: Array = []
	for row in g:
		copy.append((row as PackedInt32Array).duplicate())
	for y in H:
		for x in W:
			if GridKit.at(copy, Vector2i(x, y)) == SPIKES:
				GridKit.set_tile(copy, Vector2i(x, y), STONE)
	var r: Dictionary = reach(copy, start)
	return r.dist.has(exit) and gold.keys().all(func(c): return r.dist.has(c))


## Handcrafted test level.
static func test_level() -> Dictionary:
	var rows := [
		"..............",
		"..............",
		"..............",
		"..............",
		"..............",
		"..............",
		"..............",
		"..............",
		"..............",
		"..............",
		"...G....D.....",
		"BBBBBBBBBBBBHB",
		"...G........H.",
		"SSSSSSSSSSSSSS",
		"SSSSSSSSSSSSSS",
	]
	var g := GridKit.make_grid(W, H, EMPTY)
	var gold := {}
	var exit := Vector2i.ZERO
	for y in H:
		for x in W:
			var ch: String = rows[y][x]
			var c := Vector2i(x, y)
			if ch == "B":
				GridKit.set_tile(g, c, BRICK)
			elif ch == "S" or ch == "#":
				GridKit.set_tile(g, c, STONE)
			elif ch == "H":
				GridKit.set_tile(g, c, LADDER)
			elif ch == "G":
				gold[c] = true
			elif ch == "D":
				exit = c
	return {"grid": g, "start": Vector2i(1, 12), "exit": exit, "gold": gold, "gems": {Vector2i(5, 11): true},
		"guards": [Vector2i(1, 10)], "par": 30, "guard_speed": 2.2}
