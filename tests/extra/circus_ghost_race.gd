extends RefCounted
## Circus Jump ghost races: CJR1- codes (round trip, tamper rejection), the
## fixed-step replay reproducing a recorded run's score exactly, racing a
## ghost (lead / lag, result with both scores), one-touch runs, and the Ghost
## race screen.

const ID := "circus_jump"
const R := preload("res://games/circus_jump/circus_race.gd")
const ONE := preload("res://tests/extra/circus_one_touch.gd")
const NAMES := ["trampoline", "tightrope", "hoops", "platforms", "dodge"]
## Recorded runs play at 3x (more fixed steps per frame); the replay check
## doesn't care how the frames fell, which is the point.
const FAST := 3.0


func run(t) -> void:
	t.section("Circus Jump: ghost race codes")
	_codes(t)
	t.section("Circus Jump: ghost race replays")
	var bot = ONE.new()
	Settings.set_value("circus_one_touch", true)
	var recorded := {}
	for lv in [1, 2, 3, 4, 5]:
		var g = await _start(t, lv)
		Engine.time_scale = FAST
		t.check(g.race and g.one_touch and g.gy == R.SIM_GY, "level %d (%s) races on fixed steps and a fixed floor line" % [lv, NAMES[g.act]])
		await t.until(func(): return bot.bot(g), 90.0)
		recorded[lv] = await _check_replay(t, g, "one-touch level %d (%s)" % [lv, NAMES[g.act]])
		await t.leave_game()
	Settings.set_value("circus_one_touch", false)
	# Normal controls with a real finger: holds, side changes, releases and swipes.
	for lv in [7, 3]:
		var g = await _start(t, lv)
		Engine.time_scale = FAST
		await t.until(func(): return _finger(g), 90.0)
		var code: String = await _check_replay(t, g, "two-hand controls on level %d (%s)" % [lv, NAMES[g.act]])
		var d := R.decode(code)
		var kinds := {}
		for e in d.get("events", []):
			kinds[int(e[1])] = true
		if g.act == 1:
			t.check(kinds.has(R.TAP_L) or kinds.has(R.TAP_R), "the rope run logged touches")
			t.check(kinds.has(R.HOLD_OFF) and kinds.has(R.SWIPE_UP), "the rope run logged releases and hop swipes (%s)" % str(kinds.keys()))
		await t.leave_game()

	t.section("Circus Jump: racing a ghost")
	await _race(t, str(recorded.get(3, "")))
	await _screen(t, str(recorded.get(1, "")))
	Settings.set_value("circus_one_touch", false)


func _start(t, lv: int):
	var p := R.params(lv)
	p.erase("game_id")
	p.erase("mode")
	return await t.start_game(ID, "ghost", p)


## The run that just ended must give a valid code whose replay reaches the
## same score, length and finish. Returns the code.
func _check_replay(t, g, what: String) -> String:
	t.check(g.state == BaseGame.State.OVER and g.race_code.begins_with(R.PREFIX), "%s ends with a race code" % what)
	var d := R.decode(g.race_code)
	t.check(d.ok and int(d.score) == g.score and int(d.level) == g.level and bool(d.one_touch) == g.one_touch, "%s: the code holds level, score and controls (%s)" % [what, d.get("error", "")])
	var rp := R.replay(d)
	t.check(int(rp.score) == g.score and int(rp.ticks) == int(d.ticks) and bool(rp.finished) == g.race_finished,
		"%s: replaying the input log reproduces the run (score %d vs %d, %d ticks, %d events, %s)" % [what, int(rp.score), g.score, int(rp.ticks), d.events.size(), "finished" if g.race_finished else "out"])
	var rp2 := R.replay(d)
	t.check(rp2.px == rp.px and rp2.py == rp.py and rp2.scores == rp.scores, "%s: two replays are identical tick by tick" % what)
	var v := R.verify(g.race_code)
	t.check(v.ok, "%s: the code verifies" % what)
	t.check(R.last_code() == g.race_code, "%s: the run is kept as your last race code" % what)
	return g.race_code


