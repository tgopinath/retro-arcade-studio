extends RefCounted
## Framework features added for the feature-gap pass: difficulty modes,
## seasonal events, gamepad/keyboard input map, two-player swipe zones.


func run(t) -> void:
	t.section("Framework: difficulty modes")
	SaveManager.section("difficulty").clear()
	t.check(Difficulty.get_for("snake_evolution") == "normal", "difficulty defaults to Normal (old saves unchanged)")
	Difficulty.set_for("snake_evolution", "hard")
	t.check(Difficulty.get_for("snake_evolution") == "hard", "difficulty is remembered per game")
	Difficulty.set_for("snake_evolution", "bogus")
	t.check(Difficulty.get_for("snake_evolution") == "hard", "unknown difficulty ignored")
	t.check(Difficulty.get_for("block_master") == "normal", "other games keep Normal")
	t.check(Difficulty.score_key("classic", "normal") == "classic", "Normal keeps the old score table key")
	t.check(Difficulty.score_key("classic", "hard") == "classic@hard", "Hard has its own score table")
	t.check(Difficulty.pick("easy", 1, 2, 3) == 1 and Difficulty.pick("hard", 1, 2, 3) == 3 and Difficulty.pick("x", 1, 2, 3) == 2, "pick by difficulty")

	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": "snake_evolution"})
	t.check(t.find(hub, "DifficultyRow") != null, "hub shows the difficulty selector")
	t.press(t.find(hub, "Difficulty_easy"))
	t.check(Difficulty.get_for("snake_evolution") == "easy", "tapping Easy stores it")
	t.check(t.find(hub, "EventCard") != null, "hub shows the seasonal event card")
	var g = await t.start_game("snake_evolution", "classic")
	t.check(g.difficulty == "easy" and g.mode_key() == "classic@easy", "a run picks up the stored difficulty")
	await t.leave_game()
	g = await t.start_game("snake_evolution", "daily", {"seed": 5})
	t.check(g.difficulty == "normal", "daily always plays on Normal")
	await t.leave_game()
	Difficulty.set_for("snake_evolution", "normal")
	var hs = await t.goto_and_wait("res://framework/ui/screens/high_scores_screen.gd", {"game_id": "snake_evolution"})
	t.check(t.find(hs, "DiffTab_hard") != null, "high scores can be viewed per difficulty")
	t.press(t.find(hs, "DiffTab_hard"))
	t.check(hs._diff == "hard", "difficulty tab switches the table")

	t.section("Framework: seasonal events")
	Seasons.date_override = "2026-12-15"
	var e := Seasons.current()
	t.check(e.get("id", "") == "winter" and e.key == "winter-2026", "Winter Festival runs in December")
	t.check(int(e.days_left) == 32, "days left counts to 15 Jan (got %d)" % int(e.get("days_left", -1)))
	t.check(Seasons.current("2027-01-10").get("key", "") == "winter-2026", "January keeps the event key of the year it began")
	t.check(Seasons.current("2027-02-10").is_empty(), "no event in February")
	t.check(Seasons.next_event("2027-02-10").get("title", "") == "Spring Bloom", "next event is announced")
	t.check(Seasons.current("2027-04-01").get("id", "") == "spring" and Seasons.current("2027-07-01").get("id", "") == "summer" \
		and Seasons.current("2027-11-01").get("id", "") == "lights", "four events across the year")
	SaveManager.section("seasons").clear()
	var goals := Seasons.goals("snake_evolution")
	t.check(goals.size() == 3 and goals[0] < goals[1] and goals[1] < goals[2], "three rising tiers")
	var c0 := Economy.coins
	var r := Seasons.report("snake_evolution", goals[0])
	t.check(r.paid.size() == 1 and Economy.coins == c0 + Seasons.TIER_COINS[0], "reaching tier 1 pays coins")
	r = Seasons.report("snake_evolution", goals[2])
	t.check(r.paid.size() == 2 and Seasons.progress("snake_evolution").badge, "top tier pays and earns the badge")
	t.check(Seasons.report("snake_evolution", 999999).paid.is_empty(), "tiers pay only once")
	t.check(Seasons.badge_count() == 1, "badge counted")
	Seasons.date_override = "2027-02-10"
	t.check(Seasons.report("snake_evolution", 100).is_empty(), "no points between events")
	Seasons.date_override = "2026-12-15"
	SaveManager.section("seasons").clear()
	g = await t.start_game("snake_evolution", "classic")
	g.score = 40
	g.end_game()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var lines: Array = Router.top_modal().result.lines
	t.check(lines.any(func(l): return str(l[0]).begins_with("Winter Festival")), "game over shows event points")
	t.check(Seasons.progress("snake_evolution").pts == 40, "run score added to the event")
	await t.leave_game()
	Seasons.date_override = ""

	t.section("Framework: controllers and two-player input")
	for a in ["game_up", "game_action", "game_pause", "p1_up", "p1_action", "p2_left", "p2_action"]:
		t.check(InputMap.has_action(a), "input action " + a)
	var has_pad := func(action: String, device: int) -> bool:
		for ev in InputMap.action_get_events(action):
			if (ev is InputEventJoypadButton or ev is InputEventJoypadMotion) and ev.device == device:
				return true
		return false
	t.check(has_pad.call("game_left", -1), "any gamepad steers the shared actions")
	t.check(has_pad.call("p1_up", 0) and has_pad.call("p2_up", 1), "gamepad 1 drives P1, gamepad 2 drives P2")
	t.check(has_pad.call("game_pause", -1), "Start pauses")
	g = await t.start_game("snake_evolution", "classic")
	var ev := InputEventAction.new()
	ev.action = "game_pause"
	ev.pressed = true
	Input.parse_input_event(ev)
	await t.until(func(): return g.state == BaseGame.State.PAUSED, 2.0)
	t.check(g.state == BaseGame.State.PAUSED, "pause action pauses a run")
	g.resume_game()
	await t.leave_game()
	var z = TouchControls.SwipeZone.new()
	z.position = Vector2(0, 0)
	z.size = Vector2(300, 300)
	t.add_child(z)
	var got := [Vector2i.ZERO]
	z.swiped.connect(func(d): got[0] = d)
	var down := InputEventScreenTouch.new()
	down.index = 3
	down.position = Vector2(100, 100)
	down.pressed = true
	z._input(down)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = Vector2(160, 104)
	z._input(drag)
	t.check(got[0] == Vector2i.RIGHT, "swipe zone reads its own finger")
	var other := InputEventScreenTouch.new()
	other.index = 4
	other.position = Vector2(500, 100)
	other.pressed = true
	z._input(other)
	t.check(z._index == 3, "touches outside the zone are ignored")
	z.queue_free()
