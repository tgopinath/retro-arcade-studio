extends RefCounted
## Mini Tank Battle: map editor + share codes, boat power-up, collectable chassis.

const ID := "tank_battle"
const Codes := preload("res://games/tank_battle/tank_codes.gd")


func run(t) -> void:
	await _codes(t)
	await _editor(t)
	await _boat(t)
	await _chassis(t)
	await _shop(t)


static func _put(rows: Array, c: Vector2i, ch: String) -> void:
	rows[c.y] = str(rows[c.y]).substr(0, c.x) + ch + str(rows[c.y]).substr(c.x + 1)


func _codes(t) -> void:
	t.section("Tank: custom map rules and share codes")
	var m := Codes.default_map()
	t.check(Codes.playable(m) and m.size() == 13 and str(m[0]).length() == 13, "the default map is a playable 13x13 arena")
	var g: Array = Codes.to_grid(m)
	t.check(GridKit.at(g, TankLevels.BASE_CELL) == TankLevels.BASE and GridKit.at(g, Vector2i(0, 0)) == TankLevels.EMPTY, "markers turn into the core and open floor")
	# A busy map round-trips exactly.
	var busy := Codes.default_map()
	var tiles := ["1", "#", "~", "%", "*"]
	for i in 30:
		_put(busy, Vector2i((i * 5) % 13, 2 + (i * 3) % 8), tiles[i % tiles.size()])
	t.check(Codes.playable(busy), "busy test map is playable (%s)" % str(Codes.problems(busy)))
	var code := Codes.encode(busy)
	t.check(code.begins_with("TK1-") and code.length() <= 130, "share code is TK1-… and %d chars" % code.length())
	t.check(Codes.decode(code) == busy, "share code round-trips every tile and marker")
	t.check(Codes.decode("  " + code + "\n") == busy, "whitespace around a pasted code is ignored")
	var mid := code.length() / 2
	var flipped := code.substr(0, mid) + ("A" if code[mid] != "A" else "B") + code.substr(mid + 1)
	t.check(Codes.decode(flipped).is_empty(), "a code with a changed character fails the checksum")
	t.check(Codes.decode(code.substr(0, code.length() - 4)).is_empty(), "a truncated code is rejected")
	t.check(Codes.decode("hello").is_empty() and Codes.decode("TK1-!!!").is_empty() and Codes.decode("").is_empty()
		and Codes.decode("BB1-" + code.substr(4)).is_empty(), "garbage and other games' codes are rejected")
	# Rules
	var two_cores := Codes.default_map()
	_put(two_cores, Vector2i(2, 6), "B")
	t.check(not Codes.playable(two_cores), "a map needs exactly one core")
	var no_spawn := Codes.default_map()
	for s in TankLevels.SPAWNS:
		_put(no_spawn, s, ".")
	t.check("Place an enemy spawn" in Codes.problems(no_spawn), "a map needs an enemy spawn")
	var close := Codes.default_map()
	_put(close, Vector2i(6, 9), "S")
	_put(close, Vector2i(0, 0), ".")
	t.check(not Codes.playable(close), "spawns can't sit next to the core")
	# Unreachable core: steel and water seal it off.
	var sealed := Codes.default_map()
	for x in range(4, 9):
		_put(sealed, Vector2i(x, 10), "#" if x % 2 == 0 else "~")
	for y in range(11, 13):
		_put(sealed, Vector2i(4, y), "#" if y == 11 else ".")
		_put(sealed, Vector2i(8, y), "~")
	_put(sealed, Vector2i(4, 12), "#")
	_put(sealed, Vector2i(3, 12), "P")
	_put(sealed, TankLevels.PLAYER_SPAWN, "#")
	t.check(not TankLevels.core_reachable(Codes.to_grid(sealed), Codes.find_all(sealed, "S"), TankLevels.BASE_CELL), "the shared reachability check sees the sealed core")
	t.check("Enemies can't reach the core" in Codes.problems(sealed), "a map whose core can't be reached is rejected")
	var bricked := sealed.duplicate()
	_put(bricked, Vector2i(5, 10), "1")
	t.check(Codes.playable(bricked), "a brick gap counts as reachable (tanks shoot through bricks)")
	t.check(Codes.decode(Codes.encode(sealed)) == sealed and not Codes.playable(Codes.decode(Codes.encode(sealed))), "a decoded code is still checked against the rules")


