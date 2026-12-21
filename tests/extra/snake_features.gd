extends RefCounted
## Snake Evolution: difficulty, rival snakes, boss snake, Challenge tower and
## 2 players on one phone, joystick controls, profile frames and titles.

const ID := "snake_evolution"
const Tower := preload("res://games/snake_evolution/snake_tower.gd")
const Ctl := preload("res://games/snake_evolution/snake_controls.gd")
const PROFILE_SCREEN := "res://framework/ui/screens/profile_screen.gd"


## Freezes automatic ticking so a test can drive _tick() by hand.
func _freeze(g) -> void:
	g.acc = -100000.0


func _row(y: int, x0: int, x1: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step := 1 if x1 >= x0 else -1
	for x in range(x0, x1 + step, step):
		out.append(Vector2i(x, y))
	return out


func run(t) -> void:
	t.section("Snake: difficulty")
	Difficulty.set_for(ID, "normal")
	var g = await t.start_game(ID, "classic")
	t.check(is_equal_approx(g.start_step, g.START_STEP) and is_equal_approx(g.min_step, g.MIN_STEP), "Normal keeps the original speed")
	await t.leave_game()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "classic")
	var hard_step: float = g.start_step
	t.check(hard_step < g.START_STEP and g.mode_key() == "classic@hard", "Hard is faster and has its own table")
	await t.leave_game()
	Difficulty.set_for(ID, "easy")
	g = await t.start_game(ID, "obstacles")
	var easy_rocks: int = g.rocks.size()
	t.check(g.start_step > g.START_STEP, "Easy is slower")
	await t.leave_game()
	Difficulty.set_for(ID, "hard")
	g = await t.start_game(ID, "obstacles")
	t.check(g.rocks.size() > easy_rocks, "Hard scatters more rocks (%d vs %d)" % [g.rocks.size(), easy_rocks])
	await t.leave_game()
	Difficulty.set_for(ID, "normal")

	t.section("Snake: rival snakes")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	for m in ["rivals", "levels", "versus"]:
		t.check(t.find(hub, "Mode_" + m) != null, "hub offers mode " + m)
	t.check(t.find(hub, "LevelsButton") != null, "hub offers the tower's level select")
	g = await t.start_game(ID, "rivals")
	var rivals: Array = g.others.filter(func(o): return o.kind == "rival" and o.alive)
	t.check(rivals.size() >= 2, "rivals mode starts with %d AI snakes" % rivals.size())
	var heads := rivals.map(func(o): return o.body[0])
	await t.wait(0.5)
	var moved := false
	for i in rivals.size():
		if not rivals[i].alive or rivals[i].body[0] != heads[i]:
			moved = true
	t.check(moved and g.state == BaseGame.State.PLAYING, "rivals roam the board")
	# Trap: a boxed-in rival's only way out is through the player's body.
	_freeze(g)
	g.foods.clear()
	g.others = [g.others[0]] as Array[Dictionary]
	var r: Dictionary = g.others[0]
	g.snake = _row(10, 12, 0)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	g.queue.clear()
	g.grow = 0
	r.body = [Vector2i(5, 12), Vector2i(5, 13), Vector2i(5, 14), Vector2i(5, 15)] as Array[Vector2i]
	r.prev = r.body.duplicate()
	r.dir = Vector2i.UP
	r.alive = true
	r.grow = 0
	g.rocks.clear()
	for c in [Vector2i(4, 11), Vector2i(6, 11), Vector2i(4, 12), Vector2i(6, 12)]:
		g.rocks[c] = true
	var s0: int = g.score
	g._tick()
	t.check(r.alive and r.body[0] == Vector2i(5, 11), "rival moves along its free path")
	g._tick()
	t.check(not r.alive, "a rival that runs into your body dies")
	t.check(g.rivals_trapped == 1 and g.score >= s0 + 50, "trapping a rival scores a bonus")
	t.check(g.foods.any(func(f): return f.kind == "crumb"), "its body turns into food")
	t.check(not g._dead, "the player survives the trap")
	r.respawn = 0.01
	g._game_update(0.02)
	t.check(r.alive and r.body.size() == 4, "rivals respawn")
	# Player into a rival body: fatal.
	g.rocks.clear()
	g.snake = _row(5, 6, 3)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	r.body = [Vector2i(7, 3), Vector2i(7, 4), Vector2i(7, 5), Vector2i(7, 6)] as Array[Vector2i]
	r.prev = r.body.duplicate()
	r.dir = Vector2i.UP
	g._tick()
	t.check(g._dead and g.state == BaseGame.State.OVER, "biting a rival's body ends the run")
	await t.leave_game()

	t.section("Snake: boss snake")
	g = await t.start_game(ID, "rivals")
	_freeze(g)
	g.others.clear()
	g.snake = _row(20, 6, 3)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	t.check(g._spawn_boss(10, 2), "boss snake spawns")
	var b: Dictionary = g.boss()
	t.check(b.hp == 2 and b.body.size() == 10, "boss has hearts and a long body")
	# Bite the glowing tail tip.
	b.body = _row(8, 14, 5)
	b.prev = b.body.duplicate()
	b.dir = Vector2i.RIGHT
	g.snake = _row(9, 5, 2)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.UP
	g.queue.clear()
	b.stun = 5
	g._tick()
	t.check(not g._dead and b.hp == 1 and b.body.size() == 7, "biting the tail tip costs the boss a heart and 3 segments")
	# Trap it: the boss's only move is into the player's body.
	var before_hp: int = b.hp
	g.rocks.clear()
	g.snake = _row(12, 14, 4)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	g.queue.clear()
	b.body = [Vector2i(15, 13), Vector2i(15, 14), Vector2i(15, 15), Vector2i(15, 16), Vector2i(15, 17)] as Array[Vector2i]
	b.prev = b.body.duplicate()
	b.dir = Vector2i.UP
	b.stun = 0
	b.skip = true    # it moves on this tick
	for c in [Vector2i(14, 13), Vector2i(16, 13)]:
		g.rocks[c] = true
	var coins0: int = g.bonus_coins
	var stat0: int = Achievements.stat(ID, "bosses")
	g._tick()
	t.check(not g._dead, "player survives trapping the boss")
	t.check(b.hp < before_hp or g.bosses_beaten == 1, "trapping the boss against your body hurts it")
	t.check(g.bosses_beaten == 1 and g.boss().is_empty(), "boss defeated at 0 hearts")
	t.check(g.bonus_coins >= coins0 + 10 and Achievements.stat(ID, "bosses") == stat0 + 1, "boss pays coins and counts for the achievement")
	await t.leave_game()

	t.section("Snake: Challenge tower")
	t.check(Games.get_game(ID).level_count == Tower.FLOORS and Tower.FLOORS == 30, "30 tower floors")
	var same := true
	var bosses := 0
	var goals := {}
	for n in range(1, 31):
		var d: Dictionary = Tower.build(n)
		if d != Tower.build(n):
			same = false
		if d.goal == "boss":
			bosses += 1
		goals[d.goal] = true
	t.check(same, "floors are deterministic")
	t.check(bosses == 6 and Tower.build(5).goal == "boss" and Tower.build(30).goal == "boss", "boss every 5th floor")
	t.check(goals.size() == 4, "floors mix eat / length / survive / boss goals")
	t.check(Tower.build(28).rocks > Tower.build(2).rocks and Tower.build(25).boss_hp > Tower.build(5).boss_hp, "higher floors are harder")
	SaveManager.section("progression").erase(ID)
	g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.level == 1 and g.floor_def.goal == "eat" and not g.wraps, "floor 1 loads with an eat goal")
	var rocks1: Array = g.rocks.keys()
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 1})
	t.check(g.rocks.keys() == rocks1, "floor rock layout is identical every time")
	g.eaten = int(g.floor_def.target)
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(Progression.unlocked(ID) == 2 and Progression.stars(ID, 1) >= 1, "clearing a floor unlocks the next with stars")
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(t.find(Router.top_modal(), "NextLevel") != null, "next floor offered")
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 5})
	t.check(not g.boss().is_empty() and g.boss().hp == Tower.build(5).boss_hp, "floor 5 is a boss fight")
	_freeze(g)
	g._defeat_boss(g.boss())
	await t.until(func(): return g.state == BaseGame.State.OVER, 2.0)
	t.check(Progression.stars(ID, 5) >= 1, "beating the boss clears the floor")
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 3})
	t.check(g.floor_def.goal == "survive" and g.others.size() >= 1, "survive floors come with rivals")
	await t.leave_game()

	t.section("Snake: 2 players on one phone")
	Settings.set_value("onscreen_controls", false)
	g = await t.start_game(ID, "versus")
	t.check(g.two_player and not g.record_score and g.difficulty == "normal", "2 players mode is local, unranked and on Normal")
	t.check(not g.p2.is_empty() and g.p2.alive and g._dpad == null, "a second snake joins, no single-player d-pad")
	t.check(g._zones.size() == 2, "each player has a swipe half")
	g._zones[1].swiped.emit(Vector2i.UP)
	await t.until(func(): return g.p2.dir == Vector2i.UP, 1.0)
	t.check(g.p2.dir == Vector2i.UP, "P2 steers from the right half")
	g._zones[0].swiped.emit(Vector2i.DOWN)
	await t.until(func(): return g.dir == Vector2i.DOWN, 1.0)
	t.check(g.dir == Vector2i.DOWN and g.p2.dir == Vector2i.UP, "P1 steers from the left half independently")
	var ev := InputEventAction.new()
	ev.action = "p2_left"
	ev.pressed = true
	g._unhandled_input(ev)
	await t.until(func(): return g.p2.dir == Vector2i.LEFT, 1.0)
	t.check(g.p2.dir == Vector2i.LEFT, "P2 keyboard/gamepad action steers P2")
	_freeze(g)
	g.foods.clear()
	g.foods.append({"cell": g.p2.body[0] + g.p2.dir, "kind": "apple", "age": 0.0})
	g.p2.queue.clear()
	g._tick()
	t.check(g.p2.score == 10, "P2 scores its own food")
	# P2 drives into a wall: P1 wins.
	g.p2.body = _row(3, 0, 3)
	g.p2.prev = g.p2.body.duplicate()
	g.p2.dir = Vector2i.LEFT
	g.p2.queue.clear()
	g.snake = _row(15, 8, 5)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	g.queue.clear()
	g._tick()
	t.check(g.state == BaseGame.State.OVER, "a crash ends the match")
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(str(Router.top_modal().result.title) == "Player 1 wins!", "the other player wins")
	t.check(Scores.top(ID, "versus").is_empty(), "matches don't enter the high scores")
	await t.leave_game()
	g = await t.start_game(ID, "versus")
	g.score = 30
	g.p2.score = 50
	g.time_left = 0.02
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(str(Router.top_modal().result.title) == "Player 2 wins!", "time up: higher score wins")
	await t.leave_game()
	g = await t.start_game(ID, "versus")
	_freeze(g)
	g.snake = _row(10, 5, 2)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	g.queue.clear()
	g.p2.body = _row(10, 7, 10)
	g.p2.prev = g.p2.body.duplicate()
	g.p2.dir = Vector2i.LEFT
	g.p2.queue.clear()
	g._tick()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	t.check(str(Router.top_modal().result.title) == "Draw!", "head-on crash is a draw")
	await t.leave_game()
	Settings.set_value("onscreen_controls", true)
	g = await t.start_game(ID, "versus")
	var pad1 = t.find(g.hud.root, "DPadP1")
	var pad2 = t.find(g.hud.root, "DPadP2")
	t.check(pad1 != null and pad2 != null and pad1.global_position.x < pad2.global_position.x, "each player gets a d-pad (P1 left, P2 right)")
	pad2.direction.emit(Vector2i.DOWN)
	await t.until(func(): return g.p2.dir == Vector2i.DOWN, 1.0)
	t.check(g.p2.dir == Vector2i.DOWN, "P2 d-pad steers P2")
	await t.leave_game()
	Settings.set_value("onscreen_controls", false)

	await _joystick(t)
	await _profile(t)


