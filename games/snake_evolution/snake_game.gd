extends BaseGame
## Snake Evolution. Grid logic runs on fixed ticks; rendering interpolates
## every segment between ticks so movement looks smooth at any frame rate.
##
## Besides the player's snake there can be "others" that tick in step with it:
## AI rivals (Rivals mode, tower floors), a boss snake with hearts, and the
## second player's snake in 2 players mode.

const Tower := preload("res://games/snake_evolution/snake_tower.gd")
const Ctl := preload("res://games/snake_evolution/snake_controls.gd")

const COLS := 17
const START_STEP := 0.165
const MIN_STEP := 0.065
const ENDLESS_MIN_STEP := 0.085
const TIME_LIMIT := 60.0
const SLOW_SECONDS := 5.0

const FOOD := {
	"apple": {"pts": 10, "grow": 1, "color": "#ff5a5a"},
	"cherry": {"pts": 20, "grow": 2, "color": "#ff3d8b"},
	"plum": {"pts": 30, "grow": 3, "color": "#9b6cff"},
	"star": {"pts": 50, "grow": 1, "color": "#ffc93c", "life": 6.0, "coins": 1},
	"ice": {"pts": 10, "grow": 0, "color": "#7fe7ff", "life": 7.0},
	"clock": {"pts": 5, "grow": 0, "color": "#5ee38a", "life": 8.0},
	"crumb": {"pts": 5, "grow": 1, "color": "#ffb3c7", "life": 12.0},
}
const VERSUS_TIME := 90.0
const RIVAL_RESPAWN := 4.0
const BOSS_EVERY := 20          # foods between boss snakes in Rivals mode

var rows := 26
var cell := 40.0
var origin := Vector2.ZERO
var snake: Array[Vector2i] = []     # head first
var prev: Array[Vector2i] = []      # positions before the last tick (same length)
var dir := Vector2i.RIGHT
var queue: Array[Vector2i] = []
var grow := 0
var acc := 0.0
var foods: Array[Dictionary] = []   # {cell: Vector2i, kind: String, age: float}
var rocks: Dictionary = {}          # Vector2i -> true
var eaten := 0
var stars := 0
var wraps := false
var time_left := TIME_LIMIT
var slow_left := 0.0
var _anim := 0.0
var _dead := false
var _colors: Array = []
var _dpad: Control
var _stick: TouchControls.Joystick    # Joystick scheme (single player)
var control_scheme := "swipe"
var _sb_board := StyleBoxFlat.new()
var _sb_rock := StyleBoxFlat.new()
# Difficulty-tuned speeds (Normal = the original constants).
var start_step := START_STEP
var min_step := MIN_STEP
var endless_min_step := ENDLESS_MIN_STEP
var rival_smarts := 0.6         # chance a rival plans a cut-off instead of just eating
var rival_mistakes := 0.1       # chance of a random (possibly bad) turn
# Other snakes: {kind: "rival"|"boss"|"p2", body, prev, dir, queue, grow, alive, respawn, hp, stun, skip, colors, score}
var others: Array[Dictionary] = []
var rivals_trapped := 0
var bosses_beaten := 0
var next_boss_at := BOSS_EVERY
# Challenge tower
var floor_def: Dictionary = {}
var floor_time := 0.0
var _floor_done := false
# 2 players
var p2: Dictionary = {}
var _zones: Array = []
var _dpad2: Control
var _versus_over := false
var _occ: Dictionary = {}       # cell -> true for every snake body this tick


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	wraps = mode in ["endless", "time"]
	start_step = START_STEP * diff(1.2, 1.0, 0.85)
	min_step = MIN_STEP * diff(1.25, 1.0, 0.85)
	endless_min_step = ENDLESS_MIN_STEP * diff(1.2, 1.0, 0.88)
	rival_smarts = diff(0.15, 0.6, 0.9)
	rival_mistakes = diff(0.3, 0.1, 0.03)
	if mode == "levels":
		floor_def = Tower.build(level)
	_colors = equipped("snake").get("colors", ["#2fbf71", "#5ee38a", "#c8ffd9"])
	input.min_swipe_px = 36.0
	if two_player:
		_setup_versus_controls()
	else:
		input.swiped.connect(_turn)
		control_scheme = Ctl.scheme()
		if control_scheme == "dpad":
			_dpad = TouchControls.DPad.new()
			_dpad.custom_minimum_size = Vector2(250, 250)
			_dpad.direction.connect(_turn)
			hud.place_control(_dpad, "center", Vector2(0, 24))
		elif control_scheme == "joystick":
			_stick = TouchControls.Joystick.new()
			_stick.name = "SnakeJoystick"
			_stick.custom_minimum_size = Vector2(270, 270)
			_stick.dead_zone = Ctl.DEAD_ZONE
			_stick.color = Color(_colors[0])
			hud.place_control(_stick, "center", Vector2(0, 20))
	_layout(true)
	_sb_rock.bg_color = Color("#56607f")
	_sb_rock.border_color = Color("#3a4260")
	_sb_rock.border_width_bottom = 4
	_sb_board.bg_color = Color("#16203f")
	_sb_board.set_expand_margin_all(8)
	_sb_board.border_color = Color(game.color, 0.55) if not wraps else Color(1, 1, 1, 0.12)
	_sb_board.set_border_width_all(4 if not wraps else 2)


