extends BaseGame
## Bomb Maze. Grid movement (GridKit.Mover), timed fizz bombs with a blast
## preview, plus-shaped propagation that stops at stone and crates, chain
## detonation, damage with invulnerability frames, enemy AI and a hidden exit.
##
## Extra modes: Battle (you vs 1-3 bomber bots, best of 3 rounds), 2 players
## (two humans on one phone, best of 3), Crate rush (60 s demolition) and
## Gem dash (60 s gem hunt with roaming enemies). Difficulty changes enemy
## speed and count, fuse time, lives and how many / how smart the bots are.
## Gamepads and keyboards drive the shared game_* actions (p1_/p2_ in 2P).

const Pass := preload("res://games/bomb_maze/bomb_pass.gd")

const BL := preload("res://games/bomb_maze/bomb_levels.gd")
const FLAME_TIME := 0.55
const INVULN := 2.2
const LIVES := 3
const PLAYER_SPEED := 4.4

var data: Dictionary
var grid: Array
var player: GridKit.Mover
var enemies: Array[Dictionary] = []      # {m, kind, hp, hit_t, think}
var bombs: Array[Dictionary] = []        # {cell, fuse, range, owner_inside}
var flames: Dictionary = {}              # cell -> time left
var items: Dictionary = {}               # revealed power-ups/gems: cell -> kind
var loot: Dictionary = {}
var exit_cell := Vector2i.ZERO
var exit_revealed := false
var lives := LIVES
var invuln := 0.0
var shield_t := 0.0
var max_bombs := 1
var blast := 2
var speed_bonus := 0.0
var time_left := 150.0
var level_n := 1
var crates_broken := 0
var cell := 48.0
var origin := Vector2.ZERO
var _stick: TouchControls.Joystick
var _bomb_btn: TouchControls.ActionButton
var _colors: Array = []
var _bomb_cols: Array = ["#3a3f8f", "#ffc93c"]   # equipped bomb paint: body, spark
var pass_result: Dictionary = {}                # season pass XP paid at game over
var _t := 0.0
var _chain := 0
var _boss_spawn := 6.0
var arena := false                        # Battle / 2-player rounds
var rivals: Array[Dictionary] = []        # other bombers: {m, id, human, alive, max_bombs, blast, invuln, think, colors, ...}
var p1_alive := true
var round_n := 1
var wins := {}                            # bomber id -> rounds won
var match_winner := ""
var _round_over_t := 0.0
var _start_lives := LIVES
var fuse_time := 2.4
var gems_got := 0
var _respawn_t := 0.0
var _p2_stick: TouchControls.Joystick
var _p2_btn: TouchControls.ActionButton
var _action_prev := {}
const RIVAL_COLORS := [["#ffe08a", "#ff5a7a"], ["#d9ffe6", "#6c8cff"], ["#ffd6f0", "#b46cff"]]
const ROUNDS_TO_WIN := 2
const MAX_ROUNDS := 5


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_colors = equipped("bomber").get("colors", ["#f4f6ff", "#3ad1c8"])
	_bomb_cols = equipped("bombpaint").get("colors", ["#3a3f8f", "#ffc93c"])
	arena = mode in ["battle", "versus"]
	_stick = TouchControls.Joystick.new()
	_bomb_btn = TouchControls.ActionButton.new()
	_bomb_btn.icon = "bomb"
	_bomb_btn.color = Tokens.PRIMARY
	if two_player:
		# P1 on the left half of the bottom edge, P2 on the right half.
		_stick.custom_minimum_size = Vector2(220, 220)
		_stick.color = Color(_colors[1])
		hud.place_control(_stick, "left", Vector2(10, 20))
		_bomb_btn.custom_minimum_size = Vector2(130, 130)
		_bomb_btn.color = Color(_colors[1])
		hud.place_control(_bomb_btn, "left", Vector2(240, 60))
		_p2_btn = TouchControls.ActionButton.new()
		_p2_btn.icon = "bomb"
		_p2_btn.color = Color(RIVAL_COLORS[0][1])
		_p2_btn.custom_minimum_size = Vector2(130, 130)
		hud.place_control(_p2_btn, "right", Vector2(240, 60))
		_p2_stick = TouchControls.Joystick.new()
		_p2_stick.custom_minimum_size = Vector2(220, 220)
		_p2_stick.color = Color(RIVAL_COLORS[0][1])
		hud.place_control(_p2_stick, "right", Vector2(10, 20))
		_p2_btn.pressed.connect(func():
			if not rivals.is_empty():
				rival_drop(rivals[0]))
		input.enabled = false      # swipes would be ambiguous with two players
	else:
		_stick.custom_minimum_size = Vector2(280, 280)
		hud.place_control(_stick, "left", Vector2(20, 20))
		_bomb_btn.custom_minimum_size = Vector2(180, 180)
		hud.place_control(_bomb_btn, "right", Vector2(40, 50))
	_bomb_btn.pressed.connect(drop_bomb)
	input.swiped.connect(_on_swipe)
	input.min_swipe_px = 30.0


func _on_swipe(d: Vector2i) -> void:
	if player and is_playing():
		player.want = d
		_stop_next = false


func _game_reset() -> void:
	_start_lives = diff(5, LIVES, 2)
	lives = _start_lives
	max_bombs = 1 + Economy.upgrade_level(game_id, "bombs")
	blast = 2 + Economy.upgrade_level(game_id, "range")
	speed_bonus = 0.6 * Economy.upgrade_level(game_id, "boots")
	if mode == "daily":   # Daily is the same level for everyone: no upgrades (global board)
		max_bombs = 1
		blast = 2
		speed_bonus = 0.0
	level_n = level if mode == "levels" else (1 if mode == "endless" else 10 + int(seed_value % 60))
	gems_got = 0
	round_n = 1
	match_winner = ""
	wins = {"p1": 0}
	if arena:
		lives = 1
		max_bombs = 1           # rounds are fair: everyone starts equal
		blast = 2
		speed_bonus = 0.0
	_load()


