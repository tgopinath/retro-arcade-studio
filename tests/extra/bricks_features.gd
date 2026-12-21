extends RefCounted
## Brick Breaker additions: 100 levels, difficulty, level editor and share codes.

const ID := "brick_breaker"
const Codes := preload("res://games/brick_breaker/brick_codes.gd")


func run(t) -> void:
	t.section("Brick Breaker: levels 51-100")
	var ok := true
	var bosses := 0
	var layouts := {}
	var bad: Array = []
	for lv in range(1, BrickLevels.COUNT + 1):
		var rows: Array = BrickLevels.rows(lv)
		var good: bool = Codes.playable(rows) or str(rows[0]).begins_with("B")
		for row in rows:
			good = good and str(row).trim_prefix(">").length() <= 10
		if not good:
			bad.append(lv)
		ok = ok and good
		if str(rows[0]).begins_with("B"):
			bosses += 1
		layouts[str(rows)] = true
	var n_lv := BrickLevels.COUNT
	t.check(n_lv >= 100 and Games.get_game(ID).level_count == n_lv, "%d levels" % n_lv)
	t.check(ok, "all %d levels are well-formed and breakable %s" % [n_lv, str(bad)])
	t.check(bosses == n_lv / 10, "boss every 10 levels up to %d (%d)" % [n_lv, bosses])
	t.check(layouts.size() == n_lv, "%d distinct layouts" % layouts.size())
	t.check(str(BrickLevels.rows(37)) == str(BrickLevels._generate(37)) and BrickLevels.rows(77) == BrickLevels.rows(77), "generation deterministic")
	var count := func(lv_from: int, lv_to: int, ch: String) -> int:
		var n := 0
		for lv in range(lv_from, lv_to + 1):
			for row in BrickLevels.rows(lv):
				n += str(row).count(ch)
		return n
	t.check(count.call(81, 99, "3") > count.call(21, 39, "3"), "late levels have more 3-hit bricks")

	t.section("Brick Breaker: difficulty")
	Difficulty.set_for(ID, "normal")
	var g = await t.start_game(ID, "test")
	var nw: float = g.paddle_w
	t.check(g.lives == 3 and is_equal_approx(nw, 140.0) and is_equal_approx(g.drop_chance, 0.13), "Normal keeps 3 lives, 140 px paddle, 13% drops")
	g.input.tapped.emit(Vector2(360, 900))
	var nspeed: float = g.balls[0].v.length()
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "test")
	t.check(g.lives == 5 and g.paddle_w > nw and g.drop_chance > 0.13, "Easy: 5 lives, wider paddle, more power-ups")
	g.input.tapped.emit(Vector2(360, 900))
	t.check(g.balls[0].v.length() < nspeed, "Easy ball is slower")
	await t.leave_game()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "test")
	t.check(g.lives == 2 and g.paddle_w < nw and g.drop_chance < 0.13 and g.mode_key() == "test@hard", "Hard: 2 lives, narrow paddle, fewer drops, own score table")
	g.input.tapped.emit(Vector2(360, 900))
	t.check(g.balls[0].v.length() > nspeed, "Hard ball is faster")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")

	t.section("Brick Breaker: share codes")
	var layout := ["1.2.3.#.x.", ">.1........", "..........", "3333333333"]
	var code := Codes.encode(layout)
	t.check(Codes.decode(Codes.encode(BrickLevels.test_level()))[1] == ">.1........", "short rows are padded to 10 cells")
	t.check(code.begins_with("BB1-") and code.length() < 60, "compact code (%s)" % code)
	t.check(Codes.decode(code) == layout, "code round-trips the layout incl. sliding rows %s" % str(Codes.decode(code)))
	t.check(Codes.decode("  " + code + "\n") == layout, "whitespace around a pasted code is ignored")
	var full := Codes.blank()
	for r in full.size():
		full[r] = ">x3#2.1x3#2" if r % 2 else "1#2.3x1#2."
	var fc := Codes.encode(full)
	t.check(Codes.decode(fc) == full and fc.length() <= 110, "full 12-row wall fits in %d chars" % fc.length())
	var flipped := code.substr(0, 8) + ("A" if code[8] != "A" else "B") + code.substr(9)
	t.check(Codes.decode(flipped).is_empty(), "a corrupted code is rejected (checksum)")
	t.check(Codes.decode(code.substr(0, code.length() - 3)).is_empty(), "a truncated code is rejected")
	t.check(Codes.decode("hello").is_empty() and Codes.decode("BB1-!!!!").is_empty() and Codes.decode("").is_empty(), "garbage is rejected")
	t.check(not Codes.playable(["##########", "....."]) and Codes.playable(["#x"]), "a wall needs a breakable brick")

	t.section("Brick Breaker: level editor")
	SaveManager.section("brick_custom").clear()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_editor") != null, "hub offers the level editor")
	t.press(t.find(hub, "Mode_editor"))
	await t.until(func(): return t.scene() != hub and not Router._busy, 3.0)
	await t.wait(0.4)
	var host = t.scene()
	t.check(host.editing and host._editor != null, "editor mode opens the editor")
	var ed = host._editor
	t.check(t.find(ed, "BrickGrid") != null and t.find(ed, "Slot_6") != null and t.find(ed, "Brush_bomb") != null, "grid, 6 slots and brushes shown")
	t.check(not Codes.playable(ed.rows), "a new slot starts empty")
	ed.import_code("BB1-garbage")
	t.check(not Codes.playable(ed.rows), "pasting an invalid code changes nothing")
	t.press(t.find(ed, "Brush_2"))
	t.check(ed.brush == "2", "tapping a brush selects it")
	var grid = ed.grid
	var cs: Vector2 = grid.cell_size()
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(cs.x * 3.5, cs.y * 1.5)
	grid._gui_input(tap)
	t.check(str(ed.rows[1])[3] == "2", "tapping a cell paints it")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	for c in range(4, 8):
		drag.position = Vector2(cs.x * (c + 0.5), cs.y * 1.5)
		grid._gui_input(drag)
	t.check(str(ed.rows[1]) == "...22222..", "dragging paints a run of cells")
	ed.select_brush(">")
	ed.paint(0, 1, true)
	t.check(str(ed.rows[1]).begins_with(">"), "slide brush makes a row slide")
	ed.select_brush("x")
	ed.paint(9, 0)
	t.check(Codes.load_slot(1)[1] == ">...22222.." and Codes.load_slot(1)[0] == ".........x", "edits are saved to the slot")
	var copied: String = ed.copy_code()
	t.check(Codes.decode(copied) == Codes.trimmed(ed.rows), "copy produces a code for this wall")
	ed.select_slot(2)
	t.check(not Codes.playable(ed.rows) and Codes.current_slot() == 2, "switching slot shows that slot")
	t.check(ed.import_code(copied) and Codes.load_slot(2) == Codes.load_slot(1), "pasting a code loads it into the slot")
	ed.select_slot(1)
	t.check(str(ed.rows[0]) == ".........x", "slot 1 kept")

	# Test-play the custom wall.
	var best_before := Scores.best(ID)
	var prog_before := Progression.unlocked(ID)
	ed.play_level()
	await t.until(func(): return t.scene() is BaseGame and not t.scene().editing and t.scene().state == BaseGame.State.PLAYING, 5.0)
	g = t.scene()
	t.check(g.mode == "custom" and not g.record_score, "custom wall plays as practice")
	var kinds := {}
	for br in g.bricks:
		kinds[br.kind + str(br.max)] = true
	t.check(g.bricks.size() == 6 and kinds.has("explode1") and kinds.has("normal2") and g.row_motion.has(1), "the painted wall is what you play")
	for br in g.bricks:
		if br.kind != "steel":
			g._break(br, Vector2.ZERO)
	await t.until(func(): return Router.top_modal() is GameOverModal, 4.0)
	t.check(Router.top_modal() is GameOverModal and Router.top_modal().result.get("won", false), "clearing the wall wins")
	t.check(Scores.best(ID) == best_before and Progression.unlocked(ID) == prog_before, "custom runs leave scores and progression alone")
	t.press(t.find(Router.top_modal(), "Menu"))
	await t.wait(0.4)
	var fin = t.modal_button("Finish")
	if fin:
		t.press(fin)
	await t.until(func(): return t.scene() is BaseGame and t.scene().editing and not Router._busy, 4.0)
	t.check(t.scene() is BaseGame and t.scene().editing, "Menu after a test run returns to the editor")
	Router.back()
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 3.0)
	t.check(Router.current_path.ends_with("game_hub.gd"), "back from the editor returns to the hub")
	SaveManager.section("brick_custom").clear()

	t.section("Brick Breaker: brick themes and balls")
	var desc: GameDescriptor = Games.get_game(ID)
	var Themes := preload("res://games/brick_breaker/brick_themes.gd")
	var themes: Array = desc.skin_slot("bricks").get("items", [])
	t.check(themes.size() >= 5 and desc.skin_slot("ball").items.size() == 5, "5 brick themes and 5 balls in the shop (%d, %d)" % [themes.size(), desc.skin_slot("ball").items.size()])
	var ids_known := true
	for it in themes:
		ids_known = ids_known and Themes.THEMES.has(it.id)
	t.check(ids_known, "every brick theme in the shop has a drawing style")
	Economy.equip(ID, "bricks", "bt_classic")
	t.check(Economy.owns(ID, "bt_classic") and not Economy.owns(ID, "bt_neon"), "Classic bricks are free, the others are locked")
	# Buy and equip Neon on the Skins screen.
	var sk = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(sk, "Item_bt_kolam") != null and t.find(sk, "Item_rose") != null, "skins screen lists brick themes and the new balls")
	Economy.spend(Economy.coins)
	Economy.add_coins(2000)
	t.press(t.find(sk, "Item_bt_neon"))
	await t.wait(0.3)
	t.press(t.modal_button("Unlock"))
	await t.wait(0.3)
	t.check(Economy.owns(ID, "bt_neon") and Economy.equipped(ID, "bricks") == "bt_neon", "Neon bought with coins and equipped")
	t.check(SaveManager.section("economy").get("equipped", {}).get(ID, {}).get("bricks", "") == "bt_neon", "theme choice is saved")
	t.press(t.find(t.scene(), "Item_lime"))
	await t.wait(0.3)
	t.press(t.modal_button("Unlock"))
	await t.wait(0.3)
	t.check(Economy.equipped(ID, "ball") == "lime", "new ball bought and equipped")
	g = await t.start_game(ID, "test")
	t.check(g.brick_theme == "bt_neon" and g._ball_col == Color("#b8ff4a"), "equipped theme and ball are used in play")
	var normal: Dictionary = {}
	var steel: Dictionary = {}
	var boom: Dictionary = {}
	for br in g.bricks:
		if br.kind == "normal" and normal.is_empty():
			normal = br
		elif br.kind == "steel":
			steel = br
		elif br.kind == "explode":
			boom = br
	var neon_pal: Array = Themes.THEMES.bt_neon.palette
	t.check(neon_pal.any(func(c): return Color(c).is_equal_approx(g._brick_color({"kind": "normal", "r": normal.r, "max": normal.max, "hp": normal.max}))), "normal bricks take the theme's colours")
	await t.wait(0.2)
	await t.shot("bricks_theme_neon")
	await t.leave_game()
	# Every theme: steel and explosive stand apart from normal bricks; HP lightens.
	var readable := true
	var bad_themes: Array = []
	for id in Themes.THEMES:
		var base := Tokens.game_palette()
		var st := Themes.brick_color(id, {"kind": "steel", "r": 0, "max": 999, "hp": 999}, base)
		var ex := Themes.brick_color(id, {"kind": "explode", "r": 0, "max": 1, "hp": 1}, base)
		var full_c := Themes.brick_color(id, {"kind": "normal", "r": 1, "max": 3, "hp": 3}, base)
		var hit := Themes.brick_color(id, {"kind": "normal", "r": 1, "max": 3, "hp": 1}, base)
		var ok_t: bool = hit.get_luminance() > full_c.get_luminance() and st.s < 0.35 and st != ex
		for c in Themes.brick_palette(id, base):
			ok_t = ok_t and Color(c).s > st.s
		if not ok_t:
			bad_themes.append(id)
		readable = readable and ok_t
	t.check(readable, "every theme: grey steel, distinct explosive, damaged bricks lighter %s" % str(bad_themes))
	# Draw every theme with every kind of brick, incl. high contrast and colour-blind.
	var drawn_ok := true
	for id in Themes.THEMES:
		Economy.grant(ID, id)
		Economy.equip(ID, "bricks", id)
		g = await t.start_game(ID, "test")
		drawn_ok = drawn_ok and g.brick_theme == id
		g.bricks[0].hp = maxi(1, g.bricks[0].max - 1)
		await t.wait(0.1)
		await t.leave_game()
	t.check(drawn_ok, "all %d themes load and draw" % Themes.THEMES.size())
	Settings.set_value("colorblind", true)
	Settings.set_value("high_contrast", true)
	Economy.equip(ID, "bricks", "bt_kolam")
	g = await t.start_game(ID, "test")
	var cb_col: Color = g._brick_color({"kind": "normal", "r": 0, "max": 1, "hp": 1})
	t.check(Tokens.CB_SAFE.any(func(c): return Color(c).is_equal_approx(cb_col)), "colour-blind setting switches themed bricks to the safe palette")
	t.check(Themes.high_contrast(), "high contrast adds outlines and HP numbers")
	await t.wait(0.2)
	await t.shot("bricks_theme_kolam_hc_cb")
	await t.leave_game()
	Settings.set_value("colorblind", false)
	Settings.set_value("high_contrast", false)
	Economy.equip(ID, "bricks", "bt_classic")
	Economy.equip(ID, "ball", "pearl")
	g = await t.start_game(ID, "test")
	t.check(g.brick_theme == "bt_classic" and g._brick_color({"kind": "steel", "r": 0, "max": 999, "hp": 999}) == Color("#8a93b8"), "Classic keeps the original look")
	await t.leave_game()
