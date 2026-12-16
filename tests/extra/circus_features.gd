extends RefCounted
## Circus Jump additions: practice mode, power-ups, missions, difficulty, checkpoints.

const ID := "circus_jump"


func run(t) -> void:
	t.section("Circus Jump: practice, power-ups, missions, difficulty")
	SaveManager.section("difficulty").erase(ID)
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_practice") != null, "hub offers Practice")
	t.check(Missions.active(ID).size() == 3, "three circus missions active")

	# Practice: no lives lost, no high score, act stepping limited to reached levels
	Progression.complete(ID, 1, 1, 40)
	Progression.complete(ID, 2, 1, 40)
	var g = await t.start_game(ID, "practice")
	t.check(g.practice and not g.record_score, "practice runs are not recorded")
	t.check(g.level == Progression.unlocked(ID), "practice starts at the furthest level reached")
	t.check(t.find(g.hud.root, "Practice_next") != null and t.find(g.hud.root, "Practice_slow") != null, "practice buttons shown")
	var lv: int = g.level
	g._practice_button("next")
	t.check(g.level == lv, "practice can't skip past unlocked levels")
	g._practice_button("prev")
	t.check(g.level == lv - 1 and g.act == (lv - 2) % 5, "practice can step back to an earlier act")
	var l0: int = g.lives
	g._fail("Test")
	await t.wait(0.8)
	t.check(g.lives == l0 and g.state == BaseGame.State.PLAYING, "a slip in practice costs no life")
	g._practice_button("slow")
	var x0: float = g.px
	await t.wait(0.5)
	var slow_d: float = g.px - x0
	g._practice_button("slow")
	x0 = g.px
	await t.wait(0.5)
	t.check(g.practice_slow == false and slow_d < g.px - x0, "practice slow motion slows the run")
	await t.leave_game()

	# Power-ups are deterministic and placed on the path
	g = await t.start_game(ID, "levels", {"level": 3})
	var p1: Array = g.powerups.map(func(p): return [p.pos, p.kind])
	g._build_act()
	var p2: Array = g.powerups.map(func(p): return [p.pos, p.kind])
	t.check(p1.size() >= 1 and str(p1) == str(p2), "levels get the same power-ups every time (%d)" % p1.size())
	var pk: Dictionary = g.powerups[0]
	g.run_speed = 0.0
	g.px = pk.pos.x
	g.py = pk.pos.y + 40.0
	g.on_surface = -1
	g.vy = 0.0
	await t.until(func(): return g.run_powerups > 0, 1.0)
	t.check(g.run_powerups == 1 and g.powerups.size() == p1.size() - 1, "touching a power-up collects it")
	await t.leave_game()

	g = await t.start_game(ID, "test", {"act": 2})
	t.check(g.powerups.is_empty(), "test layouts stay power-up free (autopilot unchanged)")
	g.activate("spring")
	g.run_speed = 0.0
	g.on_surface = 0
	g.jump(g.JUMP_V)
	t.check(is_equal_approx(g.vy, g.JUMP_V * g.SPRING_MULT), "spring shoes jump higher")
	g.activate("net")
	var l1: int = g.lives
	g._fail("Test")
	await t.wait(0.8)
	t.check(g.lives == l1 and not g.net, "safety net saves one slip, then is used up")
	g.activate("magnet")
	var far := Vector2(g.px + 300, g.py - 40)
	g.stars.append(far)
	await t.wait(0.2)
	# The star either moved toward the performer or was already collected
	# (then it's gone from the list; other stars may remain, so don't use back()).
	t.check(not g.stars.has(far), "star magnet pulls stars in")
	g.activate("slow")
	t.check(g.slow_left > 0.0, "slow-time power-up active")
	# Checkpoint respawn keeps progress and clears nearby hazards
	var hoop_x: float = g.hazards.filter(func(h): return h.kind == "hoop")[1].x
	g.checkpoint_x = hoop_x + 50.0
	g.respawn()
	t.check(is_equal_approx(g.px, hoop_x + 50.0), "respawn puts the performer at the checkpoint")
	t.check(g.hazards.all(func(h): return h.x >= g.px or h.get("scored", false)), "hoops behind the checkpoint aren't scored again")
	await t.leave_game()

	# Missions report from run stats
	var rs: Dictionary = {"stars": 3, "acts": 0, "perfect": 3, "powerups": 2}
	var before := Economy.coins
	var done := Missions.report_run(ID, rs)
	t.check(done.size() >= 1 and Economy.coins > before, "circus missions complete from run stats (%d)" % done.size())

	# Difficulty
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "levels", {"level": 1})
	var hard_speed: float = g.run_speed
	t.check(g.max_lives == 2 and g.lives == 2 and g.mode_key() == "levels@hard", "Hard: 2 lives, own score table")
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.max_lives == 5 and g.run_speed < hard_speed, "Easy: 5 lives and a slower run")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
	g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.max_lives == 3 and is_equal_approx(g.run_speed, 300.0), "Normal unchanged")
	await t.leave_game()
