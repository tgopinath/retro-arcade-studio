extends BaseGame
## Mini Tank Battle. 13x13 tile arena, continuous 4-way tank movement with
## axis snapping, shells vs destructible terrain, chain-reacting barrels,
## enemy waves with patrol / detect / aim / dig AI that improves per stage.

const HALF := 0.42                 # tank half-size in cells
const PLAYER_SPEED := 3.4
const PLAYER_SHELL := 11.0
const PLAYER_RELOAD := 0.5
const SPAWN_TIME := 1.0
const POWER_LIFE := 12.0
const POWERS := ["shield", "star", "bomb", "freeze", "shovel", "life"]
const POWER_COLORS := {"shield": "#7fe7ff", "star": "#ffc93c", "bomb": "#ff5a7a", "freeze": "#bfefff", "shovel": "#c9965a", "life": "#5ee38a"}
const POWER_ICON := {"shield": "heart", "star": "star", "bomb": "bolt", "freeze": "pause", "shovel": "grid", "life": "plus"}

var grid: Array
var stage_data: Dictionary
var stage := 1
var player: Dictionary = {}
var enemies: Array[Dictionary] = []
var shells: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var roster: Array[String] = []
var lives := 3
var deaths := 0
var kills := 0
var spawn_t := 0.5
var spawn_i := 0
var freeze_t := 0.0
var shovel_t := 0.0
var base_alive := true
var cell := 52.0
var origin := Vector2.ZERO
var wave := 1
var _stick: TouchControls.Joystick
var _fire: TouchControls.ActionButton
var _colors: Array = []
var _t := 0.0
var _armor := 0
var _reload_lv := 0
var _engine := 0
var _power_lv := 0


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_colors = equipped("tank").get("colors", ["#3dc5ff", "#1f6f8b"])
	_armor = Economy.upgrade_level(game_id, "armor")
	_reload_lv = Economy.upgrade_level(game_id, "reload")
	_engine = Economy.upgrade_level(game_id, "engine")
	_power_lv = Economy.upgrade_level(game_id, "power")
	_stick = TouchControls.Joystick.new()
	_stick.custom_minimum_size = Vector2(290, 290)
	hud.place_control(_stick, "left", Vector2(20, 20))
	_fire = TouchControls.ActionButton.new()
	_fire.icon = "bolt"
	_fire.color = Tokens.PRIMARY
	_fire.custom_minimum_size = Vector2(190, 190)
	hud.place_control(_fire, "right", Vector2(40, 60))
	_layout()


func _layout() -> void:
	var safe := Router.safe_margins()
	var top := 150.0 + safe.y
	var bottom := 330.0 + safe.w
	var side := minf(view_size.x - 20.0, view_size.y - top - bottom)
	cell = floorf(side / TankLevels.W)
	origin = Vector2((view_size.x - cell * TankLevels.W) * 0.5, top + (view_size.y - top - bottom - cell * TankLevels.H) * 0.5)


func _on_resize() -> void:
	_layout()


func _game_reset() -> void:
	lives = 3
	deaths = 0
	kills = 0
	wave = 0 if mode == "survival" else 1   # survival's first wave is announced by the spawner
	stage = level if mode == "levels" else (1 + int(seed_value % 49) if mode == "daily" else 1)
	_load_stage()


func _load_stage() -> void:
	stage_data = TankLevels.test_stage() if mode == "test" else TankLevels.build(stage)
	grid = stage_data.grid
	roster = stage_data.roster.duplicate()
	if mode == "survival":
		roster.clear()
	enemies.clear()
	shells.clear()
	pickups.clear()
	spawn_t = 0.6
	spawn_i = 0
	freeze_t = 0.0
	shovel_t = 0.0
	base_alive = true
	_spawn_player(true)
	queue_redraw()
	_update_info()


