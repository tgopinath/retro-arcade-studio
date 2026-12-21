extends BaseGame
## Maze Runner. Grid-based maze chase. Mazelings patrol until they detect the
## player (path distance or line of sight), then chase with BFS. They lose
## interest when they can't see or reach the player for a while.

const LIVES := 3
const PLAYER_SPEED := 5.2
const BOOTS_SPEED := 8.0
## Seconds each power lasts. Bomb: how long struck mazelings stay stunned.
## Dash is instant. Shield lasts until it saves you once (or runs out).
## v1.3: Slow (mazelings at half speed), Heart (+1 life), Key (opens a secret
## wall that shortcuts to the exit), Coin rain (refills nearby floor with
## coins) and Reverse (mazelings flee; touching one sends it home for points).
const POWER_TIME := {"freeze": 4.0, "ghost": 5.0, "boots": 5.0, "magnet": 6.0, "shield": 12.0,
	"xray": 6.0, "doubler": 8.0, "decoy": 5.0, "bomb": 4.0, "dash": 0.0,
	"slow": 8.0, "heart": 0.0, "key": 0.0, "coinrain": 0.0, "reverse": 6.0}
const POWER_COLORS := {"freeze": "#7fe7ff", "ghost": "#e0c9ff", "boots": "#ffc93c", "magnet": "#ff5a7a",
	"shield": "#5ee38a", "xray": "#9ff7ff", "doubler": "#ffe08a", "decoy": "#ff9ad5", "bomb": "#ff7b3d", "dash": "#ffffff",
	"slow": "#8fb4ff", "heart": "#ff4f7b", "key": "#ffd23c", "coinrain": "#f7e26b", "reverse": "#c08cff"}
const POWER_ICONS := {"freeze": "pause", "ghost": "heart", "boots": "bolt", "magnet": "coin",
	"shield": "lock", "xray": "info", "doubler": "gift", "decoy": "help", "bomb": "bomb", "dash": "right",
	"slow": "down", "heart": "heart", "key": "brick", "coinrain": "medal", "reverse": "restart"}
const POWER_NAMES := {"xray": "X-RAY", "coinrain": "COIN RAIN", "heart": "EXTRA LIFE", "key": "SECRET KEY", "slow": "SLOW-MO"}
const INSTANT_POWERS := ["bomb", "dash", "heart", "key", "coinrain"]   # take effect at once, no timer
const SLOW_ENEMY := 0.5         # Slow: mazeling speed multiplier
const MAX_LIVES := 5            # Heart can't raise lives above this
const HEART_TIME := 10.0        # Heart in Time trial: seconds added instead of a life
const RAIN_COINS := 16          # Coin rain: how many coins fall
const REVERSE_SCORE := 200      # Reverse: points for tagging a fleeing mazeling
const BOMB_RADIUS := 3.5        # cells
const DASH_CELLS := 4
## Runner passives (one per skin). Daily always uses Scout's so it stays fair.
const ABILITIES := ["scout", "ranger", "mystic", "blaze"]
const RANGER_SPEED := 1.12      # Swift: run speed multiplier
const MYSTIC_POWER := 1.5       # Long charm: power-up duration multiplier
const BLAZE_COMBO := 1.6        # Hot streak: combo window multiplier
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
var active := {"freeze": 0.0, "ghost": 0.0, "boots": 0.0, "magnet": 0.0, "shield": 0.0, "xray": 0.0, "doubler": 0.0, "decoy": 0.0,
	"slow": 0.0, "reverse": 0.0}
var key_walls: Array[Vector2i] = []     # walls opened by the Key this maze
var tagged := 0                         # mazelings tagged while Reverse was on (this run)
var ability := ""                       # runner passive in effect ("" in test mode)
var decoy_cell := Vector2i.ZERO
var xray_route: Array[Vector2i] = []    # path to the exit shown while X-ray is on
var _xray_from := Vector2i(-99, -99)
var pads: Dictionary = {}               # teleporter cell -> partner cell
var teleports := 0                      # hops this run
var _tp_lock := Vector2i(-99, -99)      # pad just arrived on (no instant bounce back)
var _facing := Vector2i.RIGHT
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
	ability = resolve_ability()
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


