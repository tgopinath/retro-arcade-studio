extends RefCounted
## Bomb Maze online (games/bomb_maze/online) and clans: the seeded maze
## (stone grid, crates, clear corners), walking in lanes with corner sliding,
## crates and bombs blocking, bomb limits, fuses, blast range, crates and
## power-ups, chain reactions, knock-outs and points, the start shield, last
## bomber standing / time up, a player leaving, snapshots, a 4-player match
## over a lossy fake network, the match screen and the clan screen at 360 px,
## and clan points from online matches. -- --only=online

const SCREEN := "res://games/bomb_maze/online/bomb_online_screen.gd"
const S := preload("res://games/bomb_maze/online/bomb_online_sim.gd")


func _sim(n: int, seed_ := 4) -> BombOnlineSim:
	var s := BombOnlineSim.new()
	s.setup(seed_, OnlineKit.roster(n), 0)
	return s


func _open(s: BombOnlineSim) -> void:
	for y in S.H:
		for x in S.W:
			if s.grid[y * S.W + x] == S.CRATE:
				s.grid[y * S.W + x] = S.EMPTY
	for p in s.players:
		p["shield"] = 0


func run(t) -> void:
	OnlineKit.begin()
	_maze(t)
	_moves(t)
	_bombs(t)
	_end(t)
	_snapshots(t)
	_network(t)
	await _screens(t)
	OnlineKit.finish()


func _maze(t) -> void:
	t.section("Bomb online: maze")
	var s := _sim(4)
	var stones_ok := true
	for y in S.H:
		for x in S.W:
			var edge := x == 0 or y == 0 or x == S.W - 1 or y == S.H - 1
			if (edge or (x % 2 == 0 and y % 2 == 0)) != (s.grid[y * S.W + x] == S.STONE):
				stones_ok = false
	t.check(stones_ok, "stone border and pillars on every even cell")
	var corners_ok := true
	for c in S.CORNERS:
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if s.kind_at(c + d) == S.CRATE:
				corners_ok = false
	t.check(corners_ok, "every corner and its neighbours are free of crates")
	var crates := 0
	for k in s.grid:
		if k == S.CRATE:
			crates += 1
	t.check(crates > 40, "%d crates to break" % crates)
	t.check(_sim(4, 4).grid == s.grid and _sim(4, 5).grid != s.grid, "same seed = same maze on every phone; another seed differs")
	t.check(S.cell_of(s.players[1]["pos"]) == Vector2i(11, 9), "seat 2 starts in the opposite corner")


func _moves(t) -> void:
	t.section("Bomb online: walking")
	var s := _sim(2)
	_open(s)
	var p: Dictionary = s.players[0]
	var p0: Vector2i = p["pos"]
	for i in 8:
		s.step({"p0": "2,0"})
	t.check(S.cell_of(p["pos"]) == Vector2i(2, 1), "walks right one cell in 8 ticks")
	for i in 20:
		s.step({"p0": "3,0"})
	t.check(S.cell_of(p["pos"]).y == 1 and p["pos"].x == p0.x + 8, "can't walk down into a stone pillar")
	p["pos"] = Vector2i(1 * 8 + 4, 1 * 8 + 6) # off-centre in its row
	for i in 6:
		s.step({"p0": "2,0"})
	t.check(p["pos"].y == 12, "walking along a row slides to the lane centre first")
	p["pos"] = Vector2i(12, 12)
	s.grid[1 * S.W + 2] = S.CRATE
	for i in 12:
		s.step({"p0": "2,0"})
	t.check(S.cell_of(p["pos"]) == Vector2i(1, 1), "crates block the way")
	p["speed"] = 2
	var y0: int = p["pos"].y
	s.step({"p0": "3,0"})
	t.check(p["pos"].y == y0 + 2, "speed power-up: 2 units a tick")


