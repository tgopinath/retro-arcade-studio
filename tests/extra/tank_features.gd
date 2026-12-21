extends RefCounted
## Mini Tank Battle: stages 51-100, difficulty, weapon arsenal, co-op.

const ID := "tank_battle"


func run(t) -> void:
	t.section("Tank: stages 51-100")
	var T = TankLevels
	var ok := true
	var bosses := 0
	var hard := func(x): return x == T.STEEL or x == T.WATER
	for st in range(51, 101):
		var d: Dictionary = T.build(st)
		for sp in T.SPAWNS:
			if not GridKit.bfs(d.grid, sp, hard).dist.has(T.BASE_CELL + Vector2i(0, -1)):
				ok = false
		if GridKit.at(d.grid, T.BASE_CELL) != T.BASE or GridKit.at(d.grid, T.PLAYER_SPAWN) != T.EMPTY:
			ok = false
		if d.boss:
			bosses += 1
	t.check(ok, "stages 51-100: core present, player start clear, core reachable from every spawn")
	t.check(bosses == 5, "boss every 10 stages up to 100")
	t.check(T.COUNT >= 100 and Games.get_game(ID).level_count == T.COUNT, "%d stages in level select" % T.COUNT)
	t.check(str(T.build(1).grid) == str(T.build(1).grid) and T.build(51).roster != T.build(52).roster, "new stages are deterministic and distinct")

	t.section("Tank: difficulty")
	Difficulty.set_for(ID, "easy")
	var g = await t.start_game(ID, "levels", {"level": 5})
	var easy_roster: int = g.roster.size() + g.enemies.size()
	t.check(g.lives == 5 and g.base_hp == 3, "Easy: 5 lives and an armoured core")
	g._destroy_base()
	t.check(g.base_alive and g.base_hp == 2 and g.state == BaseGame.State.PLAYING, "Easy: the core survives a hit")
	await t.leave_game()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "levels", {"level": 5})
	var hard_roster: int = g.roster.size() + g.enemies.size()
	t.check(g.lives == 2 and g.base_hp == 1 and hard_roster > easy_roster, "Hard: 2 lives, more tanks (%d vs %d)" % [hard_roster, easy_roster])
	t.check(int(g.stage_data.max_alive) == int(T.build(5).max_alive) + 1, "Hard: one more tank on the field at once")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
	g = await t.start_game(ID, "levels", {"level": 5})
	t.check(g.lives == 3 and g.base_hp == 1 and g.roster.size() + g.enemies.size() == T.build(5).roster.size(), "Normal is unchanged")
	await t.leave_game()

	t.section("Tank: weapon arsenal")
	g = await t.start_game(ID, "test")
	g.enemies.clear()
	g.roster.clear()
	g.roster.append("heavy")   # keep the stage running
	var p: Dictionary = g.player
	p.shield = 99.0
	t.check(p.weapon == "cannon" and g.weapon_text(p) == "Cannon", "starts with the cannon")
	g.give_weapon(p, "spread")
	p.reload = 0.0
	p.dir = Vector2i.UP
	g.shells.clear()
	g.player_fire(p)
	t.check(g.shells.size() == 3 and p.ammo == g.WEAPONS.spread.ammo - 1, "spread fires three shells and uses ammo")
	t.check(g.weapon_text(p).begins_with("Spread x"), "HUD text shows weapon and ammo")
	g.shells.clear()
	g.give_weapon(p, "rapid")
	p.reload = 0.0
	g.player_fire(p)
	t.check(p.reload < g.PLAYER_RELOAD * 0.5, "rapid fire reloads much faster")
	# Rockets blast a 3x3 area of bricks
	g.shells.clear()
	g.give_weapon(p, "rocket")
	GridKit.set_tile(g.grid, Vector2i(6, 5), T.BRICK)
	GridKit.set_tile(g.grid, Vector2i(5, 4), T.BRICK)
	g._blast(Vector2i(6, 5))
	t.check(GridKit.at(g.grid, Vector2i(6, 5)) == T.EMPTY and GridKit.at(g.grid, Vector2i(5, 4)) == T.EMPTY, "rocket blast clears bricks around the impact")
	t.check(g.base_alive, "blasts never hurt the core")
	# Ricochet turns off steel
	var sh := {"pos": Vector2(3, 3), "dir": Vector2i.UP, "speed": 10.0, "owner": "player", "power": 1, "who": 0, "bounces": 2}
	t.check(g._ricochet(sh) and sh.dir != Vector2i.UP and sh.bounces == 1, "ricochet shells turn on impact")
	# Mines
	g.give_weapon(p, "mine")
	p.reload = 0.0
	g.player_fire(p)
	t.check(g.mines.size() == 1, "mines are laid under the tank")
	g.roster.clear()
	g.roster.append("scout")
	g.roster.append("heavy")   # one more so the stage doesn't end
	g.enemies.clear()
	await t.until(func(): return g.enemies.size() > 0, 3.0)
	var e: Dictionary = g.enemies[0]
	e.spawn = 0.0
	e.hp = 1
	e.pos = g.mines[0].pos
	var k0: int = g.kills
	await t.wait(0.15)
	t.check(g.mines.is_empty() and g.kills > k0, "an enemy driving over a mine is destroyed")
	# Ammo runs out → back to cannon
	g.give_weapon(p, "spread")
	p.ammo = 1
	p.reload = 0.0
	g.shells.clear()
	g.player_fire(p)
	t.check(p.weapon == "cannon", "empty weapon falls back to the cannon")
	# Weapon crate pickup
	g.pickups.append({"cell": Vector2i(roundi(p.pos.x), roundi(p.pos.y)), "kind": "w_bounce", "life": 10.0})
	await t.wait(0.1)
	t.check(p.weapon == "bounce", "driving over a weapon crate equips it")
	await t.leave_game()

	t.section("Tank: co-op for two")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_coop") != null, "hub offers Co-op (2 players)")
	g = await t.start_game(ID, "coop")
	t.check(g.two_player and not g.record_score and g.difficulty == "normal", "co-op is two-player, not ranked, Normal")
	t.check(not g.player2.is_empty() and g.player2.pos == Vector2(T.PLAYER2_SPAWN) and g._stick2 != null and g._fire2 != null, "second tank with its own joystick and fire button")
	t.check(g.lives == 5, "shared pool of 5 lives")
	var y1: float = g.player.pos.y
	var y2: float = g.player2.pos.y
	g._stick2.set_direction(Vector2i.UP)
	await t.wait(0.3)
	g._stick2.set_direction(Vector2i.ZERO)
	t.check(g.player2.pos.y < y2 - 0.3 and absf(g.player.pos.y - y1) < 0.01, "player 2's joystick drives only tank 2")
	var ev := InputEventAction.new()
	ev.action = "p1_up"
	ev.pressed = true
	Input.parse_input_event(ev)
	await t.wait(0.3)
	ev = InputEventAction.new()
	ev.action = "p1_up"
	ev.pressed = false
	Input.parse_input_event(ev)
	t.check(g.player.pos.y < y1 - 0.3, "P1 keys (WASD) drive tank 1")
	g.player2.reload = 0.0
	g.shells.clear()
	g.player_fire(g.player2)
	t.check(g.shells.size() == 1 and g.shells[0].who == 1, "player 2 fires")
	g.player2.shield = 0.0
	g._damage_tank(g.player2, 9)
	t.check(g.lives == 4 and g.player2.hp > 0 and g.player2.shield > 0.0, "a destroyed co-op tank respawns from the shared lives")
	g.roster.clear()
	g.enemies.clear()
	await t.until(func(): return g.stage == 2, 2.0)
	t.check(g.stage == 2 and g.state == BaseGame.State.PLAYING, "clearing a stage moves both players to the next")
	var plays0 := Scores.plays(ID)
	g._destroy_base()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(Scores.plays(ID) == plays0, "co-op games stay out of the high-score tables")
	await t.leave_game()
