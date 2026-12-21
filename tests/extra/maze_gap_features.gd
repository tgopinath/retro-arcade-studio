extends RefCounted
## Maze Runner gap features: 6 new power-ups (shield, x-ray, doubler, decoy,
## bomb, dash), runner passives, and paired teleporter pads.

const ID := "maze_runner"


func run(t) -> void:
	t.section("Maze Runner: power-ups, runner passives, teleporters")
	_levels(t)
	await _powers(t)
	await _abilities(t)
	await _teleporters(t)


# --- generation --------------------------------------------------------------

func _levels(t) -> void:
	var eb := func(x): return MazeLevels.enemy_blocked(x)
	var pb := func(x): return MazeLevels.player_blocked(x)
	# Power-ups spawn through the existing pickup system, unlocking gradually.
	var seen := {}
	var early_ok := true
	for lv in range(1, 101):
		var d: Dictionary = MazeLevels.build(lv)
		for c in d.powers:
			seen[d.powers[c]] = true
			if lv < int(MazeLevels.POWER_UNLOCK[d.powers[c]]):
				early_ok = false
	var all_seen := true
	for k in MazeLevels.POWER_KINDS:
		if not seen.has(k):
			all_seen = false
	t.check(MazeLevels.POWER_KINDS.size() == 10 and all_seen, "all 10 power-up kinds spawn as pickups across the 100 mazes (%d seen)" % seen.size())
	t.check(early_ok and MazeLevels.power_pool(1).size() == 4, "new power-ups unlock gradually (maze 1 keeps the original 4)")

	# Teleporters
	t.check(MazeLevels.build(MazeLevels.TELEPORT_FROM - 1).teleports.is_empty() and MazeLevels.build(1).teleports.is_empty(), "no teleporters before maze %d" % MazeLevels.TELEPORT_FROM)
	var pairs_ok := true
	var solvable := true
	var n_pairs := 0
	var with_pads := 0
	for lv in range(1, 101):
		var d: Dictionary = MazeLevels.build(lv)
		var plain: Dictionary = GridKit.bfs(d.grid, d.start, eb).dist
		var tp: Dictionary = MazeLevels.reach_with_teleports(d.grid, d.start, d.teleports, eb)
		if not plain.has(d.exit) or not tp.has(d.exit):
			solvable = false
		for st in d.stars:
			if not plain.has(st) or not tp.has(st):
				solvable = false
		if tp.size() != plain.size():
			solvable = false    # pads never open up anything new (never required)
		if lv >= MazeLevels.TELEPORT_FROM:
			var want := 2 if lv >= MazeLevels.TELEPORT_TWO_PAIRS else 1
			if d.teleports.size() != want:
				pairs_ok = false
			with_pads += 1
		var trap_cells: Array = d.traps.map(func(x): return x.cell)
		var cells := {}
		for pair in d.teleports:
			n_pairs += 1
			if pair.size() != 2 or pair[0] == pair[1]:
				pairs_ok = false
			for c in pair:
				if cells.has(c) or GridKit.at(d.grid, c) != MazeLevels.FLOOR or not plain.has(c) \
						or c == d.start or c == d.exit or d.stars.has(c) or d.powers.has(c) or trap_cells.has(c):
					pairs_ok = false
				cells[c] = true
			if absi(int(plain[pair[0]]) - int(plain[pair[1]])) < 8:
				pairs_ok = false
	t.check(pairs_ok and n_pairs > 100, "teleporters come in valid pairs on open floor, off start/exit/stars/power-ups/traps (%d pairs in %d mazes)" % [n_pairs, with_pads])
	t.check(solvable, "all 100 mazes solvable with and without teleporters (pads are never required)")
	t.check(MazeLevels.build(77).teleports == MazeLevels.build(77).teleports and MazeLevels.build(77, 5).teleports != MazeLevels.build(77).teleports, "teleporters are deterministic per maze and seed")
	var m := MazeLevels.pad_map([[Vector2i(1, 1), Vector2i(5, 5)]])
	t.check(m[Vector2i(1, 1)] == Vector2i(5, 5) and m[Vector2i(5, 5)] == Vector2i(1, 1), "pads link both ways")
	# Older layouts unchanged by the new generators.
	var d42: Dictionary = MazeLevels.build(42)
	t.check(d42.traps.size() > 0 and GridKit.bfs(d42.grid, d42.start, pb).dist.has(d42.exit), "maze 42 still builds with traps and a reachable exit")


# --- power-ups -----------------------------------------------------------------

func _fresh(g) -> void:
	for k in g.active:
		g.active[k] = 0.0
	g.invuln = 0.0
	g.held = ""


