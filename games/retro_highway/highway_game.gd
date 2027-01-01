extends BaseGame
## Retro Highway. Top-down endless racer: 4 lanes, lane-based traffic with
## per-lane speeds, swervers, coins, near misses, boost, upgrades, four
## environments and a day/night cycle. No physics engine: AABB overlap only.
## Two-way mode sends oncoming traffic down the left lanes; Career (mode
## "career") hosts the 30-mission list and plays one mission per run.

const Career := preload("res://games/retro_highway/highway_career.gd")
const CAREER_SCREEN := preload("res://games/retro_highway/highway_career_screen.gd")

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
const WALL_GAP := 2.6             # car lengths: cars closer than this in every lane would wall off the road
const WALL_HORIZON := 120.0       # seconds of traffic motion checked ahead when spawning in Two-way
const ONCOMING_NEAR := 100        # near-miss bonus while driving in an oncoming lane
const NEAR_BONUS := 50
const DEFAULT_STATS := {"top": 1.0, "accel": 1.0, "grip": 1.0, "w": 0.6, "len": 1.0, "armor": 0}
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
## Driving rules for this run: the mode, or in Career the mission's mode.
var rule := ""
var oncoming_m := 0.0             # metres driven in oncoming lanes (Two-way)
var career_n := 0                 # Career mission being played (1-based), 0 outside Career
var career_cleared := false
var career_reward: Dictionary = {}
var stats: Dictionary = DEFAULT_STATS.duplicate()   # equipped vehicle's stats
var hosting := false              # mode "career" without a mission: this node only hosts the career list
var _host: Control


# --- career host -------------------------------------------------------------

## The hub's "Career" mode starts this scene with mode "career" and no
## mission; it then shows the mission list instead of a run.
func _ready() -> void:
	if str(Router.params.get("mode", "")) == "career" and int(Router.params.get("mission", 0)) <= 0:
		hosting = true
		game_id = str(Router.params.get("game_id", "retro_highway"))
		game = Games.get_game(game_id)
		mode = "career"
		var layer := CanvasLayer.new()
		add_child(layer)
		_host = CAREER_SCREEN.new()
		layer.add_child(_host)
		return
	super._ready()


func handle_back() -> bool:
	if hosting:
		return _host.handle_back()
	return super.handle_back()


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_vehicle = equipped("vehicle")
	if mode == "daily":   # Daily is the same race for everyone: stock car, no upgrades (global board)
		_vehicle = game.skin_slot("vehicle").items[0]
	_paint = equipped("paint")
	_wheels = equipped("wheels")
	stats = DEFAULT_STATS.duplicate()
	stats.merge(_vehicle.get("stats", {}), true)
	rule = mode
	if mode == "career":
		career_n = clampi(int(Router.params.get("mission", Career.current())), 1, Career.count())
		rule = str(Career.mission(career_n).mode)
	_handling = 0 if mode == "daily" else Economy.upgrade_level(game_id, "handling")
	_magnet = 0 if mode == "daily" else Economy.upgrade_level(game_id, "magnet")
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
	shield = (0 if mode == "daily" else Economy.upgrade_level(game_id, "armor")) + int(stats.armor)
	oncoming_m = 0.0
	career_cleared = false
	career_reward = {}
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
	if career_n > 0:
		var m := Career.mission(career_n)
		hud.banner(tr("MISSION %d: %s") % [career_n, tr(str(m.desc)).to_upper()], Tokens.ACCENT, 1.2)
	elif rule == "trial":
		hud.banner(tr("REACH %d m!") % int(TRIAL_LEN), Tokens.ACCENT, 0.8)
	elif rule == "twoway":
		hud.banner(tr("ONCOMING TRAFFIC ON THE LEFT!"), Tokens.SECONDARY, 0.8)
	elif rule == "police":
		hud.banner(tr("LOSE THE POLICE!"), Tokens.DANGER, 0.8)
	elif shield > 0:
		hud.banner(tr("SHIELD x%d") % shield, Tokens.SECONDARY, 0.7)


# --- environment ---------------------------------------------------------------

func env() -> Dictionary:
	return ENVS[int(distance / ENV_LEN) % ENVS.size()]


func is_night() -> bool:
	return rule == "night" or int(distance / ENV_LEN) % (ENVS.size() * 2) >= ENVS.size()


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
	var target_speed := minf(BASE_SPEED + distance * 0.12, MAX_SPEED) * float(diff(0.92, 1.0, 1.08)) * float(stats.top)
	speed = lerpf(speed, target_speed * (BOOST if boosting else 1.0), minf(1.0, delta * 3.0 * float(stats.accel)))
	# Steering: lanes, or free steering with tilt.
	var tilt := SwipeInput.tilt()
	if tilt != 0.0:
		player_x = clampf(player_x + tilt * 700.0 * delta, road.position.x + lane_w * 0.5, road.end.x - lane_w * 0.5)
		player_lane = clampi(int((player_x - road.position.x) / lane_w), 0, LANES - 1)
	else:
		var k := (11.0 + _handling * 3.5) * float(stats.grip)
		player_x = lerpf(player_x, _lane_x(player_lane), minf(1.0, delta * k))
	var dm := speed * delta / PX_PER_M
	distance += dm
	if is_night():
		night_distance += dm
	var against := in_oncoming_lane()
	if against:
		oncoming_m += dm
	var whole := int(distance)
	if whole > _scored_m:
		var pts := (whole - _scored_m) * (2 if boosting and rule != "trial" else 1) * (2 if against else 1)
		add_score(int(pts * (1.5 if rule == "night" else (1.2 if rule == "police" else 1.0))))
		_scored_m = whole
	if rule == "trial" and _trial_update(delta):
		return
	if rule == "police" and _police_update(delta):
		return
	if career_n > 0 and career_value() >= float(Career.mission(career_n).goal):
		_career_clear()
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
		c.y += (speed + c.speed if c.get("onc", false) else speed - c.speed) * delta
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
				hud.banner(tr("SHIELD SAVED YOU!"), Tokens.SECONDARY, 0.7)
				continue
			elif rule == "trial":
				time_left -= TRIAL_CRASH_PENALTY
				invuln = 1.4
				speed *= 0.5
				_smash(c, r)
				traffic.remove_at(i)
				hud.banner(tr("CRASH  -%ds") % int(TRIAL_CRASH_PENALTY), Tokens.DANGER, 0.7)
				continue
			else:
				_crash(c, r)
				return
		# Near miss: car passes the player's front within a lane-width, untouched.
		if not c.near_done and r.position.y > pr.end.y:
			c.near_done = true
			if absf(c.x - player_x) < lane_w * 1.15 and invuln <= 0.0:
				near += 1
				if rule == "police":
					police_gap = minf(POLICE_MAX_GAP, police_gap + 6.0)
				var against := in_oncoming_lane()
				add_score(ONCOMING_NEAR if against else NEAR_BONUS, Vector2(player_x, player_y - 90), Tokens.SECONDARY)
				fx.float_text(Vector2(player_x, player_y - 130), tr("HEAD-ON MISS!") if against else tr("NEAR MISS!"), Tokens.SECONDARY, 30)
				Audio.play("whoosh")
				UI.haptic(10)
		if c.y > view_size.y + car_len * 3 or c.y < -view_size.y * 2.0 - car_len * 4:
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
		if distance > 800 and rule != "twoway":
			kinds.append("swerver")      # swervers would cross into oncoming lanes
		var kind: String = kinds[rng.randi() % kinds.size()]
		var cols: Array = TRAFFIC[kind].colors
		var spd := lane_speed[l] * (1.25 if kind == "bike" else (0.8 if kind == "truck" else 1.0))
		var car := {"lane": l, "x": _lane_x(l), "y": y, "kind": kind, "color": Color(cols[rng.randi() % cols.size()]),
			"speed": spd, "near_done": false, "t": rng.randf_range(0.8, 1.6), "onc": is_oncoming(l)}
		if rule == "twoway" and would_wall(car):
			continue
		traffic.append(car)
		placed += 1


