extends RefCounted
## Snake Evolution online arena (games/snake_evolution/online): the arena
## rules on the host (moving, queued turns, no reversing, eating and growing,
## crashes into walls and bodies, +5 for the snake you bumped, respawn as a
## ghost, a player leaving, the 2-minute end and winners), the snapshots
## (keyframes and head deltas, size), a host and 5 guests over a lossy,
## jittery fake network ending on exactly the host's arena, and the match
## screen against bots at 360 px. Run alone with: -- --only=online

const Sim := preload("res://games/snake_evolution/online/snake_arena_sim.gd")
const SCREEN := "res://games/snake_evolution/online/snake_arena_screen.gd"


func _sim(n: int, seed_ := 11) -> SnakeArenaSim:
	var s := SnakeArenaSim.new()
	s.setup(seed_, OnlineKit.roster(n), 0)
	return s


func run(t) -> void:
	OnlineKit.begin()
	_rules(t)
	_snapshots(t)
	_network(t)
	await _screen(t)
	OnlineKit.finish()


func _rules(t) -> void:
	t.section("Snake arena: rules")
	var s := _sim(6)
	t.check(s.snakes.size() == 6 and s.food.size() == 9, "6 snakes, 3 + players food")
	var heads := {}
	for q in s.snakes:
		heads[q["body"][0]] = true
		t.check((q["body"] as Array).size() == SnakeArenaSim.START_LEN, "slot %d starts with %d cells" % [q["slot"], SnakeArenaSim.START_LEN])
	t.check(heads.size() == 6, "6 different spawn points")
	s.food.clear()
	var a: Dictionary = s.snakes[0]
	var h0: Vector2i = a["body"][0]
	s.step({})
	t.check(a["body"][0] == h0 + Vector2i.RIGHT, "moves one cell a tick in its direction")
	s.step({"p0": "1:02"})
	t.check(a["dir"] == 2, "a direction press of the same way changes nothing")
	s.step({"p0": "2:24"})
	t.check(a["dir"] == 2, "reversing into yourself is ignored")
	s.step({"p0": "4:13"})
	t.check(a["dir"] == 1, "two quick presses (up then down): the first applies this tick")
	s.step({"p0": "4:13"})
	t.check(a["dir"] == 1, "the queued reverse is dropped, not applied later")
	# eat
	var nxt: Vector2i = a["body"][0] + Vector2i.UP
	s.food[nxt] = 1
	var ln := (a["body"] as Array).size()
	var sc := int(a["score"])
	s.step({})
	s.step({})
	t.check((a["body"] as Array).size() == ln + 1 and int(a["score"]) == sc + 1, "eating grows by one and scores 1")
	s.food[a["body"][0] + Vector2i.UP] = 3
	s.step({})
	t.check(int(a["score"]) == sc + 4, "golden food scores 3")
	# wall crash -> food, respawn as ghost
	var w := _sim(2)
	w.food.clear()
	var b: Dictionary = w.snakes[0]
	b["dir"] = 1
	for i in 10:
		w.step({})
	t.check(not b["alive"] and w.food.size() >= 1, "running into the wall crashes; the body becomes food")
	for i in SnakeArenaSim.RESPAWN_TICKS:
		w.step({})
	t.check(b["alive"] and int(b["ghost"]) > 0 and (b["body"] as Array).size() == SnakeArenaSim.START_LEN, "back after 2 s as a ghost, short again")
	# bump into another body: +5 for its owner
	var k := _sim(2)
	k.food.clear()
	var p0: Dictionary = k.snakes[0]
	var p1: Dictionary = k.snakes[1]
	p0["ghost"] = 0
	p1["ghost"] = 0
	p1["body"] = [Vector2i(10, 6), Vector2i(10, 7), Vector2i(10, 8), Vector2i(10, 9)]
	p1["dir"] = 1
	p0["body"] = [Vector2i(9, 7), Vector2i(8, 7), Vector2i(7, 7), Vector2i(6, 7)]
	p0["dir"] = 2
	k.step({})
	t.check(not p0["alive"] and p1["alive"] and int(p1["score"]) == SnakeArenaSim.KILL_POINTS, "bumping into another snake's body crashes you and gives it +5")
	p0["alive"] = true
	p0["ghost"] = SnakeArenaSim.GHOST_TICKS
	p0["body"] = [Vector2i(9, 5), Vector2i(8, 5), Vector2i(7, 5), Vector2i(6, 5)]
	p0["dir"] = 2
	k.step({})
	t.check(p0["alive"], "a ghost passes through bodies")
	# head-on: both crash, nobody scores
	var ho := _sim(2)
	ho.food.clear()
	ho.snakes[0]["ghost"] = 0
	ho.snakes[1]["ghost"] = 0
	ho.snakes[0]["body"] = [Vector2i(10, 10), Vector2i(9, 10), Vector2i(8, 10), Vector2i(7, 10)]
	ho.snakes[0]["dir"] = 2
	ho.snakes[1]["body"] = [Vector2i(12, 10), Vector2i(13, 10), Vector2i(14, 10), Vector2i(15, 10)]
	ho.snakes[1]["dir"] = 4
	ho.step({})
	t.check(not ho.snakes[0]["alive"] and not ho.snakes[1]["alive"] and ho.snakes[0]["score"] == 0 and ho.snakes[1]["score"] == 0, "head-on: both crash, no points")
	# leaving, end, winners
	var e := _sim(3)
	e.remove_player("p2")
	t.check(e.snakes[2]["gone"] and not e.snakes[2]["alive"], "a player who leaves is taken out")
	e.snakes[0]["score"] = 7
	e.snakes[1]["score"] = 7
	e.snakes[2]["score"] = 50
	e.tick = SnakeArenaSim.ROUND_TICKS - 1
	e.step({})
	t.check(e.over and e.result()["winners"] == ["p0", "p1"], "after 2 minutes the most points win (ties share; a player who left can't win)")
	t.check(e.result()["scores"]["p2"] == 50, "scores reported for everyone")
	# determinism with bots
	var d1 := _bot_game(4, 5, 400)
	var d2 := _bot_game(4, 5, 400)
	t.check(d1 == d2, "same seed and inputs = same arena (deterministic)")
	t.check(d1 != _bot_game(4, 6, 400), "another seed = another arena")


