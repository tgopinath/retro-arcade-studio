extends BaseGame
## Circus Jump. One side-view performer engine (auto-run, variable-height
## jump, duck, surface landing) drives five acts generated per level:
##   0 Trampoline · 1 Tightrope · 2 Hoops · 3 Moving platforms · 4 Dodge
## Level n = act (n-1) % 5 in round (n-1) / 5, so difficulty climbs every 5 levels.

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


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	_look = equipped("performer")
	_trim = Color(equipped("costume").get("colors", ["#ffffff"])[0])
	input.touch_down.connect(_on_touch)
	input.dragged.connect(func(p, _r): _touch_x = p.x)
	input.swiped.connect(_on_swipe)
	_layout()


func _layout() -> void:
	var safe := Router.safe_margins()
	gy = view_size.y * 0.7 - safe.w * 0.5


func _on_resize() -> void:
	_layout()


func _game_reset() -> void:
	lives = LIVES
	acts_done = 0
	total_time = 0.0
	if mode == "levels":
		act = (level - 1) % 5
		round_n = (level - 1) / 5
	elif mode == "time":
		act = 0
		round_n = 1
	elif mode == "test":
		act = clampi(int(Router.params.get("act", 0)), 0, 4)
		round_n = 0
	else:
		act = int(seed_value % 5)
		round_n = 2 + int(seed_value % 4)
	_build_act()


func env() -> Dictionary:
	return ENVS[round_n % ENVS.size()]


func _game_start() -> void:
	hud.banner(ACTS[act].to_upper(), Tokens.ACCENT)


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
	act_time = 0.0
	stars_got = 0
	_failing = false
	run_speed = 300.0 + round_n * 14.0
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
				land_x = c
			var end_x := land_x + d_n - half_w
			surfaces.append(_surf(end_x, end_x + 900, gy, "ground"))
			finish_x = end_x + 400
		1:   # Tightrope over a drop; birds need a hop
			var rope_y := gy - 150.0
			surfaces.append(_surf(0, 300, rope_y, "ground"))      # start platform at rope height
			var length := 2400.0 + round_n * 250.0
			surfaces.append(_surf(300, 300 + length, rope_y, "rope"))
			var bx := 900.0
			while bx < 300 + length - 300:
				hazards.append({"kind": "bird", "x": bx, "y": rope_y - 26.0, "vx": -80.0 - 30 * d, "phase": r.randf() * TAU})
				if stars.size() < 3 and r.randf() < 0.5:
					stars.append(Vector2(bx - 160, rope_y - 170))
				bx += r.randf_range(520, 760) - d * 140
			surfaces.append(_surf(300 + length, 300 + length + 700, rope_y, "ground"))
			finish_x = 300 + length + 260
		2:   # Hoops (and pots on the floor in later rounds)
			surfaces.append(_surf(0, 99999, gy, "ground"))
			x = 700.0
			for i in 8 + round_n:
				var rad := lerpf(100.0, 86.0, d)
				var hy := gy - rad - r.randf_range(70.0, 90.0)   # a tap-jump arc threads the centre
				hazards.append({"kind": "hoop", "x": x, "y": hy, "r": rad, "vx": -40.0 - 50.0 * d})
				if stars.size() < 3 and i % 3 == 1:
					stars.append(Vector2(x, hy))
				if round_n >= 1 and r.randf() < 0.5:
					hazards.append({"kind": "pot", "x": x + r.randf_range(240, 300), "y": gy, "w": 46.0, "h": 44.0, "vx": 0.0})
				x += r.randf_range(520, 680) - d * 100
			finish_x = x + 200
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
				x += w
			x += 160
			surfaces.append(_surf(x, x + 700, gy, "ground"))
			finish_x = x + 260
		4:   # Dodge: stand your ground
			surfaces.append(_surf(-500, 99999, gy, "ground"))
			px = view_size.x * 0.3
			run_speed = 0.0
			dodge_left = 18.0 + round_n * 3.0
			_spawn_t = 1.2
			finish_x = 1e9
	while stars.size() < 3 and act != 4:
		stars.append(Vector2(r.randf_range(600, finish_x - 300), gy - 300))
	py = surfaces[0].y
	on_surface = 0
	cam_x = 0.0
	_update_info()
	queue_redraw()


func _surf(x0: float, x1: float, y: float, kind: String) -> Dictionary:
	return {"x0": x0, "x1": x1, "y": y, "kind": kind, "base_y": y, "base_x": x0, "amp": 0.0, "axis": 0, "speed": 0.0, "phase": 0.0}


