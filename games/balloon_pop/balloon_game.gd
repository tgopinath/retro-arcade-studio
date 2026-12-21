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

## Rides (skin slot "ride", bought and equipped on the Skins screen). Each one
## changes the flight: lift/gravity multiply the push up/down, rise_max and
## fall_max scale the speed caps, hitbox scales the collision radius,
## free_hits is how many hits a run can absorb, magnet_r is an always-on
## pickup pull radius. Daily runs always use DEFAULT_RIDE so they stay fair.
const DEFAULT_RIDE := "ride_classic"
const RIDE_BASE := {"lift": 1.0, "gravity": 1.0, "rise_max": 1.0, "fall_max": 1.0, "hitbox": 1.0, "free_hits": 0, "magnet_r": 0.0}
const RIDES := {
	"ride_classic": {"name": "Classic balloon"},
	"ride_glider": {"name": "Paper glider", "gravity": 0.55, "fall_max": 0.55},
	"ride_basket": {"name": "Hot-air basket", "free_hits": 1},
	"ride_kite": {"name": "Festival kite", "magnet_r": 190.0},
	"ride_rocket": {"name": "Rocket pack", "lift": 1.35, "rise_max": 1.35, "hitbox": 1.3},
}
## Gadgets usable during any run. cooldown in seconds; charges per run (-1 = unlimited).
const GADGETS := {
	"dash": {"name": "Gust dash", "cooldown": 8.0, "charges": -1, "action": "balloon_dash", "keys": [KEY_Z, KEY_1], "pad": JOY_BUTTON_B, "color": "#3dc5ff"},
	"slow": {"name": "Slow time", "cooldown": 15.0, "charges": -1, "action": "balloon_slow", "keys": [KEY_X, KEY_2], "pad": JOY_BUTTON_Y, "color": "#b46cff"},
	"burst": {"name": "Pop burst", "cooldown": 1.0, "charges": 2, "action": "balloon_burst", "keys": [KEY_C, KEY_3], "pad": JOY_BUTTON_LEFT_SHOULDER, "color": "#ffc93c"},
}
const GADGET_ORDER := ["dash", "slow", "burst"]
const DASH_TIME := 0.6        # seconds of dash
const DASH_SPEED := 2.4       # scroll multiplier while dashing
const SLOW_TIME := 3.0
const SLOW_SCALE := 0.45      # world speed while slowed
const HIT_GRACE := 1.3        # invulnerable seconds after the basket absorbs a hit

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
var ride_id := DEFAULT_RIDE
var ride: Dictionary = {}
var free_hits := 0
var invuln := 0.0
var dash_t := 0.0
var slow_t := 0.0
var gadget_cd := {}          # id -> seconds left
var gadget_charges := {}     # id -> charges left (-1 = unlimited)
var gadget_uses := 0
var _gadget_btns := {}       # id -> _GadgetButton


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
	set_ride(ride_for_mode(mode, str(equipped("ride").get("id", DEFAULT_RIDE))))
	_ensure_gadget_actions()
	for i in GADGET_ORDER.size():
		var id: String = GADGET_ORDER[i]
		var b := _GadgetButton.new()
		b.name = "Gadget_" + id
		b.kind = id
		b.color = Color(GADGETS[id].color)
		b.custom_minimum_size = Vector2(112, 112)
		hud.place_control(b, "right", Vector2(28 + (GADGET_ORDER.size() - 1 - i) * 124, 24))
		b.pressed.connect(func(): use_gadget(id))
		_gadget_btns[id] = b
	_layout()


## Trait table for a ride id (unknown ids fall back to the Classic balloon).
static func ride_stats(id: String) -> Dictionary:
	var out: Dictionary = RIDE_BASE.duplicate()
	out.merge(RIDES.get(id, RIDES[DEFAULT_RIDE]), true)
	return out


## Daily runs always fly the default ride so every player has the same run.
static func ride_for_mode(mode_name: String, equipped_id: String) -> String:
	if mode_name == "daily" or not RIDES.has(equipped_id):
		return DEFAULT_RIDE
	return equipped_id


