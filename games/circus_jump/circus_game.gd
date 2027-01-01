extends BaseGame
## Circus Jump. One side-view performer engine (auto-run, variable-height
## jump, duck, surface landing) drives five acts generated per level:
##   0 Trampoline · 1 Tightrope · 2 Hoops · 3 Moving platforms · 4 Dodge
## Level n = act (n-1) % 5 in round (n-1) / 5, so difficulty climbs every 5 levels.
## Each level also hides 3 golden tickets off the main path (see circus_tickets.gd).
## v1.3: mode "editor" hosts the show editor (circus_editor.gd) and mode
## "custom" plays a show built there (act CUSTOM_ACT, see circus_custom.gd).
## One-touch mode (Settings "circus_one_touch", off by default, toggled on the
## hub): every act plays with a single tap anywhere. Tap to jump (a hop on the
## tightrope), tap again while rising to jump higher, tap in the air (or at
## the edge of a trampoline) to ready a super bounce. Balance and ducking
## under pies are automatic. See _on_touch_one().
## Ghost races (mode "ghost", see circus_race.gd): a campaign level on
## fixed-step physics with a fixed seed and world height. Input is applied
## only at tick starts from an event log (recorded live, or replayed by a
## hidden copy of this script with `sim` on), and the rival's replayed track is
## drawn as a translucent performer with the live lead / lag.
## Circus Camp (mode "camp", see circus_camp.gd): structures bought with coins
## give small, capped perks in Continue and Grand show runs.

const Tickets := preload("res://games/circus_jump/circus_tickets.gd")
const Custom := preload("res://games/circus_jump/circus_custom.gd")
const EDITOR := preload("res://games/circus_jump/circus_editor.gd")
const Race := preload("res://games/circus_jump/circus_race.gd")
const Camp := preload("res://games/circus_jump/circus_camp.gd")
## Hub modes that open a screen instead of a run.
const HOSTED := {
	"editor": "res://games/circus_jump/circus_editor.gd",
	"camp": "res://games/circus_jump/circus_camp_screen.gd",
	"race": "res://games/circus_jump/circus_race_screen.gd",
}
const CUSTOM_ACT := 5

const ACTS := ["Trampoline", "Tightrope", "Hoops", "Moving platforms", "Dodge"]
const ENVS := [
	{"name": "Big top", "a": "#c23b3b", "b": "#f3e3c6", "floor": "#8a5a3a"},
	{"name": "Night circus", "a": "#2d2a6b", "b": "#4a3f8f", "floor": "#3a2f5a"},
	{"name": "Carnival", "a": "#2f8fb0", "b": "#f3e3c6", "floor": "#5a8a3a"},
	{"name": "Ice circus", "a": "#7fb8d8", "b": "#eaf6ff", "floor": "#9ac6dd"},
]
const GRAVITY := 2200.0
const HOLD_GRAVITY := 1150.0
const JUMP_V := -760.0
const HOP_V := -700.0   # clears a bobbing bird with margin (verified by the autopilot test)
const TRAMP_V := -640.0
const SUPER_V := -1020.0
const H_STAND := 84.0
const H_DUCK := 44.0
const W_BODY := 44.0
const LIVES := 3
## In-level power-ups: {name, icon, color, secs (0 = until used)}.
const POWERUPS := {
	"spring": {"name": "Spring shoes", "icon": "up", "color": "#5ee38a", "secs": 9.0},
	"net": {"name": "Safety net", "icon": "heart", "color": "#3ad1c8", "secs": 0.0},
	"slow": {"name": "Slow time", "icon": "restart", "color": "#7fe7ff", "secs": 6.0},
	"magnet": {"name": "Star magnet", "icon": "coin", "color": "#ffc93c", "secs": 10.0},
}
const SPRING_MULT := 1.15
const SLOW_MULT := 0.6
const PRACTICE_SLOW_MULT := 0.7
## Golden tickets float this high above the surface below them: a tap jump
## (or a plain hop) tops out below them, a held jump reaches them.
const TICKET_RISE := 300.0
const TICKET_SCORE := 150

var act := 0
var round_n := 0
var gy := 900.0                    # ground line (screen y)
var px := 0.0                      # performer world x
var py := 0.0                      # feet y
var vy := 0.0
var run_speed := 300.0
var on_surface := -1
var ducking := 0.0
var balance := 0.0
var wind := 0.0
var lives := LIVES
var stars_got := 0
var act_time := 0.0
var total_time := 0.0
var acts_done := 0
var dodge_left := 0.0
var finish_x := 2000.0
var surfaces: Array[Dictionary] = []   # {x0, x1, y, kind, base_y, base_x, amp, axis, speed, phase}
var hazards: Array[Dictionary] = []
var stars: Array[Vector2] = []
var cam_x := 0.0
var _tap_t := -10.0
var _touch_x := 360.0
var _t := 0.0
var _run_anim := 0.0
var _look: Dictionary = {}
var _trim := Color.WHITE
var _failing := false
var _spawn_t := 0.0
var _tramp_flight := false        # trampoline arcs ignore hold-gravity so landings stay exact
var max_lives := LIVES
var powerups: Array[Dictionary] = []   # {pos: Vector2, kind: String}
var spring_left := 0.0
var slow_left := 0.0
var magnet_left := 0.0
var net := false
var practice := false
var practice_slow := false
var checkpoint_x := -1.0
var run_stars := 0
var run_acts := 0
var run_perfect := 0
var run_powerups := 0
var _hz := 1.0                     # hazard speed factor (difficulty)
var _btns: Dictionary = {}
var tickets: Array[Dictionary] = []    # {pos: Vector2, idx: int, got: bool}
var run_tickets := 0
var editing := false                   # mode "editor": this node only hosts the show editor
var _editor: Control
var custom_layout: Dictionary = {}     # mode "custom": the show being played
var custom_plan: Array = []            # autopilot plan for custom_layout (set by tests / Check)
var custom_stars := 0
var bounces := 0                       # trampoline bounces this attempt
var one_touch := false                 # Settings "circus_one_touch" (read at the start of a run)
var _boost := false                    # one-touch: this jump's rise uses hold gravity
var _super_armed := false              # one-touch: the next trampoline landing is a super bounce
# Ghost races
var race := false                      # mode "ghost": fixed-step, input-log run
var sim := false                       # hidden replay copy: no HUD, effects, sound or stats
var race_tick := 0                     # fixed steps played
var race_finished := false             # reached the finish flag (not out of lives)
var rec: Array = []                    # this run's events [[tick, code], ...]
var ghost: Dictionary = {}             # the rival: decoded code + "replay" track (or {})
var race_code := ""                    # this run's share code (set when it ends)
var race_result := ""                  # "win" | "draw" | "lose" | "" (no rival)
var _replay_events: Array = []         # sim: events to play
var _replay_i := 0
var _queue: Array = []                 # live input waiting for the next tick
var _rhold := false                    # the finger is down (as the event log sees it)
var _rside := 1                        # 0 = left half, 1 = right half
var _live_x := 360.0
var _acc := 0.0
var _timers: Array = []                # race: [due tick, Callable] in place of tweens
var _dt := 0.0                         # this step's delta before slow motion
var _yoff := 0.0                       # race: world drawn this far down (fixed world floor)
var camp_perks: Dictionary = {}        # Circus Camp perks for this run ({} if none apply)


# --- show editor host --------------------------------------------------------

## The hub's "Show editor" mode starts this scene with mode "editor"; it then
## shows the editor screen instead of a run.
## The Circus camp and Ghost race modes host their screens the same way.
func _ready() -> void:
	var m := str(Router.params.get("mode", ""))
	if HOSTED.has(m):
		editing = true
		game_id = str(Router.params.get("game_id", "circus_jump"))
		game = Games.get_game(game_id)
		mode = m
		var layer := CanvasLayer.new()
		add_child(layer)
		_editor = load(HOSTED[m]).new()
		layer.add_child(_editor)
		return
	super._ready()


func handle_back() -> bool:
	if editing:
		return _editor.handle_back()
	return super.handle_back()


func act_name() -> String:
	return "Custom show" if act == CUSTOM_ACT else str(ACTS[act])


func on_rope() -> bool:
	return on_surface != -1 and surfaces[on_surface].kind == "rope"


