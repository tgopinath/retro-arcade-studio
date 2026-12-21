extends RefCounted
## Maze Runner v1.3: five more power-ups (slow, heart, key, coin rain,
## reverse) that spawn as bonus pickups from maze 30, without touching the
## 100 existing mazes.

const ID := "maze_runner"
## md5 of str(MazeLevels.build(1..100)) taken from v1.2 before this change.
const LEGACY_MD5 := "0b2a99c50b8ea7dc715950f26ecd0c20"
const NEW := ["slow", "heart", "key", "coinrain", "reverse"]


func run(t) -> void:
	t.section("Maze Runner: v1.3 power-ups")
	_levels(t)
	await _effects(t)


func _levels(t) -> void:
	var legacy := ""
	for lv in range(1, 101):
		legacy += str(MazeLevels.build(lv))
	t.check(legacy.md5_text() == LEGACY_MD5, "mazes 1-100 are identical to v1.2 (layout, coins, stars, power-ups, traps, pads)")
	var game_script = load("res://games/maze_runner/maze_game.gd")
	var all_kinds: Array = MazeLevels.POWER_KINDS + MazeLevels.EXTRA_POWER_KINDS
	t.check(all_kinds.size() == 15 and NEW.all(func(k): return k in MazeLevels.EXTRA_POWER_KINDS), "15 power-ups in all (10 + %s)" % str(MazeLevels.EXTRA_POWER_KINDS))
	var defs_ok := true
	for k in all_kinds:
		defs_ok = defs_ok and game_script.POWER_TIME.has(k) and game_script.POWER_COLORS.has(k) and game_script.POWER_ICONS.has(k)
	t.check(defs_ok, "every power-up has a timing, colour and icon")
	var none_early := true
	for lv in range(1, 30):
		if not MazeLevels.extra_powers(MazeLevels.build(lv), lv).is_empty():
			none_early = false
	t.check(none_early and MazeLevels.extra_power_pool(29).is_empty(), "no new power-ups before maze 30")
	var seen := {}
	var placed_ok := true
	var counts_ok := true
	var unlock_ok := true
	for lv in range(30, 101):
		var d: Dictionary = MazeLevels.build(lv)
		var ex: Dictionary = MazeLevels.extra_powers(d, lv)
		if ex.size() != (2 if lv >= MazeLevels.EXTRA_TWO_FROM else 1):
			counts_ok = false
		var reach: Dictionary = GridKit.bfs(d.grid, d.start, func(x): return MazeLevels.enemy_blocked(x)).dist
		var traps: Array = d.traps.map(func(x): return x.cell)
		var pad_cells: Array = []
		for pair in d.teleports:
			pad_cells.append_array(pair)
		for c in ex:
			seen[ex[c]] = true
			if lv < int(MazeLevels.EXTRA_POWER_UNLOCK[ex[c]]):
				unlock_ok = false
			if not reach.has(c) or c == d.start or c == d.exit or d.stars.has(c) or d.powers.has(c) \
					or d.treasures.has(c) or traps.has(c) or pad_cells.has(c):
				placed_ok = false
	t.check(counts_ok, "one bonus pickup per maze from 30, two from maze %d" % MazeLevels.EXTRA_TWO_FROM)
	t.check(NEW.all(func(k): return seen.has(k)), "all 5 new power-ups spawn across mazes 30-100 (%s)" % str(seen.keys()))
	t.check(unlock_ok, "each new power-up waits for its unlock maze (%s)" % str(MazeLevels.EXTRA_POWER_UNLOCK))
	t.check(placed_ok, "bonus pickups sit on reachable floor, clear of start, exit, stars, power-ups, treasure, traps and pads")
	var d88: Dictionary = MazeLevels.build(88)
	t.check(MazeLevels.extra_powers(d88, 88) == MazeLevels.extra_powers(MazeLevels.build(88), 88) \
		and MazeLevels.extra_powers(MazeLevels.build(88, 5), 88, 5) != MazeLevels.extra_powers(d88, 88), "bonus pickups are deterministic per maze and seed")


func _fresh(g) -> void:
	for k in g.active:
		g.active[k] = 0.0
	g.invuln = 0.0
	g.held = ""


