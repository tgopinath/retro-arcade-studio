extends BaseGame
## Gold Escape. Side-view treasure puzzle on a tile grid with gravity:
## run, climb ladders, swing on rope bars, dig temporary holes, dodge traps
## and outsmart guards who path-find over the same movement rules.

const GL := preload("res://games/gold_escape/gold_levels.gd")
const RUN_SPEED := 4.2
const FALL_SPEED := 8.0
const HOLE_TIME := 6.0
const STUCK_TIME := 3.2
const CRUMBLE_DELAY := 0.45
const CRUMBLE_BACK := 5.0
const LIVES := 3
const TIME_ATTACK := 120.0

var data: Dictionary
var grid: Array
var player: Dictionary = {}           # actor: {cell, pos, target, speed, facing}
var guards: Array[Dictionary] = []    # actor + {stuck, home, think}
var gold: Dictionary = {}
var gems: Dictionary = {}             # gems still hidden inside bricks
var loose_gems: Dictionary = {}       # revealed gems lying in holes
var holes: Dictionary = {}            # cell -> time left before refill
var crumbling: Dictionary = {}        # cell -> {t, gone}
var lives := LIVES
var deaths := 0
var invuln := 0.0
var level_time := 0.0
var time_left := TIME_ATTACK
var levels_cleared := 0
var level_n := 1
var cell := 48.0
var origin := Vector2.ZERO
var _world: Dictionary
var _stick: TouchControls.Joystick
var _dig_btn: TouchControls.ActionButton
var _swipe_dir := Vector2i.ZERO
var _colors: Array = []
var _t := 0.0


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_colors = equipped("hunter").get("colors", ["#ffc93c", "#8a5a3a"])
	_stick = TouchControls.Joystick.new()
	_stick.custom_minimum_size = Vector2(280, 280)
	hud.place_control(_stick, "left", Vector2(20, 20))
	_dig_btn = TouchControls.ActionButton.new()
	_dig_btn.icon = "down"
	_dig_btn.color = Tokens.ACCENT
	_dig_btn.custom_minimum_size = Vector2(180, 180)
	hud.place_control(_dig_btn, "right", Vector2(40, 50))
	_dig_btn.pressed.connect(dig)
	input.swiped.connect(_on_swipe)
	input.min_swipe_px = 30.0


func _on_swipe(d: Vector2i) -> void:
	if is_playing():
		_swipe_dir = d


func _game_reset() -> void:
	lives = LIVES
	deaths = 0
	levels_cleared = 0
	time_left = TIME_ATTACK
	level_n = level if mode == "levels" else (1 if mode == "time" else 10 + int(seed_value % 60))
	_load()


func _load() -> void:
	data = GL.test_level() if mode == "test" else GL.build(level_n, seed_value if mode == "daily" else 0)
	grid = data.grid
	gold = data.gold.duplicate()
	gems = data.gems.duplicate()
	loose_gems.clear()
	holes.clear()
	crumbling.clear()
	level_time = 0.0
	_world = GL.world(maxi(1, level_n))
	player = _actor(data.start, RUN_SPEED)
	guards.clear()
	for gc in data.guards:
		var a := _actor(gc, float(data.guard_speed))
		a["stuck"] = 0.0
		a["home"] = gc
		a["think"] = 0.0
		guards.append(a)
	invuln = 1.5
	_swipe_dir = Vector2i.ZERO
	_layout()
	_update_info()
	queue_redraw()


func _actor(c: Vector2i, spd: float) -> Dictionary:
	return {"cell": c, "pos": Vector2(c), "target": c, "speed": spd, "facing": 1}


func _layout() -> void:
	var safe := Router.safe_margins()
	var top := 150.0 + safe.y
	var bottom := 320.0 + safe.w
	cell = floorf(minf((view_size.x - 16.0) / GL.W, (view_size.y - top - bottom) / GL.H))
	origin = Vector2((view_size.x - cell * GL.W) * 0.5, top + (view_size.y - top - bottom - cell * GL.H) * 0.5)


func _on_resize() -> void:
	_layout()


func _game_start() -> void:
	if mode != "test":
		hud.banner("LEVEL %d · %s" % [level_n, _world.name.to_upper()], Color(_world.accent))


# --- movement ----------------------------------------------------------------

## Cells occupied by trapped guards count as floor for the player.
func _guard_floor() -> Dictionary:
	var out := {}
	for gd in guards:
		if gd.stuck > 0.0:
			out[gd.cell] = true
	return out


