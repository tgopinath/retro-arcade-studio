extends BaseGame
## Brick Breaker. Hand-rolled circle-vs-rect physics with sub-stepping (no
## physics engine), pooled power-ups and lasers, moving rows, explosive
## chain reactions and boss stages.

const COLS := 10
const BRICK_H := 34.0
const BALL_R := 11.0
const BASE_SPEED := 560.0
const MAX_SPEED := 940.0
const PADDLE_W := 140.0
const PADDLE_H := 22.0
const POWER_TIME := 12.0
const DROP_CHANCE := 0.13
const POWERS := ["wide", "multi", "laser", "slow", "life"]
const POWER_COLORS := {"wide": "#3ad1c8", "multi": "#b46cff", "laser": "#ff5a7a", "slow": "#7fe7ff", "life": "#5ee38a"}
const POWER_LETTER := {"wide": "W", "multi": "M", "laser": "L", "slow": "S", "life": "+"}
const HP_COLORS := ["#ffffff", "#3ad1c8", "#ffc93c", "#ff5a7a"]
const Codes := preload("res://games/brick_breaker/brick_codes.gd")
const EDITOR := preload("res://games/brick_breaker/brick_editor.gd")
const Themes := preload("res://games/brick_breaker/brick_themes.gd")
const LevelOfDay := preload("res://games/brick_breaker/brick_daily.gd")

var field := Rect2()
var brick_w := 60.0
var bricks: Array[Dictionary] = []      # {c, r, hp, max, kind, alive}
var row_motion: Dictionary = {}         # row -> {amp, speed, phase}
var balls: Array[Dictionary] = []       # {p: Vector2, v: Vector2, trail: PackedVector2Array}
var stuck := true                       # ball resting on the paddle
var paddle_x := 360.0
var paddle_w := PADDLE_W
var target_x := 360.0
var lives := 3
var lives_lost := 0
var drops: Array[Dictionary] = []       # {p, kind}
var lasers: Array[Vector2] = []
var timers := {"wide": 0.0, "laser": 0.0, "slow": 0.0}
var laser_cd := 0.0
var stun := 0.0
var boss: Dictionary = {}               # {p, hp, max, dir, cd, w, h}
var orbs: Array[Vector2] = []
var stage := 1
var broken := 0
var _t := 0.0
var _paddle_cols: Array = []
var _ball_col := Color.WHITE
var _rows_y0 := 0.0
var _sb_boss := StyleBoxFlat.new()
var _sb_brick := StyleBoxFlat.new()
var brick_theme := Themes.DEFAULT     # equipped "bricks" skin (see brick_themes.gd)
var start_lives := 3
var drop_chance := DROP_CHANCE
var editing := false          # mode "editor": this node only hosts the level editor
var _editor: Control
var lotd: Dictionary = {}     # mode "lotd": today's level (see brick_daily.gd)


# --- level editor host -------------------------------------------------------

## The hub's "Level editor" mode starts this scene with mode "editor"; it then
## shows the editor screen instead of a run.
func _ready() -> void:
	if str(Router.params.get("mode", "")) == "editor":
		editing = true
		game_id = str(Router.params.get("game_id", "brick_breaker"))
		game = Games.get_game(game_id)
		mode = "editor"
		var layer := CanvasLayer.new()
		add_child(layer)
		_editor = EDITOR.new()
		layer.add_child(_editor)
		return
	super._ready()


func handle_back() -> bool:
	if editing:
		return _editor.handle_back()
	return super.handle_back()


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	if mode == "custom":
		record_score = false     # custom walls are practice: no scores, stars or unlocks
	if mode == LevelOfDay.MODE:
		difficulty = "normal"    # everyone plays the same wall the same way
		lotd = LevelOfDay.level_for(str(Router.params.get("date", "")))
	start_lives = diff(5, 3, 2)
	drop_chance = diff(0.18, DROP_CHANCE, 0.09)
	_paddle_cols = equipped("paddle").get("colors", ["#3ad1c8", "#f4f6ff"])
	_ball_col = Color(equipped("ball").get("colors", ["#ffffff"])[0])
	brick_theme = str(equipped("bricks").get("id", Themes.DEFAULT))
	input.dragged.connect(func(p, _rel): target_x = p.x)
	input.touch_down.connect(func(p): target_x = p.x)
	input.tapped.connect(func(_p): _launch())
	_layout()


