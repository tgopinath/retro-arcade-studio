extends RefCounted
## Retro Highway online 1v1 race (games/retro_highway/online): the seeded road
## (same for both drivers, always passable), countdown, speed, lane changes,
## crashes that slow you down (never out), nitro strips, the finish, progress
## strings, who wins (server finish order / distance / crashes / draw), ghost
## cars gliding between updates, a whole bot race, the race screen at 360 px,
## and every online string translated in all 19 languages. -- --only=online

const SCREEN := "res://games/retro_highway/online/highway_duel_screen.gd"
const D := preload("res://games/retro_highway/online/highway_duel_sim.gd")


func _sim(seed_ := 3) -> HighwayDuelSim:
	var s := HighwayDuelSim.new()
	s.setup(seed_, OnlineKit.roster(2), 0)
	s.me = "p0"
	return s


func run(t) -> void:
	OnlineKit.begin()
	_road(t)
	_driving(t)
	_winner(t)
	_bot_race(t)
	_strings(t)
	await _screen(t)
	OnlineKit.finish()


func _road(t) -> void:
	t.section("Highway race: the road")
	var a := _sim(3)
	var b := _sim(3)
	var same := true
	var passable := true
	var cars := 0
	for k in 70:
		if a.row_cars(k) != b.row_cars(k) or a.row_nitro(k) != b.row_nitro(k):
			same = false
		if a.row_cars(k).size() >= D.LANES:
			passable = false
		cars += a.row_cars(k).size()
	t.check(same, "same seed = the same cars and nitro strips for both drivers")
	t.check(passable, "every row of traffic leaves at least one lane free")
	t.check(cars > 70, "%d cars on the 2,000 m road" % cars)
	t.check(a.row_cars(0).is_empty() and a.row_cars(3).is_empty(), "a clear start")
	var c := _sim(4)
	var diff := false
	for k in 70:
		if c.row_cars(k) != a.row_cars(k):
			diff = true
	t.check(diff, "another room seed = another road")


func _driving(t) -> void:
	t.section("Highway race: driving")
	var s := _sim()
	s.race_update(1.0, "0")
	t.check(s.dist == 0.0 and s.countdown > 0.0, "nobody moves during the 3-2-1 countdown")
	s.race_update(2.1, "0")
	for i in 120:
		s.race_update(1.0 / 60.0, "0")
	t.check(s.speed > 20.0 and s.dist > 10.0, "then the car speeds up (%.0f m/s)" % s.speed)
	var l0 := s.lane
	s.race_update(0.016, "2")
	s.race_update(0.016, "2")
	t.check(s.lane == l0 + 1, "a right press moves one lane (holding doesn't keep sliding)")
	s.race_update(0.016, "0")
	s.race_update(0.016, "4")
	t.check(s.lane == l0, "a left press moves back")
	for i in 10:
		s.race_update(0.016, "0")
		s.race_update(0.016, "4")
	t.check(s.lane == 0, "the road edge stops the car")
	# crash: put the car right before a row with a car in its lane
	var c := _sim()
	c.countdown = 0.0
	var k := 20
	var lanes: Array = c.row_cars(k)
	c.lane = int(lanes[0])
	c.lane_x = float(c.lane)
	c.dist = D.row_at(k) - 3.0
	c.speed = 40.0
	c.race_update(0.2, "0")
	t.check(c.crashes == 1 and c.stun > 0.0 and c.dist < D.row_at(k), "hitting a car: a crash, the car stops behind it")
	for i in 120:
		c.race_update(1.0 / 60.0, "0")
	t.check(c.speed > 10.0 and not c.over, "after a crash the car speeds up again (nobody is out)")
	# nitro
	var n := _sim()
	n.countdown = 0.0
	var nk := -1
	for j in range(6, 80):
		if n.row_nitro(j) >= 0:
			nk = j
			break
	n.lane = n.row_nitro(nk)
	n.lane_x = float(n.lane)
	n.dist = D.row_at(nk) + D.SEG * 0.5 - 2.0
	n.speed = 40.0
	n._hit_rows[nk] = true
	n._hit_rows[nk + 1] = true
	n.race_update(0.1, "0")
	t.check(n.nitro > 0.0, "driving over a nitro strip gives a burst of speed")
	# finish
	var f := _sim()
	f.countdown = 0.0
	f.dist = D.RACE_M - 1.0
	f.speed = 40.0
	f.race_update(0.1, "0")
	t.check(f.finished_at >= 0.0 and f.dist == D.RACE_M and f.progress().ends_with(",1"), "past 2,000 m: finished, the progress says so")
	t.check(D.parse("99999,9,-3,1") == {"dist": D.RACE_M, "lane": 3, "crashes": 0, "fin": true} and not D.parse("junk")["fin"], "progress strings are checked and clamped")


