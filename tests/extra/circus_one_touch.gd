extends RefCounted
## Circus Jump one-touch mode (Settings "circus_one_touch"): every act must be
## clearable with taps alone. The bot here only ever calls the game's tap
## handler (g._on_touch); it never holds, swipes or touches a screen side.

const ID := "circus_jump"
const C := preload("res://games/circus_jump/circus_custom.gd")
const SHOWS := preload("res://tests/extra/circus_show_editor.gd")
const TAP := Vector2(360, 600)
const NAMES := ["trampoline", "tightrope", "hoops", "platforms", "dodge"]


func run(t) -> void:
	t.section("Circus Jump: one-touch mode")
	Settings.set_value("circus_one_touch", false)
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	var sw = t.find(hub, "Switch_circus_one_touch")
	t.check(t.find(hub, "OneTouchRow") != null and sw != null and not sw.button_pressed, "the hub has a One-touch switch, off by default")
	var g = await t.start_game(ID, "test", {"act": 2})
	t.check(not g.one_touch, "one-touch is off unless switched on")
	await t.leave_game()
	Settings.set_value("circus_one_touch", true)

	await _controls(t)
	# Every act, round 0 (test layouts) and round 1 (levels 6-10), with taps only.
	for a in 5:
		g = await t.start_game(ID, "test", {"act": a})
		if a == 4:
			g.dodge_left = 7.0
		await _clear(t, g, "%s act (test layout)" % NAMES[a])
		if a == 0:
			t.check(g.run_perfect >= 3, "taps in the air give super bounces over wide gaps (%d)" % g.run_perfect)
		await t.leave_game()
	for lv in range(6, 11):
		g = await t.start_game(ID, "levels", {"level": lv})
		if g.act == 4:
			g.dodge_left = 9.0
		await _clear(t, g, "level %d (%s)" % [lv, NAMES[g.act]])
		await t.leave_game()
	await _custom(t)
	Settings.set_value("circus_one_touch", false)


## Plays the act with the tap-only bot and checks it ends without a lost life.
func _clear(t, g, what: String) -> void:
	t.check(g.one_touch, "%s starts in one-touch mode" % what)
	var lives0: int = g.lives
	var max_bal := [0.0]
	await t.until(func():
		g.input.holding = false
		max_bal[0] = maxf(max_bal[0], absf(g.balance))
		return bot(g), 60.0)
	t.check(g.state == BaseGame.State.OVER and g.lives == lives0, "%s is clearable with one tap, no life lost (lives %d) %s" % [what, g.lives, g.last_fail])
	if g.act == 1:
		t.check(max_bal[0] < 0.7, "auto-balance keeps the performer steady on the rope (max %.2f)" % max_bal[0])


func _tap(g) -> void:
	g._on_touch(TAP)


func _controls(t) -> void:
	# Tap jumps; a second tap while rising jumps higher.
	var g = await t.start_game(ID, "test", {"act": 2})
	g.hazards.clear()
	g.run_speed = 0.0
	_tap(g)
	t.check(g.on_surface == -1 and g.vy < 0.0, "a tap jumps")
	var top := [g.py]
	await t.until(func(): top[0] = minf(top[0], g.py); return g.on_surface != -1, 3.0)
	var plain: float = g.gy - top[0]
	_tap(g)
	_tap(g)
	top[0] = g.py
	await t.until(func(): top[0] = minf(top[0], g.py); return g.on_surface != -1, 3.0)
	var high: float = g.gy - top[0]
	t.check(high > plain * 1.5, "a second tap while rising jumps higher (%d vs %d px)" % [int(high), int(plain)])
	# Swipes do nothing in one-touch mode.
	g._on_swipe(Vector2i.DOWN)
	t.check(g.ducking == 0.0, "swipes are ignored in one-touch mode")
	await t.leave_game()
	# Rope: holding one side doesn't tip the performer; a tap hops.
	g = await t.start_game(ID, "test", {"act": 1})
	g.hazards.clear()
	await t.until(func(): return g.on_rope(), 5.0)
	g.input.holding = true
	g._touch_x = 10.0
	await t.wait(1.5)
	g.input.holding = false
	t.check(g.state == BaseGame.State.PLAYING and absf(g.balance) < 0.7, "holding a side on the rope doesn't unbalance a one-touch run (%.2f)" % g.balance)
	_tap(g)
	t.check(g.on_surface == -1 and is_equal_approx(g.vy, g.HOP_V), "a tap on the rope hops")
	await t.leave_game()
	# Dodge: pies are ducked automatically.
	g = await t.start_game(ID, "test", {"act": 4})
	g._spawn_t = 99.0
	g.hazards.append({"kind": "pie", "x": g.px + 150.0, "y": g.gy - 96.0, "vx": -400.0, "r": 24.0})
	var lives0: int = g.lives
	var ducked := [false]
	await t.until(func(): ducked[0] = ducked[0] or g.ducking > 0.0; return g.hazards.is_empty() or g.hazards[0].x < g.px - 80.0, 2.0)
	t.check(ducked[0] and g.lives == lives0, "a high pie is ducked automatically")
	await t.leave_game()