func _layout() -> void:
	var safe := Router.safe_margins()
	field = Rect2(Vector2(14 + safe.x, 160 + safe.y), Vector2(view_size.x - 28 - safe.x - safe.z, view_size.y - 200 - safe.y - safe.w))
	brick_w = field.size.x / COLS
	_rows_y0 = field.position.y + 70.0


func _on_resize() -> void:
	_layout()


func _paddle_y() -> float:
	return field.end.y - 70.0


func _game_reset() -> void:
	lives = start_lives
	lives_lost = 0
	stage = level if mode == "levels" else 1
	broken = 0
	_load_stage()


func _load_stage() -> void:
	bricks.clear()
	row_motion.clear()
	drops.clear()
	lasers.clear()
	orbs.clear()
	boss = {}
	for k in timers:
		timers[k] = 0.0
	paddle_w = _base_paddle_w()
	var data: Array
	if mode == "daily":
		data = BrickLevels._generate(11 + int(seed_value % 39))
	elif mode == "endless":
		data = BrickLevels.rows(((stage - 1) % BrickLevels.COUNT) + 1)
	elif mode == "test":
		data = BrickLevels.test_level()
	elif mode == LevelOfDay.MODE:
		data = lotd.rows
	elif mode == "custom":
		data = Codes.decode(str(Router.params.get("code", "")))
		if not Codes.playable(data):
			data = BrickLevels.rows(1)
	else:
		data = BrickLevels.rows(stage)
	for r in data.size():
		var line: String = data[r]
		if line.begins_with(">"):
			line = line.substr(1)
			row_motion[r] = {"amp": brick_w * 0.9, "speed": 1.2 + rng.randf() * 0.6, "phase": rng.randf() * TAU}
		if line.begins_with("B"):
			# Grows 1 hp per stage to 250, then 1 per 2 stages (500 hp on stage 500), then
			# 1 per 10 stages through the generated packs (600 hp on stage 1500).
			var hp := 25 + mini(stage, 50) * 3 + maxi(0, mini(stage, BrickLevels.V13_COUNT) - 50) + int(maxi(0, mini(stage, BrickLevels.V14_COUNT) - BrickLevels.V13_COUNT) * 0.5) \
				+ int(maxi(0, stage - BrickLevels.V14_COUNT) * 0.1)
			boss = {"p": Vector2(field.get_center().x, _rows_y0 + 50), "hp": hp, "max": hp, "dir": 1.0, "cd": 2.0, "w": 220.0, "h": 90.0}
			continue
		for c in mini(COLS, line.length()):
			var ch := line[c]
			if ch == ".":
				continue
			var kind := "normal"
			var hp := 1
			if ch == "#":
				kind = "steel"
				hp = 999
			elif ch == "x":
				kind = "explode"
			else:
				hp = clampi(int(ch), 1, 3)
			bricks.append({"c": c, "r": r, "hp": hp, "max": hp, "kind": kind, "alive": true})
	_reset_ball()
	_update_info()
	queue_redraw()


func _reset_ball() -> void:
	balls.clear()
	balls.append({"p": Vector2(paddle_x, _paddle_y() - PADDLE_H * 0.5 - BALL_R - 1), "v": Vector2.ZERO, "trail": PackedVector2Array()})
	stuck = true


func _game_start() -> void:
	if mode == LevelOfDay.MODE:
		hud.banner(str(lotd.title).to_upper(), Tokens.SECONDARY)
		return
	hud.banner(("BOSS STAGE %d" % stage) if not boss.is_empty() else ("STAGE %d" % stage), Tokens.SECONDARY)