func _winner(t) -> void:
	t.section("Highway race: who wins")
	var s := _sim()
	t.check(not s.race_over({"p1": "500,1,0,0"}, []), "nobody finished, time left: still racing")
	t.check(s.race_over({"p1": "2000,1,0,1"}, []), "the other driver's finish ends the race")
	var r := s.race_result({"p1": "2000,1,0,1"}, [["p1", 5000.0]])
	t.check(r["winners"] == ["p1"] and r["reason"] == "finish", "the first finish on the server clock wins")
	s.finished_at = 40.0
	r = s.race_result({"p1": "2000,1,0,1"}, [["p1", 5000.0], ["p0", 5100.0]])
	t.check(r["winners"] == ["p1"], "finishing a moment later doesn't win")
	var tm := _sim()
	tm.t = D.LIMIT_S
	tm.dist = 1500.0
	t.check(tm.race_over({"p1": "1400,1,0,0"}, []), "2 minutes: the race is over")
	t.check(tm.race_result({"p1": "1400,1,0,0"}, [])["winners"] == ["p0"], "time up: the one further along wins")
	tm.dist = 1400.0
	tm.crashes = 2
	t.check(tm.race_result({"p1": "1400,1,1,0"}, [])["winners"] == ["p1"], "same distance: fewer crashes wins")
	tm.crashes = 1
	t.check(tm.race_result({"p1": "1400,1,1,0"}, [])["winners"].is_empty(), "same distance and crashes: a draw")
	# ghosts glide between updates
	var g := _sim()
	g.apply_others({"p1": "100,2,0,0"})
	g.apply_others({"p1": "160,2,0,0"})
	var before := float(g.others["p1"]["shown"])
	g.ghost_step(0.1)
	t.check(float(g.others["p1"]["shown"]) > before and float(g.others["p1"]["shown"]) <= 160.0, "the ghost car glides toward its latest distance")


func _bot_race(t) -> void:
	t.section("Highway race: two bots race the same road")
	var a := _sim(8)
	var b := _sim(8)
	b.me = "p1"
	var steps := 0
	while not a.race_over({"p1": b.progress()}, []) and steps < 60 * 130:
		a.race_update(1.0 / 60.0, a.bot_input("p0"))
		b.race_update(1.0 / 60.0, b.bot_input("p1"))
		steps += 1
	t.check(a.finished_at >= 0.0 or b.finished_at >= 0.0, "a bot finishes 2,000 m (%.0f s, crashes %d / %d)" % [steps / 60.0, a.crashes, b.crashes])
	t.check(steps / 60.0 < D.LIMIT_S, "inside the 2-minute limit")
	var c := _sim(8)
	var d := _sim(8)
	for i in 600:
		c.race_update(1.0 / 60.0, "2" if i % 90 == 0 else "0")
		d.race_update(1.0 / 60.0, "2" if i % 90 == 0 else "0")
	t.check(c.progress() == d.progress(), "same road and same presses = same drive")


