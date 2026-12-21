class_name TankLevels
extends RefCounted
## Stage data for Mini Tank Battle. 250 stages generated deterministically
## (1-50 ramp up the terrain and AI; 51-100 run at full difficulty with new seeds;
## 101-250 add denser terrain, longer rosters of heavies and snipers and a
## mirrored reachability fix, so every one of them stays exactly symmetric):
## a left half is built from seeded terrain clusters and mirrored, so every
## arena is fair and symmetric. Bricks always guard the base. Each stage is
## validated so enemies can reach the base (bricks count as passable because
## tanks can shoot through them).

const EMPTY := 0
const BRICK := 1     # 2 hits
const STEEL := 2     # needs power-2 shells
const WATER := 3     # blocks tanks, not shells
const BUSH := 4      # hides tanks, passable
const BARREL := 5    # explodes in a 3x3 area
const BASE := 6
const BRICK_CRACKED := 7

const W := 13
const H := 13
const COUNT := 250
const LEGACY_COUNT := 100   # stages 1-100 are frozen; never change their output
const BASE_CELL := Vector2i(6, 12)
const PLAYER_SPAWN := Vector2i(4, 12)
const PLAYER2_SPAWN := Vector2i(8, 12)   # co-op: player 2 starts right of the core
const SPAWNS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(6, 0), Vector2i(12, 0)]
const KINDS := {
	"scout":   {"hp": 1, "speed": 3.6, "shell": 8.0, "reload": 1.4, "score": 100, "color": "#5ee38a"},
	"trooper": {"hp": 1, "speed": 2.6, "shell": 8.0, "reload": 1.2, "score": 200, "color": "#ffc93c"},
	"heavy":   {"hp": 4, "speed": 1.8, "shell": 7.0, "reload": 1.6, "score": 400, "color": "#9aa4c7"},
	"sniper":  {"hp": 2, "speed": 2.4, "shell": 13.0, "reload": 1.0, "score": 300, "color": "#ff5a7a"},
	"boss":    {"hp": 24, "speed": 1.6, "shell": 9.0, "reload": 0.9, "score": 2000, "color": "#b46cff"},
}


static func is_boss(stage: int) -> bool:
	return stage % 10 == 0


static func tank_blocked(t: int) -> bool:
	return t in [BRICK, BRICK_CRACKED, STEEL, WATER, BARREL, BASE]


static func shell_blocked(t: int) -> bool:
	return t in [BRICK, BRICK_CRACKED, STEEL, BARREL, BASE]