## Two-way: true for the left lanes, where traffic drives towards the player.
func is_oncoming(l: int) -> bool:
	return rule == "twoway" and l < LANES / 2


func in_oncoming_lane() -> bool:
	return is_oncoming(player_lane)


## Screen speed of a car relative to the road scroll. Every car also moves by
## the player's speed, so the gap between two cars changes only by these.
func _rel_v(c: Dictionary) -> float:
	return float(c.speed) if c.get("onc", false) else -float(c.speed)


## Two-way spawning guard. Oncoming and same-way cars close on each other, so
## a gap that is open at spawn time can close later. Cars move in straight
## lines (no swervers in Two-way), so this checks the next WALL_HORIZON
## seconds: if every other lane would at some moment have a car within
## WALL_GAP car lengths of the new one, the new car is not spawned. Since
## every car passed this check, all four lanes are never blocked together.
func would_wall(cand: Dictionary) -> bool:
	var w := car_len * WALL_GAP
	var common: Array = [[0.0, WALL_HORIZON]]
	for l in LANES:
		if l == int(cand.lane):
			continue
		var spans: Array = []
		for o in traffic:
			if int(o.lane) != l:
				continue
			var d0: float = float(cand.y) - float(o.y)
			var dv: float = _rel_v(cand) - _rel_v(o)
			if is_zero_approx(dv):
				if absf(d0) < w:
					spans.append([0.0, WALL_HORIZON])
				continue
			var a := (-w - d0) / dv
			var b := (w - d0) / dv
			var lo := maxf(0.0, minf(a, b))
			var hi := minf(WALL_HORIZON, maxf(a, b))
			if lo < hi:
				spans.append([lo, hi])
		common = _intersect_spans(common, spans)
		if common.is_empty():
			return false
	return true


static func _intersect_spans(a: Array, b: Array) -> Array:
	var out: Array = []
	for x in a:
		for y in b:
			var lo := maxf(x[0], y[0])
			var hi := minf(x[1], y[1])
			if lo < hi:
				out.append([lo, hi])
	return out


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
		hud.banner(tr("CHECKPOINT  +%ds") % int(add), Tokens.SUCCESS, 0.6)
		Audio.play("powerup")
	if distance >= TRIAL_LEN:
		trial_finished = true
		var bonus := 2000 + int(maxf(time_left, 0.0) * 50.0)
		add_score(bonus)
		if career_n > 0 and career_value() >= float(Career.mission(career_n).goal):
			_career_clear([[tr("Time left"), "%.1f s" % maxf(time_left, 0.0)], [tr("Finish bonus"), bonus]])
			return true
		end_game({"title": tr("Finish!"), "won": true, "lines": [[tr("Time left"), "%.1f s" % maxf(time_left, 0.0)], [tr("Finish bonus"), bonus]]})
		return true
	if time_left <= 0.0:
		time_left = 0.0
		end_game({"title": tr("Time up!"), "lines": [[tr("Short by"), "%d m" % int(TRIAL_LEN - distance)]]})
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
		end_game({"title": tr("Busted!")})
		return true
	return false


## Live value of the Career mission's stat in this run.
func career_value() -> float:
	if career_n <= 0:
		return 0.0
	match str(Career.mission(career_n).stat):
		"distance": return distance
		"near": return float(near)
		"coins_run": return float(coins_run)
		"oncoming": return oncoming_m
		"trial_finish": return 1.0 if trial_finished else 0.0
		"trial_spare": return maxf(time_left, 0.0) if trial_finished else 0.0
	return 0.0


## The Career mission's goal is met: record it (pays once) and end the run as a win.
func _career_clear(lines: Array = []) -> void:
	career_cleared = true
	career_reward = Career.complete(career_n)
	var m := Career.mission(career_n)
	if not career_reward.is_empty():
		lines.append([tr("Mission reward"), "+%d" % int(career_reward.coins)])
		if str(career_reward.vehicle) != "":
			lines.append([tr("New vehicle"), _vehicle_name(str(career_reward.vehicle))])
		if career_n < Career.count():
			lines.append([tr("Next mission"), "%d. %s" % [career_n + 1, tr(Career.mission(career_n + 1).title)]])
	end_game({"title": tr("Mission complete!"), "won": true, "lines": [[tr("Mission"), "%d. %s" % [career_n, tr(m.title)]]] + lines})


func _vehicle_name(id: String) -> String:
	for it in game.skin_slot("vehicle").items:
		if it.id == id:
			return str(it.name)
	return id


func _crash(c: Dictionary, r: Rect2) -> void:
	crashed = true
	_smash(c, r)
	shake(22)
	UI.haptic(120)
	end_game({"title": tr("Crashed!")})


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
	var size := Vector2(lane_w * float(stats.w), car_len * float(stats.len))
	return Rect2(Vector2(player_x, player_y) - size * 0.5, size)


func _update_info() -> void:
	if rule == "trial":
		hud.set_timer(maxf(time_left, 0.0))
	elif rule == "police":
		hud.set_info("%d m" % int(police_gap), "heart")
	else:
		hud.set_info("%d m" % int(distance), "car")


func _result_lines() -> Array:
	var out := [[tr("Distance"), "%d m" % int(distance)], [tr("Near misses"), near], [tr("Coins picked"), coins_run]]
	if rule == "twoway":
		out.append([tr("Oncoming lanes"), "%d m" % int(oncoming_m)])
	if career_n > 0 and not career_cleared:
		var m := Career.mission(career_n)
		out.append([tr("Mission %d") % career_n, "%d / %d" % [int(career_value()), int(m.goal)]])
	return out


