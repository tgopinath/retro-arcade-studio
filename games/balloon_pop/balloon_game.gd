extends BaseGame
## Balloon Pop. A buoyant balloon character: hold to rise, release to fall.
## The world scrolls left with obstacle patterns (vine gates, pinwheels,
## birds), target balloons for combos, bonus balloons and stars.

const PLAYER_R := 36.0
const LIFT := -1650.0
const GRAVITY := 760.0
const MAX_VY := 620.0
const BASE_SPEED := 230.0
const MAX_SPEED := 470.0
const RUSH_TIME := 60.0
const COMBO_WINDOW := 1.6
const SHIELD_TIME := 6.0
const MAGNET_TIME := 6.0
const MAGNET_RADIUS := 300.0
const LEVELS := 40
const RANKS := [[0, "Rookie"], [50, "Floater"], [200, "Sky scout"], [500, "Cloud ace"], [1200, "Sky captain"], [3000, "Balloon legend"]]
const PX_PER_M := 30.0
const ENV_LEN := 400.0       # metres per environment
const ENVS := [
	{"name": "Meadow", "top": "#7fd3ff", "bottom": "#d9f4ff", "hill": "#6cc56b", "hill2": "#4fa857"},
	{"name": "Sunset", "top": "#ff8f6b", "bottom": "#ffd3a1", "hill": "#c2627e", "hill2": "#97496a"},
	{"name": "Candy land", "top": "#ffb3e0", "bottom": "#fff0fa", "hill": "#ff7fc0", "hill2": "#b46cff"},
	{"name": "Starry night", "top": "#1b1f4a", "bottom": "#3c3f86", "hill": "#2d3a6b", "hill2": "#232c55"},
]

var px := 200.0
var py := 600.0
var vy := 0.0
var speed := BASE_SPEED
var distance := 0.0
var time_left := RUSH_TIME
var shield := 0.0
var magnet := 0.0
var course: Dictionary = {}           # levels mode: {length, pop_goal, star_goal, kinds, env}
var level_done := false
var combo := 0
var best_combo := 0
var combo_t := 0.0
var pops := 0
var stars := 0
var obstacles: Array[Dictionary] = []   # {kind, x, y, w, h, gap, phase, vy, r}
var targets: Array[Dictionary] = []     # {x, y, kind, r, phase}
var clouds: Array[Vector3] = []
var top_y := 160.0
var ground_y := 1200.0
var _obs_gap := 0.0
var _tgt_gap := 0.0
var _t := 0.0
var _cols: Array = []
var _popped := false
var _squash := 0.0


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_cols = equipped("balloon").get("colors", ["#ff5a7a", "#ffd6e0"])
	if mode == "levels":
		course = course_for(level)
	var owned := 0
	for it in game.skin_slot("balloon").items:
		if Economy.owns(game_id, it.id):
			owned += 1
	Achievements.set_stat_max(game_id, "skins", owned)
	input.touch_down.connect(func(_p):
		if is_playing():
			vy = minf(vy, -120.0)   # a crisp hop on every press
			_squash = 1.0
			Audio.play("whoosh", 1.8, -14.0))
	# Releasing cuts most upward momentum so "let go to descend" feels immediate.
	input.touch_up.connect(func(_p):
		if is_playing() and vy < 0.0:
			vy *= 0.3)
	_layout()


func _layout() -> void:
	var safe := Router.safe_margins()
	top_y = 150.0 + safe.y
	ground_y = view_size.y - 70.0 - safe.w
	px = view_size.x * 0.28


func _on_resize() -> void:
	_layout()


func _game_reset() -> void:
	py = (top_y + ground_y) * 0.5
	vy = 0.0
	speed = BASE_SPEED
	distance = 0.0
	time_left = RUSH_TIME
	shield = 0.0
	magnet = 0.0
	level_done = false
	if mode == "levels":
		rng.seed = 7919 * level + 13      # the same course every time
	combo = 0
	best_combo = 0
	pops = 0
	stars = 0
	_popped = false
	obstacles.clear()
	targets.clear()
	clouds.clear()
	for i in 6:
		clouds.append(Vector3(rng.randf_range(0, view_size.x), rng.randf_range(top_y, ground_y * 0.6), rng.randf_range(0.6, 1.4)))
	_obs_gap = 420.0 if mode != "rush" else 700.0
	_tgt_gap = 120.0
	_update_info()
	queue_redraw()


