class_name MazeLevels
extends RefCounted
## Level data for Maze Runner. All 100 levels are generated deterministically
## from the level number (same layout every time), growing in size, loops,
## enemy count and speed. Every level is validated: the exit and all stars are
## reachable from the start without using secret passages.
##
## Tiles: FLOOR 0, WALL 1, SECRET 2 (looks like a cracked wall; only the
## player can pass, so it's a safe shortcut and hides treasure nooks).

const FLOOR := 0
const WALL := 1
const SECRET := 2
const COUNT := 100
## Stored power-ups, in the order they join the maze set. Each kind first
## appears in maze POWER_UNLOCK[kind] (other modes use their own level numbers).
const POWER_KINDS := ["freeze", "ghost", "boots", "magnet", "shield", "doubler", "dash", "xray", "decoy", "bomb"]
const POWER_UNLOCK := {"freeze": 1, "ghost": 1, "boots": 1, "magnet": 1, "shield": 4, "doubler": 8,
	"dash": 12, "xray": 16, "decoy": 20, "bomb": 24}
## v1.3 power-ups. They spawn as extra pickups from later mazes (see
## extra_powers) with their own RNG, so build() and mazes 1-100 stay unchanged.
const EXTRA_POWER_KINDS := ["slow", "heart", "key", "coinrain", "reverse"]
const EXTRA_POWER_UNLOCK := {"slow": 30, "heart": 40, "key": 50, "coinrain": 60, "reverse": 70}
const EXTRA_TWO_FROM := 70       # two bonus pickups per maze from here on
## Paired teleporter pads appear from the Crypt (maze 21) on; 2 pairs from maze 60.
const TELEPORT_FROM := 21
const TELEPORT_TWO_PAIRS := 60
const WORLDS := [
	{"name": "Garden", "wall": "#3f8f5a", "top": "#5ec27a", "floor": "#1c2a24", "accent": "#ffc93c"},
	{"name": "Crypt", "wall": "#5a5478", "top": "#7d77a3", "floor": "#1a1826", "accent": "#b46cff"},
	{"name": "Glacier", "wall": "#4a8fb8", "top": "#8fd3f4", "floor": "#122230", "accent": "#7fe7ff"},
	{"name": "Volcano", "wall": "#8a3a3a", "top": "#d4664a", "floor": "#24130f", "accent": "#ff8f4a"},
	{"name": "Neon City", "wall": "#3a2f7a", "top": "#ff3df2", "floor": "#0d0b1f", "accent": "#3dfff0"},
]


static func world(level: int) -> Dictionary:
	return WORLDS[clampi((level - 1) / 20, 0, WORLDS.size() - 1)]


static func player_blocked(t: int) -> bool:
	return t == WALL


static func enemy_blocked(t: int) -> bool:
	return t != FLOOR