func _powers(t) -> void:
	var g = await t.start_game(ID, "test")
	t.check(g.ability == "", "test mazes run without a runner passive")
	var e: Dictionary = g.enemies[0]

	# Shield: survive one catch
	_fresh(g)
	g.held = "shield"
	g.use_power()
	t.check(g.active.shield > 0.0 and g.held == "", "shield activates from the action button")
	var lives0: int = g.lives
	e.m.place(g.player.cell + Vector2i.RIGHT)
	g._caught()
	t.check(g.lives == lives0 and g.active.shield == 0.0 and g.invuln > 0.0 and e.m.cell == e.home, "shield absorbs one catch and knocks the mazeling home")
	g.invuln = 0.0
	g._caught()
	t.check(g.lives == lives0 - 1, "the shield only works once")
	_fresh(g)

	# X-ray: route to the exit for a while
	g.player.place(Vector2i(1, 3))
	g.held = "xray"
	g.use_power()
	await t.wait(0.1)
	var route: Array = g.xray_route
	t.check(g.active.xray > 0.0 and not route.is_empty() and route[route.size() - 1] == g.data.exit, "x-ray reveals the route to the exit (%d cells)" % route.size())
	g.active.xray = 0.0
	await t.wait(0.1)
	t.check(g.xray_route.is_empty(), "x-ray route disappears when it runs out")

	# Doubler
	_fresh(g)
	g.combo_t = 0.0
	g.combo = 0
	var cs: Array = g.coins.keys()
	var s0: int = g.score
	g._take_coin(cs[0])
	var plain: int = g.score - s0
	g.combo_t = 0.0
	g.held = "doubler"
	g.use_power()
	s0 = g.score
	g._take_coin(cs[1])
	t.check(g.active.doubler > 0.0 and g.score - s0 == plain * 2, "coin doubler doubles coin points (%d -> %d)" % [plain, g.score - s0])

	# Decoy: mazelings run for it instead of the runner
	_fresh(g)
	g.invuln = 99.0
	g.player.place(Vector2i(1, 1))
	e.m.place(Vector2i(4, 3))
	e.stun = 0.0
	g.player.place(Vector2i(7, 3))   # drop the decoy on the far right
	g.held = "decoy"
	g.use_power()
	g.player.place(Vector2i(1, 1))
	await t.until(func(): return e.m.cell.x >= 6, 3.0)
	t.check(g.active.decoy > 0.0 and g.decoy_cell == Vector2i(7, 3) and e.m.cell.x >= 6 and e.mode == "chase", "decoy lures mazelings toward it")

	# Bomb: stun nearby mazelings
	_fresh(g)
	g.invuln = 99.0
	g.player.place(Vector2i(3, 3))
	e.m.place(Vector2i(5, 3))
	g.held = "bomb"
	g.use_power()
	var ep: Vector2 = e.m.pos
	await t.wait(0.4)
	t.check(e.stun > 0.0 and e.m.pos == ep and e.mode == "patrol", "bomb stuns nearby mazelings in place")
	e.stun = 0.0
	e.m.place(Vector2i(7, 1))
	g.player.place(Vector2i(1, 5))
	g.held = "bomb"
	g.use_power()
	t.check(e.stun == 0.0, "bomb leaves far-away mazelings alone")
	g.invuln = 0.0
	e.stun = 2.0
	e.m.place(g.player.cell)
	lives0 = g.lives
	await t.wait(0.15)
	t.check(g.lives == lives0, "stunned mazelings can't catch you")
	e.stun = 0.0
	e.m.place(Vector2i(7, 1))

	# Dash: jump ahead, collecting coins on the way
	_fresh(g)
	g.invuln = 99.0
	g.player.place(Vector2i(1, 3))
	g.player.want = Vector2i.ZERO
	g._facing = Vector2i.RIGHT
	g.coins[Vector2i(2, 3)] = true
	var nc: int = g.coins.size()
	g.held = "dash"
	g.use_power()
	t.check(g.player.cell.x >= 4 and not g.coins.has(Vector2i(2, 3)) and g.coins.size() < nc, "dash jumps up to 4 cells ahead and collects along the way (now at %s)" % str(g.player.cell))
	g.player.place(Vector2i(1, 5))
	g._facing = Vector2i.LEFT
	g.player.want = Vector2i.ZERO
	g.held = "dash"
	g.use_power()
	t.check(g.player.cell == Vector2i(1, 5), "dash stops at walls")

	# Picking up a new power while holding one auto-uses the old one (instant ones too)
	_fresh(g)
	g.held = "doubler"
	g.powers[Vector2i(2, 5)] = "shield"
	g._on_player_cell(Vector2i(2, 5))
	t.check(g.held == "shield" and g.active.doubler > 0.0, "a stored power auto-fires when you grab another")
	t.check(g.POWER_ICONS.size() >= 10 and g.POWER_COLORS.size() == g.POWER_ICONS.size() and g.POWER_TIME.size() == g.POWER_ICONS.size(), "every power has an icon, colour and timing")
	await t.leave_game()