func env() -> Dictionary:
	if mode == "levels" and not course.is_empty():
		return ENVS[int(course.env) % ENVS.size()]
	return ENVS[int(distance / ENV_LEN) % ENVS.size()]


## Numbered level n (1..40): a fixed-length course with a pop goal. Hazards
## are introduced gradually (vines, then pinwheels, then birds) and the
## course gets longer and faster. Deterministic from n.
static func course_for(n: int) -> Dictionary:
	n = clampi(n, 1, LEVELS)
	var kinds := ["gate"]
	if n >= 6:
		kinds.append("pinwheel")
	if n >= 13:
		kinds.append("bird")
	return {"length": 220 + n * 14, "pop_goal": 8 + n * 2 / 5, "star_goal": 3 + n / 10, "kinds": kinds,
		"env": (n - 1) / 10, "diff": clampf((n - 1) / 39.0, 0.0, 0.85)}


## Stars for a finished course: 1 for finishing, 2 for the pop goal, 3 for
## the pop goal plus the star goal.
static func course_stars(c: Dictionary, n_pops: int, n_stars: int) -> int:
	if n_pops < int(c.pop_goal):
		return 1
	return 3 if n_stars >= int(c.star_goal) else 2


static func rank_for(total_pops: int) -> String:
	var r := str(RANKS[0][1])
	for e in RANKS:
		if total_pops >= int(e[0]):
			r = str(e[1])
	return r


# --- simulation ----------------------------------------------------------------

func _difficulty() -> float:
	if mode == "levels" and not course.is_empty():
		return float(course.diff)
	return clampf(distance / 1800.0, 0.0, 1.0)


func _game_update(delta: float) -> void:
	_t += delta
	_squash = maxf(0.0, _squash - delta * 4.0)
	if mode == "rush":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			end_game({"title": "Time up!"})
			return
	shield = maxf(0.0, shield - delta)
	magnet = maxf(0.0, magnet - delta)
	combo_t -= delta
	if combo_t <= 0.0:
		combo = 0
	# Buoyancy
	vy += (LIFT if input.holding else GRAVITY) * delta
	vy = clampf(vy, -MAX_VY, MAX_VY)
	py += vy * delta
	if py < top_y + PLAYER_R:
		py = top_y + PLAYER_R
		vy = 40.0
	if py > ground_y - PLAYER_R:
		_hit("the spiky ground")
		return
	speed = lerpf(BASE_SPEED, MAX_SPEED, _difficulty()) * float(diff(0.85, 1.0, 1.15))
	var dx := speed * delta
	distance += dx / PX_PER_M
	if mode == "levels" and not course.is_empty() and distance >= float(course.length) and not level_done:
		_finish_course()
		return
	for i in clouds.size():
		var c := clouds[i]
		c.x -= dx * 0.3 * c.z
		if c.x < -160:
			c.x = view_size.x + 160
			c.y = rng.randf_range(top_y, ground_y * 0.6)
		clouds[i] = c
	_step_obstacles(delta, dx)
	if _popped:
		return
	_step_targets(delta, dx)
	_update_info()
	queue_redraw()


func _step_obstacles(delta: float, dx: float) -> void:
	_obs_gap -= dx
	if _obs_gap <= 0.0:
		_spawn_obstacle()
		_obs_gap = lerpf(520.0, 300.0, _difficulty()) * rng.randf_range(0.85, 1.2) * (1.6 if mode == "rush" else 1.0) * float(diff(1.25, 1.0, 0.85))
	for i in range(obstacles.size() - 1, -1, -1):
		var o: Dictionary = obstacles[i]
		o.x -= dx * (1.6 if o.kind == "bird" else 1.0)
		o.phase += delta
		match o.kind:
			"gate":
				o.gap = o.base_gap + sin(o.phase * o.speed) * o.amp
			"pinwheel":
				o.y = o.base_y + sin(o.phase * 1.6) * o.amp
			"bird":
				o.y = o.base_y + sin(o.phase * 4.0) * 40.0
		if o.x < -200:
			obstacles.remove_at(i)
			continue
		if _collides(o):
			if shield > 0.0:
				fx.burst(Vector2(o.x, o.get("y", py)), Color.WHITE, 16, 260)
				obstacles.remove_at(i)
				Audio.play("bounce")
				continue
			_hit("a " + str(o.kind))
			return