func _run_stats() -> Dictionary:
	Achievements.add_stat(game_id, "total_distance", int(distance))
	Achievements.add_stat(game_id, "near_total", near)
	Achievements.add_stat(game_id, "night_total", int(night_distance))
	Achievements.set_stat_max(game_id, "best_distance", int(distance))
	Achievements.set_stat_max(game_id, "best_near", near)
	Achievements.set_stat_max(game_id, "best_oncoming", int(oncoming_m))
	return {"distance": int(distance), "coins_run": coins_run, "near": near, "night_distance": int(night_distance),
		"trial_finish": 1 if trial_finished else 0, "police_distance": int(distance) if rule == "police" else 0,
		"oncoming": int(oncoming_m)}


# --- rendering -----------------------------------------------------------------

func _draw() -> void:
	if hosting:
		return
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
	if rule == "twoway":
		# Oncoming lanes: a faint red tint and a double yellow centre line.
		draw_rect(Rect2(road.position, Vector2(lane_w * LANES / 2, road.size.y)), Color(1, 0.2, 0.2, 0.05))
		var cx := road.position.x + lane_w * LANES / 2
		for dx in [-7.0, 3.0]:
			draw_rect(Rect2(cx + dx, 0, 4, view_size.y), Color("#ffc93c"))
	for l in range(1, LANES):
		if rule == "twoway" and l == LANES / 2:
			continue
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
	if rule == "trial":
		_draw_gate(next_cp if next_cp < TRIAL_LEN else TRIAL_LEN, next_cp >= TRIAL_LEN)
		if next_cp < TRIAL_LEN:
			_draw_gate(TRIAL_LEN, true)
	for c in traffic:
		_draw_car(_car_rect(c), c.color, c.kind, false, night, Color.WHITE, c.get("onc", false))
	if rule == "police" and not busted:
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
	if in_oncoming_lane() and not crashed:
		draw_string(ThemeDB.fallback_font, Vector2(0, view_size.y * 0.2), tr("ONCOMING  x2"), HORIZONTAL_ALIGNMENT_CENTER, view_size.x, 30, Color(Tokens.SECONDARY, 0.85))
	# Environment label at boundaries
	var into := fmod(distance, ENV_LEN)
	if into < 60.0 and distance > 60.0:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, view_size.y * 0.35), tr(str(e.name)).to_upper() + (tr("  ·  NIGHT") if night else ""), HORIZONTAL_ALIGNMENT_CENTER, view_size.x, 40, Color(1, 1, 1, 1.0 - into / 60.0))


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
	draw_string(font, Vector2(road.position.x, y - 14), (tr("FINISH") if finish else tr("CHECKPOINT")), HORIZONTAL_ALIGNMENT_CENTER, road.size.x, 26, Color.WHITE)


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


const SPECIAL_SHAPES := ["rickshaw", "cruiser", "taxi", "bus", "pickup", "suv", "racer",
	"scooter", "hatch", "roadster", "jeep", "limo", "boxtruck", "armored", "hyper",
	"kei", "bubble", "kart", "wagon", "tractor", "icecream", "sidecar", "camper", "ambulance",
	"rally", "tanker", "fire", "ev", "monster", "sportbike", "gt", "dragster"]


func _draw_car(r: Rect2, col: Color, shape: String, is_player: bool, night: bool, trim := Color.WHITE, onc := false) -> void:
	if shape in SPECIAL_SHAPES:
		_draw_special(r, col, trim, shape, night)
		return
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
	elif onc:
		# Oncoming traffic faces the player: headlights (and their glow at night).
		var hl := Color("#fff6c2")
		draw_rect(Rect2(Vector2(body.position.x + 4, body.end.y - 7), Vector2(12, 7)), hl)
		draw_rect(Rect2(Vector2(body.end.x - 16, body.end.y - 7), Vector2(12, 7)), hl)
		if night:
			var a := Vector2(body.position.x + 6, body.end.y)
			var b := Vector2(body.end.x - 6, body.end.y)
			draw_colored_polygon(PackedVector2Array([a, b, b + Vector2(40, 180), a + Vector2(-40, 180)]), Color(1, 0.95, 0.7, 0.14))
	else:
		# Tail lights face the player.
		draw_rect(Rect2(Vector2(body.position.x + 4, body.end.y - 6), Vector2(12, 6)), Color("#ff3d3d"))
		draw_rect(Rect2(Vector2(body.end.x - 16, body.end.y - 6), Vector2(12, 6)), Color("#ff3d3d"))
		if shape == "swerver":
			draw_circle(body.get_center(), 6, Tokens.ACCENT if fmod(_t * 4.0, 2.0) < 1.0 else Color.WHITE)