## The editor's sample and generated shows replayed with taps only.
func _custom(t) -> void:
	var all: Dictionary = SHOWS.samples()
	for sd in [1, 4, 10, 13]:
		all["generated #%d" % sd] = SHOWS.random_show(sd)
	for k in all:
		var res: Dictionary = C.check(all[k])
		var g = await t.start_game(ID, "custom", {"code": C.encode(all[k]), "slot": 1})
		g.custom_plan = res.plan
		await _clear(t, g, "custom show '%s'" % k)
		await t.leave_game()


# --- tap-only autopilot -----------------------------------------------------

## One frame. Returns true when the act has ended.
func bot(g) -> bool:
	if g.state == BaseGame.State.OVER or g.act_time < 0.05:
		return g.state == BaseGame.State.OVER
	match g.act:
		0:
			_bot_tramp(g)
		1:
			for h in g.hazards:
				if h.kind == "bird" and h.x - g.px > 40.0 and h.x - g.px < 120.0 and g.on_surface != -1:
					_tap(g)
		2:
			_bot_hoops(g)
		3:
			_bot_platforms(g)
		4:
			for h in g.hazards:
				var ahead2: float = h.x - g.px
				if h.kind == "ball" and ahead2 > 30.0 and ahead2 < 120.0 and g.on_surface != -1:
					_tap(g)
		5:
			_bot_custom(g)
	return false


## Trampolines: tap once in the air (or at a trampoline's edge) before a
## landing that must be a super bounce: the predicted landing point is followed
## by a wide gap to the next trampoline.
func _bot_tramp(g) -> void:
	var d_n: float = g.run_speed * 2.0 * absf(g.TRAMP_V) / g.GRAVITY
	var land := INF
	if g.on_surface != -1:
		if g.tramp_ahead():
			land = float(g.surfaces[g.on_surface].x1) + g.W_BODY * 0.3
	elif g.vy > 0.0 or g._tramp_flight:
		# Time to fall back to the trampoline line from here.
		var dy: float = g.gy - g.py
		var tl: float = (g.vy + sqrt(maxf(0.0, g.vy * g.vy + 2.0 * g.GRAVITY * dy))) / g.GRAVITY
		land = g.px + g.run_speed * tl
	if land == INF or g._super_armed:
		return
	var nxt := _next_tramp_c(g, land + 30.0)
	if nxt != INF and nxt - land > d_n * 1.3:
		_tap(g)


func _next_tramp_c(g, after: float) -> float:
	var best := INF
	for s in g.surfaces:
		if s.kind == "tramp" and (s.x0 + s.x1) * 0.5 > after:
			best = minf(best, (s.x0 + s.x1) * 0.5)
	return best


