extends RefCounted
## Circus Jump golden tickets: placement, determinism, pickup, counts, level
## select and the all-tickets-in-an-act reward. Tickets are never required.

const ID := "circus_jump"
const Tickets := preload("res://games/circus_jump/circus_tickets.gd")
## A tap jump tops out ~131 px up and the pickup box reaches ~102 px above
## the feet, so anything higher than this needs more than the main path gives.
const TAP_REACH := 233.0


func run(t) -> void:
	t.section("Circus Jump: golden tickets")
	SaveManager.section("difficulty").erase(ID)
	Tickets.reset()
	t.check(Games.get_game(ID).level_extras != "", "circus registers its level-select extras")
	Progression.complete(ID, 1, 1, 40)
	Progression.complete(ID, 2, 1, 40)

	# Placement: 3 per level, deterministic, off the main path, for all 40 levels.
	var g = await t.start_game(ID, "levels", {"level": 1})
	g.set_process(false)
	var all_three := true
	var same := true
	var sorted_ok := true
	var off_path := true
	var clear_of_items := true
	var before_flag := true
	var layouts := {}
	var bad := []
	for lv in range(1, 41):
		g.level = lv
		g.act = (lv - 1) % 5
		g.round_n = (lv - 1) / 5
		g._build_act()
		var a: Array = g.tickets.map(func(tk): return [tk.pos, tk.idx])
		g._build_act()
		var b: Array = g.tickets.map(func(tk): return [tk.pos, tk.idx])
		layouts[lv] = str(a)
		if g.tickets.size() != 3:
			all_three = false
		if str(a) != str(b):
			same = false
		for i in g.tickets.size():
			var tk: Dictionary = g.tickets[i]
			if int(tk.idx) != i or (i > 0 and tk.pos.x < g.tickets[i - 1].pos.x):
				sorted_ok = false
			if g.act != 4 and tk.pos.x >= g.finish_x:
				before_flag = false
			var below := _surface_below(g, tk.pos)
			if below - tk.pos.y < TAP_REACH:
				off_path = false
				bad.append("L%d#%d %.0f" % [lv, i, below - tk.pos.y])
			for st in g.stars:
				if st.distance_to(tk.pos) < 80.0:
					clear_of_items = false
			for p in g.powerups:
				if p.pos.distance_to(tk.pos) < 80.0:
					clear_of_items = false
	t.check(all_three, "every one of the 40 levels hides 3 golden tickets")
	t.check(same, "ticket placement is deterministic per level")
	t.check(sorted_ok and before_flag, "tickets are numbered left to right and sit before the finish flag")
	t.check(off_path, "every ticket is above tap-jump reach, off the main path %s" % str(bad))
	t.check(clear_of_items, "tickets don't overlap stars or power-ups")
	t.check(layouts[1] != layouts[6] and layouts[3] != layouts[8], "the same act places its tickets differently from round to round")
	g.set_process(true)
	await t.leave_game()

	# Only levels place tickets (practice, grand show, daily and test layouts don't).
	g = await t.start_game(ID, "practice")
	t.check(g.tickets.is_empty(), "practice has no tickets")
	await t.leave_game()
	g = await t.start_game(ID, "time")
	t.check(g.tickets.is_empty(), "the grand show has no tickets")
	await t.leave_game()
	g = await t.start_game(ID, "test", {"act": 1})
	t.check(g.tickets.is_empty(), "test layouts stay ticket free unless asked")
	await t.leave_game()

	# Pickup, saving and ghosts on the hoops act (level 3).
	g = await t.start_game(ID, "levels", {"level": 3})
	var tk: Dictionary = g.tickets[1]
	var s0: int = g.score
	g.run_speed = 0.0
	g.hazards.clear()
	g.px = tk.pos.x
	g.py = tk.pos.y + 40.0
	g.on_surface = -1
	g.vy = 0.0
	await t.until(func(): return g.run_tickets > 0, 1.0)
	t.check(g.run_tickets == 1 and tk.got and g.score >= s0 + g.TICKET_SCORE, "touching a ticket collects it (+%d)" % (g.score - s0))
	t.check(Tickets.has(3, 1) and Tickets.count(3) == 1 and Tickets.total() == 1, "the ticket is saved for that level at once")
	t.check(g._run_stats().tickets == 1 and g._result_lines().any(func(l): return str(l[0]) == "Golden tickets"), "run stats and the result card count tickets")
	g._build_act()
	t.check(g.tickets[1].got and not g.tickets[0].got and not g.tickets[2].got, "after a retry the found ticket shows as an outline, the others are still there")
	g.run_speed = 0.0
	g.hazards.clear()
	g.px = g.tickets[1].pos.x
	g.py = g.tickets[1].pos.y + 40.0
	g.on_surface = -1
	g.vy = 0.0
	await t.wait(0.2)
	t.check(g.run_tickets == 1 and Tickets.count(3) == 1, "a found ticket can't be collected twice")
	await t.shot("circus_09_ticket")
	await t.leave_game()

	# Dodge act: tickets drift in like the stars.
	Progression.complete(ID, 3, 1, 40)
	Progression.complete(ID, 4, 1, 40)
	g = await t.start_game(ID, "levels", {"level": 5})
	var x0: float = g.tickets[0].pos.x
	await t.wait(0.3)
	t.check(g.act == 4 and g.tickets.size() == 3 and g.tickets[0].pos.x < x0, "dodge tickets drift in from the right")
	await t.leave_game()

	# Tickets are never needed: the autopilot clears acts with them in place,
	# and finishing a level without them still clears it.
	for a in [0, 2]:
		g = await t.start_game(ID, "test", {"act": a, "tickets": true})
		t.check(g.tickets.size() == 3, "act %d test layout with tickets" % a)
		var lives0: int = g.lives
		await t.until(func(): return t.circus_bot(g), 40.0)
		g.input.holding = false
		t.check(g.state == BaseGame.State.OVER and g.lives == lives0, "autopilot still clears act %d without the tickets %s" % [a, g.last_fail])
		await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 4})
	t.check(Tickets.count(4) == 0, "level 4 has no tickets found")
	g._act_complete()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(Progression.is_unlocked(ID, 5) and Router.top_modal().result.get("won", false), "a level clears with no tickets collected")
	await t.leave_game()

	# Level select shows per-level and total counts.
	var ls = await t.goto_and_wait("res://framework/ui/screens/level_select_screen.gd", {"game_id": ID})
	var sm = t.find(ls, "LevelExtrasSummary")
	t.check(sm != null and str(sm.text).contains("1 / 120"), "level select shows the ticket total (%s)" % (sm.text if sm else "missing"))
	var n3 = t.find(ls, "LevelNote_3")
	var n1 = t.find(ls, "LevelNote_1")
	t.check(n3 != null and str(n3.text) == "Tickets 1/3" and n1 != null and str(n1.text) == "Tickets 0/3", "each open level shows its own ticket count")
	t.check(t.find(ls, "LevelNote_40") == null, "locked levels don't show counts")
	await t.shot("circus_10_level_select")
	var other = await t.goto_and_wait("res://framework/ui/screens/level_select_screen.gd", {"game_id": "brick_breaker"})
	t.check(t.find(other, "LevelExtrasSummary") == null and t.find(other, "LevelNote_1") == null, "games without extras keep the plain level select")

	# All 24 tickets of one act pay a one-time reward.
	Tickets.reset()
	var lvls: Array = Tickets.act_levels(2)
	t.check(lvls.size() == 8 and lvls[0] == 3 and lvls[7] == 38 and Tickets.act_max() == 24, "an act spans 8 levels and 24 tickets")
	var paid := 0
	for lv in lvls:
		for i in 3:
			if lv == lvls.back() and i == 2:
				continue
			paid += int(Tickets.collect(lv, i).act_reward)
	t.check(paid == 0 and Tickets.act_count(2) == 23 and not Tickets.act_rewarded(2), "23 of 24 tickets: no act reward yet")
	var c0 := Economy.coins
	var res: Dictionary = Tickets.collect(lvls.back(), 2)
	# (the Golden pass award may pay its own coins on top)
	t.check(res.new and int(res.act_reward) == Tickets.ACT_REWARD and Economy.coins >= c0 + Tickets.ACT_REWARD and Tickets.act_rewarded(2), "the 24th ticket of an act pays %d coins (+%d)" % [Tickets.ACT_REWARD, Economy.coins - c0])
	t.check(Achievements.stat(ID, "ticket_acts") >= 1 and Achievements.is_unlocked(ID, "ticket_act"), "the Golden pass award unlocks")
	var c1 := Economy.coins
	var again: Dictionary = Tickets.collect(lvls.back(), 2)
	t.check(not again.new and int(again.act_reward) == 0 and Economy.coins == c1, "the act reward is paid only once")
	Tickets.collect(lvls[0], 0)
	t.check(Economy.coins == c1, "re-collecting other tickets of a finished act pays nothing")
	t.check(Tickets.summary(ID).contains("24 / 120") and Tickets.summary(ID).contains("1 / 5"), "summary shows total and full acts (%s)" % Tickets.summary(ID))
	t.check(Tickets.act_count(0) == 0 and Tickets.count(1) == 0, "other acts are untouched")
	# In-game pickup of an act's last ticket shows the reward.
	Tickets.reset()
	for lv in Tickets.act_levels(2):
		for i in 3:
			if not (lv == 3 and i == 0):
				Tickets.collect(lv, i)
	c0 = Economy.coins
	g = await t.start_game(ID, "levels", {"level": 3})
	t.check(not g.tickets[0].got and g.tickets[2].got, "only the missing ticket is collectable")
	g.run_speed = 0.0
	g.hazards.clear()
	g.px = g.tickets[0].pos.x
	g.py = g.tickets[0].pos.y + 40.0
	g.on_surface = -1
	g.vy = 0.0
	await t.until(func(): return g.run_tickets > 0, 1.0)
	t.check(Tickets.act_rewarded(2) and Economy.coins >= c0 + Tickets.ACT_REWARD, "collecting the last ticket in play pays the act reward")
	await t.leave_game()
	Tickets.reset()


## Height (screen y) of the surface under a ticket, using resting positions for
## moving platforms. The floor line is the fallback.
func _surface_below(g, p: Vector2) -> float:
	var best: float = g.gy
	for s in g.surfaces:
		var x0: float = s.base_x if s.kind == "platform" else s.x0
		var x1: float = x0 + (s.x1 - s.x0)
		if p.x >= x0 - 40.0 and p.x <= x1 + 40.0 and s.base_y > p.y:
			best = minf(best, s.base_y)
	return best
