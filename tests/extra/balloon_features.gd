extends RefCounted
## Balloon Pop: numbered sky courses, missions, magnet, difficulty, ranks,
## rides (glider / basket / kite / rocket) and gadgets (dash / slow / burst).

const ID := "balloon_pop"
const G := preload("res://games/balloon_pop/balloon_game.gd")


func run(t) -> void:
	t.section("Balloon Pop: new features")
	var game: GameDescriptor = Games.get_game(ID)
	t.check(game.level_count == 40, "40 numbered sky courses")
	t.check(game.missions.size() >= 6 and Missions.active(ID).size() == 3, "missions registered (3 active)")
	var c1: Dictionary = G.course_for(1)
	var c40: Dictionary = G.course_for(40)
	t.check(c40.length > c1.length and c40.pop_goal > c1.pop_goal and c40.kinds.size() > c1.kinds.size(), "later courses are longer with more goals and hazards")
	t.check(G.course_for(17) == G.course_for(17), "courses are deterministic")
	t.check(G.course_stars(c1, 0, 0) == 1 and G.course_stars(c1, 99, 0) == 2 and G.course_stars(c1, 99, 99) == 3, "star rating: finish / pop goal / star goal")
	t.check(G.rank_for(0) == "Rookie" and G.rank_for(600) == "Cloud ace", "ranks from total pops")

	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "LevelsButton") != null and t.find(hub, "Mode_levels") != null, "hub has Sky courses and Level select")
	t.check(t.find(hub, "MissionsCard") != null, "hub shows missions")

	var g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.course.length == c1.length, "level 1 loads its course")
	for k in 20:
		g._spawn_obstacle()
	t.check(g.obstacles.all(func(o): return o.kind == "gate"), "course 1 only has vine gates")
	g.obstacles.clear()
	g._obs_gap = 99999.0
	# Magnet pulls a pickup in
	g._collect({"kind": "magnet"}, Vector2(300, 600))
	t.check(g.magnet > 0.0, "magnet balloon starts the magnet")
	g._tgt_gap = 99999.0
	g.targets.clear()
	g.targets.append({"x": g.px + 200.0, "y": g.py - 150.0, "kind": "star", "r": 24.0, "phase": 0.0})
	var st0: int = g.stars
	await t.until(func():
		g.vy = 0.0
		return g.stars > st0, 1.5)
	t.check(g.stars > st0, "magnet pulls pickups to the balloon")
	# Finish the course
	g.pops = int(g.course.pop_goal)
	g.stars = int(g.course.star_goal)
	g.distance = float(g.course.length) - 0.5
	await t.until(func():
		g.py = 600.0
		g.vy = 0.0
		return g.state == BaseGame.State.OVER, 3.0)
	t.check(g.level_done and Progression.stars(ID, 1) == 3 and Progression.is_unlocked(ID, 2), "crossing the finish clears the course with 3 stars")
	await t.until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await t.leave_game()

	g = await t.start_game(ID, "levels", {"level": 20})
	var kinds := {}
	for k in 40:
		g._spawn_obstacle()
	for o in g.obstacles:
		kinds[o.kind] = true
	t.check(kinds.size() == 3, "course 20 uses all three hazards")
	await t.leave_game()

	# Missions: a run reports stats
	g = await t.start_game(ID, "endless")
	g.distance = 600.0
	var rs: Dictionary = g._run_stats()
	t.check(rs.has("pops") and rs.has("combo") and rs.has("stars_run") and rs.distance == 600, "run stats feed missions")
	await t.leave_game()

	# Difficulty
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "endless")
	await t.wait(0.1)
	var hard_speed: float = g.speed
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "endless")
	await t.wait(0.1)
	t.check(g.speed < hard_speed, "Easy scrolls slower than Hard")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
	g = await t.start_game(ID, "endless")
	await t.wait(0.1)
	t.check(is_equal_approx(g.speed, g.BASE_SPEED * 1.0) or g.speed < g.BASE_SPEED * 1.05, "Normal keeps the original speed")
	await t.leave_game()

	await _rides_and_gadgets(t)


