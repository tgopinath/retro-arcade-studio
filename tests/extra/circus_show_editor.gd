extends RefCounted
## Circus Jump v1.3: show editor (platforms, moving platforms, trampolines,
## tightrope, hoops, hazards, stars), 6 slots, CJ1- share codes, and the
## autopilot check, replayed in the real game by the shared circus_bot.

const ID := "circus_jump"
const C := preload("res://games/circus_jump/circus_custom.gd")


static func make(spec: Array) -> Dictionary:
	var lay := C.blank()
	for s in spec:
		for c in range(s[0], s[1] + 1):
			C.paint(lay, c, s[2], s[3])
	return lay


## Hand-built sample shows, one per element family plus a mix.
static func samples() -> Dictionary:
	return {
		"ground and hazards": make([[0, 13, 5, "="], [3, 3, 5, "^"], [7, 7, 5, "O"], [5, 5, 5, "*"], [10, 10, 5, "^"]]),
		"trampolines": make([[0, 2, 5, "="], [3, 4, 5, "T"], [7, 8, 5, "T"], [10, 14, 5, "="], [6, 6, 2, "*"]]),
		"tightrope": make([[0, 1, 5, "="], [2, 11, 5, "-"], [5, 5, 5, "^"], [9, 9, 5, "^"], [12, 14, 5, "="], [7, 7, 5, "*"]]),
		"platforms": make([[0, 2, 5, "="], [3, 4, 4, "="], [5, 6, 3, "="], [8, 9, 4, "~"], [11, 14, 5, "="], [5, 5, 3, "*"]]),
		"mixed": make([[0, 3, 5, "="], [2, 2, 5, "^"], [4, 4, 5, "T"], [6, 8, 4, "="], [7, 7, 4, "O"], [9, 14, 4, "-"], [12, 12, 4, "^"], [15, 15, 5, "T"], [18, 22, 5, "="], [20, 20, 5, "O"], [13, 13, 4, "*"]]),
	}