func _desired() -> Vector2i:
	if _stick.direction != Vector2i.ZERO:
		_swipe_dir = Vector2i.ZERO
		return _stick.direction
	for pair in [["game_up", Vector2i.UP], ["game_down", Vector2i.DOWN], ["game_left", Vector2i.LEFT], ["game_right", Vector2i.RIGHT]]:
		if Input.is_action_pressed(pair[0]):
			return pair[1]
	return _swipe_dir


## Advances an actor; returns true when it reaches a new cell.
func _advance(a: Dictionary, delta: float, falling: bool) -> bool:
	var tgt := Vector2(a.target)
	var spd: float = FALL_SPEED if falling else a.speed
	var to: Vector2 = tgt - a.pos
	var step := spd * delta
	if to.length() <= step:
		a.pos = tgt
		var moved: bool = a.cell != a.target
		a.cell = a.target
		return moved
	a.pos += to.normalized() * step
	return false


func _step_player(delta: float) -> void:
	var p := player
	var extra := _guard_floor()
	if p.pos == Vector2(p.target):
		var opts := GL.moves(grid, p.cell, extra)
		var falling := not GL.supported(grid, p.cell, extra)
		if falling:
			if not opts.is_empty():
				p.target = opts[0]
		else:
			var d := _desired()
			if d.x != 0:
				p.facing = d.x
			var n: Vector2i = p.cell + d
			if d != Vector2i.ZERO and opts.has(n):
				p.target = n
			elif _swipe_dir != Vector2i.ZERO and not opts.has(p.cell + _swipe_dir):
				_swipe_dir = Vector2i.ZERO      # swipe-walk stops at walls
	var fall: bool = p.target.y > p.cell.y and not GL.supported(grid, p.cell, extra)
	if _advance(p, delta, fall):
		_on_player_cell(p.cell)


func _on_player_cell(c: Vector2i) -> void:
	if gold.has(c):
		gold.erase(c)
		add_score(100, _px(Vector2(c)), Tokens.ACCENT)
		fx.burst(_px(Vector2(c)), Tokens.ACCENT, 14, 220, 300)
		Audio.play("coin")
		Achievements.add_stat(game_id, "gold")
		if gold.is_empty():
			hud.banner("ALL GOLD! TO THE DOOR!", Tokens.SUCCESS, 0.8)
			Audio.play("levelup")
	if loose_gems.has(c):
		loose_gems.erase(c)
		add_score(250, _px(Vector2(c)), Color("#b46cff"))
		add_bonus_coins(3, _px(Vector2(c)))
		Achievements.add_stat(game_id, "gems")
	if GridKit.at(grid, c) == GL.SPIKES and invuln <= 0.0:
		_die("Spikes!")
		return
	var below := c + Vector2i.DOWN
	if GridKit.at(grid, below) == GL.CRUMBLE and not crumbling.has(below):
		crumbling[below] = {"t": CRUMBLE_DELAY, "gone": false}
		Audio.play("tick", 0.6, -6.0)
	if c == data.exit and gold.is_empty():
		_level_clear()


func dig() -> void:
	if not is_playing() or player.pos != Vector2(player.target):
		return
	var c: Vector2i = player.cell
	if not GL.supported(grid, c, _guard_floor()):
		return
	var side: Vector2i = c + Vector2i(player.facing, 0)
	var d: Vector2i = side + Vector2i.DOWN
	if GridKit.at(grid, d) != GL.BRICK or GL.solid(GridKit.at(grid, side)) or GridKit.at(grid, side) == GL.LADDER:
		Audio.play("error", 1.4, -8.0)
		return
	for gd in guards:
		if gd.cell == side:
			return
	GridKit.set_tile(grid, d, GL.EMPTY)
	holes[d] = HOLE_TIME
	Achievements.add_stat(game_id, "digs")
	Audio.play("hit", 1.6, -4.0)
	fx.burst(_px(Vector2(d)), Color(_world.brick), 12, 180, 400)
	if gems.has(d):
		gems.erase(d)
		loose_gems[d] = true
		hud.banner("HIDDEN GEM!", Color("#b46cff"), 0.5)


# --- loop --------------------------------------------------------------------

func _game_update(delta: float) -> void:
	_t += delta
	level_time += delta
	invuln = maxf(0.0, invuln - delta)
	if mode == "time":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			end_game({"title": "Time up!", "lines": [["Levels escaped", levels_cleared]]})
			return
	_step_player(delta)
	if state != State.PLAYING:
		return
	_step_world(delta)
	if state != State.PLAYING:
		return
	_step_guards(delta)
	_update_info()
	queue_redraw()