## Every string the online screens show in Retro Highway is translated.
const STRINGS := ["Play online", "YOUR NAME", "New name", "Names are made up for you. There is no chat: only the fixed faces.",
	"Rejoin room %s", "Quick match", "Practice with bots", "OPEN ROOMS", "Refresh", "Looking for rooms...",
	"No open rooms right now. Quick match makes one.", "PLAY WITH FRIENDS", "Make a room",
	"You get a code and a link to send. Friends join with either.", "Room code", "Paste", "Join", "PLAYED WITH",
	"People you play with show up here. Invite them from a room.", "%s invites you", "Looking for a room...",
	"Making a room...", "Joining...", "Codes have 6 letters", "You're offline", "No room with that code",
	"That room has closed", "That code is for another game", "That game has already started", "That room is full",
	"Couldn't make a room, try again", "Couldn't connect", "Room", "ROOM CODE", "Share link", "Play %s with me! Room %s: %s",
	"Link copied", "PLAYERS", "Waiting...", "Host", "You", "Start", "Start when everyone is in (%d/%d).",
	"Waiting for players (%d/%d)...", "Waiting for the host to start...", "SAY HI", "INVITE", "Invite %s", "Invite sent",
	"Couldn't send", "Leave room", "Connecting...", "The host closed the room", "Couldn't start, try again", "Say something",
	"Leave the match?", "You'll be out of this match.", "You're the host: leaving ends the match for everyone.", "Leave",
	"You win!", "Host left", "Draw", "Good game!", "The host left, so this match has no winner.", "Play again", "Back",
	"Get ready...", "Finished! Waiting for the other driver...", "Crash! Back up to speed...",
	"First to 2,000 m wins. Tap left or right to change lanes.", "Race a friend on the same road, live. First to 2,000 m wins."]


func _strings(t) -> void:
	t.section("Highway race: online strings in %d languages" % Lang.CODES.size())
	var missing: Array = []
	for code in Lang.CODES:
		if code == "en":
			continue
		# Chinese and Korean have no .po: the game reads them from lang/<code>.json
		var po := "res://i18n/%s.po" % code
		var tr_res: Translation = load(po) if ResourceLoader.exists(po) else null
		if tr_res == null:
			Lang._load_dict(code)
			tr_res = Lang._dicts.get(code)
		for s in STRINGS:
			var m: String = str(tr_res.get_message(s)) if tr_res else ""
			if m == "":
				missing.append("%s: %s" % [code, s])
	t.check(missing.is_empty(), "%d online strings x %d languages all translated %s" % [STRINGS.size(), Lang.CODES.size() - 1, "" if missing.is_empty() else str(missing.slice(0, 4))])


func _screen(t) -> void:
	t.section("Highway race: the race screen")
	var win: Vector2i = t.get_window().size
	t.get_window().size = Vector2i(360, 780)
	await t.wait(0.2)
	var scr = await t.goto_and_wait(SCREEN, {"game_id": "retro_highway", "preview": true, "bots": 1, "seed": 5})
	await t.wait(0.5)
	t.check(scr.kind == "race" and scr.sim.countdown > 0.0, "race screen: countdown first")
	scr.sim.countdown = 0.0
	scr.bot_sims["bot1"].countdown = 0.0
	await t.wait(1.0)
	t.check(scr.sim.dist > 5.0 and scr.bot_sims["bot1"].dist > 5.0, "both cars drive (%.0f m / %.0f m)" % [scr.sim.dist, scr.bot_sims["bot1"].dist])
	t.check(scr.sim.others.has("bot1"), "the other car is shown as a ghost")
	var l0: int = scr.sim.lane
	scr._tap(2 if l0 < 3 else 4)
	await t.wait(0.2)
	t.check(scr.sim.lane != l0, "tapping a side of the road changes lane")
	t.check_buttons_wired(scr, "highway race")
	OnlineKit.check_fit(t, scr, "highway race")
	await OnlineKit.shot(t, "online_highway_race_360")
	scr.sim.dist = D.RACE_M - 1.0
	await t.wait(0.4)
	t.check(scr.ended and scr.result["winners"] == ["me"], "crossing the line first wins")
	Router.close_all_modals()
	# the online hub in Tamil: Highway's online screens follow the language
	Settings.set_value("language", "ta")
	var hub = await t.goto_and_wait(Online.HUB, {"game_id": "retro_highway"})
	await t.wait(0.3)
	var qm: Label = t.find(hub, "QuickMatch").find_children("*", "Label", true, false)[0]
	t.check(TranslationServer.get_locale() == "ta" and qm.can_auto_translate() and qm.atr(qm.text) != "Quick match", "Highway online hub follows the language (Tamil: '%s')" % qm.atr(qm.text))
	OnlineKit.check_fit(t, hub, "Highway online hub (ta)")
	Settings.set_value("language", "en")
	t.get_window().size = win
	await t.goto_and_wait(Router.MAIN_MENU)