## Holds the balloon at mid-air for `secs` (so it never hits the ceiling or
## ground) while its vertical speed integrates, then returns vy.
func _vy_after(t, g, holding: bool, secs: float) -> float:
	var mid: float = (g.top_y + g.ground_y) * 0.5
	g.py = mid
	g.vy = 0.0
	g.input.holding = holding
	await t.until(func():
		g.py = mid
		return false, secs)
	g.input.holding = false
	return g.vy


func _quiet(g) -> void:
	g.obstacles.clear()
	g.targets.clear()
	g._obs_gap = 99999.0
	g._tgt_gap = 99999.0


func _rides_and_gadgets(t) -> void:
	t.section("Balloon Pop: rides and gadgets")
	var game: GameDescriptor = Games.get_game(ID)
	var slot: Dictionary = game.skin_slot("ride")
	t.check(slot.items.size() == 5 and slot.items[0].id == G.DEFAULT_RIDE and int(slot.items[0].price) == 0, "5 rides; the Classic balloon is free")
	t.check(slot.items.all(func(it): return G.RIDES.has(it.id) and (it.id == G.DEFAULT_RIDE or int(it.price) > 0)), "every ride has traits and the others cost coins")
	var classic: Dictionary = G.ride_stats("ride_classic")
	var glider: Dictionary = G.ride_stats("ride_glider")
	var basket: Dictionary = G.ride_stats("ride_basket")
	var kite: Dictionary = G.ride_stats("ride_kite")
	var rocket: Dictionary = G.ride_stats("ride_rocket")
	t.check(classic.free_hits == 0 and classic.magnet_r == 0.0 and classic.hitbox == 1.0 and classic.gravity == 1.0, "Classic has no traits")
	t.check(glider.gravity < 1.0 and glider.fall_max < 1.0 and basket.free_hits == 1 and kite.magnet_r > 0.0 and rocket.lift > 1.0 and rocket.hitbox > 1.0, "trait table: glider / basket / kite / rocket")
	t.check(G.ride_for_mode("daily", "ride_rocket") == G.DEFAULT_RIDE and G.ride_for_mode("endless", "ride_rocket") == "ride_rocket" and G.ride_for_mode("levels", "nope") == G.DEFAULT_RIDE, "daily forces the Classic balloon")

	# Unlock + equip on the Skins screen
	Economy.spend(Economy.coins)
	var skins = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(skins, "Item_ride_glider") != null and t.find(skins, "Item_ride_rocket") != null, "Skins screen lists the rides")
	t.press(t.find(skins, "Item_ride_glider"))
	await t.wait(0.1)
	t.check(not Economy.owns(ID, "ride_glider"), "a ride can't be bought without coins")
	Economy.add_coins(5000)
	t.press(t.find(t.scene(), "Item_ride_glider"))
	await t.wait(0.3)
	t.press(t.modal_button("Unlock"))
	await t.wait(0.3)
	t.check(Economy.owns(ID, "ride_glider") and Economy.equipped(ID, "ride") == "ride_glider", "buy + equip a ride with coins")
	t.check(Economy.equipped(ID, "balloon", "cherry") == "cherry", "buying a ride leaves the balloon skin alone")

	# Glider: remembered for the next run, falls more slowly
	var g = await t.start_game(ID, "endless")
	t.check(g.ride_id == "ride_glider", "the chosen ride is remembered for the next run")
	_quiet(g)
	var fall_glider: float = await _vy_after(t, g, false, 1.0)
	g.set_ride("ride_classic")
	var fall_classic: float = await _vy_after(t, g, false, 1.0)
	t.check(fall_glider <= g.MAX_VY * 0.55 + 1.0 and fall_classic > fall_glider + 100.0, "paper glider falls slower (%d vs %d px/s)" % [int(fall_glider), int(fall_classic)])

	# Rocket: rises faster, bigger hitbox
	var rise_classic: float = await _vy_after(t, g, true, 0.6)
	g.set_ride("ride_rocket")
	var rise_rocket: float = await _vy_after(t, g, true, 0.6)
	t.check(rise_rocket < rise_classic - 100.0, "rocket pack rises faster (%d vs %d px/s)" % [int(-rise_rocket), int(-rise_classic)])
	var near := {"kind": "pinwheel", "x": g.px, "y": g.py - 80.0, "r": 46.0}
	t.check(g.hit_radius() > g.PLAYER_R and g._collides(near), "rocket's bigger hitbox touches a near pinwheel")
	g.set_ride("ride_classic")
	t.check(not g._collides(near), "the classic balloon slips past the same pinwheel")

	# Kite: built-in pickup pull
	g.set_ride("ride_kite")
	g.magnet = 0.0
	t.check(g.pull_radius() == kite.magnet_r, "kite has an always-on pull radius")
	var mid: float = (g.top_y + g.ground_y) * 0.5
	g.targets.append({"x": g.px + 60.0, "y": mid - 150.0, "kind": "star", "r": 24.0, "phase": 0.0})
	var st0: int = g.stars
	await t.until(func():
		g.py = mid
		g.vy = 0.0
		return g.stars > st0, 1.5)
	t.check(g.stars > st0, "festival kite pulls a nearby star in")
	g.set_ride("ride_classic")
	g.targets.clear()
	g.targets.append({"x": g.px + 60.0, "y": mid - 150.0, "kind": "star", "r": 24.0, "phase": 0.0})
	st0 = g.stars
	await t.until(func():
		g.py = mid
		g.vy = 0.0
		return g.targets.is_empty(), 1.5)
	t.check(g.stars == st0, "the classic balloon has no pull")

	# Basket: one free hit, then the next hit pops it
	g.set_ride("ride_basket")
	_quiet(g)
	t.check(g.free_hits == 1, "hot-air basket starts with one spare hit")
	g.py = mid
	g.vy = 0.0
	g.obstacles.append({"kind": "pinwheel", "x": g.px, "y": g.py, "base_y": g.py, "r": 46.0, "amp": 0.0, "phase": 0.0})
	await t.wait(0.1)
	t.check(g.state == BaseGame.State.PLAYING and g.free_hits == 0 and g.invuln > 0.0 and g.obstacles.is_empty(), "basket absorbs a hazard hit")
	g.invuln = 0.0
	g.free_hits = 1
	g.py = g.ground_y - 10.0
	g.vy = 300.0
	await t.wait(0.05)
	t.check(g.state == BaseGame.State.PLAYING and g.free_hits == 0 and g.vy < 0.0, "basket bounces off the spiky ground once")
	g.invuln = 0.0
	g.obstacles.append({"kind": "pinwheel", "x": g.px, "y": g.py, "base_y": g.py, "r": 46.0, "amp": 0.0, "phase": 0.0})
	await t.until(func(): return g.state == BaseGame.State.OVER, 1.0)
	t.check(g.state == BaseGame.State.OVER, "the second hit pops the basket")
	t.check(not g.use_gadget("dash"), "gadgets can't be used after the run ends")
	await t.until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await t.leave_game()

	# Gadgets
	Economy.equip(ID, "ride", G.DEFAULT_RIDE)
	g = await t.start_game(ID, "endless")
	_quiet(g)
	mid = (g.top_y + g.ground_y) * 0.5
	t.check(g.ride_id == G.DEFAULT_RIDE and g.hud.find_child("Gadget_dash", true, false) != null and g.hud.find_child("Gadget_burst", true, false) != null, "three gadget buttons on the HUD")
	for id in G.GADGETS:
		var ev_ok: bool = InputMap.has_action(G.GADGETS[id].action) and InputMap.action_get_events(G.GADGETS[id].action).any(func(e): return e is InputEventJoypadButton) and InputMap.action_get_events(G.GADGETS[id].action).any(func(e): return e is InputEventKey)
		t.check(ev_ok, "%s has keyboard and gamepad bindings" % id)
	# Dash: faster scroll, smashes hazards, then cools down
	var hold := func():
		g.py = mid
		g.vy = 0.0
		return false
	var d0: float = g.distance
	await t.until(hold, 0.25)
	var normal_rate: float = g.distance - d0
	t.check(g.use_gadget("dash") and g.dash_t > 0.0, "gust dash starts")
	t.check(not g.use_gadget("dash") and not g.gadget_ready("dash"), "dash is on cooldown right after use")
	d0 = g.distance
	g.obstacles.append({"kind": "pinwheel", "x": g.px, "y": mid, "base_y": mid, "r": 46.0, "amp": 0.0, "phase": 0.0})
	await t.until(hold, 0.25)
	var dash_rate: float = g.distance - d0
	t.check(dash_rate > normal_rate * 1.8, "dash scrolls much faster (%.1f vs %.1f m)" % [dash_rate, normal_rate])
	t.check(g.state == BaseGame.State.PLAYING and g.obstacles.is_empty(), "dash smashes through a hazard")
	var cd: float = g.gadget_cd["dash"]
	t.check(cd > 0.0 and cd < float(G.GADGETS.dash.cooldown), "dash cooldown counts down (%.1f s)" % cd)
	g.gadget_cd["dash"] = 0.05
	await t.until(hold, 0.45)
	t.check(g.gadget_ready("dash") and g.dash_t == 0.0, "dash is ready again after its cooldown")
	# Slow time: hazards drift slower, then it wears off
	g.obstacles.append({"kind": "pinwheel", "x": g.view_size.x + 100.0, "y": g.top_y + 50.0, "base_y": g.top_y + 50.0, "r": 46.0, "amp": 0.0, "phase": 0.0})
	var o: Dictionary = g.obstacles[0]
	var x0: float = o.x
	await t.until(hold, 0.25)
	var move_normal: float = x0 - o.x
	var ev := InputEventAction.new()
	ev.action = "balloon_slow"
	ev.pressed = true
	g._unhandled_input(ev)
	t.check(g.slow_t > 0.0 and g.world_scale() == G.SLOW_SCALE, "keyboard/gamepad action triggers slow time")
	x0 = o.x
	await t.until(hold, 0.25)
	var move_slow: float = x0 - o.x
	t.check(move_slow < move_normal * 0.7, "slow time slows the sky (%d vs %d px)" % [int(move_slow), int(move_normal)])
	t.check(not g.use_gadget("slow"), "slow time is on cooldown")
	g.slow_t = 0.01
	await t.wait(0.1)
	t.check(g.world_scale() == 1.0, "slow time wears off")
	g.obstacles.clear()
	# Pop burst: pops everything on screen, limited charges, touch button
	g.targets.clear()
	for k in 3:
		g.targets.append({"x": g.px + 200.0 + k * 120.0, "y": g.top_y + 80.0, "kind": "target", "r": 30.0, "phase": 0.0})
	g.targets.append({"x": g.view_size.x + 400.0, "y": g.top_y + 80.0, "kind": "target", "r": 30.0, "phase": 0.0})
	var p0: int = g.pops
	var btn: Control = g.hud.find_child("Gadget_burst", true, false)
	var at: Vector2 = btn.get_global_rect().get_center()
	t.touch(at, true)
	await t.wait(0.05)
	t.touch(at, false)
	t.check(g.pops == p0 + 3 and g.targets.size() == 1 and g.best_combo >= 3, "pop burst (tapped on screen) pops every balloon on screen with a combo")
	t.check(g.gadget_charges["burst"] == 1 and btn.charges == 1, "pop burst uses a charge (1 left)")
	g.gadget_cd["burst"] = 0.0
	t.check(g.use_gadget("burst") and g.gadget_charges["burst"] == 0, "second burst uses the last charge")
	g.gadget_cd["burst"] = 0.0
	t.check(not g.use_gadget("burst") and not g.gadget_ready("burst"), "no burst left after 2 charges")
	await t.leave_game()

	# Charges refill each run; daily forces the classic ride
	Economy.grant(ID, "ride_rocket")
	Economy.equip(ID, "ride", "ride_rocket")
	g = await t.start_game(ID, "endless")
	t.check(g.ride_id == "ride_rocket" and g.gadget_charges["burst"] == 2 and g.gadget_ready("dash"), "a new run refills gadgets and keeps the equipped ride")
	await t.leave_game()
	g = await t.start_game(ID, "daily")
	t.check(g.ride_id == G.DEFAULT_RIDE and g.hit_radius() == g.PLAYER_R, "daily runs fly the Classic balloon even with the rocket equipped")
	await t.leave_game()
	Economy.equip(ID, "ride", G.DEFAULT_RIDE)