# --- geometry ----------------------------------------------------------------

func brick_rect(b: Dictionary) -> Rect2:
	var x: float = field.position.x + b.c * brick_w
	if row_motion.has(b.r):
		var m: Dictionary = row_motion[b.r]
		x += sin(_t * m.speed + m.phase) * m.amp
		x = clampf(x, field.position.x, field.end.x - brick_w)
	return Rect2(Vector2(x + 3, _rows_y0 + (b.r + (3 if not boss.is_empty() else 0)) * BRICK_H + 3), Vector2(brick_w - 6, BRICK_H - 6))


func paddle_rect() -> Rect2:
	return Rect2(Vector2(paddle_x - paddle_w * 0.5, _paddle_y() - PADDLE_H * 0.5), Vector2(paddle_w, PADDLE_H))


func boss_rect() -> Rect2:
	return Rect2(boss.p - Vector2(boss.w, boss.h) * 0.5, Vector2(boss.w, boss.h))


# --- input -------------------------------------------------------------------

func _launch() -> void:
	if not is_playing() or not stuck:
		return
	stuck = false
	var a := deg_to_rad(rng.randf_range(-25, 25))
	balls[0].v = Vector2(sin(a), -cos(a)) * BASE_SPEED * _speed_mult()
	Audio.play("whoosh")


# --- simulation --------------------------------------------------------------

## Difficulty: ball speed and paddle width (Normal = the original tuning).
func _speed_mult() -> float:
	return diff(0.85, 1.0, 1.15)


func _max_speed() -> float:
	return MAX_SPEED * _speed_mult()


func _base_paddle_w() -> float:
	return diff(170.0, PADDLE_W, 116.0)


func _speed_scale() -> float:
	return 0.72 if timers.slow > 0.0 else 1.0


func _game_update(delta: float) -> void:
	_t += delta
	for k in timers:
		timers[k] = maxf(0.0, timers[k] - delta)
	paddle_w = _base_paddle_w() * (1.6 if timers.wide > 0.0 else 1.0)
	# Paddle: follow touch, or tilt when enabled.
	var tilt := SwipeInput.tilt()
	if tilt != 0.0:
		target_x = paddle_x + tilt * 1400.0 * delta
	if stun > 0.0:
		stun -= delta
	else:
		paddle_x = lerpf(paddle_x, target_x, minf(1.0, delta * 22.0))
	paddle_x = clampf(paddle_x, field.position.x + paddle_w * 0.5, field.end.x - paddle_w * 0.5)
	if stuck and not balls.is_empty():
		balls[0].p = Vector2(paddle_x, _paddle_y() - PADDLE_H * 0.5 - BALL_R - 1)
	else:
		_step_balls(delta)
	_step_drops(delta)
	_step_lasers(delta)
	if not boss.is_empty():
		_step_boss(delta)
	if balls.is_empty():
		_lose_life()
	elif _cleared():
		_stage_clear()
	_update_info()
	queue_redraw()


func _step_balls(delta: float) -> void:
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var speed: float = b.v.length() * _speed_scale()
		var dist := speed * delta
		var steps := maxi(1, ceili(dist / (BALL_R * 0.6)))
		var dt := delta / steps
		var lost := false
		for s in steps:
			b.p += b.v * _speed_scale() * dt
			if _collide_walls(b) == -1:
				lost = true
				break
			_collide_paddle(b)
			_collide_bricks(b)
			if not boss.is_empty() and _hit_circle_rect(b, boss_rect()):
				_damage_boss(2, b.p)
		if lost:
			balls.remove_at(i)
		else:
			var tr: PackedVector2Array = b.trail
			tr.append(b.p)
			if tr.size() > 8:
				tr.remove_at(0)
			b.trail = tr


