extends BaseGame
## Block Master. 10x20 board, 7-bag randomizer over the core shapes plus three
## original "bonus" shapes, wall kicks, lock delay, ghost piece, combos.
## Puzzles mode ("levels") loads a hand-made board and a fixed piece list
## from block_puzzles.gd. Difficulty changes gravity, preview and ghost.

const BP := preload("res://games/block_master/block_puzzles.gd")
const Cup := preload("res://games/block_master/block_cup.gd")
## Modes whose cleared lines count toward the weekly team goal (Team goals card on the hub).
const TEAM_MODES := ["classic", "time", "cup"]

const W := 10
const H := 20
const TIME_LIMIT := 120.0
const LOCK_DELAY := 0.5
const MAX_LOCK_RESETS := 15
const DAS := 0.17          # hold delay before auto-repeat (on-screen buttons)
const ARR := 0.05          # auto-repeat interval
const CLEAR_ANIM := 0.28
const LINE_POINTS := [0, 100, 300, 500, 800, 1200]

## Shapes as cell lists in a local 4x4 box. Colour index into the theme.
## The core seven plus three originals: Twin (2), Corner (3) and Star (5).
const SHAPES := {
	"bar":    {"cells": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)], "color": 3, "size": 4},
	"square": {"cells": [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1)], "color": 1, "size": 4},
	"tee":    {"cells": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], "color": 5, "size": 3},
	"zig":    {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)], "color": 0, "size": 3},
	"zag":    {"cells": [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], "color": 2, "size": 3},
	"hook":   {"cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], "color": 4, "size": 3},
	"crook":  {"cells": [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], "color": 6, "size": 3},
	"twin":   {"cells": [Vector2i(0, 1), Vector2i(1, 1)], "color": 1, "size": 2},
	"corner": {"cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)], "color": 3, "size": 2},
	"star":   {"cells": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)], "color": 5, "size": 3},
}
const CORE := ["bar", "square", "tee", "zig", "zag", "hook", "crook"]
const BONUS := ["twin", "corner", "star"]
const KICKS := [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-2, 0), Vector2i(2, 0)]

var grid: Array = []                 # H rows of W ints (-1 empty, else colour index)
var piece := ""
var cells: Array[Vector2i] = []      # current piece cells (local, rotated)
var pos := Vector2i.ZERO
var next_queue: Array[String] = []
var bag: Array[String] = []
var lines := 0
var speed_level := 1
var combo := -1
var best_combo := 0
var fall_acc := 0.0
var lock_timer := 0.0
var lock_resets := 0
var soft_drop := false
var time_left := TIME_LIMIT
var clearing: Array[int] = []
var clear_t := 0.0
var cell := 52.0
var origin := Vector2.ZERO
var _colors: Array = []
var _bg: Array = []
var _hold_dir := 0
var _hold_t := 0.0
var _buttons: Dictionary = {}
var _anim := 0.0
var puzzle: Dictionary = {}          # Puzzles mode: the loaded puzzle
var pieces_used := 0
var puzzle_result := ""              # "", "solved" or "failed"
var auto_finish := true              # tests turn this off to replay solutions
var preview_n := 3                   # next pieces shown (Hard shows 1)
var show_ghost := true               # landing outline (off on Hard)
var gravity_mult := 1.0              # drop interval multiplier by difficulty
var cup: Dictionary = {}             # Weekly Cup: {ok, attempt, week, seed} from Cup.begin_attempt()
var cup_result: Dictionary = {}


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	if mode == Cup.MODE:
		# Same piece order for everyone this week, Normal rules, one attempt used.
		difficulty = "normal"
		cup = Cup.begin_attempt()
		seed_value = int(cup.seed)
		rng.seed = seed_value
		if not cup.ok:
			record_score = false
			_cup_refused.call_deferred()
	_colors = equipped("blocks").get("colors", Tokens.VIVID)
	_bg = equipped("background").get("colors", ["#141a33", "#252b63"])
	if Settings.colorblind:
		_colors = Tokens.CB_SAFE
	input.min_swipe_px = 40.0
	if mode != "levels":
		preview_n = diff(3, 3, 1)
		show_ghost = diff(true, true, false)
		gravity_mult = diff(1.4, 1.0, 0.7)
	input.swiped.connect(_on_swipe)
	input.tapped.connect(func(_p): _rotate())
	if onscreen_controls_enabled():
		_make_buttons()
	_layout()