## A two-hand player through the real input handlers (touch down / drag /
## release / swipe), so the event log sees what a finger does.
func _finger(g) -> bool:
	if g.state == BaseGame.State.OVER:
		return true
	if g.act_time < 0.05:
		return false
	var w: float = g.view_size.x
	match g.act:
		1:
			var want := absf(g.balance) > 0.05
			var x := w * (0.15 if g.balance > 0.0 else 0.85)
			if want and not g.input.holding:
				g.input.holding = true
				g._on_touch(Vector2(x, 600))
			elif want:
				g._on_drag(Vector2(x, 600))
			elif g.input.holding:
				g.input.holding = false
			for h in g.hazards:
				if h.kind == "bird" and h.x - g.px > 40.0 and h.x - g.px < 120.0 and g.on_surface != -1 and not g.get_meta("hopped", false):
					g._on_swipe(Vector2i.UP)
					g.set_meta("hopped", true)
			if g.on_surface == -1:
				g.set_meta("hopped", false)
		_:
			# Tap (short hold) when a hoop or pot is close.
			if g.input.holding and g.get_meta("rel", 0) <= 0:
				g.input.holding = false
			g.set_meta("rel", int(g.get_meta("rel", 0)) - 1)
			for h in g.hazards:
				var ahead: float = h.x - g.px
				if ((h.kind == "hoop" and ahead > 100.0 and ahead < 125.0) or (h.kind == "pot" and ahead > 40.0 and ahead < 90.0)) and g.on_surface != -1 and not g.input.holding:
					g.input.holding = true
					g._on_touch(Vector2(w * 0.7, 600))
					g.set_meta("rel", 4)
	return false


func _codes(t) -> void:
	var run := {"level": 7, "one_touch": false, "finished": true, "score": 1234, "ticks": 4000,
		"events": [[0, R.TAP_R], [3, R.HOLD_OFF], [3, R.SIDE_L], [500, R.SWIPE_UP], [3999, R.SWIPE_DOWN]]}
	var code := R.encode(run)
	var d := R.decode(code)
	t.check(code.begins_with(R.PREFIX) and d.ok and int(d.level) == 7 and int(d.score) == 1234 and int(d.ticks) == 4000 and d.finished and not d.one_touch,
		"a race code round-trips level, score, length and flags (%s)" % code)
	t.check(d.events == run.events, "the input log round-trips (ticks and events)")
	t.check(code.length() < 40, "a short log makes a short code (%d chars)" % code.length())
	t.check(R.decode("  " + code.insert(12, " ") + "\n").ok, "spaces and line breaks are ignored")
	var ot := R.decode(R.encode({"level": 40, "one_touch": true, "finished": false, "score": 0, "ticks": 1, "events": []}))
	t.check(ot.ok and ot.one_touch and not ot.finished and int(ot.level) == 40, "one-touch and unfinished runs round-trip")
	# Tampering: every single-character change is refused.
	var body := code.substr(R.PREFIX.length())
	var refused := 0
	var tried := 0
	var alphabet := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
	for i in body.length():
		var ch := body[i]
		var other := alphabet[(alphabet.find(ch) + 7) % alphabet.length()]
		var bad := R.PREFIX + body.substr(0, i) + other + body.substr(i + 1)
		tried += 1
		var r := R.decode(bad)
		if not r.ok and str(r.error) != "":
			refused += 1
	t.check(refused == tried, "every changed character is refused with a message (%d / %d)" % [refused, tried])
	t.check(not R.decode(code.substr(0, code.length() - 3)).ok, "a truncated code is refused")
	t.check(not R.decode(code + "AA").ok, "extra characters are refused")
	t.check(not R.decode("").ok and not R.decode("hello").ok and not R.decode(R.PREFIX + "!!!!****").ok, "garbage is refused")
	var foreign := R.decode("CJ1-AQIGAQE")
	t.check(not foreign.ok and str(foreign.error).contains("isn't a ghost race code"), "a show code is not taken for a race code")
	var newer := R.decode("CJR2-" + body)
	t.check(not newer.ok and str(newer.error).contains("newer version"), "a code from a newer version says so")
	# Valid checksum but impossible contents are refused too.
	t.check(not R.decode(_forge([R.VERSION + 1, 3, 0, 10, 10, 0])).ok and str(R.decode(_forge([R.VERSION + 1, 3, 0, 10, 10, 0])).error).contains("newer"), "a newer version byte says so")
	t.check(not R.decode(_forge([R.VERSION, 0, 0, 10, 10, 0])).ok and not R.decode(_forge([R.VERSION, 41, 0, 10, 10, 0])).ok, "levels outside 1-40 are refused")
	t.check(not R.decode(_forge([R.VERSION, 3, 8, 10, 10, 0])).ok, "unknown flags are refused")
	t.check(not R.decode(_forge([R.VERSION, 3, 0, 10, 10, 1, (20 << 3) | R.TAP_L])).ok, "an event after the end of the run is refused")
	t.check(not R.decode(_forge([R.VERSION, 3, 0, 10, 10, 1, 7])).ok, "an unknown event is refused")
	t.check(not R.decode(_forge([R.VERSION, 3, 0, 10, 10, 2, 0])).ok, "a missing event is refused")
	# A well-formed code whose claimed score its inputs can't reach.
	var fake := R.encode({"level": 1, "one_touch": true, "finished": true, "score": 99999, "ticks": 600, "events": []})
	t.check(R.decode(fake).ok, "a forged score passes the format check...")
	var vf := R.verify(fake)
	t.check(not vf.ok and str(vf.error).contains("doesn't match"), "...but the replay refuses it: %s" % vf.get("error", ""))


