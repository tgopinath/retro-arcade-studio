extends RefCounted
## Brick Breaker community levels: BB1- share codes (round trip over many walls,
## codes inside a share message, every damaged/foreign/newer/impossible code
## refused with a reason), the editor's Share and Import, and the Level of the
## day (deterministic per date, checked clearable, plays as its own mode).
## Run alone with: -- --only=bricks

const Codes := preload("res://games/brick_breaker/brick_codes.gd")
const LOTD := preload("res://games/brick_breaker/brick_daily.gd")
const ID := "brick_breaker"
const B64 := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"


static func _random_wall(rng: RandomNumberGenerator) -> Array:
	var rows: Array = []
	var n := rng.randi_range(1, Codes.MAX_ROWS)
	for r in n:
		var s := ""
		for c in Codes.COLS:
			s += Codes.CELLS[rng.randi() % Codes.CELLS.size()]
		rows.append((">" if rng.randf() < 0.3 else "") + s)
	if not Codes.playable(rows):
		rows[0] = str(rows[0]).trim_prefix(">").substr(1).insert(0, "1")
	return Codes.trimmed(rows)


## Hand-built code bytes with a valid checksum (for "impossible contents" checks).
static func _forge(bytes: PackedByteArray) -> String:
	var ck := Codes._fletcher(bytes)
	var b := bytes.duplicate()
	b.append((ck >> 8) & 0xff)
	b.append(ck & 0xff)
	return Codes.PREFIX + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