func _spawn_player(fresh: bool) -> void:
	var hp := 1 + _armor
	var power := 2 if _power_lv > 0 else 1
	if not fresh and not player.is_empty():
		power = maxi(power, 1)
	player = {"pos": Vector2(TankLevels.PLAYER_SPAWN), "dir": Vector2i.UP, "hp": hp, "speed": PLAYER_SPEED + _engine * 0.5,
		"reload": 0.0, "shield": 3.0, "power": power, "is_player": true, "kind": "player", "tread": 0.0}


func _game_start() -> void:
	if mode == "levels" or mode == "daily":
		hud.banner(("BOSS STAGE %d" % stage) if stage_data.boss else ("STAGE %d" % stage), Tokens.ACCENT)


# --- physics helpers ---------------------------------------------------------

func _tile(c: Vector2i) -> int:
	return GridKit.at(grid, c, TankLevels.STEEL)


func _rect_blocked(p: Vector2, half: float, self_tank: Dictionary) -> bool:
	if p.x - half < -0.5 or p.y - half < -0.5 or p.x + half > TankLevels.W - 0.5 or p.y + half > TankLevels.H - 0.5:
		return true
	for y in range(floori(p.y - half + 0.5), floori(p.y + half + 0.5) + 1):
		for x in range(floori(p.x - half + 0.5), floori(p.x + half + 0.5) + 1):
			if TankLevels.tank_blocked(_tile(Vector2i(x, y))):
				return true
	for o in enemies:
		if not is_same(o, self_tank) and _overlap(o.pos, p, half):
			return true
	if not player.is_empty() and player.hp > 0 and not is_same(player, self_tank) and _overlap(player.pos, p, half):
		return true
	return false


func _overlap(a: Vector2, b: Vector2, half: float) -> bool:
	return absf(a.x - b.x) < half * 2.0 - 0.05 and absf(a.y - b.y) < half * 2.0 - 0.05


func _all_tanks() -> Array:
	var out: Array = enemies.duplicate()
	if not player.is_empty() and player.hp > 0:
		out.append(player)
	return out


## Moves a tank; returns false if blocked. Turning snaps to the half-grid so
## tanks slide into 1-cell corridors easily.
func _drive(t: Dictionary, d: Vector2i, delta: float) -> bool:
	if d == Vector2i.ZERO:
		return true
	if d != t.dir:
		if d.x != 0:
			t.pos.y = snappedf(t.pos.y, 0.5)
		else:
			t.pos.x = snappedf(t.pos.x, 0.5)
		t.dir = d
	var np: Vector2 = t.pos + Vector2(d) * float(t.speed) * delta
	if _rect_blocked(np, HALF, t):
		return false
	t.pos = np
	t.tread = fmod(float(t.get("tread", 0.0)) + delta * 10.0, 1.0)
	return true


func _fire_from(t: Dictionary, shell_speed: float, power: int) -> void:
	var p: Vector2 = t.pos + Vector2(t.dir) * 0.55
	shells.append({"pos": p, "dir": t.dir, "speed": shell_speed, "owner": "player" if t.is_player else "enemy", "power": power})
	if t.is_player:
		Audio.play("tick", 0.6, -2.0)
	else:
		Audio.play("tick", 0.45, -9.0)


# --- loop --------------------------------------------------------------------

func _game_update(delta: float) -> void:
	_t += delta
	freeze_t = maxf(0.0, freeze_t - delta)
	if shovel_t > 0.0:
		shovel_t -= delta
		if shovel_t <= 0.0:
			_set_base_walls(TankLevels.BRICK)
	_step_player(delta)
	_step_spawns(delta)
	_step_enemies(delta)
	_step_shells(delta)
	_step_pickups(delta)
	if state != State.PLAYING:
		return
	if roster.is_empty() and enemies.is_empty() and mode != "survival":
		_stage_clear()
	_update_info()
	queue_redraw()


func _input_dir() -> Vector2i:
	if _stick.direction != Vector2i.ZERO:
		return _stick.direction
	for pair in [["game_up", Vector2i.UP], ["game_down", Vector2i.DOWN], ["game_left", Vector2i.LEFT], ["game_right", Vector2i.RIGHT]]:
		if Input.is_action_pressed(pair[0]):
			return pair[1]
	return Vector2i.ZERO