func _make_buttons() -> void:
	var specs := [["left", "left", -1], ["right", "right", 1], ["rotate", "rotate", 0], ["soft", "down", 0], ["hard", "bolt", 0]]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s in specs:
		var b := TouchControls.ActionButton.new()
		b.icon = s[1]
		b.color = game.color if s[0] != "hard" else Tokens.PRIMARY
		b.custom_minimum_size = Vector2(118, 118)
		b.name = "Btn_" + s[0]
		_buttons[s[0]] = b
		row.add_child(b)
	var w := 118 * 5 + 10 * 4
	row.custom_minimum_size = Vector2(w, 118)
	hud.place_control(row, "center", Vector2(0, 30))
	for b in _buttons.values():
		hud.add_blocker(b)
	_buttons.left.pressed.connect(func(): _start_hold(-1))
	_buttons.right.pressed.connect(func(): _start_hold(1))
	_buttons.left.released.connect(func(): _stop_hold(-1))
	_buttons.right.released.connect(func(): _stop_hold(1))
	_buttons.rotate.pressed.connect(_rotate)
	_buttons.soft.pressed.connect(func(): soft_drop = true)
	_buttons.soft.released.connect(func(): soft_drop = false)
	_buttons.hard.pressed.connect(_hard_drop)


func _layout() -> void:
	var safe := Router.safe_margins()
	var top := 260.0 + safe.y          # HUD + next-piece strip
	var bottom := (190.0 if not _buttons.is_empty() else 40.0) + safe.w
	var avail := Vector2(view_size.x - 48.0, view_size.y - top - bottom)
	cell = floorf(minf(avail.x / W, avail.y / H))
	origin = Vector2((view_size.x - cell * W) * 0.5, top + (avail.y - cell * H) * 0.5)


func _on_resize() -> void:
	_layout()


func _game_reset() -> void:
	grid.clear()
	for y in H:
		var row: Array[int] = []
		row.resize(W)
		row.fill(-1)
		grid.append(row)
	if mode == "daily":
		_add_garbage(6)
	bag.clear()
	next_queue.clear()
	pieces_used = 0
	puzzle_result = ""
	if mode == "levels":
		load_puzzle(level)
	else:
		for i in 3:
			next_queue.append(_draw_from_bag())
	lines = 0
	speed_level = 1
	combo = -1
	best_combo = 0
	time_left = TIME_LIMIT
	clearing.clear()
	_spawn()
	_update_info()
	queue_redraw()


## Puzzles mode: a hand-made board and its fixed piece list.
func load_puzzle(n: int) -> void:
	puzzle = BP.get_puzzle(maxi(1, n))
	for y in H:
		grid[y].fill(-1)
	var rows: Array = puzzle.rows
	for i in rows.size():
		var y := H - rows.size() + i
		for x in W:
			if str(rows[i])[x] == "#":
				grid[y][x] = (x * 3 + y) % 7
	next_queue.clear()
	for k in puzzle.pieces:
		next_queue.append(str(k))
	pieces_used = 0
	puzzle_result = ""
	lines = 0
	piece = ""


func _puzzle_goal_met() -> bool:
	if str(puzzle.goal) == "empty":
		for row in grid:
			if row.any(func(v): return v != -1):
				return false
		return true
	return lines >= int(puzzle.goal)


## Test helper: places the current piece with `rot` clockwise turns at column
## x (same rules a player uses: rotate, slide, drop) and settles any clear.
func place_piece(rot: int, x: int) -> bool:
	if piece == "":
		return false
	cells.assign(SHAPES[piece].cells)
	var n := int(SHAPES[piece].size)
	if piece != "square":
		for r in rot:
			var rotated: Array[Vector2i] = []
			for q in cells:
				rotated.append(Vector2i(n - 1 - q.y, q.x))
			cells = rotated
	pos = Vector2i(x, -4)
	if not _fits(cells, pos):
		return false
	_hard_drop()
	if clearing.size() > 0:
		_collapse()
	return true


## After a block locks (and any rows collapse): next block, or in Puzzles
## mode check the goal and the remaining pieces.
func _after_settle() -> void:
	if mode != "levels":
		_spawn()
		return
	if _puzzle_goal_met():
		_puzzle_solved()
	elif next_queue.is_empty():
		puzzle_result = "failed"
		if auto_finish:
			Audio.play("error")
			end_game({"title": "Out of blocks!", "lines": [["Goal", BP.goal_text(puzzle)]]})
	else:
		_spawn()
	_update_info()


func _puzzle_solved() -> void:
	puzzle_result = "solved"
	var stars := BP.stars_for(puzzle, pieces_used)
	if not auto_finish:
		return
	Achievements.add_stat(game_id, "puzzles")
	add_score(500 * stars)
	hud.banner("SOLVED!", Tokens.SUCCESS)
	complete_level(stars, {"title": "Puzzle %d solved!" % level})


