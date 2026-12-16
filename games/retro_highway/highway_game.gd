extends BaseGame
## Retro Highway. Top-down endless racer: 4 lanes, lane-based traffic with
## per-lane speeds, swervers, coins, near misses, boost, upgrades, four
## environments and a day/night cycle. No physics engine: AABB overlap only.

const LANES := 4
const PX_PER_M := 40.0
const BASE_SPEED := 560.0
const MAX_SPEED := 1180.0
const BOOST := 1.35
const ENV_LEN := 1200.0           # metres per environment
const TRIAL_LEN := 3000.0         # time trial distance (m)
const TRIAL_CP := 600.0           # checkpoint gate spacing (m)
const TRIAL_CRASH_PENALTY := 5.0
const POLICE_MAX_GAP := 40.0      # metres
const ENVS := [
	{"name": "City", "side": "#2d3350", "road": "#30364f", "decor": "building"},
	{"name": "Desert", "side": "#c9965a", "road": "#3a3442", "decor": "cactus"},
	{"name": "Coast", "side": "#2f8fb0", "road": "#33384d", "decor": "palm"},
	{"name": "Forest", "side": "#2f6b45", "road": "#2f3446", "decor": "tree"},
]
const TRAFFIC := {
	"car": {"len": 1.0, "w": 0.62, "colors": ["#ff8f4a", "#6c8cff", "#5ee38a", "#f4f6ff"]},
	"truck": {"len": 1.9, "w": 0.72, "colors": ["#ffc93c", "#9aa4c7"]},
	"van": {"len": 1.3, "w": 0.66, "colors": ["#f4f6ff", "#3ad1c8"]},
	"bike": {"len": 0.6, "w": 0.32, "colors": ["#ff5a7a", "#b46cff"]},
	"swerver": {"len": 1.0, "w": 0.62, "colors": ["#ff3df2"]},
}

var road := Rect2()
var lane_w := 120.0
var car_len := 150.0
var player_lane := 1
var player_x := 0.0
var player_y := 0.0
var speed := BASE_SPEED
var distance := 0.0               # metres
var night_distance := 0.0
var coins_run := 0
var near := 0
var shield := 0
var invuln := 0.0
var boosting := false
var traffic: Array[Dictionary] = []   # {lane, x, y, kind, color, speed, near_done, target_lane}
var pickups: Array[Vector2] = []
var decor: Array[Dictionary] = []     # {side, y, kind, s}
var lane_speed: Array[float] = []
var _spawn_gap := 0.0
var _coin_gap := 0.0
var _dash := 0.0
var _hold_t := 0.0
var _scored_m := 0
var _vehicle: Dictionary = {}
var _handling := 0
var _magnet := 0
var _coin_mult := 1.0
var _btns: Dictionary = {}
var _t := 0.0
var crashed := false
var _paint: Dictionary = {}
var _wheels: Dictionary = {}
var time_left := 0.0              # time trial clock
var next_cp := TRIAL_CP
var trial_finished := false
var police_gap := 30.0            # metres between you and the patrol car
var busted := false


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_vehicle = equipped("vehicle")
	_paint = equipped("paint")
	_wheels = equipped("wheels")
	_handling = Economy.upgrade_level(game_id, "handling")
	_magnet = Economy.upgrade_level(game_id, "magnet")
	_coin_mult = 1.0 + 0.25 * Economy.upgrade_level(game_id, "coin_value")
	var owned := 0
	for it in game.skin_slot("vehicle").items:
		if Economy.owns(game_id, it.id):
			owned += 1
	Achievements.set_stat_max(game_id, "vehicles", owned)
	input.min_swipe_px = 34.0
	input.continuous_swipes = false
	input.swiped.connect(_on_swipe)
	if onscreen_controls_enabled():
		for spec in [["left", "left", "left"], ["right", "right", "right"]]:
			var b := TouchControls.ActionButton.new()
			b.icon = spec[1]
			b.color = game.color
			b.custom_minimum_size = Vector2(140, 140)
			hud.place_control(b, spec[2])
			_btns[spec[0]] = b
		var gas := TouchControls.ActionButton.new()
		gas.icon = "bolt"
		gas.color = Tokens.PRIMARY
		gas.custom_minimum_size = Vector2(120, 120)
		hud.place_control(gas, "center", Vector2(0, 58))
		_btns["gas"] = gas
		_btns.left.pressed.connect(func(): _on_swipe(Vector2i.LEFT))
		_btns.right.pressed.connect(func(): _on_swipe(Vector2i.RIGHT))
	_layout()