func _layout(pick_rows := false) -> void:
	var safe := Router.safe_margins()
	var top := 168.0 + safe.y
	var bottom_reserved := (300.0 if (_dpad or _stick) else (250.0 if _dpad2 else 36.0)) + safe.w
	var avail := Vector2(view_size.x - 32.0 - safe.x - safe.z, view_size.y - top - bottom_reserved)
	if pick_rows:
		cell = floorf(minf(avail.x / COLS, 52.0))
		rows = clampi(int(avail.y / cell), 16, 40)
	cell = floorf(minf(avail.x / COLS, avail.y / rows))
	var board := Vector2(COLS, rows) * cell
	origin = Vector2(safe.x + 16.0 + (avail.x - board.x) * 0.5, top + (avail.y - board.y) * 0.5)


func _on_resize() -> void:
	_layout()
	_place_zones()


## 2 players: each player swipes on their half of the screen (left = P1,
## right = P2), or uses their own d-pad when on-screen controls are on.
## Keyboards use WASD / arrows, gamepads 1 and 2 drive P1 / P2.
func _setup_versus_controls() -> void:
	for i in 2:
		var z := TouchControls.SwipeZone.new()
		z.name = "SwipeZoneP%d" % (i + 1)
		z.min_swipe_px = 36.0
		z.color = Color(_player_colors(i + 1)[0], 0.035)
		z.swiped.connect(_turn if i == 0 else _turn_p2)
		hud.controls.add_child(z)
		_zones.append(z)
	_place_zones()
	if onscreen_controls_enabled():
		var lh: bool = Settings.get_value("left_handed")
		for i in 2:
			var pad := TouchControls.DPad.new()
			pad.custom_minimum_size = Vector2(200, 200)
			pad.color = _player_colors(i + 1)[0]
			pad.direction.connect(_turn if i == 0 else _turn_p2)
			# P1 always on the left, P2 on the right (place_control mirrors for left-handed).
			var side := ("left" if i == 0 else "right")
			if lh:
				side = "right" if side == "left" else "left"
			hud.place_control(pad, side, Vector2(24, 24))
			if i == 0:
				_dpad2 = pad   # reserves board space; P1 pad
			else:
				pad.name = "DPadP2"
		_dpad2.name = "DPadP1"


func _place_zones() -> void:
	if _zones.is_empty():
		return
	var top := 150.0 + Router.safe_margins().y
	for i in _zones.size():
		var z: Control = _zones[i]
		z.position = Vector2(view_size.x * 0.5 * i, top)
		z.size = Vector2(view_size.x * 0.5, view_size.y - top)


func _player_colors(p: int) -> Array:
	if p == 1:
		return _colors
	if Settings.colorblind:
		return ["#56b4e9", "#0072b2", "#d9f0ff"]
	return ["#3dc5ff", "#6c8cff", "#d6f3ff"]


func _unhandled_input(e: InputEvent) -> void:
	super._unhandled_input(e)
	if not two_player or e.is_echo():
		return
	for pair in [["up", Vector2i.UP], ["down", Vector2i.DOWN], ["left", Vector2i.LEFT], ["right", Vector2i.RIGHT]]:
		if e.is_action_pressed("p1_" + pair[0]):
			_turn(pair[1])
		elif e.is_action_pressed("p2_" + pair[0]):
			_turn_p2(pair[1])


func _game_reset() -> void:
	snake.clear()
	var mid := Vector2i(COLS / 2, rows / 2)
	for i in 4:
		snake.append(mid - Vector2i(i, 0))
	prev = snake.duplicate()
	dir = Vector2i.RIGHT
	queue.clear()
	grow = 0
	acc = 0.0
	eaten = 0
	stars = 0
	time_left = TIME_LIMIT
	slow_left = 0.0
	_dead = false
	foods.clear()
	rocks.clear()
	others.clear()
	p2 = {}
	rivals_trapped = 0
	bosses_beaten = 0
	next_boss_at = BOSS_EVERY
	floor_time = 0.0
	_floor_done = false
	_versus_over = false
	if mode == "levels":
		rng.seed = int(floor_def.seed)
		_place_rocks(mid, int(floor_def.rocks))
	elif mode in ["obstacles", "daily"]:
		_place_rocks(mid, diff(4 + rows / 8, 7 + rows / 6, 10 + rows / 5) if mode == "obstacles" else -1)
	if two_player:
		_reset_versus()
	_spawn("apple")
	if two_player:
		_spawn("apple")
	if mode == "rivals":
		for i in diff(2, 2, 3):
			_add_rival()
	elif mode == "levels":
		for i in int(floor_def.rivals):
			_add_rival()
		if floor_def.goal == "boss":
			_spawn_boss(int(floor_def.boss_len), int(floor_def.boss_hp))
	_update_info()
	queue_redraw()