func _spawn_obstacle() -> void:
	var x := view_size.x + 120.0
	var d := _difficulty()
	var roll := rng.randf()
	var span := ground_y - top_y
	if mode == "levels" and not course.is_empty():
		# Only the hazards this course has introduced so far.
		var ks: Array = course.kinds
		var k: String = ks[mini(int(roll * ks.size()), ks.size() - 1)]
		roll = {"gate": 0.2, "pinwheel": 0.6, "bird": 0.9}[k]
	if roll < 0.45:
		var gap_size := lerpf(380.0, 270.0, d) * float(diff(1.15, 1.0, 0.88))
		var mid := rng.randf_range(top_y + gap_size * 0.6, ground_y - gap_size * 0.6)
		obstacles.append({"kind": "gate", "x": x, "w": 70.0, "base_gap": mid, "gap": mid, "size": gap_size,
			"amp": rng.randf_range(0.0, 60.0 + 80.0 * d), "speed": rng.randf_range(0.8, 1.6), "phase": 0.0})
	elif roll < 0.75:
		var y := rng.randf_range(top_y + 120, ground_y - 120)
		obstacles.append({"kind": "pinwheel", "x": x, "y": y, "base_y": y, "r": 46.0, "amp": rng.randf_range(60, 60 + span * 0.2), "phase": rng.randf() * TAU})
	else:
		var y2 := rng.randf_range(top_y + 80, ground_y - 160)
		obstacles.append({"kind": "bird", "x": x, "y": y2, "base_y": y2, "r": 30.0, "phase": 0.0})


func _collides(o: Dictionary) -> bool:
	var r := PLAYER_R * 0.82
	match o.kind:
		"gate":
			if absf(o.x - px) > o.w * 0.5 + r:
				return false
			return py - r < o.gap - o.size * 0.5 or py + r > o.gap + o.size * 0.5
	return Vector2(o.x, o.y).distance_to(Vector2(px, py)) < o.r + r


func _step_targets(_delta: float, dx: float) -> void:
	_tgt_gap -= dx
	if _tgt_gap <= 0.0:
		_tgt_gap = rng.randf_range(140.0, 260.0) * (0.55 if mode == "rush" else 1.0)
		var roll := rng.randf()
		var kind := "target"
		if roll < 0.07:
			kind = "gold"
		elif roll < 0.11:
			kind = "rainbow"
		elif roll < 0.14:
			kind = "magnet"
		elif roll < 0.3:
			kind = "star"
		var y := rng.randf_range(top_y + 60, ground_y - 90)
		# Keep pickups out of vine walls.
		for o in obstacles:
			if o.kind == "gate" and absf(o.x - (view_size.x + 80)) < 120:
				y = o.gap
		targets.append({"x": view_size.x + 80, "y": y, "kind": kind, "r": 30.0 if kind != "star" else 24.0, "phase": rng.randf() * TAU})
	for i in range(targets.size() - 1, -1, -1):
		var t: Dictionary = targets[i]
		t.x -= dx
		if magnet > 0.0:
			# Magnet: pickups in range drift toward the balloon.
			var to := Vector2(px - t.x, py - t.y)
			if to.length() < MAGNET_RADIUS and to.length() > 1.0:
				var pull := to.normalized() * minf(to.length(), 700.0 * _delta)
				t.x += pull.x
				t.y += pull.y
		t.phase += 0.05
		var ty: float = t.y + sin(t.phase) * 8.0
		if Vector2(t.x, ty).distance_to(Vector2(px, py)) < t.r + PLAYER_R:
			targets.remove_at(i)
			_collect(t, Vector2(t.x, ty))
		elif t.x < -60:
			targets.remove_at(i)