func _bombs(t) -> void:
	t.section("Bomb online: bombs")
	var s := _sim(2)
	_open(s)
	var p: Dictionary = s.players[0]
	s.step({"p0": "0,1"})
	t.check(s.bombs.size() == 1 and s.bombs[0]["cell"] == Vector2i(1, 1), "a bomb press drops a bomb where you stand")
	s.step({"p0": "0,2"})
	t.check(s.bombs.size() == 1, "one bomb at a time at the start")
	for i in 8:
		s.step({"p0": "3,2"})
	t.check(S.cell_of(p["pos"]) == Vector2i(1, 2), "you can walk off your own bomb")
	for i in 10:
		s.step({"p0": "1,2"})
	t.check(S.cell_of(p["pos"]) == Vector2i(1, 2), "but not back onto it")
	for i in 8:
		s.step({"p0": "3,2"})
	for i in 8:
		s.step({"p0": "2,2"})
	t.check(S.cell_of(p["pos"]) == Vector2i(2, 3), "round the corner, out of the blast lines")
	while not s.bombs.is_empty():
		s.step({"p0": "0,2"})
	t.check(s.bombs.is_empty() and s.flames.has(Vector2i(1, 1)) and s.flames.has(Vector2i(3, 1)) and not s.flames.has(Vector2i(4, 1)), "after 2.5 s it blows up 2 cells each way (fire 2)")
	t.check(p["alive"], "standing out of reach is safe")
	# crates, points, power-ups and chains
	var c := _sim(2, 8)
	_open(c)
	var q: Dictionary = c.players[0]
	c.grid[1 * S.W + 3] = S.CRATE
	c.bombs.append({"cell": Vector2i(1, 1), "fuse": 1, "owner": 0, "fire": 3})
	c.bombs.append({"cell": Vector2i(1, 3), "fuse": 40, "owner": 1, "fire": 1})
	q["pos"] = Vector2i(1 * 8 + 4, 4 * 8 + 4)
	c.step({})
	t.check(c.kind_at(Vector2i(3, 1)) == S.EMPTY and not c.flames.has(Vector2i(4, 1)), "a crate breaks and stops the blast")
	t.check(int(q["score"]) == 1, "breaking a crate scores 1")
	t.check(c.bombs.is_empty() and c.flames.has(Vector2i(1, 4)), "the blast sets off the other bomb at once (chain)")
	t.check(not q["alive"], "the chain caught the bomber standing in it")
	var pu := _sim(2)
	_open(pu)
	var r: Dictionary = pu.players[0]
	pu.pups[Vector2i(2, 1)] = S.PU_BOMB
	pu.pups[Vector2i(3, 1)] = S.PU_FIRE
	for i in 18:
		pu.step({"p0": "2,0"})
	t.check(int(r["cap"]) == 2 and int(r["fire"]) == 3 and pu.pups.is_empty(), "walking over power-ups: +1 bomb, +1 fire")
	# knock-outs score 5 for the bomber
	var k := _sim(2)
	_open(k)
	k.players[1]["pos"] = Vector2i(3 * 8 + 4, 1 * 8 + 4)
	k.bombs.append({"cell": Vector2i(1, 1), "fuse": 1, "owner": 0, "fire": 2})
	k.players[0]["pos"] = Vector2i(1 * 8 + 4, 5 * 8 + 4)
	k.step({})
	t.check(not k.players[1]["alive"] and int(k.players[0]["score"]) == 5, "catching a rival in your blast: +5")
	var sh := _sim(2)
	sh.bombs.append({"cell": Vector2i(1, 1), "fuse": 1, "owner": 1, "fire": 2})
	sh.step({})
	t.check(sh.players[0]["alive"], "the start shield protects for the first moments")


func _end(t) -> void:
	t.section("Bomb online: the end")
	var s := _sim(3)
	s.players[1]["alive"] = false
	s.players[2]["alive"] = false
	s.step({})
	t.check(s.over and s.result()["winners"] == ["p0"] and s.result()["reason"] == "last", "last bomber standing wins")
	var tm := _sim(3)
	tm.players[2]["alive"] = false
	tm.tick = S.ROUND_TICKS - 1
	tm.step({})
	t.check(tm.over and tm.result()["winners"] == ["p0", "p1"], "time up: the bombers still standing share the win")
	var lv := _sim(2)
	lv.remove_player("p1")
	lv.step({})
	t.check(lv.over and lv.result()["winners"] == ["p0"], "the other bomber leaving ends the match")


