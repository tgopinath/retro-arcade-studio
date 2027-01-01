extends RefCounted
## Mini Tank Battle online PvP (games/tank_battle/online): fair seeded arenas
## (point-symmetric, every spawn reachable), driving and walls, the half-tile
## turn snap, firing (one shell at a time, presses never lost), bricks, hits,
## lives, respawn shield, no friendly fire in 2v2, shells cancelling, the end
## (team out / time / draw), a player leaving, snapshots, a 2v2 match over a
## lossy fake network, and the match screen at 360 px. -- --only=online

const SCREEN := "res://games/tank_battle/online/tank_pvp_screen.gd"


func _sim(n: int, seed_ := 9, teams := false) -> TankPvpSim:
	var s := TankPvpSim.new()
	s.setup(seed_, OnlineKit.roster(n, teams), 1 if teams else 0)
	return s


func run(t) -> void:
	OnlineKit.begin()
	_maps(t)
	_rules(t)
	_snapshots(t)
	_network(t)
	await _screen(t)
	OnlineKit.finish()


func _maps(t) -> void:
	t.section("Tank PvP: arenas")
	var sym := true
	var reach := true
	var distinct := {}
	for sd in 60:
		var s := _sim(2, sd)
		for i in TankPvpSim.N * TankPvpSim.N:
			if s.tiles[i] != s.tiles[TankPvpSim.N * TankPvpSim.N - 1 - i]:
				sym = false
		if not s._connected():
			reach = false
		distinct[str(s.tiles)] = true
	t.check(sym, "60 seeds: every arena is the same for both sides (half-turn symmetric)")
	t.check(reach, "60 seeds: every spawn can reach every other (steel and water never wall anyone in)")
	t.check(distinct.size() >= 55, "%d different arenas from 60 seeds" % distinct.size())
	var a := _sim(2, 5)
	var b := _sim(2, 5)
	t.check(a.tiles == b.tiles, "same seed = same arena on every phone (the map is never sent)")
	var four := _sim(4, 5, true)
	var spots := {}
	for tk in four.tanks:
		spots[tk["pos"]] = true
		t.check(not four.solid_at(Vector2i(tk["pos"]) / TankPvpSim.U), "seat %d spawns on a clear tile" % tk["slot"])
	t.check(spots.size() == 4 and four.tanks[0]["team"] == four.tanks[2]["team"] and four.tanks[1]["team"] == four.tanks[3]["team"], "2v2: 4 spawns, seats 1+3 vs 2+4")


func _clear(s: TankPvpSim) -> void:
	for i in s.tiles.size():
		s.tiles[i] = TankPvpSim.EMPTY
		s.bricks[i] = false