func _collect(t: Dictionary, p: Vector2) -> void:
	match t.kind:
		"star":
			stars += 1
			add_score(25, p, Tokens.ACCENT)
			fx.burst(p, Tokens.ACCENT, 12, 220, 0)
			Audio.play("coin", 1.3)
			return
		"gold":
			add_bonus_coins(2, p)
		"rainbow":
			shield = SHIELD_TIME
			hud.banner("BUBBLE SHIELD!", Tokens.SECONDARY, 0.7)
			Audio.play("powerup")
		"magnet":
			magnet = MAGNET_TIME
			hud.banner("MAGNET!", Color("#ff5a7a"), 0.7)
			Audio.play("powerup")
	combo = combo + 1 if combo_t > 0.0 else 1
	combo_t = COMBO_WINDOW
	best_combo = maxi(best_combo, combo)
	pops += 1
	Achievements.add_stat(game_id, "pops")
	Achievements.set_stat_max(game_id, "best_combo", combo)
	var pts := 20 * combo
	add_score(pts, p - Vector2(0, 40), _target_color(t))
	fx.burst(p, _target_color(t), 20, 320, 300)
	fx.ring(p, _target_color(t), 70)
	Audio.play("pop", 0.9 + minf(combo, 10) * 0.06)
	UI.haptic(10)
	if combo >= 3 and combo % 3 == 0:
		hud.banner("COMBO x%d" % combo, Tokens.ACCENT, 0.5)


func _hit(what: String) -> void:
	_popped = true
	Audio.play("pop", 0.6)
	Audio.play("hit")
	shake(14)
	UI.haptic(80)
	fx.burst(Vector2(px, py), Color(_cols[0]), 28, 420, 600)
	fx.ring(Vector2(px, py), Color.WHITE, 120)
	queue_redraw()
	end_game({"title": "Popped!", "lines": [["Popped by", what]]})


func _finish_course() -> void:
	level_done = true
	var st := course_stars(course, pops, stars)
	Achievements.add_stat(game_id, "levels_cleared")
	Achievements.set_stat_max(game_id, "top_level", level)
	Audio.play("levelup")
	fx.ring(Vector2(px, py), Tokens.ACCENT, 160)
	complete_level(st, {"lines": [["Pop goal", "%d / %d" % [pops, int(course.pop_goal)]], ["Star goal", "%d / %d" % [stars, int(course.star_goal)]]]})


func _update_info() -> void:
	if mode == "rush":
		hud.set_timer(time_left)
	elif mode == "levels" and not course.is_empty():
		hud.set_info("%d / %d" % [pops, int(course.pop_goal)], "balloon")
	else:
		hud.set_info("%d m" % int(distance), "balloon")


func _result_lines() -> Array:
	var out: Array = [["Distance", "%d m" % int(distance)], ["Targets popped", pops], ["Stars", stars], ["Best combo", "x%d" % best_combo]]
	out.append(["Rank", rank_for(Achievements.stat(game_id, "pops"))])
	return out


func _run_stats() -> Dictionary:
	Achievements.set_stat_max(game_id, "best_distance", int(distance))
	Achievements.add_stat(game_id, "total_distance", int(distance))
	return {"distance": int(distance), "pops": pops, "combo": best_combo, "stars_run": stars}


# --- rendering -----------------------------------------------------------------

func _target_color(t: Dictionary) -> Color:
	match t.kind:
		"gold": return Color("#ffc93c")
		"magnet": return Color("#ff5a7a")
		"rainbow": return Color.from_hsv(fmod(_t * 0.5, 1.0), 0.6, 1.0)
	var pal := palette()
	return Color(pal[int(t.phase * 10.0) % pal.size()])