func _snapshots(t) -> void:
	t.section("Bomb online: snapshots")
	var h := _sim(4, 12)
	var g := _sim(4, 12)
	var same := true
	var mx := 0
	for i in 600:
		if h.over:
			break
		var ins := {}
		for p in h.players:
			ins[p["uid"]] = h.bot_input(p["uid"])
		h.step(ins)
		if i % 2 == 0:
			var txt := h.encode()
			mx = maxi(mx, txt.length())
			var v := g.decode(txt)
			var hv := h.view()
			for key in ["players", "crates", "bombs", "flames", "pups"]:
				if v.is_empty() or JSON.stringify(v[key]) != JSON.stringify(hv[key]):
					if same:
						print("    mismatch at %d: %s" % [i, key])
					same = false
	t.check(same, "decoded snapshots equal the host's maze (bombers, crates, bombs, flames, power-ups)")
	t.check(mx < 400, "largest 4-player snapshot %d chars" % mx)


func _network(t) -> void:
	t.section("Bomb online: 4 bombers over a lossy network")
	var res := OnlineKit.wire_match(func(): return BombOnlineSim.new(), OnlineKit.roster(4), 19, 0, 30000, 7, 5, 8)
	var host: RaRealtime = res["host"]
	t.check(host.sim.over, "the match ended (%s after %.0f s)" % [host.sim.result()["reason"], host.sim.tick / 20.0])
	var hv: Dictionary = host.sim.view()
	var ok := true
	for g in res["guests"]:
		var gv: Dictionary = g.interp.frames[-1][1]
		if JSON.stringify(gv["players"]) != JSON.stringify(hv["players"]) or gv["crates"] != hv["crates"]:
			ok = false
	t.check(ok, "all 3 guests end on the host's maze and scores")


func _screens(t) -> void:
	t.section("Bomb online: match and clan screens")
	var win: Vector2i = t.get_window().size
	t.get_window().size = Vector2i(360, 780)
	await t.wait(0.2)
	var scr = await t.goto_and_wait(SCREEN, {"game_id": "bomb_maze", "preview": true, "bots": 3})
	await t.wait(1.2)
	t.check(scr.sim.players.size() == 4 and scr.sim.tick > 10, "4-bomber practice running")
	scr.pad.press_dir(2)
	scr.pad._act()
	t.check(scr.my_input() == "2,1", "d-pad and bomb button become the input string")
	scr.pad.release_dir()
	t.check_buttons_wired(scr, "bomb match")
	OnlineKit.check_fit(t, scr, "bomb match")
	await OnlineKit.shot(t, "online_bomb_match_360")
	for p in scr.sim.players:
		if p["uid"] != "me":
			p["alive"] = false
	await t.wait(0.3)
	t.check(scr.ended and scr.result["winners"] == ["me"], "last one standing: the result shows me as the winner")
	Router.close_all_modals()
	var crew = await t.goto_and_wait(Online.CREW, {"game_id": "bomb_maze"})
	await t.wait(0.3)
	t.check(t.find(crew, "CrewCreate") != null and t.find(crew, "CrewBoard") != null, "clan screen: start / join / open clans / clan board (%s, %s)" % [t.find(crew, "CrewCreate") != null, t.find(crew, "CrewBoard") != null])
	t.check_buttons_wired(crew, "clan screen")
	OnlineKit.check_fit(t, crew, "clan screen")
	await OnlineKit.shot(t, "online_bomb_clan_360")
	# clan points from online matches
	Online.state["crews"]["bomb_maze"] = "CLANAB"
	Online.state["crew_q"].erase("bomb_maze")
	Online.record_match("bomb_maze", [{"uid": "me", "nk": {"a": 1, "b": 1}}, {"uid": "x", "nk": {"a": 2, "b": 2}}], ["me"], "me")
	Online.record_match("bomb_maze", [{"uid": "me", "nk": {"a": 1, "b": 1}}, {"uid": "x", "nk": {"a": 2, "b": 2}}], ["x"], "me")
	t.check(Online.crew_mine("bomb_maze") == 5, "clan points: a win 4 (1 + 3), a loss 1")
	var mine = await t.goto_and_wait(Online.CREW, {"game_id": "bomb_maze"})
	await t.wait(0.3)
	t.check(t.find(mine, "CrewHero") != null and t.find(mine, "CrewLeave") != null and t.find(mine, "CrewEmotes") != null, "in a clan: name, code, goal, members, cheers, leave")
	t.check_buttons_wired(mine, "my clan")
	OnlineKit.check_fit(t, mine, "my clan")
	Online.state["crews"].erase("bomb_maze")
	t.get_window().size = win
	await t.goto_and_wait(Router.MAIN_MENU)
