extends BaseGame
## Maze Runner. Grid-based maze chase. Mazelings patrol until they detect the
## player (path distance or line of sight), then chase with BFS. They lose
## interest when they can't see or reach the player for a while.

const LIVES := 3
const PLAYER_SPEED := 5.2
const BOOTS_SPEED := 8.0
const POWER_TIME := {"freeze": 4.0, "ghost": 5.0, "boots": 5.0, "magnet": 6.0}
const POWER_COLORS := {"freeze": "#7fe7ff", "ghost": "#e0c9ff", "boots": "#ffc93c", "magnet": "#ff5a7a"}
const POWER_ICONS := {"freeze": "pause", "ghost": "heart", "boots": "bolt", "magnet": "coin"}
const MAGNET_RADIUS := 3.2      # cells
const COMBO_WINDOW := 0.55      # seconds between coins to keep a combo going
const COMBO_STEP := 5           # every 5 chained coins adds x1 (up to x5)
const FLOOD_DELAY := 3.0        # seconds before the flood starts in Endless
const CATCH_DIST := 0.62
const TIME_TRIAL := 60.0

var data: Dictionary
var grid: Array
var player: GridKit.Mover
var enemies: Array[Dictionary] = []     # {m: Mover, kind, home, mode, alert, frozen}
var coins: Dictionary = {}
var stars_left: Array = []
var stars_got := 0
var treasures: Array = []
var powers: Dictionary = {}
var held := ""                          # stored power-up
var active := {"freeze": 0.0, "ghost": 0.0, "boots": 0.0, "magnet": 0.0}
var traps: Array = []                   # [{cell, phase}] spike tiles (see MazeLevels.traps)
var combo := 0
var combo_t := 0.0
var best_combo := 0
var flood_on := false                   # Endless: lava rises from the start
var flood_dist: Dictionary = {}         # cell -> path distance from the start
var flood_front := 0.0
var flood_delay := 0.0
var sections := 0                       # Endless: maze sections escaped
var lives := LIVES
var invuln := 0.0
var level_time := 0.0
var time_left := TIME_TRIAL
var mazes_cleared := 0
var cell := 40.0
var origin := Vector2.ZERO
var _world: Dictionary
var _action: TouchControls.ActionButton
var _tiles: Node2D   # cached floor + walls layer
var _dpad: Control
var _t := 0.0
var _colors: Array = []
var _sb_wall := StyleBoxFlat.new()
var _rebuild := 0


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_tiles = _TileLayer.new()
	_tiles.game = self
	_tiles.show_behind_parent = true
	add_child(_tiles)
	_colors = equipped("runner").get("colors", ["#ffc93c", "#8a5a3a"])
	input.swiped.connect(_on_dir)
	input.min_swipe_px = 30.0
	_action = TouchControls.ActionButton.new()
	_action.icon = "bolt"
	_action.custom_minimum_size = Vector2(150, 150)
	hud.place_control(_action, "right")
	_action.pressed.connect(use_power)
	if onscreen_controls_enabled():
		_dpad = TouchControls.DPad.new()
		_dpad.custom_minimum_size = Vector2(250, 250)
		_dpad.repeat_ms = 0
		_dpad.direction.connect(_on_dir)
		hud.place_control(_dpad, "left", Vector2(24, 24))


func _on_dir(d: Vector2i) -> void:
	if player and is_playing():
		player.want = d


func _game_reset() -> void:
	lives = LIVES
	mazes_cleared = 0
	sections = 0
	combo = 0
	best_combo = 0
	time_left = TIME_TRIAL
	_load()


func _level_number() -> int:
	if mode == "levels":
		return level
	if mode == "time":
		return 5 + mazes_cleared * 4
	if mode == "endless":
		return mini(100, 4 + sections * 3)
	return 20 + int(seed_value % 60)