func _layout() -> void:
	var w := minf(view_size.x * 0.82, 600.0)
	road = Rect2(Vector2((view_size.x - w) * 0.5, 0), Vector2(w, view_size.y))
	lane_w = w / LANES
	car_len = lane_w * 1.35
	player_y = view_size.y * 0.74
	player_x = _lane_x(player_lane)


func _on_resize() -> void:
	_layout()


func _lane_x(l: int) -> float:
	return road.position.x + lane_w * (l + 0.5)


func _game_reset() -> void:
	player_lane = 1
	player_x = _lane_x(1)
	speed = BASE_SPEED
	distance = 0.0
	night_distance = 0.0
	coins_run = 0
	near = 0
	shield = Economy.upgrade_level(game_id, "armor")
	invuln = 0.0
	crashed = false
	traffic.clear()
	pickups.clear()
	decor.clear()
	_scored_m = 0
	time_left = diff(48.0, 40.0, 34.0)
	next_cp = TRIAL_CP
	trial_finished = false
	police_gap = 30.0
	busted = false
	_spawn_gap = 300.0
	_coin_gap = 500.0
	lane_speed.clear()
	for l in LANES:
		lane_speed.append(rng.randf_range(240.0, 420.0))
	for i in 10:
		_add_decor(rng.randf_range(0, view_size.y))
	_update_info()
	queue_redraw()


func _game_start() -> void:
	if mode == "trial":
		hud.banner("REACH %d m!" % int(TRIAL_LEN), Tokens.ACCENT, 0.8)
	elif mode == "police":
		hud.banner("LOSE THE POLICE!", Tokens.DANGER, 0.8)
	elif shield > 0:
		hud.banner("SHIELD x%d" % shield, Tokens.SECONDARY, 0.7)


# --- environment ---------------------------------------------------------------

func env() -> Dictionary:
	return ENVS[int(distance / ENV_LEN) % ENVS.size()]


func is_night() -> bool:
	return mode == "night" or int(distance / ENV_LEN) % (ENVS.size() * 2) >= ENVS.size()


func _add_decor(y: float) -> void:
	decor.append({"side": rng.randi() % 2, "y": y, "s": rng.randf_range(0.7, 1.3), "o": rng.randf_range(0.15, 0.85)})


# --- input -------------------------------------------------------------------

func _on_swipe(d: Vector2i) -> void:
	if not is_playing():
		return
	if d == Vector2i.LEFT and player_lane > 0:
		player_lane -= 1
		Audio.play("whoosh", 1.4, -6.0)
	elif d == Vector2i.RIGHT and player_lane < LANES - 1:
		player_lane += 1
		Audio.play("whoosh", 1.4, -6.0)


# --- simulation ----------------------------------------------------------------

func _game_update(delta: float) -> void:
	_t += delta
	invuln = maxf(0.0, invuln - delta)
	# Boost: hold the screen (not a swipe) or the on-screen gas pedal.
	var holding: bool = input.holding or (_btns.has("gas") and _btns.gas.is_down)
	_hold_t = _hold_t + delta if holding else 0.0
	boosting = _hold_t > 0.18
	var target_speed := minf(BASE_SPEED + distance * 0.12, MAX_SPEED) * float(diff(0.92, 1.0, 1.08))
	speed = lerpf(speed, target_speed * (BOOST if boosting else 1.0), minf(1.0, delta * 3.0))
	# Steering: lanes, or free steering with tilt.
	var tilt := SwipeInput.tilt()
	if tilt != 0.0:
		player_x = clampf(player_x + tilt * 700.0 * delta, road.position.x + lane_w * 0.5, road.end.x - lane_w * 0.5)
		player_lane = clampi(int((player_x - road.position.x) / lane_w), 0, LANES - 1)
	else:
		var k := 11.0 + _handling * 3.5
		player_x = lerpf(player_x, _lane_x(player_lane), minf(1.0, delta * k))
	var dm := speed * delta / PX_PER_M
	distance += dm
	if is_night():
		night_distance += dm
	var whole := int(distance)
	if whole > _scored_m:
		var pts := (whole - _scored_m) * (2 if boosting and mode != "trial" else 1)
		add_score(int(pts * (1.5 if mode == "night" else (1.2 if mode == "police" else 1.0))))
		_scored_m = whole
	if mode == "trial" and _trial_update(delta):
		return
	if mode == "police" and _police_update(delta):
		return
	_dash = fmod(_dash + speed * delta, 120.0)
	_step_decor(delta)
	_step_traffic(delta)
	_step_pickups(delta)
	_update_info()
	queue_redraw()