func _bot_game(n: int, seed_: int, ticks: int) -> String:
	var s := _sim(n, seed_)
	for i in ticks:
		var ins := {}
		for q in s.snakes:
			ins[q["uid"]] = s.bot_input(q["uid"])
		s.step(ins)
	return JSON.stringify(s.view())


func _snapshots(t) -> void:
	t.section("Snake arena: snapshots")
	var host := _sim(6, 21)
	var guest := _sim(6, 21)
	var sizes: Array = []
	var same := true
	for i in 200:
		var ins := {}
		for q in host.snakes:
			ins[q["uid"]] = host.bot_input(q["uid"])
		host.step(ins)
		var txt := host.encode()
		sizes.append(txt.length())
		var v := guest.decode(txt)
		if v.is_empty() or JSON.stringify(v["snakes"]) != JSON.stringify(host.view()["snakes"]):
			same = false
	t.check(same, "200 ticks: every decoded snapshot equals the host's arena (keyframes and deltas)")
	var avg := 0.0
	for z in sizes:
		avg += z
	avg /= sizes.size()
	t.check(sizes.max() <= 1600, "largest snapshot %d chars fits the rules' 1600" % sizes.max())
	t.check(avg < 260, "average snapshot %.0f chars for 6 snakes (~%d bytes/s at 8 a second)" % [avg, int(avg * 8)])
	# losing up to 2 snapshots in a row is covered by the 3 heads
	var g2 := _sim(6, 21)
	var host2 := _sim(6, 21)
	var ok := true
	var skipped := 0
	for i in 120:
		var ins := {}
		for q in host2.snakes:
			ins[q["uid"]] = host2.bot_input(q["uid"])
		host2.step(ins)
		var txt := host2.encode()
		if i % 5 == 3 or i % 5 == 4:
			skipped += 1
			continue
		var v := g2.decode(txt)
		if v.is_empty() or JSON.stringify(v["snakes"]) != JSON.stringify(host2.view()["snakes"]):
			ok = false
	t.check(ok, "2 of every 5 snapshots lost: the guest still rebuilds every body exactly (%d lost)" % skipped)
	var g3 := _sim(2, 3)
	t.check(g3.decode("garbage!!").is_empty() and g3.decode("").is_empty(), "a damaged snapshot is ignored")