func _step_world(delta: float) -> void:
	for h in holes.keys():
		holes[h] -= delta
		if holes[h] <= 0.0:
			holes.erase(h)
			GridKit.set_tile(grid, h, GL.BRICK)
			loose_gems.erase(h)
			if player.cell == h or Vector2i(player.target) == h:
				_die("Buried!")
				return
			for gd in guards:
				if gd.cell == h:
					add_score(150, _px(Vector2(h)), Tokens.SECONDARY)
					Achievements.add_stat(game_id, "trapped")
					_respawn_guard(gd)
	for c in crumbling.keys():
		var cr: Dictionary = crumbling[c]
		cr.t -= delta
		if not cr.gone and cr.t <= 0.0:
			cr.gone = true
			cr.t = CRUMBLE_BACK
			GridKit.set_tile(grid, c, GL.EMPTY)
			fx.burst(_px(Vector2(c)), Color(_world.brick), 14, 200, 500)
			Audio.play("hit", 0.8, -4.0)
		elif cr.gone and cr.t <= 0.0:
			if player.cell != c:
				GridKit.set_tile(grid, c, GL.CRUMBLE)
				crumbling.erase(c)


func _step_guards(delta: float) -> void:
	var pc: Vector2i = player.cell
	for gd in guards:
		if gd.stuck > 0.0:
			gd.stuck -= delta
			if gd.stuck <= 0.0:
				# Climb out of the hole.
				var up: Vector2i = gd.cell + Vector2i.UP
				if not GL.solid(GridKit.at(grid, up)):
					gd.target = up
			continue
		if gd.pos == Vector2(gd.target):
			var extra := {}
			var falling := not GL.supported(grid, gd.cell)
			var opts := GL.moves(grid, gd.cell, extra)
			if falling:
				if not opts.is_empty():
					gd.target = opts[0]
			else:
				gd.target = _guard_step(gd, pc, opts)
		var fall: bool = gd.target.y > gd.cell.y and not GL.supported(grid, gd.cell)
		if _advance(gd, delta, fall):
			if holes.has(gd.cell) and gd.stuck <= 0.0:
				gd.stuck = STUCK_TIME
				Audio.play("bounce", 0.6)
				add_score(50)
		if gd.pos.distance_to(player.pos) < 0.6 and invuln <= 0.0 and gd.stuck <= 0.0:
			_die("Caught!")
			return


## Guards follow the shortest legal route to the player; they hesitate a
## little so they're beatable, and wander when no route exists.
func _guard_step(gd: Dictionary, pc: Vector2i, opts: Array[Vector2i]) -> Vector2i:
	if opts.is_empty():
		return gd.cell
	var r: Dictionary = GL.reach(grid, gd.cell)
	if r.dist.has(pc) and rng.randf() > 0.12:
		var c := pc
		while r.prev.has(c) and r.prev[c] != gd.cell:
			c = r.prev[c]
		if opts.has(c):
			if c.x != gd.cell.x:
				gd.facing = signi(c.x - gd.cell.x)
			return c
	return opts[rng.randi() % opts.size()]


func _respawn_guard(gd: Dictionary) -> void:
	var top := Vector2i(rng.randi_range(1, GL.W - 2), 0)
	gd.cell = top
	gd.pos = Vector2(top)
	gd.target = top
	gd.stuck = 0.0


func _die(why: String) -> void:
	lives -= 1
	deaths += 1
	Audio.play("hit")
	shake(14)
	UI.haptic(80)
	fx.burst(_px(player.pos), Color(_colors[0]), 22, 320)
	if lives <= 0:
		end_game({"title": why})
		return
	hud.banner(why.to_upper() + "  %d LEFT" % lives, Tokens.DANGER, 0.7)
	player = _actor(data.start, RUN_SPEED)
	invuln = 2.0


func _level_clear() -> void:
	var par: float = data.par
	var bonus := 1000 + maxi(0, int((par - level_time) * 20.0))
	add_score(bonus)
	Audio.play("levelup")
	fx.ring(_px(Vector2(data.exit)), Color(_world.accent), cell * 5)
	var stars := 1 + (1 if deaths == 0 else 0) + (1 if level_time <= par else 0)
	if mode == "levels":
		Achievements.set_stat_max(game_id, "top_level", level_n)
		complete_level(stars, {"lines": [["Time", "%ds (par %ds)" % [int(level_time), int(par)]], ["Lives lost", deaths]]})
	elif mode == "time":
		levels_cleared += 1
		level_n += 1
		time_left += 30.0
		hud.banner("ESCAPED! +30s", Tokens.SUCCESS, 0.7)
		_load()
	else:
		end_game({"title": "Escaped!", "won": true})