func _load() -> void:
	if mode == "test":
		data = MazeLevels.test_level()
	else:
		var off := 0
		if mode == "daily":
			off = seed_value
		elif mode == "time":
			off = mazes_cleared * 977
		elif mode == "endless":
			off = int(seed_value % 100000) + sections * 7919   # a fresh section every time
		data = MazeLevels.build(_level_number(), off)
	grid = data.grid
	coins = data.coins.duplicate()
	stars_left = data.stars.duplicate()
	stars_got = 0
	treasures = data.treasures.duplicate()
	powers = data.powers.duplicate()
	traps = data.get("traps", []).duplicate()
	if mode != "endless" or sections == 0:
		held = ""
	for k in active:
		active[k] = 0.0
	level_time = 0.0
	_world = MazeLevels.world(maxi(1, _level_number()))
	player = GridKit.Mover.new(data.start)
	player.speed = PLAYER_SPEED
	enemies.clear()
	var roster: Array = data.enemies
	if difficulty == "easy" and roster.size() > 1:
		roster = roster.slice(0, ceili(roster.size() * 0.6))
	for e in roster:
		var m := GridKit.Mover.new(e.cell)
		m.speed = float(data.speed) * (1.25 if e.kind == "hunter" else 1.0) * float(diff(0.8, 1.0, 1.18))
		enemies.append({"m": m, "kind": e.kind, "home": e.cell, "mode": "patrol", "alert": 0.0})
	flood_on = mode == "endless"
	flood_front = -1.0
	flood_delay = FLOOD_DELAY
	flood_dist = GridKit.bfs(grid, data.start, func(t): return MazeLevels.player_blocked(t)).dist if flood_on else {}
	_layout()
	_update_info()
	queue_redraw()


func _layout() -> void:
	if grid.is_empty():
		return
	var safe := Router.safe_margins()
	var gw := (grid[0] as PackedInt32Array).size()
	var gh := grid.size()
	var top := 160.0 + safe.y
	var bottom := 290.0 + safe.w
	var avail := Vector2(view_size.x - 24.0, view_size.y - top - bottom)
	cell = floorf(minf(avail.x / gw, avail.y / gh))
	origin = Vector2((view_size.x - cell * gw) * 0.5, top + (avail.y - cell * gh) * 0.5)
	if _tiles:
		_tiles.queue_redraw()


func _on_resize() -> void:
	_layout()


func _game_start() -> void:
	if mode == "levels":
		hud.banner("MAZE %d · %s" % [level, _world.name.to_upper()], Color(_world.accent))
	elif mode == "endless":
		hud.banner("RUN! THE LAVA IS RISING", Color("#ff6b3d"))


## Endless: the lava front advances along path distance from the start,
## always slower than the runner (fair, but it never stops).
func flood_speed() -> float:
	var base: float = diff(1.25, 1.6, 2.05)
	return minf(base + sections * 0.12, PLAYER_SPEED * 0.65)


# --- power-ups -------------------------------------------------------------

func use_power() -> void:
	if not is_playing() or held == "":
		Audio.play("error", 1.3, -8.0)
		return
	active[held] = POWER_TIME[held]
	Achievements.add_stat(game_id, "powers_used")
	hud.banner(held.to_upper() + "!", Color(POWER_COLORS[held]), 0.6)
	fx.ring(_px(player.pos), Color(POWER_COLORS[held]), cell * 4)
	Audio.play("powerup")
	held = ""


# --- simulation ------------------------------------------------------------

func _player_can_enter(c: Vector2i) -> bool:
	return not MazeLevels.player_blocked(GridKit.at(grid, c))


func _enemy_can_enter(c: Vector2i) -> bool:
	return not MazeLevels.enemy_blocked(GridKit.at(grid, c))


func _game_update(delta: float) -> void:
	_t += delta
	level_time += delta
	invuln = maxf(0.0, invuln - delta)
	for k in active:
		active[k] = maxf(0.0, active[k] - delta)
	if mode == "time":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			end_game({"title": "Time up!", "lines": [["Mazes escaped", mazes_cleared]]})
			return
	combo_t -= delta
	if combo_t <= 0.0:
		combo = 0
	player.speed = BOOTS_SPEED if active.boots > 0.0 else PLAYER_SPEED
	if player.update(delta, _player_can_enter):
		_on_player_cell(player.cell)
	if state != State.PLAYING:
		return
	if active.magnet > 0.0:
		_magnet_pull()
	if _step_traps():
		return
	if flood_on and _step_flood(delta):
		return
	_step_enemies(delta)
	_update_info()
	queue_redraw()