func _reset_versus() -> void:
	time_left = VERSUS_TIME
	var y1 := rows / 3
	var y2 := rows - 1 - rows / 3
	snake.clear()
	for i in 4:
		snake.append(Vector2i(6 - i, y1))
	prev = snake.duplicate()
	var body: Array[Vector2i] = []
	for i in 4:
		body.append(Vector2i(COLS - 7 + i, y2))
	p2 = {"kind": "p2", "body": body, "prev": body.duplicate(), "dir": Vector2i.LEFT, "queue": [] as Array[Vector2i],
		"grow": 0, "alive": true, "respawn": 0.0, "hp": 0, "stun": 0, "skip": false, "colors": _player_colors(2), "score": 0, "eaten": 0}
	others.append(p2)


func _place_rocks(mid: Vector2i, clusters := -1) -> void:
	if clusters < 0:
		clusters = 7 + rows / 6
	for c in clusters:
		var p := Vector2i(rng.randi_range(1, COLS - 2), rng.randi_range(1, rows - 2))
		var shape := rng.randi() % 3
		var cells: Array[Vector2i] = [p]
		if shape == 0:
			cells.append(p + Vector2i(1, 0))
			cells.append(p + Vector2i(2, 0))
		elif shape == 1:
			cells.append(p + Vector2i(0, 1))
			cells.append(p + Vector2i(0, 2))
		else:
			cells.append(p + Vector2i(1, 0))
			cells.append(p + Vector2i(0, 1))
			cells.append(p + Vector2i(1, 1))
		for q in cells:
			# Keep the start row and edges clear so every layout is playable.
			if absi(q.y - mid.y) <= 2 or q.x <= 0 or q.y <= 0 or q.x >= COLS - 1 or q.y >= rows - 1:
				continue
			rocks[q] = true


# --- input -----------------------------------------------------------------

func _turn(d: Vector2i) -> void:
	if not is_playing():
		return
	var last: Vector2i = queue.back() if not queue.is_empty() else dir
	if d == last or d == -last or queue.size() >= 2:
		return
	queue.append(d)
	Audio.play("move")


## Joystick scheme: the stick's nearest grid direction becomes a turn, read
## every frame so a held direction applies as soon as it becomes legal.
func steer_stick() -> void:
	if _stick == null:
		return
	var heading: Vector2i = queue.back() if not queue.is_empty() else dir
	var d := Ctl.stick_dir(_stick.vector, heading)
	if d != Vector2i.ZERO and d != heading:
		_turn(d)


func _turn_p2(d: Vector2i) -> void:
	if not is_playing() or p2.is_empty() or not p2.alive:
		return
	var q: Array = p2.queue
	var last: Vector2i = q.back() if not q.is_empty() else p2.dir
	if d == last or d == -last or q.size() >= 2:
		return
	q.append(d)
	Audio.play("move", 1.15)


# --- simulation ------------------------------------------------------------

func _step_time() -> float:
	var t := clampf(eaten / 70.0, 0.0, 1.0)
	var lo := endless_min_step if mode == "endless" else min_step
	var s := lerpf(start_step, lo, t)
	return s * (1.6 if slow_left > 0.0 else 1.0)


func _game_update(delta: float) -> void:
	_anim += delta
	steer_stick()
	if slow_left > 0.0:
		slow_left -= delta
	if mode == "time" or two_player:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			if two_player:
				_versus_end(0)
			else:
				_finish("Time up!")
			return
	if mode == "levels":
		floor_time += delta
	for o in others:
		if not o.alive and o.kind == "rival":
			o.respawn -= delta
			if o.respawn <= 0.0:
				_respawn_rival(o)
	for f in foods:
		f.age += delta
	for i in range(foods.size() - 1, -1, -1):
		var life: float = FOOD[foods[i].kind].get("life", 0.0)
		if life > 0.0 and foods[i].age >= life:
			fx.burst(_center(foods[i].cell), Color(FOOD[foods[i].kind].color), 8, 120, 0)
			foods.remove_at(i)
	acc += delta
	var step := _step_time()
	while acc >= step and not _dead and state == State.PLAYING:
		acc -= step
		_tick()
	if mode == "levels" and state == State.PLAYING and not _dead:
		_check_floor()
	_update_info()
	queue_redraw()


func _tick() -> void:
	if not queue.is_empty():
		dir = queue.pop_front()
	var head := snake[0] + dir
	if wraps:
		head = Vector2i(posmod(head.x, COLS), posmod(head.y, rows))
	elif head.x < 0 or head.y < 0 or head.x >= COLS or head.y >= rows:
		_crash(head)
		return
	if rocks.has(head):
		_crash(head)
		return
	var check := snake.size() - (0 if grow > 0 else 1)  # the tail moves away this tick
	for i in check:
		if snake[i] == head:
			_crash(head)
			return
	if not others.is_empty() and not _check_others(head):
		return
	prev = snake.duplicate()
	snake.push_front(head)
	if grow > 0:
		grow -= 1
		prev.append(prev.back())
	else:
		snake.pop_back()
	_eat_at(head)
	if not others.is_empty() and not _dead and state == State.PLAYING:
		_tick_others()