## The passive in effect: none in automated test mazes, Scout's in Daily
## (everyone owns Scout, so the daily board stays fair), else the equipped runner's.
func resolve_ability() -> String:
	if mode == "test":
		return ""
	if mode == "daily":
		return "scout"
	var id := str(equipped("runner").get("id", "scout"))
	return id if ABILITIES.has(id) else "scout"


func run_speed() -> float:
	return (BOOTS_SPEED if active.boots > 0.0 else PLAYER_SPEED) * (RANGER_SPEED if ability == "ranger" else 1.0)


func power_time(kind: String) -> float:
	return float(POWER_TIME[kind]) * (MYSTIC_POWER if ability == "mystic" else 1.0)


func combo_window() -> float:
	return COMBO_WINDOW * (BLAZE_COMBO if ability == "blaze" else 1.0)


func _on_dir(d: Vector2i) -> void:
	if player and is_playing():
		player.want = d


func _game_reset() -> void:
	lives = LIVES
	mazes_cleared = 0
	sections = 0
	combo = 0
	best_combo = 0
	teleports = 0
	tagged = 0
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
	var off := 0
	if mode == "test":
		data = MazeLevels.test_level()
	else:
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
	if mode != "test":
		var bonus := MazeLevels.extra_powers(data, _level_number(), off)
		for c in bonus:
			powers[c] = bonus[c]
			coins.erase(c)
	key_walls.clear()
	traps = data.get("traps", []).duplicate()
	if mode != "endless" or sections == 0:
		held = ""
	if ability == "scout" and held == "":
		held = "freeze"        # Lucky start
	for k in active:
		active[k] = 0.0
	xray_route.clear()
	_xray_from = Vector2i(-99, -99)
	pads = MazeLevels.pad_map(data.get("teleports", []))
	_tp_lock = Vector2i(-99, -99)
	level_time = 0.0
	_world = MazeLevels.world(maxi(1, _level_number()))
	player = GridKit.Mover.new(data.start)
	player.speed = run_speed()
	enemies.clear()
	var roster: Array = data.enemies
	if difficulty == "easy" and roster.size() > 1:
		roster = roster.slice(0, ceili(roster.size() * 0.6))
	for e in roster:
		var m := GridKit.Mover.new(e.cell)
		m.speed = float(data.speed) * (1.25 if e.kind == "hunter" else 1.0) * float(diff(0.8, 1.0, 1.18))
		enemies.append({"m": m, "kind": e.kind, "home": e.cell, "mode": "patrol", "alert": 0.0, "stun": 0.0})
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
	var kind := held
	held = ""
	Achievements.add_stat(game_id, "powers_used")
	hud.banner(str(POWER_NAMES.get(kind, kind.to_upper())) + "!", Color(POWER_COLORS[kind]), 0.6)
	fx.ring(_px(player.pos), Color(POWER_COLORS[kind]), cell * 4)
	Audio.play("powerup")
	_activate(kind)


## Starts a power's effect (timed powers set their timer; bomb and dash act now).
func _activate(kind: String) -> void:
	match kind:
		"bomb":
			_bomb()
		"dash":
			_dash()
		"decoy":
			decoy_cell = player.cell
			active.decoy = power_time(kind)
		"heart":
			_heart()
		"key":
			_open_key_wall()
		"coinrain":
			_coin_rain()
		_:
			active[kind] = power_time(kind)


## Heart: one more life (up to MAX_LIVES). Time trial has no lives, so it adds time.
func _heart() -> void:
	if mode == "time":
		time_left += HEART_TIME
		fx.float_text(_px(player.pos), "+%ds" % int(HEART_TIME), Color(POWER_COLORS.heart), 26)
		return
	if lives >= MAX_LIVES:
		add_score(100, _px(player.pos), Color(POWER_COLORS.heart))
		return
	lives += 1
	fx.float_text(_px(player.pos), "+1 LIFE", Color(POWER_COLORS.heart), 26)