func _update_info() -> void:
	if mode == "time":
		hud.set_info("%ds" % ceili(time_left))
	else:
		hud.set_info("Gold %d" % gold.size())


func _result_lines() -> Array:
	return [["Level", level_n], ["Gold left", gold.size()]]


# --- rendering -----------------------------------------------------------------

func _px(c: Vector2) -> Vector2:
	return origin + (c + Vector2(0.5, 0.5)) * cell


func _draw() -> void:
	var w := _world if not _world.is_empty() else GL.WORLDS[0]
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(w.sky).darkened(0.3))
	if grid.is_empty():
		return
	var area := Rect2(origin, Vector2(GL.W, GL.H) * cell)
	draw_rect(area, Color(w.sky))
	for k in 6:
		draw_circle(area.position + Vector2(area.size.x * (k * 0.19 + 0.05), area.size.y * 0.3 + (k % 2) * 80), cell * 2.2, Color(1, 1, 1, 0.03))
	for y in GL.H:
		for x in GL.W:
			var c := Vector2i(x, y)
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			var t := GridKit.at(grid, c)
			if t == GL.BRICK or t == GL.CRUMBLE:
				var bc := Color(w.brick)
				draw_rect(r, bc.darkened(0.25))
				draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(cell * 0.5 - 3, cell * 0.5 - 3)), bc)
				draw_rect(Rect2(r.position + Vector2(cell * 0.5 + 1, 2), Vector2(cell * 0.5 - 3, cell * 0.5 - 3)), bc)
				draw_rect(Rect2(r.position + Vector2(2, cell * 0.5 + 1), Vector2(cell * 0.3 - 3, cell * 0.5 - 3)), bc)
				draw_rect(Rect2(r.position + Vector2(cell * 0.3 + 1, cell * 0.5 + 1), Vector2(cell * 0.7 - 3, cell * 0.5 - 3)), bc)
				if t == GL.CRUMBLE:
					var shakey := (sin(_t * 40.0) * 2.0) if crumbling.has(c) else 0.0
					draw_line(r.position + Vector2(cell * 0.2 + shakey, cell * 0.1), r.position + Vector2(cell * 0.5, cell * 0.6), Color(0, 0, 0, 0.6), 3)
					draw_line(r.position + Vector2(cell * 0.5, cell * 0.6), r.position + Vector2(cell * 0.85, cell * 0.35), Color(0, 0, 0, 0.6), 3)
				if gems.has(c) and fmod(_t, 3.0) < 0.15:
					draw_circle(r.get_center(), cell * 0.08, Color(1, 1, 1, 0.8))   # a faint glint hints at hidden gems
			elif t == GL.STONE:
				draw_rect(r, Color(w.stone))
				draw_rect(Rect2(r.position, Vector2(cell, cell * 0.2)), Color(w.stone).lightened(0.2))
			elif t == GL.LADDER:
				draw_line(r.position + Vector2(cell * 0.22, 0), r.position + Vector2(cell * 0.22, cell), Color("#a8743a"), 4)
				draw_line(r.position + Vector2(cell * 0.78, 0), r.position + Vector2(cell * 0.78, cell), Color("#a8743a"), 4)
				for k in 3:
					draw_line(r.position + Vector2(cell * 0.22, cell * (0.2 + k * 0.3)), r.position + Vector2(cell * 0.78, cell * (0.2 + k * 0.3)), Color("#c98f4a"), 4)
			elif t == GL.BAR:
				draw_line(r.position + Vector2(0, cell * 0.2), r.position + Vector2(cell, cell * 0.2), Color("#e9dcc0"), 4)
				draw_circle(r.position + Vector2(cell * 0.5, cell * 0.2), 3, Color("#c9b28a"))
			elif t == GL.SPIKES:
				for k in 3:
					var bx := r.position.x + cell * (0.1 + k * 0.3)
					draw_colored_polygon(PackedVector2Array([Vector2(bx, r.end.y), Vector2(bx + cell * 0.15, r.end.y - cell * 0.5), Vector2(bx + cell * 0.3, r.end.y)]), Color("#e9ecff"))
			if holes.has(c):
				var k2: float = holes[c] / HOLE_TIME
				draw_rect(r, Color(0, 0, 0, 0.45))
				draw_rect(Rect2(r.position + Vector2(0, cell * k2), Vector2(cell, cell * (1.0 - k2))), Color(w.brick, 0.35))   # refilling
	# Door
	var dp := _px(Vector2(data.exit))
	var open := gold.is_empty()
	var door := Rect2(dp - Vector2(cell * 0.36, cell * 0.5), Vector2(cell * 0.72, cell))
	draw_rect(door, Color(w.accent) if open else Color("#5a5f72"))
	draw_rect(door.grow(-5), Color(w.sky).darkened(0.4) if open else Color("#3a3f52"))
	if open:
		draw_arc(dp, cell * 0.6 + sin(_t * 5.0) * 3.0, 0, TAU, 20, Color(w.accent, 0.6), 3, true)
	else:
		ArcadeIcon.paint(self, "lock", Rect2(dp - Vector2(cell, cell) * 0.2, Vector2(cell, cell) * 0.4), Color("#d9dce8"))
	for c in gold:
		var gp := _px(Vector2(c)) + Vector2(0, cell * 0.2)
		for k in 3:
			draw_circle(gp + Vector2((k - 1) * cell * 0.15, -k % 2 * cell * 0.12), cell * 0.14, Color("#ffc93c"))
			draw_circle(gp + Vector2((k - 1) * cell * 0.15 - 2, -k % 2 * cell * 0.12 - 2), cell * 0.05, Color(1, 1, 1, 0.6))
	for c in loose_gems:
		var gp2 := _px(Vector2(c))
		ArcadeIcon.paint(self, "star", Rect2(gp2 - Vector2(cell, cell) * 0.25, Vector2(cell, cell) * 0.5), Color("#b46cff"))
	for gd in guards:
		_draw_guard(gd)
	if invuln <= 0.0 or fmod(_t * 12.0, 2.0) < 1.2:
		_draw_hunter()