## Player head vs. other snakes. Returns false if the move ended the run.
## Biting the boss's glowing tail tip hurts it instead.
func _check_others(head: Vector2i) -> bool:
	if two_player and p2.alive:
		var q: Array = p2.queue
		var d2: Vector2i = q.front() if not q.is_empty() else p2.dir
		var h2: Vector2i = p2.body[0] + d2
		if head == h2 or (head == p2.body[0] and h2 == snake[0]):
			_versus_end(-1)   # head-on: both crash
			return false
	for o in others.duplicate():
		if not o.alive:
			continue
		if o.kind == "boss" and head == o.body.back():
			_bite_boss(o)
			continue
		if o.body.has(head):
			if two_player:
				_versus_end(1)
			else:
				_crash(head)
			return false
	return true


func _rebuild_occ() -> void:
	_occ.clear()
	for c in snake:
		_occ[c] = true
	for o in others:
		if o.alive:
			for c in o.body:
				_occ[c] = true


func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < rows


func _wrap(c: Vector2i) -> Vector2i:
	return Vector2i(posmod(c.x, COLS), posmod(c.y, rows)) if wraps else c


## A cell another snake can't enter (its own tail end is free, it moves away).
func _blocked(o: Dictionary, c: Vector2i) -> bool:
	if not _in_bounds(c) or rocks.has(c):
		return true
	if _occ.has(c):
		return not (o.grow == 0 and c == o.body.back())
	return false


func _tick_others() -> void:
	_rebuild_occ()
	for o in others.duplicate():
		if not o.alive or state != State.PLAYING:
			continue
		if o.kind == "boss":
			o.skip = not o.skip
			if o.skip:
				o.prev = o.body.duplicate()
				continue
		if o.stun > 0:
			o.stun -= 1
			o.prev = o.body.duplicate()
			continue
		if o.kind == "p2":
			if not o.queue.is_empty():
				o.dir = o.queue.pop_front()
		else:
			o.dir = _ai_dir(o)
		var h: Vector2i = _wrap(o.body[0] + o.dir)
		if _blocked(o, h):
			var by_player := snake.has(h)
			match o.kind:
				"p2": _versus_end(2)
				"boss": _hurt_boss(o, by_player)
				_: _kill_rival(o, by_player)
			_rebuild_occ()
			continue
		o.prev = o.body.duplicate()
		o.body.push_front(h)
		_occ[h] = true
		if o.grow > 0:
			o.grow -= 1
			o.prev.append(o.prev.back())
		else:
			_occ.erase(o.body.back())
			o.body.pop_back()
		_other_eat(o, h)


## Rivals and bosses steer toward food (or cut the player off), keep clear of
## walls and bodies, and avoid turns into pockets smaller than themselves.
func _ai_dir(o: Dictionary) -> Vector2i:
	var head: Vector2i = o.body[0]
	var target := head
	if o.kind == "boss" or rng.randf() < rival_smarts * 0.5:
		target = snake[0] + dir * 3      # get in front of the player
	else:
		var best_d := 99999
		for f in foods:
			var dd: int = absi(f.cell.x - head.x) + absi(f.cell.y - head.y)
			if dd < best_d:
				best_d = dd
				target = f.cell
	var cur: Vector2i = o.dir
	var choices: Array[Vector2i] = [cur, Vector2i(cur.y, -cur.x), Vector2i(-cur.y, cur.x)]
	var best := cur
	var best_cost := INF
	var need := mini(o.body.size(), 20)
	for d in choices:
		var c := _wrap(head + d)
		if _blocked(o, c):
			continue
		var cost := float(absi(target.x - c.x) + absi(target.y - c.y))
		if _space(o, c, need) < need:
			cost += 1000.0
		if rng.randf() < rival_mistakes:
			cost += rng.randf() * 8.0
		if cost < best_cost:
			best_cost = cost
			best = d
	return best


## Free cells reachable from c, counted up to limit.
func _space(o: Dictionary, c: Vector2i, limit: int) -> int:
	var seen := {c: true}
	var todo: Array[Vector2i] = [c]
	var n := 0
	while not todo.is_empty() and n < limit:
		var p: Vector2i = todo.pop_back()
		n += 1
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var q := _wrap(p + d)
			if not seen.has(q) and not _blocked(o, q):
				seen[q] = true
				todo.append(q)
	return n