func _effects(t) -> void:
	# A real maze from the campaign carries its bonus pickup.
	var g = await t.start_game(ID, "levels", {"level": 75})
	var ex: Dictionary = MazeLevels.extra_powers(MazeLevels.build(75), 75)
	var has_all := true
	for c in ex:
		has_all = has_all and g.powers.get(c, "") == ex[c] and not g.coins.has(c)
	t.check(ex.size() == 2 and has_all, "maze 75 spawns its 2 bonus pickups in place of a coin (%s)" % str(ex.values()))
	await t.leave_game()

	g = await t.start_game(ID, "test")
	var e: Dictionary = g.enemies[0]

	# Slow: mazelings move at half speed.
	_fresh(g)
	g.set_process(false)
	g.invuln = 99.0
	g.player.place(Vector2i(1, 1))
	var moved := func() -> float:
		e.m.place(Vector2i(2, 3))
		e.mode = "patrol"
		e.m.want = Vector2i.RIGHT
		var p0: Vector2 = e.m.pos
		g._step_enemies(0.12)
		return e.m.pos.distance_to(p0)
	var normal: float = moved.call()
	g.held = "slow"
	g.use_power()
	var slowed: float = moved.call()
	t.check(g.active.slow > 0.0 and normal > 0.0 and absf(slowed / normal - g.SLOW_ENEMY) < 0.05, "Slow-mo halves mazeling speed (%.3f vs %.3f cells)" % [slowed, normal])
	g.set_process(true)

	# Heart: +1 life, capped.
	_fresh(g)
	var l0: int = g.lives
	g.held = "heart"
	g.use_power()
	t.check(g.lives == l0 + 1 and g.held == "", "Heart adds a life (%d -> %d)" % [l0, g.lives])
	g.lives = g.MAX_LIVES
	var s0: int = g.score
	g._activate("heart")
	t.check(g.lives == g.MAX_LIVES and g.score > s0, "lives stop at %d; an extra Heart scores instead" % g.MAX_LIVES)
	g.lives = 3

	# Coin rain: nearby floor refills with coins.
	_fresh(g)
	g.coins.clear()
	g.player.place(Vector2i(3, 3))
	g.held = "coinrain"
	g.use_power()
	var bad := false
	for c in g.coins:
		if c == g.data.exit or g.stars_left.has(c) or g.powers.has(c) or c == g.player.cell:
			bad = true
	t.check(g.coins.size() > 0 and g.coins.size() <= g.RAIN_COINS and not bad, "Coin rain drops %d coins on open floor near the runner" % g.coins.size())
	var placed := 1
	var tries := 0
	var bc0: int = g.bonus_coins
	while placed > 0 and tries < 6:
		tries += 1
		bc0 = g.bonus_coins
		placed = g._coin_rain()
	t.check(placed == 0 and g.bonus_coins > bc0, "with no room left it pays bonus coins instead")

	# Reverse: mazelings flee, and touching one tags it.
	_fresh(g)
	g.invuln = 0.0
	g.player.place(Vector2i(3, 3))
	e.m.place(Vector2i(5, 3))
	e.stun = 0.0
	e.mode = "chase"
	g.held = "reverse"
	g.use_power()
	t.check(g.flee_step(e.m, g.player.cell) == Vector2i.RIGHT, "fleeing mazelings step away from the runner")
	await t.wait(0.5)
	t.check(e.mode == "flee" and e.m.pos.distance_to(g.player.pos) > 2.0, "Reverse sends mazelings running (now %.1f cells away)" % e.m.pos.distance_to(g.player.pos))
	var lives1: int = g.lives
	var s1: int = g.score
	var home: Vector2i = e.home
	e.m.place(Vector2i(3, 3))
	g.player.place(Vector2i(3, 3))
	g._step_enemies(0.016)
	t.check(g.lives == lives1 and g.score >= s1 + g.REVERSE_SCORE and e.m.cell == home and g.tagged == 1, "touching a fleeing mazeling tags it: +%d, back home, no life lost" % g.REVERSE_SCORE)
	g.active.reverse = 0.0
	await t.leave_game()

	# Key: opens the wall that shortcuts the route to the exit (runner only).
	g = await t.start_game(ID, "test")
	_fresh(g)
	g.set_process(false)
	var rows := ["#####", "#.#.#", "#.#.#", "#...#", "#####"]
	var grid := GridKit.make_grid(5, 5, MazeLevels.WALL)
	for y in 5:
		for x in 5:
			if rows[y][x] == ".":
				GridKit.set_tile(grid, Vector2i(x, y), MazeLevels.FLOOR)
	g.grid = grid
	g.data = g.data.duplicate()
	g.data.exit = Vector2i(3, 1)
	g.enemies.clear()
	g.player.place(Vector2i(1, 1))
	var pb := func(x): return MazeLevels.player_blocked(x)
	var before := GridKit.path(grid, Vector2i(1, 1), Vector2i(3, 1), pb).size()
	g.held = "key"
	g.use_power()
	var after := GridKit.path(grid, Vector2i(1, 1), Vector2i(3, 1), pb).size()
	t.check(GridKit.at(grid, Vector2i(2, 1)) == MazeLevels.SECRET and g.key_walls.size() == 1 and g.key_walls[0] == Vector2i(2, 1), "the Key opens the wall between the runner and the exit")
	t.check(after < before, "the route to the exit gets shorter (%d -> %d steps)" % [before, after])
	t.check(MazeLevels.enemy_blocked(GridKit.at(grid, Vector2i(2, 1))), "the opened wall is a secret passage mazelings can't use")
	var s2: int = g.score
	var none: Vector2i = g._open_key_wall()
	t.check(none.x < 0 and g.score > s2, "with no shortcut left, the Key scores a bonus instead")
	g.set_process(true)
	await t.leave_game()

	# Time trial: Heart adds time instead.
	g = await t.start_game(ID, "time")
	var tl: float = g.time_left
	g._activate("heart")
	t.check(g.time_left >= tl + g.HEART_TIME - 0.5, "in Time trial a Heart adds %ds" % int(g.HEART_TIME))
	await t.leave_game()

	var desc: GameDescriptor = Games.get_game(ID)
	t.check(desc.instructions.any(func(i): return "Reverse" in str(i.text) and "Key" in str(i.text)), "the tutorial explains the new power-ups")
	t.check(desc.achievements.any(func(a): return a.stat == "tagged"), "an achievement for tagging fleeing mazelings")