func _load() -> void:
	if mode == "test":
		data = BL.test_level()
	elif arena:
		data = BL.arena(seed_value + round_n * 31, "battle")
	elif mode in ["rush", "gems"]:
		data = BL.arena(seed_value, mode)
	else:
		data = BL.build(level_n, seed_value if mode == "daily" else 0)
	fuse_time = float(data.fuse) * float(diff(1.15, 1.0, 0.9))
	grid = data.grid
	loot = data.hidden.duplicate()
	exit_cell = data.exit
	exit_revealed = false
	items.clear()
	_pending.clear()
	bombs.clear()
	flames.clear()
	time_left = float(data.time)
	player = GridKit.Mover.new(BL.START)
	player.speed = PLAYER_SPEED + speed_bonus
	enemies.clear()
	var roster: Array = data.enemies.duplicate()
	if difficulty == "easy" and mode in ["levels", "endless"]:
		# Every third regular enemy stays home on Easy (bosses always come).
		var kept: Array = []
		for i in roster.size():
			if roster[i].kind == "boss" or i % 3 != 2 or i == 0:
				kept.append(roster[i])
		roster = kept
	elif difficulty == "hard" and mode in ["levels", "endless"]:
		var spots := _far_free_cells(roster.map(func(e): return e.cell))
		if not spots.is_empty():
			roster.append({"cell": spots[0], "kind": "chaser" if level_n >= 4 else "wanderer"})
	if mode == "gems":
		var spots2 := _far_free_cells([])
		for i in mini(int(diff(2, 3, 4)), spots2.size()):
			roster.append({"cell": spots2[i], "kind": "chaser" if i % 2 == 1 else "wanderer"})
	for e in roster:
		_add_enemy(e.cell, e.kind)
	invuln = 1.0
	p1_alive = true
	fx_reset_rivals()
	if mode == "gems":
		for k in 2:
			_spawn_gem()
	_boss_spawn = 6.0
	_layout()
	_update_info()
	queue_redraw()


func _layout() -> void:
	if grid.is_empty():
		return
	var safe := Router.safe_margins()
	var gw := (grid[0] as PackedInt32Array).size()
	var gh := grid.size()
	var top := 150.0 + safe.y
	var bottom := 320.0 + safe.w
	cell = floorf(minf((view_size.x - 16.0) / gw, (view_size.y - top - bottom) / gh))
	origin = Vector2((view_size.x - cell * gw) * 0.5, top + (view_size.y - top - bottom - cell * gh) * 0.5)


func _on_resize() -> void:
	_layout()


func _game_start() -> void:
	match mode:
		"test":
			pass
		"battle", "versus":
			hud.banner("ROUND 1", Tokens.ACCENT)
		"rush":
			hud.banner("CRATE RUSH!", Tokens.ACCENT)
		"gems":
			hud.banner("GEM DASH!", Tokens.ACCENT)
		_:
			hud.banner(("BOSS LEVEL %d" % level_n) if BL.is_boss(level_n) else ("LEVEL %d" % level_n), Tokens.ACCENT)


# --- rules -------------------------------------------------------------------

func _bomb_at(c: Vector2i) -> int:
	for i in bombs.size():
		if bombs[i].cell == c:
			return i
	return -1


func _player_can_enter(c: Vector2i) -> bool:
	var t := GridKit.at(grid, c)
	if t != BL.FLOOR:
		return false
	var b := _bomb_at(c)
	return b == -1 or bombs[b].owner_inside   # you can step off the bomb you just dropped


func _enemy_can_enter(c: Vector2i, kind: String) -> bool:
	var t := GridKit.at(grid, c)
	if t == BL.WALL or (t == BL.CRATE and kind != "phantom"):
		return false
	return _bomb_at(c) == -1


func drop_bomb() -> void:
	if not is_playing() or (arena and not p1_alive) or _round_over_t > 0.0:
		return
	var c := Vector2i(roundi(player.pos.x), roundi(player.pos.y))
	if _owned("p1") >= max_bombs or _bomb_at(c) != -1 or GridKit.at(grid, c) != BL.FLOOR:
		Audio.play("error", 1.4, -8.0)
		return
	bombs.append({"cell": c, "fuse": fuse_time, "range": blast, "owner_inside": true, "owner": "p1"})
	Audio.play("tick", 0.8)
	UI.haptic(10)