## Daily puzzle: seeded garbage rows with one gap each.
func _add_garbage(n: int) -> void:
	for k in n:
		var y := H - 1 - k
		var gap := rng.randi_range(0, W - 1)
		for x in W:
			grid[y][x] = -1 if x == gap or rng.randf() < 0.12 else rng.randi_range(0, 6)


func _draw_from_bag() -> String:
	if bag.is_empty():
		bag.assign(CORE.duplicate())
		if rng.randf() < 0.35:
			bag.append(BONUS[rng.randi() % BONUS.size()])
		# Fisher–Yates with the run's RNG so daily runs are reproducible.
		for i in range(bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t := bag[i]
			bag[i] = bag[j]
			bag[j] = t
	return bag.pop_back()


func _spawn() -> void:
	if mode == "levels":
		if next_queue.is_empty():
			piece = ""
			return
		piece = next_queue.pop_front()
		pieces_used += 1
	else:
		piece = next_queue.pop_front()
		next_queue.append(_draw_from_bag())
	cells.assign(SHAPES[piece].cells)
	pos = Vector2i((W - int(SHAPES[piece].size)) / 2, -1 if piece == "bar" else 0)
	lock_timer = 0.0
	lock_resets = 0
	fall_acc = 0.0
	soft_drop = false
	if not _fits(cells, pos):
		pos.y -= 1
		if not _fits(cells, pos):
			_top_out()


# --- rules -----------------------------------------------------------------

func _fits(c: Array[Vector2i], p: Vector2i) -> bool:
	for q in c:
		var g := q + p
		if g.x < 0 or g.x >= W or g.y >= H:
			return false
		if g.y >= 0 and grid[g.y][g.x] != -1:
			return false
	return true


func _move(dx: int) -> bool:
	if clearing.size() > 0 or piece == "":
		return false
	var np := pos + Vector2i(dx, 0)
	if _fits(cells, np):
		pos = np
		_lock_reset()
		Audio.play("move")
		return true
	return false


func _rotate() -> void:
	if not is_playing() or clearing.size() > 0 or piece == "square":
		return
	var n := int(SHAPES[piece].size)
	var rotated: Array[Vector2i] = []
	for q in cells:
		rotated.append(Vector2i(n - 1 - q.y, q.x))   # clockwise in an n×n box
	for k in KICKS:
		if _fits(rotated, pos + k):
			cells = rotated
			pos += k
			_lock_reset()
			Audio.play("rotate")
			return
	Audio.play("error", 1.4, -8.0)


func _hard_drop() -> void:
	if not is_playing() or clearing.size() > 0:
		return
	var d := 0
	while _fits(cells, pos + Vector2i(0, 1)):
		pos.y += 1
		d += 1
	add_score(d * 2)
	fx.burst(_cell_center(pos + cells[0]), Color(_colors[SHAPES[piece].color]), 12, 200, 0)
	shake(5)
	Audio.play("hit", 1.4, -6.0)
	_lock()


func _lock_reset() -> void:
	if lock_timer > 0.0 and lock_resets < MAX_LOCK_RESETS:
		lock_timer = 0.0
		lock_resets += 1


func _lock() -> void:
	var col: int = SHAPES[piece].color
	var above := false
	for q in cells:
		var g := q + pos
		if g.y < 0:
			above = true
			continue
		grid[g.y][g.x] = col
	piece = ""
	if above:
		_top_out()
		return
	var full: Array[int] = []
	for y in H:
		if not grid[y].has(-1):
			full.append(y)
	if full.is_empty():
		combo = -1
		_after_settle()
		return
	combo += 1
	best_combo = maxi(best_combo, combo)
	var n := full.size()
	var pts: int = LINE_POINTS[mini(n, 5)] * speed_level + (50 * combo * speed_level if combo > 0 else 0)
	add_score(pts, _cell_center(Vector2i(W / 2, full[0])), Tokens.ACCENT)
	lines += n
	Achievements.add_stat(game_id, "lines", n)
	Achievements.set_stat_max(game_id, "best_combo", combo)
	if n >= 4:
		Achievements.add_stat(game_id, "quads")
		hud.banner("QUAD CLEAR!", Tokens.ACCENT)
		shake(12)
	elif combo >= 2:
		hud.banner("COMBO x%d" % combo, Tokens.SECONDARY)
	Audio.play("clear", 1.0 + n * 0.08)
	UI.haptic(30)
	for y in full:
		for x in W:
			if x % 2 == 0:
				fx.burst(_cell_center(Vector2i(x, y)), Color(_colors[grid[y][x]]), 8, 260, 400)
	clearing = full
	clear_t = CLEAR_ANIM
	var new_level := lines / 10 + 1
	if new_level > speed_level and mode != "levels":
		speed_level = new_level
		hud.banner("LEVEL %d" % speed_level, Tokens.SUCCESS)
		Audio.play("levelup")
	_update_info()


func _collapse() -> void:
	clearing.sort()
	for y in clearing:
		grid.remove_at(y)
		var row: Array[int] = []
		row.resize(W)
		row.fill(-1)
		grid.insert(0, row)
	clearing.clear()
	_after_settle()


func _top_out() -> void:
	piece = ""
	shake(14)
	Audio.play("explode")
	end_game({"title": "Topped out!"})


func _fall_interval() -> float:
	if mode == "levels":
		return 1.0
	return maxf(0.05, 0.8 * pow(0.85, speed_level - 1)) * gravity_mult


# --- loop --------------------------------------------------------------------

func _game_update(delta: float) -> void:
	_anim += delta
	if mode == "time":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			end_game({"title": "Time up!"})
			return
	if clearing.size() > 0:
		clear_t -= delta
		if clear_t <= 0.0:
			_collapse()
		queue_redraw()
		return
	if piece == "":
		return
	if _hold_dir != 0:
		_hold_t -= delta
		if _hold_t <= 0.0:
			_move(_hold_dir)
			_hold_t = ARR
	var interval := _fall_interval() * (0.06 if soft_drop else 1.0)
	if _fits(cells, pos + Vector2i(0, 1)):
		lock_timer = 0.0
		fall_acc += delta
		while fall_acc >= interval and _fits(cells, pos + Vector2i(0, 1)):
			fall_acc -= interval
			pos.y += 1
			if soft_drop:
				add_score(1)
	else:
		fall_acc = 0.0
		lock_timer += delta
		if lock_timer >= LOCK_DELAY or soft_drop:
			_lock()
	_update_info()
	queue_redraw()


func _on_swipe(d: Vector2i) -> void:
	if not is_playing():
		return
	match d:
		Vector2i.LEFT: _move(-1)
		Vector2i.RIGHT: _move(1)
		Vector2i.DOWN: soft_drop = true
		Vector2i.UP: _hard_drop()


func _start_hold(d: int) -> void:
	if not is_playing():
		return
	_move(d)
	_hold_dir = d
	_hold_t = DAS


func _stop_hold(d: int) -> void:
	if _hold_dir == d:
		_hold_dir = 0


func _game_start() -> void:
	if mode == "levels" and not puzzle.is_empty():
		hud.banner(BP.goal_text(puzzle).to_upper(), Tokens.ACCENT, 1.2)
	elif mode == Cup.MODE and cup.get("ok", false):
		hud.banner("CUP ATTEMPT %d / %d" % [int(cup.attempt), Cup.ATTEMPTS], Tokens.ACCENT, 1.0)


## Weekly Cup: the run counts for the week it started in, and the board gets the week's best.
func end_game(extra: Dictionary = {}) -> void:
	if state == State.OVER:
		return
	if mode == Cup.MODE and cup.get("ok", false):
		cup_result = Cup.record(str(cup.week), score)
		var lines: Array = extra.get("lines", [])
		lines.append(["Weekly Cup", "attempt %d of %d" % [int(cup.attempt), Cup.ATTEMPTS]])
		lines.append(["Cup best this week", cup_result.best])
		var left := Cup.attempts_left() if str(cup.week) == Cup.cup_for().key else 0
		lines.append(["Attempts left", str(left) if left > 0 else "none, new cup Monday"])
		extra["lines"] = lines
		extra["again_text"] = ("Next attempt (%d left)" % left) if left > 0 else "Back to the cup"
	# Team goals (framework/online crews): lines from Classic, Time and the Cup count for my team this week.
	if mode in TEAM_MODES and record_score and lines > 0 and Online.crew_id(game_id) != "":
		var mine := Online.crew_add(game_id, lines)
		var rl: Array = extra.get("lines", [])
		rl.append(["Team goal", "+%d lines (%d this week)" % [lines, mine]])
		extra["lines"] = rl
	super.end_game(extra)


func _cup_refused() -> void:
	UI.toast("All %d attempts used. A new cup starts Monday." % Cup.ATTEMPTS, "lock", Tokens.TEXT_MUTED)
	quit_to_menu()


## What GlobalBoards posts for this run: the cup posts the week's best attempt.
func board_value() -> int:
	if mode == Cup.MODE and not cup_result.is_empty():
		return maxi(score, int(cup_result.best))
	return score


## Play again in the cup uses the next attempt; with none left it goes back to the cup screen.
func restart() -> void:
	if mode == Cup.MODE and Cup.attempts_left() <= 0:
		UI.toast("All %d attempts used. A new cup starts Monday." % Cup.ATTEMPTS, "lock", Tokens.TEXT_MUTED)
		quit_to_menu()
		return
	super.restart()


func _update_info() -> void:
	if mode == "levels":
		hud.set_info("%d left" % (next_queue.size() + (1 if piece != "" else 0)), "blocks")
	elif mode == "time":
		hud.set_timer(time_left)
	else:
		hud.set_info("Lv %d" % speed_level, "bolt")


func _result_lines() -> Array:
	if mode == "levels":
		return [["Puzzle", str(puzzle.get("name", ""))], ["Blocks used", "%d (par %d)" % [pieces_used, int(puzzle.get("par", 0))]]]
	return [["Lines", lines], ["Level", speed_level], ["Best combo", "x%d" % maxi(0, best_combo)]]


# --- rendering ---------------------------------------------------------------

func _cell_center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell


func _block(p: Vector2, col: Color, alpha := 1.0, size_px := -1.0) -> void:
	var s := cell if size_px < 0 else size_px
	var r := Rect2(p + Vector2(1, 1), Vector2(s - 2, s - 2))
	draw_rect(r, Color(col.darkened(0.25), alpha))
	draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y - s * 0.12)), Color(col, alpha))
	draw_rect(Rect2(r.position + Vector2(s * 0.12, s * 0.12), Vector2(s * 0.3, s * 0.12)), Color(1, 1, 1, 0.35 * alpha))