## Keyboard / gamepad actions for the gadgets (registered once, game-local).
static func _ensure_gadget_actions() -> void:
	for id in GADGETS:
		var g: Dictionary = GADGETS[id]
		if InputMap.has_action(g.action):
			continue
		InputMap.add_action(g.action, 0.45)
		for k in g.keys:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(g.action, e)
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = g.pad
		InputMap.action_add_event(g.action, b)


func _unhandled_input(e: InputEvent) -> void:
	super(e)
	if e.is_echo():
		return
	for id in GADGET_ORDER:
		if e.is_action_pressed(GADGETS[id].action):
			if use_gadget(id) and is_inside_tree():
				get_viewport().set_input_as_handled()
			return


## Switches the ride for the current run (used at setup and by tests).
func set_ride(id: String) -> void:
	ride_id = id if RIDES.has(id) else DEFAULT_RIDE
	ride = ride_stats(ride_id)
	free_hits = int(ride.free_hits)
	queue_redraw()


func hit_radius() -> float:
	return PLAYER_R * float(ride.get("hitbox", 1.0))


func gadget_ready(id: String) -> bool:
	return float(gadget_cd.get(id, 0.0)) <= 0.0 and int(gadget_charges.get(id, -1)) != 0


## Fires a gadget if it is off cooldown and has charges. Returns true if used.
func use_gadget(id: String) -> bool:
	if not is_playing() or not GADGETS.has(id) or not gadget_ready(id):
		return false
	var g: Dictionary = GADGETS[id]
	gadget_cd[id] = float(g.cooldown)
	if int(gadget_charges.get(id, -1)) > 0:
		gadget_charges[id] = int(gadget_charges[id]) - 1
	gadget_uses += 1
	match id:
		"dash":
			dash_t = DASH_TIME
			vy *= 0.3
			hud.banner("GUST DASH!", Color(g.color), 0.5)
			Audio.play("whoosh", 1.2)
			fx.ring(Vector2(px, py), Color(g.color), 90)
		"slow":
			slow_t = SLOW_TIME
			hud.banner("SLOW TIME", Color(g.color), 0.6)
			Audio.play("powerup", 0.7)
		"burst":
			pop_burst()
	UI.haptic(15)
	_refresh_gadgets()
	return true


## Pops every target/bonus balloon (and star) currently on screen.
func pop_burst() -> int:
	var n := 0
	for i in range(targets.size() - 1, -1, -1):
		var t: Dictionary = targets[i]
		if t.x < -40 or t.x > view_size.x + 40:
			continue
		targets.remove_at(i)
		var p := Vector2(t.x, t.y + sin(t.phase) * 8.0)
		fx.burst(p, Color.WHITE, 8, 200)
		_collect(t, p)
		n += 1
	fx.ring(Vector2(px, py), Color(GADGETS.burst.color), 260)
	Audio.play("pop", 1.4)
	shake(6)
	return n


func _refresh_gadgets() -> void:
	for id in _gadget_btns:
		var b: _GadgetButton = _gadget_btns[id]
		var cd := float(GADGETS[id].cooldown)
		b.frac = clampf(float(gadget_cd.get(id, 0.0)) / maxf(cd, 0.01), 0.0, 1.0)
		b.charges = int(gadget_charges.get(id, -1))
		b.active = (id == "dash" and dash_t > 0.0) or (id == "slow" and slow_t > 0.0)
		b.queue_redraw()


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
	free_hits = int(ride.get("free_hits", 0))
	invuln = 0.0
	dash_t = 0.0
	slow_t = 0.0
	gadget_uses = 0
	for id in GADGETS:
		gadget_cd[id] = 0.0
		gadget_charges[id] = int(GADGETS[id].charges)
	_refresh_gadgets()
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