# --- runner passives ---------------------------------------------------------

func _abilities(t) -> void:
	var desc: GameDescriptor = Games.get_game(ID)
	var items: Array = desc.skin_slot("runner").items
	var ok := items.size() == 4
	for it in items:
		if str(it.get("desc", "")) == "":
			ok = false
	t.check(ok, "every runner lists its passive (shown on the Skins screen)")
	var shop = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(shop, "Desc_ranger") != null and t.find(shop, "Desc_scout") != null, "skins screen shows each runner's passive")

	var g = await t.start_game(ID, "test")
	var e: Dictionary = g.enemies[0]
	e.m.place(Vector2i(7, 1))
	g.invuln = 99.0
	# Scout: Lucky start
	g.ability = "scout"
	g._load()
	t.check(g.held == "freeze", "Scout starts the maze holding a Freeze")
	# Ranger: faster
	g.ability = ""
	var base: float = g.run_speed()
	g.ability = "ranger"
	t.check(g.run_speed() > base * 1.1 - 0.001, "Ranger runs faster (%.2f vs %.2f)" % [g.run_speed(), base])
	g.active.boots = 1.0
	t.check(g.run_speed() > g.BOOTS_SPEED, "Ranger's bonus stacks with boots")
	g.active.boots = 0.0
	# Mystic: longer power-ups
	g.ability = "mystic"
	g.held = "ghost"
	g.use_power()
	t.check(is_equal_approx(g.active.ghost, g.POWER_TIME.ghost * g.MYSTIC_POWER) or g.active.ghost > g.POWER_TIME.ghost, "Mystic's power-ups last longer (%.1fs)" % g.active.ghost)
	t.check(g.power_time("bomb") > g.POWER_TIME.bomb, "Mystic's bomb stuns for longer")
	# Blaze: longer combo window
	g.ability = "blaze"
	g._take_coin(g.coins.keys()[0])
	t.check(g.combo_t > g.COMBO_WINDOW, "Blaze keeps coin combos alive longer")
	await t.leave_game()

	# Equipped runner drives the passive; Daily forces Scout's.
	Economy.grant(ID, "ranger")
	Economy.equip(ID, "runner", "ranger")
	g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.ability == "ranger" and g.player.speed > g.PLAYER_SPEED, "equipped Ranger is faster in a real maze")
	await t.leave_game()
	g = await t.start_game(ID, "daily")
	t.check(g.ability == "scout" and g.held == "freeze", "Daily always uses Scout's passive (fair board)")
	await t.leave_game()
	Economy.equip(ID, "runner", "scout")


# --- teleporters in play -----------------------------------------------------

func _teleporters(t) -> void:
	var g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.pads.is_empty(), "maze 1 has no pads")
	await t.leave_game()

	g = await t.start_game(ID, "levels", {"level": 30})
	var pair: Array = g.data.teleports[0]
	t.check(g.pads.size() == 2 and g.pads[pair[0]] == pair[1], "maze 30 loads a pad pair")
	g.invuln = 99.0
	for e in g.enemies:
		e.stun = 999.0
	var a: Vector2i = pair[0]
	var b: Vector2i = pair[1]
	# Walk onto pad A from a neighbouring cell.
	var from := Vector2i(-1, -1)
	for d in GridKit.DIRS:
		if g._player_can_enter(a + d) and not g.pads.has(a + d):
			from = a + d
			break
	g.player.place(from)
	g.player.want = a - from
	await t.until(func(): return g.teleports > 0, 2.0)
	t.check(g.teleports == 1 and g._tp_lock == b, "walking onto a pad pops you out of its twin")
	await t.wait(0.5)
	t.check(g.teleports == 1, "no instant bounce back after landing")
	# Enemies don't use pads: their pathing ignores teleporters.
	var eb := func(x): return MazeLevels.enemy_blocked(x)
	var p: Array = GridKit.path(g.grid, a, b, eb)
	t.check(p.size() >= 8, "mazelings must walk the long way (%d steps between pads)" % p.size())
	await t.leave_game()

	# Endless sections and Daily get deterministic pads too.
	var d1: Dictionary = MazeLevels.build(60, 12345)
	var d2: Dictionary = MazeLevels.build(60, 12345)
	t.check(d1.teleports == d2.teleports and d1.teleports.size() == 2, "seeded mazes (Daily/Endless) get the same pads every time")