func _other_eat(o: Dictionary, c: Vector2i) -> void:
	for i in foods.size():
		if foods[i].cell != c:
			continue
		var def: Dictionary = FOOD[foods[i].kind]
		foods.remove_at(i)
		o.grow += int(def.grow)
		if o.kind == "p2":
			o.score += int(def.pts)
			o.eaten += 1
			fx.float_text(_center(c) - Vector2(0, cell), "+%d" % int(def.pts), Color(o.colors[0]))
			Audio.play("eat", 1.1)
		else:
			fx.burst(_center(c), Color(def.color), 8, 160, 0)
		_refill_basic()
		return


## Keeps a permanent food on the board (two in 2 players mode).
func _refill_basic() -> void:
	var want := 2 if two_player else 1
	var have := foods.filter(func(f): return FOOD[f.kind].get("life", 0.0) == 0.0).size()
	for i in want - have:
		var r := rng.randf()
		_spawn("plum" if r < 0.12 else ("cherry" if r < 0.35 else "apple"))


# --- rivals ----------------------------------------------------------------

func _rival_colors(i: int) -> Array:
	var pal := palette()
	var c: Color = pal[[0, 4, 5, 6][i % 4]]
	return [c.darkened(0.15), c, c.lightened(0.35)]


func _add_rival() -> void:
	var o := {"kind": "rival", "body": [] as Array[Vector2i], "prev": [] as Array[Vector2i], "dir": Vector2i.RIGHT,
		"queue": [] as Array[Vector2i], "grow": 0, "alive": false, "respawn": 0.0, "hp": 0, "stun": 0, "skip": false,
		"colors": _rival_colors(others.size()), "score": 0}
	others.append(o)
	_respawn_rival(o)


func _respawn_rival(o: Dictionary) -> void:
	var placed := _find_spawn(4)
	if placed.is_empty():
		o.respawn = 1.0
		return
	o.body = placed.body
	o.prev = placed.body.duplicate()
	o.dir = placed.dir
	o.grow = 0
	o.alive = true
	o.queue.clear()


## Finds a straight free run for a new snake of length n, away from the
## player's head, with room ahead. Returns {body, dir} or {}.
func _find_spawn(n: int) -> Dictionary:
	_rebuild_occ()
	for attempt in 200:
		var y := rng.randi_range(1, rows - 2)
		var d := Vector2i.RIGHT if rng.randf() < 0.5 else Vector2i.LEFT
		var hx := rng.randi_range(n - 1, COLS - 4) if d == Vector2i.RIGHT else rng.randi_range(3, COLS - n)
		var head := Vector2i(hx, y)
		if snake.size() > 0 and absi(head.x - snake[0].x) + absi(head.y - snake[0].y) < 7:
			continue
		var body: Array[Vector2i] = []
		var ok := true
		for i in range(-3, n):
			var c := head - d * i
			if not _in_bounds(c) or rocks.has(c) or _occ.has(c) or foods.any(func(f): return f.cell == c):
				ok = false
				break
			if i >= 0:
				body.append(c)
		if ok:
			return {"body": body, "dir": d}
	return {}


func _kill_rival(o: Dictionary, by_player: bool) -> void:
	o.alive = false
	o.respawn = RIVAL_RESPAWN
	var col := Color(o.colors[1])
	for i in o.body.size():
		var c: Vector2i = o.body[i]
		fx.burst(_center(c), col, 6, 160)
		if i % 2 == 0 and not foods.any(func(f): return f.cell == c) and not snake.has(c):
			foods.append({"cell": c, "kind": "crumb", "age": 0.0})
	o.body.clear()
	o.prev.clear()
	if by_player:
		rivals_trapped += 1
		Achievements.add_stat(game_id, "rivals")
		add_score(50, _center(snake[0]) - Vector2(0, cell * 1.5), col.lightened(0.3))
		hud.banner("TRAPPED!", col)
		Audio.play("powerup")
	else:
		Audio.play("hit", 1.3)


# --- boss --------------------------------------------------------------------

func _spawn_boss(length: int, hp: int) -> bool:
	var placed := _find_spawn(length)
	if placed.is_empty():
		return false
	var o := {"kind": "boss", "body": placed.body, "prev": placed.body.duplicate(), "dir": placed.dir,
		"queue": [] as Array[Vector2i], "grow": 0, "alive": true, "respawn": 0.0, "hp": hp, "max_hp": hp, "stun": 0,
		"skip": false, "colors": ["#ff3d6e", "#8a2be2", "#ffc93c"], "score": 0}
	others.append(o)
	hud.banner("BOSS SNAKE!", Tokens.DANGER, 1.2)
	Audio.play("hit", 0.6)
	shake(10)
	return true


func boss() -> Dictionary:
	for o in others:
		if o.kind == "boss" and o.alive:
			return o
	return {}


## The player bit the boss's glowing tail: it loses a heart and 3 segments.
func _bite_boss(o: Dictionary) -> void:
	var tip: Vector2i = o.body.back()
	for i in 3:
		if o.body.size() > 4 or o.body.back() == tip:
			o.body.pop_back()
	while o.prev.size() > o.body.size():
		o.prev.pop_back()
	add_score(50, _center(tip), Color(o.colors[2]))
	fx.burst(_center(tip), Color(o.colors[2]), 18, 260)
	_damage_boss(o)