func _network(t) -> void:
	t.section("Snake arena: host and 5 guests over a lossy network")
	var res := OnlineKit.wire_match(func(): return SnakeArenaSim.new(), OnlineKit.roster(6), 77, 0, 20000, 8, 6, 9)
	var host: RaRealtime = res["host"]
	t.check(host.sim.over, "the match ran to the end (%d frames, %d snapshots)" % [res["frames"], res["snaps"]])
	var hv: Dictionary = host.sim.view()
	var all_same := true
	for g in res["guests"]:
		var gv: Dictionary = g.interp.frames[-1][1]
		if JSON.stringify(gv["snakes"]) != JSON.stringify(hv["snakes"]):
			all_same = false
	t.check(all_same, "every guest ends on exactly the host's arena and scores")
	var gr: RaRealtime = res["guests"][0]
	t.check(gr.snaps_in > res["snaps"] * 0.6, "guests used %d of %d snapshots (every 9th lost, late ones dropped)" % [gr.snaps_in, res["snaps"]])
	var kbps := float(res["bytes"]) / (float(SnakeArenaSim.ROUND_TICKS) / SnakeArenaSim.TICK_HZ) / 1024.0
	t.check(kbps < 3.0, "host upload %.2f KB/s for a 6-snake arena (each guest downloads the same)" % kbps)
	t.check(host.gate.last.size() == 5, "the host took inputs from all 5 guests (stale resends dropped by the gate)")


func _screen(t) -> void:
	t.section("Snake arena: match screen (practice vs bots)")
	var win: Vector2i = t.get_window().size
	t.get_window().size = Vector2i(360, 780)
	await t.wait(0.2)
	var scr = await t.goto_and_wait(SCREEN, {"game_id": "snake_evolution", "preview": true, "bots": 5})
	await t.wait(1.5)
	t.check(scr.sim is SnakeArenaSim and scr.sim.snakes.size() == 6 and scr.sim.tick > 4, "arena running with 5 bots (tick %d)" % scr.sim.tick)
	t.check(t.find(scr, "Scores").get_child_count() == 6, "6 score chips")
	var before: int = scr.turns
	scr.pad.press_dir(1)
	scr.pad.release_dir()
	scr.pad.press_dir(4)
	t.check(scr.turns == before + 2 and scr.my_input().ends_with("14"), "d-pad presses become queued turns in the input")
	t.check_buttons_wired(scr, "snake match")
	OnlineKit.check_fit(t, scr, "snake match")
	await OnlineKit.shot(t, "online_snake_match_360")
	scr.sim.tick = SnakeArenaSim.ROUND_TICKS - 2
	await t.wait(0.6)
	t.check(scr.ended and Router.top_modal() != null and Router.top_modal().name == "ResultModal", "time up: the result shows")
	t.check(t.modal_button("Play again") != null and t.modal_button("Back") != null, "result: Play again and Back")
	Router.close_all_modals()
	t.get_window().size = win
	await t.goto_and_wait(Router.MAIN_MENU)