## Returns -1 if the ball fell out.
func _collide_walls(b: Dictionary) -> int:
	if b.p.x < field.position.x + BALL_R:
		b.p.x = field.position.x + BALL_R
		b.v.x = absf(b.v.x)
		Audio.play("bounce", 1.3, -8.0)
	elif b.p.x > field.end.x - BALL_R:
		b.p.x = field.end.x - BALL_R
		b.v.x = -absf(b.v.x)
		Audio.play("bounce", 1.3, -8.0)
	if b.p.y < field.position.y + BALL_R:
		b.p.y = field.position.y + BALL_R
		b.v.y = absf(b.v.y)
		Audio.play("bounce", 1.3, -8.0)
	if b.p.y > field.end.y + BALL_R * 2:
		return -1
	# Never let the ball travel almost horizontally forever.
	if absf(b.v.y) < b.v.length() * 0.22:
		b.v.y = signf(b.v.y if b.v.y != 0 else -1.0) * b.v.length() * 0.22
	return 0


func _collide_paddle(b: Dictionary) -> void:
	var pr := paddle_rect()
	if b.v.y <= 0.0:
		return
	if b.p.y + BALL_R < pr.position.y or b.p.y - BALL_R > pr.end.y:
		return
	if b.p.x < pr.position.x - BALL_R or b.p.x > pr.end.x + BALL_R:
		return
	var off := clampf((b.p.x - paddle_x) / (paddle_w * 0.5), -1.0, 1.0)
	var ang := deg_to_rad(off * 62.0)
	var sp := minf(b.v.length() * 1.01, _max_speed())
	b.v = Vector2(sin(ang), -cos(ang)) * sp
	b.p.y = pr.position.y - BALL_R - 0.5
	Audio.play("bounce")
	UI.haptic(6)
	fx.burst(b.p + Vector2(0, BALL_R), Color(_paddle_cols[0]), 6, 140, 300)


## Circle vs rect; reflects the ball. Returns true on contact.
func _hit_circle_rect(b: Dictionary, r: Rect2) -> bool:
	var cx := clampf(b.p.x, r.position.x, r.end.x)
	var cy := clampf(b.p.y, r.position.y, r.end.y)
	var d: Vector2 = b.p - Vector2(cx, cy)
	if d.length_squared() > BALL_R * BALL_R:
		return false
	var n: Vector2
	if d.length_squared() < 0.0001:
		# Centre inside: push out along the shallowest axis.
		var dx := minf(b.p.x - r.position.x, r.end.x - b.p.x)
		var dy := minf(b.p.y - r.position.y, r.end.y - b.p.y)
		n = Vector2(signf(b.p.x - r.get_center().x), 0) if dx < dy else Vector2(0, signf(b.p.y - r.get_center().y))
	else:
		n = d.normalized()
	if b.v.dot(n) < 0.0:
		b.v = b.v - 2.0 * b.v.dot(n) * n
	b.p = Vector2(cx, cy) + n * (BALL_R + 0.5)
	return true


func _collide_bricks(b: Dictionary) -> bool:
	for br in bricks:
		if not br.alive:
			continue
		var r := brick_rect(br)
		if not r.grow(BALL_R).has_point(b.p):
			continue
		if _hit_circle_rect(b, r):
			_damage(br, r.get_center())
			b.v = b.v.normalized() * minf(b.v.length() + 4.0, _max_speed())
			return true
	return false


func _damage(br: Dictionary, at: Vector2) -> void:
	if br.kind == "steel":
		Audio.play("tick", 1.6, -6.0)
		fx.burst(at, Color("#9aa4c7"), 6, 120, 0)
		return
	br.hp -= 1
	if br.hp > 0:
		Audio.play("bounce", 0.8)
		fx.burst(at, Color(HP_COLORS[clampi(br.hp, 0, 3)]), 8, 160, 200)
		add_score(5)
		return
	_break(br, at)