# --- input -------------------------------------------------------------------

func _on_touch(p: Vector2) -> void:
	_touch_x = p.x
	if not is_playing() or act == 1:
		return
	_tap_t = act_time
	jump(JUMP_V)


func _on_swipe(d: Vector2i) -> void:
	if not is_playing():
		return
	if d == Vector2i.DOWN:
		ducking = 0.6
		Audio.play("whoosh", 0.8, -10.0)
	elif d == Vector2i.UP and act == 1:
		jump(HOP_V)
		_tramp_flight = false


func jump(v: float) -> void:
	if on_surface == -1:
		return
	var s: Dictionary = surfaces[on_surface]
	if s.kind == "tramp":
		return   # trampolines bounce you automatically; tapping times the super bounce
	vy = v
	on_surface = -1
	ducking = 0.0
	Audio.play("bounce", 1.2, -4.0)


# --- simulation ----------------------------------------------------------------

func _game_update(delta: float) -> void:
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
		var g := HOLD_GRAVITY if (input.holding and vy < 0.0 and not _tramp_flight) else GRAVITY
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
	if act == 1:
		_balance_update(delta)
	_hazards_update(delta)
	if _failing:
		return
	_collect_stars()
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
		var off: float = sin(_t * s.speed + s.phase) * s.amp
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
		var perfect := input.holding or act_time - _tap_t < 0.25
		vy = SUPER_V if perfect else TRAMP_V
		on_surface = -1
		_tramp_flight = true
		Audio.play("bounce", 1.6 if perfect else 1.0)
		fx.burst(_screen(Vector2(px, py)), Tokens.ACCENT if perfect else Color.WHITE, 10 if perfect else 5, 220, 400)
		if perfect:
			Achievements.add_stat(game_id, "perfect")
			fx.float_text(_screen(Vector2(px, py - 120)), "SUPER!", Tokens.ACCENT, 30)
			add_score(20)
		return
	on_surface = i
	vy = 0.0
	_tramp_flight = false
	fx.burst(_screen(Vector2(px, py)), Color(1, 1, 1, 0.6), 4, 80, 0)


func _balance_update(delta: float) -> void:
	if on_surface == -1 or surfaces[on_surface].kind != "rope":
		balance = move_toward(balance, 0.0, delta * 2.0)
		return
	if fmod(act_time, 1.6) < delta:
		wind = rng.randf_range(-1.0, 1.0) * (0.6 + round_n * 0.12)
	var push := 0.0
	if input.holding:
		push = -1.6 if _touch_x < view_size.x * 0.5 else 1.6
	balance += (wind * 0.9 + balance * 0.8 + push) * delta
	if absf(balance) >= 1.0:
		_fail("Lost balance!")


func _dodge_update(delta: float) -> void:
	dodge_left -= delta
	if dodge_left <= 0.0:
		_act_complete()
		return
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = rng.randf_range(0.9, 1.5) - round_n * 0.06
		var high := rng.randf() < 0.45
		hazards.append({"kind": "pie" if high else "ball", "x": view_size.x + 60, "y": gy - (96.0 if high else 26.0),
			"vx": -(380.0 + round_n * 30.0 + rng.randf() * 80.0), "r": 24.0 if high else 22.0})
		if rng.randf() < 0.2 and stars.size() < 2:
			stars.append(Vector2(view_size.x + 100, gy - 210))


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
					Audio.play("coin", 1.2)
			"pot":
				if Rect2(Vector2(h.x - h.w * 0.5, h.y - h.h), Vector2(h.w, h.h)).intersects(br):
					_fail("Tripped on a pot!")
					return
			"bird":
				var by: float = h.y + sin(_t * 3.0 + h.phase) * 6.0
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
	for i in range(stars.size() - 1, -1, -1):
		if act == 4:
			var mv := stars[i]
			mv.x -= 240.0 * get_process_delta_time()
			stars[i] = mv
			if mv.x < -60:
				stars.remove_at(i)
				continue
		if br.has_point(stars[i]):
			var sp := _screen(stars[i])
			stars.remove_at(i)
			stars_got += 1
			Achievements.add_stat(game_id, "stars")
			add_score(100, sp, Tokens.ACCENT)
			fx.burst(sp, Tokens.ACCENT, 16, 260, 0)
			Audio.play("powerup")


var last_fail := ""