func _step_player(delta: float) -> void:
	if player.is_empty() or player.hp <= 0:
		return
	player.shield = maxf(0.0, player.shield - delta)
	player.reload = maxf(0.0, player.reload - delta)
	_drive(player, _input_dir(), delta)
	var firing: bool = _fire.is_down or Input.is_action_pressed("game_action")
	var own := 0
	for s in shells:
		if s.owner == "player":
			own += 1
	if firing and player.reload <= 0.0 and own < (2 if player.power >= 2 else 1):
		player.reload = PLAYER_RELOAD * (1.0 - 0.18 * _reload_lv)
		_fire_from(player, PLAYER_SHELL, player.power)


func _step_spawns(delta: float) -> void:
	if mode == "survival" and roster.is_empty() and enemies.is_empty():
		wave += 1
		for i in mini(4 + wave * 2, 22):
			roster.append(["scout", "trooper", "trooper", "heavy", "sniper"][(i + wave) % 5] if wave > 2 else ["scout", "trooper"][i % 2])
		if wave % 5 == 0:
			roster.append("boss")
		hud.banner("WAVE %d" % wave, Tokens.ACCENT)
	spawn_t -= delta
	if spawn_t > 0.0 or roster.is_empty() or enemies.size() >= int(stage_data.max_alive):
		return
	var sp: Vector2i = TankLevels.SPAWNS[spawn_i % TankLevels.SPAWNS.size()]
	spawn_i += 1
	if _rect_blocked(Vector2(sp), HALF, {}):
		spawn_t = 0.3
		return
	var kind: String = roster.pop_front()
	var k: Dictionary = TankLevels.KINDS[kind]
	var iq: float = stage_data.iq if mode != "survival" else clampf(0.25 + wave * 0.06, 0.25, 0.9)
	enemies.append({"pos": Vector2(sp), "dir": Vector2i.DOWN, "kind": kind, "hp": k.hp, "speed": k.speed, "reload": 1.0,
		"is_player": false, "spawn": SPAWN_TIME, "think": 0.0, "turn": rng.randf_range(1.5, 3.0), "iq": iq,
		"carrier": spawn_i % 4 == 0, "tread": 0.0})
	spawn_t = maxf(0.8, 2.6 - stage * 0.03)


func _step_enemies(delta: float) -> void:
	for e in enemies:
		if e.spawn > 0.0:
			e.spawn -= delta
			continue
		if freeze_t > 0.0:
			continue
		e.reload = maxf(0.0, e.reload - delta)
		e.think -= delta
		e.turn -= delta
		if e.think <= 0.0:
			e.think = lerpf(0.6, 0.15, e.iq)
			_think(e)
		if not _drive(e, e.dir, delta):
			# Obstacle avoidance: dig through bricks sometimes, otherwise turn.
			var ahead: Vector2i = Vector2i(roundi(e.pos.x), roundi(e.pos.y)) + e.dir
			var t := _tile(ahead)
			if (t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED) and e.reload <= 0.0 and rng.randf() < 0.6:
				_enemy_fire(e)
			else:
				e.dir = _free_dir(e)