func _step_decor(delta: float) -> void:
	for d in decor:
		d.y += speed * delta
	for i in range(decor.size() - 1, -1, -1):
		if decor[i].y > view_size.y + 200:
			decor.remove_at(i)
			_add_decor(rng.randf_range(-300, -80))


func _step_traffic(delta: float) -> void:
	_spawn_gap -= speed * delta
	if _spawn_gap <= 0.0:
		_spawn_row()
		var density := clampf(distance / 4000.0, 0.0, 1.0)
		_spawn_gap = lerpf(520.0, 260.0, density) * rng.randf_range(0.8, 1.3) * float(diff(1.3, 1.0, 0.8))
	var pr := _player_rect()
	for i in range(traffic.size() - 1, -1, -1):
		var c: Dictionary = traffic[i]
		c.y += (speed - c.speed) * delta
		if c.kind == "swerver":
			c.t -= delta
			if c.t <= 0.0:
				c.t = rng.randf_range(1.2, 2.4)
				var nl: int = clampi(c.lane + (1 if rng.randf() < 0.5 else -1), 0, LANES - 1)
				if _lane_free(nl, c.y, c):
					c.lane = nl
			c.x = lerpf(c.x, _lane_x(c.lane), minf(1.0, delta * 3.0))
		var r := _car_rect(c)
		if not crashed and r.grow(-6).intersects(pr.grow(-6)):
			if invuln > 0.0:
				pass
			elif shield > 0:
				shield -= 1
				invuln = 1.4
				_smash(c, r)
				traffic.remove_at(i)
				hud.banner("SHIELD SAVED YOU!", Tokens.SECONDARY, 0.7)
				continue
			elif mode == "trial":
				time_left -= TRIAL_CRASH_PENALTY
				invuln = 1.4
				speed *= 0.5
				_smash(c, r)
				traffic.remove_at(i)
				hud.banner("CRASH  -%ds" % int(TRIAL_CRASH_PENALTY), Tokens.DANGER, 0.7)
				continue
			else:
				_crash(c, r)
				return
		# Near miss: car passes the player's front within a lane-width, untouched.
		if not c.near_done and r.position.y > pr.end.y:
			c.near_done = true
			if absf(c.x - player_x) < lane_w * 1.15 and invuln <= 0.0:
				near += 1
				if mode == "police":
					police_gap = minf(POLICE_MAX_GAP, police_gap + 6.0)
				add_score(50, Vector2(player_x, player_y - 90), Tokens.SECONDARY)
				fx.float_text(Vector2(player_x, player_y - 130), "NEAR MISS!", Tokens.SECONDARY, 30)
				Audio.play("whoosh")
				UI.haptic(10)
		if c.y > view_size.y + car_len * 3:
			traffic.remove_at(i)


func _lane_free(l: int, y: float, ignore: Dictionary = {}) -> bool:
	for o in traffic:
		if o != ignore and o.lane == l and absf(o.y - y) < car_len * 2.6:
			return false
	return true


func _spawn_row() -> void:
	var y := -car_len * 2.0
	var lanes: Array = range(LANES)
	for i in range(lanes.size() - 1, 0, -1):   # seeded shuffle (daily runs repeat)
		var j := rng.randi_range(0, i)
		var t = lanes[i]
		lanes[i] = lanes[j]
		lanes[j] = t
	var count := 1 + (1 if rng.randf() < clampf(distance / 3000.0, 0.15, 0.7) else 0)
	if distance > float(diff(3500.0, 2500.0, 1500.0)) and rng.randf() < 0.25:
		count = 3            # never all four: there's always an escape lane
	var placed := 0
	for l in lanes:
		if placed >= count:
			break
		if not _lane_free(l, y):
			continue
		var kinds := ["car", "car", "van", "truck", "bike"]
		if distance > 800:
			kinds.append("swerver")
		var kind: String = kinds[rng.randi() % kinds.size()]
		var cols: Array = TRAFFIC[kind].colors
		var spd := lane_speed[l] * (1.25 if kind == "bike" else (0.8 if kind == "truck" else 1.0))
		traffic.append({"lane": l, "x": _lane_x(l), "y": y, "kind": kind, "color": Color(cols[rng.randi() % cols.size()]),
			"speed": spd, "near_done": false, "t": rng.randf_range(0.8, 1.6)})
		placed += 1