## Time base for moving pieces: custom shows use the attempt clock so the
## editor's autopilot sees exactly the same platforms and birds.
func _clock() -> float:
	return act_time if act == CUSTOM_ACT else _t


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_look = equipped("performer")
	_trim = Color(equipped("costume").get("colors", ["#ffffff"])[0])
	input.touch_down.connect(_on_touch)
	input.dragged.connect(_on_drag)
	input.swiped.connect(_on_swipe)
	one_touch = bool(Settings.get_value("circus_one_touch"))
	practice = mode == "practice"
	_hz = diff(0.85, 1.0, 1.15)
	camp_perks = Camp.perks() if Camp.applies(mode) else {}
	if mode == "ghost":
		race = true
		record_score = false     # races have their own result; no high-score table
		level = clampi(level, 1, Race.LEVELS)
		seed_value = Race.seed_for(level)
		rng.seed = seed_value
		difficulty = "normal"
		_hz = 1.0
		var code := str(Router.params.get("ghost", ""))
		if code != "":
			var d := Race.verify(code)
			if d.ok:
				ghost = d
	if mode == "custom":
		record_score = false     # custom shows are practice: no scores, stars or unlocks
		custom_layout = Custom.decode(str(Router.params.get("code", "")))
		if Custom.piece_count(custom_layout) == 0:
			custom_layout = Custom.decode(Custom.encode(_fallback_show()))
	if practice:
		for spec in [["prev", "left", "left"], ["next", "right", "right"], ["slow", "pause", "center"]]:
			var b := UIKit.icon_button(spec[1], _practice_button.bind(spec[0]), "IconButton", 96)
			b.name = "Practice_" + spec[0]
			b.custom_minimum_size = Vector2(96, 96)
			hud.place_control(b, spec[2], Vector2(28, 28))
			_btns[spec[0]] = b
	_layout()


func _layout() -> void:
	var safe := Router.safe_margins()
	gy = view_size.y * 0.7 - safe.w * 0.5
	if race:
		# Every device simulates on the same floor line; the world is drawn
		# shifted so it still sits where this screen expects it.
		_yoff = 0.0 if sim else gy - Race.SIM_GY
		gy = Race.SIM_GY
		position.y = _yoff


func _on_resize() -> void:
	_layout()


func _game_reset() -> void:
	max_lives = diff(5, LIVES, 2) + int(camp_perks.get("lives", 0))
	lives = max_lives
	acts_done = 0
	total_time = 0.0
	run_stars = 0
	run_acts = 0
	run_perfect = 0
	run_powerups = 0
	run_tickets = 0
	spring_left = 0.0
	slow_left = 0.0
	magnet_left = 0.0
	net = bool(camp_perks.get("net", false)) and mode == "time"
	if mode == "practice":
		level = clampi(level if level > 0 else Progression.unlocked(game_id), 1, Progression.unlocked(game_id))
		act = (level - 1) % 5
		round_n = (level - 1) / 5
	elif mode == "levels":
		act = (level - 1) % 5
		round_n = (level - 1) / 5
	elif mode == "time":
		act = 0
		round_n = 1
	elif mode == "test":
		act = clampi(int(Router.params.get("act", 0)), 0, 4)
		round_n = 0
	elif mode == "custom":
		act = CUSTOM_ACT
		round_n = 0
	elif mode == "ghost":
		act = (level - 1) % 5
		round_n = (level - 1) / 5
	else:
		act = int(seed_value % 5)
		round_n = 2 + int(seed_value % 4)
	_build_act()


## Sets this node up as a hidden replay of a race run (see Race.replay): no
## scene tree, HUD, input or effects; race_step() plays one tick.
func setup_sim(lv: int, ot: bool, events: Array) -> void:
	sim = true
	race = true
	game_id = Race.GAME
	game = Games.get_game(game_id)
	mode = "ghost"
	level = clampi(lv, 1, Race.LEVELS)
	difficulty = "normal"
	record_score = false
	seed_value = Race.seed_for(level)
	rng.seed = seed_value
	one_touch = ot
	_hz = diff(0.85, 1.0, 1.15)
	view_size = Vector2(Race.SIM_W, 1280.0)
	_replay_events = events
	_replay_i = 0
	_layout()
	_game_reset()
	state = State.PLAYING


func env() -> Dictionary:
	return ENVS[round_n % ENVS.size()]


func _game_start() -> void:
	if race:
		_banner(("RACE · " if not ghost.is_empty() else "RECORDING · ") + act_name().to_upper(), Tokens.ACCENT)
		return
	_banner(act_name().to_upper(), Tokens.ACCENT)


## A tiny built-in show, used if a custom run is started without a valid code.
func _fallback_show() -> Dictionary:
	var lay := Custom.blank()
	for c in 8:
		Custom.paint(lay, c, Custom.ROWS - 1, "=")
	Custom.paint(lay, 4, Custom.ROWS - 1, "*")
	return lay


# --- act generation ----------------------------------------------------------

func _build_act() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = (level * 7919 + act * 131 + round_n * 17 + (seed_value if mode == "daily" else 0))
	var d := clampf(round_n / 7.0, 0.0, 1.0)
	surfaces.clear()
	hazards.clear()
	stars.clear()
	px = 120.0
	vy = 0.0
	ducking = 0.0
	balance = 0.0
	wind = 0.0
	_boost = false
	_super_armed = false
	_tap_t = -10.0     # act_time restarts: an old tap must not count as a super-bounce tap
	act_time = 0.0
	stars_got = 0
	_failing = false
	powerups.clear()
	bounces = 0
	set_meta("dodge_power", false)
	run_speed = (300.0 + round_n * 14.0) * diff(0.9, 1.0, 1.12)
	var hop_mids: Array = []          # power-up spots on normal trampoline arcs
	var ticket_spots: Array = []      # candidate golden-ticket spots, all off the main path
	var x := 0.0
	match act:
		0:   # Trampoline: every bounce covers a fixed distance, so trampolines are
			# placed exactly where a normal (or, over wide gaps, a super) bounce lands.
			var d_n := run_speed * 2.0 * absf(TRAMP_V) / GRAVITY
			var d_s := run_speed * 2.0 * absf(SUPER_V) / GRAVITY
			var half_w := 100.0
			surfaces.append(_surf(0, 520, gy, "ground"))
			surfaces.append(_surf(520, 520 + half_w * 2.0, gy, "tramp"))
			var land_x := 520.0 + W_BODY * 0.3
			var n := 7 + round_n
			for i in n:
				var wide := i % 2 == 1 or r.randf() < 0.15 + 0.3 * d
				var hop := d_s if wide else d_n
				var c := land_x + hop
				surfaces.append(_surf(c - half_w, c + half_w, gy, "tramp"))
				if wide and stars.size() < 3:
					var apex := SUPER_V * SUPER_V / (2.0 * GRAVITY)
					stars.append(Vector2(land_x + hop * 0.5, gy - apex - 30))
				elif not wide:
					hop_mids.append(Vector2(land_x + hop * 0.5, gy - TRAMP_V * TRAMP_V / (2.0 * GRAVITY) - 40.0))
				land_x = c
			var end_x := land_x + d_n - half_w
			surfaces.append(_surf(end_x, end_x + 900, gy, "ground"))
			finish_x = end_x + 400
			# Tickets: a held jump on the starting floor, the top of a super
			# bounce off the last trampoline (a normal bounce lands safely but
			# tops out lower), and a held jump on the floor before the flag.
			var super_apex := SUPER_V * SUPER_V / (2.0 * GRAVITY)
			ticket_spots.append(Vector2(120.0 + run_speed * 0.75, gy - TICKET_RISE))
			ticket_spots.append(Vector2(land_x + d_s * 0.5, gy - super_apex - 45.0))
			ticket_spots.append(Vector2(land_x + d_n + run_speed * 0.75, gy - TICKET_RISE))
		1:   # Tightrope over a drop; birds need a hop
			var rope_y := gy - 150.0
			surfaces.append(_surf(0, 300, rope_y, "ground"))      # start platform at rope height
			var length := 2400.0 + round_n * 250.0
			surfaces.append(_surf(300, 300 + length, rope_y, "rope"))
			var bx := 900.0
			var bird_xs: Array = []
			while bx < 300 + length - 300:
				hazards.append({"kind": "bird", "x": bx, "y": rope_y - 26.0, "vx": (-80.0 - 30 * d) * _hz, "phase": r.randf() * TAU})
				bird_xs.append(bx)
				hop_mids.append(Vector2(bx - 300.0, rope_y - 45.0))
				if stars.size() < 3 and r.randf() < 0.5:
					stars.append(Vector2(bx - 160, rope_y - 170))
				bx += r.randf_range(520, 760) - d * 140
			surfaces.append(_surf(300 + length, 300 + length + 700, rope_y, "ground"))
			finish_x = 300 + length + 260
			# Tickets: above the gaps between birds (where the gap will be when
			# you get there), reached by holding a hop. Not above a star.
			var bvx := (-80.0 - 30 * d) * _hz
			ticket_spots.append(Vector2(120.0 + run_speed * 0.7, rope_y - TICKET_RISE + 30.0))
			for i in range(bird_xs.size() - 1):
				var tx := _meet_x((bird_xs[i] + bird_xs[i + 1]) * 0.5, bvx)
				if stars.all(func(st): return absf(st.x - tx) > 140.0):
					ticket_spots.append(Vector2(tx, rope_y - TICKET_RISE + 30.0))
			if not bird_xs.is_empty():
				ticket_spots.append(Vector2(_meet_x(bird_xs.back() + 260.0, bvx), rope_y - TICKET_RISE + 30.0))
		2:   # Hoops (and pots on the floor in later rounds)
			surfaces.append(_surf(0, 99999, gy, "ground"))
			x = 700.0
			var hoop_xs: Array = []
			for i in 8 + round_n:
				var rad := lerpf(100.0, 86.0, d)
				var hy := gy - rad - r.randf_range(70.0, 90.0)   # a tap-jump arc threads the centre
				hazards.append({"kind": "hoop", "x": x, "y": hy, "r": rad, "vx": (-40.0 - 50.0 * d) * _hz})
				hoop_xs.append(x)
				if stars.size() < 3 and i % 3 == 1:
					stars.append(Vector2(x, hy))
				elif i % 3 == 2:
					hop_mids.append(Vector2(x, hy))
				if round_n >= 1 and r.randf() < 0.5:
					hazards.append({"kind": "pot", "x": x + r.randf_range(240, 300), "y": gy, "w": 46.0, "h": 44.0, "vx": 0.0})
				x += r.randf_range(520, 680) - d * 100
			finish_x = x + 200
			# Tickets: high above the floor halfway between two hoops (where the
			# hoops will be when you arrive). A held jump reaches them.
			for i in range(hoop_xs.size() - 1):
				ticket_spots.append(Vector2(_meet_x((hoop_xs[i] + hoop_xs[i + 1]) * 0.5, (-40.0 - 50.0 * d) * _hz), gy - TICKET_RISE))
		3:   # Moving platforms over a pit
			surfaces.append(_surf(0, 420, gy, "ground"))
			x = 420.0
			for i in 7 + round_n:
				x += r.randf_range(120, 190) + d * 40
				var w := r.randf_range(170, 230) - d * 50
				var s := _surf(x, x + w, gy - r.randf_range(0, 120), "platform")
				s.axis = 1 if r.randf() < 0.5 else 0
				s.amp = r.randf_range(40, 90) if s.axis == 1 else r.randf_range(30, 60)
				s.speed = r.randf_range(1.2, 2.0) + d
				s.phase = r.randf() * TAU
				surfaces.append(s)
				if stars.size() < 3 and r.randf() < 0.45:
					stars.append(Vector2(x + w * 0.5, s.y - 200))
				else:
					hop_mids.append(Vector2(x + w * 0.5, s.base_y - 45.0))
					ticket_spots.append(Vector2(x + w * 0.5, s.base_y - TICKET_RISE + 20.0))   # held jump from this platform
				x += w
			x += 160
			surfaces.append(_surf(x, x + 700, gy, "ground"))
			finish_x = x + 260
		CUSTOM_ACT:   # A show from the editor: the same world the autopilot checked.
			var w := Custom.world(custom_layout, gy)
			surfaces.assign(w.surfaces)
			hazards.assign(w.hazards)
			stars.assign(w.stars)
			custom_stars = stars.size()
			finish_x = w.finish_x
			px = w.start_x
			run_speed = Custom.RUN_SPEED
		4:   # Dodge: stand your ground
			surfaces.append(_surf(-500, 99999, gy, "ground"))
			px = _vw() * 0.3
			run_speed = 0.0
			dodge_left = 18.0 + round_n * 3.0
			_spawn_t = 1.2
			finish_x = 1e9
			# Tickets drift in high over the pies; jump with a long hold to catch one.
			for k in 4:
				var arrive := 3.5 + k * 3.6 + r.randf() * 1.2
				ticket_spots.append(Vector2(px + 240.0 * arrive, gy - TICKET_RISE + 10.0))
	while stars.size() < 3 and act != 4 and act != CUSTOM_ACT:
		stars.append(Vector2(r.randf_range(600, finish_x - 300), gy - 300))
	_place_powerups(r.seed, hop_mids)
	_place_tickets(r.seed, ticket_spots)
	checkpoint_x = px
	py = surfaces[0].y
	on_surface = 0
	cam_x = 0.0
	_update_info()
	queue_redraw()


