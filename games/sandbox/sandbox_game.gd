extends BaseGame
## Pop Lab — the framework sandbox game. Bubbles spawn, shrink and vanish;
## tap them to pop. Exercises scoring, combos, lives, coins, levels, daily
## seeding, skins, particles, shake and on-screen feedback.

const TIME_ATTACK_SECONDS := 30.0

var bubbles: Array[Dictionary] = []
var lives := 3
var combo := 1
var best_combo := 1
var pops := 0
var _spawn_timer := 0.0
var _last_pop := -10.0
var _time_left := TIME_ATTACK_SECONDS
var _level_target := 0
var _colors: Array = []


func _game_setup() -> void:
	_colors = equipped("bubbles").get("colors", ["#ff5a7a"])
	input.touch_down.connect(_on_touch)
	if mode == "levels":
		_level_target = 120 + level * 60


func _game_reset() -> void:
	bubbles.clear()
	lives = 3
	combo = 1
	_spawn_timer = 0.3
	_time_left = TIME_ATTACK_SECONDS
	_update_info()


func _game_start() -> void:
	if mode == "levels":
		hud.banner("Reach %d" % _level_target, Tokens.SECONDARY)


func _game_update(delta: float) -> void:
	if mode == "time":
		_time_left -= delta
		if _time_left <= 0.0:
			_time_left = 0.0
			end_game({"title": "Time!"})
			return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn()
		var speed_up := clampf(score / 600.0, 0.0, 1.0)
		_spawn_timer = lerpf(0.85, 0.32, speed_up)
	for i in range(bubbles.size() - 1, -1, -1):
		var b := bubbles[i]
		b.age += delta
		if b.age >= b.life:
			bubbles.remove_at(i)
			if b.kind == "normal":
				_miss(b.pos)
	_update_info()
	queue_redraw()
	if mode == "levels" and score >= _level_target:
		complete_level(clampi(lives, 1, 3), {"lines": [["Lives left", lives]]})


func _spawn() -> void:
	var top := 210.0 + Router.safe_margins().y
	var r := rng.randf_range(46.0, 70.0)
	var pos := Vector2(rng.randf_range(r + 20, view_size.x - r - 20), rng.randf_range(top + r, view_size.y - r - 60))
	var roll := rng.randf()
	var kind := "normal"
	if roll < 0.08:
		kind = "gold"
	elif roll < 0.2 and score > 60:
		kind = "bomb"
	var life := lerpf(2.2, 1.1, clampf(score / 800.0, 0.0, 1.0))
	bubbles.append({"pos": pos, "r": r, "age": 0.0, "life": life, "kind": kind,
		"color": Color(_colors[rng.randi() % _colors.size()])})


func _on_touch(pos: Vector2) -> void:
	if not is_playing():
		return
	for i in range(bubbles.size() - 1, -1, -1):
		var b := bubbles[i]
		var rad: float = b.r * _scale_of(b)
		if pos.distance_to(b.pos) <= rad + 16.0:
			bubbles.remove_at(i)
			_pop(b)
			return


func _pop(b: Dictionary) -> void:
	if b.kind == "bomb":
		Audio.play("explode")
		fx.burst(b.pos, Color("#2b2b3a"), 26, 360)
		fx.ring(b.pos, Tokens.DANGER, 120)
		shake(16)
		_lose_life()
		return
	if run_time - _last_pop < 0.9:
		combo = mini(combo + 1, 10)
	else:
		combo = 1
	_last_pop = run_time
	best_combo = maxi(best_combo, combo)
	if combo >= 8:
		Achievements.unlock(game_id, "combo_8")
	if combo >= 3 and combo % 3 == 0:
		hud.banner("COMBO x%d" % combo)
	pops += 1
	Achievements.add_stat(game_id, "pops")
	var pts := 10 * combo
	add_score(pts, b.pos + Vector2(0, -b.r))
	Audio.play("pop", 0.9 + combo * 0.05)
	fx.burst(b.pos, b.color, 18 + combo * 2, 300)
	fx.ring(b.pos, b.color, b.r * 1.8)
	if b.kind == "gold":
		add_bonus_coins(1, b.pos)
		fx.burst(b.pos, Tokens.ACCENT, 20, 260)
	UI.haptic(10)


func _miss(pos: Vector2) -> void:
	combo = 1
	fx.float_text(pos, "miss", Tokens.TEXT_MUTED, 28)
	_lose_life()


func _lose_life() -> void:
	if mode == "time":
		add_score(-20)
		Audio.play("hit")
		return
	lives -= 1
	Audio.play("hit")
	shake(10)
	_update_info()
	if lives <= 0:
		end_game()


func _update_info() -> void:
	if mode == "time":
		hud.set_info("%ds" % ceili(_time_left))
	else:
		hud.set_info("Lives %d" % lives)


func _result_lines() -> Array:
	var lines := [["Bubbles popped", pops], ["Best combo", "x%d" % best_combo]]
	if mode == "levels":
		lines.append(["Target", _level_target])
	return lines


func _scale_of(b: Dictionary) -> float:
	var t: float = b.age / b.life
	var pop_in := minf(1.0, b.age / 0.15)
	return pop_in * (1.0 - 0.55 * t)


func _draw() -> void:
	# Play-field backdrop
	draw_rect(Rect2(Vector2.ZERO, view_size), Tokens.BG_BOTTOM)
	for i in 12:
		draw_circle(Vector2(view_size.x * (i % 4 + 0.5) / 4.0, view_size.y * (i / 4 + 0.6) / 3.2), 140, Color(game.color, 0.03))
	for b in bubbles:
		var s := _scale_of(b)
		var r: float = b.r * s
		var p: Vector2 = b.pos
		var col: Color = b.color
		if b.kind == "gold":
			col = Tokens.ACCENT
		elif b.kind == "bomb":
			col = Color("#2b2b3a")
		draw_circle(p + Vector2(0, 6), r, Color(0, 0, 0, 0.25))
		draw_circle(p, r, col)
		draw_circle(p - Vector2(r, r) * 0.32, r * 0.22, Color(1, 1, 1, 0.45))
		# Remaining-life ring
		var left: float = 1.0 - b.age / b.life
		draw_arc(p, r + 8, -PI / 2, -PI / 2 + TAU * left, 32, Color(1, 1, 1, 0.5), 4, true)
		if b.kind == "bomb":
			ArcadeIcon.paint(self, "close", Rect2(p - Vector2(r, r) * 0.5, Vector2(r, r)), Tokens.DANGER)
		elif b.kind == "gold":
			ArcadeIcon.paint(self, "coin", Rect2(p - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9), Color.WHITE)
