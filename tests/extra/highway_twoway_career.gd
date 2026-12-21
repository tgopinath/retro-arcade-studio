extends RefCounted
## Retro Highway: Two-way mode, the 12-vehicle garage and the 30-mission career.

const ID := "retro_highway"
const Career := preload("res://games/retro_highway/highway_career.gd")
const DT := 1.0 / 60.0


func run(t) -> void:
	SaveManager.section("difficulty").erase(ID)
	Career.reset()
	await _two_way(t)
	await _career(t)
	await _garage(t)
	Career.reset()


## True when one car in every lane sits inside a band shorter than `gap` px,
## i.e. the road is walled off.
func _walled(g, gap: float) -> bool:
	var by_lane: Array = [[], [], [], []]
	for c in g.traffic:
		by_lane[int(c.lane)].append(float(c.y))
	for y0 in by_lane[0]:
		for y1 in by_lane[1]:
			if absf(y1 - y0) >= gap:
				continue
			for y2 in by_lane[2]:
				for y3 in by_lane[3]:
					var lo := minf(minf(y0, y1), minf(y2, y3))
					var hi := maxf(maxf(y0, y1), maxf(y2, y3))
					if hi - lo < gap:
						return true
	return false


func _two_way(t) -> void:
	t.section("Retro Highway: Two-way traffic")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_twoway") != null and t.find(hub, "Mode_career") != null, "hub offers Two-way and Career")
	var g = await t.start_game(ID, "twoway")
	t.check(g.rule == "twoway" and g.is_oncoming(0) and g.is_oncoming(1) and not g.is_oncoming(2) and not g.is_oncoming(3),
		"the two left lanes carry oncoming traffic")
	g.set_process(false)           # drive the simulation by hand from here
	g.invuln = 1e9
	g.traffic.clear()
	g.distance = 6000.0            # full traffic density
	var onc_ok := true
	var lanes_seen := {}
	var n_cars := 0
	for k in 40:
		g._spawn_gap = 1e9
		g._step_traffic(0.4)
		g._spawn_row()
		for c in g.traffic:
			if c.has("seen"):
				continue
			c["seen"] = true
			n_cars += 1
			lanes_seen[int(c.lane)] = true
			if bool(c.get("onc", false)) != (int(c.lane) < 2) or c.kind == "swerver":
				onc_ok = false
	t.check(onc_ok and lanes_seen.size() == 4, "the spawner fills all four lanes; left-lane cars are oncoming, no swervers (%d cars)" % n_cars)

	# Oncoming cars close in faster than same-way cars.
	g.traffic.clear()
	g.traffic.append({"lane": 0, "x": g._lane_x(0), "y": -400.0, "kind": "car", "color": Color.WHITE, "speed": 300.0, "near_done": true, "t": 9.0, "onc": true})
	g.traffic.append({"lane": 3, "x": g._lane_x(3), "y": -400.0, "kind": "car", "color": Color.WHITE, "speed": 300.0, "near_done": true, "t": 9.0, "onc": false})
	g._spawn_gap = 1e9
	g.speed = 600.0
	g._step_traffic(0.1)
	var dy_onc: float = g.traffic[0].y + 400.0
	var dy_same: float = g.traffic[1].y + 400.0
	t.check(is_equal_approx(dy_onc, 90.0) and is_equal_approx(dy_same, 30.0), "closing speed: oncoming = yours + theirs, same-way = yours - theirs (%.0f vs %.0f px)" % [dy_onc, dy_same])

	# Long run on the real spawner: never four lanes walled off.
	g.traffic.clear()
	g._spawn_gap = 0.0
	var walls := 0
	var spawned_onc := 0
	var spawned_same := 0
	for step in 6000:
		g.speed = 900.0 if (step / 400) % 2 == 1 else 560.0     # boosting on and off
		g._step_traffic(DT)
		for c in g.traffic:
			if not c.has("seen"):
				c["seen"] = true
				if c.onc:
					spawned_onc += 1
				else:
					spawned_same += 1
		if _walled(g, g.car_len * (g.WALL_GAP - 0.2)):
			walls += 1
	t.check(spawned_onc >= 40 and spawned_same >= 40, "100 s of heavy two-way traffic spawned (%d oncoming, %d same-way)" % [spawned_onc, spawned_same])
	t.check(walls == 0, "the road is never blocked in all four lanes (%d blocked frames)" % walls)

	# The spawner refuses a car that would complete a wall.
	g.traffic.clear()
	for l in 3:
		g.traffic.append({"lane": l, "x": g._lane_x(l), "y": -300.0, "kind": "car", "color": Color.WHITE, "speed": 300.0, "near_done": true, "t": 9.0, "onc": g.is_oncoming(l)})
	var cand := {"lane": 3, "x": g._lane_x(3), "y": -300.0, "kind": "car", "speed": 300.0, "onc": false}
	t.check(g.would_wall(cand), "a car that would close the last open lane is not spawned")
	cand.y = -300.0 - g.car_len * 30.0
	g.traffic.remove_at(0)
	t.check(not g.would_wall(cand), "a car with an open lane elsewhere is allowed")

	# Bonus: double distance points in oncoming lanes.
	g.traffic.clear()
	g._spawn_gap = 1e9
	g._coin_gap = 1e9
	g.input.holding = false
	g.player_lane = 3
	g.player_x = g._lane_x(3)
	for k in 30:
		g._game_update(DT)
	var s0: int = g.score
	var m0: int = g._scored_m
	var on0: float = g.oncoming_m
	for k in 120:
		g._game_update(DT)
	var rate_same := float(g.score - s0) / float(maxi(1, g._scored_m - m0))
	t.check(is_equal_approx(g.oncoming_m, on0), "no oncoming metres counted in a same-way lane")
	g.player_lane = 0
	g.player_x = g._lane_x(0)
	s0 = g.score
	m0 = g._scored_m
	for k in 120:
		g._game_update(DT)
	var rate_onc := float(g.score - s0) / float(maxi(1, g._scored_m - m0))
	t.check(g.oncoming_m > on0 + 10.0 and g.in_oncoming_lane(), "metres in the oncoming lanes are counted (%d m)" % int(g.oncoming_m))
	t.check(rate_onc > rate_same * 1.8, "oncoming lanes score double distance points (%.2f vs %.2f per m)" % [rate_onc, rate_same])
	# Near miss in an oncoming lane: +100 instead of +50.
	g.invuln = 0.0
	g.shield = 0
	g.traffic.append({"lane": 1, "x": g._lane_x(1), "y": g.player_y - g.car_len * 2.0, "kind": "car", "color": Color.WHITE, "speed": 200.0, "near_done": false, "t": 9.0, "onc": true})
	var n0: int = g.near
	var sc0: int = g.score
	for k in 120:
		g._game_update(DT)
		if g.near > n0:
			break
	t.check(g.near == n0 + 1 and g.score - sc0 >= g.ONCOMING_NEAR and g.state == BaseGame.State.PLAYING, "a head-on near miss scores +%d (+%d)" % [g.ONCOMING_NEAR, g.score - sc0])
	g.player_lane = 3
	for k in 40:
		g._game_update(DT)
	g.traffic.append({"lane": 2, "x": g._lane_x(2), "y": g.player_y - g.car_len * 2.0, "kind": "car", "color": Color.WHITE, "speed": 200.0, "near_done": false, "t": 9.0, "onc": false})
	n0 = g.near
	sc0 = g.score
	for k in 400:
		g._game_update(DT)
		if g.near > n0:
			break
	t.check(g.near == n0 + 1 and g.score - sc0 < g.ONCOMING_NEAR, "a same-way near miss keeps the normal +%d (+%d)" % [g.NEAR_BONUS, g.score - sc0])
	var rs: Dictionary = g._run_stats()
	t.check(int(rs.oncoming) == int(g.oncoming_m) and Achievements.stat(ID, "best_oncoming") >= int(g.oncoming_m), "oncoming metres reported to missions and achievements")
	g.queue_redraw()
	g.set_process(true)
	await t.wait(0.2)
	await t.shot("highway_08_twoway")
	await t.leave_game()
	g = await t.start_game(ID, "endless")
	t.check(g.rule == "endless" and not g.is_oncoming(0) and not g.in_oncoming_lane(), "other modes have no oncoming lanes")
	await t.leave_game()