func _game_start() -> void:
	if ride_id != DEFAULT_RIDE:
		hud.banner(str(ride.name).to_upper(), Color(equipped("ride").get("colors", ["#ffffff"])[0]), 0.8)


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
	invuln = maxf(0.0, invuln - delta)
	dash_t = maxf(0.0, dash_t - delta)
	slow_t = maxf(0.0, slow_t - delta)
	for id in gadget_cd:
		gadget_cd[id] = maxf(0.0, float(gadget_cd[id]) - delta)
	_refresh_gadgets()
	combo_t -= delta
	if combo_t <= 0.0:
		combo = 0
	# Buoyancy (scaled by the ride's traits)
	vy += (LIFT * float(ride.lift) if input.holding else GRAVITY * float(ride.gravity)) * delta
	vy = clampf(vy, -MAX_VY * float(ride.rise_max), MAX_VY * float(ride.fall_max))
	py += vy * delta
	var hr := hit_radius()
	if py < top_y + hr:
		py = top_y + hr
		vy = 40.0
	if py > ground_y - hr:
		if _absorb_hit():
			py = ground_y - hr - 1.0
			vy = -MAX_VY
		else:
			_hit("the spiky ground")
			return
	speed = lerpf(BASE_SPEED, MAX_SPEED, _difficulty()) * float(diff(0.85, 1.0, 1.15))
	var dx := speed * delta * world_scale() * (DASH_SPEED if dash_t > 0.0 else 1.0)
	delta *= world_scale()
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
			if invuln > 0.0:
				continue
			if shield > 0.0 or dash_t > 0.0 or _absorb_hit():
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


## Current pickup pull radius: the magnet power-up, else the ride's own pull (kite).
func pull_radius() -> float:
	return MAGNET_RADIUS if magnet > 0.0 else float(ride.get("magnet_r", 0.0))


## 1.0 normally, SLOW_SCALE while Slow time runs (the balloon itself is not slowed).
func world_scale() -> float:
	return SLOW_SCALE if slow_t > 0.0 else 1.0


## Hot-air basket: spends a free hit and grants a short grace period.
func _absorb_hit() -> bool:
	if invuln > 0.0:
		return true
	if free_hits <= 0:
		return false
	free_hits -= 1
	invuln = HIT_GRACE
	hud.banner("BASKET SAVE!", Tokens.SECONDARY, 0.6)
	Audio.play("bounce")
	shake(8)
	fx.ring(Vector2(px, py), Color.WHITE, 100)
	return true