func _step_pickups(delta: float) -> void:
	_coin_gap -= speed * delta
	if _coin_gap <= 0.0:
		_coin_gap = rng.randf_range(700.0, 1300.0)
		var l := rng.randi() % LANES
		for k in 5:
			pickups.append(Vector2(_lane_x(l), -60.0 - k * 70.0))
	var reach := 60.0 + _magnet * lane_w * 0.6
	for i in range(pickups.size() - 1, -1, -1):
		var p := pickups[i]
		p.y += speed * delta
		var to := Vector2(player_x, player_y) - p
		if _magnet > 0 and to.length() < reach * 1.8:
			p += to.normalized() * minf(to.length(), 900.0 * delta)
		pickups[i] = p
		if to.length() < reach * 0.6 or to.length() < 60.0:
			pickups.remove_at(i)
			var n := maxi(1, int(round(_coin_mult)))
			coins_run += 1
			add_score(10)
			if rng.randf() < _coin_mult - floorf(_coin_mult):
				n += 1
			add_bonus_coins(n, p)
			fx.burst(p, Tokens.ACCENT, 8, 160, 0)
		elif p.y > view_size.y + 40:
			pickups.remove_at(i)


## Time trial clock, checkpoint gates and the finish. Returns true when the run ended.
func _trial_update(delta: float) -> bool:
	time_left -= delta
	if distance >= next_cp and next_cp < TRIAL_LEN:
		var add: float = diff(14.0, 12.0, 10.0)
		time_left += add
		next_cp += TRIAL_CP
		hud.banner("CHECKPOINT  +%ds" % int(add), Tokens.SUCCESS, 0.6)
		Audio.play("powerup")
	if distance >= TRIAL_LEN:
		trial_finished = true
		var bonus := 2000 + int(maxf(time_left, 0.0) * 50.0)
		add_score(bonus)
		end_game({"title": "Finish!", "won": true, "lines": [["Time left", "%.1f s" % maxf(time_left, 0.0)], ["Finish bonus", bonus]]})
		return true
	if time_left <= 0.0:
		time_left = 0.0
		end_game({"title": "Time up!", "lines": [["Short by", "%d m" % int(TRIAL_LEN - distance)]]})
		return true
	return false


## Police chase: the patrol car gains a little every second; boosting and near
## misses buy distance. Caught = busted. Returns true when the run ended.
func _police_update(delta: float) -> bool:
	police_gap -= 2.2 * float(diff(0.75, 1.0, 1.3)) * delta
	if boosting:
		police_gap += 3.0 * delta
	police_gap = minf(police_gap, POLICE_MAX_GAP)
	if police_gap <= 0.0:
		police_gap = 0.0
		busted = true
		crashed = true
		Audio.play("hit")
		shake(16)
		UI.haptic(120)
		end_game({"title": "Busted!"})
		return true
	return false


func _crash(c: Dictionary, r: Rect2) -> void:
	crashed = true
	_smash(c, r)
	shake(22)
	UI.haptic(120)
	end_game({"title": "Crashed!"})


func _smash(_c: Dictionary, r: Rect2) -> void:
	var p := (r.get_center() + Vector2(player_x, player_y)) * 0.5
	Audio.play("hit")
	Audio.play("explode", 1.3, -6.0)
	fx.burst(p, Tokens.ACCENT, 26, 420)
	fx.burst(p, Color(_c.color), 18, 320)
	fx.ring(p, Color.WHITE, 140)


func _car_rect(c: Dictionary) -> Rect2:
	var t: Dictionary = TRAFFIC[c.kind]
	var size := Vector2(lane_w * float(t.w), car_len * float(t.len))
	return Rect2(Vector2(c.x, c.y) - size * 0.5, size)


func _player_rect() -> Rect2:
	var size := Vector2(lane_w * 0.6, car_len)
	return Rect2(Vector2(player_x, player_y) - size * 0.5, size)


func _update_info() -> void:
	if mode == "trial":
		hud.set_timer(maxf(time_left, 0.0))
	elif mode == "police":
		hud.set_info("%d m" % int(police_gap), "heart")
	else:
		hud.set_info("%d m" % int(distance), "car")


