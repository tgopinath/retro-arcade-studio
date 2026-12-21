extends RefCounted
## Maze Runner: Endless lava run, magnet, spike traps, coin combos, difficulty.

const ID := "maze_runner"


func run(t) -> void:
	t.section("Maze Runner: new features")
	var eb := func(x): return MazeLevels.enemy_blocked(x)
	# Traps: present from maze 8, deterministic, off the critical cells, layouts unchanged.
	t.check(MazeLevels.build(3).traps.is_empty(), "no traps in the first mazes")
	var ok := true
	var any := 0
	for lv in range(8, 101):
		var d: Dictionary = MazeLevels.build(lv)
		any += d.traps.size()
		for tr in d.traps:
			var c: Vector2i = tr.cell
			if c == d.start or c == d.exit or d.stars.has(c) or d.powers.has(c) or GridKit.at(d.grid, c) != MazeLevels.FLOOR:
				ok = false
		if not GridKit.bfs(d.grid, d.start, eb).dist.has(d.exit):
			ok = false
	t.check(ok and any > 50, "spike traps sit on open corridors, never on start/exit/stars/power-ups (%d traps)" % any)
	t.check(MazeLevels.build(50).traps == MazeLevels.build(50).traps, "traps are deterministic")
	var up := 0
	for k in 30:
		if MazeLevels.trap_up(0.0, k * 0.1):
			up += 1
	t.check(up > 5 and up < 20, "spikes spend most of the time down (%d/30 up)" % up)
	var kinds := {}
	for lv in range(1, 40):
		for c in MazeLevels.build(lv).powers:
			kinds[MazeLevels.build(lv).powers[c]] = true
	t.check(kinds.has("magnet") and kinds.size() == MazeLevels.POWER_KINDS.size(), "magnet joins the power-up set (%d kinds by maze 39)" % kinds.size())

	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_endless") != null, "hub offers Endless lava run")

	# Combo + magnet on the test maze
	var g = await t.start_game(ID, "test")
	g.invuln = 99.0
	g.enemies.clear()
	var s0: int = g.score
	var cs: Array = g.coins.keys()
	for i in 6:
		g._take_coin(cs[i])
	t.check(g.combo == 6 and g.combo_mult() == 2 and g.score == s0 + 50 + 20, "chained coins build a combo multiplier (score %d)" % (g.score - s0))
	g.combo_t = 0.0
	await t.wait(0.1)
	t.check(g.combo == 0, "combo resets after a pause in pickups")
	g.held = "magnet"
	g.use_power()
	var before: int = g.coins.size()
	await t.wait(0.15)
	t.check(g.active.magnet > 0.0 and g.coins.size() < before, "magnet pulls in nearby coins (%d -> %d)" % [before, g.coins.size()])
	# Spike trap costs a life when up
	g.invuln = 0.0
	g.active.ghost = 0.0
	g.active.magnet = 0.0
	g.player.place(Vector2i(1, 3))
	var lives0: int = g.lives
	g.traps = [{"cell": Vector2i(1, 3), "phase": 0.0}]
	g.level_time = 0.0
	g._step_traps()
	t.check(g.lives == lives0 - 1, "raised spikes cost a life")
	g.invuln = 0.0
	g.player.place(Vector2i(1, 3))
	g.level_time = 2.0
	g._step_traps()
	t.check(g.lives == lives0 - 1, "lowered spikes are safe to cross")
	await t.leave_game()

	# Endless lava run
	g = await t.start_game(ID, "endless")
	t.check(g.flood_on and not g.flood_dist.is_empty(), "endless starts with a lava flood map")
	t.check(g.flood_speed() < g.PLAYER_SPEED * 0.7, "lava is slower than the runner")
	var first_grid: Array = g.grid.duplicate(true)
	g.invuln = 99.0
	g._on_player_cell(g.data.exit)
	t.check(g.sections == 1 and g.state == BaseGame.State.PLAYING and g.grid != first_grid, "escaping loads a fresh maze section")
	t.check(g.flood_front < 0.0 and g.flood_delay > 0.0, "lava resets for each section")
	g.flood_delay = 0.0
	g.flood_front = 9999.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.state == BaseGame.State.OVER, "lava reaching the runner ends the run")
	await t.until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await t.leave_game()

	# Difficulty
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "levels", {"level": 40})
	var hard_speed: float = g.enemies[0].m.speed
	var hard_n: int = g.enemies.size()
	var hard_flood: float = g.flood_speed()
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "levels", {"level": 40})
	t.check(g.enemies[0].m.speed < hard_speed and g.enemies.size() < hard_n, "Easy: slower and fewer mazelings than Hard")
	t.check(g.flood_speed() < hard_flood, "Easy lava is slower")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
	g = await t.start_game(ID, "levels", {"level": 40})
	t.check(g.enemies.size() == MazeLevels.build(40).enemies.size(), "Normal keeps the original roster")
	await t.leave_game()