## Key: opens the wall that cuts the most off the runner's route to the exit.
## The opened wall becomes a secret passage: the runner can use it, mazelings
## can't. Returns the opened cell, or (-1, -1) if no wall shortens the route
## (then it scores a small bonus instead).
func _open_key_wall() -> Vector2i:
	var pb := func(t): return MazeLevels.player_blocked(t)
	var from_p: Dictionary = GridKit.bfs(grid, player.cell, pb).dist
	var from_e: Dictionary = GridKit.bfs(grid, data.exit, pb).dist
	var now: int = int(from_p.get(data.exit, 99999))
	var best := Vector2i(-1, -1)
	var best_len := now
	var gh := grid.size()
	var gw := (grid[0] as PackedInt32Array).size()
	for y in range(1, gh - 1):
		for x in range(1, gw - 1):
			var c := Vector2i(x, y)
			if GridKit.at(grid, c) != MazeLevels.WALL:
				continue
			for pair in [[Vector2i.LEFT, Vector2i.RIGHT], [Vector2i.UP, Vector2i.DOWN]]:
				var a: Vector2i = c + pair[0]
				var b: Vector2i = c + pair[1]
				if not (from_p.has(a) and from_e.has(b)) and not (from_p.has(b) and from_e.has(a)):
					continue
				var via := mini(int(from_p.get(a, 99999)) + 2 + int(from_e.get(b, 99999)), int(from_p.get(b, 99999)) + 2 + int(from_e.get(a, 99999)))
				if via < best_len:
					best_len = via
					best = c
	if best.x < 0:
		add_score(100, _px(player.pos), Color(POWER_COLORS.key))
		return best
	GridKit.set_tile(grid, best, MazeLevels.SECRET)
	key_walls.append(best)
	_xray_from = Vector2i(-99, -99)
	fx.burst(_px(Vector2(best)), Color(POWER_COLORS.key), 22, 260)
	fx.ring(_px(Vector2(best)), Color(POWER_COLORS.key), cell * 2)
	if _tiles:
		_tiles.queue_redraw()
	return best


## Coin rain: fresh coins on the nearest open floor cells around the runner.
## If there's no room left, it pays a few bonus coins instead. Returns coins placed.
func _coin_rain() -> int:
	var eb := func(t): return MazeLevels.enemy_blocked(t)
	var dist: Dictionary = GridKit.bfs(grid, player.cell, eb).dist
	var cells: Array = dist.keys().filter(func(c): return c != player.cell and c != data.exit and not coins.has(c) \
		and not stars_left.has(c) and not powers.has(c) and not treasures.has(c) and not pads.has(c) \
		and not traps.any(func(tr): return tr.cell == c))
	cells.sort_custom(func(a, b): return dist[a] < dist[b])
	var n := mini(RAIN_COINS, cells.size())
	for i in n:
		coins[cells[i]] = true
		fx.burst(_px(Vector2(cells[i])), Color(POWER_COLORS.coinrain), 3, 80, 0)
	if n == 0:
		add_bonus_coins(3, _px(player.pos))
	return n


## Bomb: stuns every mazeling within BOMB_RADIUS cells and calms it down.
func _bomb() -> int:
	var hit := 0
	for e in enemies:
		if (e.m as GridKit.Mover).pos.distance_to(player.pos) <= BOMB_RADIUS:
			e.stun = power_time("bomb")
			e.mode = "patrol"
			e.alert = 0.0
			hit += 1
			fx.burst(_px(e.m.pos), Color(POWER_COLORS.bomb), 14, 260)
	shake(10)
	fx.ring(_px(player.pos), Color(POWER_COLORS.bomb), cell * BOMB_RADIUS * 2.0)
	return hit