func _break(br: Dictionary, at: Vector2) -> void:
	if not br.alive:
		return
	br.alive = false
	broken += 1
	Achievements.add_stat(game_id, "bricks")
	var col := _brick_color(br)
	fx.burst(at, col, 18, 300, 500)
	add_score(10 * int(br.max), at, col.lightened(0.3))
	Audio.play_varied("pop")
	if rng.randf() < drop_chance:
		drops.append({"p": at, "kind": POWERS[rng.randi() % POWERS.size()]})
	if br.kind == "explode":
		Audio.play("explode")
		shake(10)
		fx.ring(at, Tokens.DANGER, brick_w * 2.2)
		for o in bricks:
			if o.alive and o.kind != "steel" and absi(o.c - br.c) <= 1 and absi(o.r - br.r) <= 1:
				_break(o, brick_rect(o).get_center())   # chain reaction


func _step_drops(delta: float) -> void:
	var pr := paddle_rect().grow(10)
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		d.p.y += 260.0 * delta
		if pr.has_point(d.p):
			_apply_power(d.kind)
			drops.remove_at(i)
		elif d.p.y > field.end.y:
			drops.remove_at(i)


func _apply_power(kind: String) -> void:
	Audio.play("powerup")
	UI.haptic(20)
	var col := Color(POWER_COLORS[kind])
	fx.ring(Vector2(paddle_x, _paddle_y()), col, 120)
	hud.banner({"wide": "WIDE PADDLE", "multi": "MULTI-BALL", "laser": "LASERS", "slow": "SLOW BALL", "life": "+1 LIFE"}[kind], col, 0.6)
	match kind:
		"wide", "laser", "slow":
			timers[kind] = POWER_TIME
		"life":
			lives += 1
		"multi":
			if stuck:
				_launch()
			var spawned: Array[Dictionary] = []
			for b in balls:
				for a in [-0.45, 0.45]:
					if balls.size() + spawned.size() >= 9:
						break
					spawned.append({"p": b.p, "v": b.v.rotated(a), "trail": PackedVector2Array()})
			balls.append_array(spawned)
			Achievements.set_stat_max(game_id, "max_balls", balls.size())


func _step_lasers(delta: float) -> void:
	if timers.laser > 0.0 and not stuck:
		laser_cd -= delta
		if laser_cd <= 0.0:
			laser_cd = 0.32
			var pr := paddle_rect()
			lasers.append(Vector2(pr.position.x + 10, pr.position.y))
			lasers.append(Vector2(pr.end.x - 10, pr.position.y))
			Audio.play("tick", 2.0, -10.0)
	for i in range(lasers.size() - 1, -1, -1):
		lasers[i].y -= 900.0 * delta
		var hit := false
		for br in bricks:
			if br.alive and brick_rect(br).has_point(lasers[i]):
				_damage(br, lasers[i])
				hit = true
				break
		if not hit and not boss.is_empty() and boss_rect().has_point(lasers[i]):
			_damage_boss(1, lasers[i])
			hit = true
		if hit or lasers[i].y < field.position.y:
			lasers.remove_at(i)


func _step_boss(delta: float) -> void:
	boss.p.x += boss.dir * (120.0 + mini(stage, 60) * 4.0) * delta
	if boss.p.x < field.position.x + boss.w * 0.5 or boss.p.x > field.end.x - boss.w * 0.5:
		boss.dir *= -1.0
		boss.p.x = clampf(boss.p.x, field.position.x + boss.w * 0.5, field.end.x - boss.w * 0.5)
	boss.cd -= delta
	if boss.cd <= 0.0:
		boss.cd = maxf(0.8, 2.4 - stage * 0.03)
		orbs.append(boss.p + Vector2(0, boss.h * 0.5))
		Audio.play("tick", 0.6, -4.0)
	var pr := paddle_rect()
	for i in range(orbs.size() - 1, -1, -1):
		orbs[i].y += (300.0 + mini(stage, 60) * 3.0) * delta
		if pr.grow(8).has_point(orbs[i]):
			stun = 1.0
			Audio.play("hit")
			shake(8)
			fx.burst(orbs[i], Color("#b46cff"), 14, 200)
			orbs.remove_at(i)
		elif orbs[i].y > field.end.y:
			orbs.remove_at(i)


