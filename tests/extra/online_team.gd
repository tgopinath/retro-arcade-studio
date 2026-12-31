extends RefCounted
## Block Master "Team goals" (crews, framework/online): lines cleared in
## Classic, Time challenge and the Weekly Cup count toward my team's weekly
## goal (puzzles don't), the game-over card says so, no team means nothing is
## counted, points are kept on the phone until the rules-sized steps are
## sent, and the team screen shows the goal, members, cheers, the team board
## and Leave at 360 px. -- --only=online

const GAME := "block_master"


func run(t) -> void:
	OnlineKit.begin()
	t.section("Team goals: lines count for the team")
	Online.state["crews"][GAME] = "TEAMAB"
	var g = await t.start_game(GAME, "classic")
	g.lines = 12
	g.end_game({"title": "Topped out!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(Online.crew_mine(GAME) == 12, "a Classic game with 12 lines adds 12 to my team week")
	var m = Router.top_modal()
	t.check(m is GameOverModal and str(m.result.lines).contains("+12 lines"), "the game-over card shows the lines added to the team goal")
	await t.leave_game()
	var p = await t.start_game(GAME, "levels", {"level": 1})
	p.lines = 5
	p.end_game({"title": "Out of blocks!"})
	await t.wait(0.3)
	t.check(Online.crew_mine(GAME) == 12, "puzzle lines don't count for the team")
	await t.leave_game()
	Online.state["crews"].erase(GAME)
	var n = await t.start_game(GAME, "time")
	n.lines = 9
	n.end_game({"title": "Time up!"})
	await t.wait(0.3)
	t.check(int(Online.state["crew_q"][GAME]["p"]) == 12, "without a team nothing is counted")
	await t.leave_game()

	t.section("Team goals: the team screen")
	var win: Vector2i = t.get_window().size
	t.get_window().size = Vector2i(360, 780)
	await t.wait(0.2)
	var none = await t.goto_and_wait(Online.CREW, {"game_id": GAME})
	await t.wait(0.3)
	t.press(t.find(none, "CrewCreate"))
	await t.wait(0.3)
	t.check(t.find(none, "CrewStatus").text == "You're offline", "offline: starting a team says so")
	Online.state["crews"][GAME] = "TEAMAB"
	var mine = await t.goto_and_wait(Online.CREW, {"game_id": GAME})
	await t.wait(0.4)
	t.check(t.find(mine, "GoalBar") != null and t.find(mine, "Members") != null and t.find(mine, "CrewBoard") != null, "my team: weekly goal bar, members, team board")
	t.check(t.find(mine, "CrewEmotes") != null and t.find(mine, "CrewShare") != null and t.find(mine, "CrewLeave") != null, "cheers (fixed faces), share code, leave")
	t.check_buttons_wired(mine, "team screen")
	OnlineKit.check_fit(t, mine, "team screen")
	await OnlineKit.shot(t, "online_block_team_360")
	Online.state["crews"].erase(GAME)
	t.get_window().size = win
	await t.goto_and_wait(Router.MAIN_MENU)
	OnlineKit.finish()