func _editor(t) -> void:
	t.section("Tank: map editor")
	SaveManager.section("tank_custom").clear()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_editor") != null, "hub offers the map editor")
	var hub_id: int = hub.get_instance_id()
	t.press(t.find(hub, "Mode_editor"))
	await t.until(func(): return t.scene() != null and t.scene().get_instance_id() != hub_id and not Router._busy, 3.0)
	await t.wait(0.4)
	var host = t.scene()
	t.check(host is BaseGame and host.editing and host._editor != null, "editor mode opens the editor")
	var ed = host._editor
	t.check(t.find(ed, "MapGrid") != null and t.find(ed, "Slot_6") != null and t.find(ed, "Brush_water") != null
		and t.find(ed, "Brush_barrel") != null and t.find(ed, "Brush_core") != null and t.find(ed, "Brush_spawn") != null,
		"grid, 6 slots and all brushes shown")
	t.check(ed.rows == Codes.default_map() and Codes.playable(ed.rows), "a new slot starts as an open, playable arena")
	t.check(not ed.import_code("TK1-garbage") and ed.rows == Codes.default_map(), "pasting an invalid code changes nothing")
	# Tap and drag painting
	t.press(t.find(ed, "Brush_steel"))
	t.check(ed.brush == "#", "tapping a brush selects it")
	var grid = ed.grid
	var cs: float = grid.cell_size()
	var o: Vector2 = grid.origin()
	var at := func(c: Vector2i) -> Vector2: return o + (Vector2(c) + Vector2(0.5, 0.5)) * cs
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = at.call(Vector2i(1, 9))
	grid._gui_input(tap)
	t.check(Codes.at(ed.rows, Vector2i(1, 9)) == "#", "tapping a cell paints it")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	for x in range(2, 4):
		drag.position = at.call(Vector2i(x, 9))
		grid._gui_input(drag)
	t.check(str(ed.rows[9]).substr(1, 3) == "###", "dragging paints a run of cells")
	for br in [["~", Vector2i(1, 10)], ["%", Vector2i(5, 5)], ["*", Vector2i(7, 5)], ["1", Vector2i(3, 10)]]:
		ed.select_brush(br[0])
		ed.paint(br[1].x, br[1].y)
	t.check(Codes.at(ed.rows, Vector2i(1, 10)) == "~" and Codes.at(ed.rows, Vector2i(5, 5)) == "%" and Codes.at(ed.rows, Vector2i(7, 5)) == "*"
		and Codes.at(ed.rows, Vector2i(3, 10)) == "1", "water, bush, barrel and brick brushes paint")
	ed.select_brush(".")
	ed.paint(5, 5)
	t.check(Codes.at(ed.rows, Vector2i(5, 5)) == ".", "erase clears a cell")
	ed.select_brush("#")
	t.check(not ed.paint(TankLevels.BASE_CELL.x, TankLevels.BASE_CELL.y) and Codes.at(ed.rows, TankLevels.BASE_CELL) == "B", "terrain never paints over the core")
	# Markers
	ed.select_brush("B")
	ed.paint(2, 10, false)
	t.check(Codes.at(ed.rows, Vector2i(2, 10)) == ".", "markers are only placed by a tap, not a drag")
	ed.paint(2, 10)
	t.check(Codes.find_all(ed.rows, "B") == ([Vector2i(2, 10)] as Array[Vector2i]), "the core moves to the tapped cell (still one core)")
	ed.select_brush("S")
	ed.paint(12, 0)
	t.check(Codes.find_all(ed.rows, "S").size() == 2, "tapping a spawn with the spawn brush removes it")
	ed.paint(12, 2)
	ed.paint(9, 2)
	t.check(Codes.find_all(ed.rows, "S").size() == 3 and Codes.at(ed.rows, Vector2i(9, 2)) == ".", "at most 3 enemy spawns")
	ed.select_brush("P")
	ed.paint(10, 12)
	t.check(Codes.find_all(ed.rows, "P") == ([Vector2i(10, 12)] as Array[Vector2i]), "your start moves too")
	# Seal the core with steel: the map can't be played.
	ed.select_brush("#")
	for c in [Vector2i(1, 11), Vector2i(2, 11), Vector2i(3, 11), Vector2i(3, 10), Vector2i(2, 12)]:
		ed.paint(c.x, c.y)
	t.check("Enemies can't reach the core" in Codes.problems(ed.rows), "walling the core in steel and water breaks the reachability rule")
	t.check(ed.status_text().ends_with("Enemies can't reach the core"), "the status line says why")
	t.check(not ed.play_map() and t.scene() == host, "Play refuses an unreachable core")
	t.check(ed.copy_code() == "", "an unplayable map can't be shared")
	ed.select_brush("1")
	ed.paint(2, 9)
	t.check(Codes.playable(ed.rows), "a brick in the wall makes it reachable again")
	var saved: Array = Codes.load_slot(1)
	t.check(saved == ed.rows and Codes.has_slot(1), "every edit is saved to the slot")
	# Slots, copy and paste
	var copied: String = ed.copy_code()
	t.check(Codes.decode(copied) == ed.rows, "copy produces a code for this map")
	ed.select_slot(2)
	t.check(ed.rows == Codes.default_map() and Codes.current_slot() == 2 and not Codes.has_slot(2), "switching slot shows that slot")
	t.check(ed.import_code(copied) and Codes.load_slot(2) == Codes.load_slot(1), "pasting a code loads it into the slot")
	ed.select_slot(1)
	t.check(Codes.at(ed.rows, Vector2i(2, 10)) == "B", "slot 1 kept")
	ed.clear_map()
	t.check(ed.rows == Codes.default_map() and Codes.load_slot(1) == Codes.default_map(), "reset puts the slot back to the open arena")
	ed.select_slot(2)

	t.section("Tank: playing a custom map")
	var best_before := Scores.best(ID)
	var prog_before := Progression.unlocked(ID)
	t.check(ed.play_map(), "Play starts the map")
	await t.until(func(): return t.scene() is BaseGame and not t.scene().editing and t.scene().state == BaseGame.State.PLAYING, 6.0)
	var g = t.scene()
	t.check(g.mode == "custom" and not g.record_score, "custom maps play as practice")
	t.check(g.base_cell == Vector2i(2, 10) and GridKit.at(g.grid, Vector2i(2, 10)) == TankLevels.BASE
		and GridKit.at(g.grid, TankLevels.BASE_CELL) == TankLevels.EMPTY, "the core is where you put it")
	t.check(g.player.pos == Vector2(10, 12) and g.spawns.size() == 3 and Vector2i(12, 2) in g.spawns, "your start and spawns are used")
	t.check(GridKit.at(g.grid, Vector2i(1, 10)) == TankLevels.WATER and GridKit.at(g.grid, Vector2i(2, 9)) == TankLevels.BRICK, "the painted terrain is what you play")
	g.player.shield = 99.0
	await t.until(func(): return g.enemies.size() > 0, 4.0)
	t.check(g.enemies.size() > 0 and Vector2i(g.enemies[0].pos) in g.spawns, "enemies arrive from your spawns")
	g.apply_power("shovel")
	t.check(GridKit.at(g.grid, Vector2i(1, 9)) == TankLevels.STEEL and GridKit.at(g.grid, Vector2i(1, 11)) == TankLevels.STEEL, "shovel walls follow the moved core")
	g.roster.clear()
	g.enemies.clear()
	await t.until(func(): return Router.top_modal() is GameOverModal, 4.0)
	t.check(Router.top_modal() is GameOverModal and Router.top_modal().result.get("won", false), "clearing every tank wins the map")
	t.check(Scores.best(ID) == best_before and Progression.unlocked(ID) == prog_before, "custom runs leave scores and progression alone")
	t.press(t.find(Router.top_modal(), "Menu"))
	await t.wait(0.4)
	var fin = t.modal_button("Finish")
	if fin:
		t.press(fin)
	await t.until(func(): return t.scene() is BaseGame and t.scene().editing and not Router._busy, 4.0)
	t.check(t.scene() is BaseGame and t.scene().editing, "Menu after a run returns to the editor")
	Router.back()
	await t.until(func(): return not (t.scene() is BaseGame) and not Router._busy, 3.0)
	t.check(Router.current_path.ends_with("game_hub.gd"), "back from the editor returns to the hub")
	SaveManager.section("tank_custom").clear()