func _damage_boss(n: int, at: Vector2) -> void:
	boss.hp -= n
	add_score(25 * n, at, Tokens.ACCENT)
	fx.burst(at, Color("#b46cff"), 10, 220)
	Audio.play("hit", 1.2)
	if boss.hp <= 0:
		var p: Vector2 = boss.p
		boss = {}
		orbs.clear()
		add_score(1000, p, Tokens.ACCENT)
		Achievements.add_stat(game_id, "bosses")
		Audio.play("explode")
		shake(20)
		for k in 4:
			fx.burst(p + Vector2(randf_range(-80, 80), randf_range(-30, 30)), Color("#b46cff"), 28, 420)
		fx.ring(p, Tokens.ACCENT, 300)
		hud.banner("BOSS DOWN!", Tokens.ACCENT)


func _cleared() -> bool:
	if not boss.is_empty():
		return false
	for br in bricks:
		if br.alive and br.kind != "steel":
			return false
	return true


func _stage_clear() -> void:
	var bonus := 500 + lives * 100
	add_score(bonus)
	Achievements.set_stat_max(game_id, "top_stage", stage)
	var stars := 3 if lives_lost == 0 else (2 if lives_lost == 1 else 1)
	if mode == "custom":
		end_game({"title": "Your wall is cleared!", "won": true, "stars": stars})
	elif mode == LevelOfDay.MODE:
		var r := LevelOfDay.report(stars, score)
		var lines: Array = [["Level of the day", str(lotd.title)]]
		if r.reward > 0:
			lines.append(["First clear today", "+%d" % int(r.reward)])
		end_game({"title": "Level of the day cleared!", "won": true, "stars": stars, "lines": lines,
			"buttons": [["Copy level code", "list", func():
				DisplayServer.clipboard_set(Codes.encode(lotd.rows))
				UI.toast("Level code copied", "check", Tokens.SUCCESS), "CopyLotdCode"]]})
	elif mode == "levels":
		complete_level(stars, {"lines": [["Bricks", broken], ["Lives lost", lives_lost]]})
	elif mode == "endless":
		stage += 1
		hud.banner("STAGE %d" % stage, Tokens.SUCCESS)
		Audio.play("levelup")
		_load_stage()
	else:
		end_game({"title": "Wall cleared!", "won": true})


func _lose_life() -> void:
	lives -= 1
	lives_lost += 1
	Audio.play("hit")
	shake(12)
	UI.haptic(60)
	timers.wide = 0.0
	timers.laser = 0.0
	if lives <= 0:
		end_game({"title": "Out of balls"})
		return
	hud.banner("%d LIVES LEFT" % lives if lives > 1 else "LAST LIFE!", Tokens.DANGER, 0.6)
	_reset_ball()


func _update_info() -> void:
	hud.set_lives(lives, maxi(3, start_lives))


func _result_lines() -> Array:
	if mode == "custom":
		return [["Custom wall", "Slot %d" % int(Router.params.get("slot", 1))], ["Bricks broken", broken]]
	if mode == LevelOfDay.MODE:
		return [["Wall", "%s  ·  %s" % [str(lotd.title), str(lotd.date)]], ["Bricks broken", broken]]
	return [["Stage", stage], ["Bricks broken", broken]]


# --- rendering -----------------------------------------------------------------

func _brick_color(br: Dictionary) -> Color:
	return Themes.brick_color(brick_theme, br, palette())