func _think(e: Dictionary) -> void:
	var k: Dictionary = TankLevels.KINDS[e.kind]
	var ep: Vector2 = e.pos
	# 1) Player detection along rows/columns with line of sight.
	if not player.is_empty() and player.hp > 0 and not _in_bush(player.pos):
		var pp: Vector2 = player.pos
		var rng_cells: float = 20.0 if e.kind == "sniper" else 7.0 + 5.0 * e.iq
		var aligned_x := absf(pp.x - ep.x) < 0.45
		var aligned_y := absf(pp.y - ep.y) < 0.45
		if (aligned_x or aligned_y) and ep.distance_to(pp) <= rng_cells and _clear_line(ep, pp):
			var d := Vector2i(signi(roundi(pp.x - ep.x)), 0) if aligned_y else Vector2i(0, signi(roundi(pp.y - ep.y)))
			if d != Vector2i.ZERO and rng.randf() < 0.35 + 0.6 * e.iq:
				e.dir = d
				_enemy_fire(e)
				return
	# 2) Target the core when lined up with it.
	var bp := Vector2(TankLevels.BASE_CELL)
	if absf(bp.x - ep.x) < 0.45 and ep.y < bp.y and rng.randf() < 0.3 + 0.5 * e.iq:
		e.dir = Vector2i.DOWN
		_enemy_fire(e)
		return
	# 3) Patrol: periodically re-pick a heading, biased toward the core and player.
	if e.turn <= 0.0:
		e.turn = rng.randf_range(1.2, 3.2)
		e.dir = _free_dir(e)
	if rng.randf() < 0.08 + 0.1 * e.iq:
		_enemy_fire(e)


func _free_dir(e: Dictionary) -> Vector2i:
	var opts: Array[Vector2i] = []
	var weights: Array[float] = []
	var ep: Vector2 = e.pos
	for d in GridKit.DIRS:
		var test: Vector2 = ep + Vector2(d) * 0.3
		if d.x != 0:
			test.y = snappedf(test.y, 0.5)
		else:
			test.x = snappedf(test.x, 0.5)
		if _rect_blocked(test, HALF, e):
			continue
		var w := 1.0
		var to_base := Vector2(TankLevels.BASE_CELL) - ep
		if Vector2(d).dot(to_base.normalized()) > 0.3:
			w += 1.5 + e.iq * 2.0
		if not player.is_empty() and Vector2(d).dot((player.pos - ep).normalized()) > 0.3:
			w += e.iq * 2.0
		opts.append(d)
		weights.append(w)
	if opts.is_empty():
		return -e.dir
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			return opts[i]
	return opts.back()


func _enemy_fire(e: Dictionary) -> void:
	if e.reload > 0.0:
		return
	var k: Dictionary = TankLevels.KINDS[e.kind]
	e.reload = float(k.reload) * lerpf(1.3, 0.8, e.iq)
	if e.kind == "boss":
		var saved: Vector2i = e.dir
		for d in [e.dir, Vector2i(e.dir.y, e.dir.x), -Vector2i(e.dir.y, e.dir.x)]:
			e.dir = d
			_fire_from(e, k.shell, 1)
		e.dir = saved
	else:
		_fire_from(e, k.shell, 1)


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var ca := Vector2i(roundi(a.x), roundi(a.y))
	var cb := Vector2i(roundi(b.x), roundi(b.y))
	return GridKit.line_of_sight(grid, ca, cb, func(t): return TankLevels.shell_blocked(t))


func _in_bush(p: Vector2) -> bool:
	return _tile(Vector2i(roundi(p.x), roundi(p.y))) == TankLevels.BUSH


func _step_shells(delta: float) -> void:
	for i in range(shells.size() - 1, -1, -1):
		if i >= shells.size():
			continue
		var s: Dictionary = shells[i]
		var dist: float = s.speed * delta
		var steps := maxi(1, ceili(dist / 0.25))
		var dead := false
		for k in steps:
			s.pos += Vector2(s.dir) * (dist / steps)
			if _shell_hits(s):
				dead = true
				break
		if dead:
			shells.remove_at(i)
	# Shells cancel each other.
	for a in range(shells.size() - 1, -1, -1):
		for b in range(a - 1, -1, -1):
			if a < shells.size() and b < shells.size() and shells[a].owner != shells[b].owner and shells[a].pos.distance_to(shells[b].pos) < 0.35:
				fx.burst(_px(shells[a].pos), Color.WHITE, 6, 120, 0)
				shells.remove_at(a)
				shells.remove_at(b)
				break


