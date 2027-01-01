extends RefCounted
## Brick Breaker online Versus (games/brick_breaker/online): the same seeded
## wall for both players, the countdown, the paddle, the ball, 2-hit bricks,
## cleared rows sending garbage rows to the other wall, the red line and lost
## balls putting you out, clearing your wall, who wins (first clear by server
## clock / other player out / fewer bricks on time / draw), two bots playing a
## whole versus match against each other, and the screen at 360 px.
## -- --only=online

const SCREEN := "res://games/brick_breaker/online/brick_versus_screen.gd"
const B := preload("res://games/brick_breaker/online/brick_versus_sim.gd")


func _sim(seed_ := 6) -> BrickVersusSim:
	var s := BrickVersusSim.new()
	s.setup(seed_, OnlineKit.roster(2), 0)
	s.me = "p0"
	return s


func run(t) -> void:
	OnlineKit.begin()
	_wall(t)
	_play(t)
	_garbage(t)
	_winner(t)
	_bots(t)
	await _screen(t)
	OnlineKit.finish()


func _wall(t) -> void:
	t.section("Brick versus: the wall")
	var a := _sim(6)
	var b := _sim(6)
	t.check(JSON.stringify(a.rows) == JSON.stringify(b.rows), "same seed = the same wall for both players")
	t.check(a.bricks_left() == B.COLS * B.START_ROWS, "%d bricks to start" % a.bricks_left())
	var twos := 0
	for r in a.rows:
		for hp in r["cells"]:
			if int(hp) == 2:
				twos += 1
	t.check(twos > 0, "%d tougher 2-hit bricks" % twos)
	t.check(JSON.stringify(_sim(7).rows) != JSON.stringify(a.rows), "another seed, another wall")
	t.check(a.depth() < B.DANGER_Y, "the wall starts well above the red line")


func _play(t) -> void:
	t.section("Brick versus: paddle and ball")
	var s := _sim()
	s.race_update(1.0, "80")
	t.check(s.t == 0.0 and s.stuck, "nothing moves but the paddle during the countdown")
	t.check(s.paddle > 50.0, "the paddle follows the finger")
	s.countdown = 0.0
	for i in 60:
		s.race_update(1.0 / 60.0, "50")
	t.check(not s.stuck and s.vel.y < 0.0, "the ball launches upward by itself")
	# brick hits: aim the ball at a known brick
	var h := _sim()
	h.countdown = 0.0
	h.stuck = false
	var hp0 := int(h.rows[5]["cells"][3])
	var br := h.brick_rect(5, 3)
	h.ball = Vector2(br.get_center().x, br.end.y + 4.0)
	h.vel = Vector2(0, -60)
	for i in 30:
		h.race_update(1.0 / 60.0, "")
	t.check(int(h.rows[5]["cells"][3]) == hp0 - 1 and h.score >= 10, "a hit knocks a point off the brick and scores")
	# losing balls
	var l := _sim()
	l.countdown = 0.0
	for k in B.LIVES:
		l.stuck = false
		l.ball = Vector2(5, 158)
		l.vel = Vector2(0, 80)
		l.paddle = 90.0
		for i in 20:
			l.race_update(1.0 / 60.0, "90")
	t.check(l.out and l.lives == 0, "3 balls lost: out")
	# clearing the wall
	var c := _sim()
	c.countdown = 0.0
	for r in c.rows:
		for i in B.COLS:
			r["cells"][i] = 0
	c.race_update(0.02, "50")
	t.check(c.finished_at >= 0.0 and c.progress().ends_with(",1"), "an empty wall: cleared, the progress says so")


func _garbage(t) -> void:
	t.section("Brick versus: garbage rows")
	var s := _sim()
	for i in B.COLS:
		s.rows[5]["cells"][i] = 0
	s.rows[5]["cells"][4] = 1
	s._row_check(5)
	t.check(s.sent == 0, "a row with a brick left sends nothing")
	s.rows[5]["cells"][4] = 0
	s._row_check(5)
	t.check(s.sent == 1 and s.progress().split(",")[1] == "1", "clearing a whole row sends one garbage row")
	var o := _sim()
	var d0 := o.depth()
	o.apply_others({"p1": s.progress()})
	t.check(o.received == 1 and o.depth() == d0 + B.ROW_H and o.rows[0]["garbage"], "the other wall gets a grey row on top and moves down")
	var gaps := 0
	for hp in o.rows[0]["cells"]:
		if int(hp) == 0:
			gaps += 1
	t.check(gaps == 1, "garbage rows have one gap (they can be cleared and sent back)")
	o.apply_others({"p1": s.progress()})
	t.check(o.received == 1, "the same progress twice adds nothing")
	var many := _sim()
	many.apply_others({"p1": "40,20,3,0,40,0,0"})
	t.check(many.out, "enough garbage pushes the wall over the red line: out")