## The boss ran into something: into the player's body hurts it; otherwise
## it just turns around, stunned.
func _hurt_boss(o: Dictionary, by_player: bool) -> void:
	o.body.reverse()
	o.prev = o.body.duplicate()
	o.dir = o.body[0] - o.body[1] if o.body.size() > 1 else -o.dir
	if wraps:
		o.dir = Vector2i(signi(o.dir.x), signi(o.dir.y))
	o.stun = 2
	if by_player:
		add_score(60, _center(o.body.back()), Color(o.colors[0]))
		hud.banner("TRAPPED THE BOSS!", Color(o.colors[2]))
		_damage_boss(o)


func _damage_boss(o: Dictionary) -> void:
	o.hp -= 1
	Audio.play("hit", 0.8)
	shake(8)
	UI.haptic(30)
	if o.hp <= 0:
		_defeat_boss(o)
	else:
		hud.banner("BOSS: %d HP LEFT" % o.hp, Color(o.colors[0]), 0.7)


func _defeat_boss(o: Dictionary) -> void:
	o.alive = false
	for i in o.body.size():
		var c: Vector2i = o.body[i]
		fx.burst(_center(c), Color(o.colors[i % 3]), 10, 300)
		if i % 2 == 0 and not foods.any(func(f): return f.cell == c) and not snake.has(c):
			foods.append({"cell": c, "kind": "crumb", "age": 0.0})
	var at := _center(o.body[0]) if not o.body.is_empty() else _center(snake[0])
	others.erase(o)
	bosses_beaten += 1
	Achievements.add_stat(game_id, "bosses")
	add_score(300, at, Tokens.ACCENT)
	add_bonus_coins(10, at + Vector2(0, cell))
	hud.banner("BOSS DEFEATED!", Tokens.ACCENT, 1.2)
	Audio.play("levelup")
	shake(16)
	next_boss_at = eaten + BOSS_EVERY


# --- challenge tower ---------------------------------------------------------

func floor_progress() -> int:
	match str(floor_def.get("goal", "")):
		"eat": return eaten
		"length": return snake.size()
		"survive": return int(floor_time)
		"boss": return bosses_beaten
	return 0


func _check_floor() -> void:
	if _floor_done or floor_def.is_empty():
		return
	if floor_progress() < int(floor_def.target):
		return
	_floor_done = true
	var st: int = Tower.stars(floor_def, floor_time, eaten)
	add_score(25 * level)
	Achievements.set_stat_max(game_id, "top_floor", level)
	Achievements.set_stat_max(game_id, "max_length", snake.size())
	complete_level(st, {"title": "Floor %d clear!" % level, "lines": [["Goal", Tower.goal_text(floor_def).capitalize()], ["Time", "%ds" % int(floor_time)]]})


# --- 2 players ---------------------------------------------------------------

## loser: 1 or 2 (that player crashed), -1 both crashed, 0 time up.
func _versus_end(loser: int) -> void:
	if _versus_over:
		return
	_versus_over = true
	_dead = true
	var s1 := score
	var s2: int = p2.score
	var winner := 0
	match loser:
		1: winner = 2
		2: winner = 1
		0: winner = 1 if s1 > s2 else (2 if s2 > s1 else 0)
	Audio.play("hit")
	shake(14)
	UI.haptic(80)
	if loser == 1 or loser == -1:
		fx.burst(_center(snake[0]), Color(_colors[0]), 24, 340)
	if (loser == 2 or loser == -1) and not p2.body.is_empty():
		fx.burst(_center(p2.body[0]), Color(p2.colors[0]), 24, 340)
	if loser == 2 or loser == -1:
		p2.alive = false
	var title := "Draw!" if winner == 0 else "Player %d wins!" % winner
	end_game({"title": title, "lines": [["Player 1 (green)", s1], ["Player 2 (blue)", s2]] + ([["Result", "Time up"]] if loser == 0 else [])})


func _eat_at(c: Vector2i) -> void:
	for i in foods.size():
		if foods[i].cell != c:
			continue
		var kind: String = foods[i].kind
		var def: Dictionary = FOOD[kind]
		foods.remove_at(i)
		eaten += 1
		grow += int(def.grow)
		var p := _center(c)
		add_score(int(def.pts), p - Vector2(0, cell), Color(def.color).lightened(0.3))
		fx.burst(p, Color(def.color), 16, 260, 300)
		fx.ring(p, Color(def.color), cell * 2.0)
		Audio.play("eat", 1.0 + minf(eaten, 40) * 0.008)
		UI.haptic(8)
		Achievements.add_stat(game_id, "food")
		Achievements.set_stat_max(game_id, "max_length", snake.size() + grow)
		match kind:
			"star":
				stars += 1
				Achievements.add_stat(game_id, "stars")
				add_bonus_coins(int(def.coins), p)
				Audio.play("powerup")
			"ice":
				slow_left = SLOW_SECONDS
				hud.banner("SLOW-MO", Color(def.color))
			"clock":
				time_left += 5.0
				hud.banner("+5s", Color(def.color))
		if eaten % 10 == 0:
			hud.banner("SPEED UP!", Tokens.ACCENT, 0.6)
		_refill()
		if mode == "rivals" and eaten >= next_boss_at and boss().is_empty():
			if _spawn_boss(diff(10, 12, 14), diff(2, 3, 4)):
				next_boss_at = eaten + 1000   # the next one comes after this one is beaten
		return


