extends BaseGame
## Snake Evolution. Grid logic runs on fixed ticks; rendering interpolates
## every segment between ticks so movement looks smooth at any frame rate.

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
}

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
var _sb_board := StyleBoxFlat.new()
var _sb_rock := StyleBoxFlat.new()


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	wraps = mode in ["endless", "time"]
	_colors = equipped("snake").get("colors", ["#2fbf71", "#5ee38a", "#c8ffd9"])
	input.swiped.connect(_turn)
	input.min_swipe_px = 36.0
	if onscreen_controls_enabled():
		_dpad = TouchControls.DPad.new()
		_dpad.custom_minimum_size = Vector2(250, 250)
		_dpad.direction.connect(_turn)
		hud.place_control(_dpad, "center", Vector2(0, 24))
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
	var bottom_reserved := (300.0 if _dpad else 36.0) + safe.w
	var avail := Vector2(view_size.x - 32.0 - safe.x - safe.z, view_size.y - top - bottom_reserved)
	if pick_rows:
		cell = floorf(minf(avail.x / COLS, 52.0))
		rows = clampi(int(avail.y / cell), 16, 40)
	cell = floorf(minf(avail.x / COLS, avail.y / rows))
	var board := Vector2(COLS, rows) * cell
	origin = Vector2(safe.x + 16.0 + (avail.x - board.x) * 0.5, top + (avail.y - board.y) * 0.5)


func _on_resize() -> void:
	_layout()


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
	if mode in ["obstacles", "daily"]:
		_place_rocks(mid)
	_spawn("apple")
	_update_info()
	queue_redraw()


func _place_rocks(mid: Vector2i) -> void:
	var clusters := 7 + rows / 6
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


# --- simulation ------------------------------------------------------------

func _step_time() -> float:
	var t := clampf(eaten / 70.0, 0.0, 1.0)
	var min_step := ENDLESS_MIN_STEP if mode == "endless" else MIN_STEP
	var s := lerpf(START_STEP, min_step, t)
	return s * (1.6 if slow_left > 0.0 else 1.0)


func _game_update(delta: float) -> void:
	_anim += delta
	if slow_left > 0.0:
		slow_left -= delta
	if mode == "time":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_finish("Time up!")
			return
	for f in foods:
		f.age += delta
	for i in range(foods.size() - 1, -1, -1):
		var life: float = FOOD[foods[i].kind].get("life", 0.0)
		if life > 0.0 and foods[i].age >= life:
			fx.burst(_center(foods[i].cell), Color(FOOD[foods[i].kind].color), 8, 120, 0)
			foods.remove_at(i)
	acc += delta
	var step := _step_time()
	while acc >= step and not _dead:
		acc -= step
		_tick()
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
	prev = snake.duplicate()
	snake.push_front(head)
	if grow > 0:
		grow -= 1
		prev.append(prev.back())
	else:
		snake.pop_back()
	_eat_at(head)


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
		return


func _refill() -> void:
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
		if kind != "apple" and snake.size() > 0 and (c - snake[0]).length_squared() < 4:
			continue
		foods.append({"cell": c, "kind": kind, "age": 0.0})
		return


func _crash(at: Vector2i) -> void:
	_dead = true
	Audio.play("hit")
	shake(18)
	UI.haptic(80)
	var p := _center(snake[0])
	fx.burst(p, Color(_colors[0]), 28, 380)
	fx.ring(p, Tokens.DANGER, cell * 4.0)
	for i in range(0, snake.size(), maxi(1, snake.size() / 6)):
		fx.burst(_center(snake[i]), Color(_colors[1]), 10, 200)
	_finish("Crashed!")


func _finish(title: String) -> void:
	Achievements.set_stat_max(game_id, "max_length", snake.size())
	end_game({"title": title})


func _result_lines() -> Array:
	return [["Length", snake.size()], ["Food eaten", eaten], ["Golden stars", stars]]


func _update_info() -> void:
	if mode == "time":
		hud.set_info("%ds" % ceili(time_left))
	else:
		hud.set_info("Len %d" % snake.size())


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
	var step := _step_time()
	var a := clampf(acc / step, 0.0, 1.0) if is_playing() else 1.0
	var pts := PackedVector2Array()
	pts.resize(snake.size())
	for i in snake.size():
		var to := _center(snake[i])
		var from := _center(prev[i]) if i < prev.size() else to
		pts[i] = to if from.distance_to(to) > cell * 1.5 else from.lerp(to, a)
	var c_head := Color(_colors[0])
	var c_a := Color(_colors[1])
	var c_b := Color(_colors[2]) if _colors.size() > 2 else c_a.lightened(0.3)
	var n := pts.size()
	# Body: tapered, striped, joined with thick segments
	for i in range(n - 1, 0, -1):
		var t := float(i) / maxf(1, n - 1)
		var rad := cell * lerpf(0.44, 0.28, t)
		var col := c_a if (i / 2) % 2 == 0 else c_b.lerp(c_a, 0.45)
		if pts[i].distance_to(pts[i - 1]) < cell * 1.5:
			draw_line(pts[i], pts[i - 1], col, rad * 2.0)
		draw_circle(pts[i], rad, col)
	# Head
	var h := pts[0]
	var hr := cell * 0.5
	draw_circle(h + Vector2(0, 4), hr, Color(0, 0, 0, 0.25))
	draw_circle(h, hr, c_head)
	var fwd := Vector2(dir)
	var side := Vector2(-fwd.y, fwd.x)
	for s in [-1.0, 1.0]:
		var e: Vector2 = h + fwd * hr * 0.3 + side * hr * 0.42 * s
		draw_circle(e, hr * 0.26, Color.WHITE)
		draw_circle(e + fwd * hr * 0.08, hr * 0.13, Color("#1b1b2b"))
	if fmod(_anim, 1.6) < 0.25:
		draw_line(h + fwd * hr, h + fwd * hr * 1.5, Tokens.DANGER, 3)