func _winner(t) -> void:
	t.section("Brick versus: who wins")
	var s := _sim()
	t.check(not s.race_over({"p1": "50,0,3,0,30,100,0"}, []), "both playing: not over")
	t.check(s.race_over({"p1": "50,0,0,1,30,100,0"}, []), "the other player out: over")
	t.check(s.race_result({"p1": "50,0,0,1,30,100,0"}, [])["winners"] == ["p0"], "the player still in wins")
	t.check(s.race_result({"p1": "0,4,3,0,30,900,1"}, [["p1", 1000.0]])["winners"] == ["p1"], "the first to clear the wall wins (server clock)")
	s.t = B.LIMIT_S
	t.check(s.race_over({"p1": "70,0,3,0,30,100,0"}, []), "3 minutes: over")
	t.check(s.race_result({"p1": "70,0,3,0,30,100,0"}, [])["winners"] == ["p0"], "time up: fewer bricks left wins (60 vs 70)")
	t.check(s.race_result({"p1": "60,0,3,0,30,0,0"}, [])["winners"].is_empty(), "same bricks and score: a draw")
	t.check(B.parse("junk")["left"] == 999 and B.parse("-5,9999,9,1,999,-3,1")["lives"] == B.LIVES, "progress strings are checked and clamped")


func _bots(t) -> void:
	t.section("Brick versus: two bots play a whole match")
	var a := _sim(11)
	var b := _sim(11)
	b.me = "p1"
	var steps := 0
	while not a.race_over({"p1": b.progress()}, []) and not b.race_over({"p0": a.progress()}, []) and steps < 60 * 200:
		a.race_update(1.0 / 60.0, a.bot_input("p0"))
		b.race_update(1.0 / 60.0, b.bot_input("p1"))
		a.apply_others({"p1": b.progress()})
		b.apply_others({"p0": a.progress()})
		steps += 1
	var r := a.race_result({"p1": b.progress()}, [])
	t.check(steps < 60 * 190, "the match ends (%s, %.0f s): %d vs %d bricks left, garbage sent %d / %d" % [r["reason"], steps / 60.0, a.bricks_left(), b.bricks_left(), a.sent, b.sent])
	t.check(a.sent + b.sent > 0 and a.received == b.sent and b.received == a.sent, "garbage went both ways and every row arrived")


func _screen(t) -> void:
	t.section("Brick versus: the screen")
	var win: Vector2i = t.get_window().size
	t.get_window().size = Vector2i(360, 780)
	await t.wait(0.2)
	var scr = await t.goto_and_wait(SCREEN, {"game_id": "brick_breaker", "preview": true, "bots": 1, "seed": 9})
	scr.sim.countdown = 0.0
	scr.bot_sims["bot1"].countdown = 0.0
	await t.wait(1.5)
	t.check(not scr.sim.stuck and scr.sim.others.has("bot1"), "the ball is in play; the other wall shows in the corner")
	scr.pad.press_dir(2)
	await t.wait(0.3)
	scr.pad.release_dir()
	t.check(scr.target > 50.0, "holding right moves the paddle target")
	scr.bot_sims["bot1"].sent = 2
	await t.wait(0.3)
	t.check(scr.sim.received == 2, "garbage from the other player lands on my wall")
	t.check_buttons_wired(scr, "brick versus")
	OnlineKit.check_fit(t, scr, "brick versus")
	await OnlineKit.shot(t, "online_brick_versus_360")
	for r in scr.sim.rows:
		for i in B.COLS:
			r["cells"][i] = 0
	await t.wait(0.4)
	t.check(scr.ended and scr.result["winners"] == ["me"], "clearing my wall first wins")
	Router.close_all_modals()
	t.get_window().size = win
	await t.goto_and_wait(Router.MAIN_MENU)