## Dash: jump up to DASH_CELLS open cells ahead (collecting along the way),
## with a short moment of invulnerability. Stops at walls, the exit or a pad.
func _dash() -> int:
	var d := player.dir
	if d == Vector2i.ZERO:
		d = player.want if player.want != Vector2i.ZERO else _facing
	var c := player.cell
	var steps := 0
	var from := _px(player.pos)
	for i in DASH_CELLS:
		var n := c + d
		if not _player_can_enter(n):
			break
		c = n
		steps += 1
		player.place(c)
		_on_player_cell(c)
		if state != State.PLAYING or player.cell != c:
			break      # escaped, or a teleporter moved us
	if state == State.PLAYING:
		player.want = d
		invuln = maxf(invuln, 0.4)
		fx.burst(from, Color(POWER_COLORS.dash), 10, 200, 0)
	return steps


## Teleporter hop: land on the partner pad and keep running the same way.
func _teleport(c: Vector2i) -> void:
	var to: Vector2i = pads[c]
	var d := player.dir if player.dir != Vector2i.ZERO else player.want
	fx.ring(_px(Vector2(c)), Color("#9ff7ff"), cell * 2)
	player.place(to)
	if d != Vector2i.ZERO and player.want == Vector2i.ZERO:
		player.want = d
	_tp_lock = to
	teleports += 1
	Audio.play("powerup", 1.6, -8.0)
	fx.ring(_px(Vector2(to)), Color("#9ff7ff"), cell * 2)
	_on_player_cell(to)


## X-ray: shortest route to the exit (secret passages allowed), refreshed as you move.
func _refresh_xray() -> void:
	if active.xray <= 0.0:
		xray_route.clear()
		_xray_from = Vector2i(-99, -99)
		return
	if player.cell == _xray_from:
		return
	_xray_from = player.cell
	xray_route = GridKit.path(grid, player.cell, data.exit, func(t): return MazeLevels.player_blocked(t))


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
	player.speed = run_speed()
	if player.update(delta, _player_can_enter):
		_on_player_cell(player.cell)
	if state != State.PLAYING:
		return
	if player.dir != Vector2i.ZERO:
		_facing = player.dir
	_refresh_xray()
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
			_activate(held)   # auto-use the old one rather than lose it
		held = powers[c]
		powers.erase(c)
		Audio.play("buy")
		fx.ring(_px(Vector2(c)), Color(POWER_COLORS[held]), cell * 2)
	if GridKit.at(grid, c) == MazeLevels.SECRET:
		fx.burst(_px(Vector2(c)), Color(_world.top), 6, 120, 0)
	if c == data.exit:
		_escape()
		return
	if pads.has(c) and c != _tp_lock:
		_teleport(c)
	elif c != _tp_lock:
		_tp_lock = Vector2i(-99, -99)


## Coin pickup with combo scoring: chained coins within COMBO_WINDOW raise the
## multiplier by 1 every COMBO_STEP coins (x1..x5).
func _take_coin(c: Vector2i) -> void:
	coins.erase(c)
	combo = combo + 1 if combo_t > 0.0 else 1
	combo_t = combo_window()
	best_combo = maxi(best_combo, combo)
	var mult := combo_mult()
	add_score(10 * mult * (2 if active.doubler > 0.0 else 1))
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
	var ed := delta * (SLOW_ENEMY if active.slow > 0.0 else 1.0)
	for e in enemies:
		var m: GridKit.Mover = e.m
		if active.freeze > 0.0:
			continue
		if e.stun > 0.0:
			e.stun = maxf(0.0, e.stun - delta)
			continue
		e.alert = maxf(0.0, e.alert - delta)
		var arrived := m.update(ed, _enemy_can_enter)
		if arrived or m.dir == Vector2i.ZERO:
			_think(e, pc, eb)
		# Catch check (with Reverse on, the runner tags the mazeling instead)
		if m.pos.distance_to(player.pos) < CATCH_DIST:
			if active.reverse > 0.0:
				_tag(e)
			elif invuln <= 0.0 and active.ghost <= 0.0:
				_caught()
				return