## Cells a bomb's blast will cover (also used for the danger preview).
func blast_cells(b: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = [b.cell]
	for d in GridKit.DIRS:
		for i in range(1, int(b.range) + 1):
			var c: Vector2i = b.cell + d * i
			var t := GridKit.at(grid, c)
			if t == BL.WALL:
				break
			out.append(c)
			if t == BL.CRATE or _bomb_at(c) != -1:
				break
	return out


func _detonate(i: int) -> void:
	var b: Dictionary = bombs[i]
	bombs.remove_at(i)
	var chain: int = b.get("chain", 1)
	Achievements.set_stat_max(game_id, "best_chain", chain)
	if chain >= 2:
		fx.float_text(_px(Vector2(b.cell)) - Vector2(0, cell), "CHAIN x%d" % chain, Tokens.ACCENT, 30)
	var cells := blast_cells(b)
	Audio.play("pop", 0.7)
	Audio.play("explode", 1.5, -6.0)
	shake(8)
	for c in cells:
		flames[c] = FLAME_TIME
		if GridKit.at(grid, c) == BL.CRATE:
			_break_crate(c)
		var other := _bomb_at(c)
		if other != -1:
			bombs[other].fuse = minf(bombs[other].fuse, 0.08)   # chain reaction
			bombs[other].chain = maxi(int(bombs[other].get("chain", 1)), chain + 1)
		if items.has(c) and items[c] != "exit":
			items.erase(c)                                        # blasts burn exposed loot
	fx.burst(_px(Vector2(b.cell)), Color("#ffc93c"), 22, 320)
	fx.ring(_px(Vector2(b.cell)), Color("#ff5a7a"), cell * (1.0 + b.range))


func _break_crate(c: Vector2i) -> void:
	GridKit.set_tile(grid, c, BL.FLOOR)
	crates_broken += 1
	Achievements.add_stat(game_id, "crates")
	add_score(10)
	fx.burst(_px(Vector2(c)), Color("#c98f4a"), 10, 200, 400)
	if c == exit_cell:
		exit_revealed = true
		hud.banner("EXIT FOUND!", Tokens.SECONDARY, 0.6)
	elif loot.has(c):
		var k: String = loot[c]
		loot.erase(c)
		# Revealed after the blast fades so it isn't burned immediately.
		_pending.append({"cell": c, "kind": k, "t": FLAME_TIME + 0.05})


func _apply_item(c: Vector2i) -> void:
	var k: String = items[c]
	items.erase(c)
	Audio.play("powerup")
	if mode == "gems" and k == "gem":
		gems_got += 1
		add_score(100, _px(Vector2(c)), Tokens.ACCENT)
		fx.ring(_px(Vector2(c)), Tokens.ACCENT, cell * 2)
		_spawn_gem()
		return
	match k:
		"bomb":
			max_bombs += 1
			hud.banner("+1 BOMB", Tokens.ACCENT, 0.5)
		"range":
			blast += 1
			hud.banner("+1 RANGE", Tokens.ACCENT, 0.5)
		"speed":
			speed_bonus += 0.6
			player.speed = PLAYER_SPEED + speed_bonus
			hud.banner("SPEED UP", Tokens.ACCENT, 0.5)
		"shield":
			shield_t = 8.0
			hud.banner("SHIELD", Tokens.SECONDARY, 0.5)
		"gem":
			add_score(150, _px(Vector2(c)), Tokens.ACCENT)
			add_bonus_coins(3, _px(Vector2(c)))
	fx.ring(_px(Vector2(c)), Tokens.ACCENT, cell * 2)


# --- loop --------------------------------------------------------------------

func _game_update(delta: float) -> void:
	_t += delta
	invuln = maxf(0.0, invuln - delta)
	shield_t = maxf(0.0, shield_t - delta)
	if _round_over_t > 0.0:
		_round_over_t -= delta
		for c in flames.keys():
			flames[c] -= delta
			if flames[c] <= 0.0:
				flames.erase(c)
		if _round_over_t <= 0.0:
			_next_round()
		queue_redraw()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		if arena:
			_round_end("")
		elif mode in ["rush", "gems"]:
			end_game({"title": "Time up!"})
		else:
			end_game({"title": "Out of time!"})
		return
	# Player movement: joystick, held keys / gamepad (both stop on release)
	# or swipe (keeps going until a wall).
	var prefix := "p1" if two_player else "game"
	var held := _stick.direction if _stick.direction != Vector2i.ZERO else _held(prefix)
	if arena and not p1_alive:
		held = Vector2i.ZERO
	if held != Vector2i.ZERO:
		player.want = held
		_stop_next = false
	elif _last_input_stick:
		player.want = Vector2i.ZERO
		_stop_next = true        # released: finish the current step, then stop
	_last_input_stick = held != Vector2i.ZERO
	if _edge(prefix + "_action"):
		drop_bomb()
	var arrived := player.update(delta, _player_can_enter) if (not arena or p1_alive) else false
	if arrived and _stop_next:
		player.dir = Vector2i.ZERO
		_stop_next = false
	var pc := Vector2i(roundi(player.pos.x), roundi(player.pos.y))
	for b in bombs:
		if b.owner_inside and b.cell != pc and player.pos.distance_to(Vector2(b.cell)) > 0.8:
			b.owner_inside = false
	if arrived:
		if items.has(player.cell):
			_apply_item(player.cell)
		if not arena and exit_revealed and player.cell == exit_cell and _enemies_cleared():
			_level_clear()
			return
	# Bombs: tick fuses once, then pop everything that's due (chains may add more).
	for b in bombs:
		b.fuse -= delta
	var popped := true
	while popped:
		popped = false
		for i in bombs.size():
			if bombs[i].fuse <= 0.0:
				_detonate(i)
				popped = true
				break
	for c in flames.keys():
		flames[c] -= delta
		if flames[c] <= 0.0:
			flames.erase(c)
	for k in range(_pending.size() - 1, -1, -1):
		_pending[k].t -= delta
		if _pending[k].t <= 0.0:
			items[_pending[k].cell] = _pending[k].kind
			_pending.remove_at(k)
	# Damage
	if flames.has(pc) and invuln <= 0.0 and shield_t <= 0.0 and (not arena or p1_alive):
		_hurt()
		if state != State.PLAYING:
			return
	if mode == "rush" and not _has_crates():
		_refill_crates()
	if mode == "gems":
		_respawn_t -= delta
		if _respawn_t <= 0.0 and enemies.size() < int(diff(2, 3, 4)):
			var spots := _far_free_cells(enemies.map(func(e): return e.m.cell))
			spots = spots.filter(func(c): return (c - pc).length() > 4.0)
			if not spots.is_empty():
				_add_enemy(spots[0], "wanderer")
			_respawn_t = 4.0
	if arena:
		_step_rivals(delta)
		_check_round()
	_step_enemies(delta, pc)
	_update_info()
	queue_redraw()


var _last_input_stick := false
var _stop_next := false
var _pending: Array[Dictionary] = []     # loot waiting to appear once its blast fades


func _enemies_cleared() -> bool:
	return enemies.is_empty()


func _step_enemies(delta: float, pc: Vector2i) -> void:
	for idx in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[idx]
		var m: GridKit.Mover = e.m
		e.hit_t = maxf(0.0, e.hit_t - delta)
		var ec := Vector2i(roundi(m.pos.x), roundi(m.pos.y))
		if flames.has(ec) and e.hit_t <= 0.0:
			e.hp -= 1
			e.hit_t = 1.0
			if e.hp <= 0:
				_kill_enemy(idx)
				continue
			fx.burst(_px(m.pos), Color(BL.ENEMY[e.kind].color), 12, 200)
			Audio.play("hit")
		var can := func(c): return _enemy_can_enter(c, e.kind)
		if m.update(delta, can) or m.dir == Vector2i.ZERO:
			_think(e, pc, can)
		if m.pos.distance_to(player.pos) < 0.6 and invuln <= 0.0 and shield_t <= 0.0:
			_hurt()
			return
	if not enemies.is_empty() and enemies.any(func(x): return x.kind == "boss"):
		_boss_spawn -= delta
		if _boss_spawn <= 0.0 and enemies.size() < 8:
			_boss_spawn = 8.0
			var boss: Dictionary = enemies.filter(func(x): return x.kind == "boss")[0]
			var mm := GridKit.Mover.new(boss.m.cell)
			mm.speed = float(BL.ENEMY.wanderer.speed)
			enemies.append({"m": mm, "kind": "wanderer", "hp": 1, "hit_t": 0.5, "think": 0.0})
			Audio.play("tick", 0.5)


func _think(e: Dictionary, pc: Vector2i, can: Callable) -> void:
	var m: GridKit.Mover = e.m
	var hunt: bool = e.kind in ["chaser", "boss", "sprinter"]
	var blocked := func(t): return t == BL.WALL or (t == BL.CRATE and e.kind != "phantom")
	if hunt and (m.cell - pc).length() <= 7.0:
		var step := GridKit.step_toward(grid, m.cell, pc, blocked)
		if step != Vector2i.ZERO and can.call(m.cell + step):
			# Smart enemies won't walk into an active blast preview.
			if not _danger(m.cell + step) or rng.randf() < 0.2:
				m.want = step
				return
	var opts: Array[Vector2i] = []
	for d in GridKit.DIRS:
		if d != -m.dir and can.call(m.cell + d) and not _danger(m.cell + d):
			opts.append(d)
	if opts.is_empty():
		for d in GridKit.DIRS:
			if can.call(m.cell + d):
				opts.append(d)
	m.want = Vector2i.ZERO if opts.is_empty() else (m.dir if opts.has(m.dir) and rng.randf() < 0.55 else opts[rng.randi() % opts.size()])


func _danger(c: Vector2i) -> bool:
	if flames.has(c):
		return true
	for b in bombs:
		if b.fuse < 1.0 and blast_cells(b).has(c):
			return true
	return false


func _kill_enemy(idx: int) -> void:
	var e: Dictionary = enemies[idx]
	enemies.remove_at(idx)
	if mode == "gems":
		_respawn_t = 4.0
	var k: Dictionary = BL.ENEMY[e.kind]
	add_score(int(k.score), _px(e.m.pos), Color(k.color))
	fx.burst(_px(e.m.pos), Color(k.color), 20, 300)
	Audio.play("pop")
	if e.kind == "boss":
		Achievements.add_stat(game_id, "bosses")
		hud.banner("BOSS POPPED!", Tokens.ACCENT)
		shake(16)
	if enemies.is_empty() and not arena and mode not in ["rush", "gems"]:
		hud.banner("EXIT OPEN!" if exit_revealed else "FIND THE EXIT!", Tokens.SUCCESS, 0.7)
		Audio.play("levelup")


func _hurt() -> void:
	if arena:
		p1_alive = false
		Audio.play("hit")
		shake(12)
		UI.haptic(80)
		fx.burst(_px(player.pos), Color(_colors[1]), 24, 320)
		return
	lives -= 1
	invuln = INVULN
	Audio.play("hit")
	shake(12)
	UI.haptic(80)
	fx.burst(_px(player.pos), Color(_colors[1]), 20, 300)
	if lives <= 0:
		end_game({"title": "Popped!"})
		return
	hud.banner("%d LIVES LEFT" % lives if lives > 1 else "LAST LIFE!", Tokens.DANGER, 0.6)


func _level_clear() -> void:
	var bonus := 500 + int(time_left) * 5
	add_score(bonus)
	Audio.play("levelup")
	if mode == "levels":
		Achievements.set_stat_max(game_id, "top_level", level_n)
		var stars := 3 if lives >= _start_lives else (2 if lives == _start_lives - 1 else 1)
		complete_level(stars, {"lines": [["Crates", crates_broken], ["Time left", "%ds" % int(time_left)]]})
	elif mode == "endless":
		level_n += 1
		hud.banner("LEVEL %d" % level_n, Tokens.ACCENT)
		var keep := [max_bombs, blast, speed_bonus]
		_load()
		max_bombs = keep[0]
		blast = keep[1]
		speed_bonus = keep[2]
		player.speed = PLAYER_SPEED + speed_bonus
	else:
		end_game({"title": "Escaped!", "won": true})


func _update_info() -> void:
	if arena:
		var tl := "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
		if two_player:
			hud.set_info("P1 %d · P2 %d  %s" % [int(wins.get("p1", 0)), int(wins.get("p2", 0)), tl], "trophy")
		else:
			hud.set_info("R%d  won %d  %s" % [round_n, int(wins.get("p1", 0)), tl], "trophy")
		return
	if mode in ["rush", "gems"]:
		hud.set_timer(time_left)
		return
	hud.set_info("x%d  %d:%02d" % [lives, int(time_left) / 60, int(time_left) % 60], "heart")


## Season pass: every finished run (any mode) earns XP while a season runs.
func end_game(extra: Dictionary = {}) -> void:
	if state == State.OVER:
		return
	if mode != "test":
		pass_result = Pass.add_xp(Pass.xp_for_run(score, bool(extra.get("won", false))))
		if not pass_result.is_empty():
			var lines: Array = extra.get("lines", []).duplicate()
			lines.append(["Season pass XP", "+%d" % int(pass_result.added)])
			for n in pass_result.tiers:
				lines.append(["Pass tier %d" % int(n), Pass.reward_text(int(n))])
			extra["lines"] = lines
	super.end_game(extra)


func _result_lines() -> Array:
	if arena:
		var out: Array = [["Rounds played", round_n]]
		for id in wins:
			out.append([_bomber_name(id) + " rounds", wins[id]])
		return out
	if mode == "rush":
		return [["Crates", crates_broken], ["Lives", lives]]
	if mode == "gems":
		return [["Gems", gems_got], ["Lives", lives]]
	return [["Level", level_n], ["Crates", crates_broken], ["Lives", lives]]


# --- rendering ---------------------------------------------------------------

func _px(c: Vector2) -> Vector2:
	return origin + (c + Vector2(0.5, 0.5)) * cell


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("#1d2a24"))
	if grid.is_empty():
		return
	var gw := (grid[0] as PackedInt32Array).size()
	var gh := grid.size()
	draw_rect(Rect2(origin, Vector2(gw, gh) * cell), Color("#5aa35a"))
	# Danger preview for bombs about to pop
	var danger := {}
	for b in bombs:
		if b.fuse < 1.2:
			for c in blast_cells(b):
				danger[c] = true
	for y in gh:
		for x in gw:
			var c := Vector2i(x, y)
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			var t: int = grid[y][x]
			if t == BL.FLOOR:
				if (x + y) % 2 == 0:
					draw_rect(r, Color(1, 1, 1, 0.05))
				if danger.has(c):
					draw_rect(r.grow(-3), Color(1, 0.35, 0.35, 0.25 + 0.2 * sin(_t * 18.0)))
			elif t == BL.WALL:
				draw_rect(r, Color("#7a8094"))
				draw_rect(Rect2(r.position, Vector2(cell, cell * 0.25)), Color("#a2a8bc"))
				draw_rect(Rect2(r.position + Vector2(0, cell * 0.85), Vector2(cell, cell * 0.15)), Color("#5a5f72"))
			else:
				draw_rect(r.grow(-2), Color("#c98f4a"))
				draw_rect(r.grow(-6), Color("#e0a960"))
				draw_line(r.position + Vector2(6, 6), r.end - Vector2(6, 6), Color("#9a6630"), 3)
				draw_line(Vector2(r.end.x - 6, r.position.y + 6), Vector2(r.position.x + 6, r.end.y - 6), Color("#9a6630"), 3)
	# Exit
	if exit_revealed:
		var ep := _px(Vector2(exit_cell))
		var open := enemies.is_empty()
		for k in 3:
			draw_arc(ep, cell * (0.18 + k * 0.1) + (sin(_t * 5.0 + k) * 2.0 if open else 0.0), 0, TAU, 20,
				Color(Tokens.SECONDARY if open else Color("#7a8094"), 0.9 - k * 0.25), 4, true)
		if not open:
			ArcadeIcon.paint(self, "lock", Rect2(ep - Vector2(cell, cell) * 0.2, Vector2(cell, cell) * 0.4), Color("#d9dce8"))
	# Items
	for c in items:
		var ip := _px(Vector2(c))
		var k: String = items[c]
		var col: Color = {"bomb": Color("#ff5a7a"), "range": Color("#ffc93c"), "speed": Color("#5ee38a"), "shield": Color("#7fe7ff"), "gem": Color("#b46cff")}[k]
		draw_rect(Rect2(ip - Vector2(cell, cell) * 0.36, Vector2(cell, cell) * 0.72), Color(col, 0.35 + 0.15 * sin(_t * 6.0)))
		ArcadeIcon.paint(self, {"bomb": "bomb", "range": "bolt", "speed": "right", "shield": "heart", "gem": "star"}[k], Rect2(ip - Vector2(cell, cell) * 0.26, Vector2(cell, cell) * 0.52), col.lightened(0.3))
	# Bombs
	for b in bombs:
		var bp := _px(Vector2(b.cell))
		var pulse := 1.0 + 0.1 * sin(_t * (8.0 + 12.0 / maxf(0.2, b.fuse)))
		draw_circle(bp + Vector2(0, cell * 0.08), cell * 0.36 * pulse, Color(0, 0, 0, 0.3))
		draw_circle(bp, cell * 0.34 * pulse, Color(_bomb_cols[0]))
		draw_circle(bp + Vector2(-cell * 0.12, -cell * 0.12), cell * 0.08, Color(1, 1, 1, 0.5))
		draw_line(bp + Vector2(cell * 0.18, -cell * 0.24), bp + Vector2(cell * 0.3, -cell * 0.4), Color("#e9dcc0"), 3)
		ArcadeIcon.paint(self, "star", Rect2(bp + Vector2(cell * 0.2, -cell * 0.52), Vector2(cell, cell) * 0.22), Color(_bomb_cols[1]) if fmod(_t * 10.0, 2.0) < 1.0 else Color.WHITE)
	# Blasts: candy-coloured puffs, no realistic fire
	for c in flames:
		var fp := _px(Vector2(c))
		var a: float = flames[c] / FLAME_TIME
		var cols := [Color("#ffc93c"), Color("#ff8fb3"), Color("#7fe7ff")]
		for k in 3:
			draw_circle(fp + Vector2(cos(_t * 9.0 + k * 2.1), sin(_t * 9.0 + k * 2.1)) * cell * 0.12, cell * (0.42 - k * 0.08) * (0.6 + 0.4 * a), Color(cols[k], 0.85 * a))
	for e in enemies:
		_draw_enemy(e)
	for rv in rivals:
		if rv.alive and (rv.invuln <= 0.0 or fmod(_t * 12.0, 2.0) < 1.2):
			_draw_bomber(rv.m, rv.colors, 0.0, "P2" if rv.human else "")
	if (not arena or p1_alive) and (invuln <= 0.0 or fmod(_t * 12.0, 2.0) < 1.2):
		_draw_player()


