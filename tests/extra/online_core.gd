extends RefCounted
## Online play core (framework/online), without a network: snapshot codec,
## room state machine (RaRoom), input ordering, the interpolation buffer,
## nicknames and codes, the online save, friends, crew points and board, and
## the online hub / lobby / crew screens at a 360 px phone and a tablet.
## Firebase rules: firebase/test/rules.test.mjs (emulator). Two-process
## matches: tests/e2e/run_online_e2e.sh. Run alone with: -- --only=online

const NOW := 1798700000000.0


func run(t) -> void:
	OnlineKit.begin()
	_codec(t)
	_codes_and_nicks(t)
	_room_machine(t)
	_input_gate(t)
	_interp(t)
	_save_friends_crews(t)
	await _screens(t)
	OnlineKit.finish()


func _codec(t) -> void:
	t.section("Online: snapshot codec")
	var w := RaCodec.new()
	w.u8(7)
	w.u8(300)
	w.u16(65000)
	w.s16(-1234)
	w.u32(4000000000)
	w.bits([true, false, true, true, false, false, false, true, true])
	var r := RaCodec.reader(w.text())
	t.check(r.r8() == 7 and r.r8() == 255, "u8 round trip (and clamps 300 to 255)")
	t.check(r.r16() == 65000 and r.rs16() == -1234, "u16 and signed 16 round trip")
	t.check(r.r32() == 4000000000, "u32 round trip")
	t.check(r.rbits(9) == [true, false, true, true, false, false, false, true, true], "bit set round trip (9 bits in 2 bytes)")
	t.check(r.at_end() and not r.bad, "reader ends exactly at the end")
	r.r8()
	t.check(r.bad, "reading past the end marks the snapshot bad (no crash)")
	t.check(RaCodec.reader("").bad and RaCodec.reader("@@@").bad, "empty or non-base64 text is bad")
	t.check(RaCodec.hash32("retro") == RaCodec.hash32("retro") and RaCodec.hash32("retro") != RaCodec.hash32("Retro"), "stable FNV hash")


func _codes_and_nicks(t) -> void:
	t.section("Online: codes, links, nicknames")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ok := true
	for i in 200:
		var c := RaRoom.new_code(rng)
		if RaRoom.clean_code(c) != c or c.contains("I") or c.contains("O"):
			ok = false
	t.check(ok, "200 generated codes are 6 letters without I or O")
	t.check(RaRoom.clean_code(" abc-def ") == "ABCDEF" and RaRoom.clean_code("ABCDE") == "" and RaRoom.clean_code("ABCDEFG") == "", "codes: trimmed, upper-cased, exactly 6")
	t.check(RaRoom.code_from_link(RaRoom.share_link("QWERTY")) == "QWERTY", "the code comes back out of a share link")
	t.check(RaRoom.share_link("QWERTY").begins_with("https://retro-arcade-studio.vercel.app/?room="), "share links open the web version")
	t.check(RaRoom.nick_text({"a": 0, "b": 0}) == "Brave Otter" and RaRoom.nick_text({"a": 99, "b": -5}) == "Witty Otter", "nicknames come only from the word lists (indexes clamped)")
	t.check(RaRoom.nick_text("Bad words") == "Friend", "anything but two indexes shows as Friend")
	t.check(RaRoom.EMOTES.size() == 6, "6 fixed emotes, no text")