func _shell_hits(s: Dictionary) -> bool:
	var p: Vector2 = s.pos
	if p.x < -0.5 or p.y < -0.5 or p.x > TankLevels.W - 0.5 or p.y > TankLevels.H - 0.5:
		fx.burst(_px(p), Color("#9aa4c7"), 4, 80, 0)
		return true
	var c := Vector2i(roundi(p.x), roundi(p.y))
	var t := _tile(c)
	if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
		GridKit.set_tile(grid, c, TankLevels.EMPTY if (t == TankLevels.BRICK_CRACKED or s.power >= 2) else TankLevels.BRICK_CRACKED)
		fx.burst(_px(Vector2(c)), Color("#c0623c"), 10, 160, 300)
		Audio.play("hit", 1.5, -10.0)
		return true
	if t == TankLevels.STEEL:
		if s.power >= 2:
			GridKit.set_tile(grid, c, TankLevels.EMPTY)
			fx.burst(_px(Vector2(c)), Color("#c7cde6"), 12, 200, 200)
		else:
			fx.burst(_px(p), Color("#c7cde6"), 5, 100, 0)
			Audio.play("tick", 1.8, -10.0)
		return true
	if t == TankLevels.BARREL:
		_explode(c)
		return true
	if t == TankLevels.BASE:
		_destroy_base()
		return true
	# Tanks
	for tk in _all_tanks():
		if tk.is_player == (s.owner == "player"):
			continue
		if tk.pos.distance_to(p) < 0.5:
			_damage_tank(tk, 1)
			return true
	return false


func _explode(c: Vector2i) -> void:
	GridKit.set_tile(grid, c, TankLevels.EMPTY)
	Achievements.add_stat(game_id, "barrels")
	Audio.play("explode")
	shake(12)
	fx.burst(_px(Vector2(c)), Color("#ffc93c"), 28, 380)
	fx.ring(_px(Vector2(c)), Color("#ff8f4a"), cell * 2.5)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var t := _tile(n)
			if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
				GridKit.set_tile(grid, n, TankLevels.EMPTY)
			elif t == TankLevels.BARREL:
				_explode(n)   # chain reaction
			elif t == TankLevels.BASE:
				_destroy_base()
	for tk in _all_tanks():
		if tk.pos.distance_to(Vector2(c)) < 1.6:
			_damage_tank(tk, 2)


func _damage_tank(tk: Dictionary, n: int) -> void:
	if tk.is_player:
		if tk.shield > 0.0 or tk.hp <= 0:
			fx.burst(_px(tk.pos), Color(POWER_COLORS.shield), 8, 140, 0)
			return
		tk.hp -= n
		Audio.play("hit")
		shake(10)
		UI.haptic(60)
		if tk.hp <= 0:
			_player_destroyed()
		return
	if tk.get("spawn", 0.0) > 0.0:
		return
	tk.hp -= n
	fx.burst(_px(tk.pos), Color(TankLevels.KINDS[tk.kind].color), 10, 200, 0)
	Audio.play("hit", 1.2, -4.0)
	if tk.hp <= 0:
		_enemy_destroyed(tk)


func _enemy_destroyed(e: Dictionary) -> void:
	enemies.erase(e)
	kills += 1
	Achievements.add_stat(game_id, "kills")
	var k: Dictionary = TankLevels.KINDS[e.kind]
	add_score(int(k.score), _px(e.pos), Color(k.color))
	Audio.play("explode", 1.2, -3.0)
	fx.burst(_px(e.pos), Color(k.color), 24, 340)
	fx.ring(_px(e.pos), Color.WHITE, cell * 1.6)
	if e.kind == "boss":
		Achievements.add_stat(game_id, "bosses")
		hud.banner("BOSS DOWN!", Tokens.ACCENT)
		shake(20)
	if e.carrier or e.kind == "boss":
		var free := _free_cell_near(Vector2i(roundi(e.pos.x), roundi(e.pos.y)))
		pickups.append({"cell": free, "kind": POWERS[rng.randi() % POWERS.size()], "life": POWER_LIFE})