func _draw_player() -> void:
	_draw_bomber(player, _colors, shield_t, "P1" if two_player else "")


func _draw_bomber(mv: GridKit.Mover, cols: Array, shield: float, tag: String) -> void:
	var p := _px(mv.pos)
	var r := cell * 0.36
	if shield > 0.0:
		draw_arc(p, r * 1.5, 0, TAU, 24, Color("#7fe7ff", 0.5 + 0.3 * sin(_t * 10.0)), 3, true)
	var bob := sin(_t * 14.0) * 2.0 if mv.moving else 0.0
	draw_circle(p + Vector2(0, 4), r, Color(0, 0, 0, 0.3))
	draw_circle(p + Vector2(0, bob), r, Color(cols[0]))
	draw_rect(Rect2(p + Vector2(-r, -r * 0.2 + bob), Vector2(r * 2, r * 0.3)), Color(cols[1]))   # headband
	var look := Vector2(mv.dir) * r * 0.15
	for s in [-1.0, 1.0]:
		draw_circle(p + Vector2(s * r * 0.35, r * 0.25 + bob) + look, r * 0.14, Color("#1b1b2b"))
	draw_circle(p + Vector2(0, -r * 1.05 + bob), r * 0.22, Color(cols[1]))
	if tag != "":
		draw_string(ThemeDB.fallback_font, p + Vector2(-cell * 0.5, -r * 1.5), tr(tag), HORIZONTAL_ALIGNMENT_CENTER, cell, int(cell * 0.38), Color(cols[1]).lightened(0.3))