func _on_player_cell(c: Vector2i) -> void:
	if coins.has(c):
		_take_coin(c)
	if stars_left.has(c):
		stars_left.erase(c)
		stars_got += 1
		add_score(100, _px(Vector2(c)), Tokens.ACCENT)
		fx.burst(_px(Vector2(c)), Tokens.ACCENT, 18, 260, 0)
		Audio.play("powerup")
	if treasures.has(c):
		treasures.erase(c)
		add_score(250, _px(Vector2(c)), Tokens.ACCENT)
		add_bonus_coins(5, _px(Vector2(c)))
		Achievements.add_stat(game_id, "treasures")
		hud.banner("SECRET TREASURE!", Tokens.ACCENT, 0.7)
		fx.burst(_px(Vector2(c)), Tokens.ACCENT, 26, 320)
	if powers.has(c):
		if held != "":
			active[held] = POWER_TIME[held]   # auto-use the old one rather than lose it
		held = powers[c]
		powers.erase(c)
		Audio.play("buy")
		fx.ring(_px(Vector2(c)), Color(POWER_COLORS[held]), cell * 2)
	if GridKit.at(grid, c) == MazeLevels.SECRET:
		fx.burst(_px(Vector2(c)), Color(_world.top), 6, 120, 0)
	if c == data.exit:
		_escape()


## Coin pickup with combo scoring: chained coins within COMBO_WINDOW raise the
## multiplier by 1 every COMBO_STEP coins (x1..x5).
func _take_coin(c: Vector2i) -> void:
	coins.erase(c)
	combo = combo + 1 if combo_t > 0.0 else 1
	combo_t = COMBO_WINDOW
	best_combo = maxi(best_combo, combo)
	var mult := combo_mult()
	add_score(10 * mult)
	if mult > 1:
		fx.float_text(_px(Vector2(c)), "x%d" % mult, Tokens.ACCENT, 22)
	if combo >= 10 and combo % 10 == 0:
		hud.banner("COMBO %d  ·  x%d" % [combo, mult], Tokens.ACCENT, 0.5)
	Audio.play("coin", 1.6 + minf(combo, 20) * 0.02, -10.0)


func combo_mult() -> int:
	return clampi(1 + (combo - 1) / COMBO_STEP, 1, 5) if combo > 0 else 1


func _magnet_pull() -> void:
	for c in coins.keys():
		if Vector2(c).distance_to(player.pos) <= MAGNET_RADIUS:
			fx.burst(_px(Vector2(c)), Color(POWER_COLORS.magnet), 4, 90, 0)
			_take_coin(c)


func trap_up(t: Dictionary) -> bool:
	return MazeLevels.trap_up(float(t.phase), level_time)


## Returns true if the run ended.
func _step_traps() -> bool:
	if invuln > 0.0 or active.ghost > 0.0:
		return false
	for t in traps:
		if trap_up(t) and Vector2(t.cell).distance_to(player.pos) < 0.42:
			_caught("Spikes!")
			return state == State.OVER
	return false


## Returns true if the run ended.
func _step_flood(delta: float) -> bool:
	if flood_delay > 0.0:
		flood_delay -= delta
		return false
	flood_front += flood_speed() * delta
	var pc := Vector2i(roundi(player.pos.x), roundi(player.pos.y))
	if float(flood_dist.get(pc, 9999)) <= flood_front - 0.35:
		Audio.play("hit")
		shake(16)
		fx.burst(_px(player.pos), Color("#ff6b3d"), 30, 380)
		end_game({"title": "Swept away!", "lines": [["Sections escaped", sections]]})
		return true
	return false


func _step_enemies(delta: float) -> void:
	var pc := Vector2i(roundi(player.pos.x), roundi(player.pos.y))
	var eb := func(t): return MazeLevels.enemy_blocked(t)
	for e in enemies:
		var m: GridKit.Mover = e.m
		if active.freeze > 0.0:
			continue
		e.alert = maxf(0.0, e.alert - delta)
		var arrived := m.update(delta, _enemy_can_enter)
		if arrived or m.dir == Vector2i.ZERO:
			_think(e, pc, eb)
		# Catch check
		if m.pos.distance_to(player.pos) < CATCH_DIST and invuln <= 0.0 and active.ghost <= 0.0:
			_caught()
			return


