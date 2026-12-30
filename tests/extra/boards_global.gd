extends RefCounted
## Global online leaderboards (framework/services/global_boards.gd) with a fake
## JS bridge: which runs post to which board, caps, offline fallback and queue,
## the platform note outside the web build, fair dailies, and the screens.
## Run alone with: -- --only=boards


## Stands in for window.raBoards in the web page.
class FakeBridge:
	extends RefCounted
	var up := true            # page has the SDK
	var online := true        # SDK reaches Firestore
	var hold := false         # never answer (timeout test)
	var calls: Array = []
	var entries: Array = []
	var me = null

	func available() -> bool:
		return up

	func request(op: String, args: Dictionary, done: Callable) -> void:
		calls.append({"op": op, "args": args.duplicate()})
		if hold:
			return
		if not online:
			done.call({"ok": false, "online": false, "reason": "offline"})
		elif op == "submit":
			done.call({"ok": true, "online": true, "best": true, "improved": ["all"]})
		else:
			done.call({"online": true, "board": args.board, "period": args.get("period", "all"), "entries": entries, "me": me, "note": null})

	func submits() -> Array:
		return calls.filter(func(c): return c.op == "submit")


func _bfr(g: String, m: String, d := "normal", rec := true) -> String:
	return GlobalBoards.board_for_run(g, m, d, rec)