## Power-ups sit on the path the performer already takes (trampoline arcs,
## the rope, hoop centres, platform tops), chosen from a seed derived from the
## level so every device gets the same ones. The level layout itself is untouched.
func _place_powerups(level_seed: int, spots: Array) -> void:
	if act == 4 or spots.is_empty():
		return
	if mode == "test" and not Router.params.get("powerups", false):
		return
	var pr := RandomNumberGenerator.new()
	pr.seed = level_seed * 31 + 977
	var kinds := ["net", "slow", "magnet"]
	if act in [1, 3]:
		kinds.append("spring")
	var n := mini(1 if round_n == 0 else 2, spots.size())
	var pool := spots.duplicate()
	for k in n:
		var i := pr.randi() % pool.size()
		powerups.append({"pos": pool[i], "kind": kinds[pr.randi() % kinds.size()]})
		pool.remove_at(i)


## World x where the performer (starting at x = 120, running at run_speed)
## meets a point that starts at x0 and drifts at vx (a hoop or bird gap).
func _meet_x(x0: float, vx: float) -> float:
	return 120.0 + run_speed * maxf(0.0, (x0 - 120.0) / maxf(1.0, run_speed - vx))


func tickets_enabled() -> bool:
	return mode == "levels" or (mode == "test" and bool(Router.params.get("tickets", false)))


## Golden tickets: 3 of the act's off-path spots, chosen from a seed derived
## from the level, so every device gets the same ones. Index 0..2 runs left to
## right. Tickets already found on an earlier attempt show as faint outlines.
func _place_tickets(level_seed: int, spots: Array) -> void:
	tickets.clear()
	if not tickets_enabled():
		return
	var pool := spots.filter(func(sp): return stars.all(func(st): return st.distance_to(sp) > 90.0) \
		and powerups.all(func(pu): return pu.pos.distance_to(sp) > 90.0))
	if pool.size() < Tickets.PER_LEVEL:
		pool = spots.duplicate()
	var k := 1
	while pool.size() < Tickets.PER_LEVEL:      # never expected; keeps 3 per level regardless
		pool.append(Vector2(minf(finish_x - 300.0, 600.0 + 400.0 * k), gy - TICKET_RISE))
		k += 1
	var tr := RandomNumberGenerator.new()
	tr.seed = level_seed * 53 + 4421
	var picked: Array = []
	for i in Tickets.PER_LEVEL:
		var j := tr.randi() % pool.size()
		picked.append(pool[j])
		pool.remove_at(j)
	picked.sort_custom(func(a, b): return a.x < b.x)
	for i in picked.size():
		tickets.append({"pos": picked[i], "idx": i, "got": mode == "levels" and Tickets.has(level, i)})


func _surf(x0: float, x1: float, y: float, kind: String) -> Dictionary:
	return {"x0": x0, "x1": x1, "y": y, "kind": kind, "base_y": y, "base_x": x0, "amp": 0.0, "axis": 0, "speed": 0.0, "phase": 0.0}


# --- input -------------------------------------------------------------------

func _on_touch(p: Vector2) -> void:
	_live_x = p.x
	if race:
		# Races only act on input at a tick start (see race_step), so the log replays exactly.
		if is_playing() and not sim:
			_queue.append(Race.TAP_L if p.x < view_size.x * 0.5 else Race.TAP_R)
		return
	_touch_x = p.x
	_tap_action()


func _on_drag(p: Vector2, _rel := Vector2.ZERO) -> void:
	_live_x = p.x
	if not race:
		_touch_x = p.x


func _tap_action() -> void:
	if one_touch:
		_on_touch_one()
		return
	if not is_playing() or act == 1 or (act == CUSTOM_ACT and on_rope()):
		return
	_tap_t = act_time
	jump(JUMP_V)


## One-touch: the same tap does whatever the moment needs.
##   on a surface      -> jump (hop on the tightrope); at the edge of a
##                        trampoline it readies a super bounce instead
##   rising off a jump -> jump higher (hold gravity for the rest of the rise)
##   otherwise in air  -> ready a super bounce for the next trampoline landing
func _on_touch_one() -> void:
	if not is_playing():
		return
	_tap_t = act_time
	if on_surface != -1:
		if tramp_ahead():
			_super_armed = true
		elif act == 1 or on_rope():
			jump(HOP_V)
			_tramp_flight = false
		else:
			jump(JUMP_V)
	elif vy < 0.0 and not _tramp_flight and not _boost:
		_boost = true
	else:
		_super_armed = true