func _draw() -> void:
	var e := env()
	var top := Color(e.top)
	var bot := Color(e.bottom)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(view_size.x, 0), view_size, Vector2(0, view_size.y)]), PackedColorArray([top, top, bot, bot]))
	if e.name == "Starry night":
		for k in 30:
			draw_circle(Vector2(fposmod(k * 97.0 - distance * 2.0, view_size.x + 40.0), top_y + fmod(k * 53.0, ground_y * 0.5)), 2.0, Color(1, 1, 1, 0.6))
	# Parallax hills
	var off := fmod(distance * PX_PER_M * 0.25, 400.0)
	for k in range(-1, int(view_size.x / 400.0) + 2):
		draw_circle(Vector2(k * 400.0 - off + 200.0, ground_y + 160.0), 300.0, Color(e.hill2))
	var off2 := fmod(distance * PX_PER_M * 0.5, 300.0)
	for k in range(-1, int(view_size.x / 300.0) + 2):
		draw_circle(Vector2(k * 300.0 - off2 + 150.0, ground_y + 120.0), 190.0, Color(e.hill))
	var cloud_a := 0.22 if e.name == "Starry night" else 0.75
	for c in clouds:
		var cp := Vector2(c.x, c.y)
		for k in 3:
			draw_circle(cp + Vector2((k - 1) * 46.0 * c.z, -abs(k - 1) * -10.0), 38.0 * c.z, Color(1, 1, 1, cloud_a))
	# Spiky ground
	draw_rect(Rect2(Vector2(0, ground_y), Vector2(view_size.x, view_size.y - ground_y)), Color(e.hill2).darkened(0.3))
	var sp := fmod(distance * PX_PER_M, 40.0)
	for k in range(-1, int(view_size.x / 40.0) + 2):
		var x := k * 40.0 - sp
		draw_colored_polygon(PackedVector2Array([Vector2(x, ground_y + 2), Vector2(x + 20, ground_y - 22), Vector2(x + 40, ground_y + 2)]), Color("#e9ecff"))
	if mode == "levels" and not course.is_empty():
		var fx_x := px + (float(course.length) - distance) * PX_PER_M
		if fx_x < view_size.x + 40:
			for k in int((ground_y - top_y) / 30.0) + 1:
				for j in 2:
					var on := (k + j) % 2 == 0
					draw_rect(Rect2(Vector2(fx_x + j * 15.0, top_y + k * 30.0), Vector2(15, 30)), Color.WHITE if on else Color("#1b1b2b"))
	for o in obstacles:
		_draw_obstacle(o)
	for t in targets:
		_draw_target(t)
	if not _popped:
		_draw_player()


func _draw_obstacle(o: Dictionary) -> void:
	match o.kind:
		"gate":
			var vine := Color("#3f8f4f")
			var top_h: float = o.gap - o.size * 0.5 - top_y
			var bot_y: float = o.gap + o.size * 0.5
			for seg in [Rect2(Vector2(o.x - o.w * 0.5, top_y), Vector2(o.w, top_h)), Rect2(Vector2(o.x - o.w * 0.5, bot_y), Vector2(o.w, ground_y - bot_y))]:
				if seg.size.y <= 0:
					continue
				draw_rect(seg, vine)
				draw_rect(Rect2(seg.position + Vector2(10, 0), Vector2(14, seg.size.y)), vine.lightened(0.15))
				var y: float = seg.position.y + 14
				while y < seg.end.y - 6:
					for s in [-1.0, 1.0]:
						var bx: float = o.x + s * o.w * 0.5
						draw_colored_polygon(PackedVector2Array([Vector2(bx, y - 8), Vector2(bx + s * 16, y), Vector2(bx, y + 8)]), Color("#e9ecff"))
					y += 34.0
		"pinwheel":
			var c := Vector2(o.x, o.y)
			for k in 4:
				var a: float = _t * 5.0 + k * PI * 0.5
				var tip: Vector2 = c + Vector2(cos(a), sin(a)) * o.r
				var side: Vector2 = c + Vector2(cos(a + 0.6), sin(a + 0.6)) * o.r * 0.6
				draw_colored_polygon(PackedVector2Array([c, tip, side]), [Color("#ff5a7a"), Color("#ffc93c"), Color("#3ad1c8"), Color("#b46cff")][k])
			draw_circle(c, 9, Color.WHITE)
		"bird":
			var b := Vector2(o.x, o.y)
			var flap := sin(o.phase * 14.0) * 14.0
			draw_circle(b, o.r, Color("#5a4a7a"))
			draw_colored_polygon(PackedVector2Array([b + Vector2(-6, -4), b + Vector2(22, -26 - flap), b + Vector2(18, 4)]), Color("#7b68a6"))
			draw_circle(b + Vector2(-12, -8), 8, Color.WHITE)
			draw_circle(b + Vector2(-14, -8), 4, Color("#1b1b2b"))
			draw_line(b + Vector2(-22, -18), b + Vector2(-6, -14), Color("#1b1b2b"), 3)   # grumpy brow
			draw_colored_polygon(PackedVector2Array([b + Vector2(-o.r, 2), b + Vector2(-o.r - 16, 6), b + Vector2(-o.r, 10)]), Color("#ffc93c"))