func _fail(why: String) -> void:
	last_fail = "%s at x=%d balance=%.2f" % [why, int(px), balance]
	_failing = true
	lives -= 1
	Audio.play("hit")
	shake(12)
	UI.haptic(70)
	fx.burst(_screen(Vector2(px, py - 40)), Color(_look.get("colors", ["#ff5a5a"])[0]), 20, 300)
	if lives <= 0:
		end_game({"title": why})
		return
	hud.banner(why.to_upper() + "  %d LEFT" % lives, Tokens.DANGER, 0.8)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(_build_act)


func _act_complete() -> void:
	var bonus := 300 + maxi(0, int((45.0 - act_time) * 5.0))
	add_score(bonus)
	Audio.play("levelup")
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
			hud.banner(ACTS[act].to_upper(), Tokens.ACCENT)
			_build_act()
	else:
		end_game({"title": "Bravo!", "won": true})


func _update_info() -> void:
	if act == 4:
		hud.set_info("%ds" % ceili(maxf(dodge_left, 0.0)))
	elif mode == "time":
		hud.set_info("%ds" % int(total_time))
	else:
		hud.set_info("Lives %d" % lives)


func _result_lines() -> Array:
	return [["Act", ACTS[act]], ["Stars this act", stars_got]]


# --- rendering -----------------------------------------------------------------

func _screen(w: Vector2) -> Vector2:
	return Vector2(w.x - cam_x, w.y)


func _draw() -> void:
	var e := env()
	var a := Color(e.a)
	var b := Color(e.b)
	draw_rect(Rect2(Vector2.ZERO, view_size), b)
	# Tent stripes (parallax)
	var sw := 90.0
	var off := fposmod(-cam_x * 0.3, sw * 2)
	var x := -sw * 2 + off
	while x < view_size.x + sw:
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + sw, 0), Vector2(x + sw * 0.8, gy), Vector2(x + sw * 0.2, gy)]), a)
		x += sw * 2
	# Spotlights
	for k in 2:
		var sx := view_size.x * (0.3 + 0.4 * k) + sin(_t * 0.7 + k * 2.0) * 120.0
		draw_colored_polygon(PackedVector2Array([Vector2(sx - 30, 0), Vector2(sx + 30, 0), Vector2(sx + 160, gy), Vector2(sx - 160, gy)]), Color(1, 1, 0.8, 0.08))
	draw_rect(Rect2(Vector2(0, gy), Vector2(view_size.x, view_size.y - gy)), Color(e.floor).darkened(0.5))
	for s in surfaces:
		_draw_surface(s)
	# Audience silhouettes in the front rows (parallax)
	for k in 16:
		var ax := fposmod(k * 57.0 - cam_x * 0.8, view_size.x + 80) - 40
		var ay := view_size.y - 40.0 - (k % 3) * 22.0
		draw_circle(Vector2(ax, ay - 34), 18, Color(0.05, 0.03, 0.08, 0.85))
		draw_rect(Rect2(Vector2(ax - 26, ay - 18), Vector2(52, 60)), Color(0.05, 0.03, 0.08, 0.85))
	for h in hazards:
		_draw_hazard(h, true)
	for st in stars:
		var sp := _screen(st)
		var sz := 26.0 + 3.0 * sin(_t * 6.0)
		ArcadeIcon.paint(self, "star", Rect2(sp - Vector2(sz, sz), Vector2(sz, sz) * 2.0), Tokens.ACCENT)
	if act != 4:
		var fx_ := finish_x - cam_x
		draw_rect(Rect2(Vector2(fx_ - 6, gy - 260), Vector2(12, 260)), Color("#f4f6ff"))
		draw_colored_polygon(PackedVector2Array([Vector2(fx_ + 6, gy - 260), Vector2(fx_ + 90, gy - 230), Vector2(fx_ + 6, gy - 200)]), Tokens.ACCENT)
	if not _failing or fmod(_t * 10.0, 2.0) < 1.0:
		_draw_performer()
	for h in hazards:
		if h.kind == "hoop":
			_draw_hazard(h, false)   # front half of the hoop over the performer
	if act == 1:
		var bw := 300.0
		var bx := (view_size.x - bw) * 0.5
		var by := gy + 90
		draw_rect(Rect2(bx, by, bw, 18), Color(0, 0, 0, 0.4))
		draw_rect(Rect2(bx + bw * 0.5 - 2, by - 4, 4, 26), Color.WHITE)
		var mx := bx + bw * 0.5 + balance * bw * 0.5
		draw_circle(Vector2(mx, by + 9), 14, Tokens.DANGER if absf(balance) > 0.7 else Tokens.SUCCESS)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, by + 60), "Hold left / right to balance", HORIZONTAL_ALIGNMENT_CENTER, view_size.x, 22, Color(1, 1, 1, 0.6))