## True near the end of the surface you're on when a trampoline follows
## straight on (walking off it bounces at once), where a one-touch tap readies
## a super bounce rather than jumping.
func tramp_ahead() -> bool:
	if on_surface == -1:
		return false
	var s: Dictionary = surfaces[on_surface]
	if s.kind == "tramp" or px < float(s.x1) - 110.0:
		return false
	for t in surfaces:
		if t.kind == "tramp" and absf(float(t.y) - float(s.y)) < 2.0 and float(t.x0) >= float(s.x1) - 5.0 and float(t.x0) <= float(s.x1) + W_BODY * 0.6:
			return true
	return false


## Hold-for-higher: the finger in normal mode, the second tap in one-touch.
func held() -> bool:
	return _boost if one_touch else _holding()


## The finger is down: live input, or (races) the event log's view of it.
func _holding() -> bool:
	return _rhold if race else input.holding


## Width the dodge act spawns from: the screen, or a fixed width in races.
func _vw() -> float:
	return Race.SIM_W if race else view_size.x


func _on_swipe(d: Vector2i) -> void:
	if race:
		if is_playing() and not sim and not one_touch and (d == Vector2i.DOWN or d == Vector2i.UP):
			_queue.append(Race.SWIPE_DOWN if d == Vector2i.DOWN else Race.SWIPE_UP)
		return
	_swipe_action(d)


func _swipe_action(d: Vector2i) -> void:
	if not is_playing() or one_touch:
		return
	if d == Vector2i.DOWN:
		ducking = 0.6
		_sfx("whoosh", 0.8, -10.0)
	elif d == Vector2i.UP and (act == 1 or (act == CUSTOM_ACT and on_rope())):
		jump(HOP_V)
		_tramp_flight = false


func jump(v: float) -> void:
	if on_surface == -1:
		return
	var s: Dictionary = surfaces[on_surface]
	if s.kind == "tramp":
		return   # trampolines bounce you automatically; tapping times the super bounce
	vy = v * (SPRING_MULT if spring_left > 0.0 else 1.0)
	on_surface = -1
	ducking = 0.0
	_boost = false
	_super_armed = false
	_sfx("bounce", 1.2, -4.0)


# --- ghost races: fixed steps and the input log ---------------------------------

## One fixed step of a race: this tick's input (live, recorded; or replayed),
## due timers, then the physics.
func race_step() -> void:
	if sim:
		while _replay_i < _replay_events.size() and int(_replay_events[_replay_i][0]) <= race_tick:
			_apply_event(int(_replay_events[_replay_i][1]))
			_replay_i += 1
	else:
		_race_input()
	var due: Array = _timers.filter(func(tm): return int(tm[0]) <= race_tick)
	_timers = _timers.filter(func(tm): return int(tm[0]) > race_tick)
	for tm in due:
		if state != State.OVER:
			(tm[1] as Callable).call()
	if state != State.OVER:
		_step(Race.STEP)
	race_tick += 1
	if race_tick >= Race.MAX_TICKS and state != State.OVER:
		end_game({"title": "Time's up"})


## Turns live input since the last tick into logged events.
func _race_input() -> void:
	for code in _queue:
		_log_event(int(code))
	_queue.clear()
	if one_touch:
		return                     # one-touch only ever needs the taps
	if _rhold and not input.holding:
		_log_event(Race.HOLD_OFF)
	elif _rhold:
		var side := 0 if _live_x < view_size.x * 0.5 else 1
		if side != _rside:
			_log_event(Race.SIDE_L if side == 0 else Race.SIDE_R)


func _log_event(code: int) -> void:
	rec.append([race_tick, code])
	_apply_event(code)


func _apply_event(code: int) -> void:
	match code:
		Race.TAP_L, Race.TAP_R:
			_rhold = true
			_rside = code - Race.TAP_L
			_touch_x = _vw() * (0.25 if _rside == 0 else 0.75)
			_tap_action()
		Race.HOLD_OFF:
			_rhold = false
		Race.SIDE_L, Race.SIDE_R:
			_rside = code - Race.SIDE_L
			_touch_x = _vw() * (0.25 if _rside == 0 else 0.75)
		Race.SWIPE_DOWN:
			_swipe_action(Vector2i.DOWN)
		Race.SWIPE_UP:
			_swipe_action(Vector2i.UP)


## Runs `cb` after `secs` of play: on the tick clock in races (replays must
## see it on the same tick), otherwise with a tween.
func _after(secs: float, cb: Callable) -> void:
	if race:
		_timers.append([race_tick + int(round(secs / Race.STEP)), cb])
		return
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(cb)


# --- simulation ----------------------------------------------------------------

func _game_update(delta: float) -> void:
	if race:
		_acc += delta
		var n := 0
		while _acc >= Race.STEP and n < Race.MAX_STEPS_PER_FRAME and is_playing():
			_acc -= Race.STEP
			n += 1
			race_step()
		if n >= Race.MAX_STEPS_PER_FRAME:
			_acc = 0.0           # a long hitch: let the run fall behind real time
		queue_redraw()
		return
	_step(delta)


func _step(delta: float) -> void:
	_dt = delta
	spring_left = maxf(0.0, spring_left - delta)
	slow_left = maxf(0.0, slow_left - delta)
	magnet_left = maxf(0.0, magnet_left - delta)
	if slow_left > 0.0:
		delta *= SLOW_MULT
	if practice and practice_slow:
		delta *= PRACTICE_SLOW_MULT
	_t += delta
	act_time += delta
	total_time += delta
	if _failing:
		return
	ducking = maxf(0.0, ducking - delta)
	_move_surfaces(delta)
	if act == 4:
		_dodge_update(delta)
	px += run_speed * delta
	_run_anim += delta * (run_speed / 40.0 if on_surface != -1 else 0.0)
	# Vertical physics
	if on_surface != -1:
		var s: Dictionary = surfaces[on_surface]
		if px < s.x0 - W_BODY * 0.3 or px > s.x1 + W_BODY * 0.3:
			on_surface = -1         # walked off the edge
		else:
			py = s.y
			vy = 0.0
	if on_surface == -1:
		var g := HOLD_GRAVITY if (held() and vy < 0.0 and not _tramp_flight) else GRAVITY
		var prev := py
		vy += g * delta
		py += vy * delta
		if vy > 0.0:
			for i in surfaces.size():
				var s2: Dictionary = surfaces[i]
				if px >= s2.x0 - W_BODY * 0.3 and px <= s2.x1 + W_BODY * 0.3 and prev <= s2.y + 1.0 and py >= s2.y:
					_land(i)
					break
	if py > gy + 420:
		_fail("Fell!")
		return
	if act == 1 or act == CUSTOM_ACT:
		_balance_update(delta)
	if one_touch:
		_auto_duck()
	_hazards_update(delta)
	if _failing:
		return
	_collect_stars()
	_collect_tickets(delta)
	_collect_powerups(delta)
	if on_surface != -1 and surfaces[on_surface].kind in ["ground", "rope"] and px > checkpoint_x + 500.0:
		checkpoint_x = px
	if px >= finish_x:
		_act_complete()
		return
	cam_x = px - view_size.x * 0.3 if act != 4 else 0.0
	_update_info()
	queue_redraw()


func _move_surfaces(delta: float) -> void:
	for s in surfaces:
		if s.kind != "platform":
			continue
		var w: float = s.x1 - s.x0
		var off: float = sin(_clock() * s.speed + s.phase) * s.amp
		if s.axis == 1:
			s.y = s.base_y + off
		else:
			var nx: float = s.base_x + off
			if on_surface >= 0 and is_same(surfaces[on_surface], s):
				px += nx - s.x0      # carry the performer
			s.x0 = nx
			s.x1 = nx + w


func _land(i: int) -> void:
	var s: Dictionary = surfaces[i]
	py = s.y
	if s.kind == "tramp":
		bounces += 1
		var perfect: bool = (_super_armed if one_touch else _holding()) or act_time - _tap_t < float(diff(0.35, 0.25, 0.18))
		_super_armed = false
		_boost = false
		vy = SUPER_V if perfect else TRAMP_V
		on_surface = -1
		_tramp_flight = true
		_sfx("bounce", 1.6 if perfect else 1.0)
		_burst(_screen(Vector2(px, py)), Tokens.ACCENT if perfect else Color.WHITE, 10 if perfect else 5, 220, 400)
		if perfect:
			run_perfect += 1
			if not practice and not sim:
				Achievements.add_stat(game_id, "perfect")
			_float(_screen(Vector2(px, py - 120)), "SUPER!", Tokens.ACCENT, 30)
			add_score(20)
		return
	on_surface = i
	vy = 0.0
	_tramp_flight = false
	_boost = false
	_super_armed = false
	_burst(_screen(Vector2(px, py)), Color(1, 1, 1, 0.6), 4, 80, 0)