func _draw() -> void:
	if editing:
		return
	draw_rect(Rect2(Vector2.ZERO, view_size), Tokens.BG_BOTTOM)
	draw_rect(field, Color(Themes.get_theme(brick_theme).field))
	for i in 6:
		var y := field.position.y + field.size.y * (i / 6.0)
		draw_line(Vector2(field.position.x, y), Vector2(field.end.x, y), Color(game.color, 0.04), 2)
	draw_rect(field, Color(game.color, 0.35), false, 3)
	for br in bricks:
		if not br.alive:
			continue
		var r := brick_rect(br)
		Themes.draw_brick(self, brick_theme, r, br, _brick_color(br), _t, _sb_brick)
	if not boss.is_empty():
		_draw_boss()
	for o in orbs:
		draw_circle(o, 13, Color("#b46cff", 0.3))
		draw_circle(o, 8, Color("#e0c9ff"))
	for l in lasers:
		draw_line(l, l + Vector2(0, 22), Color("#ff5a7a"), 5)
		draw_line(l, l + Vector2(0, 22), Color.WHITE, 2)
	var font := ThemeDB.fallback_font
	for d in drops:
		var col := Color(POWER_COLORS[d.kind])
		var rr := Rect2(d.p - Vector2(30, 14), Vector2(60, 28))
		draw_rect(rr.grow(4), Color(col, 0.25))
		draw_rect(rr, col)
		draw_string(font, rr.position + Vector2(0, 22), POWER_LETTER[d.kind], HORIZONTAL_ALIGNMENT_CENTER, 60, 22, Tokens.BG_BOTTOM)
	# Paddle
	var pr := paddle_rect()
	var pc := Color(_paddle_cols[0]) if stun <= 0.0 else Color("#6b7280")
	draw_rect(pr.grow(6), Color(pc, 0.18))
	draw_rect(pr, pc)
	draw_rect(Rect2(pr.position + Vector2(8, 4), Vector2(pr.size.x - 16, 5)), Color(_paddle_cols[1], 0.7))
	if timers.laser > 0.0:
		draw_rect(Rect2(pr.position + Vector2(4, -10), Vector2(10, 10)), Color("#ff5a7a"))
		draw_rect(Rect2(Vector2(pr.end.x - 14, pr.position.y - 10), Vector2(10, 10)), Color("#ff5a7a"))
	# Balls with trails
	for b in balls:
		var tr: PackedVector2Array = b.trail
		for k in tr.size():
			draw_circle(tr[k], BALL_R * (0.3 + 0.6 * k / 8.0), Color(_ball_col, 0.08 + 0.05 * k))
		draw_circle(b.p, BALL_R + 5, Color(_ball_col, 0.2))
		draw_circle(b.p, BALL_R, _ball_col)
	if stuck and is_playing():
		draw_string(font, Vector2(field.position.x, _paddle_y() - 90), tr("Tap to launch"), HORIZONTAL_ALIGNMENT_CENTER, field.size.x, 28, Color(1, 1, 1, 0.5 + 0.3 * sin(_t * 4.0)))


func _draw_boss() -> void:
	var r := boss_rect()
	var c := Color("#b46cff")
	var bob := sin(_t * 3.0) * 4.0
	r.position.y += bob
	_sb_boss.shadow_color = Color(c, 0.35)
	_sb_boss.shadow_size = 18
	_sb_boss.bg_color = c
	_sb_boss.set_corner_radius_all(28)
	_sb_boss.border_color = c.darkened(0.4)
	_sb_boss.border_width_bottom = 10
	draw_style_box(_sb_boss, r)
	for s in [-1.0, 1.0]:
		var e: Vector2 = r.get_center() + Vector2(48 * s, -8)
		draw_circle(e, 18, Color.WHITE)
		var look := (Vector2(paddle_x, _paddle_y()) - e).normalized() * 6.0
		draw_circle(e + look, 8, Color("#1b1b2b"))
	draw_rect(Rect2(r.get_center() + Vector2(-40, 22), Vector2(80, 10)), Color("#1b1b2b"))
	# HP bar
	var hb := Rect2(Vector2(field.position.x + 40, field.position.y + 18), Vector2(field.size.x - 80, 14))
	draw_rect(hb, Color(0, 0, 0, 0.4))
	draw_rect(Rect2(hb.position, Vector2(hb.size.x * float(boss.hp) / boss.max, hb.size.y)), Tokens.DANGER)
