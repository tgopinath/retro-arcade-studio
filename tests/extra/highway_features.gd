extends RefCounted
## Retro Highway additions: paint and wheels, time trial, police chase, difficulty.

const ID := "retro_highway"


func run(t) -> void:
	t.section("Retro Highway: paint, wheels, time trial, police, difficulty")
	SaveManager.section("difficulty").erase(ID)
	var g0: GameDescriptor = Games.get_game(ID)
	t.check(not g0.skin_slot("paint").is_empty() and not g0.skin_slot("wheels").is_empty(), "paint and wheel slots exist")
	t.check(Economy.owns(ID, "paint_factory") and Economy.owns(ID, "wheel_std"), "factory paint and standard wheels are free")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_trial") != null and t.find(hub, "Mode_police") != null, "hub offers time trial and police chase")
	var sk = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(sk, "Item_paint_cherry") != null and t.find(sk, "Item_wheel_gold") != null, "skins screen lists paints and wheels")

	var g = await t.start_game(ID, "endless")
	var veh: Array = g._vehicle.colors
	t.check(g.player_colors() == veh, "factory paint keeps the vehicle's colours")
	await t.leave_game()
	Economy.grant(ID, "paint_cherry")
	Economy.equip(ID, "paint", "paint_cherry")
	Economy.grant(ID, "wheel_gold")
	Economy.equip(ID, "wheels", "wheel_gold")
	g = await t.start_game(ID, "endless")
	t.check(g.player_colors()[0] == "#ff3d5a", "equipped paint colours the car")
	t.check(str(g._wheels.get("style", "")) == "rim", "equipped wheels are used")
	await t.wait(0.3)
	await t.shot("highway_06_paint")
	await t.leave_game()
	Economy.equip(ID, "paint", "paint_factory")
	Economy.equip(ID, "wheels", "wheel_std")

	# Time trial
	g = await t.start_game(ID, "trial")
	var t0: float = g.time_left
	await t.wait(0.5)
	t.check(g.time_left < t0, "the trial clock runs down")
	g.distance = g.TRIAL_CP + 1.0
	var t1: float = g.time_left
	await t.wait(0.1)
	t.check(g.time_left > t1 + 5.0 and g.next_cp == g.TRIAL_CP * 2, "a checkpoint gate adds time")
	g.shield = 0
	g.invuln = 0.0
	g.traffic.append({"lane": g.player_lane, "x": g.player_x, "y": g.player_y - g.car_len * 0.3, "kind": "car", "color": Color.WHITE, "speed": 0.0, "near_done": true, "t": 9.0})
	var t2: float = g.time_left
	await t.wait(0.15)
	t.check(g.state == BaseGame.State.PLAYING and g.time_left < t2 - 4.0, "a crash costs time instead of ending the trial")
	g.distance = g.TRIAL_LEN + 1.0
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.trial_finished and g.score >= 2000, "reaching the flag finishes with a time bonus (%d)" % g.score)
	t.check(g._run_stats().trial_finish == 1, "trial finish reported for missions")
	await t.until(func(): return Router.top_modal() is GameOverModal, 2.0)
	t.check(Scores.best(ID, "trial") == g.score, "trial has its own score table")
	await t.leave_game()
	g = await t.start_game(ID, "trial")
	g.time_left = 0.05
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(not g.trial_finished and g.score < 2000, "running out of time ends the trial without the bonus")
	await t.leave_game()

	# Police chase
	g = await t.start_game(ID, "police")
	var gap0: float = g.police_gap
	await t.wait(0.5)
	t.check(g.police_gap < gap0, "the patrol car closes in")
	g.traffic.clear()
	g.shield = 0
	var nl: int = 1 if g.player_lane == 0 else g.player_lane - 1
	g.traffic.append({"lane": nl, "x": g._lane_x(nl), "y": g.player_y - g.car_len * 1.2, "kind": "car", "color": Color.WHITE, "speed": 0.0, "near_done": false, "t": 9.0})
	var gap1: float = g.police_gap
	await t.until(func(): return g.near > 0, 2.0)
	t.check(g.police_gap > gap1 + 4.0, "a near miss pulls away from the police")
	await t.shot("highway_07_police")
	g.police_gap = 0.01
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.busted, "caught by the police = busted")
	await t.leave_game()

	# Difficulty
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "trial")
	var hard_t: float = g.time_left
	t.check(g.mode_key() == "trial@hard", "hard trial has its own table")
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "trial")
	t.check(g.time_left > hard_t, "easy trial starts with more time")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