func _collides(o: Dictionary) -> bool:
	var r := hit_radius() * 0.82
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
		var mr := pull_radius()
		if mr > 0.0:
			# Magnet (power-up or the kite's built-in pull): pickups in range drift toward the balloon.
			var to := Vector2(px - t.x, py - t.y)
			if to.length() < mr and to.length() > 1.0:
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
	if ride_id != DEFAULT_RIDE:
		out.append(["Ride", str(ride.name)])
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
	if slow_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.55, 0.4, 1.0, 0.12 * minf(1.0, slow_t * 2.0)))
	if not _popped and (invuln <= 0.0 or fmod(_t * 12.0, 2.0) < 1.3):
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
	var size_k := float(ride.get("hitbox", 1.0))
	var rx := PLAYER_R * size_k * (1.0 + sq)
	var ry := PLAYER_R * size_k * (1.0 - sq) * 1.08
	var body := Color(_cols[0])
	if dash_t > 0.0:
		for k in 4:
			var ly := py - 26.0 + k * 17.0
			draw_line(Vector2(px - rx - 16 - k * 10, ly), Vector2(px - rx - 90 - k * 18, ly), Color(1, 1, 1, 0.65), 4)
	# Ride accessories behind the body
	match ride_id:
		"ride_basket":
			var bt := c + Vector2(-tilt * 6.0, ry + 30)
			for s in [-1.0, 1.0]:
				draw_line(c + Vector2(s * rx * 0.55, ry * 0.75), bt + Vector2(s * 16, 0), Color("#5a3a22"), 2)
			draw_rect(Rect2(bt - Vector2(18, 0), Vector2(36, 26)), Color("#8a5a3a"))
			for k in 3:
				draw_line(bt + Vector2(-18, 7 + k * 7), bt + Vector2(18, 7 + k * 7), Color("#5a3a22"), 2)
			draw_rect(Rect2(bt - Vector2(20, 2), Vector2(40, 6)), Color("#c98a5a"))
			if free_hits > 0:   # a sandbag = the spare hit
				draw_circle(bt + Vector2(24, 18), 8, Color("#d9c08a"))
				draw_line(bt + Vector2(18, 4), bt + Vector2(24, 11), Color("#5a3a22"), 2)
		"ride_glider":
			var paper := Color("#f4f6ff")
			var fold := Color("#7fe7ff")
			var back := PackedVector2Array([c + Vector2(-rx * 0.1, ry * 0.3), c + Vector2(-rx * 2.2, -ry * 0.1 + tilt * 14.0), c + Vector2(-rx * 0.7, ry * 0.85)])
			draw_colored_polygon(back, paper)
			draw_line(back[0], back[1], fold, 2)
			var front := PackedVector2Array([c + Vector2(rx * 0.2, ry * 0.35), c + Vector2(rx * 1.7, ry * 0.55 + tilt * 8.0), c + Vector2(0, ry * 0.9)])
			draw_colored_polygon(front, paper.darkened(0.08))
			draw_line(front[0], front[1], fold, 2)
		"ride_kite":
			var prev := c + Vector2(0, ry * 1.3)
			var bows := [Color("#ff5a7a"), Color("#ffc93c"), Color("#3dc5ff")]
			for k in 3:
				var nxt := prev + Vector2(-26, 22 + sin(_t * 6.0 + k) * 8.0)
				draw_line(prev, nxt, Color(1, 1, 1, 0.85), 2)
				draw_colored_polygon(PackedVector2Array([nxt, nxt + Vector2(-9, -7), nxt + Vector2(-9, 7)]), bows[k])
				draw_colored_polygon(PackedVector2Array([nxt, nxt + Vector2(9, -7), nxt + Vector2(9, 7)]), bows[k])
				prev = nxt
		"ride_rocket":
			var tube := Rect2(c + Vector2(-rx - 16, -ry * 0.45), Vector2(24, ry * 1.2))
			if input.holding and is_playing():
				var fl := 18.0 + 10.0 * absf(sin(_t * 40.0))
				var base := Vector2(tube.get_center().x, tube.end.y)
				draw_colored_polygon(PackedVector2Array([base + Vector2(-10, 0), base + Vector2(10, 0), base + Vector2(0, fl + 14)]), Color("#ff7a3d"))
				draw_colored_polygon(PackedVector2Array([base + Vector2(-5, 0), base + Vector2(5, 0), base + Vector2(0, fl)]), Color("#ffe066"))
			draw_rect(tube, Color("#9aa4c7"))
			draw_rect(Rect2(tube.position + Vector2(4, 0), Vector2(6, tube.size.y)), Color("#c9d0ea"))
			draw_colored_polygon(PackedVector2Array([tube.position, tube.position + Vector2(tube.size.x, 0), tube.position + Vector2(tube.size.x * 0.5, -16)]), Color("#ff5a7a"))
			for s in [0.0, 1.0]:
				var fx0 := tube.position + Vector2(tube.size.x * s, tube.size.y)
				draw_colored_polygon(PackedVector2Array([fx0, fx0 + Vector2(0, -16), fx0 + Vector2((s * 2.0 - 1.0) * 10.0, 4)]), Color("#ff5a7a"))
			draw_line(c + Vector2(-rx * 0.9, -4), tube.get_center() + Vector2(10, -4), Color("#5a4a7a"), 4)
		_:
			# String + basket charm
			var tail := c + Vector2(-tilt * 8.0, ry + 50)
			draw_line(c + Vector2(0, ry), tail, Color(1, 1, 1, 0.8), 2)
			draw_rect(Rect2(tail - Vector2(9, 0), Vector2(18, 14)), Color("#8a5a3a"))
	# Body
	if ride_id == "ride_kite":
		var kite := PackedVector2Array([c + Vector2(0, -ry * 1.25), c + Vector2(rx * 1.05, 0), c + Vector2(0, ry * 1.35), c + Vector2(-rx * 1.05, 0)])
		draw_colored_polygon(kite, body)
		draw_line(kite[0], kite[2], body.darkened(0.3), 3)
		draw_line(kite[1], kite[3], body.darkened(0.3), 3)
		draw_polyline(PackedVector2Array([kite[0], kite[1], kite[2], kite[3], kite[0]]), Color(1, 1, 1, 0.7), 2)
	else:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, ry - 2), c + Vector2(8, ry - 2), c + Vector2(0, ry + 10)]), body.darkened(0.2))
		var pts := PackedVector2Array()
		for k in 28:
			var a := k * TAU / 28.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, body)
		if ride_id == "ride_basket":
			# Hot-air envelope stripes
			var stripe := PackedVector2Array()
			for k in 20:
				var a2 := k * TAU / 20.0
				stripe.append(c + Vector2(cos(a2) * rx * 0.42, sin(a2) * ry))
			draw_colored_polygon(stripe, Color(_cols[1], 0.55))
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
	elif magnet <= 0.0 and float(ride.get("magnet_r", 0.0)) > 0.0:
		draw_arc(c, float(ride.magnet_r), 0, TAU, 40, Color(1, 1, 1, 0.12), 2, true)
	if shield > 0.0:
		var a2 := 0.35 + 0.15 * sin(_t * 8.0)
		var sr := hit_radius()
		if shield > 1.5 or fmod(_t * 8.0, 2.0) < 1.0:
			draw_arc(c, sr + 18, 0, TAU, 40, Color(0.6, 0.95, 1.0, a2 + 0.3), 4, true)
			draw_circle(c, sr + 16, Color(0.6, 0.95, 1.0, a2 * 0.4))