## Hoops and pots: when something is coming, plan the jump with the most room
## to spare: step tap (and tap + boost) jumps started 0..0.6 s from now against
## the drifting hoops, find the longest run of safe start times, and jump in
## its middle. Just before jumping, check again from where we really are.
func _bot_hoops(g) -> void:
	if g.on_surface == -1:
		g.set_meta("plan_at", -1.0)
		var at: float = g.get_meta("boost_at", -1.0)
		if at >= 0.0 and g.act_time >= at and g.vy < 0.0:
			_tap(g)
			g.set_meta("boost_at", -1.0)
		return
	var dt := 1.0 / 60.0
	var plan_at: float = g.get_meta("plan_at", -1.0)
	if plan_at < 0.0:
		var run_hit := _hoop_sim(g, 0.0, -2.0, 1.2)
		if run_hit < 0.0 or run_hit > 0.9:
			return                   # nothing to jump over yet
		# Strict: the landing leaves 0.3 s of clear running (room for the next
		# jump). Loose, if nothing strict exists: just land safely.
		var best := _plan_hoops(g, 0.3)
		if best.len == 0:
			best = _plan_hoops(g, 0.0)
		plan_at = g.act_time + float(best.mid)
		g.set_meta("plan_at", plan_at)
		g.set_meta("plan_b", float(best.b))
	if g.act_time + dt * 0.5 >= plan_at:
		var b2: float = g.get_meta("plan_b", -1.0)
		# Frame times jitter: re-plan once if the jump no longer works from here
		# (unless something is about to hit us).
		if _hoop_sim(g, 0.0, b2, 2.0) >= 0.0 and _hoop_sim(g, 0.0, -2.0, 1.2) > dt * 3.0 and not g.get_meta("replanned", false):
			g.set_meta("plan_at", -1.0)
			g.set_meta("replanned", true)
			return
		g.set_meta("replanned", false)
		g.set_meta("boost_at", g.act_time + b2 if b2 > 0.0 else -1.0)
		_tap(g)
		if b2 == 0.0:
			_tap(g)
		g.set_meta("plan_at", -1.0)


func _plan_hoops(g, settle: float) -> Dictionary:
	var dt := 1.0 / 60.0
	var out := {"len": 0, "mid": 0.0, "b": -1.0}
	for b in [-1.0, 0.0, 0.12, 0.24]:
		var run := 0
		for k in 13:
			if _hoop_sim(g, k * dt * 3.0, b, 2.0, settle) < 0.0:
				run += 1
				if run > out.len:
					out = {"len": run, "mid": (k - (run - 1) * 0.5) * dt * 3.0, "b": b}
			else:
				run = 0
	return out


## Runs on the floor for `delay` s, then (boost > -2) jumps, boosting after
## `boost` s (-1 = never). Returns the time of the first hoop or pot hit, or
## -1 if there is none within `horizon` s (and the jump has landed, then run
## `settle` s more without a hit).
func _hoop_sim(g, delay: float, boost: float, horizon: float, settle := 0.0) -> float:
	var dt := 1.0 / 60.0
	var x: float = g.px
	var y: float = g.py
	var vy := 0.0
	var air := false
	var jumped := boost <= -2.0
	var t := 0.0
	var tj := 0.0
	while t < horizon:
		t += dt
		if not jumped and t >= delay:
			jumped = true
			air = true
			tj = t
			vy = g.JUMP_V * (g.SPRING_MULT if g.spring_left > 0.0 else 1.0)
		if air:
			var held := boost >= 0.0 and t - tj >= boost
			vy += (g.HOLD_GRAVITY if (held and vy < 0.0) else g.GRAVITY) * dt
			y += vy * dt
			if y >= g.gy:
				y = g.gy
				air = false
		x += g.run_speed * dt
		var br := Rect2(Vector2(x - g.W_BODY * 0.5, y - g.H_STAND), Vector2(g.W_BODY, g.H_STAND)).grow(-1.0)
		for h in g.hazards:
			var hx: float = h.x + h.vx * t
			if h.kind == "hoop":
				for rim in [Vector2(hx, h.y - h.r), Vector2(hx, h.y + h.r)]:
					if g._circle_hits(rim, 12.0, br):
						return t
			elif h.kind == "pot":
				if Rect2(Vector2(hx - h.w * 0.5 - 3.0, h.y - h.h - 3.0), Vector2(h.w + 6.0, h.h + 3.0)).intersects(br):
					return t
		if jumped and boost > -2.0 and not air and t > delay + 0.3:
			if settle <= 0.0:
				return -1.0
			settle -= dt
	return -1.0