func _refill() -> void:
	if two_player:
		_refill_basic()
		return
	if not foods.any(func(f): return FOOD[f.kind].get("life", 0.0) == 0.0):
		var r := rng.randf()
		_spawn("plum" if r < 0.12 else ("cherry" if r < 0.35 else "apple"))
	if eaten % 5 == 0:
		_spawn("star")
	elif mode != "time" and rng.randf() < 0.08:
		_spawn("ice")
	if mode == "time" and rng.randf() < 0.3:
		_spawn("clock")


func _spawn(kind: String) -> void:
	for attempt in 300:
		var c := Vector2i(rng.randi_range(0, COLS - 1), rng.randi_range(0, rows - 1))
		if rocks.has(c) or snake.has(c) or foods.any(func(f): return f.cell == c):
			continue
		if others.any(func(o): return o.alive and o.body.has(c)):
			continue
		if kind != "apple" and snake.size() > 0 and (c - snake[0]).length_squared() < 4:
			continue
		foods.append({"cell": c, "kind": kind, "age": 0.0})
		return


func _crash(at: Vector2i) -> void:
	if two_player:
		_versus_end(1)
		return
	_dead = true
	Audio.play("hit")
	shake(18)
	UI.haptic(80)
	var p := _center(snake[0])
	fx.burst(p, Color(_colors[0]), 28, 380)
	fx.ring(p, Tokens.DANGER, cell * 4.0)
	for i in range(0, snake.size(), maxi(1, snake.size() / 6)):
		fx.burst(_center(snake[i]), Color(_colors[1]), 10, 200)
	_finish("Floor %d failed" % level if mode == "levels" else "Crashed!")


func _finish(title: String) -> void:
	Achievements.set_stat_max(game_id, "max_length", snake.size())
	end_game({"title": title})


func _result_lines() -> Array:
	if two_player:
		return []
	var out := [["Length", snake.size()], ["Food eaten", eaten], ["Golden stars", stars]]
	if rivals_trapped > 0:
		out.append(["Rivals trapped", rivals_trapped])
	if bosses_beaten > 0:
		out.append(["Bosses beaten", bosses_beaten])
	return out


func _run_stats() -> Dictionary:
	return {"rivals": rivals_trapped, "bosses": bosses_beaten}


func _game_start() -> void:
	if mode == "levels":
		hud.banner("FLOOR %d: %s" % [level, Tower.goal_text(floor_def)], Tokens.ACCENT, 1.4)
	elif two_player:
		hud.banner("P1 LEFT  ·  P2 RIGHT", Tokens.ACCENT, 1.4)


func _update_info() -> void:
	if mode == "time":
		hud.set_timer(time_left)
	elif two_player:
		var sec := maxi(0, ceili(time_left))
		hud.set_info("%d : %d  ·  %ds" % [score, int(p2.get("score", 0)), sec], "heart")
	elif mode == "levels" and not floor_def.is_empty():
		hud.set_info("%d/%d" % [mini(floor_progress(), int(floor_def.target)), int(floor_def.target)],
			{"eat": "heart", "length": "snake", "survive": "restart", "boss": "trophy"}.get(str(floor_def.goal), "snake"))
	else:
		hud.set_info("%d" % snake.size(), "snake")


# --- rendering ---------------------------------------------------------------

func _center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), Tokens.BG_BOTTOM)
	var board := Rect2(origin, Vector2(COLS, rows) * cell)
	# Board with subtle checker
	_sb_board.set_corner_radius_all(int(cell * 0.4))
	draw_style_box(_sb_board, board)
	var checker := Color(1, 1, 1, 0.025)
	for y in rows:
		for x in COLS:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)), checker)
	for r in rocks:
		var rp := origin + Vector2(r) * cell
		draw_rect(Rect2(rp + Vector2(2, 5), Vector2(cell - 4, cell - 4)), Color(0, 0, 0, 0.3))
		_sb_rock.set_corner_radius_all(int(cell * 0.25))
		draw_style_box(_sb_rock, Rect2(rp + Vector2(2, 2), Vector2(cell - 4, cell - 4)))
	_draw_foods()
	for o in others:
		if o.alive and not o.body.is_empty():
			_draw_other(o)
	_draw_snake()


