extends RefCounted
## Snake Evolution: difficulty, rival snakes, boss snake, Challenge tower and
## 2 players on one phone.

const ID := "snake_evolution"
const Tower := preload("res://games/snake_evolution/snake_tower.gd")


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
