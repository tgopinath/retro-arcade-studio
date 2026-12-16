extends RefCounted
## Gold Escape: levels 76-150, free level select, difficulty, zoom, gold-carrying guards.

const ID := "gold_escape"
const GL := preload("res://games/gold_escape/gold_levels.gd")


func run(t) -> void:
	t.section("Gold: levels 76-150")
	var all_ok := true
	var spikes_ok := true
	for lv in range(76, 151):
		var d: Dictionary = GL.build(lv)
		var r: Dictionary = GL.reach(d.grid, d.start)
		if not r.dist.has(d.exit) or not d.gold.keys().all(func(c): return r.dist.has(c)) or d.gold.size() < 6:
			all_ok = false
		if not GL._spikes_avoidable(d.grid, d.start, d.exit, d.gold):
			spikes_ok = false
	t.check(all_ok, "levels 76-150: all gold and the door reachable under the movement rules")
	t.check(spikes_ok, "levels 76-150: spikes always avoidable")
	t.check(GL.COUNT == 150 and Games.get_game(ID).level_count == 150, "150 levels")
	t.check(GL.world(80).name == GL.WORLDS[0].name and GL.world(140).name == GL.WORLDS[4].name, "later levels cycle the five worlds again")
	t.check(str(GL.build(20).gold.keys()) == str(GL.build(20).gold.keys()), "levels are deterministic")

	t.section("Gold: free level select")
	SaveManager.section("progression").erase(ID)
	var ls = await t.goto_and_wait("res://framework/ui/screens/level_select_screen.gd", {"game_id": ID})
	var cell = t.find(ls, "Level_120")
	t.check(cell != null and cell.face != Color(0, 0, 0, 0) and not cell.get_children().any(func(c): return false), "level 120 is open without unlocking")
	t.press(cell)
	await t.until(func(): return t.scene() is BaseGame, 3.0)
	t.check(t.scene() is BaseGame and t.scene().level_n == 120, "tapping any level starts it")
	await t.until(func(): return t.scene().state == BaseGame.State.PLAYING, 6.0)
	await t.leave_game()

	t.section("Gold: difficulty")
	Difficulty.set_for(ID, "easy")
	var g = await t.start_game(ID, "levels", {"level": 50})
	var n_easy: int = g.guards.size()
	t.check(g.lives == 5 and g.hole_time > g.HOLE_TIME and g.guards[0].speed < float(g.data.guard_speed), "Easy: more lives, slower guards, holes stay open longer")
	await t.leave_game()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "levels", {"level": 50})
	t.check(g.lives == 2 and g.hole_time < g.HOLE_TIME and g.guards.size() == n_easy + 2, "Hard: fewer lives, faster refills, an extra guard")
	await t.leave_game()
	g = await t.start_game(ID, "time")
	t.check(is_equal_approx(g.time_left, 90.0), "Hard timer challenge starts with less time")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
	g = await t.start_game(ID, "levels", {"level": 50})
	t.check(g.lives == 3 and g.hole_time == g.HOLE_TIME and g.guards.size() == GL.build(50).guards.size(), "Normal is unchanged")

	t.section("Gold: zoom")
	var zb = t.find(g.hud, "ZoomButton")
	t.check(zb != null and zb.is_visible_in_tree(), "zoom button on the HUD")
	SaveManager.section("gold_escape_prefs").erase("zoom")
	g.zoom_i = 0
	g._apply_zoom()
	t.check(not g._cam.enabled, "1x: no camera zoom")
	t.press(zb)
	t.check(g.zoom_i == 1 and g._cam.enabled and is_equal_approx(g._cam.zoom.x, 1.5), "tap: 1.5x zoom")
	t.press(zb)
	t.check(is_equal_approx(g._cam.zoom.x, 2.0), "tap again: 2x zoom")
	g._follow(true)
	t.check(g._cam.position.distance_to(g._px(g.player.pos)) < g.view_size.y * 0.2, "camera follows the hunter")
	t.check(SaveManager.as_int(SaveManager.section("gold_escape_prefs").get("zoom", 0)) == 2, "zoom choice is remembered")
	t.check(g.hud.is_over_ui(zb.get_global_rect().get_center()), "zoom button doesn't count as a game touch")
	await t.wait(0.3)
	await t.shot("gold_zoom_2x")
	t.press(zb)
	t.check(g.zoom_i == 0 and not g._cam.enabled, "third tap returns to 1x")
	await t.leave_game()

	t.section("Gold: guards carry gold")
	g = await t.start_game(ID, "levels", {"level": 12})
	g.invuln = 99.0
	t.check(g.guards_carry, "guards carry gold in real levels")
	var gd: Dictionary = g.guards[0]
	var gc: Vector2i = g.gold.keys()[0]
	var n0: int = g.gold_left()
	# Put the guard right next to a nugget and let it walk onto it.
	gd.stuck = 0.0
	gd.cell = gc + Vector2i.LEFT
	gd.pos = Vector2(gc) - Vector2(0.03, 0)
	gd.target = gc
	await t.wait(0.1)
	t.check(gd.carry and not g.gold.has(gc) and g.gold_left() == n0, "a guard walking over gold picks it up (still counted)")
	g.gold.clear()
	t.check(not g.door_open(), "the door stays locked while a guard holds gold")
	# Trap it: guard lands in a hole and drops the gold above it.
	var hole: Vector2i = gd.cell + Vector2i.DOWN
	gd.carry_t = 0.0
	g._drop_gold(gd, gd.cell)
	t.check(not gd.carry and g.gold.size() == 1 and g._reach0.has(g.gold.keys()[0]), "a trapped/buried guard drops its gold where the player can reach it")
	gd.carry = true
	g.gold.clear()
	gd.stuck = 1.0
	g._respawn_guard(gd)
	t.check(not gd.carry and g.gold.size() == 1, "burying a guard frees its gold")
	g.gold.clear()
	t.check(g.door_open(), "door opens once every nugget is collected")
	await t.leave_game()

	g = await t.start_game(ID, "test")
	t.check(not g.guards_carry, "hand-made test level keeps guards empty-handed")
	await t.leave_game()