func _rules(t) -> void:
	t.section("Tank PvP: rules")
	var s := _sim(2)
	_clear(s)
	var a: Dictionary = s.tanks[0]
	var b: Dictionary = s.tanks[1]
	var p0: Vector2i = a["pos"]
	s.step({"p0": "1,0"})
	t.check(a["pos"] == p0 + Vector2i(0, -TankPvpSim.SPEED), "holding up drives up")
	s.tiles[(p0.y / 16 - 2) * 13 + p0.x / 16] = TankPvpSim.STEEL
	for i in 30:
		s.step({"p0": "1,0"})
	t.check(a["pos"].y >= (p0.y / 16 - 1) * 16, "steel stops a tank")
	a["pos"] = Vector2i(5 * 16 + 4, 8 * 16 + 1)
	a["dir"] = 2
	s.step({"p0": "1,0"})
	t.check((a["pos"].x - 1) % 8 == 0, "turning lines the tank up on the half-tile grid (x %d)" % a["pos"].x)
	# fire: one shell, presses counted
	_clear(s)
	a["pos"] = Vector2i(6 * 16 + 1, 10 * 16 + 1)
	a["dir"] = 1
	b["pos"] = Vector2i(6 * 16 + 1, 2 * 16 + 1)
	b["shield"] = 0
	a["shield"] = 0
	s.bullets.clear()
	s.step({"p0": "0,1", "p1": "0,0"})
	t.check(s.bullets.size() == 1, "a fire press shoots one shell")
	s.step({"p0": "0,2", "p1": "0,0"})
	t.check(s.bullets.size() == 1, "one shell at a time")
	for i in 40:
		s.step({"p0": "0,2", "p1": "0,0"})
	t.check(not b["alive"] and int(b["lives"]) == TankPvpSim.LIVES - 1 and int(a["kills"]) == 1, "a hit costs a life and scores a hit")
	for i in TankPvpSim.RESPAWN_TICKS:
		s.step({})
	t.check(b["alive"] and int(b["shield"]) > 0, "back after 2 s with a shield")
	s.bullets.clear()
	a["reload"] = 0
	b["shield"] = TankPvpSim.SHIELD_TICKS
	s.step({"p0": "0,3"})
	for i in 30:
		s.step({})
	t.check(b["alive"] and int(b["lives"]) == TankPvpSim.LIVES - 1, "the shield stops shells")
	# bricks break
	_clear(s)
	var bi := 7 * 13 + 6
	s.tiles[bi] = TankPvpSim.BRICK
	s.bricks[bi] = true
	a["pos"] = Vector2i(6 * 16 + 1, 10 * 16 + 1)
	a["reload"] = 0
	s.bullets.clear()
	s.step({"p0": "0,9"})
	for i in 20:
		s.step({})
	t.check(not s.bricks[bi], "a shell breaks a brick")
	# 2v2: no friendly fire
	var f := _sim(4, 3, true)
	_clear(f)
	var m0: Dictionary = f.tanks[0]
	var m2: Dictionary = f.tanks[2]
	m0["pos"] = Vector2i(3 * 16 + 1, 10 * 16 + 1)
	m0["dir"] = 1
	m0["shield"] = 0
	m2["pos"] = Vector2i(3 * 16 + 1, 6 * 16 + 1)
	m2["shield"] = 0
	f.step({"p0": "0,1"})
	for i in 30:
		f.step({})
	t.check(m2["alive"] and int(m2["lives"]) == TankPvpSim.LIVES, "2v2: shells pass a team-mate harmlessly")
	# shells cancel
	var c := _sim(2)
	_clear(c)
	c.tanks[0]["pos"] = Vector2i(6 * 16 + 1, 11 * 16 + 1)
	c.tanks[0]["dir"] = 1
	c.tanks[1]["pos"] = Vector2i(6 * 16 + 1, 1 * 16 + 1)
	c.tanks[1]["dir"] = 3
	c.tanks[0]["shield"] = 0
	c.tanks[1]["shield"] = 0
	c.step({"p0": "0,1", "p1": "0,1"})
	for i in 30:
		c.step({})
	t.check(c.bullets.is_empty() and c.tanks[0]["alive"] and c.tanks[1]["alive"], "two shells meeting cancel out")
	# the end
	var e := _sim(2)
	e.tanks[1]["lives"] = 1
	e.tanks[1]["shield"] = 0
	e._destroy(e.tanks[1], 0)
	e.step({})
	t.check(e.over and e.result()["winners"] == ["p0"] and e.result()["reason"] == "out", "a team with no lives left loses")
	var tm := _sim(2)
	tm.tanks[0]["kills"] = 2
	tm.tanks[1]["kills"] = 2
	tm.tick = TankPvpSim.ROUND_TICKS - 1
	tm.step({})
	t.check(tm.over and tm.result()["winners"].is_empty() and tm.result()["reason"] == "draw", "3 minutes with equal hits: a draw")
	var tw := _sim(4, 2, true)
	tw.tanks[1]["kills"] = 1
	tw.tanks[3]["kills"] = 2
	tw.tanks[0]["kills"] = 2
	tw.tick = TankPvpSim.ROUND_TICKS - 1
	tw.step({})
	t.check(tw.result()["winners"] == ["p1", "p3"], "2v2 on time: the team with more hits wins (3 vs 2)")
	var lv := _sim(2)
	lv.remove_player("p1")
	t.check(lv.over and lv.result()["winners"] == ["p0"], "the other player leaving ends a 1v1 for the one who stayed")