func _draw_enemy(e: Dictionary) -> void:
	var m: GridKit.Mover = e.m
	var p := _px(m.pos)
	var col := Color(BL.ENEMY[e.kind].color)
	var r := cell * (0.48 if e.kind == "boss" else 0.36)
	if e.hit_t > 0.0 and fmod(_t * 16.0, 2.0) < 1.0:
		col = Color.WHITE
	match e.kind:
		"phantom":
			draw_circle(p, r, Color(col, 0.6))
			draw_rect(Rect2(p + Vector2(-r, 0), Vector2(r * 2, r * 0.8)), Color(col, 0.6))
		"chaser", "sprinter":
			var pts := PackedVector2Array()
			for k in 12:
				var a := k * TAU / 12.0
				var rr := r * (1.15 if k % 2 == 0 else 0.85)
				pts.append(p + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, col)
		"boss":
			draw_circle(p, r, col)
			for k in 3:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.6 + k * r * 0.6 - 8, -r * 0.8), p + Vector2(-r * 0.6 + k * r * 0.6, -r * 1.35), p + Vector2(-r * 0.6 + k * r * 0.6 + 8, -r * 0.8)]), Tokens.ACCENT)
			var hb := Rect2(p + Vector2(-r, r * 1.15), Vector2(r * 2, 6))
			draw_rect(hb, Color(0, 0, 0, 0.5))
			draw_rect(Rect2(hb.position, Vector2(hb.size.x * e.hp / 6.0, 6)), Tokens.DANGER)
		_:
			draw_circle(p, r, col)
	for s in [-1.0, 1.0]:
		draw_circle(p + Vector2(s * r * 0.38, -r * 0.1), r * 0.22, Color.WHITE)
		draw_circle(p + Vector2(s * r * 0.38, -r * 0.1) + Vector2(m.dir) * r * 0.08, r * 0.1, Color("#1b1b2b"))