func _result_lines() -> Array:
	return [["Distance", "%d m" % int(distance)], ["Near misses", near], ["Coins picked", coins_run]]


func _run_stats() -> Dictionary:
	Achievements.add_stat(game_id, "total_distance", int(distance))
	Achievements.add_stat(game_id, "near_total", near)
	Achievements.add_stat(game_id, "night_total", int(night_distance))
	Achievements.set_stat_max(game_id, "best_distance", int(distance))
	Achievements.set_stat_max(game_id, "best_near", near)
	return {"distance": int(distance), "coins_run": coins_run, "near": near, "night_distance": int(night_distance),
		"trial_finish": 1 if trial_finished else 0, "police_distance": int(distance) if mode == "police" else 0}


# --- rendering -----------------------------------------------------------------

func _draw() -> void:
	var e := env()
	var night := is_night()
	draw_rect(Rect2(Vector2.ZERO, view_size), Color(e.side))
	# Roadside decor
	for d in decor:
		var x: float = road.position.x * d.o if d.side == 0 else road.end.x + (view_size.x - road.end.x) * d.o
		_draw_decor(e.decor, Vector2(x, d.y), d.s)
	# Road
	draw_rect(road.grow_individual(10, 0, 10, 0), Color("#d9dce8"))
	draw_rect(road, Color(e.road))
	for l in range(1, LANES):
		var x := road.position.x + l * lane_w
		var y := -120.0 + _dash
		while y < view_size.y:
			draw_rect(Rect2(x - 4, y, 8, 60), Color(1, 1, 1, 0.55))
			y += 120.0
	for p in pickups:
		var bob := sin(_t * 6.0 + p.y * 0.02) * 3.0
		draw_circle(p + Vector2(0, 6), 18, Color(0, 0, 0, 0.25))
		draw_circle(p + Vector2(0, bob), 18, Tokens.ACCENT)
		draw_circle(p + Vector2(0, bob), 11, Tokens.ACCENT.darkened(0.2))
	if mode == "trial":
		_draw_gate(next_cp if next_cp < TRIAL_LEN else TRIAL_LEN, next_cp >= TRIAL_LEN)
		if next_cp < TRIAL_LEN:
			_draw_gate(TRIAL_LEN, true)
	for c in traffic:
		_draw_car(_car_rect(c), c.color, c.kind, false, night)
	if mode == "police" and not busted:
		_draw_police()
	if not crashed:
		var pr := _player_rect()
		var cols: Array = player_colors()
		if invuln <= 0.0 or fmod(_t * 10.0, 2.0) < 1.2:
			_draw_car(pr, Color(cols[0]), str(_vehicle.get("shape", "coupe")), true, night, Color(cols[1]))
		if shield > 0:
			draw_arc(pr.get_center(), car_len * 0.62, 0, TAU, 32, Color(Tokens.SECONDARY, 0.6), 4, true)
		if boosting:
			for k in 3:
				draw_line(pr.position + Vector2(pr.size.x * (0.25 + k * 0.25), pr.size.y), pr.position + Vector2(pr.size.x * (0.25 + k * 0.25), pr.size.y + 40 + randf() * 30), Color(Tokens.ACCENT, 0.7), 5)
	if night:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.02, 0.02, 0.08, 0.55))
		if not crashed:
			var pr2 := _player_rect()
			var a := pr2.position + Vector2(8, 0)
			var b := Vector2(pr2.end.x - 8, pr2.position.y)
			draw_colored_polygon(PackedVector2Array([a, b, b + Vector2(90, -420), a + Vector2(-90, -420)]), Color(1, 0.95, 0.7, 0.16))
	# Environment label at boundaries
	var into := fmod(distance, ENV_LEN)
	if into < 60.0 and distance > 60.0:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, view_size.y * 0.35), e.name.to_upper() + ("  ·  NIGHT" if night else ""), HORIZONTAL_ALIGNMENT_CENTER, view_size.x, 40, Color(1, 1, 1, 1.0 - into / 60.0))


## Player colours: the vehicle's own unless a paint job is equipped.
func player_colors() -> Array:
	if not _paint.is_empty() and not _paint.get("factory", false):
		return _paint.get("colors", ["#ff5a7a", "#ffd6e0"])
	return _vehicle.get("colors", ["#ff5a7a", "#ffd6e0"])


