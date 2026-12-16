extends RefCounted
## Block Master: hand-made puzzles (every stored solution replayed through
## the real game rules) and difficulty tuning.

const ID := "block_master"
const BP := preload("res://games/block_master/block_puzzles.gd")


func run(t) -> void:
	t.section("Block Master: puzzles and difficulty")
	t.check(BP.count() >= 30 and Games.get_game(ID).level_count == BP.count(), "%d hand-made puzzles, one per level" % BP.count())
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_levels") != null and t.find(hub, "LevelsButton") != null, "hub offers Puzzles and level select")
	Difficulty.set_for(ID, "normal")
	var g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.puzzle.name == BP.get_puzzle(1).name and g.piece == "bar", "puzzle 1 loads its board and first block")
	g.auto_finish = false
	var all_ok := true
	var bad: Array = []
	for n in range(1, BP.count() + 1):
		var p: Dictionary = BP.get_puzzle(n)
		g.load_puzzle(n)
		g._spawn()
		var ok := true
		for step in p.solution:
			if not g.place_piece(int(step[0]), int(step[1])):
				ok = false
				break
		if not ok or g.puzzle_result != "solved" or g.pieces_used != int(p.par) or BP.stars_for(p, g.pieces_used) != 3:
			all_ok = false
			bad.append(n)
	t.check(all_ok, "every puzzle is solvable within par by its stored solution %s" % str(bad))
	# Running out of blocks fails a puzzle.
	g.load_puzzle(1)
	g._spawn()
	g.place_piece(0, 0)                     # bar in the wrong place
	g.place_piece(0, 7)                     # spare twin
	t.check(g.puzzle_result == "failed", "using up every block without the goal fails")
	t.check(BP.stars_for(BP.get_puzzle(13), 2) == 3 and BP.stars_for(BP.get_puzzle(13), 3) == 2 and BP.stars_for(BP.get_puzzle(13), 4) == 1, "fewer blocks, more stars")
	# A real solve ends the run as a level clear.
	g.auto_finish = true
	g.load_puzzle(1)
	g._spawn()
	g.place_piece(0, 3)
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(Progression.is_unlocked(ID, 2) and Progression.stars(ID, 1) == 3, "solving puzzle 1 unlocks puzzle 2 with 3 stars")
	await t.leave_game()

	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "classic")
	t.check(g.preview_n == 1 and not g.show_ghost and g._fall_interval() < 0.8, "Hard: one preview, no ghost, faster gravity")
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "classic")
	t.check(g.preview_n == 3 and g.show_ghost and g._fall_interval() > 0.8, "Easy: slower gravity")
	await t.leave_game()
	Difficulty.set_for(ID, "normal")
	g = await t.start_game(ID, "classic")
	t.check(is_equal_approx(g._fall_interval(), 0.8) and g.show_ghost, "Normal plays exactly as before")
	await t.leave_game()