## Enemy decision at each cell centre.
func _think(e: Dictionary, pc: Vector2i, eb: Callable) -> void:
	var m: GridKit.Mover = e.m
	var sight := 6 + level / 20 + (3 if e.kind == "hunter" else 0) + int(diff(-2, 0, 2))
	var sees := GridKit.line_of_sight(grid, m.cell, pc, eb) and (m.cell - pc).length() <= sight + 2
	var near := false
	if e.kind != "sentry":
		var p := GridKit.path(grid, m.cell, pc, eb)
		near = not p.is_empty() and p.size() <= sight
	if sees or near:
		if e.mode != "chase":
			Audio.play("tick", 0.7, -6.0)
		e.mode = "chase"
		e.alert = 3.0
	elif e.alert <= 0.0:
		e.mode = "patrol"
	if e.mode == "chase":
		var step := GridKit.step_toward(grid, m.cell, pc, eb)
		m.want = step if step != Vector2i.ZERO else _wander(m)
	else:
		m.want = _wander(m)


func _wander(m: GridKit.Mover) -> Vector2i:
	var opts: Array[Vector2i] = []
	for d in GridKit.DIRS:
		if d != -m.dir and _enemy_can_enter(m.cell + d):
			opts.append(d)
	if opts.is_empty():
		return -m.dir
	# Prefer going straight to make patrols readable.
	if opts.has(m.dir) and rng.randf() < 0.6:
		return m.dir
	return opts[rng.randi() % opts.size()]


func _caught(why := "Caught!") -> void:
	lives -= 1
	combo = 0
	Audio.play("hit")
	shake(14)
	UI.haptic(80)
	fx.burst(_px(player.pos), Color(_colors[0]), 24, 360)
	if lives <= 0:
		end_game({"title": why})
		return
	hud.banner("%d LIVES LEFT" % lives if lives > 1 else "LAST LIFE!", Tokens.DANGER, 0.7)
	if mode != "endless":     # in Endless the start is under lava: stay put
		player.place(data.start)
	invuln = 2.0
	for e in enemies:
		e.m.place(e.home)
		e.mode = "patrol"
		e.alert = 0.0


func _escape() -> void:
	var time_bonus := maxi(0, int((float(data.par) - level_time) * 10.0))
	add_score(500 + time_bonus)
	Audio.play("levelup")
	fx.ring(_px(Vector2(data.exit)), Color(_world.accent), cell * 6)
	var stars := maxi(1, stars_got)
	if mode == "levels":
		Achievements.set_stat_max(game_id, "top_level", level)
		complete_level(stars, {"lines": [["Stars", "%d / 3" % stars_got], ["Time", "%ds (par %ds)" % [int(level_time), int(data.par)]], ["Time bonus", time_bonus]]})
	elif mode == "time":
		mazes_cleared += 1
		time_left += 15.0
		hud.banner("ESCAPED! +15s", Tokens.SUCCESS, 0.7)
		_load()
	elif mode == "endless":
		sections += 1
		mazes_cleared += 1
		Achievements.set_stat_max(game_id, "best_sections", sections)
		hud.banner("SECTION %d" % (sections + 1), Color(_world.accent), 0.7)
		_load()
	else:
		end_game({"title": "Escaped!", "won": true, "lines": [["Stars", "%d / 3" % stars_got]]})


func _update_info() -> void:
	if mode == "time":
		hud.set_timer(time_left)
	else:
		hud.set_lives(lives, 3)
	_action.icon = "bolt" if held == "" else POWER_ICONS[held]
	_action.color = Color(POWER_COLORS[held]) if held != "" else Color(0.4, 0.4, 0.5)
	_action.queue_redraw()


func _result_lines() -> Array:
	var out: Array = [["Coins left", coins.size()], ["Best coin combo", best_combo]]
	if mode == "endless":
		out.push_front(["Sections escaped", sections])
	return out


func _run_stats() -> Dictionary:
	Achievements.set_stat_max(game_id, "best_combo", best_combo)
	return {"mazes": mazes_cleared, "combo": best_combo, "sections": sections}


# --- rendering -----------------------------------------------------------------

func _px(c: Vector2) -> Vector2:
	return origin + (c + Vector2(0.5, 0.5)) * cell