# --- shared helpers for the extra modes ----------------------------------------

func _add_enemy(c: Vector2i, kind: String) -> void:
	var m := GridKit.Mover.new(c)
	m.speed = float(BL.ENEMY[kind].speed) * float(data.speed_mul) * float(diff(0.8, 1.0, 1.2))
	enemies.append({"m": m, "kind": kind, "hp": 6 if kind == "boss" else 1, "hit_t": 0.0, "think": 0.0})


## Floor cells well away from the start (and from `taken`), shuffled.
func _far_free_cells(taken: Array) -> Array:
	var out: Array = []
	for y in grid.size():
		for x in (grid[0] as PackedInt32Array).size():
			var c := Vector2i(x, y)
			if GridKit.at(grid, c) == BL.FLOOR and (c - BL.START).length() > 5.0 and not c in taken:
				out.append(c)
	return GridKit.shuffled(out, rng)


func _owned(id: String) -> int:
	var n := 0
	for b in bombs:
		if str(b.get("owner", "p1")) == id:
			n += 1
	return n


## Held direction from keyboard / gamepad actions (prefix "game", "p1", "p2").
func _held(prefix: String) -> Vector2i:
	for pair in [["_up", Vector2i.UP], ["_down", Vector2i.DOWN], ["_left", Vector2i.LEFT], ["_right", Vector2i.RIGHT]]:
		if Input.is_action_pressed(prefix + pair[0]):
			return pair[1]
	return Vector2i.ZERO


## True on the frame an action goes down (tracked here so it also works
## with Input.action_press from tests and any controller).
func _edge(action: String) -> bool:
	var now := Input.is_action_pressed(action)
	var was: bool = _action_prev.get(action, false)
	_action_prev[action] = now
	return now and not was


# --- Gem dash / Crate rush ------------------------------------------------------