func _draw_gate(at_m: float, finish: bool) -> void:
	var y := player_y - (at_m - distance) * PX_PER_M
	if y < -60 or y > view_size.y + 60:
		return
	if finish:
		var n := 12
		var w := road.size.x / n
		for k in n:
			for row in 2:
				var on := (k + row) % 2 == 0
				draw_rect(Rect2(Vector2(road.position.x + k * w, y + row * 14), Vector2(w, 14)), Color.WHITE if on else Color("#1b1b2b"))
	else:
		draw_rect(Rect2(Vector2(road.position.x, y), Vector2(road.size.x, 10)), Color(Tokens.SUCCESS, 0.85))
	for sx in [road.position.x - 14, road.end.x + 6]:
		draw_rect(Rect2(Vector2(sx, y - 70), Vector2(8, 80)), Color("#f4f6ff"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(road.position.x, y - 14), ("FINISH" if finish else "CHECKPOINT"), HORIZONTAL_ALIGNMENT_CENTER, road.size.x, 26, Color.WHITE)


func _draw_police() -> void:
	var y := player_y + car_len * 0.9 + police_gap * 14.0
	if y > view_size.y + car_len:
		return
	var size := Vector2(lane_w * 0.6, car_len)
	var r := Rect2(Vector2(player_x, y) - size * 0.5, size)
	_draw_car(r, Color("#f4f6ff"), "coupe", false, is_night())
	draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.42), Vector2(r.size.x, 12)), Color("#1b1b2b"))
	var blink := fmod(_t * 6.0, 2.0) < 1.0 or Settings.reduced_motion
	var red := Color("#ff3d3d")
	var blue := Color("#3d7bff") if not Settings.colorblind else Color("#ffc93c")
	draw_rect(Rect2(r.position + Vector2(4, r.size.y * 0.3), Vector2(r.size.x * 0.5 - 4, 10)), red if blink else red.darkened(0.6))
	draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5, r.size.y * 0.3), Vector2(r.size.x * 0.5 - 4, 10)), blue.darkened(0.6) if blink else blue)