func _room_machine(t) -> void:
	t.section("Online: room state machine")
	var room := OnlineKit.fake_room("snake_evolution", 2, 4)
	room["meta"]["expires"] = NOW + 100000.0
	t.check(RaRoom.game(room) == "snake_evolution" and RaRoom.max_players(room) == 4, "room meta read")
	t.check(RaRoom.players(room).size() == 2 and RaRoom.players(room)[1]["uid"] == "p1", "players in seat order")
	t.check(RaRoom.free_slot(room) == 2, "next free seat")
	t.check(RaRoom.join_error(room, "x", NOW) == "", "a stranger may join an open lobby")
	t.check(RaRoom.join_error(room, "x", NOW, "tank_battle") == "That code is for another game", "a code of another game is refused on a game's online screen")
	t.check(RaRoom.join_error({}, "x", NOW) == "No room with that code", "unknown code")
	t.check(RaRoom.join_error(room, "x", NOW + 200000.0) == "That room has closed", "expired room")
	var full := OnlineKit.fake_room("snake_evolution", 4, 4)
	full["meta"]["expires"] = NOW + 100000.0
	t.check(RaRoom.join_error(full, "x", NOW) == "That room is full", "full room")
	t.check(RaRoom.join_error(full, "p2", NOW) == "", "a member coming back is let in")
	var started := OnlineKit.fake_room("snake_evolution", 2, 4, "play")
	started["meta"]["expires"] = NOW + 100000.0
	t.check(RaRoom.join_error(started, "x", NOW) == "That game has already started", "no joining a running match")
	t.check(RaRoom.can_start(room, "p0") and not RaRoom.can_start(room, "p1"), "only the host starts")
	t.check(not RaRoom.can_start(OnlineKit.fake_room("snake_evolution", 1, 4), "p0"), "a room needs 2 players to start")
	var tanks := OnlineKit.fake_room("tank_battle", 3, 4, "lobby", 1)
	t.check(not RaRoom.can_start(tanks, "p0"), "2v2 tanks: 3 players can't start (even teams only)")
	tanks["players"]["p3"] = {"slot": 3, "nk": {"a": 1, "b": 1}, "seen": 0}
	t.check(RaRoom.can_start(tanks, "p0"), "2v2 tanks: 4 players can start")
	t.check(RaRoom.players(tanks)[2]["team"] == 0 and RaRoom.players(tanks)[3]["team"] == 1, "2v2 teams by seat: A = seats 1 and 3, B = 2 and 4")
	room["players"]["p1"]["left"] = true
	t.check(RaRoom.present(room).size() == 1 and not RaRoom.can_start(room, "p0"), "a player who left isn't counted")
	started["snap"] = {"t": 5, "s": "x"}
	t.check(not RaRoom.host_gone(started, NOW, NOW - 1000.0), "host here and sending")
	t.check(RaRoom.host_gone(started, NOW, NOW - 7000.0), "no snapshot for 6 s in a real-time match = host gone")
	started["players"]["p0"]["left"] = true
	t.check(RaRoom.host_gone(started, NOW, NOW), "host left = host gone")
	var race := OnlineKit.fake_room("retro_highway", 2, 2, "play")
	t.check(not RaRoom.host_gone(race, NOW, NOW - 60000.0), "race games don't need snapshots from the host")
	race["fin"] = {"p1": 1000.0, "p0": 1200.0}
	t.check(RaRoom.finishes(race)[0][0] == "p1", "race finishes ordered by server time")
	race["in"] = {"p0": {"q": 4, "i": "12,1"}, "p1": {"q": 9, "i": "x"}}
	t.check(RaRoom.inputs(race)["p0"]["i"] == "12,1" and RaRoom.inputs(race)["p1"]["q"] == 9, "input slots read")
	var res := RaRoom.pack_result(["p1"], "time", {"p0": 3, "p1": 9})
	race["state"]["res"] = res
	var back := RaRoom.result(race)
	t.check(back["winners"] == ["p1"] and back["scores"]["p1"] == 9 and back["reason"] == "time", "results pack and unpack")
	var listing := {"ABCDEF": {"n": 1, "max": 4, "nk": {"a": 1, "b": 2}, "at": NOW - 1000.0},
			"BCDEFG": {"n": 4, "max": 4, "nk": {"a": 1, "b": 2}, "at": NOW - 1000.0},
			"CDEFGH": {"n": 1, "max": 4, "nk": {"a": 1, "b": 2}, "at": NOW - 120000.0},
			"DEFGHJ": {"n": 2, "max": 4, "nk": {"a": 1, "b": 2}, "at": NOW - 10.0}, "bad!": {"n": 1}}
	var open := RaRoom.open_rooms(listing, NOW)
	t.check(open.size() == 2 and open[0]["code"] == "DEFGHJ", "quick match lists fresh rooms with space, newest first (full, stale and bad ones hidden)")


func _input_gate(t) -> void:
	t.section("Online: input ordering")
	var g := RaRoom.InputGate.new()
	t.check(g.take("a", 1, "x") == "x", "first input taken")
	t.check(g.take("a", 1, "y") == null, "same sequence number ignored")
	t.check(g.take("a", 3, "z") == "z", "newer taken (gaps are fine)")
	t.check(g.take("a", 2, "late") == null, "an older input arriving late is dropped")
	t.check(g.take("b", 1, "b1") == "b1", "each player has their own sequence")