## Round gadget button: shows the cooldown as a dark sweep and the charges left.
class _GadgetButton:
	extends TouchControls.ActionButton
	var kind := "dash"
	var frac := 0.0          # cooldown remaining 0..1
	var charges := -1        # -1 = unlimited
	var active := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		var can_use := frac <= 0.0 and charges != 0
		draw_circle(c + Vector2(0, 5), r * 0.92, Color(0, 0, 0, 0.3))
		var face := Color(color, 0.85 if active else (0.6 if can_use else 0.25))
		draw_circle(c + Vector2(0, 3 if is_down else 0), r * 0.92, face)
		if frac > 0.0:
			var pts := PackedVector2Array([c])
			var steps := 24
			for k in steps + 1:
				var a := -PI * 0.5 + TAU * frac * k / steps
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.92)
			if pts.size() >= 3:
				draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
		var ic := Color(1, 1, 1, 1.0 if can_use else 0.5)
		var ir := Rect2(c - Vector2(r, r) * 0.4, Vector2(r, r) * 0.8)
		match kind:
			"dash":
				ArcadeIcon.paint(self, "right", ir.grow(-4), ic)
				draw_line(c + Vector2(-r * 0.5, -r * 0.2), c + Vector2(-r * 0.2, -r * 0.2), ic, 4)
				draw_line(c + Vector2(-r * 0.55, r * 0.2), c + Vector2(-r * 0.25, r * 0.2), ic, 4)
			"slow":
				draw_arc(c, r * 0.4, 0, TAU, 28, ic, 5, true)
				draw_line(c, c + Vector2(0, -r * 0.28), ic, 4)
				draw_line(c, c + Vector2(r * 0.2, 0), ic, 4)
			_:
				ArcadeIcon.paint(self, "balloon", ir, ic)
				for k in 6:
					var a := k * TAU / 6.0
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.58, c + Vector2(cos(a), sin(a)) * r * 0.75, ic, 3)
		if charges >= 0:
			var bp := c + Vector2(r * 0.62, -r * 0.62)
			draw_circle(bp, 17, Color("#1b1b2b"))
			draw_string(ThemeDB.fallback_font, bp + Vector2(-6, 7), str(charges), HORIZONTAL_ALIGNMENT_CENTER, -1, 20, Color.WHITE)