func run(t) -> void:
	t.section("Brick share codes: round trip")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var ok := true
	var longest := 0
	for k in 300:
		var w := _random_wall(rng)
		var code := Codes.encode(w)
		longest = maxi(longest, code.length())
		if Codes.decode(code) != w or not code.begins_with("BB1-"):
			ok = false
	t.check(ok, "300 random walls (every brick type, sliding rows, 1-12 rows) round-trip")
	t.check(longest <= 110, "longest code is %d characters" % longest)
	var wall := ["1.2.3.#.x.", ">x#321.....", "..........", "3333333333"]
	var code := Codes.encode(wall)
	t.check(Codes.decode(Codes.share_text(code)) == wall, "a code inside the share message is found")
	t.check(Codes.decode("Here you go:\n" + code.substr(0, 30) + "\n" + code.substr(30) + ".\nhave fun") == wall, "a code split over lines by a chat app still loads")
	t.check(Codes.problem(code) == "" and Codes.problem(Codes.share_text(code)) == "", "valid codes have no problem")

	t.section("Brick share codes: rejection")
	var body := code.substr(Codes.PREFIX.length())
	var changed_ok := true
	var refused := 0
	var tried := 0
	for i in body.length():
		for ch in ["A", "g", "Q", "9", "-"]:
			if body[i] == ch:
				continue
			var damaged: String = Codes.PREFIX + body.substr(0, i) + ch + body.substr(i + 1)
			tried += 1
			var got: Array = Codes.decode(damaged)
			if got.is_empty():
				refused += 1
			elif got != wall:
				changed_ok = false   # a damaged code must never load a different wall
	t.check(changed_ok, "no single changed character loads a different wall (%d/%d refused, the rest only touch unused padding bits)" % [refused, tried])
	t.check(refused >= tried - 4, "almost every changed character is refused outright")
	t.check(Codes.decode(code.substr(0, code.length() - 1)).is_empty() and Codes.decode(code.substr(0, 10)).is_empty(), "truncated codes are refused")
	t.check(Codes.decode(code + "AAAA").is_empty(), "extended codes are refused")
	t.check(Codes.decode("").is_empty() and Codes.decode("hello world").is_empty() and Codes.decode("BB1-").is_empty() and Codes.decode("BB1-****").is_empty(), "empty and garbage text is refused")
	t.check(Codes.decode("TK1-" + body).is_empty() and Codes.problem("TK1-" + body).contains("isn't a Brick Breaker"), "another game's code is refused and named")
	t.check(Codes.decode("BB2-" + body).is_empty() and Codes.problem("BB2-" + body).contains("newer version"), "a newer version's code asks for an update")
	t.check(Codes.problem(code.substr(0, code.length() - 2)).contains("damaged"), "a damaged code says so")
	t.check(Codes.problem("").contains("Paste"), "an empty box asks for a code")
	# Valid checksum, impossible contents.
	t.check(Codes.decode(_forge(PackedByteArray([2, 1, 0, 0x11, 0x11, 0x11, 0x11, 0x11]))).is_empty(), "wrong version byte refused")
	t.check(Codes.decode(_forge(PackedByteArray([1, 1, 0, 0x91, 0x11, 0x11, 0x11, 0x11]))).is_empty(), "unknown brick type refused")
	t.check(Codes.decode(_forge(PackedByteArray([1, 1, 2, 0x11, 0x11, 0x11, 0x11, 0x11]))).is_empty(), "bad row flag refused")
	t.check(Codes.decode(_forge(PackedByteArray([1, 13, 0, 0x11, 0x11, 0x11, 0x11, 0x11]))).is_empty(), "too many rows refused")
	t.check(Codes.decode(_forge(PackedByteArray([1, 1, 0, 0x11, 0x11, 0x11, 0x11, 0x11]))) == ["1111111111"], "the same bytes with sane values load")
	var steel_only := Codes.encode(["##########"])
	t.check(not Codes.decode(steel_only).is_empty() and Codes.problem(steel_only).contains("no brick"), "a steel-only wall decodes but is refused with a reason")

	t.section("Brick editor: every brick type, share and import")
	SaveManager.section("brick_custom").clear()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_lotd") != null and t.find(hub, "Mode_editor") != null, "hub offers Level of the day and the editor")
	t.press(t.find(hub, "Mode_editor"))
	await t.until(func(): return t.scene() != hub and not Router._busy, 3.0)
	await t.wait(0.4)
	var ed = t.scene()._editor
	var r := 0
	for br in ["1", "2", "3", "#", "x"]:
		ed.select_brush(br)
		for c in Codes.COLS:
			ed.paint(c, r)
		r += 1
	ed.select_brush(">")
	ed.paint(0, 5, true)
	ed.select_brush("1")
	ed.paint(5, 5)
	var painted: Array = Codes.trimmed(ed.rows)
	t.check(painted == ["1111111111", "2222222222", "3333333333", "##########", "xxxxxxxxxx", ">.....1...."], "every brick type and a sliding row can be placed %s" % str(painted))
	t.check(Codes.load_slot(1).slice(0, 6) == ed.rows.slice(0, 6), "the wall is saved locally in its slot")
	t.check(t.find(ed, "ShareCode") != null and t.find(ed, "CopyCode") != null and t.find(ed, "PasteCode") != null, "Share, Copy and Import buttons")
	t.check_buttons_wired(ed, "brick editor")
	await t.shot("editor_screen")
	ShareKit.last_shared = ""
	var shared: String = ed.share_level()
	t.check(shared != "" and ShareKit.last_shared.contains(shared) and Codes.decode(ShareKit.last_shared) == painted, "Share sends a message with this wall's code")
	ed.select_slot(3)
	var m: Modal = ed.open_import("nonsense")
	await t.wait(0.3)
	t.check(Router.top_modal() == m and t.find(m, "ImportInput") != null, "Import opens a code box")
	t.check_buttons_wired(m, "import dialog")
	await t.shot("editor_import")
	var st: Label = t.find(m, "ImportStatus")
	t.check(st.text.contains("isn't a Brick Breaker"), "a bad code is explained (%s)" % st.text)
	t.check(not ed.import_load() and not Codes.playable(ed.rows), "Load refuses it and the slot stays empty")
	var box: LineEdit = t.find(m, "ImportInput")
	box.text = Codes.share_text(shared)
	box.text_changed.emit(box.text)
	t.check(st.text.begins_with("Looks good"), "a good code is confirmed before loading (%s)" % st.text)
	t.check(ed.import_load(), "Load imports it")
	await t.wait(0.3)
	t.check(not (Router.top_modal() is Modal) and Codes.trimmed(Codes.load_slot(3)) == painted and Codes.current_slot() == 3, "the friend's wall is in slot 3")
	ed.select_slot(1)
	ed.play_level()
	await t.until(func(): return t.scene() is BaseGame and not t.scene().editing and t.scene().state == BaseGame.State.PLAYING, 5.0)
	var g = t.scene()
	var kinds := {}
	for br in g.bricks:
		kinds[br.kind + str(br.max)] = true
	t.check(g.mode == "custom" and kinds.has("normal1") and kinds.has("normal2") and kinds.has("normal3") and kinds.has("steel999") and kinds.has("explode1") and g.row_motion.has(5), "test-play uses every painted type")
	await t.leave_game()
	await t.until(func(): return t.scene() is BaseGame and t.scene().editing and not Router._busy, 4.0)
	Router.back()
	await t.until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy, 3.0)
	SaveManager.section("brick_custom").clear()

	t.section("Level of the day: generator")
	var a := LOTD.level_for("2026-12-30")
	var b := LOTD.level_for("2026-12-30")
	t.check(a.rows == b.rows and a.seed == b.seed, "the same date gives the same wall")
	t.check(LOTD.seed_for("2026-12-30") == 1721840049, "the date seed is a fixed FNV-1a hash (same on every device)")
	var all_ok := true
	var fallback := 0
	var max_tries := 0
	var distinct := {}
	var same_as_yesterday := 0
	var prev: Array = []
	var bad := ""
	var first_day := WeekClock.day_index("2026-01-01")
	for k in 730:
		var d := WeekClock.date_of(first_day + k)
		var lv := LOTD.level_for(d)
		max_tries = maxi(max_tries, int(lv.tries))
		if int(lv.tries) > LOTD.MAX_TRIES:
			fallback += 1
		var rep := LOTD.check(lv.rows)
		if not rep.ok or Codes.decode(Codes.encode(lv.rows)) != lv.rows or lv.rows.size() > Codes.MAX_ROWS:
			all_ok = false
			bad = "%s %s" % [d, str(rep.reasons)]
		distinct[str(lv.rows)] = true
		if lv.rows == prev:
			same_as_yesterday += 1
		prev = lv.rows
	t.check(all_ok, "730 days: every wall passes the quality and reachability check and fits a share code %s" % bad)
	t.check(fallback == 0, "no day needed the fallback wall (most tries %d)" % max_tries)
	t.check(distinct.size() >= 720 and same_as_yesterday == 0, "%d different walls, never the same two days running" % distinct.size())
	t.check(LOTD.level_for("2026-12-28").title.begins_with("Monday") and LOTD.level_for("2027-01-03").title.begins_with("Sunday"), "each day has its own name")

	t.section("Level of the day: check")
	t.check(LOTD.unreachable(["1111111111", "##########"]) == 10, "bricks behind a full steel row are unreachable")
	t.check(LOTD.unreachable(["1111111111", "#########."]) == 0, "a one-cell gap is enough")
	t.check(LOTD.unreachable(["..........", ".###......", ".#1#......", ".###......"]) == 1, "a brick boxed in steel is found")
	var sealed := LOTD.check(["1231231231", "1231231231", "x123123123", "##########"])
	t.check(not sealed.ok and str(sealed.reasons).contains("sealed"), "check refuses a sealed wall %s" % str(sealed.reasons))
	t.check(not LOTD.check(["1111", ".........."]).ok, "check refuses malformed rows")
	t.check(not LOTD.check(["1111111111"]).ok, "check refuses a wall with too few bricks / kinds")
	t.check(not LOTD.check([">12312312#", "1231231231", "3213213213"]).ok, "check refuses steel on a sliding row")
	t.check(not LOTD.check(["xxxxxxxxxx", "xx12312312", "1231231231"]).ok, "check refuses too many bombs")
	t.check(LOTD.check(["1231231231", "3213213213", ".x..##..x."]).ok, "a fair wall passes")

	t.section("Level of the day: play")
	Daily.date_override = "2026-12-30"
	SaveManager.section("brick_lotd").clear()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "lotd")
	var today := LOTD.level_for("2026-12-30")
	t.check(g.mode == "lotd" and g.lotd.rows == today.rows and g.difficulty == "normal", "the run plays today's wall on Normal")
	var n := 0
	for row in today.rows:
		for ch in str(row).trim_prefix(">"):
			if ch != ".":
				n += 1
	t.check(g.bricks.size() == n, "all %d bricks are in the run" % n)
	await t.shot("lotd_run")
	var c0 := Economy.coins
	for br in g.bricks:
		if br.kind != "steel" and br.alive:
			g._break(br, Vector2.ZERO)
	await t.until(func(): return Router.top_modal() is GameOverModal, 4.0)
	var m2 = Router.top_modal()
	t.check(m2 is GameOverModal and m2.result.title == "Level of the day cleared!" and str(m2.result.lines).contains("First clear today"), "clearing it pays the first-clear reward")
	t.check(t.find(m2, "CopyLotdCode") != null, "the result card offers the wall's code")
	t.check(SaveManager.as_int(SaveManager.section("brick_lotd").get("stars", 0)) > 0, "today's stars are saved")
	await t.leave_game()
	g = await t.start_game(ID, "lotd")
	for br in g.bricks:
		if br.kind != "steel" and br.alive:
			g._break(br, Vector2.ZERO)
	await t.until(func(): return Router.top_modal() is GameOverModal, 4.0)
	t.check(not str(Router.top_modal().result.lines).contains("First clear today"), "the reward is paid once a day")
	await t.leave_game()
	Daily.date_override = ""
	Difficulty.set_for(ID, "normal")
	SaveManager.section("brick_lotd").clear()