class LerpSim:
	extends RefCounted
	static func lerp_view(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
		return {"x": lerpf(float(a["x"]), float(b["x"]), f)}


func _interp(t) -> void:
	t.section("Online: interpolation buffer")
	var ip := RaRealtime.Interp.new(LerpSim.new(), 10.0, 2.0)
	t.check(ip.current().is_empty(), "empty until the first snapshot")
	ip.push(10, {"x": 10.0})
	t.check(not ip.push(10, {"x": 99.0}) and not ip.push(9, {"x": 99.0}), "repeated or older snapshots are refused")
	ip.push(11, {"x": 11.0})
	ip.push(12, {"x": 12.0})
	ip.play_t = 10.5
	t.check(is_equal_approx(float(ip.current()["x"]), 10.5), "half way between two snapshots")
	for i in 30:
		ip.advance(1.0 / 60.0)
	t.check(ip.play_t <= 12.0 and ip.play_t >= 9.0, "playback stays behind the newest snapshot (%.2f)" % ip.play_t)
	ip.push(80, {"x": 80.0})
	ip.advance(0.016)
	t.check(ip.play_t > 70.0, "after a long stall playback snaps forward")


func _save_friends_crews(t) -> void:
	t.section("Online: save, friends, crews")
	var s := Online.sanitize({"nk": {"a": 77, "b": -1}, "friends": {"u1": {"a": 2, "b": 3, "played": -4, "won": 2, "game": "chess"}}, "room": "abcdef", "played": 3, "won": 9,
			"crews": {"bomb_maze": "zzzzzz", "snake_evolution": "AAAAAA"}, "crew_q": {"block_master": {"week": "2026-W53", "p": 12, "sent": 4}}})
	t.check(s["nk"]["a"] == 29 and s["nk"]["b"] == 0, "a hand-edited nickname is clamped to the word lists")
	t.check(s["friends"]["u1"]["played"] == 0 and s["friends"]["u1"]["game"] == "", "friend entries cleaned (unknown game dropped)")
	t.check(s["room"] == "ABCDEF" and s["won"] == 3, "room code cleaned; wins never above games played")
	t.check(s["crews"].get("bomb_maze") == "ZZZZZZ" and not s["crews"].has("snake_evolution"), "crews only for games that have them")
	var old := Online.nick_text()
	Online.reroll_nick()
	t.check(Online.nick_text() != old, "New name picks a different generated name")
	var players := [{"uid": "me", "nk": {"a": 1, "b": 1}}, {"uid": "u2", "nk": {"a": 4, "b": 5}}, {"uid": "u3", "nk": {"a": 6, "b": 7}}]
	var won := Online.record_match("snake_evolution", players, ["me"], "me")
	t.check(won and Online.friends().size() == 2 and int(Online.state["played"]) == 1 and int(Online.state["won"]) == 1, "a match: both others become friends, my win counted")
	Online.record_match("snake_evolution", players, ["u2"], "me")
	var f2: Dictionary = Online.friends().filter(func(f): return f["uid"] == "u2")[0]
	t.check(f2["played"] == 2 and f2["won"] == 1 and f2["lost"] == 1 and f2["nick"] == RaRoom.nick_text({"a": 4, "b": 5}), "per-friend wins and losses kept")
	Online.forget_friend("u3")
	t.check(Online.friends().size() == 1, "forget a friend")
	# crews: points are kept on the phone and sent in rule-sized steps
	Online.state["crews"]["block_master"] = "TEAMAB"
	var total := Online.crew_add("block_master", 250)
	total = Online.crew_add("block_master", 300)
	t.check(total == 550 and Online.crew_mine("block_master") == 550, "team lines add up this week")
	t.check(int(Online.state["crew_q"]["block_master"]["sent"]) == 0, "offline: nothing sent yet, kept for later")
	Online.state["crew_q"]["block_master"]["week"] = "2020-W01"
	t.check(Online.crew_mine("block_master") == 0, "last week's points don't count this week")
	t.check(Online.crew_add("block_master", 10) == 10, "a new week starts from zero")
	Online.state["crews"].erase("block_master")
	t.check(Online.crew_add("block_master", 10) == 0, "no team: nothing counted")
	var board := Online.crew_board({"AAAAAA": {"u1": 5, "u2": 7}, "BBBBBB": {"u3": 20}, "CCCCCC": {}})
	t.check(board[0]["id"] == "BBBBBB" and board[1]["total"] == 12 and board[2]["total"] == 0, "crew board: summed and sorted")
	t.check(Online.crew_name({"a": 0, "b": 0}) == "Rocket Comets" and Online.crew_name("x") == "Crew", "crew names from word lists only")
	t.check(Online.crew_free_seat({"max": 8, "seats": {"0": "a", "1": "b", "3": "c"}}) == 2 and Online.crew_free_seat({"max": 2, "seats": {"0": "a", "1": "b"}}) == -1, "crew seats")


func _screens(t) -> void:
	t.section("Online: screens at 360 px and tablets")
	var win: Vector2i = t.get_window().size
	for sz in [Vector2i(360, 780), Vector2i(1024, 768)]:
		t.get_window().size = sz
		await t.wait(0.2)
		for gid in RaRoom.GAMES.keys():
			var scr = await t.goto_and_wait(Online.HUB, {"game_id": gid})
			await t.wait(0.3)
			t.check(t.find(scr, "QuickMatch") != null and t.find(scr, "CreateRoom") != null and t.find(scr, "JoinCode") != null and t.find(scr, "PracticeBots") != null, "%s online hub at %s: quick match, make a room, join by code, practice" % [gid, sz])
			t.check_buttons_wired(scr, "%s online hub %s" % [gid, sz])
			OnlineKit.check_fit(t, scr, "%s online hub %s" % [gid, sz])
			t.check(t.find(scr, "CrewButton") != null == Online.CREWS.has(gid), "%s: clan button only where clans exist" % gid)
			await OnlineKit.shot(t, "online_hub_%s_%d" % [gid, sz.x])
			# this game's lobby with a room 1 seat short of full
			var mx: int = RaRoom.cfg(gid)["sizes"][-1]
			Online.room.code = "QWERTY"
			Online.room.room = OnlineKit.fake_room(gid, maxi(1, mx - 1), mx, "lobby", 1 if gid == "tank_battle" else 0)
			Online.auth.state["uid"] = "p0"
			var gl = await t.goto_and_wait(Online.LOBBY, {"game_id": gid, "code": "QWERTY"})
			t.check(t.find(gl, "Seat_%d" % (mx - 1)) != null, "%s lobby: %d seats" % [gid, mx])
			OnlineKit.check_fit(t, gl, "%s lobby %s" % [gid, sz])
			await OnlineKit.shot(t, "online_lobby_%s_%d" % [gid, sz.x])
			Online.room.code = ""
			Online.room.room = null
		# lobby with a fake room
		Online.room.code = "ABCDEF"
		Online.room.room = OnlineKit.fake_room("tank_battle", 3, 4, "lobby", 1)
		Online.auth.state["uid"] = "p0"
		var lob = await t.goto_and_wait(Online.LOBBY, {"game_id": "tank_battle", "code": "ABCDEF"})
		t.check(t.find(lob, "RoomCode").text == "ABCDEF", "lobby shows the room code (%s)" % sz)
		t.check(t.find(lob, "Seat_3") != null and t.find(lob, "StartMatch").disabled, "2v2 lobby: 4 seats, Start waits for an even team")
		t.check_buttons_wired(lob, "lobby %s" % sz)
		OnlineKit.check_fit(t, lob, "lobby %s" % sz)
		Online.room.room["players"]["p3"] = {"slot": 3, "nk": {"a": 2, "b": 2}, "seen": 0}
		Online.room.updated.emit(Online.room.room)
		await t.wait(0.1)
		t.check(not t.find(lob, "StartMatch").disabled, "Start enabled with 4 players")
		await OnlineKit.shot(t, "online_lobby_%dx%d" % [sz.x, sz.y])
		Online.room.code = ""
		Online.room.room = null
		var crew = await t.goto_and_wait(Online.CREW, {"game_id": "block_master"})
		await t.wait(0.3)
		t.check(t.find(crew, "CrewCreate") != null and t.find(crew, "CrewJoin") != null, "team screen without a team: start or join (%s)" % sz)
		t.check_buttons_wired(crew, "team screen %s" % sz)
		OnlineKit.check_fit(t, crew, "team screen %s" % sz)
		var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": "block_master"})
		t.check(t.find(hub, "CrewButton") != null and t.find(hub, "OnlineButton") == null, "Block Master hub: Team goals card, no online rooms")
		hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": "snake_evolution"})
		t.check(t.find(hub, "OnlineButton") != null, "Snake hub: Play online card")
	t.get_window().size = win
	Online.auth.state["uid"] = ""
	await t.goto_and_wait(Router.MAIN_MENU)