## Moving platforms: before each jump, simulate a tap jump and tap+boost jumps
## (second tap after 0..0.3 s) against the platforms' future positions; take the
## first that lands well inside a later surface. Jump at the last moment
## if nothing is safe yet.
func _bot_platforms(g) -> void:
	if g.on_surface == -1:
		var at: float = g.get_meta("boost_at", -1.0)
		if at >= 0.0 and g.act_time >= at and g.vy < 0.0:
			_tap(g)
			g.set_meta("boost_at", -1.0)
		return
	var cur: int = g.on_surface
	var s: Dictionary = g.surfaces[cur]
	var best := -1.0
	var found := false
	for b in [-1.0, 0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.3]:
		var r := _sim(g, b)
		if r.i > cur and r.safe:
			best = b
			found = true
			break
	var near_edge: bool = g.px > float(s.x1) + g.W_BODY * 0.3 - g.run_speed / 60.0 * 2.0
	if found or near_edge:
		g.set_meta("boost_at", g.act_time + best if best >= 0.0 else -1.0)
		_tap(g)
		if best == 0.0:
			_tap(g)
			g.set_meta("boost_at", -1.0)


## Steps the game's jump physics at 60 Hz. Returns {i: surface landed on
## (-1 = fell), safe: landed at least 16 px inside its edges}.
func _sim(g, boost: float) -> Dictionary:
	var dt := 1.0 / 60.0
	var x: float = g.px
	var y: float = g.py
	var vy: float = g.JUMP_V * (g.SPRING_MULT if g.spring_left > 0.0 else 1.0)
	var clock0: float = g._clock()
	var t := 0.0
	while t < 3.0:
		t += dt
		var held := boost >= 0.0 and t >= boost
		var prev := y
		vy += (g.HOLD_GRAVITY if (held and vy < 0.0) else g.GRAVITY) * dt
		y += vy * dt
		x += g.run_speed * dt
		if vy > 0.0:
			for i in g.surfaces.size():
				var s: Dictionary = g.surfaces[i]
				var x0: float = s.x0
				var x1: float = s.x1
				var sy: float = s.y
				if s.kind == "platform":
					var off: float = sin((clock0 + t) * s.speed + s.phase) * s.amp
					if int(s.axis) == 1:
						sy = s.base_y + off
					else:
						x0 = s.base_x + off
						x1 = x0 + (float(s.x1) - float(s.x0))
				if x >= x0 - g.W_BODY * 0.3 and x <= x1 + g.W_BODY * 0.3 and prev <= sy + 1.0 and y >= sy:
					return {"i": i, "safe": x >= x0 + 16.0 and x <= x1 - 16.0}
		if y > g.gy + 420.0:
			break
	return {"i": -1, "safe": false}


## Custom shows: follow the editor autopilot's plan with taps. A held jump is
## a tap plus a second tap at once; a super bounce is a tap in the air (or at a
## trampoline's edge) before the landing.
func _bot_custom(g) -> void:
	var plan: Array = g.custom_plan
	if g.act_time < float(g.get_meta("bot_t", 0.0)):
		g.set_meta("bot_i", 0)
	g.set_meta("bot_t", g.act_time)
	var i: int = g.get_meta("bot_i", 0)
	while i < plan.size() and plan[i].k == "bounce" and g.bounces >= int(plan[i].n):
		i += 1
	var ev: Dictionary = plan[i] if i < plan.size() else {}
	var want_super: bool = ev.get("k", "") == "bounce" and bool(ev.super)
	if g.on_surface == -1:
		if want_super and (g.vy >= 0.0 or g._tramp_flight) and not g._super_armed:
			_tap(g)
	elif want_super and g.tramp_ahead():
		if not g._super_armed:
			_tap(g)
	elif ev.get("k", "") == "jump" and g.px >= float(ev.x):
		_tap(g)
		if bool(ev.hold):
			_tap(g)
		i += 1
	g.set_meta("bot_i", i)