func _boat(t) -> void:
	t.section("Tank: boat power-up")
	var g = await t.start_game(ID, "test")
	t.check("boat" in g.POWERS, "boat is one of the power-up drops")
	g.roster.clear()
	g.roster.append("heavy")
	g.enemies.clear()
	g.spawn_t = 999.0
	var p: Dictionary = g.player
	p.shield = 99.0
	# Test arena: water at (9..10, 2..3).
	p.pos = Vector2(9, 5)
	p.dir = Vector2i.UP
	for k in 30:
		g._drive(p, Vector2i.UP, 0.05)
	t.check(p.pos.y > 3.9, "without a boat, water blocks the tank (y %.2f)" % p.pos.y)
	g.pickups.append({"cell": Vector2i(roundi(p.pos.x), roundi(p.pos.y)), "kind": "boat", "life": 10.0})
	await t.wait(0.1)
	t.check(p.boat > g.BOAT_TIME - 1.0, "driving over the boat crate fits a boat")
	for k in 100:
		if p.pos.y <= 2.6:
			break
		g._drive(p, Vector2i.UP, 0.02)
	t.check(p.pos.y <= 2.6 and g.on_water(p), "with a boat the tank drives onto the water (y %.2f)" % p.pos.y)
	# Expiry while afloat: stranded, may only leave the water.
	p.pos = Vector2(9, 3)
	p.boat = 0.05
	await t.until(func(): return p.boat <= 0.0, 1.0)
	t.check(p.boat == 0.0, "the boat runs out after its time")
	t.check(g._rect_blocked(Vector2(9.0, 2.9), g.HALF, p) and g._rect_blocked(Vector2(10, 3), g.HALF, p)
		and not g._rect_blocked(Vector2(9.0, 3.3), g.HALF, p), "a stranded tank can't go deeper into the water")
	var y0: float = p.pos.y
	for k in 40:
		g._drive(p, Vector2i.DOWN, 0.05)
	t.check(p.pos.y > y0 + 1.0 and not g.on_water(p), "…but can drive back to land")
	for k in 20:
		g._drive(p, Vector2i.UP, 0.05)
	t.check(not g.on_water(p), "back on land, water blocks it again")
	# One hit sinks the boat instead of the tank.
	g.apply_power("boat", p)
	p.shield = 0.0
	var hp0: int = p.hp
	var lives0: int = g.lives
	g._damage_tank(p, 1)
	t.check(p.boat == 0.0 and p.hp == hp0 and g.lives == lives0, "the first hit sinks the boat and spares the tank")
	g._damage_tank(p, 1)
	t.check(p.hp < hp0 or g.lives < lives0, "the next hit hurts the tank")
	await t.leave_game()