func _spawn_gem() -> void:
	var spots: Array = []
	var pc := Vector2i(roundi(player.pos.x), roundi(player.pos.y))
	for y in grid.size():
		for x in (grid[0] as PackedInt32Array).size():
			var c := Vector2i(x, y)
			if GridKit.at(grid, c) == BL.FLOOR and not items.has(c) and _bomb_at(c) == -1 and (c - pc).length() > 3.0:
				spots.append(c)
	if not spots.is_empty():
		items[spots[rng.randi() % spots.size()]] = "gem"


func _has_crates() -> bool:
	for row in grid:
		if (row as PackedInt32Array).has(BL.CRATE):
			return true
	return false


func _refill_crates() -> void:
	var pc := Vector2i(roundi(player.pos.x), roundi(player.pos.y))
	for y in grid.size():
		for x in (grid[0] as PackedInt32Array).size():
			var c := Vector2i(x, y)
			if GridKit.at(grid, c) == BL.FLOOR and (c - pc).length() > 2.0 and _bomb_at(c) == -1 and not items.has(c) \
					and not flames.has(c) and rng.randf() < 0.6:
				GridKit.set_tile(grid, c, BL.CRATE)
	hud.banner("MORE CRATES!", Tokens.ACCENT, 0.6)


# --- Battle / two players -------------------------------------------------------

func fx_reset_rivals() -> void:
	rivals.clear()
	if not arena:
		return
	max_bombs = 1
	blast = 2
	speed_bonus = 0.0
	shield_t = 0.0
	player.speed = PLAYER_SPEED
	var count: int = 1 if two_player else int(diff(1, 2, 3))
	for i in count:
		var human := two_player and i == 0
		var m := GridKit.Mover.new(BL.CORNERS[i + 1])
		m.speed = PLAYER_SPEED * (1.0 if human else float(diff(0.75, 0.9, 1.0)))
		var id := "p2" if human else "bot%d" % (i + 1)
		rivals.append({"m": m, "id": id, "human": human, "alive": true, "max_bombs": 1, "blast": 2,
			"invuln": 1.0, "think": 0.0, "colors": RIVAL_COLORS[i], "stop_next": false, "was_held": false})
		if not wins.has(id):
			wins[id] = 0
	player.place(BL.START)


func _bomber_name(id: String) -> String:
	match id:
		"p1": return "Player 1" if two_player else "You"
		"p2": return "Player 2"
	return "CPU " + id.trim_prefix("bot")


func _rival_can_enter(c: Vector2i) -> bool:
	return GridKit.at(grid, c) == BL.FLOOR and _bomb_at(c) == -1


func rival_drop(r: Dictionary) -> bool:
	if not is_playing() or not r.alive or _round_over_t > 0.0:
		return false
	var c := Vector2i(roundi(r.m.pos.x), roundi(r.m.pos.y))
	if _owned(r.id) >= int(r.max_bombs) or _bomb_at(c) != -1 or GridKit.at(grid, c) != BL.FLOOR:
		return false
	bombs.append({"cell": c, "fuse": fuse_time, "range": int(r.blast), "owner_inside": false, "owner": r.id})
	Audio.play("tick", 0.9)
	return true


func _step_rivals(delta: float) -> void:
	for r in rivals:
		if not r.alive:
			continue
		var m: GridKit.Mover = r.m
		r.invuln = maxf(0.0, r.invuln - delta)
		var rc := Vector2i(roundi(m.pos.x), roundi(m.pos.y))
		if flames.has(rc) and r.invuln <= 0.0:
			r.alive = false
			fx.burst(_px(m.pos), Color(r.colors[1]), 24, 320)
			Audio.play("pop")
			if not r.human:
				add_score(500, _px(m.pos), Tokens.ACCENT)
			continue
		if r.human:
			var held: Vector2i = _p2_stick.direction if _p2_stick and _p2_stick.direction != Vector2i.ZERO else _held("p2")
			if held != Vector2i.ZERO:
				m.want = held
				r.stop_next = false
			elif r.was_held:
				m.want = Vector2i.ZERO
				r.stop_next = true
			r.was_held = held != Vector2i.ZERO
			if _edge("p2_action"):
				rival_drop(r)
			if m.update(delta, _rival_can_enter) and r.stop_next:
				m.dir = Vector2i.ZERO
				r.stop_next = false
		else:
			r.think -= delta
			# Bots only ever step into the cell they planned, so leftover
			# movement can't carry them past a corner into a blast.
			var target: Vector2i = r.get("target", m.cell)
			var arrived := m.update(delta, func(c): return c == target and _rival_can_enter(c))
			if arrived or (not m.moving and r.think <= 0.0):
				r.think = float(diff(0.45, 0.2, 0.08))
				_bot_think(r)
		if items.has(m.cell) and not m.moving:
			var k: String = items[m.cell]
			items.erase(m.cell)
			match k:
				"bomb": r.max_bombs = int(r.max_bombs) + 1
				"range": r.blast = int(r.blast) + 1
				"speed": m.speed += 0.6
			Audio.play("powerup", 0.8)


## Cells that will be (or are) on fire: flames plus every bomb's blast cross.
func _danger_map() -> Dictionary:
	var dm := {}
	for c in flames:
		dm[c] = true
	# Cautious: blasts are traced through crates too, because another blast may
	# break a crate first (or chain this bomb early) and extend the cross.
	for b in bombs:
		dm[b.cell] = true
		for d in GridKit.DIRS:
			for i in range(1, int(b.range) + 1):
				var c: Vector2i = b.cell + d * i
				if GridKit.at(grid, c) == BL.WALL:
					break
				dm[c] = true
	return dm


