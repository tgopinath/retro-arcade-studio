class_name GridKit
extends RefCounted
## Shared grid utilities for tile-based games (Maze Runner, Bomb Maze, Tank
## Battle, Gold Escape): seeded maze generation, BFS pathfinding, line of
## sight and a smooth cell-to-cell mover used by players and enemies.
##
## Grids are Array[PackedInt32Array] indexed grid[y][x]. The caller decides
## which tile values block movement via a `blocked: Callable(tile) -> bool`.

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


static func make_grid(w: int, h: int, fill: int) -> Array:
	var g: Array = []
	for y in h:
		var row := PackedInt32Array()
		row.resize(w)
		row.fill(fill)
		g.append(row)
	return g


static func in_bounds(g: Array, c: Vector2i) -> bool:
	return c.y >= 0 and c.y < g.size() and c.x >= 0 and c.x < (g[0] as PackedInt32Array).size()


static func at(g: Array, c: Vector2i, outside := 1) -> int:
	if not in_bounds(g, c):
		return outside
	return g[c.y][c.x]


static func set_tile(g: Array, c: Vector2i, v: int) -> void:
	var row: PackedInt32Array = g[c.y]
	row[c.x] = v
	g[c.y] = row


## Perfect maze on a (2*cw+1) x (2*ch+1) grid via iterative backtracking,
## then `braid` (0..1) of dead ends are opened to create loops.
## Returns a grid of `wall` / `floor` values.
static func maze(cw: int, ch: int, rng: RandomNumberGenerator, braid := 0.0, wall := 1, floor_v := 0) -> Array:
	var w := cw * 2 + 1
	var h := ch * 2 + 1
	var g := make_grid(w, h, wall)
	var stack: Array[Vector2i] = [Vector2i(0, 0)]
	var seen := {Vector2i(0, 0): true}
	set_tile(g, Vector2i(1, 1), floor_v)
	while not stack.is_empty():
		var c: Vector2i = stack.back()
		var options: Array[Vector2i] = []
		for d in DIRS:
			var n := c + d
			if n.x >= 0 and n.y >= 0 and n.x < cw and n.y < ch and not seen.has(n):
				options.append(n)
		if options.is_empty():
			stack.pop_back()
			continue
		var n2: Vector2i = options[rng.randi() % options.size()]
		seen[n2] = true
		set_tile(g, c * 2 + Vector2i.ONE + (n2 - c), floor_v)
		set_tile(g, n2 * 2 + Vector2i.ONE, floor_v)
		stack.append(n2)
	if braid > 0.0:
		for y in range(1, h - 1, 2):
			for x in range(1, w - 1, 2):
				var c3 := Vector2i(x, y)
				var open := 0
				for d in DIRS:
					if at(g, c3 + d) == floor_v:
						open += 1
				if open == 1 and rng.randf() < braid:
					var walls: Array[Vector2i] = []
					for d in DIRS:
						var t := c3 + d
						if at(g, t) == wall and t.x > 0 and t.y > 0 and t.x < w - 1 and t.y < h - 1:
							walls.append(t)
					if not walls.is_empty():
						set_tile(g, walls[rng.randi() % walls.size()], floor_v)
	return g


## Fisher–Yates shuffle with a seeded RNG (deterministic level generation).
static func shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


## Breadth-first search. Returns {dist: Dictionary(cell -> steps), prev: Dictionary}.
static func bfs(g: Array, start: Vector2i, blocked: Callable, max_steps := 100000) -> Dictionary:
	var dist := {start: 0}
	var prev := {}
	var q: Array[Vector2i] = [start]
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		if dist[c] >= max_steps:
			continue
		for d in DIRS:
			var n := c + d
			if dist.has(n) or not in_bounds(g, n) or blocked.call(at(g, n)):
				continue
			dist[n] = dist[c] + 1
			prev[n] = c
			q.append(n)
	return {"dist": dist, "prev": prev}


## Path from start to goal (excluding start), or [] if unreachable.
static func path(g: Array, start: Vector2i, goal: Vector2i, blocked: Callable) -> Array[Vector2i]:
	var r := bfs(g, start, blocked)
	var out: Array[Vector2i] = []
	if not r.dist.has(goal):
		return out
	var c := goal
	while c != start:
		out.push_front(c)
		c = r.prev[c]
	return out


## First step from `start` toward `goal`, or Vector2i.ZERO if none.
static func step_toward(g: Array, start: Vector2i, goal: Vector2i, blocked: Callable) -> Vector2i:
	var p := path(g, start, goal, blocked)
	return (p[0] - start) if not p.is_empty() else Vector2i.ZERO


## True if a straight row/column between a and b has no blocking tiles.
static func line_of_sight(g: Array, a: Vector2i, b: Vector2i, blocked: Callable) -> bool:
	if a.x != b.x and a.y != b.y:
		return false
	var d := (b - a).sign()
	var c := a
	while c != b:
		c += d
		if c != b and blocked.call(at(g, c)):
			return false
	return true


## The floor cell farthest (by path) from `start`.
static func farthest(g: Array, start: Vector2i, blocked: Callable) -> Vector2i:
	var r := bfs(g, start, blocked)
	var best := start
	var bd := 0
	for c in r.dist:
		if r.dist[c] > bd:
			bd = r.dist[c]
			best = c
	return best


## Smooth cell-to-cell movement. `cell` is the last reached cell, `pos` the
## float position in cells. Call update() every frame; the actor turns only
## at cell centres, like classic maze games.
class Mover:
	extends RefCounted
	var cell := Vector2i.ZERO
	var pos := Vector2.ZERO
	var dir := Vector2i.ZERO        # current movement
	var want := Vector2i.ZERO       # buffered desired direction
	var speed := 4.0                # cells per second
	var moving := false

	func _init(start: Vector2i) -> void:
		place(start)

	func place(c: Vector2i) -> void:
		cell = c
		pos = Vector2(c)
		dir = Vector2i.ZERO
		moving = false

	## can_enter(cell) -> bool. Returns true when a new cell centre is reached.
	func update(delta: float, can_enter: Callable) -> bool:
		var arrived := false
		var budget := speed * delta
		while budget > 0.0:
			if not moving:
				if want != Vector2i.ZERO and can_enter.call(cell + want):
					dir = want
				elif dir == Vector2i.ZERO or not can_enter.call(cell + dir):
					dir = Vector2i.ZERO
					return arrived
				moving = true
			# Reversing mid-step is always allowed (responsive controls).
			if want == -dir and want != Vector2i.ZERO:
				cell += dir
				dir = want
			var target := Vector2(cell + dir)
			var to := target - pos
			var dist := to.length()
			if dist <= budget:
				pos = target
				cell = cell + dir
				budget -= dist
				moving = false
				arrived = true
			else:
				pos += to / dist * budget
				budget = 0.0
		return arrived
