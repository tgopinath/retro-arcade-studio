extends RefCounted
## Mini Tank Battle "Tank Cup" (games/tank_battle/tank_cup.gd): one seed per ISO
## week picks the arena and the 10 waves (the same for everyone), 3 attempts and
## the best counts, scoring and its cap, the weekly board post through
## GlobalBoards (quiet failure while ra-tank-cup isn't registered), the hub card
## and the cup screen. Run with: -- --only=tank

const Cup := preload("res://games/tank_battle/tank_cup.gd")
const ID := "tank_battle"


## Stands in for window.raBoards; `reply` is what every submit answers.
class FakeBridge:
	extends RefCounted
	var calls: Array = []
	var reply := {"ok": true, "online": true, "best": true, "improved": ["week"]}

	func available() -> bool:
		return true

	func request(op: String, args: Dictionary, done: Callable) -> void:
		calls.append({"op": op, "args": args.duplicate()})
		if op == "submit":
			done.call(reply.duplicate())
		else:
			done.call({"online": false, "reason": "error"})


## Keeps a test run alive: the player and the core can't be destroyed by stray shells.
func _guard(g) -> void:
	g.player.shield = 9999.0
	g.base_hp = 9999


func _end(t, g, points: int) -> void:
	g.score = points
	g.end_game({"title": "Tanks lost!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)


func run(t) -> void:
	t.section("Tank Cup: seed, arena and waves")
	var c1 := Cup.cup_for("2026-12-28")
	var c2 := Cup.cup_for("2027-01-03")
	var c3 := Cup.cup_for("2027-01-04")
	t.check(c1.key == "2026-W53" and c1.key == c2.key and c1.seed == c2.seed and c1.arena == c2.arena, "Monday to Sunday share one cup, seed and arena (%s, stage %d)" % [c1.key, c1.arena])
	t.check(c3.key == "2027-W01" and c3.seed != c1.seed, "the next Monday starts a new cup with a new seed")
	t.check(c1.seed == Cup.seed_for("2026-W53") and c1.seed != WeekClock.stable_hash("ra-block-cup@2026-W53"), "the seed is a fixed hash of the ISO week, not the Block Master cup's")
	t.check(c1.starts == "2026-12-28" and c1.ends == "2027-01-04", "a cup runs Monday to Monday")
	var seeds := {}
	var arenas := {}
	var arenas_ok := true
	var caps_ok := true
	var maxes: Array = []
	for k in 104:
		var c := Cup.cup_for(WeekClock.date_of(WeekClock.day_index("2026-01-05") + 7 * k))
		seeds[c.seed] = true
		arenas[c.arena] = true
		arenas_ok = arenas_ok and c.arena >= Cup.FIRST_ARENA and c.arena <= TankLevels.COUNT and not TankLevels.is_boss(c.arena)
		var m := Cup.max_score(c.seed)
		maxes.append(m)
		caps_ok = caps_ok and m <= Cup.BOARD_MAX and m <= int(GlobalBoards.board(Cup.BOARD).max)
	maxes.sort()
	t.check(seeds.size() == 104 and arenas.size() > 60, "two years of cups: all different seeds, %d different arenas" % arenas.size())
	t.check(arenas_ok, "arenas are generated stages %d-%d and never boss stages" % [Cup.FIRST_ARENA, TankLevels.COUNT])
	t.check(caps_ok, "the most a week can score stays under the 100,000 board cap (2 years: %d to %d)" % [maxes[0], maxes[-1]])
	var r1 := Cup.wave_roster(c1.seed, 3)
	t.check(r1 == Cup.wave_roster(c1.seed, 3) and r1 != Cup.wave_roster(c3.seed, 3), "waves are fixed for the week and change with it")
	var sizes := []
	var bosses := []
	for w in range(1, Cup.WAVES + 1):
		var r := Cup.wave_roster(c1.seed, w)
		sizes.append(r.size())
		bosses.append(r.count("boss"))
	t.check(sizes[0] == 6 and sizes[9] == 21 and bosses == [0, 0, 0, 0, 1, 0, 0, 0, 0, 1], "waves grow from 6 to 20 tanks, bosses end waves 5 and 10 (%s)" % str(sizes))
	var heavy_early := 0
	var heavy_late := 0
	for k in 52:
		var s := Cup.seed_for("2027-W%02d" % (k + 1))
		heavy_early += Cup.wave_roster(s, 1).count("heavy") + Cup.wave_roster(s, 2).count("heavy")
		heavy_late += Cup.wave_roster(s, 9).count("heavy") + Cup.wave_roster(s, 10).count("heavy")
	t.check(heavy_late > heavy_early * 3, "later waves bring more heavies (%d vs %d over a year)" % [heavy_late, heavy_early])
	t.check(Cup.win_bonus(9) == Cup.win_bonus(5) and Cup.win_bonus(0) == Cup.WIN_BONUS, "the life bonus counts at most 5 lives")

	t.section("Tank Cup: attempts")
	WeekClock.now_override = "2026-12-30 10:00:00"
	SaveManager.section("tank_cup").clear()
	t.check(Cup.attempts_left() == 3 and Cup.best() == 0, "3 attempts at the start of the week")
	var a1 := Cup.begin_attempt()
	Cup.begin_attempt()
	var a3 := Cup.begin_attempt()
	var a4 := Cup.begin_attempt()
	t.check(a1.ok and a3.ok and a3.attempt == 3 and not a4.ok and Cup.attempts_left() == 0, "three attempts, then no more")
	t.check(a1.seed == c1.seed and a1.arena == c1.arena and a3.week == "2026-W53", "each attempt carries the week's seed and arena")
	Cup.record("2026-W53", 12000)
	Cup.record("2026-W53", 8000)
	t.check(Cup.best() == 12000 and Cup.scores() == [12000, 8000], "the best attempt counts")
	t.check(SaveManager.section("block_cup").get("used", 0) == 0 or SaveManager.section("block_cup").get("week", "") != "2026-W53", "the Tank Cup has its own save section")
	WeekClock.now_override = "2027-01-04 08:00:00"
	t.check(Cup.attempts_left() == 3 and Cup.best() == 0 and Cup.history() == [["2026-W53", 12000]], "a new week resets the attempts and files last week's best")
	var late := Cup.record("2026-W53", 15000)
	t.check(late.best == 15000 and Cup.history()[0] == ["2026-W53", 15000] and Cup.best() == 0, "a run that started last week counts for last week")
	SaveManager.section("tank_cup").clear()
	WeekClock.now_override = "2026-12-30 10:00:00"

	t.section("Tank Cup: the same battle for everyone")
	Difficulty.set_for(ID, "hard")
	var g = await t.start_game(ID, "cup")
	_guard(g)
	var grid1 := str(g.grid)
	t.check(g.mode == "cup" and g.difficulty == "normal" and g.seed_value == c1.seed and Cup.used() == 1, "a cup run uses Normal, the week's seed and one attempt")
	t.check(g.stage == c1.arena and g.chassis_id == "ranger" and g._armor == 0 and g._engine == 0 and g._power_lv == 0, "on the week's arena with the stock Ranger and no upgrades")
	t.check(g.lives == 3 and g.stage_data.max_alive == Cup.MAX_ALIVE, "3 lives and at most %d enemies at once" % Cup.MAX_ALIVE)
	await t.until(func(): return g.wave >= 1, 3.0)
	t.check(g.wave == 1 and g.roster.size() + g.enemies.size() == Cup.wave_roster(c1.seed, 1).size(), "wave 1 is the week's wave 1")
	g.roster.clear()
	g.enemies.clear()
	var before: int = g.score
	g._step_spawns(0.0)
	t.check(g.wave == 2 and g.score == before + Cup.wave_bonus(1) and g.roster == Cup.wave_roster(c1.seed, 2), "clearing a wave pays %d x its number and brings the next one" % Cup.WAVE_BONUS)
	await _end(t, g, 900)
	await t.leave_game()
	g = await t.start_game(ID, "cup", {"seed": 12345})
	_guard(g)
	var grid2 := str(g.grid)
	t.check(g.stage == c1.arena and g.seed_value == c1.seed and grid2 == grid1, "the next attempt gets the same arena whatever seed was asked for")
	# Clearing wave 10 wins and pays the win and life bonuses.
	g.wave = Cup.WAVES
	g.roster.clear()
	g.enemies.clear()
	g.lives = 2
	g.score = 40000
	g._step_spawns(0.0)
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var m = Router.top_modal()
	t.check(g.score == 40000 + Cup.wave_bonus(Cup.WAVES) + Cup.WIN_BONUS + 2 * Cup.LIFE_BONUS and bool(m.result.get("won", false)), "clearing wave 10 wins the cup run (+%d)" % (g.score - 40000))
	t.check(str(m.result.lines).contains("10 / 10") and str(m.result.lines).contains("attempt 2 of 3"), "the result card shows the wave and the attempt")
	await t.leave_game()
	WeekClock.now_override = "2027-01-05 10:00:00"
	SaveManager.section("tank_cup").clear()
	g = await t.start_game(ID, "cup")
	t.check(g.stage == c3.arena and g.seed_value == c3.seed, "next week's cup is a different battle (stage %d)" % g.stage)
	await t.leave_game()
	WeekClock.now_override = "2026-12-30 10:00:00"
	SaveManager.section("tank_cup").clear()

	t.section("Tank Cup: board")
	var b: Dictionary = GlobalBoards.board(Cup.BOARD)
	t.check(b.game == ID and b.mode == "cup" and b.periods == ["week"] and int(b.max) == 100000 and GlobalBoards.is_optional(Cup.BOARD), "ra-tank-cup: Tank Battle cup, weekly, cap 100,000, optional")
	t.check(GlobalBoards.board_for_run(ID, "cup", "normal", true) == Cup.BOARD and GlobalBoards.board_for_run(ID, "daily", "normal", true) == "ra-tank-daily", "cup runs post to ra-tank-cup, the Daily still to ra-tank-daily")
	var real = GlobalBoards.bridge
	var real_web: bool = GlobalBoards.web
	var fake := FakeBridge.new()
	GlobalBoards.bridge = fake
	GlobalBoards.web = true
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()
	Settings.set_value("game_speed", 1.0)
	g = await t.start_game(ID, "cup")
	await _end(t, g, 2500)
	var subs: Array = fake.calls.filter(func(x): return x.op == "submit")
	t.check(subs.size() == 1 and subs[0].args.board == Cup.BOARD and int(subs[0].args.value) == 2500 and not subs[0].args.has("date"), "the cup score goes to ra-tank-cup (%s)" % str(subs))
	m = Router.top_modal()
	t.check(str(m.result.lines).contains("attempt 1 of 3") and str(m.result.lines).contains("Cup best this week"), "the result card shows the attempt and the cup best")
	t.check(str(m.result.get("again_text", "")) == "Next attempt (2 left)", "Play again says it uses the next attempt")
	await t.leave_game()
	fake.calls.clear()
	g = await t.start_game(ID, "cup")
	await _end(t, g, 700)
	subs = fake.calls.filter(func(x): return x.op == "submit")
	t.check(subs.size() == 1 and int(subs[0].args.value) == 2500, "a weaker attempt still posts the week's best (%s)" % str(subs))
	await t.leave_game()
	# The board isn't registered yet: the post fails quietly, nothing is queued, the local best stays.
	fake.calls.clear()
	fake.reply = {"ok": false, "online": false, "reason": "error"}
	g = await t.start_game(ID, "cup")
	await _end(t, g, 3100)
	await t.wait(0.2)
	m = Router.top_modal()
	var st: Label = t.find(m, "BoardStatus")
	t.check(st != null and st.text == "Your best is saved on this device.", "a missing board fails quietly (%s)" % (st.text if st else "none"))
	t.check(GlobalBoards.pending().is_empty(), "nothing is queued for a board that isn't there")
	t.check(str(m.result.get("again_text", "")) == "Back to the cup", "after the last attempt the button goes back to the cup")
	t.check(Cup.best() == 3100 and GlobalBoards.local_best(Cup.BOARD, "week") == 3100, "the local cup best is still kept")
	t.press(t.find(m, "PlayAgain"))
	await t.wait(0.4)
	var fin = t.modal_button("Finish")
	if fin:
		t.press(fin)
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 4.0)
	t.check(not (t.scene() is BaseGame) and Cup.used() == 3, "Play again with no attempts left goes back, no 4th attempt")
	t.check(not GlobalBoards.submit(Cup.BOARD, 100001).posted, "a score over the cap isn't posted")
	Router.goto(Games.get_game(ID).scene, {"game_id": ID, "mode": "cup"})
	await t.until(func(): return t.scene() is BaseGame, 3.0)
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 4.0)
	t.check(not (t.scene() is BaseGame) and Cup.used() == 3, "a 4th attempt can't be started")
	GlobalBoards.bridge = real
	GlobalBoards.web = real_web
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()

	t.section("Tank Cup: screen")
	SaveManager.section("tank_cup").clear()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "TankCup") != null and t.find(hub, "Mode_cup") == null, "hub shows the Tank Cup card, not a mode card")
	t.check_buttons_wired(hub, "tank hub")
	t.press(t.find(hub, "TankCup"))
	await t.until(func(): return Router.current_path == Cup.SCREEN and not Router._busy, 3.0)
	await t.wait(0.4)
	var sc = t.scene()
	t.check(Router.current_path == Cup.SCREEN, "the card opens the cup screen")
	var cd: Label = t.find(sc, "CupCountdown")
	t.check(cd != null and cd.text == "Ends in " + WeekClock.countdown_text(WeekClock.seconds_left()), "countdown to Monday (%s)" % (cd.text if cd else ""))
	t.check(t.find(sc, "CupArena").text.contains("stage %d" % c1.arena), "the screen names the week's arena")
	t.check(t.find(sc, "CupBest").text == "0" and t.find(sc, "Pip_3") != null, "best and three attempt pips")
	t.check_buttons_wired(sc, "tank cup screen")
	await t.shot("tank_cup_screen")
	t.press(t.find(sc, "PlayCup"))
	await t.until(func(): return t.scene() is BaseGame and t.scene().state == BaseGame.State.PLAYING, 5.0)
	t.check(t.scene() is BaseGame and t.scene().mode == "cup" and Cup.used() == 1, "Start attempt begins a cup run")
	g = t.scene()
	await _end(t, g, 640)
	await t.leave_game()
	t.check(Router.current_path == Cup.SCREEN, "Menu returns to the cup screen")
	sc = t.scene()
	t.check(t.find(sc, "CupBest").text == "640" and t.find(sc, "PlayCup") != null, "the screen shows the new best")
	Cup.begin_attempt()
	Cup.begin_attempt()
	sc = await t.goto_and_wait(Cup.SCREEN, {"game_id": ID})
	var pl: Button = t.find(sc, "PlayCup")
	var txt := ""
	for l in pl.find_children("*", "Label", true, false):
		txt += l.text
	t.check(txt.contains("No attempts left"), "with no attempts left the button says so (%s)" % txt)
	t.press(t.find(sc, "CupBoard"))
	await t.until(func(): return Router.current_path == LeaderboardScreen.PATH and not Router._busy, 4.0)
	await t.wait(0.4)
	t.check(Router.current_path == LeaderboardScreen.PATH and t.scene().board == Cup.BOARD, "Weekly board opens the Tank Cup board")
	await t.goto_and_wait(Router.MAIN_MENU)
	SaveManager.section("tank_cup").clear()
	Difficulty.set_for(ID, "normal")
	WeekClock.now_override = ""