## A seeded random show (runs of 2-4 pieces of one kind, rows 3-5, some items).
static func random_show(sd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var lay := C.blank()
	var c := 0
	var row := 5
	while c < 24:
		var kind: String = ["=", "=", "~", "T", "-"][rng.randi() % 5]
		var n := rng.randi_range(2, 4)
		row = clampi(row + rng.randi_range(-1, 1), 3, 5)
		for k in n:
			C.paint(lay, c + k, row, kind)
		if n >= 3 and rng.randf() < 0.6:
			C.paint(lay, c + 1, row, ["O", "^", "*"][rng.randi() % 3])
		c += n + rng.randi_range(0, 1)
	return lay


func run(t) -> void:
	t.section("Circus Jump: show editor")
	_rules(t)
	_codes(t)
	_world(t)
	await _replay(t)
	await _rope(t)
	await _editor(t)


func _rules(t) -> void:
	var g = load("res://games/circus_jump/circus_game.gd")
	t.check(C.GRAVITY == g.GRAVITY and C.HOLD_GRAVITY == g.HOLD_GRAVITY and C.JUMP_V == g.JUMP_V and C.HOP_V == g.HOP_V \
		and C.TRAMP_V == g.TRAMP_V and C.SUPER_V == g.SUPER_V and C.H_STAND == g.H_STAND and C.W_BODY == g.W_BODY, "the autopilot uses the game's own physics constants")
	var lay := C.blank()
	t.check(not C.paint(lay, 2, 5, "O") and not C.paint(lay, 2, 5, "^") and C.item_at(lay, 2, 5) == ".", "hoops and hazards need a platform or tightrope under them")
	t.check(C.paint(lay, 2, 5, "*") and C.item_at(lay, 2, 5) == "*", "stars go anywhere")
	C.paint(lay, 3, 5, "=")
	t.check(C.paint(lay, 3, 5, "O") and C.item_at(lay, 3, 5) == "O", "a hoop sits on a platform")
	C.paint(lay, 3, 5, "T")
	t.check(C.terrain_at(lay, 3, 5) == "T" and C.item_at(lay, 3, 5) == ".", "repainting the ground as a trampoline drops the hoop")
	C.paint(lay, 3, 5, "-")
	C.paint(lay, 3, 5, "^")
	t.check(C.item_at(lay, 3, 5) == "^", "a hazard on a tightrope (a bird)")
	C.paint(lay, 3, 5, ".")
	t.check(C.terrain_at(lay, 3, 5) == "." and C.item_at(lay, 3, 5) == ".", "erase clears the cell")
	t.check(C.COLS == 40 and C.ROWS == 6 and C.SLOTS == 6, "40 x 6 show grid and 6 slots")


func _codes(t) -> void:
	var all := samples()
	var rt := true
	for k in all:
		var code := C.encode(all[k])
		rt = rt and code.begins_with("CJ1-") and C.decode(code) == all[k]
	t.check(rt, "every sample show round-trips through its CJ1- code")
	var code: String = C.encode(all.mixed)
	t.check(code.length() < 140, "codes stay short (%d chars for the mixed show)" % code.length())
	t.check(C.decode("  " + code + "\n") == all.mixed, "whitespace around a pasted code is ignored")
	var flipped := code.substr(0, 10) + ("A" if code[10] != "A" else "B") + code.substr(11)
	t.check(C.decode(flipped).is_empty(), "a corrupted code is rejected (checksum)")
	t.check(C.decode(code.substr(0, code.length() - 3)).is_empty(), "a truncated code is rejected")
	t.check(C.decode("hello").is_empty() and C.decode("CJ1-!!!!").is_empty() and C.decode("").is_empty() \
		and C.decode("BB1-AQQAAAAAAAAAAAAAAA").is_empty(), "garbage and other games' codes are rejected")
	var bad := C.blank()
	C.paint(bad, 0, 5, "T")
	bad.i[5] = "O" + str(bad.i[5]).substr(1)      # a hoop on a trampoline can't be painted
	t.check(C.decode(C.encode(bad)).is_empty(), "a code with an impossible piece is rejected")
	var dense := C.blank()
	for c in C.COLS:
		for r in C.ROWS:
			C.paint(dense, c, r, ["=", "~", "T", "-"][(c + r) % 4])
			C.paint(dense, c, r, ["*", "O", "^", "."][(c * 3 + r) % 4])
	var dc := C.encode(dense)
	t.check(C.decode(dc) == dense and dc.length() < 700, "a packed 40-column show still round-trips (%d chars)" % dc.length())


func _world(t) -> void:
	var w := C.world(samples().mixed, 900.0)
	var kinds := {}
	for s in w.surfaces:
		kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
	t.check(kinds.get("tramp", 0) == 2 and kinds.get("rope", 0) == 1 and kinds.get("platform", 0) == 1, "neighbouring cells merge into one surface (%s)" % str(kinds))
	t.check(w.surfaces[0].x0 == 0.0 and w.surfaces[0].y == 900.0 and w.finish_x == C.col_x(23) + C.FINISH_IN, "opening floor, closing floor and the finish flag")
	var hk := {}
	for h in w.hazards:
		hk[h.kind] = true
	t.check(hk.has("hoop") and hk.has("pot") and hk.has("bird") and w.stars.size() == 1, "hoops, pots, birds and stars are placed")
	var pw := C.world(samples().platforms, 900.0)
	t.check(pw.surfaces.any(func(s): return s.kind == "platform" and int(s.axis) == 1 and float(s.amp) > 0.0), "moving platforms bob")


func _replay(t) -> void:
	var all := samples()
	for sd in [1, 4, 10, 13]:
		all["generated #%d" % sd] = random_show(sd)
	for k in all:
		var res: Dictionary = C.check(all[k])
		t.check(res.ok and not res.plan.is_empty(), "autopilot finds a way through '%s' (%d steps, %d nodes)" % [k, res.plan.size(), int(res.get("nodes", 0))])
		var g = await t.start_game(ID, "custom", {"code": C.encode(all[k]), "slot": 1})
		t.check(g.act == g.CUSTOM_ACT and not g.record_score and g.surfaces.size() == C.world(all[k], g.gy).surfaces.size(), "'%s' plays as a custom show (practice)" % k)
		g.custom_plan = res.plan
		g.set_meta("bot_i", 0)
		var lives0: int = g.lives
		await t.until(func(): return t.circus_bot(g), 40.0)
		g.input.holding = false
		t.check(g.state == BaseGame.State.OVER and g.lives == lives0, "the game's autopilot replays '%s' to the finish without losing a life %s" % [k, str(g.fail_log)])
		await t.leave_game()
	var imp := make([[0, 2, 5, "="], [10, 12, 5, "="]])
	var r2: Dictionary = C.check(imp)
	t.check(not r2.ok and "column" in str(r2.reason), "a gap nobody can jump is reported: %s" % r2.reason)
	t.check(not C.check(C.blank()).ok, "an empty show isn't playable")
	t.check(C.check(all.mixed).plan == C.check(all.mixed).plan, "the check is deterministic")
	var solvable := 0
	for sd in range(1, 21):
		if C.check(random_show(sd)).ok:
			solvable += 1
	t.check(solvable >= 12 and solvable < 20, "the check tells playable shows from impossible ones (%d of 20 random shows pass)" % solvable)


func _rope(t) -> void:
	var g = await t.start_game(ID, "custom", {"code": C.encode(samples().tightrope)})
	var ri := -1
	for i in g.surfaces.size():
		if g.surfaces[i].kind == "rope":
			ri = i
	var rope: Dictionary = g.surfaces[ri]
	g.run_speed = 0.0
	g.px = rope.x0 + 200.0
	g.py = rope.y
	g.vy = 0.0
	g.on_surface = ri
	g._on_touch(Vector2(100, 400))
	t.check(g.on_surface == ri, "on a tightrope a tap balances instead of jumping")
	g._on_swipe(Vector2i.UP)
	t.check(g.on_surface == -1 and is_equal_approx(g.vy, g.HOP_V), "swipe up hops off the tightrope")
	await t.leave_game()


func _editor(t) -> void:
	SaveManager.section("circus_custom").clear()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_editor") != null, "hub offers the show editor")
	t.press(t.find(hub, "Mode_editor"))
	await t.until(func(): return t.scene() != hub and not Router._busy, 3.0)
	await t.wait(0.4)
	var host = t.scene()
	t.check(host.editing and host._editor != null, "editor mode opens the editor")
	var ed = host._editor
	t.check(t.find(ed, "ShowGrid") != null and t.find(ed, "Slot_6") != null, "grid and 6 slots shown")
	var keys := ["erase", "platform", "moving", "tramp", "rope", "hoop", "hazard", "star"]
	t.check(keys.all(func(k): return t.find(ed, "Brush_" + k) != null), "brushes: platform, moving, trampoline, tightrope, hoop, hazard, star, erase")
	t.check(C.piece_count(ed.layout) == 0, "a new slot starts empty")
	t.check(not ed.import_code("CJ1-garbage") and C.piece_count(ed.layout) == 0, "pasting an invalid code changes nothing")
	t.check(ed.copy_code() == "", "an empty show can't be shared")
	t.press(t.find(ed, "Brush_platform"))
	t.check(ed.brush == "=", "tapping a brush selects it")
	var grid = ed.grid
	var cs: Vector2 = grid.cell_size()
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(cs.x * 0.5, cs.y * 5.5)
	grid._gui_input(tap)
	t.check(C.terrain_at(ed.layout, 0, 5) == "=", "tapping a cell paints it")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	for c in range(1, 10):
		drag.position = Vector2(cs.x * (c + 0.5), cs.y * 5.5)
		grid._gui_input(drag)
	t.check(str(ed.layout.t[5]).begins_with("=========="), "dragging paints a run of cells")
	ed.select_brush("O")
	t.check(not ed.paint(4, 2), "a hoop in mid-air is refused")
	t.check(ed.paint(6, 5) and C.item_at(ed.layout, 6, 5) == "O", "a hoop on the floor")
	ed.set_page(1)
	ed.select_brush("=")
	for c in 4:
		ed.paint(c, 5)
	t.check(C.terrain_at(ed.layout, 13, 5) == "=" and ed.page == 1, "paging shows columns 11-20")
	ed.set_page(0)
	t.check(C.load_slot(1) == ed.layout and C.has_slot(1), "edits are saved to the slot")
	var res: Dictionary = ed.run_check(true)
	t.check(res.ok and "Playable" in str(t.find(ed, "CheckResult").text), "Check runs the autopilot and shows the result")
	var copied: String = ed.copy_code()
	t.check(C.decode(copied) == ed.layout, "copy produces a code for this show")
	ed.select_slot(2)
	t.check(C.piece_count(ed.layout) == 0 and C.current_slot() == 2, "switching slot shows that slot")
	t.check(ed.import_code(copied) and C.load_slot(2) == C.load_slot(1), "pasting a code loads it into the slot")
	ed.select_slot(3)
	ed.import_code(C.encode(make([[0, 2, 5, "="], [10, 12, 5, "="]])))
	t.check(ed.copy_code() == "" and not ed.last_check.ok, "a show the autopilot can't finish can't be shared")
	ed.select_slot(1)

	# Play the show from the editor.
	var best_before := Scores.best(ID)
	var prog_before := Progression.unlocked(ID)
	ed.play_show()
	await t.until(func(): return t.scene() is BaseGame and not t.scene().editing and t.scene().state == BaseGame.State.PLAYING, 5.0)
	var g = t.scene()
	t.check(g.mode == "custom" and g.act == g.CUSTOM_ACT and g.hazards.size() == 1, "the painted show is what you play")
	g._act_complete()
	await t.until(func(): return Router.top_modal() is GameOverModal, 4.0)
	t.check(Router.top_modal() is GameOverModal and Router.top_modal().result.get("won", false), "reaching the flag wins the show")
	t.check(Scores.best(ID) == best_before and Progression.unlocked(ID) == prog_before, "custom shows leave scores and progression alone")
	t.press(t.find(Router.top_modal(), "Menu"))
	await t.wait(0.4)
	var fin = t.modal_button("Finish")
	if fin:
		t.press(fin)
	await t.until(func(): return t.scene() is BaseGame and t.scene().editing and not Router._busy, 4.0)
	t.check(t.scene() is BaseGame and t.scene().editing, "Menu after a test run returns to the editor")
	await t.shot("circus_10_show_editor")
	Router.back()
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 3.0)
	t.check(Router.current_path.ends_with("game_hub.gd"), "back from the editor returns to the hub")
	SaveManager.section("circus_custom").clear()
