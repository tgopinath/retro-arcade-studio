extends RefCounted
## Balloon Pop: numbered sky courses, missions, magnet, difficulty, ranks.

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