func _saved_file(t) -> Dictionary:
	SaveManager.mark_dirty()
	SaveManager.flush()
	var d = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.path))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _joystick(t) -> void:
	t.section("Snake: joystick controls")
	# Direction mapping: nearest of the 4 grid directions.
	t.check(Ctl.stick_dir(Vector2(0.9, 0.2), Vector2i.UP) == Vector2i.RIGHT and Ctl.stick_dir(Vector2(-0.1, -0.8), Vector2i.RIGHT) == Vector2i.UP
		and Ctl.stick_dir(Vector2(0.3, 0.9), Vector2i.RIGHT) == Vector2i.DOWN and Ctl.stick_dir(Vector2(-0.7, 0.4), Vector2i.UP) == Vector2i.LEFT,
		"stick maps to the nearest of 4 directions")
	t.check(Ctl.stick_dir(Vector2(0.6, -0.55), Vector2i.UP) == Vector2i.RIGHT and Ctl.stick_dir(Vector2(0.5, -0.6), Vector2i.RIGHT) == Vector2i.UP,
		"near-diagonals pick the dominant axis")
	# Dead zone.
	t.check(Ctl.stick_dir(Vector2.ZERO, Vector2i.UP) == Vector2i.ZERO and Ctl.stick_dir(Vector2(0.2, 0.15), Vector2i.UP) == Vector2i.ZERO
		and Ctl.stick_dir(Vector2(Ctl.DEAD_ZONE - 0.01, 0), Vector2i.UP) == Vector2i.ZERO and Ctl.stick_dir(Vector2(Ctl.DEAD_ZONE + 0.01, 0), Vector2i.UP) == Vector2i.RIGHT,
		"small stick moves inside the dead zone do nothing")
	# No instant reversal.
	t.check(Ctl.stick_dir(Vector2(-1, 0), Vector2i.RIGHT) == Vector2i.ZERO and Ctl.stick_dir(Vector2(0, 1), Vector2i.UP) == Vector2i.ZERO
		and Ctl.stick_dir(Vector2(0, -1), Vector2i.DOWN) == Vector2i.ZERO and Ctl.stick_dir(Vector2(1, 0), Vector2i.LEFT) == Vector2i.ZERO,
		"pulling the stick straight back never reverses the snake")
	# Default follows the global on-screen controls switch.
	Ctl.clear_scheme()
	Settings.set_value("onscreen_controls", true)
	var dflt_on := Ctl.scheme()
	Settings.set_value("onscreen_controls", false)
	t.check(dflt_on == "dpad" and Ctl.scheme() == "swipe", "with no pick, controls follow the on-screen controls setting")
	t.check(not Ctl.set_scheme("tilt"), "unknown schemes are refused")
	# Hub setting, saved.
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "ControlsRow") != null and t.find(hub, "Controls_swipe") != null and t.find(hub, "Controls_dpad") != null and t.find(hub, "Controls_joystick") != null,
		"hub control setting offers Swipe, D-pad and Joystick")
	t.check_buttons_wired(hub, "snake hub (controls + profile)")
	t.press(t.find(hub, "Controls_joystick"))
	t.check(Ctl.scheme() == "joystick" and str(SaveManager.section("snake_evolution").get("controls")) == "joystick", "picking Joystick saves the setting")
	var disk := _saved_file(t)
	t.check(str(disk.get("snake_evolution", {}).get("controls", "")) == "joystick", "control setting is written to the save file")
	Settings.set_value("onscreen_controls", true)
	t.check(Ctl.scheme() == "joystick", "an explicit pick wins over the global switch")
	Settings.set_value("onscreen_controls", false)
	# In play.
	var g = await t.start_game(ID, "classic")
	t.check(g._stick != null and g._dpad == null and t.find(g.hud.root, "SnakeJoystick") != null and g.control_scheme == "joystick", "joystick scheme shows a floating joystick, no d-pad")
	t.check(g.origin.y + g.rows * g.cell <= g._stick.position.y + 8.0, "the board leaves room for the joystick")
	_freeze(g)
	g.snake = _row(10, 8, 5)
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.RIGHT
	g.queue.clear()
	g._stick.set_direction(Vector2i.LEFT)
	g.steer_stick()
	t.check(g.queue.is_empty(), "joystick can't reverse the snake")
	g._stick.vector = Vector2(0.1, -0.2)
	g.steer_stick()
	t.check(g.queue.is_empty(), "joystick dead zone ignores a resting thumb")
	g._stick.vector = Vector2(0.3, -0.9)
	g.steer_stick()
	g.steer_stick()
	t.check(g.queue.size() == 1 and g.queue[0] == Vector2i.UP, "stick up-ish turns up (once, even when held)")
	g._tick()
	t.check(g.dir == Vector2i.UP and g.snake[0] == Vector2i(8, 9), "the snake turns on the next tick")
	g._stick.set_direction(Vector2i.LEFT)
	g.steer_stick()
	g._tick()
	t.check(g.dir == Vector2i.LEFT, "a held direction applies once it is legal")
	g._stick.release()
	g.acc = 0.0
	g.input.swiped.emit(Vector2i.UP)
	await t.until(func(): return g.dir == Vector2i.UP, 1.0)
	t.check(g.dir == Vector2i.UP, "swipes still work with the joystick on")
	await t.leave_game()
	g = await t.start_game(ID, "versus")
	t.check(g._stick == null and g._zones.size() == 2, "2 players mode keeps its own controls")
	await t.leave_game()
	Ctl.set_scheme("swipe")
	g = await t.start_game(ID, "classic")
	t.check(g._stick == null and g._dpad == null, "Swipe scheme shows no on-screen controls")
	await t.leave_game()
	Ctl.set_scheme("dpad")
	g = await t.start_game(ID, "classic")
	t.check(g._dpad != null and g._stick == null, "D-pad scheme shows the d-pad")
	await t.leave_game()
	Ctl.clear_scheme()