func _draw_foods() -> void:
	for f in foods:
		var def: Dictionary = FOOD[f.kind]
		var p := _center(f.cell)
		var pulse := 1.0 + sin(_anim * 6.0 + f.cell.x) * 0.08
		var pop_in := minf(1.0, f.age / 0.2)
		var r := cell * 0.38 * pulse * pop_in
		var col := Color(def.color)
		var life: float = def.get("life", 0.0)
		if life > 0.0 and life - f.age < 2.0 and fmod(f.age * 8.0, 2.0) < 1.0:
			col.a = 0.4  # blink before vanishing
		draw_circle(p + Vector2(0, cell * 0.12), r, Color(0, 0, 0, 0.25))
		match f.kind:
			"star":
				draw_circle(p, r * 1.5, Color(col, 0.18))
				ArcadeIcon.paint(self, "star", Rect2(p - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), col)
			"clock":
				draw_circle(p, r, col)
				draw_line(p, p + Vector2(0, -r * 0.6), Tokens.BG_BOTTOM, 3)
				draw_line(p, p + Vector2(r * 0.45, 0), Tokens.BG_BOTTOM, 3)
			"ice":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.1), p + Vector2(r, 0), p + Vector2(0, r * 1.1), p + Vector2(-r, 0)]), col)
				draw_circle(p + Vector2(-r * 0.2, -r * 0.3), r * 0.2, Color(1, 1, 1, 0.6))
			_:
				draw_circle(p, r, col)
				draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.45))
				draw_line(p + Vector2(0, -r), p + Vector2(r * 0.3, -r * 1.4), Color("#5ee38a"), 3)


func _draw_snake() -> void:
	if snake.is_empty():
		return
	_paint_snake(snake, prev, dir, _colors, 1.0)


func _draw_other(o: Dictionary) -> void:
	var big := 1.12 if o.kind == "boss" else 0.95
	if o.kind == "boss":
		# Glowing weak spot on the tail tip.
		var tip := _center(o.body.back())
		var k := 0.5 + 0.5 * sin(_anim * 8.0)
		draw_circle(tip, cell * (0.55 + 0.15 * k), Color(o.colors[2], 0.25 + 0.2 * k))
	_paint_snake(o.body, o.prev, o.dir, o.colors, big)
	var h := _center(o.body[0])
	if o.kind == "boss":
		for i in int(o.max_hp):
			var p := h + Vector2((i - (o.max_hp - 1) * 0.5) * cell * 0.5, -cell * 0.95)
			ArcadeIcon.paint(self, "heart", Rect2(p - Vector2(cell, cell) * 0.2, Vector2(cell, cell) * 0.4),
				Tokens.DANGER if i < o.hp else Color(1, 1, 1, 0.25))
	elif o.kind == "p2" and o.alive:
		draw_string(UI.display_font, h + Vector2(-cell * 0.4, -cell * 0.7), "P2", HORIZONTAL_ALIGNMENT_LEFT, -1, int(cell * 0.5), Color(o.colors[2]))


func _paint_snake(body: Array, before: Array, facing: Vector2i, colors: Array, scale_k: float) -> void:
	var step := _step_time()
	var a := clampf(acc / step, 0.0, 1.0) if is_playing() else 1.0
	var pts := PackedVector2Array()
	pts.resize(body.size())
	for i in body.size():
		var to := _center(body[i])
		var from := _center(before[i]) if i < before.size() else to
		pts[i] = to if from.distance_to(to) > cell * 1.5 else from.lerp(to, a)
	var c_head := Color(colors[0])
	var c_a := Color(colors[1])
	var c_b := Color(colors[2]) if colors.size() > 2 else c_a.lightened(0.3)
	var n := pts.size()
	# Body: tapered, striped, joined with thick segments
	for i in range(n - 1, 0, -1):
		var t := float(i) / maxf(1, n - 1)
		var rad := cell * lerpf(0.44, 0.28, t) * scale_k
		var col := c_a if (i / 2) % 2 == 0 else c_b.lerp(c_a, 0.45)
		if pts[i].distance_to(pts[i - 1]) < cell * 1.5:
			draw_line(pts[i], pts[i - 1], col, rad * 2.0)
		draw_circle(pts[i], rad, col)
	# Head
	var h := pts[0]
	var hr := cell * 0.5 * scale_k
	draw_circle(h + Vector2(0, 4), hr, Color(0, 0, 0, 0.25))
	draw_circle(h, hr, c_head)
	var fwd := Vector2(facing)
	var side := Vector2(-fwd.y, fwd.x)
	for s in [-1.0, 1.0]:
		var e: Vector2 = h + fwd * hr * 0.3 + side * hr * 0.42 * s
		draw_circle(e, hr * 0.26, Color.WHITE)
		draw_circle(e + fwd * hr * 0.08, hr * 0.13, Color("#1b1b2b"))
	if fmod(_anim, 1.6) < 0.25:
		draw_line(h + fwd * hr, h + fwd * hr * 1.5, Tokens.DANGER, 3)