## Bytes -> code with a correct checksum (to test the content checks).
func _forge(bytes: Array) -> String:
	var b := PackedByteArray(bytes)
	var h := R.fnv24(b)
	b.append((h >> 16) & 0xff)
	b.append((h >> 8) & 0xff)
	b.append(h & 0xff)
	return R.PREFIX + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


## Race the level-3 recording with the one-touch bot: the rival is drawn from
## the replay, the lead is live and the result shows both scores.
func _race(t, code: String) -> void:
	t.check(code != "", "a recorded hoops run to race")
	if code == "":
		return
	Settings.set_value("circus_one_touch", true)
	var races0 := SaveManager.as_int(R.data().get("races", 0))
	var d := R.decode(code)
	var p := R.params(int(d.level), code)
	p.erase("game_id")
	p.erase("mode")
	var g = await t.start_game(ID, "ghost", p)
	t.check(not g.ghost.is_empty() and int(g.ghost.score) == int(d.score) and g.ghost.replay.px.size() == int(d.ticks), "the rival's run is replayed before the race")
	t.check(g.one_touch, "a one-touch player can race a ghost")
	await t.wait(1.0)
	var lead: Dictionary = g.race_lead()
	t.check(str(lead.text) != "", "the live lead is shown (%s)" % lead.text)
	# Fall behind on purpose: the rival leads.
	var px0: float = g.px
	g.px -= 300.0
	var behind: Dictionary = g.race_lead()
	t.check(behind.rival and str(behind.text).begins_with("Rival leads by"), "dropping back shows the rival ahead (%s)" % behind.text)
	g.px = px0 + 300.0
	var ahead: Dictionary = g.race_lead()
	t.check(ahead.you and str(ahead.text).begins_with("You lead by"), "getting ahead shows your lead (%s)" % ahead.text)
	g.px = px0
	var bot = ONE.new()
	await t.until(func(): return bot.bot(g), 90.0)
	t.check(g.state == BaseGame.State.OVER and g.race_result in ["win", "draw", "lose"], "the race ends with a result (%s, %d vs %d)" % [g.race_result, g.score, int(d.score)])
	var want: String = "win" if g.score > int(d.score) else ("draw" if g.score == int(d.score) else "lose")
	t.check(g.race_result == want, "the higher score wins")
	t.check(SaveManager.as_int(R.data().get("races", 0)) == races0 + 1, "the race is counted")
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var m = Router.top_modal()
	var txt := _texts(m)
	t.check(txt.contains("Your score") and txt.contains("Rival score") and txt.contains(str(int(d.score))), "the result card shows both scores")
	t.check(t.find(m, "CopyRaceCode") != null and t.find(m, "CopyRaceInvite") != null, "the result card offers your own race code to send back")
	t.press(t.find(m, "CopyRaceCode"))
	t.check(R.decode(g.race_code).ok, "your race code is valid")
	await t.leave_game()
	# A broken ghost code can't start a ghost: the run is just recorded.
	var p2 := R.params(3, code.substr(0, code.length() - 4) + "AAAA")
	p2.erase("game_id")
	p2.erase("mode")
	g = await t.start_game(ID, "ghost", p2)
	t.check(g.ghost.is_empty() and g.state == BaseGame.State.PLAYING, "a damaged ghost code doesn't crash the race (recording only)")
	await t.leave_game()