func _balance_update(delta: float) -> void:
	if on_surface == -1 or surfaces[on_surface].kind != "rope":
		balance = move_toward(balance, 0.0, delta * 2.0)
		return
	if fmod(act_time, 1.6) < delta:
		wind = rng.randf_range(-1.0, 1.0) * (0.6 + round_n * 0.12) * diff(0.7, 1.0, 1.3)
	if one_touch:
		# Auto-balance: the performer only sways a little with the wind.
		balance = move_toward(balance, clampf(wind * 0.3, -0.5, 0.5), delta * 1.5)
		return
	var push := 0.0
	if _holding():
		push = -1.6 if _touch_x < _vw() * 0.5 else 1.6
	elif not race:
		push = SwipeInput.tilt() * 1.8     # 0 unless tilt controls are on (never in races)
	balance += (wind * 0.9 + balance * 0.8 + push) * delta
	if absf(balance) >= 1.0:
		_fail("Lost balance!")


## One-touch: duck automatically under high pies while on a surface.
func _auto_duck() -> void:
	if on_surface == -1:
		return
	for h in hazards:
		if h.kind == "pie" and h.x - px > -40.0 and h.x - px < 170.0:
			ducking = maxf(ducking, 0.15)
			return


func _dodge_update(delta: float) -> void:
	dodge_left -= delta
	if dodge_left <= 0.0:
		_act_complete()
		return
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = (rng.randf_range(0.9, 1.5) - round_n * 0.06) * diff(1.25, 1.0, 0.85)
		var high := rng.randf() < 0.45
		hazards.append({"kind": "pie" if high else "ball", "x": _vw() + 60, "y": gy - (96.0 if high else 26.0),
			"vx": -(380.0 + round_n * 30.0 + rng.randf() * 80.0) * _hz, "r": 24.0 if high else 22.0})
		if rng.randf() < 0.2 and stars.size() < 2:
			stars.append(Vector2(_vw() + 100, gy - 210))
		if mode != "test" and dodge_left < 9.0 and not get_meta("dodge_power", false):
			set_meta("dodge_power", true)
			var kinds := ["spring", "net", "slow", "magnet"]
			powerups.append({"pos": Vector2(_vw() + 160, gy - 40), "kind": kinds[int(seed_value + level) % kinds.size()]})


func _body_rect() -> Rect2:
	var h := H_DUCK if ducking > 0.0 else H_STAND
	return Rect2(Vector2(px - W_BODY * 0.5, py - h), Vector2(W_BODY, h))


func _hazards_update(delta: float) -> void:
	var br := _body_rect().grow(-4)
	for i in range(hazards.size() - 1, -1, -1):
		var h: Dictionary = hazards[i]
		h.x += h.vx * delta
		match h.kind:
			"hoop":
				for rim in [Vector2(h.x, h.y - h.r), Vector2(h.x, h.y + h.r)]:
					if _circle_hits(rim, 12.0, br):
						_fail("Hit the hoop!")
						return
				if not h.get("scored", false) and px > h.x:
					h.scored = true
					add_score(50, _screen(Vector2(h.x, h.y)), Tokens.SECONDARY)
					_sfx("coin", 1.2)
			"pot":
				if Rect2(Vector2(h.x - h.w * 0.5, h.y - h.h), Vector2(h.w, h.h)).intersects(br):
					_fail("Tripped on a pot!")
					return
			"bird":
				var by: float = h.y + sin(_clock() * 3.0 + h.phase) * 6.0
				if _circle_hits(Vector2(h.x, by), 22.0, br):
					_fail("Bumped a bird!")
					return
			"ball", "pie":
				if _circle_hits(Vector2(h.x, h.y), h.r, br):
					_fail("Splat!" if h.kind == "pie" else "Bonk!")
					return
				if not h.get("scored", false) and h.x < px - 40:
					h.scored = true
					add_score(25)
		if act == 4 and h.x < -120:
			hazards.remove_at(i)


func _circle_hits(c: Vector2, r: float, rect: Rect2) -> bool:
	var cx := clampf(c.x, rect.position.x, rect.end.x)
	var cy := clampf(c.y, rect.position.y, rect.end.y)
	return c.distance_to(Vector2(cx, cy)) < r


func _collect_stars() -> void:
	var br := _body_rect().grow(18)
	if magnet_left > 0.0:
		var c := br.get_center()
		for i in stars.size():
			if stars[i].distance_to(c) < 380.0:
				stars[i] = stars[i].move_toward(c, 700.0 * _dt)
	for i in range(stars.size() - 1, -1, -1):
		if act == 4:
			var mv := stars[i]
			mv.x -= 240.0 * _dt
			stars[i] = mv
			if mv.x < -60:
				stars.remove_at(i)
				continue
		if br.has_point(stars[i]):
			var sp := _screen(stars[i])
			stars.remove_at(i)
			stars_got += 1
			run_stars += 1
			if not practice and not sim:
				Achievements.add_stat(game_id, "stars")
			add_score(100, sp, Tokens.ACCENT)
			_burst(sp, Tokens.ACCENT, 16, 260, 0)
			_sfx("powerup")


func _collect_tickets(delta: float) -> void:
	var br := _body_rect().grow(18)
	for t in tickets:
		if act == 4:
			t.pos.x -= 240.0 * delta
		if t.got or not br.has_point(t.pos):
			continue
		t.got = true
		run_tickets += 1
		var sp := _screen(t.pos)
		add_score(TICKET_SCORE, sp, Color("#ffd23c"))
		_burst(sp, Color("#ffd23c"), 20, 300, 0)
		_sfx("levelup", 1.4, -4.0)
		_haptic(20)
		var res := Tickets.collect(level, int(t.idx)) if mode == "levels" else {}
		if int(res.get("act_reward", 0)) > 0:
			_banner("ALL %s TICKETS! +%d" % [ACTS[act].to_upper(), int(res.act_reward)], Color("#ffd23c"), 1.2)
		else:
			_banner("GOLDEN TICKET!", Color("#ffd23c"), 0.7)


func _collect_powerups(delta: float) -> void:
	var br := _body_rect().grow(26)
	for i in range(powerups.size() - 1, -1, -1):
		var p: Dictionary = powerups[i]
		if act == 4:
			p.pos.x -= 240.0 * delta
			if p.pos.x < -60:
				powerups.remove_at(i)
				continue
		if br.has_point(p.pos):
			powerups.remove_at(i)
			activate(str(p.kind), _screen(p.pos))


## A power-up's duration, with the Circus Camp spotlights perk (capped).
func power_secs(kind: String) -> float:
	return float(POWERUPS[kind].secs) * (1.0 + int(camp_perks.get("power_pct", 0)) / 100.0)


## Turns a power-up on (also used by tests).
func activate(kind: String, at := Vector2.INF) -> void:
	var def: Dictionary = POWERUPS[kind]
	var secs: float = power_secs(kind)
	match kind:
		"spring": spring_left = secs
		"slow": slow_left = secs
		"magnet": magnet_left = secs
		"net": net = true
	run_powerups += 1
	if at != Vector2.INF:
		_burst(at, Color(def.color), 14, 240, 0)
	_banner(str(def.name).to_upper(), Color(def.color), 0.6)
	_sfx("powerup", 1.2)
	_haptic(15)


var last_fail := ""
var fail_log: Array[String] = []    # every slip this run (tests print it)


func _fail(why: String) -> void:
	last_fail = "%s at x=%d balance=%.2f" % [why, int(px), balance]
	fail_log.append(last_fail)
	_failing = true
	if net or practice:
		var saved := net and not practice
		net = net and practice      # practice never needs the net
		_sfx("bounce", 0.8)
		_burst(_screen(Vector2(px, py - 40)), Tokens.SECONDARY, 14, 260)
		_banner("SAFETY NET!" if saved else "TRY AGAIN", Tokens.SECONDARY, 0.6)
		_after(0.5, respawn)
		return
	lives -= 1
	_sfx("hit")
	if not sim:
		shake(12)
	_haptic(70)
	_burst(_screen(Vector2(px, py - 40)), Color(_look.get("colors", ["#ff5a5a"])[0]), 20, 300)
	if lives <= 0:
		end_game({"title": why})
		return
	_banner(why.to_upper() + "  %d LEFT" % lives, Tokens.DANGER, 0.8)
	_after(0.9, _build_act)


## Rebuilds the act and puts the performer back at the last checkpoint (a
## stable stretch of floor or rope passed in this attempt). Stars and items
## already passed stay gone; hazards right at the checkpoint are cleared.
func respawn() -> void:
	if state == State.OVER:
		return
	if act == 4:      # dodge: keep the clock running, just clear the air
		hazards.clear()
		_failing = false
		return
	var cp := checkpoint_x
	var keep_stars := stars_got
	_build_act()
	if cp <= px + 1.0 or not act in [1, 2, 3, CUSTOM_ACT]:
		return
	for i in surfaces.size():
		var s: Dictionary = surfaces[i]
		if s.kind in ["ground", "rope"] and cp >= s.x0 and cp <= s.x1:
			px = cp
			py = s.y
			on_surface = i
			break
	if px != cp:
		return
	checkpoint_x = cp
	stars_got = keep_stars
	stars = stars.filter(func(st): return st.x > px + 40.0)
	powerups = powerups.filter(func(p): return p.pos.x > px + 40.0)
	for i in range(hazards.size() - 1, -1, -1):
		var h: Dictionary = hazards[i]
		if h.x < px:
			h.scored = true
		if h.x > px - 80.0 and h.x < px + 320.0:
			hazards.remove_at(i)
	cam_x = px - view_size.x * 0.3