## Returns {grid, start, exit, stars: [cells], coins: {cell: true}, treasures: [cells],
##          powers: {cell: kind}, enemies: [{cell, kind}], par: seconds, speed}
static func build(level: int, seed_offset := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 104729 * level + 31 + seed_offset
	var d := clampf((level - 1) / 99.0, 0.0, 1.0)
	var cw := 5 + mini(4, level / 12)
	var ch := 7 + mini(5, level / 9)
	var braid := 0.12 + 0.4 * d
	var g := GridKit.maze(cw, ch, rng, braid, WALL, FLOOR)
	var start := Vector2i(1, 1)
	var pb := func(t): return player_blocked(t)
	var eb := func(t): return enemy_blocked(t)
	var exit := GridKit.farthest(g, start, eb)
	var reach: Dictionary = GridKit.bfs(g, start, eb).dist

	# Secret passages: interior walls separating two floor cells.
	var candidates: Array[Vector2i] = []
	for y in range(1, g.size() - 1):
		for x in range(1, (g[0] as PackedInt32Array).size() - 1):
			var c := Vector2i(x, y)
			if GridKit.at(g, c) != WALL:
				continue
			var h := GridKit.at(g, c + Vector2i.LEFT) == FLOOR and GridKit.at(g, c + Vector2i.RIGHT) == FLOOR
			var v := GridKit.at(g, c + Vector2i.UP) == FLOOR and GridKit.at(g, c + Vector2i.DOWN) == FLOOR
			if h != v:
				candidates.append(c)
	var secrets := 1 + level / 25
	for i in secrets:
		if candidates.is_empty():
			break
		var c2: Vector2i = candidates.pop_at(rng.randi() % candidates.size())
		GridKit.set_tile(g, c2, SECRET)

	# Dead ends become star / treasure spots.
	var dead_ends: Array[Vector2i] = []
	for c in reach:
		if c == start or c == exit:
			continue
		var open := 0
		for dd in GridKit.DIRS:
			if GridKit.at(g, c + dd) == FLOOR:
				open += 1
		if open == 1:
			dead_ends.append(c)
	dead_ends.sort_custom(func(a, b): return reach[a] > reach[b])
	var stars: Array[Vector2i] = []
	for c in dead_ends:
		if stars.size() >= 3:
			break
		stars.append(c)
	while stars.size() < 3:
		var any: Vector2i = reach.keys()[rng.randi() % reach.size()]
		if any != start and any != exit and not stars.has(any):
			stars.append(any)

	# Treasure nook: carve a pocket behind a secret wall on an outer-ish edge.
	var treasures: Array[Vector2i] = []
	var nook_tries := 0
	while treasures.size() < 1 + level / 40 and nook_tries < 200:
		nook_tries += 1
		var base: Vector2i = reach.keys()[rng.randi() % reach.size()]
		var dd2: Vector2i = GridKit.DIRS[rng.randi() % 4]
		var wallc := base + dd2
		var pocket := base + dd2 * 2
		if GridKit.at(g, wallc) == WALL and GridKit.at(g, pocket, -1) == WALL and _interior(g, pocket) \
				and _isolated(g, pocket, wallc):
			GridKit.set_tile(g, wallc, SECRET)
			GridKit.set_tile(g, pocket, FLOOR)
			treasures.append(pocket)

	# Power-ups
	var powers := {}
	var kinds := power_pool(level)
	var free: Array = reach.keys().filter(func(c): return c != start and c != exit and not stars.has(c) and reach[c] > 3)
	for i in 1 + mini(2, level / 15):
		if free.is_empty():
			break
		var pc: Vector2i = free.pop_at(rng.randi() % free.size())
		powers[pc] = kinds[(level + i) % kinds.size()]

	# Enemies spawn far from the start.
	var enemies: Array = []
	var far: Array = reach.keys().filter(func(c): return reach[c] >= 8 and c != exit)
	var n_enemies := mini(1 + level / 12, 6)
	for i in n_enemies:
		if far.is_empty():
			break
		var ec: Vector2i = far.pop_at(rng.randi() % far.size())
		var kind := "walker"
		if level >= 15 and i % 3 == 1:
			kind = "hunter"      # faster, longer sight
		elif level >= 30 and i % 3 == 2:
			kind = "sentry"      # patrols a fixed loop, chases only on sight
		enemies.append({"cell": ec, "kind": kind})

	var coins := {}
	for c in reach:
		if c != start and c != exit and not stars.has(c) and not powers.has(c):
			coins[c] = true
	var trap_list := traps(g, start, exit, stars, powers, reach, level, seed_offset)
	return {
		"grid": g, "start": start, "exit": exit, "stars": stars, "coins": coins, "treasures": treasures,
		"powers": powers, "enemies": enemies, "par": 25 + reach.size() / 6, "speed": 3.0 + d * 1.6,
		"traps": trap_list,
		"teleports": teleporters(g, start, exit, stars, powers, trap_list, reach, level, seed_offset),
	}


## Power-up kinds available in a maze, in POWER_KINDS order.
static func power_pool(level: int) -> Array:
	return POWER_KINDS.filter(func(k): return level >= int(POWER_UNLOCK[k]))


## v1.3 power-up kinds available in a maze, in EXTRA_POWER_KINDS order.
static func extra_power_pool(level: int) -> Array:
	return EXTRA_POWER_KINDS.filter(func(k): return level >= int(EXTRA_POWER_UNLOCK[k]))


## Bonus pickups for the v1.3 power-ups: {cell: kind}. One per maze from maze
## 30 (two from maze 70), on floor already reachable from the start, away from
## the start, exit, stars, other power-ups, treasure, spike traps and pads.
## Uses its own seed, so the maze returned by build() is never touched; the
## game takes the coin off the chosen cell.
static func extra_powers(d: Dictionary, level: int, seed_offset := 0) -> Dictionary:
	var pool := extra_power_pool(level)
	var out := {}
	if pool.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = 7368787 * level + 101 + seed_offset
	var reach: Dictionary = GridKit.bfs(d.grid, d.start, func(t): return enemy_blocked(t)).dist
	var taken := {d.start: true, d.exit: true}
	for c in d.stars:
		taken[c] = true
	for c in d.powers:
		taken[c] = true
	for c in d.get("treasures", []):
		taken[c] = true
	for tr in d.get("traps", []):
		taken[tr.cell] = true
	for pair in d.get("teleports", []):
		for c in pair:
			taken[c] = true
	var free: Array = reach.keys().filter(func(c): return reach[c] > 3 and not taken.has(c))
	for i in (2 if level >= EXTRA_TWO_FROM else 1):
		if free.is_empty():
			break
		var c: Vector2i = free.pop_at(rng.randi() % free.size())
		out[c] = pool[rng.randi() % pool.size()]
	return out


## Paired teleporter pads (from maze TELEPORT_FROM). Returns [[a, b], ...].
## Pads only go on floor cells that are already reachable from the start
## without secrets, so a pad is never *required*: the plain solvability check
## still holds, and reach_with_teleports() proves pads add no unreachable
## area. They avoid the start, exit, stars, power-ups and spike traps, and the
## two ends of a pair are far apart (by path) so a hop is worth taking.
## Uses its own RNG so the rest of the layout matches older versions.
static func teleporters(g: Array, start: Vector2i, exit: Vector2i, stars: Array, powers: Dictionary, trap_list: Array, reach: Dictionary, level: int, seed_offset := 0) -> Array:
	var out: Array = []
	if level < TELEPORT_FROM:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = 6151 * level + 17 + seed_offset
	var trap_cells := trap_list.map(func(t): return t.cell)
	var spots: Array = []
	for c in reach:
		if reach[c] < 3 or c == exit or stars.has(c) or powers.has(c) or trap_cells.has(c):
			continue
		if (c - exit).length_squared() <= 1 or (c - start).length_squared() <= 4:
			continue
		if GridKit.at(g, c) != FLOOR:
			continue
		spots.append(c)
	spots.sort()
	var pairs := 2 if level >= TELEPORT_TWO_PAIRS else 1
	var used: Array = []
	var tries := 0
	while out.size() < pairs and spots.size() >= 2 and tries < 200:
		tries += 1
		var a: Vector2i = spots[rng.randi() % spots.size()]
		var b: Vector2i = spots[rng.randi() % spots.size()]
		if a == b or absi(int(reach[a]) - int(reach[b])) < 8 or absi(a.x - b.x) + absi(a.y - b.y) < 5:
			continue
		if used.any(func(u): return (u - a).length_squared() <= 4 or (u - b).length_squared() <= 4):
			continue
		used.append(a)
		used.append(b)
		out.append([a, b])
	return out


## Pad lookup: cell -> partner cell.
static func pad_map(pairs: Array) -> Dictionary:
	var m := {}
	for p in pairs:
		m[p[0]] = p[1]
		m[p[1]] = p[0]
	return m


## Teleporter-aware solver: BFS where standing on a pad also lets you hop to
## its partner (one step). Returns {cell: distance}.
static func reach_with_teleports(g: Array, start: Vector2i, pairs: Array, blocked: Callable) -> Dictionary:
	var pads := pad_map(pairs)
	var dist := {start: 0}
	var q: Array[Vector2i] = [start]
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		var nexts: Array = []
		for d in GridKit.DIRS:
			nexts.append(c + d)
		if pads.has(c):
			nexts.append(pads[c])
		for n in nexts:
			if dist.has(n) or not GridKit.in_bounds(g, n) or blocked.call(GridKit.at(g, n)):
				continue
			dist[n] = dist[c] + 1
			q.append(n)
	return dist


## Spike traps from maze 8 on: straight corridor cells whose spikes rise and
## sink on a timer. They never block a route for good (they're down most of
## the time and never sit next to the start, exit, stars or power-ups), and
## they live outside the grid so solvability checks are unchanged.
## Uses its own RNG so the rest of the layout matches older versions.
## Returns [{cell, phase}].
static func traps(g: Array, start: Vector2i, exit: Vector2i, stars: Array, powers: Dictionary, reach: Dictionary, level: int, seed_offset := 0) -> Array:
	var out: Array = []
	if level < 8:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = 7727 * level + 5 + seed_offset
	var spots: Array = []
	for c in reach:
		if reach[c] < 4 or c == exit or stars.has(c) or powers.has(c):
			continue
		if (c - exit).length_squared() <= 1 or (c - start).length_squared() <= 4:
			continue
		var h: bool = GridKit.at(g, c + Vector2i.LEFT) == FLOOR and GridKit.at(g, c + Vector2i.RIGHT) == FLOOR
		var v: bool = GridKit.at(g, c + Vector2i.UP) == FLOOR and GridKit.at(g, c + Vector2i.DOWN) == FLOOR
		if h != v:
			spots.append(c)
	spots.sort()
	var n := mini(1 + level / 15, 7)
	while out.size() < n and not spots.is_empty():
		var c2: Vector2i = spots.pop_at(rng.randi() % spots.size())
		if out.any(func(t): return (t.cell - c2).length_squared() <= 2):
			continue
		out.append({"cell": c2, "phase": rng.randf() * TRAP_PERIOD})
	return out


const TRAP_PERIOD := 3.0
const TRAP_UP := 1.1          # seconds per period the spikes are up


static func trap_up(phase: float, t: float) -> bool:
	return fmod(t + phase, TRAP_PERIOD) < TRAP_UP


## Small handcrafted test level (used by automated tests).
static func test_level() -> Dictionary:
	var rows := [
		"#########",
		"#S..*..E#",
		"#.#####.#",
		"#...P...#",
		"####x####",
		"#..T....#",
		"#########",
	]
	var g := GridKit.make_grid(rows[0].length(), rows.size(), WALL)
	var out := {"stars": [], "coins": {}, "treasures": [], "powers": {}, "enemies": [], "par": 20, "speed": 2.5, "teleports": []}
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			var c := Vector2i(x, y)
			if ch == "#":
				continue
			GridKit.set_tile(g, c, SECRET if ch == "x" else FLOOR)
			if ch == "S":
				out.start = c
			elif ch == "E":
				out.exit = c
			elif ch == "*":
				out.stars.append(c)
			elif ch == "P":
				out.powers[c] = "freeze"
			elif ch == "T":
				out.treasures.append(c)
			elif ch == ".":
				out.coins[c] = true
	out.grid = g
	out.enemies.append({"cell": Vector2i(7, 3), "kind": "walker"})
	return out


static func _interior(g: Array, c: Vector2i) -> bool:
	return c.x > 0 and c.y > 0 and c.y < g.size() - 1 and c.x < (g[0] as PackedInt32Array).size() - 1


static func _isolated(g: Array, pocket: Vector2i, entry: Vector2i) -> bool:
	for dd in GridKit.DIRS:
		var n := pocket + dd
		if n != entry and GridKit.at(g, n) != WALL:
			return false
	return true
