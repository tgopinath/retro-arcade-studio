class_name BombLevels
extends RefCounted
## Level data for Bomb Maze: 75 deterministic levels on a 13x15 grid with a
## stone border, a pillar grid and seeded crates. The exit and power-ups are
## hidden under crates; the start corner is always clear so the first fizz
## bomb is safe to place. Boss challenge every 15 levels.

const FLOOR := 0
const WALL := 1      # unbreakable (border + pillars)
const CRATE := 2     # breakable
const W := 13
const H := 15
const COUNT := 75
const START := Vector2i(1, 1)
const POWERS := ["bomb", "range", "speed", "shield"]
const ENEMY := {
	"wanderer": {"speed": 2.2, "score": 100, "color": "#ff8f4a"},
	"chaser":   {"speed": 2.6, "score": 200, "color": "#ff5a7a"},
	"phantom":  {"speed": 1.6, "score": 300, "color": "#b9a6ff"},   # floats through crates
	"sprinter": {"speed": 3.6, "score": 250, "color": "#5ee38a"},
	"boss":     {"speed": 2.0, "score": 2000, "color": "#b46cff"},
}


static func is_boss(level: int) -> bool:
	return level % 15 == 0


static func build(level: int, salt := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2750159 * level + 13 + salt
	var d := clampf((level - 1) / 74.0, 0.0, 1.0)
	var g := GridKit.make_grid(W, H, FLOOR)
	for y in H:
		for x in W:
			if x == 0 or y == 0 or x == W - 1 or y == H - 1 or (x % 2 == 0 and y % 2 == 0):
				GridKit.set_tile(g, Vector2i(x, y), WALL)
	# Start corner stays clear, including an off-axis pocket ((2,3) / (3,2)) so a
	# first bomb dropped at the start always has a safe hiding spot round the corner.
	var safe := [START, START + Vector2i.RIGHT, START + Vector2i.DOWN, START + Vector2i(2, 0), START + Vector2i(0, 2),
		START + Vector2i(1, 2), START + Vector2i(2, 1)]
	var crates: Array[Vector2i] = []
	var density := 0.42 + 0.22 * d
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var c := Vector2i(x, y)
			if GridKit.at(g, c) == FLOOR and not c in safe and rng.randf() < density:
				GridKit.set_tile(g, c, CRATE)
				crates.append(c)
	# Hide the exit far from the start, plus power-ups and gems.
	crates.sort_custom(func(a, b): return (a - START).length_squared() > (b - START).length_squared())
	var exit: Vector2i = crates[rng.randi() % maxi(1, crates.size() / 3)] if not crates.is_empty() else Vector2i(W - 2, H - 2)
	if crates.is_empty():
		GridKit.set_tile(g, exit, CRATE)
	var hidden := {}
	var pool := GridKit.shuffled(crates.filter(func(c): return c != exit), rng)
	var n_powers := 3 + mini(3, level / 12)
	for i in mini(n_powers, pool.size()):
		hidden[pool[i]] = POWERS[(i + level) % POWERS.size()]
	for i in range(n_powers, mini(n_powers + 3, pool.size())):
		hidden[pool[i]] = "gem"
	# Enemies on free floor cells away from the start.
	var free: Array = []
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			var c2 := Vector2i(x, y)
			if GridKit.at(g, c2) == FLOOR and (c2 - START).length() > 5.0:
				free.append(c2)
	free = GridKit.shuffled(free, rng)
	var enemies: Array = []
	var count := mini(2 + level / 6, 9)
	var kinds := ["wanderer"]
	if level >= 4:
		kinds.append("chaser")
	if level >= 10:
		kinds.append("phantom")
	if level >= 20:
		kinds.append("sprinter")
	for i in mini(count, free.size()):
		enemies.append({"cell": free[i], "kind": kinds[i % kinds.size()] if i > 0 else "wanderer"})
	if is_boss(level) and free.size() > count:
		enemies.append({"cell": free[count], "kind": "boss"})
	return {"grid": g, "exit": exit, "hidden": hidden, "enemies": enemies, "fuse": lerpf(2.4, 1.9, d),
		"time": 150 + level, "speed_mul": 1.0 + 0.3 * d}


## Handcrafted test level.
static func test_level() -> Dictionary:
	var rows := [
		"#############",
		"#...+.......#",
		"#.#.#.#.#.#.#",
		"#..+E.......#",
		"#.#.#.#.#.#.#",
		"#...........#",
		"#############",
	]
	var g := GridKit.make_grid(W, rows.size(), WALL)
	var exit := Vector2i.ZERO
	var crates_hidden := {}
	for y in rows.size():
		for x in W:
			var ch: String = rows[y][x]
			var c := Vector2i(x, y)
			if ch == "#":
				continue
			GridKit.set_tile(g, c, CRATE if ch in "+E" else FLOOR)
			if ch == "E":
				exit = c
	crates_hidden[Vector2i(4, 1)] = "range"
	crates_hidden[Vector2i(3, 3)] = "bomb"
	return {"grid": g, "exit": exit, "hidden": crates_hidden, "enemies": [{"cell": Vector2i(9, 5), "kind": "wanderer"}],
		"fuse": 2.0, "time": 120, "speed_mul": 1.0}


## The four corner starts used by Battle mode (player 1 top-left).
const CORNERS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(W - 2, H - 2), Vector2i(W - 2, 1), Vector2i(1, H - 2)]


## Open arena for Battle and the mini-games: border, pillars and seeded crates
## with all four corners kept clear (an L-shaped pocket each, so a first bomb
## always has a hiding spot). Some crates hide power-ups.
## kind: "battle" | "rush" (crates everywhere) | "gems" (sparse crates).
static func arena(seed_v: int, kind := "battle") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919 + 101
	var g := GridKit.make_grid(W, H, FLOOR)
	var safe := {}
	for c in CORNERS:
		var sx := 1 if c.x == 1 else -1
		var sy := 1 if c.y == 1 else -1
		for o in [Vector2i(0, 0), Vector2i(sx, 0), Vector2i(0, sy), Vector2i(2 * sx, 0), Vector2i(0, 2 * sy), Vector2i(sx, 2 * sy), Vector2i(2 * sx, sy)]:
			safe[c + o] = true
	var density: float = {"battle": 0.55, "rush": 0.8, "gems": 0.22}.get(kind, 0.5)
	var crates: Array = []
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			if x == 0 or y == 0 or x == W - 1 or y == H - 1 or (x % 2 == 0 and y % 2 == 0):
				GridKit.set_tile(g, c, WALL)
			elif not safe.has(c) and rng.randf() < density:
				GridKit.set_tile(g, c, CRATE)
				crates.append(c)
	var hidden := {}
	var pool := GridKit.shuffled(crates, rng)
	var n_powers := {"battle": 10, "rush": 6, "gems": 2}.get(kind, 6) as int
	for i in mini(n_powers, pool.size()):
		hidden[pool[i]] = (["bomb", "range", "bomb", "range", "speed"] if kind == "battle" else POWERS)[i % (5 if kind == "battle" else POWERS.size())]
	if kind == "rush":
		for i in range(n_powers, mini(n_powers + 6, pool.size())):
			hidden[pool[i]] = "gem"
	return {"grid": g, "exit": Vector2i(-9, -9), "hidden": hidden, "enemies": [], "fuse": 2.2,
		"time": 90 if kind == "battle" else 60, "speed_mul": 1.0}