func run(t) -> void:
	var real = GlobalBoards.bridge
	var fake := FakeBridge.new()
	GlobalBoards.bridge = fake
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()
	GlobalBoards.web = false
	Settings.set_value("game_speed", 1.0)
	for g in ["snake_evolution", "circus_jump", "bomb_maze", "retro_highway", "tank_battle"]:
		Difficulty.set_for(g, "normal")

	t.section("Global boards: board table")
	var games := {}
	for id in GlobalBoards.BOARDS:
		var b: Dictionary = GlobalBoards.BOARDS[id]
		var gd: GameDescriptor = Games.get_game(b.game)
		games[b.game] = true
		t.check(id.begins_with("ra-") and id.length() <= 40, "%s: ra- id" % id)
		t.check(gd != null and not gd.mode(b.mode).is_empty(), "%s: real game and mode (%s %s)" % [id, b.game, b.mode])
		if gd:
			var m := gd.mode(b.mode)
			t.check(int(m.get("players", 1)) < 2 and not m.get("practice", false), "%s: not a practice or two-player mode" % id)
		t.check(int(b.max) > 1 and not b.periods.is_empty(), "%s: has a cap and periods" % id)
		t.check(b.mode != "daily" or b.periods == ["day"], "%s: daily boards keep today only" % id)
		t.check(not (b.game == "circus_jump" and b.mode in ["levels", "time"]), "%s: no Circus mode with camp perks" % id)
	t.check(games.size() == 10, "boards for all ten games (got %d)" % games.size())
	t.check(GlobalBoards.boards_for("sandbox").is_empty(), "Pop Lab has no online board")

	t.section("Global boards: which runs may post")
	var bfr := Callable(self, "_bfr")
	t.check(bfr.call("snake_evolution", "classic") == "ra-snake-classic", "Snake Classic on Normal -> ra-snake-classic")
	t.check(bfr.call("snake_evolution", "classic", "easy") == "", "Easy runs are not posted")
	t.check(bfr.call("snake_evolution", "classic", "hard") == "", "Hard runs are not posted")
	t.check(bfr.call("snake_evolution", "endless") == "", "modes without a board are not posted")
	t.check(bfr.call("snake_evolution", "versus", "normal", false) == "", "two-player matches are not posted")
	t.check(bfr.call("brick_breaker", "editor", "normal", false) == "", "editor runs are not posted")
	t.check(bfr.call("circus_jump", "levels") == "" and bfr.call("circus_jump", "time") == "", "Circus modes with camp perks are not posted")
	t.check(bfr.call("circus_jump", "race", "normal", false) == "" and bfr.call("circus_jump", "practice", "normal", false) == "", "ghost races and practice are not posted")
	t.check(bfr.call("circus_jump", "daily") == "ra-circus-daily", "Circus Daily -> ra-circus-daily")
	t.check(bfr.call("bomb_maze", "battle") == "ra-bomb-battle" and bfr.call("bomb_maze", "endless") == "", "Bomb Battle posts, Endless (upgrades) doesn't")
	t.check(bfr.call("retro_highway", "endless") == "" and bfr.call("retro_highway", "daily") == "ra-highway-daily", "Highway: only the stock-car Daily")
	t.check(bfr.call("block_master", "levels") == "", "puzzle levels are not posted")
	Settings.set_value("game_speed", 0.85)
	t.check(bfr.call("snake_evolution", "classic") == "", "Assist slow-down runs are not posted")
	Settings.set_value("game_speed", 1.0)

	t.section("Global boards: caps")
	fake.calls.clear()
	t.check(not GlobalBoards.submit("ra-circus-daily", 0).posted, "a zero is not posted")
	t.check(GlobalBoards.submit("ra-circus-daily", 10001).reason == "out-of-range", "over the cap is not posted")
	t.check(GlobalBoards.submit("ra-made-up", 10).reason == "unknown-board", "unknown boards are refused")
	t.check(fake.calls.is_empty(), "nothing reached the bridge")
	t.check(GlobalBoards.submit("ra-circus-daily", 10000, Daily.today()).posted, "a score at the cap is posted")
	t.check(fake.submits().size() == 1 and int(fake.submits()[0].args.value) == 10000, "bridge got the capped value")

	t.section("Global boards: a finished run posts")
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()
	fake.calls.clear()
	var g = await t.start_game("snake_evolution", "classic")
	g.score = 340
	g.end_game()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var subs := fake.submits()
	t.check(subs.size() == 1 and subs[0].args.board == "ra-snake-classic" and int(subs[0].args.value) == 340 and not subs[0].args.has("date"),
		"Snake Classic posted 340 to ra-snake-classic (%s)" % str(subs))
	var m = Router.top_modal()
	t.check(m.result.get("board", "") == "ra-snake-classic", "result card knows the board")
	t.check(t.find(m, "Leaderboard") != null, "game-over card has a Leaderboard button")
	var st: Label = t.find(m, "BoardStatus")
	t.check(st != null and st.text == "New online best!", "game-over card says it went up (%s)" % (st.text if st else "none"))
	t.check(GlobalBoards.local_best("ra-snake-classic", "all") == 340 and GlobalBoards.local_best("ra-snake-classic", "day") == 340, "local bests kept per period")
	await t.shot("boards_gameover")
	t.press(t.find(m, "Leaderboard"))
	await t.until(func(): return Router.current_path == LeaderboardScreen.PATH and not Router._busy, 4.0)
	await t.wait(0.4)
	t.check(Router.current_path == LeaderboardScreen.PATH and t.scene().board == "ra-snake-classic", "Leaderboard button opens that board")
	await t.goto_and_wait(Router.MAIN_MENU)

	fake.calls.clear()
	Difficulty.set_for("snake_evolution", "easy")
	g = await t.start_game("snake_evolution", "classic")
	g.score = 900
	g.end_game()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(fake.submits().is_empty(), "an Easy run is not posted")
	t.check(Router.top_modal().result.get("board", "") == "" and t.find(Router.top_modal(), "Leaderboard") == null, "no board button after an Easy run")
	await t.leave_game()
	Difficulty.set_for("snake_evolution", "normal")

	fake.calls.clear()
	g = await t.start_game("circus_jump", "daily", {"seed": Daily.challenge("circus_jump").seed})
	g.score = 720
	g.end_game()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	subs = fake.submits()
	t.check(subs.size() == 1 and subs[0].args.board == "ra-circus-daily" and subs[0].args.get("date", "") == Daily.today(),
		"Circus Daily posts to ra-circus-daily with today's date (%s)" % str(subs))
	await t.leave_game()

	fake.calls.clear()
	g = await t.start_game("circus_jump", "time")
	g.score = 3000
	g.end_game()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(fake.submits().is_empty(), "Grand show (camp perks) is not posted")
	await t.leave_game()

	t.section("Global boards: fair dailies")
	Economy.add_coins(20000, "test")
	for u in ["handling", "magnet", "armor"]:
		Economy.buy_upgrade("retro_highway", u, 0)
	g = await t.start_game("retro_highway", "daily", {"seed": 11})
	t.check(g._vehicle.id == Games.get_game("retro_highway").skin_slot("vehicle").items[0].id and g._handling == 0 and g._magnet == 0,
		"Highway Daily drives the stock car with no upgrades")
	await t.leave_game()
	g = await t.start_game("retro_highway", "endless")
	t.check(g._handling == 1, "other Highway modes keep upgrades")
	await t.leave_game()
	for u in ["armor", "reload", "engine", "power"]:
		Economy.buy_upgrade("tank_battle", u, 0)
	g = await t.start_game("tank_battle", "daily", {"seed": 7})
	t.check(g._armor == 0 and g._reload_lv == 0 and g._engine == 0 and g._power_lv == 0, "Tank Daily ignores upgrades")
	await t.leave_game()
	for u in ["bombs", "range", "boots"]:
		Economy.buy_upgrade("bomb_maze", u, 0)
	g = await t.start_game("bomb_maze", "daily", {"seed": 7})
	t.check(g.max_bombs == 1 and g.blast == 2 and g.speed_bonus == 0.0, "Bomb Daily ignores upgrades")
	await t.leave_game()
	g = await t.start_game("bomb_maze", "levels", {"level": 1})
	t.check(g.max_bombs == 2, "Bomb levels keep upgrades")
	await t.leave_game()

	t.section("Global boards: offline")
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()
	fake.online = false
	fake.calls.clear()
	var r := GlobalBoards.submit("ra-gold-time", 4200)
	t.check(r.posted and GlobalBoards.pending().size() == 1, "an offline post is queued")
	GlobalBoards.submit("ra-gold-time", 3000)
	t.check(GlobalBoards.pending().size() == 1 and int(GlobalBoards.pending()[0].v) == 4200, "the queue keeps the best per board")
	var got := [{}]
	GlobalBoards.top("ra-gold-time", "week", func(x): got[0] = x)
	t.check(not got[0].online and int(got[0].local) == 4200 and str(got[0].note).contains("offline"), "offline board shows the device best and a note")
	fake.online = true
	fake.calls.clear()
	GlobalBoards.top("ra-gold-time", "all", func(x): got[0] = x)
	t.check(got[0].online and GlobalBoards.pending().is_empty(), "back online: the queue is sent")
	t.check(fake.submits().size() == 1 and int(fake.submits()[0].args.value) == 4200, "queued best reached the board")
	fake.hold = true
	GlobalBoards.timeout = 0.3
	got[0] = {}
	GlobalBoards.top("ra-gold-time", "all", func(x): got[0] = x)
	await t.until(func(): return not got[0].is_empty(), 2.0)
	t.check(not got[0].is_empty() and not got[0].online, "a request that never answers falls back after the timeout")
	fake.hold = false
	GlobalBoards.timeout = GlobalBoards.TIMEOUT
	fake.up = false
	GlobalBoards.web = true
	fake.calls.clear()
	r = GlobalBoards.submit("ra-gold-time", 4800)
	t.check(not r.posted and r.reason == "no-sdk" and GlobalBoards.pending().size() == 1, "web build whose SDK failed to load: kept and queued")
	GlobalBoards.top("ra-gold-time", "all", func(x): got[0] = x)
	t.check(not got[0].online and not got[0].get("platform", true) and str(got[0].note).contains("offline"), "web build whose SDK failed: offline note, not 'web version'")
	GlobalBoards.web = false
	GlobalBoards.pending().clear()
	fake.calls.clear()
	r = GlobalBoards.submit("ra-gold-time", 5000)
	t.check(not r.posted and r.reason == "offline-platform" and fake.calls.is_empty(), "no SDK (Android/desktop): kept locally, nothing sent")
	GlobalBoards.top("ra-gold-time", "all", func(x): got[0] = x)
	t.check(got[0].get("platform", false) and int(got[0].local) == 5000 and str(got[0].note).contains("web version"), "no SDK: board says online boards are on the web version")
	fake.up = true

	t.section("Global boards: screens")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": "snake_evolution"})
	t.check(t.find(hub, "Hub_Leaderboards") != null, "hub has a Leaderboards tile")
	t.check_buttons_wired(hub, "snake hub with leaderboards")
	hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": "sandbox"})
	t.check(t.find(hub, "Hub_Leaderboards") == null, "no tile for a game without boards")
	fake.entries = [
		{"rank": 1, "uid": "a", "name": "Player 7QX2", "value": 12840, "mine": false},
		{"rank": 2, "uid": "b", "name": "Meena with a really quite long name", "value": 9100, "mine": false},
		{"rank": 3, "uid": "me", "name": "Player ME01", "value": 7400, "mine": true},
		{"rank": 4, "uid": "c", "name": "Player 0K3B", "value": 2210, "mine": false},
	]
	fake.me = {"rank": 3, "value": 7400}
	var sizes := [Vector2i(360, 640), Vector2i(768, 1024)]
	var win: Vector2i = t.get_window().size
	for sz in sizes:
		if t._screens:
			t.get_window().size = sz
			await t.wait(1.0)
		var lb = await t.goto_and_wait(LeaderboardScreen.PATH, {"game_id": "snake_evolution"})
		await t.until(func(): return t.find(lb, "MineRow") != null, 2.0)
		t.check(t.find(lb, "Board_ra-snake-classic") != null and t.find(lb, "Board_ra-snake-time") != null, "board tabs for both Snake boards")
		t.check(t.find(lb, "Period_day") != null and t.find(lb, "Period_week") != null and t.find(lb, "Period_all") != null, "Today / This week / All time")
		t.check(t.find(lb, "MyRank") != null and t.find(lb, "MineRow") != null, "own rank shown and own row highlighted")
		t.check_buttons_wired(lb, "leaderboard %dx%d" % [sz.x, sz.y])
		var vw: float = lb.get_viewport_rect().size.x
		var wide_ok := true
		for c in lb.find_children("*", "Control", true, false):
			if c.is_visible_in_tree() and c.get_global_rect().end.x > vw + 1.0:
				wide_ok = false
		t.check(wide_ok, "nothing runs off the screen at %dx%d" % [sz.x, sz.y])
		await t.wait(0.6)
		await t.shot("boards_online_%dx%d" % [sz.x, sz.y])
		t.press(t.find(lb, "Period_all"))
		await t.wait(0.1)
		t.check(lb.period == "all" and fake.calls.back().args.period == "all", "period tab asks for that period")
		fake.up = false
		t.press(t.find(lb, "Board_ra-snake-time"))
		await t.wait(0.1)
		t.check(t.find(lb, "OfflineCard") != null, "no SDK: offline card instead of rows")
		await t.shot("boards_platform_%dx%d" % [sz.x, sz.y])
		fake.up = true
	if t._screens:
		t.get_window().size = win
		await t.wait(0.3)
	var lbd = await t.goto_and_wait(LeaderboardScreen.PATH, {"game_id": "circus_jump"})
	await t.wait(0.1)
	t.check(lbd.board == "ra-circus-daily" and not t.find(lbd, "PeriodTabs").visible and not t.find(lbd, "BoardTabs").visible, "a single daily board shows no tabs")
	t.check(fake.calls.back().args.get("date", "") == Daily.today(), "daily board asks for today's date")
	fake.entries = []
	fake.me = null
	lbd.show_result({"online": true, "period": "day", "entries": [], "me": null})
	t.check(lbd._list.get_child_count() == 1, "empty board shows one friendly card")
	t.check(LeaderboardScreen.group(1234567) == "1,234,567" and LeaderboardScreen.group(12) == "12", "scores are grouped by thousands")

	t.section("Global boards: web page")
	var cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	t.check(cfg.contains("window.raBoards") and cfg.contains("https://games.baniantreee.com/sdk/baniantree.js"), "Web export loads the SDK and the shim")
	t.check(GlobalBoards.JsBridge.new().available() == OS.has_feature("web"), "the real bridge is off outside the web build")

	await t.goto_and_wait(Router.MAIN_MENU)
	var ups: Dictionary = SaveManager.section("economy").get("upgrades", {})
	for k in ups.keys():
		if str(k).begins_with("retro_highway:") or str(k).begins_with("tank_battle:") or str(k).begins_with("bomb_maze:"):
			ups.erase(k)
	GlobalBoards.bridge = real
	GlobalBoards.web = OS.has_feature("web")
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()
