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

	await _avatars(t)


func _avatars(t) -> void:
	t.section("Block Master: avatars")
	var avs := Profile.items(ID, "avatar")
	var ids := {}
	for a in avs:
		ids[a.id] = true
	t.check(avs.size() >= 8 and ids.size() == avs.size(), "%d distinct code-drawn avatars" % avs.size())
	t.check(Profile.unlocked_count(ID, "avatar") == avs.size(), "every avatar can be picked")
	SaveManager.section("profile").erase(ID)
	t.check(Profile.selected(ID, "avatar").id == avs[0].id, "first avatar is the default")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	var card = t.find(hub, "ProfileCard")
	t.check(card != null and t.find(card, "ProfileBadge").avatar.id == avs[0].id, "hub shows the profile card with the avatar")
	t.check_buttons_wired(hub, "blocks hub (profile)")
	t.press(t.find(card, "EditProfile"))
	await t.until(func(): return Router.current_path.ends_with("profile_screen.gd") and not Router._busy, 3.0)
	await t.wait(0.35)
	var ps = t.scene()
	var all_tiles := true
	for a in avs:
		if t.find(ps, "Avatar_" + a.id) == null:
			all_tiles = false
	t.check(all_tiles and t.find(ps, "Grid_title") == null and t.find(ps, "Grid_frame") == null, "profile screen lists every avatar (no frames/titles here)")
	t.check_buttons_wired(ps, "blocks profile screen")
	t.press(t.find(ps, "Avatar_robot"))
	await t.wait(0.1)
	t.check(Profile.selected(ID, "avatar").id == "robot" and t.find(t.scene(), "ProfileBadge").avatar.id == "robot", "picking an avatar selects it and updates the preview")
	SaveManager.mark_dirty()
	SaveManager.flush()
	var disk = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.path))
	t.check(typeof(disk) == TYPE_DICTIONARY and disk.get("profile", {}).get(ID, {}).get("avatar") == "robot", "avatar pick is written to the save file")
	t.check(not Profile.select(ID, "avatar", "unicorn"), "unknown avatars are refused")
	Router.back()
	await t.until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy, 3.0)
	await t.wait(0.3)
	t.check(t.find(t.scene(), "ProfileBadge").avatar.id == "robot", "hub shows the picked avatar")
	var g = await t.start_game(ID, "classic")
	g.end_game({})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var b = t.find(Router.top_modal(), "ProfileBadge")
	t.check(b != null and b.avatar.id == "robot", "game-over card shows the picked avatar")
	await t.leave_game()