func _texts(n: Node) -> String:
	var out := ""
	if n is Label or n is Button:
		out += n.text + "\n"
	for c in n.get_children():
		out += _texts(c)
	return out


func _screen(t, code: String) -> void:
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_race") != null, "the hub offers Ghost race")
	t.press(t.find(hub, "Mode_race"))
	await t.until(func(): return t.find(t.scene(), "CodeInput") != null, 3.0)
	await t.wait(0.4)
	var host = t.scene()
	var scr = t.find(host, "CodeInput")
	t.check(scr != null and t.find(host, "RecordRun") != null and t.find(host, "StartRace") != null, "the race screen has the code box, Race and Record")
	t.check(t.find(host, "LastRun") != null and t.find(host, "LastRun").visible, "your last recorded run is listed with copy buttons")
	var screen = host._editor
	screen.code_input.text = "CJR1-thisisnotreal"
	var bad: Dictionary = screen.check_code()
	t.check(not bad.ok and screen._status.text.contains("damaged"), "a damaged code is explained (%s)" % screen._status.text)
	t.check(not screen.start_race() and t.scene() == host, "a damaged code can't start a race")
	screen.code_input.text = code
	var good: Dictionary = screen.check_code()
	t.check(good.ok and screen._status.text.begins_with("Rival: Level 1"), "a good code shows who you'll race (%s)" % screen._status.text)
	var lv0: int = screen.level
	t.press(t.find(host, "RaceLevelNext"))
	t.check(screen.level <= Progression.unlocked(ID) and screen.level >= lv0, "recording is limited to levels you've reached")
	t.check(screen.start_race(), "Race! starts the race")
	await t.until(func(): return t.scene() is BaseGame and t.scene().state == BaseGame.State.PLAYING, 5.0)
	var g = t.scene()
	t.check(g is BaseGame and g.mode == "ghost" and not g.ghost.is_empty() and g.level == 1, "the race runs on the code's level against the ghost")
	await t.leave_game()
	t.check(t.find(t.scene(), "CodeInput") != null, "Menu returns to the race screen")
	t.press(t.find(t.scene(), "RecordRun"))
	await t.until(func(): return t.scene() is BaseGame and t.scene().state == BaseGame.State.PLAYING, 5.0)
	g = t.scene()
	t.check(g is BaseGame and g.mode == "ghost" and g.ghost.is_empty(), "Record run starts a recording without a ghost")
	await t.leave_game()