func _practice_button(which: String) -> void:
	if not is_playing() and state != State.COUNTDOWN:
		return
	match which:
		"slow":
			practice_slow = not practice_slow
			_banner("SLOW MOTION" if practice_slow else "NORMAL SPEED", Tokens.SECONDARY, 0.5)
			return
		"prev":
			level = maxi(1, level - 1)
		"next":
			level = mini(Progression.unlocked(game_id), level + 1)
	act = (level - 1) % 5
	round_n = (level - 1) / 5
	_banner("LEVEL %d · %s" % [level, ACTS[act].to_upper()], Tokens.ACCENT, 0.7)
	_build_act()


func _act_complete() -> void:
	var bonus := 300 + maxi(0, int((45.0 - act_time) * 5.0))
	add_score(bonus)
	_sfx("levelup")
	if act == CUSTOM_ACT:
		end_game({"title": "Bravo! Show complete", "won": true})
		return
	if race:
		race_finished = true
		end_game({"title": "Finish!", "won": true})
		return
	run_acts += 1
	if int(camp_perks.get("act_coins", 0)) > 0 and not practice:
		bonus_coins += int(camp_perks.act_coins)
	if practice:
		_banner("ACT CLEAR!", Tokens.SUCCESS, 0.8)
		var nxt := mini(level + 1, Progression.unlocked(game_id))
		level = nxt
		act = (level - 1) % 5
		round_n = (level - 1) / 5
		_build_act()
		return
	var mask := SaveManager.section("circus_acts")
	mask[str(act)] = true
	SaveManager.mark_dirty()
	Achievements.set_stat_max(game_id, "acts_mask_count", mask.size())
	var stars_n := maxi(1, mini(3, stars_got))
	if mode == "levels":
		Achievements.set_stat_max(game_id, "top_level", level)
		complete_level(stars_n, {"lines": [["Act", ACTS[act]], ["Stars", "%d / 3" % stars_got]]})
	elif mode == "time":
		acts_done += 1
		if acts_done >= 5:
			var tb := maxi(0, int((300.0 - total_time) * 10.0))
			add_score(tb)
			end_game({"title": "Bravo!", "won": true, "lines": [["Show time", "%ds" % int(total_time)], ["Time bonus", tb]]})
		else:
			act = acts_done
			_banner(ACTS[act].to_upper(), Tokens.ACCENT)
			_build_act()
	else:
		end_game({"title": "Bravo!", "won": true})


func _update_info() -> void:
	if sim:
		return
	if practice and act != 4:
		hud.set_info("L%d" % level, "help")
	elif act == 4:
		hud.set_timer(maxf(dodge_left, 0.0))
	elif mode == "time":
		hud.set_info("%ds" % int(total_time), "restart")
	else:
		hud.set_lives(lives, max_lives)


# --- side effects (skipped by the hidden replay copy) ---------------------------

func _sfx(sfx_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not sim:
		Audio.play(sfx_name, pitch, volume_db)


func _haptic(ms: int) -> void:
	if not sim:
		UI.haptic(ms)


func _burst(pos: Vector2, color: Color, amount := 16, speed := 260.0, gravity := 520.0) -> void:
	if not sim:
		fx.burst(pos, color, amount, speed, gravity)


func _float(pos: Vector2, text: String, color := Tokens.ACCENT, font_size := 36) -> void:
	if not sim:
		fx.float_text(pos, text, color, font_size)


func _banner(text: String, col := Tokens.ACCENT, dur := 0.9) -> void:
	if not sim:
		hud.banner(text, col, dur)


func add_score(points: int, at := Vector2.INF, col := Tokens.ACCENT) -> void:
	if sim:
		if state != State.OVER:
			score = maxi(0, score + points)
		return
	super.add_score(points, at, col)


func end_game(extra: Dictionary = {}) -> void:
	if state == State.OVER:
		return
	if sim:
		state = State.OVER
		return
	if race:
		_race_end(extra)
	elif not camp_perks.is_empty() and int(camp_perks.get("coin_pct", 0)) > 0:
		var base := int(round((score / maxi(1, game.coins_per_points)) * float(Difficulty.COIN_MULT.get(difficulty, 1.0))))
		var add := int(round(base * int(camp_perks.coin_pct) / 100.0))
		if add > 0:
			bonus_coins += add
			var lines: Array = extra.get("lines", [])
			lines.append(["Circus camp +%d%%" % int(camp_perks.coin_pct), "+%d coins" % add])
			extra["lines"] = lines
	super.end_game(extra)


## Ends a race: encodes this run as a share code, and against a rival
## decides the winner on score (both scores are shown).
func _race_end(extra: Dictionary) -> void:
	var ticks := race_tick + 1     # this tick is still being played
	race_code = Race.encode({"level": level, "one_touch": one_touch, "finished": race_finished,
		"score": score, "ticks": ticks, "events": rec})
	Race.save_last(race_code, level, score)
	var lines: Array = extra.get("lines", [])
	if not ghost.is_empty():
		var gs := int(ghost.score)
		race_result = "win" if score > gs else ("draw" if score == gs else "lose")
		Race.note_result(race_result)
		extra["title"] = {"win": "You win the race!", "draw": "Dead heat!", "lose": "Your rival wins"}[race_result]
		extra["won"] = race_result == "win"
		lines.append(["Your score", score])
		lines.append(["Rival score", gs])
		lines.append(["Your time", "%.1fs" % (ticks * Race.STEP) + ("" if race_finished else " (out)")])
		lines.append(["Rival time", "%.1fs" % (int(ghost.ticks) * Race.STEP) + ("" if ghost.finished else " (out)")])
	else:
		extra["title"] = ("Finish! " if race_finished else str(extra.get("title", "Out")) + " · ") + "Run recorded"
		lines.append(["Level", "%d · %s" % [level, act_name()]])
	lines.append(["Race code", "%d characters" % race_code.length()])
	extra["lines"] = lines
	extra["buttons"] = [
		["Copy race code", "list", copy_race_code, "CopyRaceCode"],
		["Copy invite text", "gift", func(): DisplayServer.clipboard_set(Race.share_text(race_code)); UI.toast("Invite copied: paste it in any chat", "check", Tokens.SUCCESS), "CopyRaceInvite"],
	]


func copy_race_code() -> void:
	DisplayServer.clipboard_set(race_code)
	UI.toast("Race code copied", "check", Tokens.SUCCESS)


func _result_lines() -> Array:
	if race:
		return []
	if act == CUSTOM_ACT:
		return [["Custom show", "Slot %d" % int(Router.params.get("slot", 1))], ["Stars", "%d / %d" % [stars_got, custom_stars]]]
	var out := [["Act", ACTS[act]], ["Stars this act", stars_got]]
	if mode == "levels" and level >= 1:
		out.append(["Golden tickets", "%d / %d" % [Tickets.count(level), Tickets.PER_LEVEL]])
	return out


func _run_stats() -> Dictionary:
	return {"stars": run_stars, "acts": run_acts if mode == "time" else 0, "perfect": run_perfect, "powerups": run_powerups, "tickets": run_tickets}


# --- rendering -----------------------------------------------------------------

func _screen(w: Vector2) -> Vector2:
	return Vector2(w.x - cam_x, w.y)


func _draw() -> void:
	if editing or sim:
		return
	var e := env()
	var a := Color(e.a)
	var b := Color(e.b)
	var top := -_yoff                   # screen top / bottom in world y (races shift the world)
	var bottom := view_size.y - _yoff
	draw_rect(Rect2(Vector2(0, top), view_size), b)
	# Tent stripes (parallax)
	var sw := 90.0
	var off := fposmod(-cam_x * 0.3, sw * 2)
	var x := -sw * 2 + off
	while x < view_size.x + sw:
		draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + sw, top), Vector2(x + sw * 0.8, gy), Vector2(x + sw * 0.2, gy)]), a)
		x += sw * 2
	# Spotlights
	for k in 2:
		var sx := view_size.x * (0.3 + 0.4 * k) + sin(_t * 0.7 + k * 2.0) * 120.0
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 30, top), Vector2(sx + 30, top), Vector2(sx + 160, gy), Vector2(sx - 160, gy)]), Color(1, 1, 0.8, 0.08))
	draw_rect(Rect2(Vector2(0, gy), Vector2(view_size.x, bottom - gy)), Color(e.floor).darkened(0.5))
	for s in surfaces:
		_draw_surface(s)
	# Audience silhouettes in the front rows (parallax)
	for k in 16:
		var ax := fposmod(k * 57.0 - cam_x * 0.8, view_size.x + 80) - 40
		var ay := bottom - 40.0 - (k % 3) * 22.0
		draw_circle(Vector2(ax, ay - 34), 18, Color(0.05, 0.03, 0.08, 0.85))
		draw_rect(Rect2(Vector2(ax - 26, ay - 18), Vector2(52, 60)), Color(0.05, 0.03, 0.08, 0.85))
	for h in hazards:
		_draw_hazard(h, true)
	for p in powerups:
		_draw_powerup(_screen(p.pos), str(p.kind))
	for t in tickets:
		_draw_ticket(_screen(t.pos), t.got)
	for st in stars:
		var sp := _screen(st)
		var sz := 26.0 + 3.0 * sin(_t * 6.0)
		ArcadeIcon.paint(self, "star", Rect2(sp - Vector2(sz, sz), Vector2(sz, sz) * 2.0), Tokens.ACCENT)
	if act != 4:
		var fx_ := finish_x - cam_x
		draw_rect(Rect2(Vector2(fx_ - 6, gy - 260), Vector2(12, 260)), Color("#f4f6ff"))
		draw_colored_polygon(PackedVector2Array([Vector2(fx_ + 6, gy - 260), Vector2(fx_ + 90, gy - 230), Vector2(fx_ + 6, gy - 200)]), Tokens.ACCENT)
	if not ghost.is_empty():
		_draw_ghost()
	if not _failing or fmod(_t * 10.0, 2.0) < 1.0:
		_draw_performer()
	for h in hazards:
		if h.kind == "hoop":
			_draw_hazard(h, false)   # front half of the hoop over the performer
	if act == 1 or (act == CUSTOM_ACT and on_rope()):
		var bw := 300.0
		var bx := (view_size.x - bw) * 0.5
		var by := gy + 90
		draw_rect(Rect2(bx, by, bw, 18), Color(0, 0, 0, 0.4))
		draw_rect(Rect2(bx + bw * 0.5 - 2, by - 4, 4, 26), Color.WHITE)
		var mx := bx + bw * 0.5 + balance * bw * 0.5
		draw_circle(Vector2(mx, by + 9), 14, Tokens.DANGER if absf(balance) > 0.7 else Tokens.SUCCESS)
		var font := ThemeDB.fallback_font
		var hint := "Tilt or hold left / right to balance" if Settings.get_value("tilt_controls") else "Hold left / right to balance"
		if one_touch:
			hint = "Auto-balance on: tap to hop"
		draw_string(font, Vector2(0, by + 60), tr(hint), HORIZONTAL_ALIGNMENT_CENTER, view_size.x, 22, Color(1, 1, 1, 0.6))
	_draw_active_powerups()
	if race:
		_draw_race_hud()
	if practice_slow:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.5, 0.8, 1.0, 0.06))