func _draw_car(r: Rect2, col: Color, shape: String, is_player: bool, night: bool, trim := Color.WHITE) -> void:
	draw_rect(Rect2(r.position + Vector2(6, 10), r.size), Color(0, 0, 0, 0.3))
	var wheel := Color("#1b1b2b")
	var wl := r.size.y * 0.18
	var style := str(_wheels.get("style", "std")) if is_player else "std"
	var hub := Color(_wheels.get("colors", ["#1b1b2b", "#5a6380"])[1]) if is_player else wheel
	for wy in [0.18, 0.72]:
		for wx in [-5.0, r.size.x - 3.0]:
			var wr := Rect2(r.position + Vector2(wx, r.size.y * wy), Vector2(8, wl))
			if style == "neon":
				draw_rect(wr.grow(3), Color(hub, 0.35))
			draw_rect(wr, wheel)
			match style:
				"rim":
					draw_rect(wr.grow_individual(-2, -wl * 0.25, -2, -wl * 0.25), hub)
				"white":
					draw_rect(Rect2(wr.position + Vector2(0, wl * 0.15), Vector2(8, 3)), hub)
					draw_rect(Rect2(wr.position + Vector2(0, wl * 0.85 - 3), Vector2(8, 3)), hub)
				"neon":
					draw_rect(wr.grow_individual(-2, -2, -2, -2), Color(hub, 0.8))
	var body := r
	if shape == "bike":
		draw_rect(body, col)
		draw_circle(body.get_center() + Vector2(0, -body.size.y * 0.15), body.size.x * 0.45, Color("#f4f6ff"))
		return
	if shape == "buggy":
		draw_rect(body.grow_individual(-6, 0, -6, 0), col)
		draw_rect(Rect2(body.position + Vector2(0, body.size.y * 0.3), Vector2(body.size.x, body.size.y * 0.4)), col.darkened(0.25), false, 4)
	else:
		draw_rect(body, col)
	draw_rect(Rect2(body.position + Vector2(4, 4), Vector2(body.size.x - 8, 6)), Color(1, 1, 1, 0.25))
	var glass := Color("#1d2a4a") if not night else Color("#0d1222")
	match shape:
		"truck":
			draw_rect(Rect2(body.position + Vector2(6, body.size.y * 0.06), Vector2(body.size.x - 12, body.size.y * 0.16)), glass)
			draw_rect(Rect2(body.position + Vector2(4, body.size.y * 0.3), Vector2(body.size.x - 8, body.size.y * 0.66)), col.darkened(0.15))
		"van":
			draw_rect(Rect2(body.position + Vector2(6, body.size.y * 0.1), Vector2(body.size.x - 12, body.size.y * 0.22)), glass)
		_:
			draw_rect(Rect2(body.position + Vector2(7, body.size.y * 0.2), Vector2(body.size.x - 14, body.size.y * 0.2)), glass)
			draw_rect(Rect2(body.position + Vector2(7, body.size.y * 0.66), Vector2(body.size.x - 14, body.size.y * 0.14)), glass)
	if is_player:
		if str(_paint.get("pattern", "")) == "flames":
			var fl := Color(_paint.colors[1])
			for k in 3:
				var bx := body.position.x + body.size.x * (0.15 + k * 0.28)
				var by := body.position.y + body.size.y * 0.05
				draw_colored_polygon(PackedVector2Array([Vector2(bx, by), Vector2(bx + body.size.x * 0.14, by + body.size.y * 0.42), Vector2(bx - body.size.x * 0.06, by + body.size.y * 0.3)]), fl)
		if shape in ["muscle", "super"]:
			draw_rect(Rect2(body.position + Vector2(body.size.x * 0.4, 0), Vector2(body.size.x * 0.2, body.size.y)), trim)
		elif shape == "van":
			draw_rect(Rect2(body.position + Vector2(0, body.size.y * 0.5), Vector2(body.size.x, 8)), trim)
		else:
			draw_rect(Rect2(body.position + Vector2(body.size.x * 0.2, body.size.y * 0.45), Vector2(body.size.x * 0.6, 6)), trim)
		draw_rect(Rect2(body.position + Vector2(4, 0), Vector2(12, 6)), Color("#fff6c2"))
		draw_rect(Rect2(Vector2(body.end.x - 16, body.position.y), Vector2(12, 6)), Color("#fff6c2"))
	else:
		# Tail lights face the player.
		draw_rect(Rect2(Vector2(body.position.x + 4, body.end.y - 6), Vector2(12, 6)), Color("#ff3d3d"))
		draw_rect(Rect2(Vector2(body.end.x - 16, body.end.y - 6), Vector2(12, 6)), Color("#ff3d3d"))
		if shape == "swerver":
			draw_circle(body.get_center(), 6, Tokens.ACCENT if fmod(_t * 4.0, 2.0) < 1.0 else Color.WHITE)


func _draw_decor(kind: String, p: Vector2, s: float) -> void:
	match kind:
		"building":
			var w := 70.0 * s
			var h := 110.0 * s
			draw_rect(Rect2(p - Vector2(w, h) * 0.5, Vector2(w, h)), Color("#3b4266"))
			for wy in 3:
				for wx in 2:
					draw_rect(Rect2(p + Vector2(-w * 0.35 + wx * w * 0.4, -h * 0.35 + wy * h * 0.28), Vector2(w * 0.22, h * 0.14)), Color("#ffe08a") if (wx + wy) % 2 == 0 else Color("#4f5885"))
		"cactus":
			draw_rect(Rect2(p - Vector2(9, 40) * s, Vector2(18, 80) * s), Color("#3f8f4f"))
			draw_rect(Rect2(p + Vector2(-30, -10) * s, Vector2(22, 12) * s), Color("#3f8f4f"))
			draw_rect(Rect2(p + Vector2(-30, -32) * s, Vector2(12, 30) * s), Color("#3f8f4f"))
		"palm":
			draw_line(p + Vector2(0, 40) * s, p + Vector2(10, -30) * s, Color("#8a5a3a"), 10 * s)
			for k in 5:
				var a := -PI * 0.9 + k * PI * 0.45
				draw_line(p + Vector2(10, -30) * s, p + Vector2(10, -30) * s + Vector2(cos(a), sin(a)) * 46 * s, Color("#3fb56b"), 9 * s)
		_:
			draw_circle(p + Vector2(4, 8) * s, 40 * s, Color(0, 0, 0, 0.2))
			draw_circle(p, 40 * s, Color("#3f9a5a"))
			draw_circle(p + Vector2(-12, -12) * s, 18 * s, Color("#5ec27a"))
