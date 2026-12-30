extends RefCounted
## Balloon Pop sky events (games/balloon_pop/balloon_events.gd) and the shared
## WeekClock: ISO weeks, the weekly rotation (same event for the same date on
## every device), countdowns, rewards paid once per week, badges, each event's
## rules in a real run, and the events screen. Run alone with: -- --only=balloon

const Events := preload("res://games/balloon_pop/balloon_events.gd")
const ID := "balloon_pop"


func run(t) -> void:
	t.section("Week clock")
	var iso := func(d: String) -> String: return WeekClock.iso_week(d).key
	t.check(iso.call("2026-12-30") == "2026-W53", "2026-12-30 is in 2026-W53 (%s)" % iso.call("2026-12-30"))
	t.check(iso.call("2027-01-03") == "2026-W53" and iso.call("2027-01-04") == "2027-W01", "Sunday 3 Jan 2027 still in W53, Monday 4 Jan starts 2027-W01")
	t.check(iso.call("2024-12-30") == "2025-W01" and iso.call("2021-01-03") == "2020-W53" and iso.call("2026-01-01") == "2026-W01", "ISO year boundaries (2024-12-30, 2021-01-03, 2026-01-01)")
	t.check(WeekClock.weekday("2026-12-28") == 0 and WeekClock.weekday("2027-01-03") == 6, "weekday: Monday 0 .. Sunday 6")
	t.check(WeekClock.monday("2027-01-03") == "2026-12-28" and WeekClock.monday("2026-12-28") == "2026-12-28", "monday() of a week")
	var wk_ok := true
	for k in 800:
		var d := WeekClock.date_of(WeekClock.day_index("2025-01-01") + k)
		var a: Dictionary = WeekClock.iso_week(d)
		if a.week < 1 or a.week > 53 or WeekClock.iso_week(WeekClock.monday(d)).key != a.key:
			wk_ok = false
	t.check(wk_ok, "800 days: week numbers 1-53 and every day shares its Monday's key")
	WeekClock.now_override = "2026-12-28 00:00:00"
	t.check(WeekClock.seconds_left() == 7 * 86400, "Monday 00:00: a full week left (%d)" % WeekClock.seconds_left())
	WeekClock.now_override = "2027-01-03 23:59:30"
	t.check(WeekClock.seconds_left() == 30, "Sunday 23:59:30: 30 s left (%d)" % WeekClock.seconds_left())
	t.check(WeekClock.countdown_text(3 * 86400 + 4 * 3600 + 12 * 60 + 9) == "3d 04:12:09" and WeekClock.countdown_text(59) == "00:00:59" and WeekClock.countdown_text(-5) == "00:00:00", "countdown text")
	t.check(WeekClock.stable_hash("ra-block-cup@2026-W53") == 468460725 and WeekClock.stable_hash("bb-lotd@2026-12-30") == 1721840049, "stable hash matches FNV-1a computed outside Godot")

	t.section("Sky events: rotation")
	t.check(Events.EVENTS.size() >= 5, "%d events" % Events.EVENTS.size())
	var ids := {}
	for e in Events.EVENTS:
		ids[e.id] = true
		var goals: Array = e.goals
		t.check(not e.rules.is_empty() and goals.size() == 3 and goals[0] < goals[1] and goals[1] < goals[2] and str(e.badge) != "" and str(e.title) != "",
			"%s: rules, rising reward tiers and a badge" % e.id)
	t.check(ids.size() == Events.EVENTS.size(), "event ids are unique")
	var same := true
	var mon := WeekClock.day_index("2026-12-28")
	var first: Dictionary = Events.event_for("2026-12-28")
	for k in 7:
		if Events.event_for(WeekClock.date_of(mon + k)).id != first.id:
			same = false
	t.check(same, "the same event all week, Monday to Sunday (%s)" % first.id)
	t.check(Events.event_for("2027-01-04").id != first.id, "a new event on Monday")
	t.check(Events.event_for("2026-12-30").week == "2026-W53" and first.starts == "2026-12-28" and first.ends == "2027-01-04", "week key, start and end dates")
	WeekClock.now_override = "2026-12-30 00:00:01"
	var a1: String = Events.event_for().id
	WeekClock.now_override = "2026-12-30 23:59:59"
	t.check(Events.event_for().id == a1 and a1 == first.id, "time of day doesn't matter, only the date")
	var cycle := {}
	for k in Events.EVENTS.size():
		cycle[Events.event_for(WeekClock.date_of(mon + 7 * k)).id] = true
	t.check(cycle.size() == Events.EVENTS.size(), "every event comes round once in %d weeks" % Events.EVENTS.size())
	var count := {}
	for k in 52 * 10:
		var id: String = Events.event_for(WeekClock.date_of(mon + 7 * k)).id
		count[id] = int(count.get(id, 0)) + 1
	var fair := true
	for id in count:
		if absi(int(count[id]) - 520 / Events.EVENTS.size()) > 1:
			fair = false
	t.check(fair, "10 years: each event runs equally often %s" % str(count))
	var again := true
	for k in 200:
		var d := WeekClock.date_of(mon + k * 3)
		if Events.event_for(d) != Events.event_for(d):
			again = false
	t.check(again, "deterministic: the same date always gives the same event")
	var sched := Events.schedule(5, "2026-12-30")
	var sched_ok := sched.size() == 5
	for k in sched.size():
		if WeekClock.day_index(sched[k].starts) != mon + 7 * k or WeekClock.weekday(sched[k].starts) != 0:
			sched_ok = false
	t.check(sched_ok and sched[0].id == first.id, "schedule: this week then the next 4, each starting on a Monday")
	WeekClock.now_override = "2026-12-30 12:00:00"
	t.check(Events.for_run("kite").id == "kite" and Events.for_run("kite").week == "2026-W53" and Events.for_run("nope").id == first.id, "a run's event: explicit id or this week's")

	t.section("Sky events: rewards and badges")
	SaveManager.section("balloon_events").clear()
	var c0 := Economy.coins
	var r1 := Events.report("night", "2026-W53", 500)
	t.check(r1.paid == [40] and r1.tier == 1 and not r1.badge and Economy.coins == c0 + 40, "first tier pays %d coins" % Events.TIER_COINS[0])
	var r2 := Events.report("night", "2026-W53", 300)
	t.check(r2.paid.is_empty() and r2.best == 500 and not r2.new_best, "a lower run pays nothing and keeps the best")
	var r3 := Events.report("night", "2026-W53", 2500)
	t.check(r3.paid == [90, 180] and r3.badge and Events.badge_times("night") == 1 and r3.tier == 3, "top tier pays the rest and earns the badge")
	var r4 := Events.report("night", "2026-W53", 9999)
	t.check(r4.paid.is_empty() and not r4.badge and Events.badge_times("night") == 1, "tiers pay once per week")
	var r5 := Events.report("night", "2027-W06", 2600)
	t.check(r5.paid.size() == 3 and Events.badge_times("night") == 2 and Events.badge_count() == 1, "a later Night Flight week pays again and counts the badge twice")
	t.check(Events.tier_for("gold", 799) == 0 and Events.tier_for("gold", 800) == 1 and Events.tier_for("gold", 4800) == 3, "tiers follow each event's own goals")
	SaveManager.section("balloon_events").clear()

	t.section("Sky events: runs")
	WeekClock.now_override = "2026-12-30 12:00:00"
	for g0 in [ID]:
		Difficulty.set_for(g0, "hard")
	var g = await t.start_game(ID, "event", {"event": "night", "difficulty": "normal"})
	t.check(g.ev_id == "night" and g.ride_id == g.DEFAULT_RIDE and g.difficulty == "normal", "Night Flight: classic balloon on Normal for everyone")
	t.check(g.env().name == "Starry night", "Night Flight flies at night")
	g.obstacles.clear()
	var s0: int = g.score
	g.combo_t = 0.0
	g._collect({"kind": "target", "x": 300.0, "y": 600.0, "r": 30.0, "phase": 0.0}, Vector2(300, 600))
	t.check(g.score - s0 == 30, "pops score x1.5 (%d)" % (g.score - s0))
	await t.shot("events_night_run")
	g.score = 450
	g.end_game({"title": "Popped!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var lines := str(Router.top_modal().result.lines)
	t.check(lines.contains("Night Flight") and lines.contains("Event reward") and Events.progress("2026-12-30").best >= 0, "result card shows the event and its reward (%s)" % lines)
	await t.leave_game()

	g = await t.start_game(ID, "event", {"event": "wind"})
	t.check(g.difficulty == "normal" and g.ride_id == g.DEFAULT_RIDE, "events ignore the Hard setting and the equipped ride")
	g.obstacles.clear()
	g.vy = 0.0
	g.gust_dir = 1.0
	g.gust_t = 1.0
	g._step_wind(0.1)
	t.check(is_equal_approx(g.vy, g.GUST_ACCEL * 0.1), "Wind Storm: a gust pushes the balloon (%.0f)" % g.vy)
	g.gust_t = 0.0
	g.start_gust(-1.0)
	t.check(g.gust_warn > 0.0 and g.gust_t == 0.0 and g.gust_dir == -1.0, "a warning comes before each gust")
	g._step_wind(g.GUST_WARN + 0.01)
	t.check(g.gust_t > 0.0, "then the gust blows")
	await t.leave_game()

	g = await t.start_game(ID, "event", {"event": "reverse"})
	g.obstacles.clear()
	g.targets.clear()
	g._obs_gap = 99999.0
	g._tgt_gap = 99999.0
	g.input.holding = false
	g.vy = 0.0
	var y0: float = g.py
	for k in 10:
		g._game_update(0.02)
	t.check(g.py < y0, "Reverse Gravity: letting go rises (%.0f -> %.0f)" % [y0, g.py])
	g.vy = 0.0
	g.input.holding = true
	var y1: float = g.py
	for k in 10:
		g._game_update(0.02)
	t.check(g.py > y1, "holding sinks")
	g.input.holding = false
	g.py = g.ground_y - 5.0
	g.vy = 200.0
	g._game_update(0.02)
	t.check(g.is_playing() and not g._popped, "the ground is soft")
	g.py = g.top_y + 10.0
	g.vy = -400.0
	g._game_update(0.05)
	t.check(g._popped, "the spiky ceiling pops you")
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	await t.leave_game()

	g = await t.start_game(ID, "event", {"event": "gold"})
	t.check(is_equal_approx(g.time_left, Events.GOLD_TIME), "Golden Rush: a %d-second timer" % int(Events.GOLD_TIME))
	g.targets.clear()
	var kinds := {}
	for k in 200:
		g._tgt_gap = 0.0
		g._step_targets(0.0, 0.0)
	for tg in g.targets:
		kinds[tg.kind] = true
	t.check(kinds.has("gold") and kinds.keys().all(func(k): return k in ["gold", "star"]), "only gold balloons (and the odd star) %s" % str(kinds.keys()))
	var b0: int = g.bonus_coins
	g._collect({"kind": "gold", "x": 300.0, "y": 600.0, "r": 30.0, "phase": 0.0}, Vector2(300, 600))
	t.check(g.bonus_coins - b0 == 1, "each gold pop pays a coin")
	g.time_left = 0.01
	g._game_update(0.05)
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(Router.top_modal() is GameOverModal and Router.top_modal().result.title == "Time up!", "the timer ends the run")
	await t.leave_game()

	g = await t.start_game(ID, "event", {"event": "kite"})
	t.check(not g.kite.is_empty() and int(g.kite.hp) == int(Events.by_id("kite").kite_hp), "Boss Kite: the kite starts with %d hp" % int(g.kite.hp))
	g.obstacles.clear()
	g.kite.cd = 0.0
	g.py = g.top_y + 60.0
	g._step_kite(0.016)
	t.check(g.seeds.size() == 1 and g.seeds[0].v.x < 0.0, "it fires thorn seeds at you")
	g.seeds[0].p = Vector2(g.px, g.py)
	g.shield = 0.0
	g.invuln = 0.0
	g.free_hits = 0
	g.kite.cd = 99.0
	await t.shot("events_kite_run")
	g._step_kite(0.0)
	t.check(g._popped, "a thorn seed pops the balloon")
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	await t.leave_game()
	g = await t.start_game(ID, "event", {"event": "kite"})
	g.obstacles.clear()
	var hp0: int = g.kite.hp
	g._collect({"kind": "target", "x": 300.0, "y": 600.0, "r": 30.0, "phase": 0.0}, Vector2(300, 600))
	t.check(int(g.kite.hp) == hp0 - 1, "every pop hits the kite")
	g.kite.hp = 1
	var s1: int = g.score
	g._collect({"kind": "target", "x": 300.0, "y": 600.0, "r": 30.0, "phase": 0.0}, Vector2(300, 600))
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var m = Router.top_modal()
	t.check(m is GameOverModal and m.result.get("won", false) and g.score - s1 >= 1000, "bringing the kite down wins (+1000)")
	await t.leave_game()

	t.section("Sky events: screen")
	SaveManager.section("balloon_events").clear()
	Events.report("gold", "2026-W40", 5000)
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "SkyEvents") != null and t.find(hub, "Mode_event") == null, "hub shows the sky event card, not a raw mode card")
	t.check_buttons_wired(hub, "balloon hub")
	t.press(t.find(hub, "SkyEvents"))
	await t.until(func(): return Router.current_path == Events.SCREEN and not Router._busy, 3.0)
	await t.wait(0.4)
	var sc = t.scene()
	t.check(Router.current_path == Events.SCREEN, "the card opens the events screen")
	var cur := Events.event_for()
	t.check(t.find(sc, "EventTitle").text == cur.title, "screen shows this week's event (%s)" % cur.title)
	var cdl: Label = t.find(sc, "EventCountdown")
	t.check(cdl.text == "Ends in " + WeekClock.countdown_text(WeekClock.seconds_left()), "countdown to Monday (%s)" % cdl.text)
	t.check(t.find(sc, "Badge_gold") != null and t.find(sc, "Badge_kite") != null and t.find(sc, "Tier_3") != null and t.find(sc, "EventSchedule") != null, "rewards, schedule and badges shown")
	t.check_buttons_wired(sc, "events screen")
	await t.shot("events_screen")
	t.press(t.find(sc, "PlayEvent"))
	await t.until(func(): return t.scene() is BaseGame and t.scene().state == BaseGame.State.PLAYING, 5.0)
	t.check(t.scene() is BaseGame and t.scene().mode == "event" and t.scene().ev_id == cur.id, "Play starts this week's event")
	await t.leave_game()
	t.check(Router.current_path == Events.SCREEN, "Menu returns to the events screen")
	Router.back()
	await t.until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy, 3.0)
	SaveManager.section("balloon_events").clear()
	Difficulty.set_for(ID, "normal")
	WeekClock.now_override = ""