## A golden ticket: a notched gold stub with a star. Found ones are a faint outline.
func _draw_ticket(c: Vector2, got: bool) -> void:
	if c.x < -60 or c.x > view_size.x + 60:
		return
	var gold := Color("#ffd23c")
	var rot := 0.0 if Settings.reduced_motion else sin(_t * 2.5 + c.x * 0.01) * 0.15
	draw_set_transform(c, rot)
	var r := Rect2(Vector2(-26, -16), Vector2(52, 32))
	if got:
		draw_rect(r, Color(gold, 0.35), false, 2)
		draw_set_transform(Vector2.ZERO)
		return
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, gold)
	draw_circle(Vector2(-26, 0), 6, Color("#c98f1c"))
	draw_circle(Vector2(26, 0), 6, Color("#c98f1c"))
	draw_rect(r.grow(-5), Color("#c98f1c"), false, 2)
	draw_line(Vector2(10, -11), Vector2(10, 11), Color("#c98f1c"), 2)
	ArcadeIcon.paint(self, "star", Rect2(Vector2(-18, -10), Vector2(20, 20)), Color("#ff5a5a"))
	draw_set_transform(Vector2.ZERO)


func _draw_powerup(p: Vector2, kind: String) -> void:
	if p.x < -60 or p.x > view_size.x + 60:
		return
	var def: Dictionary = POWERUPS[kind]
	var col := Color(def.color)
	var bob := 0.0 if Settings.reduced_motion else sin(_t * 4.0 + p.x * 0.01) * 5.0
	var c := p + Vector2(0, bob)
	draw_circle(c + Vector2(0, 5), 26, Color(0, 0, 0, 0.3))
	draw_circle(c, 26, Color("#1b1b2b"))
	draw_arc(c, 24, 0, TAU, 24, col, 5, true)
	ArcadeIcon.paint(self, str(def.icon), Rect2(c - Vector2(14, 14), Vector2(28, 28)), col)


## Active power-ups as icon chips with a draining bar, under the HUD.
func _draw_active_powerups() -> void:
	var items: Array = []
	if spring_left > 0.0: items.append(["spring", minf(1.0, spring_left / power_secs("spring"))])
	if slow_left > 0.0: items.append(["slow", minf(1.0, slow_left / power_secs("slow"))])
	if magnet_left > 0.0: items.append(["magnet", minf(1.0, magnet_left / power_secs("magnet"))])
	if net: items.append(["net", 1.0])
	var y := 196.0 + Router.safe_margins().y - _yoff
	var x := 24.0 + Router.safe_margins().x
	for it in items:
		var def: Dictionary = POWERUPS[it[0]]
		var col := Color(def.color)
		draw_rect(Rect2(Vector2(x, y), Vector2(64, 64)), Color(0, 0, 0, 0.45))
		ArcadeIcon.paint(self, str(def.icon), Rect2(Vector2(x + 14, y + 8), Vector2(36, 36)), col)
		draw_rect(Rect2(Vector2(x + 6, y + 52), Vector2(52.0 * float(it[1]), 6)), col)
		x += 74.0


func _draw_surface(s: Dictionary) -> void:
	var x0: float = s.x0 - cam_x
	var x1: float = s.x1 - cam_x
	if x1 < -40 or x0 > view_size.x + 40:
		return
	var y: float = s.y
	match s.kind:
		"ground":
			draw_rect(Rect2(Vector2(x0, y), Vector2(x1 - x0, view_size.y - _yoff - y)), Color(env().floor))
			draw_rect(Rect2(Vector2(x0, y), Vector2(x1 - x0, 10)), Color(env().floor).lightened(0.25))
		"tramp":
			draw_rect(Rect2(Vector2(x0 + 10, y + 6), Vector2(10, 60)), Color("#5a5a7a"))
			draw_rect(Rect2(Vector2(x1 - 20, y + 6), Vector2(10, 60)), Color("#5a5a7a"))
			draw_rect(Rect2(Vector2(x0, y - 4), Vector2(x1 - x0, 14)), Color("#1b1b2b"))
			draw_rect(Rect2(Vector2(x0, y - 8), Vector2(x1 - x0, 6)), Tokens.SECONDARY)
		"rope":
			draw_line(Vector2(x0, y), Vector2(x1, y), Color("#e9dcc0"), 5)
			for px_ in [x0, x1]:
				draw_rect(Rect2(Vector2(px_ - 8, y), Vector2(16, view_size.y - _yoff - y)), Color("#8a5a3a"))
			draw_rect(Rect2(Vector2(x0, gy + 160), Vector2(x1 - x0, 12)), Color(1, 1, 1, 0.25))   # safety net, far below
		"platform":
			draw_rect(Rect2(Vector2(x0, y), Vector2(x1 - x0, 22)), Color("#ffc93c"))
			draw_rect(Rect2(Vector2(x0, y + 16), Vector2(x1 - x0, 6)), Color("#c98f1c"))
			for k in int((x1 - x0) / 40):
				draw_circle(Vector2(x0 + 20 + k * 40, y + 8), 4, Color("#ff5a5a"))


