extends RefCounted
## Block Master Weekly Cup (games/block_master/block_cup.gd): one seed per ISO
## week, the same piece order for everyone, 3 attempts and the best counts, the
## weekly board post through GlobalBoards (and quiet failure while the board
## isn't registered), and the cup screen. Run alone with: -- --only=blocks

const Cup := preload("res://games/block_master/block_cup.gd")
const ID := "block_master"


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


## The first n pieces of a cup run: the preview queue, then more from the same bag.
func _pieces(g, n: int) -> Array:
	var out: Array = [g.piece]
	out.append_array(g.next_queue)
	while out.size() < n:
		out.append(g._draw_from_bag())
	return out


func run(t) -> void:
	t.section("Weekly Cup: seed and week")
	var c1 := Cup.cup_for("2026-12-28")
	var c2 := Cup.cup_for("2027-01-03")
	var c3 := Cup.cup_for("2027-01-04")
	t.check(c1.key == "2026-W53" and c1.key == c2.key and c1.seed == c2.seed, "Monday to Sunday share one cup and seed (%s)" % c1.key)
	t.check(c3.key == "2027-W01" and c3.seed != c1.seed, "the next Monday starts a new cup with a new seed")
	t.check(c1.seed == Cup.seed_for("2026-W53") and c1.seed == 468460725, "the seed is a fixed hash of the ISO week (same on every device)")
	var seeds := {}
	for k in 104:
		seeds[Cup.cup_for(WeekClock.date_of(WeekClock.day_index("2026-01-05") + 7 * k)).seed] = true
	t.check(seeds.size() == 104, "two years of cups all have different seeds")
	t.check(c1.starts == "2026-12-28" and c1.ends == "2027-01-04", "a cup runs Monday to Monday")

	t.section("Weekly Cup: attempts")
	WeekClock.now_override = "2026-12-30 10:00:00"
	SaveManager.section("block_cup").clear()
	t.check(Cup.attempts_left() == 3 and Cup.best() == 0, "3 attempts at the start of the week")
	var a1 := Cup.begin_attempt()
	var a2 := Cup.begin_attempt()
	var a3 := Cup.begin_attempt()
	var a4 := Cup.begin_attempt()
	t.check(a1.ok and a2.ok and a3.ok and a3.attempt == 3 and not a4.ok and Cup.attempts_left() == 0, "three attempts, then no more")
	t.check(a1.seed == c1.seed and a3.week == "2026-W53", "each attempt carries the week's seed")
	Cup.record("2026-W53", 1200)
	Cup.record("2026-W53", 800)
	t.check(Cup.best() == 1200 and Cup.scores() == [1200, 800], "the best attempt counts")
	WeekClock.now_override = "2027-01-04 08:00:00"
	t.check(Cup.attempts_left() == 3 and Cup.best() == 0 and Cup.history() == [["2026-W53", 1200]], "a new week resets the attempts and files last week's best")
	var late := Cup.record("2026-W53", 1500)
	t.check(late.best == 1500 and Cup.history()[0] == ["2026-W53", 1500] and Cup.best() == 0, "a run that started last week counts for last week")
	SaveManager.section("block_cup").clear()
	WeekClock.now_override = "2026-12-30 10:00:00"

	t.section("Weekly Cup: same pieces for everyone")
	Difficulty.set_for(ID, "hard")
	var g = await t.start_game(ID, "cup")
	t.check(g.mode == "cup" and g.difficulty == "normal" and g.seed_value == c1.seed and Cup.used() == 1, "a cup run uses Normal, the week's seed and one attempt")
	var p1 := _pieces(g, 40)
	g.score = 900
	g.end_game({"title": "Topped out!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	await t.leave_game()
	g = await t.start_game(ID, "cup", {"seed": 12345})
	var p2 := _pieces(g, 40)
	t.check(p1 == p2 and p1.size() == 40, "two attempts get the same 40 pieces, whatever seed was asked for")
	await t.leave_game()
	WeekClock.now_override = "2027-01-05 10:00:00"
	SaveManager.section("block_cup").clear()
	g = await t.start_game(ID, "cup")
	var p3 := _pieces(g, 40)
	t.check(p3 != p1, "next week's cup has a different order")
	await t.leave_game()
	WeekClock.now_override = "2026-12-30 10:00:00"
	SaveManager.section("block_cup").clear()

	t.section("Weekly Cup: board")
	var b: Dictionary = GlobalBoards.board(Cup.BOARD)
	t.check(b.game == ID and b.mode == "cup" and b.periods == ["week"] and GlobalBoards.is_optional(Cup.BOARD), "ra-block-cup: Block Master cup, weekly period")
	t.check(GlobalBoards.board_for_run(ID, "cup", "normal", true) == Cup.BOARD, "cup runs post to ra-block-cup")
	var real = GlobalBoards.bridge
	var real_web: bool = GlobalBoards.web
	var fake := FakeBridge.new()
	GlobalBoards.bridge = fake
	GlobalBoards.web = true
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()
	Settings.set_value("game_speed", 1.0)
	g = await t.start_game(ID, "cup")
	g.score = 2500
	g.end_game({"title": "Topped out!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var subs: Array = fake.calls.filter(func(c): return c.op == "submit")
	t.check(subs.size() == 1 and subs[0].args.board == Cup.BOARD and int(subs[0].args.value) == 2500 and not subs[0].args.has("date"), "the cup score goes to ra-block-cup (%s)" % str(subs))
	var m = Router.top_modal()
	t.check(str(m.result.lines).contains("attempt 1 of 3") and str(m.result.lines).contains("Cup best this week"), "the result card shows the attempt and the cup best")
	t.check(str(m.result.get("again_text", "")) == "Next attempt (2 left)", "Play again says it uses the next attempt")
	await t.leave_game()
	# Second attempt is worse: the board still gets the week's best.
	fake.calls.clear()
	g = await t.start_game(ID, "cup")
	g.score = 700
	g.end_game({"title": "Topped out!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	subs = fake.calls.filter(func(c): return c.op == "submit")
	t.check(subs.size() == 1 and int(subs[0].args.value) == 2500, "a weaker attempt still posts the week's best (%s)" % str(subs))
	await t.leave_game()
	# The board isn't registered yet: the post fails quietly, nothing is queued, the local best stays.
	fake.calls.clear()
	fake.reply = {"ok": false, "online": false, "reason": "error"}
	g = await t.start_game(ID, "cup")
	t.check(Cup.used() == 3, "third attempt")
	g.score = 3100
	g.end_game({"title": "Topped out!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	await t.wait(0.2)
	m = Router.top_modal()
	var st: Label = t.find(m, "BoardStatus")
	t.check(st != null and st.text == "Your best is saved on this device.", "a missing board fails quietly (%s)" % (st.text if st else "none"))
	t.check(GlobalBoards.pending().is_empty(), "nothing is queued for a board that isn't there")
	t.check(str(m.result.get("again_text", "")) == "Back to the cup", "after the last attempt the button goes back to the cup")
	t.check(Cup.best() == 3100 and GlobalBoards.local_best(Cup.BOARD, "week") == 3100, "the local cup best is still kept")
	# Out of attempts: Play again goes back instead of starting a 4th.
	t.press(t.find(m, "PlayAgain"))
	await t.wait(0.4)
	var fin = t.modal_button("Finish")
	if fin:
		t.press(fin)
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 4.0)
	t.check(not (t.scene() is BaseGame) and Cup.used() == 3, "Play again with no attempts left goes back, no 4th attempt")
	# Offline is different: that post is kept for later.
	fake.reply = {"ok": false, "online": false, "reason": "offline"}
	GlobalBoards.submit(Cup.BOARD, 3100)
	t.check(GlobalBoards.pending().size() == 1, "an offline post is queued to send later")
	# Starting a cup run with no attempts left goes straight back.
	Router.goto(Games.get_game(ID).scene, {"game_id": ID, "mode": "cup"})
	await t.until(func(): return t.scene() is BaseGame, 3.0)
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 4.0)
	t.check(not (t.scene() is BaseGame) and Cup.used() == 3, "a 4th attempt can't be started")
	GlobalBoards.bridge = real
	GlobalBoards.web = real_web
	SaveManager.section("global_boards").clear()
	GlobalBoards._bind()

	t.section("Weekly Cup: screen")
	SaveManager.section("block_cup").clear()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "WeeklyCup") != null and t.find(hub, "Mode_cup") == null, "hub shows the Weekly Cup card")
	t.check_buttons_wired(hub, "block hub")
	t.press(t.find(hub, "WeeklyCup"))
	await t.until(func(): return Router.current_path == Cup.SCREEN and not Router._busy, 3.0)
	await t.wait(0.4)
	var sc = t.scene()
	t.check(Router.current_path == Cup.SCREEN, "the card opens the cup screen")
	var cd: Label = t.find(sc, "CupCountdown")
	t.check(cd != null and cd.text == "Ends in " + WeekClock.countdown_text(WeekClock.seconds_left()), "countdown to Monday (%s)" % (cd.text if cd else ""))
	t.check(t.find(sc, "CupBest").text == "0" and t.find(sc, "Pip_3") != null, "best and three attempt pips")
	t.check_buttons_wired(sc, "cup screen")
	await t.shot("cup_screen")
	t.press(t.find(sc, "PlayCup"))
	await t.until(func(): return t.scene() is BaseGame and t.scene().state == BaseGame.State.PLAYING, 5.0)
	t.check(t.scene() is BaseGame and t.scene().mode == "cup" and Cup.used() == 1, "Start attempt begins a cup run")
	g = t.scene()
	g.score = 640
	g.end_game({"title": "Topped out!"})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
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
	t.check(Router.current_path == LeaderboardScreen.PATH and t.scene().board == Cup.BOARD, "Weekly board opens the cup board")
	await t.goto_and_wait(Router.MAIN_MENU)
	SaveManager.section("block_cup").clear()
	Difficulty.set_for(ID, "normal")
	WeekClock.now_override = ""