func _career(t) -> void:
	t.section("Retro Highway: career")
	t.check(Career.count() >= 30, "career has %d missions" % Career.count())
	var modes := {}
	var ok_defs := true
	var veh_ids: Array = Games.get_game(ID).skin_slot("vehicle").items.map(func(it): return it.id)
	var rewards_vehicle := 0
	for i in range(1, Career.count() + 1):
		var m := Career.mission(i)
		modes[m.mode] = true
		if int(m.goal) <= 0 or int(m.coins) <= 0 or str(m.title) == "" or not m.stat in ["distance", "near", "coins_run", "oncoming", "trial_finish", "trial_spare"]:
			ok_defs = false
		if m.has("vehicle"):
			rewards_vehicle += 1
			if not m.vehicle in veh_ids:
				ok_defs = false
	t.check(ok_defs and modes.size() == 5, "every mission has a goal, a reward and one of the 5 modes (%s)" % str(modes.keys()))
	t.check(rewards_vehicle == 3 and Career.mission(10).has("vehicle") and Career.mission(30).has("vehicle"), "every 10th mission also rewards a vehicle")
	t.check(int(Career.mission(Career.count()).coins) > int(Career.mission(1).coins) * 5, "rewards grow through the career")
	t.check(Career.MISSIONS[0].title == "First lap" and Career.MISSIONS[5].mode == "trial" and Career.MISSIONS[29].title == "Highway king", "missions are in a fixed order")
	t.check(Career.done() == 0 and Career.current() == 1 and Career.is_open(1) and not Career.is_open(2), "a new career starts at mission 1 with the rest locked")
	t.check(Career.complete(3).is_empty() and Career.done() == 0, "missions can't be completed out of order")

	# Hub card -> career list
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.press(t.find(hub, "Mode_career"))
	await t.until(func(): return t.scene() is BaseGame and not Router._busy, 3.0)
	await t.wait(0.4)
	var host = t.scene()
	t.check(host is BaseGame and host.hosting and host._host != null, "the Career card opens the mission list")
	var scr = host._host
	var rows := 0
	for i in range(1, Career.count() + 1):
		if t.find(scr, "Career_%d" % i) != null:
			rows += 1
	t.check(rows == Career.count(), "the list shows all %d missions" % rows)
	t.check(t.find(scr, "CareerPlay_1") != null and t.find(scr, "CareerPlay_2") == null, "only the next mission can be played")
	t.check(str(t.find(scr, "CareerCount").text).begins_with("0 / 30"), "progress shows 0 / 30")
	t.check_buttons_wired(scr, "career list")
	await t.shot("highway_09_career")

	# Play mission 1 (Endless, 500 m)
	var coins0 := Economy.coins
	scr.play(1)
	await t.until(func(): return t.scene() is BaseGame and not t.scene().hosting and t.scene().state == BaseGame.State.PLAYING, 5.0)
	var g = t.scene()
	t.check(g.career_n == 1 and g.rule == "endless" and not g.record_score, "mission 1 plays Endless rules, not in high scores")
	g.distance = 450.0
	await t.wait(0.15)
	t.check(g.state == BaseGame.State.PLAYING and Career.done() == 0, "short of the goal the run goes on")
	g.distance = 501.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.career_cleared and Career.done() == 1 and int(g.career_reward.get("coins", 0)) == 30, "reaching the goal clears the mission and pays its reward")
	t.check(Economy.coins >= coins0 + 30, "career reward added to coins")
	await t.until(func(): return Router.top_modal() is GameOverModal, 2.0)
	t.check(Router.top_modal() is GameOverModal and Router.top_modal().result.get("won", false), "a cleared mission is a win")
	t.press(t.find(Router.top_modal(), "Menu"))
	await t.wait(0.4)
	var fin = t.modal_button("Finish")
	if fin:
		t.press(fin)
	await t.until(func(): return t.scene() is BaseGame and t.scene().hosting and not Router._busy, 4.0)
	host = t.scene()
	t.check(host is BaseGame and host.hosting, "Menu returns to the career list")
	scr = host._host
	t.check(t.find(scr, "CareerPlay_2") != null and str(t.find(scr, "CareerCount").text).begins_with("1 / 30"), "the list now shows 1 / 30 and mission 2 open")
	t.check(Career.complete(1).is_empty() and Career.done() == 1, "replaying a cleared mission pays nothing again")
	scr.play(5)
	await t.wait(0.4)
	t.check(t.scene() == host, "a locked mission can't be started")
	Router.back()
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 3.0)
	t.check(Router.current_path.ends_with("game_hub.gd"), "back from the career list returns to the hub")

	# Two-way mission (4: 150 m in oncoming lanes)
	SaveManager.section(Career.SECTION)["done"] = 3
	g = await t.start_game(ID, "career", {"mission": 4})
	t.check(g.rule == "twoway" and g.is_oncoming(0), "mission 4 plays Two-way rules")
	g.oncoming_m = 151.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.career_cleared and Career.done() == 4, "oncoming-metres mission clears")
	await t.leave_game()
	# Time trial missions (6: finish; 14: finish with 10 s spare)
	SaveManager.section(Career.SECTION)["done"] = 5
	g = await t.start_game(ID, "career", {"mission": 6})
	t.check(g.rule == "trial" and g.time_left > 0.0, "mission 6 plays the time trial")
	g.distance = g.TRIAL_LEN + 1.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.trial_finished and g.career_cleared and Career.done() == 6, "finishing the trial clears mission 6")
	await t.leave_game()
	SaveManager.section(Career.SECTION)["done"] = 13
	g = await t.start_game(ID, "career", {"mission": 14})
	g.next_cp = g.TRIAL_LEN       # no checkpoint time on the way to the flag
	g.time_left = 5.0
	g.distance = g.TRIAL_LEN + 1.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.trial_finished and not g.career_cleared and Career.done() == 13, "finishing with too little time left doesn't clear mission 14")
	var lines: Array = g._result_lines()
	t.check(lines.any(func(l): return str(l[0]) == "Mission 14"), "the result card shows mission progress")
	await t.leave_game()
	g = await t.start_game(ID, "career", {"mission": 14})
	g.next_cp = g.TRIAL_LEN
	g.time_left = 25.0
	g.distance = g.TRIAL_LEN + 1.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.career_cleared and Career.done() == 14, "finishing with 10+ s left clears it")
	await t.leave_game()
	# Police mission (13: 6 near misses)
	SaveManager.section(Career.SECTION)["done"] = 12
	g = await t.start_game(ID, "career", {"mission": 13})
	t.check(g.rule == "police" and g.police_gap > 0.0, "mission 13 plays the police chase")
	g.near = 6
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.career_cleared and not g.busted and Career.done() == 13, "near-miss mission clears in the police chase")
	await t.leave_game()

	# Vehicle rewards every 10th mission
	Economy._e["owned"].erase(ID + ":auto")
	SaveManager.section(Career.SECTION)["done"] = 9
	var c9 := Economy.coins
	var r10 := Career.complete(10)
	t.check(str(r10.get("vehicle", "")) == "auto" and Economy.owns(ID, "auto") and Economy.coins == c9 + int(Career.mission(10).coins), "mission 10 unlocks the auto rickshaw and pays coins")
	t.check(Achievements.stat(ID, "career_done") >= 10, "career progress feeds the Career driver award")
	SaveManager.section(Career.SECTION)["done"] = Career.count() - 1
	Economy._e["owned"].erase(ID + ":coach")
	Career.complete(Career.count())
	t.check(Career.done() == Career.count() and Economy.owns(ID, "coach") and Career.is_open(1) and Career.is_open(Career.count()), "the last mission completes the career; every mission stays replayable")
	Career.reset()
	Economy._e["owned"].erase(ID + ":auto")
	Economy._e["owned"].erase(ID + ":coach")