## BFS over walkable cells (no crates, walls, bombs or flames).
func _walk_bfs(start: Vector2i, max_d := 30) -> Dictionary:
	var dist := {start: 0}
	var prev := {}
	var q: Array[Vector2i] = [start]
	var i := 0
	while i < q.size():
		var c := q[i]
		i += 1
		if dist[c] >= max_d:
			continue
		for d in GridKit.DIRS:
			var n := c + d
			if dist.has(n) or not _rival_can_enter(n) or flames.has(n):
				continue
			dist[n] = dist[c] + 1
			prev[n] = c
			q.append(n)
	return {"dist": dist, "prev": prev}


func _first_step(r: Dictionary, start: Vector2i, goal: Vector2i) -> Vector2i:
	var c := goal
	if not r.prev.has(c):
		return Vector2i.ZERO
	while r.prev.has(c) and r.prev[c] != start:
		c = r.prev[c]
	return c - start


## Step toward the nearest cell outside `dm`, or ZERO if none is reachable.
func _escape_step(start: Vector2i, dm: Dictionary, max_d := 8) -> Vector2i:
	var r := _walk_bfs(start, max_d)
	var best := Vector2i(-99, -99)
	var bd := 999
	for c in r.dist:
		if not dm.has(c) and int(r.dist[c]) < bd:
			best = c
			bd = r.dist[c]
	if best.x < -50 or best == start:
		return Vector2i.ZERO
	return _first_step(r, start, best)


func _bomber_cells(except_id: String) -> Array:
	var out: Array = []
	if p1_alive and except_id != "p1":
		out.append(Vector2i(roundi(player.pos.x), roundi(player.pos.y)))
	for r in rivals:
		if r.alive and r.id != except_id:
			out.append(r.m.cell)
	return out


## Bot brain: flee danger, bomb crates / rivals when an escape exists,
## otherwise head for power-ups, rivals or the nearest crate.
func _bot_think(r: Dictionary) -> void:
	var m: GridKit.Mover = r.m
	var c := m.cell
	var dm := _danger_map()
	if dm.has(c):
		_bot_go(m, _escape_step(c, dm), r)
		return
	var others := _bomber_cells(r.id)
	if _owned(r.id) < int(r.max_bombs) and _bomb_at(c) == -1 and rng.randf() < float(diff(0.45, 0.8, 1.0)):
		var hyp := blast_cells({"cell": c, "range": int(r.blast)})
		var useful := false
		for x in hyp:
			if GridKit.at(grid, x) == BL.CRATE or x in others:
				useful = true
				break
		if useful:
			var dm2 := dm.duplicate()
			for x in hyp:
				dm2[x] = true
			var esc := _escape_step(c, dm2, int(fuse_time * m.speed) - 1)
			if esc != Vector2i.ZERO and rival_drop(r):
				_bot_go(m, esc, r)
				return
	var bfs := _walk_bfs(c, 20)
	var goal := Vector2i(-99, -99)
	var gd := 999
	var hunt := rng.randf() < float(diff(0.15, 0.45, 0.75))
	for x in bfs.dist:
		if x == c or dm.has(x):
			continue
		var d: int = bfs.dist[x]
		var score := 999
		if items.has(x) and d <= 6:
			score = d - 10
		elif hunt and not others.is_empty():
			var near := 99
			for o in others:
				near = mini(near, absi(o.x - x.x) + absi(o.y - x.y))
			score = d + near * 2
		else:
			for dd in GridKit.DIRS:
				if GridKit.at(grid, x + dd) == BL.CRATE:
					score = d
					break
		if score < gd:
			gd = score
			goal = x
	if goal.x > -50:
		var step := _first_step(bfs, c, goal)
		if not dm.has(c + step):
			_bot_go(m, step, r)
			return
	var opts: Array[Vector2i] = []
	for d in GridKit.DIRS:
		if _rival_can_enter(c + d) and not dm.has(c + d):
			opts.append(d)
	_bot_go(m, opts[rng.randi() % opts.size()] if not opts.is_empty() and rng.randf() < 0.5 else Vector2i.ZERO, r)


func _bot_go(m: GridKit.Mover, d: Vector2i, r: Dictionary) -> void:
	r["target"] = m.cell + d
	m.want = d
	if d == Vector2i.ZERO and not m.moving:
		m.dir = Vector2i.ZERO


func _check_round() -> void:
	if _round_over_t > 0.0 or state != State.PLAYING:
		return
	var alive: Array = []
	if p1_alive:
		alive.append("p1")
	for r in rivals:
		if r.alive:
			alive.append(r.id)
	if alive.size() <= 1:
		_round_end(alive[0] if alive.size() == 1 else "")


func _round_end(winner: String) -> void:
	if winner != "":
		wins[winner] = int(wins.get(winner, 0)) + 1
		hud.banner("%s WIN%s ROUND %d" % [_bomber_name(winner).to_upper(), "" if winner == "p1" and not two_player else "S", round_n], Tokens.SUCCESS if winner == "p1" else Tokens.ACCENT, 1.0)
		if winner == "p1":
			add_score(1000)
	else:
		hud.banner("DRAW!", Tokens.TEXT_MUTED, 1.0)
	Audio.play("levelup" if winner == "p1" else "gameover")
	for id in wins:
		if int(wins[id]) >= ROUNDS_TO_WIN:
			match_winner = id
	if match_winner == "" and round_n >= MAX_ROUNDS:
		var best := -1
		for id in wins:
			if int(wins[id]) > best:
				best = int(wins[id])
				match_winner = id
	_round_over_t = 1.6
	_update_info()


func _next_round() -> void:
	if match_winner != "":
		var title := ("%s wins!" % _bomber_name(match_winner)) if two_player or match_winner != "p1" else "You win the battle!"
		end_game({"title": title, "won": match_winner == "p1"})
		return
	round_n += 1
	_load()
	hud.banner("ROUND %d" % round_n, Tokens.ACCENT)