func _draw_target(t: Dictionary) -> void:
	var p := Vector2(t.x, t.y + sin(t.phase) * 8.0)
	if t.kind == "star":
		ArcadeIcon.paint(self, "star", Rect2(p - Vector2(t.r, t.r), Vector2(t.r, t.r) * 2.0), Tokens.ACCENT)
		return
	var col := _target_color(t)
	draw_line(p + Vector2(0, t.r), p + Vector2(sin(t.phase) * 6.0, t.r + 46), Color(1, 1, 1, 0.7), 2)
	draw_circle(p, t.r, col)
	if t.kind == "target":
		draw_arc(p, t.r * 0.62, 0, TAU, 24, Color(1, 1, 1, 0.8), 5)
		draw_circle(p, t.r * 0.25, Color(1, 1, 1, 0.9))
	elif t.kind == "gold":
		ArcadeIcon.paint(self, "coin", Rect2(p - Vector2(14, 14), Vector2(28, 28)), Color.WHITE)
	elif t.kind == "magnet":
		# Horseshoe magnet
		draw_arc(p + Vector2(0, -2), 12, PI, TAU, 12, Color.WHITE, 6)
		draw_line(p + Vector2(-12, -2), p + Vector2(-12, 10), Color.WHITE, 6)
		draw_line(p + Vector2(12, -2), p + Vector2(12, 10), Color.WHITE, 6)
	draw_circle(p + Vector2(-t.r * 0.35, -t.r * 0.4), t.r * 0.2, Color(1, 1, 1, 0.55))


func _draw_player() -> void:
	var c := Vector2(px, py)
	var tilt := clampf(vy / MAX_VY, -1.0, 1.0)
	var sq := _squash * 0.12
	var rx := PLAYER_R * (1.0 + sq)
	var ry := PLAYER_R * (1.0 - sq) * 1.08
	# String + basket charm
	var tail := c + Vector2(-tilt * 8.0, ry + 50)
	draw_line(c + Vector2(0, ry), tail, Color(1, 1, 1, 0.8), 2)
	draw_rect(Rect2(tail - Vector2(9, 0), Vector2(18, 14)), Color("#8a5a3a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-8, ry - 2), c + Vector2(8, ry - 2), c + Vector2(0, ry + 10)]), Color(_cols[0]).darkened(0.2))
	# Body (ellipse via scaled polygon)
	var pts := PackedVector2Array()
	for k in 28:
		var a := k * TAU / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(_cols[0]))
	draw_circle(c + Vector2(-rx * 0.38, -ry * 0.42), rx * 0.22, Color(1, 1, 1, 0.55))
	# Face
	var look := Vector2(4, tilt * 4.0)
	for s in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(10 + s * 11, -4)
		draw_circle(e, 7, Color.WHITE)
		draw_circle(e + look * 0.5, 3.5, Color("#1b1b2b"))
	if vy < -200:
		draw_circle(c + Vector2(12, 14), 6, Color("#1b1b2b"))       # "whee!" mouth
	else:
		draw_arc(c + Vector2(12, 10), 8, 0.2, PI - 0.2, 10, Color("#1b1b2b"), 3)
	draw_circle(c + Vector2(-2, 8), 5, Color(_cols[1], 0.8))          # blush
	if magnet > 0.0 and (magnet > 1.5 or fmod(_t * 8.0, 2.0) < 1.0):
		draw_arc(c, MAGNET_RADIUS, 0, TAU, 48, Color("#ff5a7a", 0.25), 2, true)
	if shield > 0.0:
		var a2 := 0.35 + 0.15 * sin(_t * 8.0)
		if shield > 1.5 or fmod(_t * 8.0, 2.0) < 1.0:
			draw_arc(c, PLAYER_R + 18, 0, TAU, 40, Color(0.6, 0.95, 1.0, a2 + 0.3), 4, true)
			draw_circle(c, PLAYER_R + 16, Color(0.6, 0.95, 1.0, a2 * 0.4))