func _garage(t) -> void:
	t.section("Retro Highway: 12-vehicle garage")
	var slot: Dictionary = Games.get_game(ID).skin_slot("vehicle")
	var items: Array = slot.items
	t.check(items.size() >= 12, "garage has %d vehicles" % items.size())
	var ids := {}
	var tuples := {}
	var shapes := {}
	var keys_ok := true
	for it in items:
		ids[it.id] = true
		shapes[it.shape] = true
		var s: Dictionary = it.get("stats", {})
		for k in ["top", "accel", "grip", "w", "len", "armor"]:
			if not s.has(k):
				keys_ok = false
		tuples[str([s.get("top"), s.get("accel"), s.get("grip"), s.get("w"), s.get("len"), s.get("armor")])] = true
	t.check(ids.size() == items.size() and shapes.size() == items.size(), "every vehicle has its own id and body shape")
	t.check(keys_ok and tuples.size() == items.size(), "every vehicle has a full, distinct stat set")
	var drawn: Array = ["coupe", "muscle", "buggy", "van", "super"] + Array(load("res://games/retro_highway/highway_game.gd").SPECIAL_SHAPES)
	t.check(shapes.keys().all(func(sh): return sh in drawn), "every vehicle shape has drawing code")
	t.check(["rickshaw", "cruiser", "taxi", "bus"].all(func(sh): return shapes.has(sh)), "garage includes an auto rickshaw, a cruiser bike, a classic taxi and a coach")
	var brands := ["bajaj", "enfield", "royal", "ambassador", "hindustan", "tata", "mahindra", "maruti", "ashok", "volvo", "honda", "ferrari", "ford", "harley"]
	t.check(items.all(func(it): return brands.all(func(b): return not str(it.name).to_lower().contains(b))), "no real brand names")
	t.check(int(items[0].price) == 0 and items.slice(1).all(func(it): return int(it.price) > 0), "the starter car is free; the rest cost coins")

	var sk = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(items.all(func(it): return t.find(sk, "Item_" + it.id) != null and t.find(sk, "Desc_" + it.id) != null), "skins screen lists every vehicle with its stats")
	await t.shot("highway_10_garage")

	var lane_change := {}
	var top_speed := {}
	for it in items:
		var vid: String = it.id
		if int(it.price) > 0:
			Economy._e["owned"].erase(ID + ":" + vid)
			Economy.spend(Economy.coins)
			var refused := not Economy.buy(ID, vid, int(it.price))
			Economy.add_coins(int(it.price) + 5)
			var before := Economy.coins
			var bought := Economy.buy(ID, vid, int(it.price))
			t.check(refused and bought and Economy.owns(ID, vid) and Economy.coins == before - int(it.price), "%s: locked without coins, unlocked for %d" % [it.name, int(it.price)])
		Economy.equip(ID, "vehicle", vid)
		var g = await t.start_game(ID, "endless")
		var s: Dictionary = it.stats
		var pr: Rect2 = g._player_rect()
		var ok: bool = g._vehicle.id == vid and is_equal_approx(pr.size.x, g.lane_w * float(s.w)) and is_equal_approx(pr.size.y, g.car_len * float(s.len))
		ok = ok and g.shield == Economy.upgrade_level(ID, "armor") + int(s.armor)
		t.check(ok and g.stats.top == s.top and g.stats.grip == s.grip, "%s: equipped stats used (size, shield)" % it.name)
		# Same scripted drive for each: top speed and lane-change speed.
		g.set_process(false)
		g.traffic.clear()
		g._spawn_gap = 1e9
		g.invuln = 1e9
		g.speed = g.BASE_SPEED
		g.distance = 0.0
		for k in 90:
			g._game_update(DT)
		top_speed[vid] = g.speed
		g.player_lane = 1
		g.player_x = g._lane_x(1)
		g._on_swipe(Vector2i.RIGHT)
		for k in 6:
			g._game_update(DT)
		lane_change[vid] = (g.player_x - g._lane_x(1)) / g.lane_w
		g.set_process(true)
		await t.leave_game()
	t.check(top_speed.apex > top_speed.zip and top_speed.zip > top_speed.coach, "top speed and acceleration differ (racer %.0f > coupe %.0f > coach %.0f)" % [top_speed.apex, top_speed.zip, top_speed.coach])
	t.check(lane_change.thumper > lane_change.zip and lane_change.zip > lane_change.coach, "grip changes lane speed (bike %.2f > coupe %.2f > coach %.2f)" % [lane_change.thumper, lane_change.zip, lane_change.coach])
	Economy.equip(ID, "vehicle", "zip")