func _snapshots(t) -> void:
	t.section("Tank PvP: snapshots")
	var h := _sim(4, 8, true)
	var g := _sim(4, 8, true)
	var same := true
	var mx := 0
	var tot := 0
	for i in 400:
		if h.over:
			break
		var ins := {}
		for tk in h.tanks:
			ins[tk["uid"]] = h.bot_input(tk["uid"])
		h.step(ins)
		if i % 2 == 1:
			var s := h.encode()
			mx = maxi(mx, s.length())
			tot += s.length()
			var v := g.decode(s)
			var why := ""
			if v.is_empty():
				why = "empty"
			elif JSON.stringify(v["tanks"]) != JSON.stringify(h.view()["tanks"]):
				why = "tanks %s vs %s" % [JSON.stringify(v["tanks"]).left(300), JSON.stringify(h.view()["tanks"]).left(300)]
			elif v["bricks"] != h.bricks:
				why = "bricks"
			elif JSON.stringify(v["bullets"]) != JSON.stringify(h.view()["bullets"]):
				why = "bullets %s vs %s" % [JSON.stringify(v["bullets"]), JSON.stringify(h.view()["bullets"])]
			if why != "" and same:
				same = false
				print("    mismatch at %d: %s" % [i, why])
	t.check(same, "decoded snapshots equal the host's arena (tanks, shells, bricks)")
	t.check(mx < 200, "largest 2v2 snapshot %d chars (~%d bytes/s at 10 a second)" % [mx, tot / 200 * 10])
	var last := h.encode()
	g.decode(last)
	t.check(g.decode(last).is_empty(), "the same snapshot twice is ignored")


func _network(t) -> void:
	t.section("Tank PvP: 2v2 over a lossy network")
	var res := OnlineKit.wire_match(func(): return TankPvpSim.new(), OnlineKit.roster(4, true), 31, 1, 30000, 7, 5, 7)
	var host: RaRealtime = res["host"]
	t.check(host.sim.over, "the match ended (%s after %d ticks)" % [host.sim.result()["reason"], host.sim.tick])
	var hv: Dictionary = host.sim.view()
	var ok := true
	for g in res["guests"]:
		var gv: Dictionary = g.interp.frames[-1][1]
		if JSON.stringify(gv["tanks"]) != JSON.stringify(hv["tanks"]) or gv["bricks"] != hv["bricks"]:
			ok = false
	t.check(ok, "all 3 guests end on the host's arena, lives and hits")
	var kills := 0
	for tk in host.sim.tanks:
		kills += int(tk["kills"])
	t.check(kills > 0, "bots fought (%d hits)" % kills)


func _screen(t) -> void:
	t.section("Tank PvP: match screen (practice vs bots)")
	var win: Vector2i = t.get_window().size
	t.get_window().size = Vector2i(360, 780)
	await t.wait(0.2)
	var scr = await t.goto_and_wait(SCREEN, {"game_id": "tank_battle", "preview": true, "bots": 3, "opt": 1})
	await t.wait(1.0)
	t.check(scr.sim.tanks.size() == 4 and scr.sim.teams and scr.sim.tick > 10, "2v2 practice running with 3 bots")
	scr.pad.press_dir(1)
	scr.pad._act()
	t.check(scr.my_input() == "1,1", "d-pad and fire become the input string")
	await t.wait(0.3)
	scr.pad.release_dir()
	t.check_buttons_wired(scr, "tank match")
	OnlineKit.check_fit(t, scr, "tank match")
	await OnlineKit.shot(t, "online_tank_match_360")
	scr.sim.tick = TankPvpSim.ROUND_TICKS - 1
	await t.wait(0.4)
	t.check(scr.ended and Router.top_modal() != null, "time up: result")
	Router.close_all_modals()
	t.get_window().size = win
	await t.goto_and_wait(Router.MAIN_MENU)