func _draw() -> void:
	if grid.is_empty():
		return
	# Floor and walls are on _tiles (drawn behind, cached until the maze changes).
	if flood_on and flood_front > -0.5:
		var lava := Color("#ff6b3d")
		for c0 in flood_dist:
			var dd: float = flood_dist[c0]
			if dd <= flood_front + 0.5:
				var depth := clampf(flood_front + 0.5 - dd, 0.0, 1.0)
				var r0 := Rect2(origin + Vector2(c0) * cell, Vector2(cell, cell))
				draw_rect(r0, Color(lava, 0.35 + 0.4 * depth))
				if depth < 1.0 and not Settings.reduced_motion:
					draw_rect(Rect2(r0.position, Vector2(cell, 3)), Color("#ffc93c", 0.6 + 0.3 * sin(_t * 8.0 + dd)))
	for tr in traps:
		_draw_trap(tr)
	if active.magnet > 0.0:
		draw_arc(_px(player.pos), MAGNET_RADIUS * cell, 0, TAU, 40, Color(POWER_COLORS.magnet, 0.35), 2, true)
	for c in coins:
		draw_circle(_px(Vector2(c)), cell * 0.1, Color(_world.accent, 0.85))
	for c in stars_left:
		var p := _px(Vector2(c))
		var s := cell * (0.38 + 0.04 * sin(_t * 5.0))
		ArcadeIcon.paint(self, "star", Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), Tokens.ACCENT)
	for c in treasures:
		var p2 := _px(Vector2(c))
		draw_rect(Rect2(p2 - Vector2(cell * 0.32, cell * 0.22), Vector2(cell * 0.64, cell * 0.44)), Color("#a0612f"))
		draw_rect(Rect2(p2 - Vector2(cell * 0.32, cell * 0.22), Vector2(cell * 0.64, cell * 0.14)), Color("#ffc93c"))
	for c in powers:
		var p3 := _px(Vector2(c))
		var col := Color(POWER_COLORS[powers[c]])
		draw_circle(p3, cell * 0.34, Color(col, 0.25 + 0.1 * sin(_t * 6.0)))
		draw_circle(p3, cell * 0.22, col)
	# Exit portal
	var ex := _px(Vector2(data.exit))
	for k in 3:
		draw_arc(ex, cell * (0.2 + k * 0.12) + sin(_t * 4.0 + k) * 2.0, 0, TAU, 20, Color(_world.accent, 0.9 - k * 0.25), 3, true)
	# Enemies
	for e in enemies:
		_draw_enemy(e)
	# Player
	if invuln <= 0.0 or fmod(_t * 10.0, 2.0) < 1.3:
		_draw_player()


func _draw_trap(tr: Dictionary) -> void:
	var r := Rect2(origin + Vector2(tr.cell) * cell, Vector2(cell, cell)).grow(-cell * 0.12)
	var up := trap_up(tr)
	var tleft := MazeLevels.TRAP_PERIOD - fmod(level_time + float(tr.phase), MazeLevels.TRAP_PERIOD)
	var warn := not up and tleft < 0.45     # blink just before rising
	draw_rect(r, Color(0, 0, 0, 0.35))
	var steel := Color("#e9ecff") if up else (Tokens.DANGER if warn else Color(1, 1, 1, 0.25))
	for k in 3:
		var x0 := r.position.x + k * r.size.x / 3.0
		var w := r.size.x / 3.0
		var tip_y := r.position.y + (r.size.y * 0.1 if up else r.size.y * 0.7)
		draw_colored_polygon(PackedVector2Array([Vector2(x0, r.end.y), Vector2(x0 + w * 0.5, tip_y), Vector2(x0 + w, r.end.y)]), steel)