## Garage vehicles with their own silhouettes (player only, top-down, nose up).
func _draw_special(r: Rect2, col: Color, trim: Color, shape: String, night: bool) -> void:
	var glass := Color("#1d2a4a") if not night else Color("#0d1222")
	var tyre := Color("#1b1b2b")
	var hub := Color(_wheels.get("colors", ["#1b1b2b", "#5a6380"])[1])
	var lamp := Color("#fff6c2")
	var p := r.position
	var w := r.size.x
	var h := r.size.y
	draw_rect(Rect2(p + Vector2(6, 10), r.size), Color(0, 0, 0, 0.28))
	match shape:
		"rickshaw":
			# Three-wheeler: one front wheel, two rear, open cab, canvas roof.
			draw_rect(Rect2(p + Vector2(w * 0.5 - 4, -2), Vector2(8, h * 0.16)), tyre)
			for wx in [-6.0, w - 2.0]:
				draw_rect(Rect2(p + Vector2(wx, h * 0.66), Vector2(8, h * 0.2)), tyre)
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.3, h * 0.05), p + Vector2(w * 0.7, h * 0.05),
				p + Vector2(w, h * 0.35), p + Vector2(w, h), p + Vector2(0, h), p + Vector2(0, h * 0.35)]), col)
			draw_rect(Rect2(p + Vector2(2, h * 0.3), Vector2(w - 4, h * 0.62)), trim)            # canvas roof
			draw_rect(Rect2(p + Vector2(5, h * 0.36), Vector2(w - 10, 4)), trim.darkened(0.25))
			draw_rect(Rect2(p + Vector2(w * 0.32, h * 0.12), Vector2(w * 0.36, h * 0.12)), glass)
			draw_circle(p + Vector2(w * 0.5, h * 0.06), 5, lamp)
		"cruiser":
			# Heavy single-cylinder cruiser: two tyres in line, round tank, wide bars, rider.
			draw_rect(Rect2(p + Vector2(w * 0.5 - 5, 0), Vector2(10, h * 0.26)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.5 - 6, h * 0.72), Vector2(12, h * 0.28)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.2, h * 0.18), Vector2(w * 0.6, h * 0.62)), col)
			draw_line(p + Vector2(-w * 0.45, h * 0.2), p + Vector2(w * 1.45, h * 0.2), Color("#c9d1e6"), 4)
			draw_circle(p + Vector2(w * 0.5, h * 0.36), w * 0.34, trim)                           # tank
			draw_circle(p + Vector2(w * 0.5, h * 0.58), w * 0.48, Color("#5a3a2a"))               # rider's back
			draw_circle(p + Vector2(w * 0.5, h * 0.5), w * 0.36, Color("#2a2a3a"))                # helmet
			draw_circle(p + Vector2(w * 0.5, h * 0.04), 5, lamp)
		"taxi":
			# Classic rounded taxi: black body, yellow roof and a roof sign.
			for wy in [0.16, 0.7]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.16)), tyre)
			draw_rect(Rect2(p + Vector2(0, h * 0.06), Vector2(w, h * 0.88)), col)
			draw_circle(p + Vector2(w * 0.25, h * 0.08), w * 0.25, col)
			draw_circle(p + Vector2(w * 0.75, h * 0.08), w * 0.25, col)
			draw_circle(p + Vector2(w * 0.25, h * 0.92), w * 0.25, col)
			draw_circle(p + Vector2(w * 0.75, h * 0.92), w * 0.25, col)
			draw_rect(Rect2(p + Vector2(5, h * 0.26), Vector2(w - 10, h * 0.5)), trim)            # yellow roof
			draw_rect(Rect2(p + Vector2(7, h * 0.22), Vector2(w - 14, h * 0.07)), glass)
			draw_rect(Rect2(p + Vector2(7, h * 0.74), Vector2(w - 14, h * 0.06)), glass)
			draw_rect(Rect2(p + Vector2(w * 0.3, h * 0.44), Vector2(w * 0.4, h * 0.1)), Color("#f4f6ff"))   # TAXI sign
			draw_rect(Rect2(p + Vector2(w * 0.12, 0), Vector2(10, 6)), lamp)
			draw_rect(Rect2(p + Vector2(w * 0.88 - 10, 0), Vector2(10, 6)), lamp)
		"bus":
			# Long coach: three axles, roof hatches, a long glass band.
			for wy in [0.1, 0.62, 0.8]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.1)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(4, h * 0.03), Vector2(w - 8, h * 0.08)), glass)
			draw_rect(Rect2(p + Vector2(w * 0.18, h * 0.16), Vector2(w * 0.64, h * 0.8)), trim)
			for k in 3:
				draw_rect(Rect2(p + Vector2(w * 0.32, h * (0.26 + k * 0.24)), Vector2(w * 0.36, h * 0.1)), trim.darkened(0.2))
			draw_rect(Rect2(p + Vector2(0, h * 0.5), Vector2(w, 6)), col.darkened(0.3))
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 5)), lamp)
		"pickup":
			for wy in [0.14, 0.72]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.16)), tyre)
					draw_rect(Rect2(p + Vector2(wx + 2, h * wy + h * 0.05), Vector2(4, h * 0.06)), hub)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.16), Vector2(w - 12, h * 0.14)), glass)
			draw_rect(Rect2(p + Vector2(6, h * 0.34), Vector2(w - 12, h * 0.08)), col.darkened(0.2))
			draw_rect(Rect2(p + Vector2(6, h * 0.48), Vector2(w - 12, h * 0.48)), col.darkened(0.35))   # open bed
			draw_rect(Rect2(p + Vector2(10, h * 0.56), Vector2(w - 20, h * 0.3)), trim, false, 3)
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 6)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 6)), lamp)
		"suv":
			for wy in [0.14, 0.72]:
				for wx in [-6.0, w - 2.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.17)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(4, h * 0.2), Vector2(w - 8, h * 0.66)), col.lightened(0.1))
			draw_rect(Rect2(p + Vector2(7, h * 0.18), Vector2(w - 14, h * 0.13)), glass)
			draw_rect(Rect2(p + Vector2(7, h * 0.78), Vector2(w - 14, h * 0.08)), glass)
			for k in 4:     # roof rails and rack
				draw_rect(Rect2(p + Vector2(8, h * (0.36 + k * 0.1)), Vector2(w - 16, 3)), trim)
			draw_rect(Rect2(p + Vector2(w - 14, h * 0.9), Vector2(10, h * 0.1)), Color("#1b1b2b"))   # spare wheel
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 6)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 6)), lamp)
		"racer":
			# Open-wheel racer: exposed wheels, narrow nose, front and rear wings.
			for wy in [0.12, 0.7]:
				for wx in [-w * 0.18, w * 0.9]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(w * 0.28, h * 0.2)), tyre)
					draw_rect(Rect2(p + Vector2(wx + w * 0.08, h * wy + h * 0.07), Vector2(w * 0.12, h * 0.06)), hub)
			draw_rect(Rect2(p + Vector2(-w * 0.1, 0), Vector2(w * 1.2, h * 0.07)), trim)        # front wing
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.42, h * 0.04), p + Vector2(w * 0.58, h * 0.04),
				p + Vector2(w * 0.75, h * 0.45), p + Vector2(w * 0.8, h * 0.92), p + Vector2(w * 0.2, h * 0.92), p + Vector2(w * 0.25, h * 0.45)]), col)
			draw_circle(p + Vector2(w * 0.5, h * 0.5), w * 0.17, Color("#1b1b2b"))               # cockpit
			draw_circle(p + Vector2(w * 0.5, h * 0.5), w * 0.1, trim)                            # helmet
			draw_rect(Rect2(p + Vector2(-w * 0.05, h * 0.92), Vector2(w * 1.1, h * 0.08)), col.darkened(0.3))   # rear wing
		"scooter":
			# Step-through scooter: two small wheels in line, apron, rider with a round helmet.
			draw_rect(Rect2(p + Vector2(w * 0.5 - 4, 0), Vector2(8, h * 0.2)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.5 - 5, h * 0.78), Vector2(10, h * 0.22)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.15, h * 0.12), Vector2(w * 0.7, h * 0.7)), col)
			draw_rect(Rect2(p + Vector2(-w * 0.35, h * 0.16), Vector2(w * 1.7, 4)), Color("#c9d1e6"))    # handlebar
			draw_circle(p + Vector2(w * 0.5, h * 0.55), w * 0.46, trim)                              # rider
			draw_circle(p + Vector2(w * 0.5, h * 0.46), w * 0.34, col.darkened(0.25))                 # helmet
			draw_circle(p + Vector2(w * 0.5, h * 0.03), 5, lamp)
		"hatch":
			# Tiny rounded hatchback: short bonnet, big rear glass.
			for wy in [0.14, 0.7]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.17)), tyre)
			draw_rect(Rect2(p + Vector2(0, h * 0.08), Vector2(w, h * 0.86)), col)
			draw_circle(p + Vector2(w * 0.5, h * 0.12), w * 0.48, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.22), Vector2(w - 12, h * 0.16)), glass)
			draw_rect(Rect2(p + Vector2(5, h * 0.42), Vector2(w - 10, h * 0.34)), trim)              # roof
			draw_rect(Rect2(p + Vector2(6, h * 0.8), Vector2(w - 12, h * 0.12)), glass)
			draw_circle(p + Vector2(w * 0.2, h * 0.06), 5, lamp)
			draw_circle(p + Vector2(w * 0.8, h * 0.06), 5, lamp)
		"roadster":
			# Open two-seater: long bonnet, windscreen, two seats, roll hoops.
			for wy in [0.12, 0.72]:
				for wx in [-6.0, w - 2.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.17)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(w * 0.3, h * 0.05), Vector2(w * 0.4, h * 0.3)), col.lightened(0.15))   # bonnet bulge
			draw_rect(Rect2(p + Vector2(5, h * 0.4), Vector2(w - 10, 5)), glass)                    # windscreen
			for sx in [0.28, 0.72]:
				draw_circle(p + Vector2(w * sx, h * 0.58), w * 0.15, trim)                          # seats
				draw_arc(p + Vector2(w * sx, h * 0.7), w * 0.13, PI, TAU, 8, Color("#c9d1e6"), 3)    # roll hoops
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 6)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 6)), lamp)
		"jeep":
			# Boxy open 4x4: chunky tyres, roll cage, spare on the back.
			for wy in [0.1, 0.7]:
				for wx in [-8.0, w - 2.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(10, h * 0.2)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(4, h * 0.04), Vector2(w - 8, h * 0.06)), Color("#2a2a3a"))   # grille
			draw_rect(Rect2(p + Vector2(5, h * 0.3), Vector2(w - 10, 5)), glass)
			draw_rect(Rect2(p + Vector2(6, h * 0.36), Vector2(w - 12, h * 0.46)), trim, false, 3)   # roll cage
			draw_line(p + Vector2(6, h * 0.59), p + Vector2(w - 6, h * 0.59), trim, 3)
			draw_circle(p + Vector2(w * 0.5, h * 0.95), w * 0.2, Color("#1b1b2b"))                  # spare wheel
			draw_circle(p + Vector2(w * 0.18, h * 0.07), 5, lamp)
			draw_circle(p + Vector2(w * 0.82, h * 0.07), 5, lamp)
		"limo":
			# Stretch limousine: long body, three glass bands, chrome trim line.
			for wy in [0.08, 0.84]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.09)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.14), Vector2(w - 12, h * 0.07)), glass)
			for k in 3:
				draw_rect(Rect2(p + Vector2(6, h * (0.28 + k * 0.18)), Vector2(w - 12, h * 0.1)), trim)
			draw_rect(Rect2(p + Vector2(6, h * 0.86), Vector2(w - 12, h * 0.05)), glass)
			draw_rect(Rect2(p + Vector2(2, h * 0.24), Vector2(3, h * 0.58)), Color("#c9d1e6"))
			draw_rect(Rect2(p + Vector2(w - 5, h * 0.24), Vector2(3, h * 0.58)), Color("#c9d1e6"))
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 5)), lamp)
		"boxtruck":
			# Cab up front, tall cargo box behind with a roll-up door.
			for wy in [0.1, 0.66, 0.82]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.12)), tyre)
			draw_rect(Rect2(p + Vector2(3, 0), Vector2(w - 6, h * 0.26)), trim)                    # cab
			draw_rect(Rect2(p + Vector2(7, h * 0.05), Vector2(w - 14, h * 0.1)), glass)
			draw_rect(Rect2(p + Vector2(0, h * 0.28), Vector2(w, h * 0.72)), col)                  # box
			for k in 5:
				draw_line(p + Vector2(4, h * (0.4 + k * 0.12)), p + Vector2(w - 4, h * (0.4 + k * 0.12)), col.darkened(0.2), 2)
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(10, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 14, 0), Vector2(10, 5)), lamp)
		"armored":
			# Armored car: angled nose, slit windows, riveted plates, roof hatch.
			for wy in [0.12, 0.42, 0.72]:
				for wx in [-7.0, w - 1.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.16)), tyre)
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.18, 0), p + Vector2(w * 0.82, 0),
				p + Vector2(w, h * 0.16), p + Vector2(w, h), p + Vector2(0, h), p + Vector2(0, h * 0.16)]), col)
			draw_rect(Rect2(p + Vector2(w * 0.2, h * 0.16), Vector2(w * 0.6, 5)), glass)           # vision slit
			draw_rect(Rect2(p + Vector2(5, h * 0.3), Vector2(w - 10, h * 0.62)), col.darkened(0.15))
			for k in 4:
				for sx in [0.15, 0.85]:
					draw_circle(p + Vector2(w * sx, h * (0.36 + k * 0.16)), 2.5, trim)               # rivets
			draw_circle(p + Vector2(w * 0.5, h * 0.55), w * 0.2, trim)                            # hatch
			draw_circle(p + Vector2(w * 0.5, h * 0.55), w * 0.12, col.darkened(0.35))
		"hyper":
			# Wedge hypercar: pointed nose, canopy, side intakes, wide rear wing.
			for wy in [0.16, 0.7]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.17)), tyre)
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.5, 0), p + Vector2(w, h * 0.3), p + Vector2(w, h * 0.92),
				p + Vector2(0, h * 0.92), p + Vector2(0, h * 0.3)]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.5, h * 0.22), p + Vector2(w * 0.72, h * 0.45),
				p + Vector2(w * 0.66, h * 0.7), p + Vector2(w * 0.34, h * 0.7), p + Vector2(w * 0.28, h * 0.45)]), trim)   # canopy
			for sx in [0.06, 0.8]:
				draw_rect(Rect2(p + Vector2(w * sx, h * 0.52), Vector2(w * 0.14, h * 0.16)), Color("#1b1b2b"))   # intakes
			draw_rect(Rect2(p + Vector2(-w * 0.06, h * 0.9), Vector2(w * 1.12, h * 0.1)), trim)   # rear wing
			draw_line(p + Vector2(w * 0.5, h * 0.03), p + Vector2(w * 0.5, h * 0.2), lamp, 3)
		"kei":
			# Tiny cab-over kei van: flat nose, tall glass, roof rack bars.
			for wy in [0.12, 0.72]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.16)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(4, h * 0.04), Vector2(w - 8, h * 0.18)), glass)            # big windscreen
			draw_rect(Rect2(p + Vector2(4, h * 0.26), Vector2(w - 8, h * 0.68)), trim)            # roof
			for k in 3:
				draw_rect(Rect2(p + Vector2(7, h * (0.4 + k * 0.16)), Vector2(w - 14, 3)), col.darkened(0.2))
			draw_rect(Rect2(p + Vector2(3, 0), Vector2(9, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 12, 0), Vector2(9, 5)), lamp)
		"bubble":
			# Round vintage bubble car: domed roof, round fenders and lamps.
			for wy in [0.14, 0.7]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.16)), tyre)
			draw_circle(p + Vector2(w * 0.5, h * 0.5), w * 0.5, col)
			draw_rect(Rect2(p + Vector2(0, h * 0.22), Vector2(w, h * 0.56)), col)
			draw_circle(p + Vector2(w * 0.5, h * 0.22), w * 0.48, col)
			draw_circle(p + Vector2(w * 0.5, h * 0.8), w * 0.46, col)
			draw_circle(p + Vector2(w * 0.5, h * 0.52), w * 0.32, trim)                           # domed roof
			draw_rect(Rect2(p + Vector2(w * 0.22, h * 0.26), Vector2(w * 0.56, h * 0.08)), glass)
			draw_circle(p + Vector2(w * 0.2, h * 0.04), 5, lamp)
			draw_circle(p + Vector2(w * 0.8, h * 0.04), 5, lamp)
		"kart":
			# Go-kart: open frame, four exposed tyres, driver, bumper bar.
			for wy in [0.06, 0.7]:
				for wx in [-w * 0.2, w * 0.86]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(w * 0.34, h * 0.24)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.12, h * 0.1), Vector2(w * 0.76, h * 0.82)), col)
			draw_rect(Rect2(p + Vector2(-w * 0.1, h * 0.0), Vector2(w * 1.2, h * 0.06)), trim)    # front bumper
			draw_circle(p + Vector2(w * 0.5, h * 0.55), w * 0.28, Color("#2a2a3a"))               # seat
			draw_circle(p + Vector2(w * 0.5, h * 0.5), w * 0.2, trim)                             # helmet
			draw_line(p + Vector2(w * 0.25, h * 0.3), p + Vector2(w * 0.75, h * 0.3), Color("#c9d1e6"), 3)   # wheel
		"wagon":
			# Long estate wagon: long roof, wood side panels, roof rails.
			for wy in [0.14, 0.74]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.14)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(0, h * 0.3), Vector2(4, h * 0.6)), trim)                  # wood trim
			draw_rect(Rect2(p + Vector2(w - 4, h * 0.3), Vector2(4, h * 0.6)), trim)
			draw_rect(Rect2(p + Vector2(7, h * 0.16), Vector2(w - 14, h * 0.12)), glass)
			draw_rect(Rect2(p + Vector2(7, h * 0.32), Vector2(w - 14, h * 0.56)), col.lightened(0.12))   # long roof
			draw_rect(Rect2(p + Vector2(9, h * 0.34), Vector2(3, h * 0.52)), trim)                # roof rails
			draw_rect(Rect2(p + Vector2(w - 12, h * 0.34), Vector2(3, h * 0.52)), trim)
			draw_rect(Rect2(p + Vector2(7, h * 0.9), Vector2(w - 14, h * 0.06)), glass)
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 6)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 6)), lamp)
		"tractor":
			# Farm tractor: small front wheels, huge rear wheels, bonnet, open seat.
			for wx in [-4.0, w - 4.0]:
				draw_rect(Rect2(p + Vector2(wx, h * 0.08), Vector2(8, h * 0.18)), tyre)
			for wx in [-w * 0.22, w * 0.86]:
				draw_rect(Rect2(p + Vector2(wx, h * 0.56), Vector2(w * 0.36, h * 0.4)), tyre)
				for k in 4:
					draw_line(p + Vector2(wx, h * (0.6 + k * 0.09)), p + Vector2(wx + w * 0.36, h * (0.6 + k * 0.09)), Color("#3a3a4a"), 2)   # treads
			draw_rect(Rect2(p + Vector2(w * 0.25, 0), Vector2(w * 0.5, h * 0.5)), col)            # bonnet
			draw_rect(Rect2(p + Vector2(w * 0.32, h * 0.04), Vector2(w * 0.36, 4)), Color("#2a2a3a"))   # grille
			draw_rect(Rect2(p + Vector2(w * 0.12, h * 0.46), Vector2(w * 0.76, h * 0.5)), col.darkened(0.15))
			draw_circle(p + Vector2(w * 0.5, h * 0.72), w * 0.2, trim)                            # seat
			draw_line(p + Vector2(w * 0.62, h * 0.12), p + Vector2(w * 0.62, h * 0.28), Color("#5a5a6a"), 4)   # exhaust
			draw_circle(p + Vector2(w * 0.32, h * 0.03), 4, lamp)
			draw_circle(p + Vector2(w * 0.68, h * 0.03), 4, lamp)
		"icecream":
			# Ice-cream truck: cab, serving hatch, giant cone on the roof.
			for wy in [0.12, 0.74]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.13)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.05), Vector2(w - 12, h * 0.12)), glass)
			for k in 4:
				draw_rect(Rect2(p + Vector2(k * w / 4.0, h * 0.22), Vector2(w / 8.0, h * 0.05)), trim)   # awning stripes
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.5, h * 0.82), p + Vector2(w * 0.68, h * 0.48),
				p + Vector2(w * 0.32, h * 0.48)]), Color("#e0b06a"))                              # cone
			draw_circle(p + Vector2(w * 0.5, h * 0.44), w * 0.2, trim)                            # scoop
			draw_circle(p + Vector2(w * 0.5, h * 0.36), w * 0.08, Color("#ff3d5a"))               # cherry
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 5)), lamp)
		"sidecar":
			# Motorbike with a sidecar on the right: three wheels, rider, bubble car.
			draw_rect(Rect2(p + Vector2(w * 0.3 - 4, 0), Vector2(8, h * 0.24)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.3 - 5, h * 0.74), Vector2(10, h * 0.26)), tyre)
			draw_rect(Rect2(p + Vector2(w - 4, h * 0.5), Vector2(7, h * 0.2)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.18, h * 0.16), Vector2(w * 0.24, h * 0.62)), col)
			draw_line(p + Vector2(-w * 0.05, h * 0.18), p + Vector2(w * 0.65, h * 0.18), Color("#c9d1e6"), 3)
			draw_circle(p + Vector2(w * 0.3, h * 0.55), w * 0.2, Color("#5a3a2a"))                # rider
			draw_circle(p + Vector2(w * 0.3, h * 0.48), w * 0.15, trim)                           # helmet
			draw_circle(p + Vector2(w * 0.74, h * 0.55), w * 0.24, col)                           # sidecar tub
			draw_circle(p + Vector2(w * 0.74, h * 0.6), w * 0.14, trim.darkened(0.3))
			draw_circle(p + Vector2(w * 0.3, h * 0.04), 4, lamp)
		"camper":
			# Camper van: split windscreen, pop-up roof, spare wheel on the back.
			for wy in [0.12, 0.74]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.13)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(0, 0), Vector2(w, h * 0.22)), trim)                       # two-tone nose
			draw_rect(Rect2(p + Vector2(5, h * 0.06), Vector2(w * 0.5 - 7, h * 0.1)), glass)      # split screen
			draw_rect(Rect2(p + Vector2(w * 0.5 + 2, h * 0.06), Vector2(w * 0.5 - 7, h * 0.1)), glass)
			draw_rect(Rect2(p + Vector2(6, h * 0.3), Vector2(w - 12, h * 0.5)), trim)             # pop-up roof
			draw_rect(Rect2(p + Vector2(9, h * 0.34), Vector2(w - 18, h * 0.42)), trim.darkened(0.12))
			draw_circle(p + Vector2(w * 0.5, h * 0.94), w * 0.18, Color("#1b1b2b"))               # spare wheel
			draw_circle(p + Vector2(w * 0.2, h * 0.03), 4, lamp)
			draw_circle(p + Vector2(w * 0.8, h * 0.03), 4, lamp)
		"ambulance":
			# Ambulance: cab, white box with a red cross and a light bar.
			for wy in [0.12, 0.74]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.13)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.05), Vector2(w - 12, h * 0.12)), glass)
			var lit := fmod(_t * 6.0, 2.0) < 1.0
			draw_rect(Rect2(p + Vector2(5, h * 0.2), Vector2(w * 0.5 - 5, 5)), Color("#ff3d3d") if lit else Color("#3d7fff"))   # light bar
			draw_rect(Rect2(p + Vector2(w * 0.5, h * 0.2), Vector2(w * 0.5 - 5, 5)), Color("#3d7fff") if lit else Color("#ff3d3d"))
			draw_rect(Rect2(p + Vector2(w * 0.4, h * 0.42), Vector2(w * 0.2, h * 0.3)), trim)     # red cross
			draw_rect(Rect2(p + Vector2(w * 0.25, h * 0.52), Vector2(w * 0.5, h * 0.1)), trim)
			draw_rect(Rect2(p + Vector2(0, h * 0.86), Vector2(w, 4)), trim)
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 5)), lamp)
		"rally":
			# Rally hatch: roof scoop, mud flaps, light pod, racing number.
			for wy in [0.14, 0.7]:
				for wx in [-6.0, w - 2.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.18)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(w * 0.15, 0), Vector2(w * 0.7, 6)), Color("#1b1b2b"))      # light pod
			for k in 4:
				draw_circle(p + Vector2(w * (0.24 + k * 0.17), 3), 3, lamp)
			draw_rect(Rect2(p + Vector2(6, h * 0.2), Vector2(w - 12, h * 0.16)), glass)
			draw_circle(p + Vector2(w * 0.5, h * 0.56), w * 0.2, trim)                            # number roundel
			draw_rect(Rect2(p + Vector2(w * 0.47, h * 0.5), Vector2(w * 0.06, h * 0.12)), Color("#1b1b2b"))
			draw_rect(Rect2(p + Vector2(w * 0.38, h * 0.36), Vector2(w * 0.24, h * 0.06)), Color("#1b1b2b"))   # roof scoop
			draw_rect(Rect2(p + Vector2(6, h * 0.82), Vector2(w - 12, h * 0.1)), glass)
			draw_rect(Rect2(p + Vector2(-4, h * 0.9), Vector2(6, h * 0.1)), trim)                 # mud flaps
			draw_rect(Rect2(p + Vector2(w - 2, h * 0.9), Vector2(6, h * 0.1)), trim)
		"tanker":
			# Fuel tanker: cab and a long round tank with hatches and a hazard band.
			for wy in [0.06, 0.6, 0.72, 0.84]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.09)), tyre)
			draw_rect(Rect2(p + Vector2(3, 0), Vector2(w - 6, h * 0.18)), trim)                   # cab
			draw_rect(Rect2(p + Vector2(7, h * 0.03), Vector2(w - 14, h * 0.07)), glass)
			draw_rect(Rect2(p + Vector2(0, h * 0.2), Vector2(w, h * 0.8)), col)                   # tank
			draw_rect(Rect2(p + Vector2(w * 0.3, h * 0.2), Vector2(w * 0.4, h * 0.8)), col.lightened(0.2))   # highlight
			for k in 3:
				draw_circle(p + Vector2(w * 0.5, h * (0.34 + k * 0.22)), w * 0.1, col.darkened(0.25))   # hatches
			draw_rect(Rect2(p + Vector2(0, h * 0.56), Vector2(w, 5)), trim)                       # hazard band
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(10, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 14, 0), Vector2(10, 5)), lamp)
		"fire":
			# Fire engine: cab with a light bar, ladder along the roof, hose reel.
			for wy in [0.1, 0.64, 0.8]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.1)), tyre)
			draw_rect(r, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.04), Vector2(w - 12, h * 0.1)), glass)
			var flash := fmod(_t * 5.0, 2.0) < 1.0
			draw_rect(Rect2(p + Vector2(6, h * 0.16), Vector2(w - 12, 4)), lamp if flash else Color("#3d7fff"))
			draw_line(p + Vector2(w * 0.3, h * 0.24), p + Vector2(w * 0.3, h * 0.96), trim, 3)    # ladder rails
			draw_line(p + Vector2(w * 0.7, h * 0.24), p + Vector2(w * 0.7, h * 0.96), trim, 3)
			for k in 8:
				draw_line(p + Vector2(w * 0.3, h * (0.28 + k * 0.09)), p + Vector2(w * 0.7, h * (0.28 + k * 0.09)), trim, 2)   # rungs
			draw_circle(p + Vector2(w * 0.12, h * 0.6), w * 0.08, Color("#c9d1e6"))               # hose reel
			draw_rect(Rect2(p + Vector2(4, 0), Vector2(12, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, 0), Vector2(12, 5)), lamp)
		"ev":
			# Smooth electric car: no grille, full glass roof, light strip front and back.
			for wy in [0.14, 0.72]:
				for wx in [-5.0, w - 3.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.16)), tyre)
			draw_rect(Rect2(p + Vector2(0, h * 0.04), Vector2(w, h * 0.92)), col)
			draw_circle(p + Vector2(w * 0.5, h * 0.08), w * 0.5, col)
			draw_rect(Rect2(p + Vector2(6, h * 0.26), Vector2(w - 12, h * 0.56)), glass)          # glass roof
			draw_line(p + Vector2(w * 0.5, h * 0.3), p + Vector2(w * 0.5, h * 0.78), col.lightened(0.3), 2)
			draw_rect(Rect2(p + Vector2(w * 0.1, h * 0.03), Vector2(w * 0.8, 3)), trim)           # light strip
			draw_rect(Rect2(p + Vector2(w * 0.1, h * 0.92), Vector2(w * 0.8, 3)), Color("#ff3d3d"))
			draw_circle(p + Vector2(w * 0.5, h * 0.16), 4, trim)                                  # charge badge
		"monster":
			# Monster truck: oversized tyres stick out, lifted body, roll bar.
			for wy in [0.04, 0.64]:
				for wx in [-w * 0.22, w * 0.84]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(w * 0.38, h * 0.32)), tyre)
					draw_rect(Rect2(p + Vector2(wx + w * 0.12, h * wy + h * 0.1), Vector2(w * 0.14, h * 0.12)), hub)
			draw_rect(Rect2(p + Vector2(w * 0.1, h * 0.06), Vector2(w * 0.8, h * 0.88)), col)
			draw_rect(Rect2(p + Vector2(w * 0.18, h * 0.22), Vector2(w * 0.64, h * 0.14)), glass)
			draw_rect(Rect2(p + Vector2(w * 0.18, h * 0.42), Vector2(w * 0.64, h * 0.46)), col.darkened(0.25))   # bed
			draw_line(p + Vector2(w * 0.14, h * 0.4), p + Vector2(w * 0.86, h * 0.4), trim, 4)    # roll bar
			for k in 3:
				draw_colored_polygon(PackedVector2Array([p + Vector2(w * (0.25 + k * 0.2), h * 0.5), p + Vector2(w * (0.35 + k * 0.2), h * 0.5),
					p + Vector2(w * (0.3 + k * 0.2), h * 0.8)]), trim)                            # flame decals
			draw_circle(p + Vector2(w * 0.22, h * 0.08), 4, lamp)
			draw_circle(p + Vector2(w * 0.78, h * 0.08), 4, lamp)
		"sportbike":
			# Sport bike: tucked rider, fairing point, twin exhaust.
			draw_rect(Rect2(p + Vector2(w * 0.5 - 4, 0), Vector2(8, h * 0.24)), tyre)
			draw_rect(Rect2(p + Vector2(w * 0.5 - 6, h * 0.72), Vector2(12, h * 0.28)), tyre)
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.5, h * 0.06), p + Vector2(w * 0.95, h * 0.4),
				p + Vector2(w * 0.8, h * 0.8), p + Vector2(w * 0.2, h * 0.8), p + Vector2(w * 0.05, h * 0.4)]), col)   # fairing
			draw_line(p + Vector2(-w * 0.2, h * 0.26), p + Vector2(w * 1.2, h * 0.26), Color("#c9d1e6"), 3)
			draw_circle(p + Vector2(w * 0.5, h * 0.52), w * 0.4, trim)                            # tucked rider
			draw_circle(p + Vector2(w * 0.5, h * 0.4), w * 0.3, col.lightened(0.2))               # helmet
			for sx in [0.3, 0.7]:
				draw_rect(Rect2(p + Vector2(w * sx - 2, h * 0.86), Vector2(4, h * 0.12)), Color("#c9d1e6"))   # exhausts
			draw_circle(p + Vector2(w * 0.5, h * 0.05), 4, lamp)
		"gt":
			# Grand tourer: long bonnet with vents, set-back cabin, ducktail.
			for wy in [0.14, 0.72]:
				for wx in [-6.0, w - 2.0]:
					draw_rect(Rect2(p + Vector2(wx, h * wy), Vector2(8, h * 0.17)), tyre)
			draw_rect(Rect2(p + Vector2(0, h * 0.04), Vector2(w, h * 0.92)), col)
			draw_circle(p + Vector2(w * 0.25, h * 0.08), w * 0.25, col)
			draw_circle(p + Vector2(w * 0.75, h * 0.08), w * 0.25, col)
			for k in 3:
				draw_line(p + Vector2(w * 0.3, h * (0.12 + k * 0.06)), p + Vector2(w * 0.7, h * (0.12 + k * 0.06)), col.darkened(0.3), 2)   # vents
			draw_rect(Rect2(p + Vector2(6, h * 0.38), Vector2(w - 12, h * 0.1)), glass)
			draw_rect(Rect2(p + Vector2(7, h * 0.5), Vector2(w - 14, h * 0.26)), trim)            # cabin roof
			draw_rect(Rect2(p + Vector2(6, h * 0.78), Vector2(w - 12, h * 0.08)), glass)
			draw_rect(Rect2(p + Vector2(2, h * 0.92), Vector2(w - 4, h * 0.08)), col.darkened(0.2))   # ducktail
			draw_rect(Rect2(p + Vector2(4, h * 0.02), Vector2(12, 5)), lamp)
			draw_rect(Rect2(p + Vector2(w - 16, h * 0.02), Vector2(12, 5)), lamp)
		"dragster":
			# Dragster: needle nose, skinny front wheels, huge rear slicks, tall wing.
			for wx in [-2.0, w - 6.0]:
				draw_rect(Rect2(p + Vector2(wx, h * 0.04), Vector2(8, h * 0.1)), tyre)
			for wx in [-w * 0.28, w * 0.86]:
				draw_rect(Rect2(p + Vector2(wx, h * 0.62), Vector2(w * 0.42, h * 0.28)), tyre)
			draw_colored_polygon(PackedVector2Array([p + Vector2(w * 0.5, 0), p + Vector2(w * 0.62, h * 0.5),
				p + Vector2(w * 0.8, h * 0.9), p + Vector2(w * 0.2, h * 0.9), p + Vector2(w * 0.38, h * 0.5)]), col)
			draw_circle(p + Vector2(w * 0.5, h * 0.62), w * 0.16, Color("#1b1b2b"))               # cockpit
			draw_circle(p + Vector2(w * 0.5, h * 0.62), w * 0.1, trim)
			draw_rect(Rect2(p + Vector2(w * 0.42, h * 0.4), Vector2(w * 0.16, h * 0.12)), Color("#c9d1e6"))   # blower
			draw_rect(Rect2(p + Vector2(-w * 0.3, h * 0.92), Vector2(w * 1.6, h * 0.08)), trim)   # tall rear wing
	if not shape in ["cruiser", "scooter", "sidecar", "sportbike", "kart"] and str(_paint.get("pattern", "")) == "flames":
		var fl := Color(_paint.colors[1])
		for k in 2:
			var bx := p.x + w * (0.25 + k * 0.4)
			draw_colored_polygon(PackedVector2Array([Vector2(bx, p.y + h * 0.05), Vector2(bx + w * 0.12, p.y + h * 0.3), Vector2(bx - w * 0.05, p.y + h * 0.22)]), fl)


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