## Reverse: a tagged mazeling goes home, stunned, and the runner scores.
func _tag(e: Dictionary) -> void:
	tagged += 1
	add_score(REVERSE_SCORE, _px(e.m.pos), Color(POWER_COLORS.reverse))
	fx.burst(_px(e.m.pos), Color(POWER_COLORS.reverse), 16, 240)
	Audio.play("coin", 0.8)
	e.m.place(e.home)
	e.mode = "patrol"
	e.alert = 0.0
	e.stun = 1.5


## Enemy decision at each cell centre.
func _think(e: Dictionary, pc: Vector2i, eb: Callable) -> void:
	var m: GridKit.Mover = e.m
	if active.reverse > 0.0:
		e.mode = "flee"
		m.want = flee_step(m, pc)
		return
	if active.decoy > 0.0:
		# Every mazeling runs for the decoy instead of you.
		e.mode = "chase"
		e.alert = 1.0
		var to_decoy := GridKit.step_toward(grid, m.cell, decoy_cell, eb)
		m.want = to_decoy if to_decoy != Vector2i.ZERO else _wander(m)
		return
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


## Reverse: the open neighbour that takes the mazeling farthest from the runner.
func flee_step(m: GridKit.Mover, pc: Vector2i) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := -1.0
	for d in GridKit.DIRS:
		var n := m.cell + d
		if not _enemy_can_enter(n):
			continue
		var dd := Vector2(n - pc).length() + (0.0 if d != -m.dir else -0.5)   # avoid dithering back and forth
		if dd > best_d:
			best_d = dd
			best = d
	return best if best != Vector2i.ZERO else _wander(m)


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
	if active.shield > 0.0:
		# Shield takes the hit: knock nearby mazelings home and run.
		active.shield = 0.0
		invuln = 1.2
		Audio.play("hit", 1.5, -6.0)
		hud.banner("SHIELD SAVED YOU!", Color(POWER_COLORS.shield), 0.6)
		fx.ring(_px(player.pos), Color(POWER_COLORS.shield), cell * 3)
		for e in enemies:
			if e.m.pos.distance_to(player.pos) < 1.6:
				e.m.place(e.home)
				e.mode = "patrol"
				e.alert = 0.0
		return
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
		hud.set_lives(lives, maxi(3, lives))
	_action.icon = "bolt" if held == "" else POWER_ICONS[held]
	_action.color = Color(POWER_COLORS[held]) if held != "" else Color(0.4, 0.4, 0.5)
	_action.queue_redraw()


func _result_lines() -> Array:
	var out: Array = [["Coins left", coins.size()], ["Best coin combo", best_combo]]
	if teleports > 0:
		out.append(["Teleporter hops", teleports])
	if mode == "endless":
		out.push_front(["Sections escaped", sections])
	return out


func _run_stats() -> Dictionary:
	Achievements.set_stat_max(game_id, "best_combo", best_combo)
	if tagged > 0:
		Achievements.add_stat(game_id, "tagged", tagged)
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
	_draw_pads()
	if active.xray > 0.0:
		_draw_xray()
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
		var ir := cell * 0.15
		ArcadeIcon.paint(self, POWER_ICONS[powers[c]], Rect2(p3 - Vector2(ir, ir), Vector2(ir, ir) * 2.0), Color("#1b1b2b"))
	# Exit portal
	var ex := _px(Vector2(data.exit))
	for k in 3:
		draw_arc(ex, cell * (0.2 + k * 0.12) + sin(_t * 4.0 + k) * 2.0, 0, TAU, 20, Color(_world.accent, 0.9 - k * 0.25), 3, true)
	if active.decoy > 0.0:
		_draw_decoy()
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