func _free_cell_near(c: Vector2i) -> Vector2i:
	for r in 4:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if GridKit.in_bounds(grid, n) and _tile(n) in [TankLevels.EMPTY, TankLevels.BUSH]:
					return n
	return c


func _player_destroyed() -> void:
	deaths += 1
	lives -= 1
	fx.burst(_px(player.pos), Color(_colors[0]), 30, 380)
	fx.ring(_px(player.pos), Tokens.DANGER, cell * 2)
	Audio.play("explode")
	shake(18)
	if lives <= 0:
		player.hp = 0
		end_game({"title": "Tanks lost!"})
		return
	hud.banner("%d LIVES LEFT" % lives if lives > 1 else "LAST TANK!", Tokens.DANGER, 0.7)
	_spawn_player(false)


func _destroy_base() -> void:
	if not base_alive:
		return
	base_alive = false
	GridKit.set_tile(grid, TankLevels.BASE_CELL, TankLevels.EMPTY)
	Audio.play("explode")
	shake(24)
	UI.haptic(150)
	fx.burst(_px(Vector2(TankLevels.BASE_CELL)), Color("#3dfff0"), 32, 420)
	fx.ring(_px(Vector2(TankLevels.BASE_CELL)), Color.WHITE, cell * 4)
	end_game({"title": "Core destroyed!"})


func _step_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		pk.life -= delta
		if pk.life <= 0.0:
			pickups.remove_at(i)
			continue
		if not player.is_empty() and player.hp > 0 and player.pos.distance_to(Vector2(pk.cell)) < 0.7:
			pickups.remove_at(i)
			apply_power(pk.kind)


func apply_power(kind: String) -> void:
	Audio.play("powerup")
	hud.banner(kind.to_upper() + "!", Color(POWER_COLORS[kind]), 0.6)
	fx.ring(_px(player.pos), Color(POWER_COLORS[kind]), cell * 3)
	match kind:
		"shield":
			player.shield = 8.0
		"star":
			player.power = 2
		"bomb":
			for e in enemies.duplicate():
				if e.get("spawn", 0.0) <= 0.0:
					_enemy_destroyed(e)
		"freeze":
			freeze_t = 5.0
		"shovel":
			shovel_t = 15.0
			_set_base_walls(TankLevels.STEEL)
		"life":
			lives += 1


func _set_base_walls(t: int) -> void:
	for c in [Vector2i(5, 12), Vector2i(7, 12), Vector2i(5, 11), Vector2i(6, 11), Vector2i(7, 11)]:
		GridKit.set_tile(grid, c, t)


func _stage_clear() -> void:
	add_score(1000 + lives * 200)
	Audio.play("levelup")
	var stars := 3 if deaths == 0 else (2 if deaths == 1 else 1)
	if mode == "levels":
		Achievements.set_stat_max(game_id, "top_stage", stage)
		complete_level(stars, {"lines": [["Tanks destroyed", kills], ["Lives lost", deaths]]})
	else:
		end_game({"title": "Victory!", "won": true, "lines": [["Tanks destroyed", kills]]})


func _update_info() -> void:
	var left := roster.size() + enemies.size()
	hud.set_info(("Wave %d" % wave) if mode == "survival" else ("%d" % left), "tank")


func _result_lines() -> Array:
	return [["Stage" if mode != "survival" else "Wave", stage if mode != "survival" else wave], ["Kills", kills]]


# --- rendering -----------------------------------------------------------------