func _draw_hunter() -> void:
	var p := _px(player.pos)
	var r := cell * 0.32
	var on_ladder := GridKit.at(grid, player.cell) == GL.LADDER
	var on_bar := GridKit.at(grid, player.cell) == GL.BAR
	var f: float = player.facing
	var swing := sin(_t * 14.0) * 4.0 if player.pos != Vector2(player.target) else 0.0
	draw_rect(Rect2(p + Vector2(-r * 0.7, -r * 0.2), Vector2(r * 1.4, r * 1.1)), Color(_colors[1]))      # body
	draw_line(p + Vector2(-r * 0.4, r * 0.9), p + Vector2(-r * 0.4 + swing, r * 1.5), Color(_colors[1]).darkened(0.3), 5)
	draw_line(p + Vector2(r * 0.4, r * 0.9), p + Vector2(r * 0.4 - swing, r * 1.5), Color(_colors[1]).darkened(0.3), 5)
	if on_bar or on_ladder:
		draw_line(p + Vector2(-r * 0.6, -r * 0.1), p + Vector2(-r * 0.7, -r * 1.3), Color("#ffd9b8"), 4)
		draw_line(p + Vector2(r * 0.6, -r * 0.1), p + Vector2(r * 0.7, -r * 1.3), Color("#ffd9b8"), 4)
	draw_circle(p + Vector2(0, -r * 0.6), r * 0.55, Color("#ffd9b8"))
	draw_circle(p + Vector2(r * 0.2 * f, -r * 0.65), r * 0.1, Color("#1b1b2b"))
	draw_rect(Rect2(p + Vector2(-r * 0.9, -r * 1.05), Vector2(r * 1.8, r * 0.22)), Color(_colors[0]))     # hat brim
	draw_rect(Rect2(p + Vector2(-r * 0.5, -r * 1.4), Vector2(r * 1.0, r * 0.4)), Color(_colors[0]))


func _draw_guard(gd: Dictionary) -> void:
	var p := _px(gd.pos)
	var r := cell * 0.34
	var col := Color("#8a93b8") if gd.stuck <= 0.0 else Color("#5a5f72")
	draw_rect(Rect2(p + Vector2(-r, -r), Vector2(r * 2, r * 2)), col)
	draw_rect(Rect2(p + Vector2(-r, -r), Vector2(r * 2, r * 0.4)), col.lightened(0.2))
	var f: float = gd.facing
	for s in [-1.0, 1.0]:
		draw_circle(p + Vector2(s * r * 0.4 + f * 3, -r * 0.15), r * 0.18, Color("#ff5a5a") if gd.stuck <= 0.0 else Color("#7fe7ff"))
	if gd.stuck > 0.0:
		var font := ThemeDB.fallback_font
		draw_string(font, p + Vector2(-20, -r * 1.3), "zz", HORIZONTAL_ALIGNMENT_CENTER, 40, int(cell * 0.4), Color.WHITE)