func _chassis(t) -> void:
	t.section("Tank: collectable chassis")
	var game: GameDescriptor = Games.get_game(ID)
	var slot := game.skin_slot("chassis")
	t.check(not slot.is_empty() and slot.items.size() >= 6, "at least 6 tanks to collect (%d)" % slot.items.size())
	var C: Dictionary = load("res://games/tank_battle/tank_game.gd").CHASSIS
	var all_known := true
	var sigs := {}
	for it in slot.items:
		if not C.has(it.id):
			all_known = false
		var c: Dictionary = C.get(it.id, {})
		sigs[str(c)] = true
	t.check(all_known and sigs.size() == slot.items.size(), "every shop tank has its own distinct stats")
	t.check(Economy.owns(ID, "ranger") and int(slot.items[0].price) == 0, "the Ranger is free")
	var paint0 := Economy.equipped(ID, "tank", "azure")
	for it in slot.items:
		var id: String = it.id
		Economy.grant(ID, id)
		Economy.equip(ID, "chassis", id)
		var g = await t.start_game(ID, "test")
		var c: Dictionary = C[id]
		var p: Dictionary = g.player
		p.shield = 99.0
		var ok_speed: bool = absf(p.speed - (g.PLAYER_SPEED + g._engine * 0.5) * float(c.speed)) < 0.001
		var ok_hp: bool = p.hp == 1 + g._armor + int(c.armor)
		g.shells.clear()
		p.dir = Vector2i.UP
		p.pos = Vector2(6, 8)
		p.weapon = "cannon"      # a start_weapon tank (Blaster) is tested on its cannon here
		p.ammo = 0
		g.player_fire(p)
		var mine: Array = g.shells.filter(func(s): return s.owner == "player")
		var ok_reload: bool = absf(p.reload - g.PLAYER_RELOAD * (1.0 - 0.18 * g._reload_lv) * float(c.reload)) < 0.001
		var ok_shell := false
		match str(c.shell):
			"twin":
				ok_shell = mine.size() == 2
			"fast":
				ok_shell = mine.size() == 1 and absf(mine[0].speed - g.PLAYER_SHELL * 1.4) < 0.01
			"heavy":
				ok_shell = mine.size() == 1 and mine[0].power == 2 and p.power == 2
			"rear":
				ok_shell = mine.size() == 2 and mine.any(func(s): return s.dir == Vector2i.UP) and mine.any(func(s): return s.dir == Vector2i.DOWN)
			"blast":
				ok_shell = mine.size() == 1 and mine[0].get("rocket", false)
			"bounce":
				ok_shell = mine.size() == 1 and int(mine[0].get("bounces", 0)) == 1
			"pierce":
				ok_shell = mine.size() == 1 and int(mine[0].get("pierce", 0)) == 1
			"stun":
				ok_shell = mine.size() == 1 and float(mine[0].get("stun", 0.0)) > 0.0
			_:
				ok_shell = mine.size() == 1 and absf(mine[0].speed - g.PLAYER_SHELL) < 0.01
		t.check(g.chassis_id == id and p.chassis == id and ok_speed and ok_hp and ok_reload and ok_shell,
			"%s: speed x%.2f, +%d armour, reload x%.2f, %s shells applied" % [id, c.speed, c.armor, c.reload, c.shell])
		await t.leave_game()
	t.check(Economy.equipped(ID, "tank", "azure") == paint0, "chassis and paint are separate slots")
	# Fairness: Daily uses the stock tank, co-op gives both players the same one.
	Economy.equip(ID, "chassis", "twinfang")
	var d = await t.start_game(ID, "daily", {"seed": 1234})
	t.check(d.chassis_id == "ranger" and d.player.chassis == "ranger", "Daily always uses the stock Ranger")
	await t.leave_game()
	var co = await t.start_game(ID, "coop")
	t.check(co.player.chassis == "twinfang" and co.player2.chassis == "twinfang" and co.player.speed == co.player2.speed
		and co.player.hp == co.player2.hp, "co-op: both tanks use the same chassis")
	await t.leave_game()
	Economy.equip(ID, "chassis", "ranger")