func _px(c: Vector2) -> Vector2:
	return origin + (c + Vector2(0.5, 0.5)) * cell


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("#1a2236"))
	if grid.is_empty():
		return
	var arena := Rect2(origin, Vector2(TankLevels.W, TankLevels.H) * cell)
	draw_rect(arena.grow(6), Color("#0e1424"))
	draw_rect(arena, Color("#2a3550"))
	for y in TankLevels.H:
		for x in TankLevels.W:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)), Color(1, 1, 1, 0.02))
	for y in TankLevels.H:
		for x in TankLevels.W:
			var t: int = grid[y][x]
			if t != TankLevels.EMPTY and t != TankLevels.BUSH:
				_draw_tile(t, Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)))
	for s in TankLevels.SPAWNS:
		draw_arc(_px(Vector2(s)), cell * 0.4, 0, TAU, 16, Color(1, 1, 1, 0.08), 2)
	for pk in pickups:
		if pk.life > 3.0 or fmod(_t * 8.0, 2.0) < 1.2:
			var p := _px(Vector2(pk.cell))
			var col := Color(POWER_COLORS[pk.kind])
			draw_rect(Rect2(p - Vector2(cell, cell) * 0.38, Vector2(cell, cell) * 0.76), Color(col, 0.35))
			draw_rect(Rect2(p - Vector2(cell, cell) * 0.3, Vector2(cell, cell) * 0.6), col)
			ArcadeIcon.paint(self, POWER_ICON[pk.kind] if pk.kind != "life" else "heart", Rect2(p - Vector2(cell, cell) * 0.22, Vector2(cell, cell) * 0.44), Color("#1b1b2b"))
	for e in enemies:
		_draw_tank(e)
	if not player.is_empty() and player.hp > 0:
		_draw_tank(player)
	for s in shells:
		var sp := _px(s.pos)
		draw_line(sp, sp - Vector2(s.dir) * cell * 0.4, Color(1, 1, 1, 0.3), 4)
		draw_circle(sp, cell * 0.1, Tokens.ACCENT if s.owner == "player" else Color("#ff8f8f"))
	# Bushes are drawn over tanks so they really hide them.
	for y in TankLevels.H:
		for x in TankLevels.W:
			if grid[y][x] == TankLevels.BUSH:
				_draw_tile(TankLevels.BUSH, Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(arena.position.x, arena.end.y + 32), "Lives %d   ·   %s" % [lives, ("Wave %d" % wave) if mode == "survival" else ("Stage %d" % stage)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Tokens.TEXT_MUTED)
	if freeze_t > 0.0:
		draw_rect(arena, Color(0.7, 0.9, 1.0, 0.12))


func _draw_tile(t: int, r: Rect2) -> void:
	if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
		draw_rect(r, Color("#a8472e"))
		var h := r.size.y / 4.0
		for row in 4:
			var off := (r.size.x * 0.25) if row % 2 == 1 else 0.0
			draw_line(r.position + Vector2(0, row * h), r.position + Vector2(r.size.x, row * h), Color("#6e2a1a"), 2)
			for k in 3:
				var x := r.position.x + off + k * r.size.x * 0.5
				if x < r.end.x:
					draw_line(Vector2(x, r.position.y + row * h), Vector2(x, r.position.y + (row + 1) * h), Color("#6e2a1a"), 2)
		if t == TankLevels.BRICK_CRACKED:
			draw_rect(Rect2(r.position + r.size * 0.3, r.size * 0.4), Color("#2a3550"))
	elif t == TankLevels.STEEL:
		draw_rect(r, Color("#8a93b8"))
		draw_rect(r.grow(-4), Color("#aab2d4"))
		for q in [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:
			draw_circle(r.position + r.size * q, r.size.x * 0.06, Color("#5f6788"))
	elif t == TankLevels.WATER:
		draw_rect(r, Color("#2f8fb0"))
		var w := sin(_t * 3.0 + r.position.x * 0.05) * 3.0
		draw_line(r.position + Vector2(4, r.size.y * 0.35 + w), r.position + Vector2(r.size.x - 4, r.size.y * 0.35 - w), Color(1, 1, 1, 0.35), 3)
		draw_line(r.position + Vector2(8, r.size.y * 0.7 - w), r.position + Vector2(r.size.x - 8, r.size.y * 0.7 + w), Color(1, 1, 1, 0.25), 3)
	elif t == TankLevels.BUSH:
		for q in [Vector2(0.3, 0.3), Vector2(0.7, 0.35), Vector2(0.35, 0.72), Vector2(0.72, 0.7)]:
			draw_circle(r.position + r.size * q, r.size.x * 0.3, Color("#3f9a5a", 0.92))
	elif t == TankLevels.BARREL:
		var c := r.get_center()
		draw_circle(c, r.size.x * 0.4, Color("#e5483a"))
		draw_rect(Rect2(c - Vector2(r.size.x * 0.4, r.size.y * 0.08), Vector2(r.size.x * 0.8, r.size.y * 0.16)), Color("#ffd24a"))
		draw_circle(c, r.size.x * 0.1, Color("#fff4c2"))
	elif t == TankLevels.BASE:
		var c2 := r.get_center()
		var pulse := 1.0 + 0.08 * sin(_t * 4.0)
		draw_circle(c2, r.size.x * 0.45 * pulse, Color("#3dfff0", 0.25))
		draw_colored_polygon(PackedVector2Array([c2 + Vector2(0, -r.size.y * 0.38), c2 + Vector2(r.size.x * 0.3, 0), c2 + Vector2(0, r.size.y * 0.38), c2 + Vector2(-r.size.x * 0.3, 0)]), Color("#3dfff0"))
		draw_circle(c2 + Vector2(-4, -6), 4, Color.WHITE)


func _draw_tank(t: Dictionary) -> void:
	var p := _px(t.pos)
	var s := cell * 0.86 * (1.25 if t.kind == "boss" else 1.0)
	var body: Color
	var dark: Color
	if t.is_player:
		body = Color(_colors[0])
		dark = Color(_colors[1])
	else:
		body = Color(TankLevels.KINDS[t.kind].color)
		dark = body.darkened(0.45)
		if t.get("spawn", 0.0) > 0.0:
			var k: float = 1.0 - t.spawn / SPAWN_TIME
			ArcadeIcon.paint(self, "star", Rect2(p - Vector2(s, s) * 0.5 * k, Vector2(s, s) * k), Color(1, 1, 1, 0.8))
			return
		if t.carrier and fmod(_t * 6.0, 2.0) < 1.0:
			body = body.lightened(0.5)
		if freeze_t > 0.0:
			body = body.lerp(Color("#bfefff"), 0.6)
	var d: Vector2 = Vector2(t.dir)
	var side := Vector2(-d.y, d.x)
	# Treads
	for sgn in [-1.0, 1.0]:
		var tc: Vector2 = p + side * s * 0.36 * sgn
		var tr := Rect2(tc - (Vector2(absf(side.x), absf(side.y)) * s * 0.14 + Vector2(absf(d.x), absf(d.y)) * s * 0.5), (Vector2(absf(side.x), absf(side.y)) * s * 0.28 + Vector2(absf(d.x), absf(d.y)) * s))
		draw_rect(tr, Color("#1b1b2b"))
		for k in 4:
			var o: float = fposmod(k * 0.25 + float(t.get("tread", 0.0)) * 0.25, 1.0) - 0.5
			var a: Vector2 = tc + d * o * s - side * s * 0.12
			draw_line(a, a + side * s * 0.24, Color("#4a4a5e"), 2)
	draw_rect(Rect2(p - Vector2(s, s) * 0.32, Vector2(s, s) * 0.64), dark)
	draw_rect(Rect2(p - Vector2(s, s) * 0.27, Vector2(s, s) * 0.54), body)
	draw_line(p, p + d * s * 0.6, dark, s * 0.16)
	draw_circle(p, s * 0.2, dark)
	draw_circle(p, s * 0.14, body.lightened(0.2))
	if not t.is_player and t.hp > 1:
		for k in t.hp:
			draw_circle(p + Vector2(-s * 0.3 + k * 7.0, -s * 0.55), 2.5, Color.WHITE)
	if t.is_player and t.shield > 0.0:
		draw_arc(p, s * 0.72, 0, TAU, 28, Color(POWER_COLORS.shield, 0.4 + 0.3 * sin(_t * 10.0)), 4, true)