func _wipe_progress() -> void:
	var a: Dictionary = SaveManager.section("achievements")
	for k in ["stats", "done"]:
		for key in a.get(k, {}).keys():
			if str(key).begins_with(ID + ":"):
				a[k].erase(key)
	SaveManager.section("scores").erase(ID)
	SaveManager.section("profile").erase(ID)


func _open(item_id: String, kind: String) -> bool:
	return Profile.is_unlocked(ID, Profile.find(ID, kind, item_id))


func _profile(t) -> void:
	t.section("Snake: profile frames and titles")
	var frames := Profile.items(ID, "frame")
	var titles := Profile.items(ID, "title")
	t.check(frames.size() >= 6 and titles.size() >= 8 and Profile.items(ID, "avatar").size() >= 8,
		"%d frames, %d titles, %d avatars" % [frames.size(), titles.size(), Profile.items(ID, "avatar").size()])
	t.check(frames.all(func(f): return str(f.style) in ProfileCard.FRAME_STYLES), "every frame uses a code-drawn style")
	_wipe_progress()
	t.check(Profile.unlocked_count(ID, "frame") == 1 and Profile.unlocked_count(ID, "title") == 1, "a new player starts with one frame and one title")
	t.check(Profile.selected(ID, "frame").id == "hatchling" and Profile.selected(ID, "title").id == "hatchling", "defaults are the starter frame and title")
	t.check(not Profile.select(ID, "frame", "crown") and not Profile.select(ID, "title", "legend"), "locked frames and titles can't be selected")
	var texts_ok := true
	for it in frames + titles:
		if not Profile.is_unlocked(ID, it) and Profile.rule_text(ID, it.get("unlock", {})) in ["", "Locked", "Free"]:
			texts_ok = false
	t.check(texts_ok, "every locked item says what unlocks it")
	# Unlocks follow real progress.
	Achievements.add_stat(ID, "food", 49)
	t.check(not _open("forager", "frame"), "49 foods: not yet")
	Achievements.add_stat(ID, "food")
	t.check(_open("forager", "frame") and _open("hungry", "title"), "50 foods unlock Forager and Hungry Hatchling")
	Achievements.set_stat_max(ID, "max_length", 20)
	t.check(Achievements.is_unlocked(ID, "length_20") and _open("scales", "frame") and _open("long_boi", "title") and not _open("serpent_king", "title"),
		"the Long boi achievement unlocks Scales and Long Boi")
	Achievements.set_stat_max(ID, "top_floor", 10)
	t.check(_open("laurel", "frame") and _open("climber", "title") and not _open("crown", "frame") and not _open("summit", "title"), "tower floor 10 unlocks the laurel and Tower Climber")
	Achievements.set_stat_max(ID, "top_floor", 30)
	t.check(_open("crown", "frame") and _open("summit", "title"), "the top floor unlocks the crown")
	Achievements.add_stat(ID, "bosses")
	t.check(_open("fangs", "frame") and _open("charmer", "title") and not _open("slayer", "title"), "a boss kill unlocks Boss fangs and Snake Charmer")
	Achievements.add_stat(ID, "bosses", 4)
	t.check(_open("slayer", "title"), "5 boss kills unlock Boss Slayer")
	Scores.submit(ID, "classic", 1200)
	t.check(_open("sunburst", "frame") and _open("big_appetite", "title") and not _open("legend", "title"), "high score 1200 unlocks Sunburst and Big Appetite, not Legend")
	t.check(not _open("festival", "frame"), "the festival frame needs an event badge")
	Achievements.add_stat(ID, "event_badges")
	t.check(_open("festival", "frame") and _open("festival", "title"), "a seasonal event badge unlocks the festival frame and title")
	# Selection is saved.
	t.check(Profile.select(ID, "frame", "crown") and Profile.select(ID, "title", "slayer") and Profile.select(ID, "avatar", "dragon"), "unlocked items can be selected")
	t.check(Profile.selected(ID, "frame").id == "crown" and Profile.selected(ID, "title").id == "slayer" and Profile.selected(ID, "avatar").id == "dragon", "picks are remembered")
	var disk: Dictionary = _saved_file(t).get("profile", {}).get(ID, {})
	t.check(disk.get("frame") == "crown" and disk.get("title") == "slayer" and disk.get("avatar") == "dragon", "picks are written to the save file")
	SaveManager.section("profile")[ID]["title"] = "no_such_title"
	t.check(Profile.selected(ID, "title").id == "hatchling", "an unknown saved title falls back to an unlocked one")
	Profile.select(ID, "title", "slayer")
	# Card on the hub and the profile screen.
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	var card = t.find(hub, "ProfileCard")
	t.check(card != null and t.find(card, "ProfileTitle").text == "Boss Slayer" and t.find(card, "ProfileBadge").frame.id == "crown", "hub profile card shows the picked title and frame")
	t.press(t.find(card, "EditProfile"))
	await t.until(func(): return Router.current_path == PROFILE_SCREEN and not Router._busy, 3.0)
	await t.wait(0.35)
	var ps = t.scene()
	t.check(Router.current_path == PROFILE_SCREEN and t.find(ps, "Frame_crown") != null and t.find(ps, "Title_legend") != null and t.find(ps, "Avatar_fox") != null,
		"Edit opens the profile screen with frames, titles and avatars")
	t.check_buttons_wired(ps, "profile screen")
	t.press(t.find(ps, "Title_legend"))
	t.check(Profile.selected(ID, "title").id == "slayer", "tapping a locked title doesn't select it")
	t.press(t.find(ps, "Title_climber"))
	await t.wait(0.1)
	t.check(Profile.selected(ID, "title").id == "climber" and t.find(t.scene(), "ProfileTitle").text == "Tower Climber", "tapping an unlocked title selects it and updates the preview")
	t.press(t.find(t.scene(), "Frame_laurel"))
	t.check(Profile.selected(ID, "frame").id == "laurel", "frames are picked on the profile screen")
	Router.back()
	await t.until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy, 3.0)
	await t.wait(0.3)
	t.check(t.find(t.scene(), "ProfileTitle").text == "Tower Climber", "back on the hub the card shows the new title")
	var g = await t.start_game(ID, "classic")
	g.end_game({})
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var b = t.find(Router.top_modal(), "ProfileBadge")
	t.check(b != null and b.frame.id == "laurel" and b.avatar.id == "dragon", "game-over card shows the profile")
	await t.leave_game()