func _draw_player() -> void:
	var p := _px(player.pos)
	var r := cell * 0.38
	var bob := sin(_t * 12.0) * 1.5 if player.moving else 0.0
	if active.ghost > 0.0:
		draw_circle(p, r * 1.4, Color(POWER_COLORS.ghost, 0.3))
	if active.boots > 0.0:
		draw_arc(p, r * 1.3, 0, TAU, 16, Color(POWER_COLORS.boots, 0.6), 3, true)
	draw_circle(p + Vector2(0, 3), r, Color(0, 0, 0, 0.3))
	draw_circle(p + Vector2(0, bob), r, Color(_colors[0]))
	# Explorer hat
	draw_rect(Rect2(p + Vector2(-r * 1.1, -r * 0.75 + bob), Vector2(r * 2.2, r * 0.25)), Color(_colors[1]))
	draw_rect(Rect2(p + Vector2(-r * 0.6, -r * 1.25 + bob), Vector2(r * 1.2, r * 0.55)), Color(_colors[1]))
	var look := Vector2(player.dir) * r * 0.15
	for s in [-1.0, 1.0]:
		draw_circle(p + Vector2(s * r * 0.35, -r * 0.05 + bob) + look, r * 0.16, Color("#1b1b2b"))


func _draw_enemy(e: Dictionary) -> void:
	var m: GridKit.Mover = e.m
	var p := _px(m.pos)
	var r := cell * 0.4
	var chasing: bool = e.mode == "chase"
	var base := Color("#6c8cff") if e.kind == "walker" else (Color("#ff8f4a") if e.kind == "hunter" else Color("#3ad1c8"))
	var col := Tokens.DANGER if chasing else base
	if active.freeze > 0.0:
		col = Color("#bfefff")
	# Blob body with wavy skirt
	draw_circle(p + Vector2(0, -r * 0.1), r, col)
	var pts := PackedVector2Array([p + Vector2(-r, -r * 0.1)])
	for k in 7:
		var x := -r + k * r / 3.0
		pts.append(p + Vector2(x, r * 0.75 + (sin(_t * 10.0 + k) * 3.0 if k % 2 == 0 else -2.0)))
	pts.append(p + Vector2(r, -r * 0.1))
	draw_colored_polygon(pts, col)
	var look := (player.pos - m.pos).normalized() * r * 0.12 if chasing else Vector2(m.dir) * r * 0.12
	for s in [-1.0, 1.0]:
		var ep := p + Vector2(s * r * 0.38, -r * 0.2)
		draw_circle(ep, r * 0.24, Color.WHITE)
		draw_circle(ep + look, r * 0.12, Color("#1b1b2b"))
		if chasing:
			draw_line(ep + Vector2(-r * 0.25 * s, -r * 0.35), ep + Vector2(r * 0.15 * s, -r * 0.2), Color("#1b1b2b"), 3)
	if chasing:
		var font := ThemeDB.fallback_font
		draw_string(font, p + Vector2(-8, -r * 1.25), "!", HORIZONTAL_ALIGNMENT_CENTER, 16, int(cell * 0.6), Tokens.ACCENT)


## Static floor and walls, redrawn only when the maze or the layout changes
## (the maze never changes mid-level). Saves ~600 draw commands per frame.
func draw_tiles(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, view_size), Color(_world.floor).darkened(0.35) if _world else Tokens.BG_BOTTOM)
	if grid.is_empty():
		return
	var gw := (grid[0] as PackedInt32Array).size()
	var gh := grid.size()
	ci.draw_rect(Rect2(origin, Vector2(gw, gh) * cell), Color(_world.floor))
	var wall_c := Color(_world.wall)
	var top_c := Color(_world.top)
	for y in gh:
		var row: PackedInt32Array = grid[y]
		for x in gw:
			var t := row[x]
			if t == MazeLevels.FLOOR:
				continue
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			ci.draw_rect(r, wall_c)
			ci.draw_rect(Rect2(r.position, Vector2(cell, cell * 0.28)), top_c)
			if t == MazeLevels.SECRET:
				# Cracks: a readable hint for observant players.
				var c := r.get_center()
				ci.draw_line(c + Vector2(-cell * 0.3, -cell * 0.1), c + Vector2(0, cell * 0.1), Color(0, 0, 0, 0.55), 2)
				ci.draw_line(c + Vector2(0, cell * 0.1), c + Vector2(cell * 0.25, cell * 0.32), Color(0, 0, 0, 0.55), 2)
				ci.draw_line(c + Vector2(0, cell * 0.1), c + Vector2(cell * 0.2, -cell * 0.2), Color(0, 0, 0, 0.45), 2)


class _TileLayer:
	extends Node2D
	var game

	func _draw() -> void:
		game.draw_tiles(self)