## Teleporter pads: a spinning ring per pad, one colour per pair.
func _draw_pads() -> void:
	var cols := [Color("#3dfff0"), Color("#ff3df2")]
	var i := 0
	var seen := {}
	for c in pads:
		if seen.has(c):
			continue
		var pair := [c, pads[c]]
		seen[pads[c]] = true
		var col: Color = cols[i % cols.size()]
		i += 1
		for pc in pair:
			var p := _px(Vector2(pc))
			draw_circle(p, cell * 0.4, Color(col, 0.18))
			var a0 := _t * 3.0
			for k in 3:
				draw_arc(p, cell * 0.36, a0 + k * TAU / 3.0, a0 + k * TAU / 3.0 + 1.3, 8, col, 3, true)
			draw_circle(p, cell * 0.12, Color(col, 0.6 + 0.3 * sin(_t * 6.0)))


## X-ray: dotted route to the exit, glowing secret walls and treasure.
func _draw_xray() -> void:
	var col := Color(POWER_COLORS.xray)
	for k in xray_route.size():
		var p := _px(Vector2(xray_route[k]))
		draw_circle(p, cell * (0.09 + 0.04 * sin(_t * 8.0 - k * 0.6)), Color(col, 0.85))
	var gw := (grid[0] as PackedInt32Array).size()
	for y in grid.size():
		for x in gw:
			if GridKit.at(grid, Vector2i(x, y)) == MazeLevels.SECRET:
				draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-2), Color(col, 0.8), false, 3)
	for c in treasures:
		draw_circle(_px(Vector2(c)), cell * (0.5 + 0.06 * sin(_t * 6.0)), Color(Tokens.ACCENT, 0.3))
	var ex := _px(Vector2(data.exit))
	draw_arc(ex, cell * (0.7 + 0.15 * sin(_t * 5.0)), 0, TAU, 24, Color(col, 0.9), 3, true)


## Decoy: a hollow copy of the runner that mazelings run for.
func _draw_decoy() -> void:
	var p := _px(Vector2(decoy_cell))
	var r := cell * 0.38
	var col := Color(POWER_COLORS.decoy)
	draw_arc(p, r * (1.4 + 0.2 * sin(_t * 8.0)), 0, TAU, 20, Color(col, 0.7), 2, true)
	draw_circle(p, r, Color(_colors[0], 0.45))
	draw_rect(Rect2(p + Vector2(-r * 1.1, -r * 0.75), Vector2(r * 2.2, r * 0.25)), Color(_colors[1], 0.5))
	draw_rect(Rect2(p + Vector2(-r * 0.6, -r * 1.25), Vector2(r * 1.2, r * 0.55)), Color(_colors[1], 0.5))


func _draw_player() -> void:
	var p := _px(player.pos)
	var r := cell * 0.38
	var bob := sin(_t * 12.0) * 1.5 if player.moving else 0.0
	if active.ghost > 0.0:
		draw_circle(p, r * 1.4, Color(POWER_COLORS.ghost, 0.3))
	if active.boots > 0.0:
		draw_arc(p, r * 1.3, 0, TAU, 16, Color(POWER_COLORS.boots, 0.6), 3, true)
	if active.shield > 0.0:
		var hex := PackedVector2Array()
		for k in 7:
			hex.append(p + Vector2.from_angle(k * TAU / 6.0 + _t) * r * 1.55)
		draw_polyline(hex, Color(POWER_COLORS.shield, 0.85), 3, true)
	if active.doubler > 0.0:
		draw_string(ThemeDB.fallback_font, p + Vector2(-r, -r * 1.6), "x2", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(cell * 0.4), Color(POWER_COLORS.doubler))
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
	elif active.reverse > 0.0:
		col = Color(POWER_COLORS.reverse).lerp(Color.WHITE, 0.25 + 0.25 * sin(_t * 10.0))
	var stunned: bool = float(e.get("stun", 0.0)) > 0.0
	if stunned:
		col = Color("#8a8aa0")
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
	if stunned:
		for k in 3:
			var sp := p + Vector2.from_angle(_t * 4.0 + k * TAU / 3.0) * Vector2(r * 0.9, r * 0.35) + Vector2(0, -r * 1.15)
			draw_circle(sp, r * 0.12, Tokens.ACCENT)
	elif chasing:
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