func _draw() -> void:
	var top := Color(_bg[1]) if _bg.size() > 1 else Tokens.BG_TOP
	var bot := Color(_bg[0])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(view_size.x, 0), view_size, Vector2(0, view_size.y)]),
		PackedColorArray([top, top, bot, bot]))
	var board := Rect2(origin, Vector2(W, H) * cell)
	draw_rect(board.grow(8), Color(0, 0, 0, 0.35))
	draw_rect(board, Color(0.05, 0.06, 0.13, 0.85))
	for x in range(1, W):
		draw_line(origin + Vector2(x * cell, 0), origin + Vector2(x * cell, H * cell), Color(1, 1, 1, 0.04), 1)
	for y in range(1, H):
		draw_line(origin + Vector2(0, y * cell), origin + Vector2(W * cell, y * cell), Color(1, 1, 1, 0.04), 1)
	for y in H:
		var flash := clearing.has(y)
		for x in W:
			var v: int = grid[y][x]
			if v == -1:
				continue
			var p := origin + Vector2(x, y) * cell
			if flash:
				var k := 1.0 - clear_t / CLEAR_ANIM
				draw_rect(Rect2(p, Vector2(cell, cell)), Color(1, 1, 1, 1.0 - k))
			else:
				_block(p, Color(_colors[v]))
	if piece != "" and clearing.is_empty():
		var col := Color(_colors[SHAPES[piece].color])
		var gy := pos.y
		while _fits(cells, Vector2i(pos.x, gy + 1)):
			gy += 1
		for q in (cells if show_ghost else ([] as Array[Vector2i])):
			var gp := origin + Vector2(q + Vector2i(pos.x, gy)) * cell
			if q.y + gy >= 0:
				draw_rect(Rect2(gp + Vector2(3, 3), Vector2(cell - 6, cell - 6)), Color(col, 0.6), false, 3)
		for q in cells:
			if q.y + pos.y >= 0:
				_block(origin + Vector2(q + pos) * cell, col)
	_draw_next()


func _draw_next() -> void:
	var safe := Router.safe_margins()
	var y := 150.0 + safe.y
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(origin.x, y + 28), tr("NEXT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Tokens.TEXT_MUTED)
	var x := origin.x + 80.0
	var s := 22.0
	for i in mini(preview_n, next_queue.size()):
		var shp: Dictionary = SHAPES[next_queue[i]]
		var a := 1.0 if i == 0 else 0.55
		for q in shp.cells:
			_block(Vector2(x, y) + Vector2(q) * s, Color(_colors[shp.color]), a, s)
		x += s * 4.6
	var info := "Lines %d" % lines
	if mode == "levels" and not puzzle.is_empty():
		info = "#%d  %s" % [level, BP.goal_text(puzzle)]
	if combo > 0:
		info += "   Combo x%d" % combo
	draw_string(font, Vector2(origin.x + W * cell - 260, y + 28), tr(info), HORIZONTAL_ALIGNMENT_RIGHT, 260, 22, Tokens.TEXT)