func _draw_hazard(h: Dictionary, back: bool) -> void:
	var p := _screen(Vector2(h.x, h.y))
	if p.x < -150 or p.x > view_size.x + 150:
		return
	match h.kind:
		"hoop":
			var ring_col := Color("#ff5a7a")
			if back:
				draw_arc(p, h.r, PI * 0.5, PI * 1.5, 24, ring_col.darkened(0.3), 10)
			else:
				draw_arc(p, h.r, -PI * 0.5, PI * 0.5, 24, ring_col, 10)
				for k in 6:
					var a := -PI * 0.5 + k * PI / 5.0
					draw_circle(p + Vector2(cos(a), sin(a)) * h.r, 5, Tokens.ACCENT)
		"pot":
			if back:
				draw_rect(Rect2(p + Vector2(-h.w * 0.5, -h.h), Vector2(h.w, h.h)), Color("#3a7bd5"))
				draw_rect(Rect2(p + Vector2(-h.w * 0.5 - 4, -h.h), Vector2(h.w + 8, 10)), Color("#ffc93c"))
		"bird":
			if back:
				var by := sin(_clock() * 3.0 + h.phase) * 6.0
				var bp := p + Vector2(0, by)
				draw_circle(bp, 20, Color("#f4f6ff"))
				draw_colored_polygon(PackedVector2Array([bp + Vector2(-4, -2), bp + Vector2(18, -22 - sin(_t * 14.0) * 10.0), bp + Vector2(14, 6)]), Color("#dfe3ff"))
				draw_circle(bp + Vector2(-8, -5), 4, Color("#1b1b2b"))
				draw_colored_polygon(PackedVector2Array([bp + Vector2(-20, 0), bp + Vector2(-32, 4), bp + Vector2(-20, 8)]), Tokens.ACCENT)
		"ball":
			if back:
				draw_circle(p, h.r, Color("#ff5a5a"))
				draw_arc(p, h.r * 0.7, _t * 8.0, _t * 8.0 + PI, 12, Color.WHITE, 4)
		"pie":
			if back:
				draw_circle(p, h.r, Color("#e0b06a"))
				draw_circle(p + Vector2(0, -4), h.r * 0.8, Color("#fff4f6"))
				draw_circle(p + Vector2(4, -10), 5, Color("#ff5a7a"))


func _draw_performer() -> void:
	var tilt := balance * 0.5 if (act == 1 or act == CUSTOM_ACT) else 0.0
	_paint_performer(_screen(Vector2(px, py)), ducking > 0.0, on_surface == -1, tilt, _look, _trim, 1.0, _run_anim)


## The rival in a ghost race: the same performer, pale and see-through, from
## the replayed track at this tick (it stays at its last spot once done).
func _draw_ghost() -> void:
	var rp: Dictionary = ghost.replay
	var n: int = rp.px.size()
	if n == 0:
		return
	var i := mini(race_tick, n - 1)
	var f: int = rp.flags[i]
	if f & 4 and fmod(_t * 10.0, 2.0) < 1.0:
		return
	var feet := _screen(Vector2(rp.px[i], rp.py[i]))
	if feet.x < -80 or feet.x > view_size.x + 80:
		return
	var tilt: float = rp.bal[i] * 0.5 if act == 1 else 0.0
	var look := {"hat": "cap", "colors": ["#dfe8ff", "#9fb4ff", "#6c7ab8"]}
	_paint_performer(feet, f & 2 != 0, f & 1 != 0, tilt, look, Color("#9fb4ff"), 0.45, i * Race.STEP * run_speed / 40.0)
	draw_string(ThemeDB.fallback_font, feet + Vector2(-60, -150), tr("RIVAL"), HORIZONTAL_ALIGNMENT_CENTER, 120, 20, Color(1, 1, 1, 0.55))


## Race panel under the HUD: the live lead / lag and both scores.
func _draw_race_hud() -> void:
	var font := ThemeDB.fallback_font
	var safe := Router.safe_margins()
	var y := 150.0 + safe.y - _yoff
	var w := minf(view_size.x - 48.0, 460.0)
	var r := Rect2(Vector2((view_size.x - w) * 0.5, y), Vector2(w, 64 if not ghost.is_empty() else 40))
	draw_rect(r, Color(0, 0, 0, 0.45))
	if ghost.is_empty():
		draw_string(font, r.position + Vector2(0, 28), tr("● REC  %.1fs") % (race_tick * Race.STEP), HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color("#ff6b5a"))
		return
	var lead := race_lead()
	var col := Tokens.SUCCESS if lead.you else (Tokens.DANGER if lead.rival else Color.WHITE)
	draw_string(font, r.position + Vector2(0, 28), str(lead.text), HORIZONTAL_ALIGNMENT_CENTER, w, 24, col)
	draw_string(font, r.position + Vector2(0, 54), tr("You %d  ·  Rival %d") % [score, int(lead.rival_score)], HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(1, 1, 1, 0.7))


## The live race standing: {text, you (ahead), rival (ahead), rival_score}.
## Running acts compare distance at the same tick (as seconds of running);
## the dodge act (nobody moves) compares scores.
func race_lead() -> Dictionary:
	var rp: Dictionary = ghost.get("replay", {})
	var n: int = rp.get("px", PackedFloat32Array()).size()
	if n == 0:
		return {"text": "", "you": false, "rival": false, "rival_score": 0}
	var i := mini(race_tick, n - 1)
	var gs: int = rp.scores[i]
	if race_tick >= n:
		var txt := "Rival finished: %d" % gs if ghost.finished else "Rival is out: %d" % gs
		return {"text": txt, "you": score > gs, "rival": score < gs, "rival_score": gs}
	if act == 4 or run_speed <= 0.0:
		var d := score - gs
		if d == 0:
			return {"text": "Neck and neck", "you": false, "rival": false, "rival_score": gs}
		return {"text": ("You lead by %d" if d > 0 else "Rival leads by %d") % absi(d), "you": d > 0, "rival": d < 0, "rival_score": gs}
	var secs: float = (px - rp.px[i]) / run_speed
	if absf(secs) < 0.05:
		return {"text": "Neck and neck", "you": false, "rival": false, "rival_score": gs}
	return {"text": ("You lead by %.1fs" if secs > 0 else "Rival leads by %.1fs") % absf(secs), "you": secs > 0, "rival": secs < 0, "rival_score": gs}


func _paint_performer(feet: Vector2, ducked: bool, air: bool, tilt: float, look: Dictionary, trim: Color, alpha: float, anim: float) -> void:
	var cols: Array = look.get("colors", ["#ff5a5a", "#ffc93c", "#5a3a2a"])
	var suit := Color(Color(cols[0]), alpha)
	var accent := Color(Color(cols[1]), alpha)
	var hair := Color(Color(cols[2]), alpha)
	trim = Color(trim, alpha)
	var skin := Color(Color("#ffd9b8"), alpha)
	var ink := Color(Color("#1b1b2b"), alpha)
	var h := H_DUCK if ducked else H_STAND
	draw_set_transform(feet, tilt)
	var swing := sin(anim * 3.0) * (0.0 if air else 10.0)
	# Legs
	draw_line(Vector2(-8, -h * 0.35), Vector2(-8 + swing, 0), suit.darkened(0.3), 9)
	draw_line(Vector2(8, -h * 0.35), Vector2(8 - swing, 0), suit.darkened(0.3), 9)
	# Body
	draw_rect(Rect2(Vector2(-W_BODY * 0.5, -h * 0.8), Vector2(W_BODY, h * 0.5)), suit)
	draw_rect(Rect2(Vector2(-W_BODY * 0.5, -h * 0.62), Vector2(W_BODY, 7)), trim)
	# Arms (raised in the air / out on the rope)
	var arm_y := -h * 0.72
	var arm_out := Vector2(30, -24) if (air or act == 1 or on_rope()) else Vector2(22, 10 + swing * 0.5)
	draw_line(Vector2(-W_BODY * 0.4, arm_y), Vector2(-W_BODY * 0.4, arm_y) + Vector2(-arm_out.x, arm_out.y), suit, 7)
	draw_line(Vector2(W_BODY * 0.4, arm_y), Vector2(W_BODY * 0.4, arm_y) + arm_out, suit, 7)
	# Head
	var head := Vector2(0, -h * 0.8 - 20)
	draw_circle(head, 20, skin)
	draw_circle(head + Vector2(7, -3), 3, ink)
	draw_arc(head + Vector2(5, 6), 7, 0.2, PI - 0.2, 8, ink, 2)
	draw_circle(head + Vector2(12, 4), 4, Color(accent, 0.6 * alpha))
	match str(look.get("hat", "cap")):
		"tophat":
			draw_rect(Rect2(head + Vector2(-16, -24), Vector2(32, 6)), hair)
			draw_rect(Rect2(head + Vector2(-11, -48), Vector2(22, 26)), hair)
			draw_rect(Rect2(head + Vector2(-11, -30), Vector2(22, 5)), accent)
		"jester":
			for s in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([head + Vector2(-14 * s * -1, -14), head + Vector2(0, -18), head + Vector2(26 * s, -40)]), accent if s > 0 else suit)
				draw_circle(head + Vector2(26 * s, -40), 5, Color(Tokens.ACCENT, alpha))
		"beret":
			draw_circle(head + Vector2(-2, -16), 16, hair)
		_:
			draw_arc(head, 20, PI, TAU, 12, accent, 9)
			draw_rect(Rect2(head + Vector2(6, -18), Vector2(20, 6)), accent)
	draw_set_transform(Vector2.ZERO)