func _draw_surface(s: Dictionary) -> void:
	var x0: float = s.x0 - cam_x
	var x1: float = s.x1 - cam_x
	if x1 < -40 or x0 > view_size.x + 40:
		return
	var y: float = s.y
	match s.kind:
		"ground":
			draw_rect(Rect2(Vector2(x0, y), Vector2(x1 - x0, view_size.y - y)), Color(env().floor))
			draw_rect(Rect2(Vector2(x0, y), Vector2(x1 - x0, 10)), Color(env().floor).lightened(0.25))
		"tramp":
			draw_rect(Rect2(Vector2(x0 + 10, y + 6), Vector2(10, 60)), Color("#5a5a7a"))
			draw_rect(Rect2(Vector2(x1 - 20, y + 6), Vector2(10, 60)), Color("#5a5a7a"))
			draw_rect(Rect2(Vector2(x0, y - 4), Vector2(x1 - x0, 14)), Color("#1b1b2b"))
			draw_rect(Rect2(Vector2(x0, y - 8), Vector2(x1 - x0, 6)), Tokens.SECONDARY)
		"rope":
			draw_line(Vector2(x0, y), Vector2(x1, y), Color("#e9dcc0"), 5)
			for px_ in [x0, x1]:
				draw_rect(Rect2(Vector2(px_ - 8, y), Vector2(16, view_size.y - y)), Color("#8a5a3a"))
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
				var by := sin(_t * 3.0 + h.phase) * 6.0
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
	var cols: Array = _look.get("colors", ["#ff5a5a", "#ffc93c", "#5a3a2a"])
	var suit := Color(cols[0])
	var accent := Color(cols[1])
	var hair := Color(cols[2])
	var feet := _screen(Vector2(px, py))
	var h := H_DUCK if ducking > 0.0 else H_STAND
	var tilt := balance * 0.5 if act == 1 else 0.0
	draw_set_transform(feet, tilt)
	var air := on_surface == -1
	var swing := sin(_run_anim * 3.0) * (0.0 if air else 10.0)
	# Legs
	draw_line(Vector2(-8, -h * 0.35), Vector2(-8 + swing, 0), suit.darkened(0.3), 9)
	draw_line(Vector2(8, -h * 0.35), Vector2(8 - swing, 0), suit.darkened(0.3), 9)
	# Body
	draw_rect(Rect2(Vector2(-W_BODY * 0.5, -h * 0.8), Vector2(W_BODY, h * 0.5)), suit)
	draw_rect(Rect2(Vector2(-W_BODY * 0.5, -h * 0.62), Vector2(W_BODY, 7)), _trim)
	# Arms (raised in the air / out on the rope)
	var arm_y := -h * 0.72
	var arm_out := Vector2(30, -24) if (air or act == 1) else Vector2(22, 10 + swing * 0.5)
	draw_line(Vector2(-W_BODY * 0.4, arm_y), Vector2(-W_BODY * 0.4, arm_y) + Vector2(-arm_out.x, arm_out.y), suit, 7)
	draw_line(Vector2(W_BODY * 0.4, arm_y), Vector2(W_BODY * 0.4, arm_y) + arm_out, suit, 7)
	# Head
	var head := Vector2(0, -h * 0.8 - 20)
	draw_circle(head, 20, Color("#ffd9b8"))
	draw_circle(head + Vector2(7, -3), 3, Color("#1b1b2b"))
	draw_arc(head + Vector2(5, 6), 7, 0.2, PI - 0.2, 8, Color("#1b1b2b"), 2)
	draw_circle(head + Vector2(12, 4), 4, Color(accent, 0.6))
	match str(_look.get("hat", "cap")):
		"tophat":
			draw_rect(Rect2(head + Vector2(-16, -24), Vector2(32, 6)), hair)
			draw_rect(Rect2(head + Vector2(-11, -48), Vector2(22, 26)), hair)
			draw_rect(Rect2(head + Vector2(-11, -30), Vector2(22, 5)), accent)
		"jester":
			for s in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([head + Vector2(-14 * s * -1, -14), head + Vector2(0, -18), head + Vector2(26 * s, -40)]), accent if s > 0 else suit)
				draw_circle(head + Vector2(26 * s, -40), 5, Tokens.ACCENT)
		"beret":
			draw_circle(head + Vector2(-2, -16), 16, hair)
		_:
			draw_arc(head, 20, PI, TAU, 12, accent, 9)
			draw_rect(Rect2(head + Vector2(6, -18), Vector2(20, 6)), accent)
	draw_set_transform(Vector2.ZERO)