func _shop(t) -> void:
	t.section("Tank: unlock and equip tanks in the shop")
	var _k := "%s:%s" % [ID, "hornet"]
	SaveManager.section("economy")["owned"].erase(_k)
	Economy.equip(ID, "chassis", "ranger")
	var skins = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(skins, "Item_hornet") != null and t.find(skins, "Item_twinfang") != null, "the Skins screen lists the tanks")
	var saved_coins: int = Economy.coins
	Economy.spend(Economy.coins)
	t.press(t.find(skins, "Item_hornet"))
	await t.wait(0.1)
	t.check(not Economy.owns(ID, "hornet"), "a tank can't be bought without coins")
	Economy.add_coins(300)
	t.press(t.find(t.scene(), "Item_hornet"))
	await t.wait(0.3)
	t.press(t.modal_button("Unlock"))
	await t.wait(0.3)
	t.check(Economy.owns(ID, "hornet") and Economy.equipped(ID, "chassis") == "hornet" and Economy.coins == 0, "buying a tank spends 300 coins and equips it")
	var g = await t.start_game(ID, "test")
	t.check(g.player.chassis == "hornet", "the equipped tank is the one you drive")
	await t.leave_game()
	skins = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.press(t.find(skins, "Item_ranger"))
	await t.wait(0.1)
	t.check(Economy.equipped(ID, "chassis") == "ranger", "tapping an owned tank equips it")
	Economy.add_coins(saved_coins)
