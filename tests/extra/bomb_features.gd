extends RefCounted
## Bomb Maze: difficulty, Battle vs CPU bombers, 2 players on one phone,
## Crate rush / Gem dash mini-games and controller (action) input.

const ID := "bomb_maze"
const BL := preload("res://games/bomb_maze/bomb_levels.gd")


func run(t) -> void:
	t.section("Bomb Maze: battle, party modes, difficulty, controllers")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	for m in ["battle", "versus", "rush", "gems"]:
		t.check(t.find(hub, "Mode_" + m) != null, "hub offers " + m)
	# Arenas: every corner start has its escape pocket.
	var ok := true
	for s in range(1, 40):
		var d: Dictionary = BL.arena(s, "battle")
		for c in BL.CORNERS:
			var r: Dictionary = GridKit.bfs(d.grid, c, func(tile): return tile != BL.FLOOR)
			var off := false
			for x in r.dist:
				if x.x != c.x and x.y != c.y and r.dist[x] <= 4:
					off = true
			ok = ok and off
	t.check(ok, "every battle arena: all four corners have an off-axis escape")

	# Difficulty
	Difficulty.set_for(ID, "normal")
	var g = await t.start_game(ID, "levels", {"level": 30})
	var n_norm: int = g.enemies.size()
	var sp_norm: float = g.enemies[0].m.speed
	var fuse_norm: float = g.fuse_time
	t.check(g.lives == 3 and is_equal_approx(fuse_norm, float(BL.build(30).fuse)), "Normal: 3 lives, original fuse")
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "levels", {"level": 30})
	t.check(g.lives == 5 and g.enemies.size() < n_norm and g.enemies[0].m.speed < sp_norm and g.fuse_time > fuse_norm, "Easy: more lives, fewer and slower enemies, longer fuse")
	await t.leave_game()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "levels", {"level": 30})
	t.check(g.lives == 2 and g.enemies.size() > n_norm and g.enemies[0].m.speed > sp_norm and g.fuse_time < fuse_norm, "Hard: fewer lives, more and faster enemies, shorter fuse")
	await t.leave_game()

	# Battle vs bots
	g = await t.start_game(ID, "battle", {"seed": 7})
	t.check(g.arena and g.rivals.size() == 3 and g.rivals.all(func(r): return not r.human), "Hard battle: three CPU bombers")
	t.check(g.player.cell == BL.CORNERS[0] and g.rivals[0].m.cell == BL.CORNERS[1], "bombers start in opposite corners")
	g.invuln = 99.0
	await t.wait(6.0)
	var bot_bombed: bool = Achievements.stat(ID, "crates") > 0 or g.bombs.any(func(b): return str(b.get("owner", "")).begins_with("bot"))
	t.check(bot_bombed or g.crates_broken > 0, "CPU bombers move and blast crates")
	var survived: int = g.rivals.filter(func(r): return r.alive).size()
	t.check(survived >= 1, "at least one CPU bomber dodged its blasts for 6 s (%d alive)" % survived)
	# Round logic: knock out all bots -> P1 wins the round.
	for r in g.rivals:
		r.alive = false
	await t.until(func(): return g.wins.p1 == 1, 2.0)
	t.check(g.wins.p1 == 1 and g._round_over_t > 0.0, "last bomber standing wins the round")
	await t.until(func(): return g.round_n == 2, 3.0)
	t.check(g.round_n == 2 and g.rivals.all(func(r): return r.alive) and g.p1_alive, "next round resets the arena")
	g.invuln = 0.0
	g.flames[Vector2i(roundi(g.player.pos.x), roundi(g.player.pos.y))] = 0.5
	await t.until(func(): return not g.p1_alive, 1.0)
	t.check(not g.p1_alive and g.state == BaseGame.State.PLAYING, "a blast knocks the player out of the round")
	for r in g.rivals:
		r.alive = false
	g.rivals[0].alive = true
	await t.until(func(): return g._round_over_t > 0.0, 2.0)
	t.check(int(g.wins.get("bot1", 0)) == 1, "the CPU wins that round")
	g.p1_alive = true
	await t.until(func(): return g.round_n == 3, 3.0)
	for r in g.rivals:
		r.alive = false
	await t.until(func(): return g.state == BaseGame.State.OVER, 4.0)
	t.check(g.state == BaseGame.State.OVER and g.match_winner == "p1", "best of 3: two round wins take the battle")
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(str(Router.top_modal().result.title).contains("win"), "game over names the winner")
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "battle", {"seed": 3})
	t.check(g.rivals.size() == 1, "Easy battle: one CPU bomber")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")

	# Two players on one phone
	g = await t.start_game(ID, "versus", {"seed": 5})
	t.check(g.two_player and not g.record_score and g.rivals.size() == 1 and g.rivals[0].human, "2 players: one human rival, scores not recorded")
	t.check(g._p2_stick != null and g._p2_btn != null and not g.input.enabled, "two sticks and two bomb buttons")
	var p2 = g.rivals[0]
	var p2c: Vector2i = p2.m.cell
	g._p2_stick.set_direction(Vector2i.UP)
	await t.until(func(): return p2.m.cell != p2c, 2.0)
	g._p2_stick.set_direction(Vector2i.ZERO)
	t.check(p2.m.cell == p2c + Vector2i.UP or p2.m.cell.y < p2c.y, "P2 stick moves player 2")
	g._p2_btn.pressed.emit()
	t.check(g.bombs.any(func(b): return b.get("owner", "") == "p2"), "P2 bomb button drops P2's bomb")
	var p1c: Vector2i = g.player.cell
	Input.action_press("p1_right")
	await t.until(func(): return g.player.cell != p1c, 2.0)
	Input.action_release("p1_right")
	t.check(g.player.cell.x > p1c.x, "P1 keys / first gamepad move player 1")
	Input.action_press("p1_action")
	await t.wait(0.1)
	Input.action_release("p1_action")
	t.check(g.bombs.any(func(b): return b.get("owner", "") == "p1"), "P1 action drops P1's bomb")
	p2.alive = false
	await t.until(func(): return g.wins.p1 == 1, 2.0)
	t.check(g.wins.p1 == 1, "P1 wins the round when P2 is out")
	await t.leave_game()

	# Gamepad / keyboard in the campaign (shared game_* actions)
	g = await t.start_game(ID, "test")
	g.invuln = 99.0
	var c0: Vector2i = g.player.cell
	Input.action_press("game_right")
	await t.until(func(): return g.player.cell.x >= c0.x + 1, 2.0)
	Input.action_release("game_right")
	await t.wait(0.4)
	t.check(g.player.cell.x > c0.x and not g.player.moving, "controller d-pad walks; releasing stops")
	Input.action_press("game_action")
	await t.wait(0.1)
	Input.action_release("game_action")
	t.check(g.bombs.size() == 1, "controller A drops a bomb")
	await t.leave_game()

	# Mini-games
	g = await t.start_game(ID, "rush", {"seed": 9})
	t.check(g._has_crates() and g.enemies.is_empty() and int(g.time_left) <= 60, "Crate rush: a crate-filled arena, 60 s, no enemies")
	for y in g.grid.size():
		for x in (g.grid[0] as PackedInt32Array).size():
			if GridKit.at(g.grid, Vector2i(x, y)) == BL.CRATE:
				GridKit.set_tile(g.grid, Vector2i(x, y), BL.FLOOR)
	await t.until(func(): return g._has_crates(), 1.0)
	t.check(g._has_crates(), "Crate rush refills the arena when it's cleared")
	g.time_left = 0.01
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(g.state == BaseGame.State.OVER, "Crate rush ends at time up")
	await t.leave_game()
	g = await t.start_game(ID, "gems", {"seed": 4})
	var gem_cells: Array = g.items.keys().filter(func(c): return g.items[c] == "gem")
	t.check(gem_cells.size() == 2 and g.enemies.size() == 3, "Gem dash: two gems on the field and roaming enemies")
	g.invuln = 99.0
	g._apply_item(gem_cells[0])
	t.check(g.gems_got == 1 and g.score >= 100 and g.items.values().count("gem") == 2, "collecting a gem scores and spawns another")
	g.enemies.clear()
	g._respawn_t = 0.0
	await t.until(func(): return not g.enemies.is_empty(), 1.0)
	t.check(not g.enemies.is_empty(), "popped enemies come back in Gem dash")
	await t.leave_game()