static func build(stage: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15485863 * stage + 7
	var d := clampf((stage - 1) / 49.0, 0.0, 1.0)
	var g := GridKit.make_grid(W, H, EMPTY)
	var clusters := 6 + int(d * 6)
	var late := stage > LEGACY_COUNT
	var d3 := clampf((stage - LEGACY_COUNT) / 150.0, 0.0, 1.0)   # 0 at 100 -> 1 at 250
	if late:
		clusters += 1 + int(d3 * 3)
	for k in clusters:
		var kind_roll := rng.randf()
		var t := BRICK
		if kind_roll < 0.12 + 0.2 * d:
			t = STEEL
		elif kind_roll < 0.22 + 0.25 * d:
			t = WATER
		elif kind_roll < 0.34 + 0.25 * d:
			t = BUSH
		var p := Vector2i(rng.randi_range(0, 6), rng.randi_range(2, 10))
		var shape := rng.randi() % 4
		var cells: Array[Vector2i] = [p]
		match shape:
			0:
				cells.append_array([p + Vector2i(1, 0), p + Vector2i(2, 0)])
			1:
				cells.append_array([p + Vector2i(0, 1), p + Vector2i(0, 2)])
			2:
				cells.append_array([p + Vector2i(1, 0), p + Vector2i(0, 1), p + Vector2i(1, 1)])
			_:
				cells.append_array([p + Vector2i(1, 0), p + Vector2i(1, 1), p + Vector2i(2, 1)])
		for c in cells:
			if c.x <= 6 and c.y >= 1 and c.y <= 10:
				_put_mirrored(g, c, t)
	if stage >= 5:
		for k in 1 + mini(stage, LEGACY_COUNT) / 15:
			var bc := Vector2i(rng.randi_range(1, 5), rng.randi_range(3, 9))
			_put_mirrored(g, bc, BARREL)
	# Keep spawn lanes and the player's start clear.
	for s in SPAWNS:
		GridKit.set_tile(g, s, EMPTY)
		GridKit.set_tile(g, s + Vector2i(0, 1), EMPTY)
	GridKit.set_tile(g, PLAYER_SPAWN, EMPTY)
	GridKit.set_tile(g, PLAYER_SPAWN + Vector2i(0, -1), EMPTY)
	# Base fortress
	for c in [Vector2i(5, 12), Vector2i(7, 12), Vector2i(5, 11), Vector2i(6, 11), Vector2i(7, 11)]:
		GridKit.set_tile(g, c, BRICK)
	GridKit.set_tile(g, BASE_CELL, BASE)
	_ensure_reachable(g, late)
	# Enemy roster
	var roster: Array[String] = []
	var total := mini(10 + stage / 3, 24)
	for i in total:
		var r := rng.randf()
		var kind := "scout"
		if r < 0.45 - 0.25 * d:
			kind = "trooper" if stage > 1 or i % 2 == 0 else "scout"
		elif r < 0.6:
			kind = "scout"
		elif r < 0.8 and stage >= 4:
			kind = "sniper"
		elif stage >= 3:
			kind = "heavy"
		if late and kind == "scout" and rng.randf() < 0.3 + 0.3 * d3:
			kind = "heavy" if rng.randf() < 0.5 else "sniper"
		roster.append(kind)
	if is_boss(stage):
		roster.append("boss")
	if late and is_boss(stage) and stage % 50 == 0:
		roster.append("boss")   # stages 150, 200, 250: twin bosses
	return {"grid": g, "roster": roster, "max_alive": mini(3 + stage / 12, 6), "iq": minf(0.25 + 0.6 * d + 0.1 * d3, 0.95), "boss": is_boss(stage)}


static func _put_mirrored(g: Array, c: Vector2i, t: int) -> void:
	GridKit.set_tile(g, c, t)
	GridKit.set_tile(g, Vector2i(W - 1 - c.x, c.y), t)


## Terrain an enemy tank can never get through: steel (enemy shells can't
## break it) and water. Bricks, barrels and bushes count as passable.
static func hard_tile(t: int) -> bool:
	return t == STEEL or t == WATER


## True if an enemy starting at `from` can reach `goal` (shooting through bricks).
static func reaches(g: Array, from: Vector2i, goal: Vector2i) -> bool:
	return GridKit.bfs(g, from, func(t): return t == STEEL or t == WATER).dist.has(goal)


## The reachability rule every arena must pass (generated stages and custom
## maps): the core can be reached from every enemy spawn.
static func core_reachable(g: Array, spawns: Array, base: Vector2i) -> bool:
	for s in spawns:
		if not reaches(g, s, base):
			return false
	return true


## Water/steel walls must never seal a spawn off from the base.
## `mirrored` (stages 101+) softens a tile and its mirror together so the
## arena stays symmetric; stages 1-100 keep the original rule.
static func _ensure_reachable(g: Array, mirrored := false) -> void:
	var hard := func(t): return hard_tile(t)
	for s in SPAWNS:
		var guard := 0
		while not reaches(g, s, BASE_CELL + Vector2i(0, -1)) and guard < 60:
			guard += 1
			for y in range(1, H - 1):
				for x in W:
					var c := Vector2i(x, y)
					if mirrored:
						if x <= W / 2 and hard.call(GridKit.at(g, c)) and (x + y + guard) % 3 == 0:
							_put_mirrored(g, c, BRICK)
					elif hard.call(GridKit.at(g, c)) and (x + y + guard) % 3 == 0:
						GridKit.set_tile(g, c, BRICK)


## Small handcrafted test arena.
static func test_stage() -> Dictionary:
	var rows := [
		"S.....S.....S",
		".............",
		"..##.....~~..",
		"..##.....~~..",
		".............",
		"....111.*....",
		".............",
		"..%%.........",
		"..%%.........",
		".............",
		".............",
		".....111.....",
		"....P1B1.....",
	]
	var g := GridKit.make_grid(W, H, EMPTY)
	var map := {"#": STEEL, "~": WATER, "1": BRICK, "*": BARREL, "%": BUSH, "B": BASE}
	for y in H:
		for x in W:
			var ch: String = rows[y][x]
			if map.has(ch):
				GridKit.set_tile(g, Vector2i(x, y), map[ch])
	return {"grid": g, "roster": ["trooper", "scout"] as Array[String], "max_alive": 2, "iq": 0.5, "boss": false}
