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

	t.section("Gold: colour palettes")
	var Pal := preload("res://games/gold_escape/gold_palettes.gd")
	var desc: GameDescriptor = Games.get_game(ID)
	var pals: Array = desc.skin_slot("palette").get("items", [])
	t.check(pals.size() == 5 and pals.all(func(it): return Economy.owns(ID, it.id) and Pal.valid(it.id)), "5 free palettes, all known to the game")
	var sk = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(sk, "Item_pal_amber") != null and t.find(sk, "Item_pal_night") != null, "palettes are picked on the Skins screen")
	t.press(t.find(sk, "Item_pal_amber"))
	await t.wait(0.2)
	t.check(Economy.equipped(ID, "palette") == "pal_amber", "tapping a palette selects it")
	t.check(SaveManager.section("economy").get("equipped", {}).get(ID, {}).get("palette", "") == "pal_amber", "palette choice is saved")
	g = await t.start_game(ID, "test")
	var w0: Dictionary = GL.WORLDS[0]
	t.check(g.palette_id == "pal_amber" and g.pal.mono and g.pal.brick != Color(w0.brick), "the game uses the chosen palette")
	var amber_ok := true
	for k in ["sky", "brick", "gold", "guard", "hunter_a", "hunter_b", "ladder"]:
		var c: Color = g.pal[k]
		amber_ok = amber_ok and (c.get_luminance() < 0.06 or absf(c.h - Color("#ffb000").h) < 0.06)
	t.check(amber_ok, "Amber CRT recolours tiles, gold, guards and the hunter in amber")
	t.check(g.pal.gold.get_luminance() > g.pal.brick.get_luminance() + 0.2 and g.pal.guard.get_luminance() < g.pal.gold.get_luminance(), "monochrome palette keeps gold brighter than bricks and guards")
	await t.wait(0.2)
	await t.shot("gold_palette_amber")
	await t.leave_game()
	var distinct := {}
	var pal_ok := true
	for it in pals:
		var p: Dictionary = Pal.build(it.id, w0, ["#ffc93c", "#8a5a3a"])
		distinct[str([p.sky, p.brick, p.gold, p.guard])] = true
		pal_ok = pal_ok and p.sky.get_luminance() != p.brick.get_luminance() and p.gold != p.guard
	t.check(distinct.size() == 5 and pal_ok, "each palette is a different full colour set")
	var classic: Dictionary = Pal.build("pal_classic", GL.WORLDS[2], ["#ffc93c", "#8a5a3a"])
	t.check(classic.brick == Color(GL.WORLDS[2].brick) and classic.hunter_a == Color("#ffc93c"), "Classic keeps world colours and the hunter skin")
	var cbp: Dictionary = Pal.build("pal_night", w0, ["#ffc93c", "#8a5a3a"], false, true)
	t.check(cbp.eye == Color("#d55e00") and cbp.eye_stuck == Color("#56b4e9"), "colour-blind setting swaps guard eyes and gems to safe colours")
	var hcp: Dictionary = Pal.build("pal_pastel", w0, ["#ffc93c", "#8a5a3a"], true, false)
	var plain: Dictionary = Pal.build("pal_pastel", w0, ["#ffc93c", "#8a5a3a"])
	t.check(hcp.outline.a > 0.0 and absf(hcp.sky.get_luminance() - hcp.brick.get_luminance()) > absf(plain.sky.get_luminance() - plain.brick.get_luminance()), "high contrast outlines pieces and separates sky from bricks")
	Settings.set_value("colorblind", true)
	Economy.equip(ID, "palette", "pal_pastel")
	g = await t.start_game(ID, "test")
	t.check(g.palette_id == "pal_pastel" and g.pal.eye == Color("#d55e00"), "in-game palette follows the colour-blind setting")
	await t.wait(0.1)
	await t.leave_game()
	Settings.set_value("colorblind", false)
	for id in ["pal_green", "pal_night"]:
		Economy.equip(ID, "palette", id)
		g = await t.start_game(ID, "test")
		t.check(g.palette_id == id, "%s draws in play" % id)
		await t.wait(0.1)
		await t.leave_game()
	Economy.equip(ID, "palette", "pal_classic")

	t.section("Gold: d-pad controls")
	SaveManager.section("gold_escape_prefs").erase("controls")
	g = await t.start_game(ID, "test")
	var cb_btn = t.find(g.hud, "ControlsButton")
	t.check(g.control_style == "stick" and g._stick.visible and not g._dpad.visible and cb_btn != null, "joystick by default, with a controls button")
	t.press(cb_btn)
	t.check(g.control_style == "dpad" and g._dpad.is_visible_in_tree() and not g._stick.visible, "tap: d-pad replaces the joystick")
	t.check(str(SaveManager.section("gold_escape_prefs").get("controls", "")) == "dpad", "control choice is saved")
	t.check(g.hud.is_over_ui(cb_btn.get_global_rect().get_center()) and g.hud.is_over_ui(g._dpad.get_global_rect().get_center()), "button and d-pad don't count as game touches")
	await t.leave_game()
	g = await t.start_game(ID, "test")
	t.check(g.control_style == "dpad" and g._dpad.is_visible_in_tree(), "the d-pad choice is remembered next run")
	g.invuln = 99.0
	g.guards.clear()
	var pad: Control = g._dpad
	var rc: Rect2 = pad.get_global_rect()
	var hold := func(d: Vector2i) -> void:
		t.touch(rc.get_center() + Vector2(d) * rc.size.x * 0.3, true)
	var lift := func(d: Vector2i) -> void:
		t.touch(rc.get_center() + Vector2(d) * rc.size.x * 0.3, false)
	var start_x: int = g.player.cell.x
	hold.call(Vector2i.RIGHT)
	await t.until(func(): return g.player.cell.x == 12, 4.0)
	lift.call(Vector2i.RIGHT)
	t.check(g.player.cell.x == 12 and g.player.cell.x > start_x, "d-pad right runs right")
	hold.call(Vector2i.UP)
	await t.until(func(): return g.player.cell.y == 10, 3.0)
	lift.call(Vector2i.UP)
	t.check(g.player.cell == Vector2i(12, 10), "d-pad up climbs the ladder")
	hold.call(Vector2i.DOWN)
	await t.until(func(): return g.player.cell.y == 12, 3.0)
	lift.call(Vector2i.DOWN)
	t.check(g.player.cell == Vector2i(12, 12), "d-pad down climbs back down")
	hold.call(Vector2i.UP)
	await t.until(func(): return g.player.cell.y == 10, 3.0)
	lift.call(Vector2i.UP)
	hold.call(Vector2i.LEFT)
	await t.until(func(): return g.player.cell.x <= 7, 3.0)
	lift.call(Vector2i.LEFT)
	await t.until(func(): return g.player.pos == Vector2(g.player.target), 1.0)
	await t.wait(0.1)
	var stop: Vector2i = g.player.cell
	t.check(stop.y == 10 and stop.x <= 7 and g._dpad_dir == Vector2i.ZERO, "d-pad left runs left and letting go stops")
	await t.wait(0.3)
	t.check(g.player.cell == stop, "the hunter stays put after release")
	g._dig_btn.pressed.emit()
	var hole_l := stop + Vector2i(-1, 1)
	t.check(g.holes.has(hole_l) and GridKit.at(g.grid, hole_l) == GL.EMPTY, "dig still works after moving with the d-pad (left)")
	hold.call(Vector2i.RIGHT)
	await t.until(func(): return g.player.facing == 1, 1.0)
	lift.call(Vector2i.RIGHT)
	await t.until(func(): return g.player.pos == Vector2(g.player.target), 1.0)
	await t.wait(0.1)
	g._dig_btn.pressed.emit()
	var hole_r: Vector2i = g.player.cell + Vector2i(1, 1)
	t.check(g.holes.has(hole_r), "dig facing right after a d-pad tap")
	t.press(t.find(g.hud, "ControlsButton"))
	t.check(g.control_style == "swipe" and not g._dpad.visible and not g._stick.visible, "swipe-only hides both pads")
	t.press(t.find(g.hud, "ControlsButton"))
	t.check(g.control_style == "stick" and g._stick.visible, "and cycles back to the joystick")
	await t.leave_game()
	SaveManager.section("gold_escape_prefs").erase("controls")
