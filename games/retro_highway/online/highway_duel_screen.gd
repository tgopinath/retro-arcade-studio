extends RaMatchScreen
## Retro Highway online 1v1 race (HighwayDuelSim): the same seeded road for
## both drivers, the other car shown as a ghost. Tap the left or right half
## of the road, swipe, or use the arrows to change lanes.

var _pulse := 0
var _pulse_frames := 0
var _swipe_from := Vector2.ZERO
var _swiping := false
var _car_colors := [Color("#ff5a7a"), Color("#ffd6e0")]


func make_sim():
	var s := HighwayDuelSim.new()
	s.me = me
	return s


func _ready() -> void:
	super._ready()
	for b in bots:
		bot_sims[b].me = b
	if game:
		var it := game.equipped_item("vehicle")
		if not it.is_empty() and it.has("colors"):
			_car_colors = [Color(it["colors"][0]), Color(it["colors"][1])]
	if not preview:
		# everyone starts on the server's clock: 3 s after the host pressed Start
		var start_at := float(RaRoom.state(Online.room.room).get("startAt", 0))
		if start_at > 0.0:
			sim.countdown = clampf((start_at + 3500.0 - Online.room.server_now()) / 1000.0, 0.5, 4.0)


func build_controls(box: Control) -> void:
	super.build_controls(box)
	board.gui_input.connect(_board_input)
	board.mouse_filter = Control.MOUSE_FILTER_STOP


func _board_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_swiping = true
			_swipe_from = e.position
		elif _swiping:
			_swiping = false
			var v: Vector2 = e.position - _swipe_from
			if v.length() < 24.0:
				_tap(2 if e.position.x > board.size.x * 0.5 else 4)
	elif e is InputEventScreenDrag and _swiping:
		var v: Vector2 = e.position - _swipe_from
		if absf(v.x) > 40.0:
			_tap(2 if v.x > 0 else 4)
			_swiping = false


func _tap(d: int) -> void:
	_pulse = d
	_pulse_frames = 2


func my_input() -> String:
	if _pulse_frames > 0:
		_pulse_frames -= 1
		return str(_pulse) if _pulse_frames > 0 else "0"
	return str(pad.dir if pad.dir == 2 or pad.dir == 4 else 0)


func _process(dt: float) -> void:
	sim.ghost_step(dt)
	super._process(dt)


func current_view() -> Dictionary:
	return sim.view()


func time_left(v: Dictionary) -> float:
	return float(v.get("left", -1.0))


func score_rows(v: Dictionary) -> Array:
	var rows: Array = [{"uid": me, "score": "%d m" % int(v.get("dist", 0)), "alive": true}]
	for uid in sim.others.keys():
		rows.append({"uid": uid, "score": "%d m" % int(sim.others[uid]["dist"]), "alive": true})
	if rows.size() < roster.size():
		for p in roster:
			if p["uid"] != me and not sim.others.has(p["uid"]):
				rows.append({"uid": p["uid"], "score": "0 m", "alive": true})
	return rows


func status_text(v: Dictionary) -> String:
	if float(v.get("countdown", 0)) > 0.0:
		return tr("Get ready...")
	if bool(v.get("finished", false)):
		return tr("Finished! Waiting for the other driver...")
	if float(v.get("stun", 0)) > 0.0:
		return tr("Crash! Back up to speed...")
	return tr("First to 2,000 m wins. Tap left or right to change lanes.")


func view_aspect() -> float:
	return 0.62


func draw_view(ci: CanvasItem, r: Rect2, v: Dictionary) -> void:
	var L := HighwayDuelSim.LANES
	var lw := r.size.x / float(L)
	var my_y := r.position.y + r.size.y * 0.78
	var ppm := r.size.y / 90.0                    # pixels per metre: ~90 m visible
	var d := float(v.get("dist", 0.0))
	ci.draw_rect(Rect2(r.position - Vector2(r.size.x * 0.2, 0), Vector2(r.size.x * 1.4, r.size.y)), Color("#2f7a3a"))
	ci.draw_rect(r, Color("#3a3f52"))
	ci.draw_rect(Rect2(r.position, Vector2(6, r.size.y)), Color("#f4f6ff"))
	ci.draw_rect(Rect2(Vector2(r.end.x - 6, r.position.y), Vector2(6, r.size.y)), Color("#f4f6ff"))
	var dash := fmod(d * ppm, 60.0)
	for l in range(1, L):
		var x := r.position.x + l * lw
		var y := r.position.y - 60.0 + dash
		while y < r.end.y:
			ci.draw_line(Vector2(x, y), Vector2(x, y + 30.0), Color(1, 1, 1, 0.55), 4.0)
			y += 60.0
	var Y := func(m: float) -> float: return my_y - (m - d) * ppm
	# finish line
	var fy: float = Y.call(HighwayDuelSim.RACE_M)
	if fy > r.position.y and fy < r.end.y:
		for i in 16:
			ci.draw_rect(Rect2(Vector2(r.position.x + i * r.size.x / 16.0, fy - 10), Vector2(r.size.x / 16.0, 10)), Color.WHITE if i % 2 == 0 else Color.BLACK)
	var k0 := int(floor((d - 30.0 - 120.0) / HighwayDuelSim.SEG))
	for k in range(maxi(0, k0), k0 + 6):
		var at := HighwayDuelSim.row_at(k)
		var ny := float(Y.call(at + HighwayDuelSim.SEG * 0.5))
		var nl: int = sim.row_nitro(k)
		if nl >= 0 and ny > r.position.y - 20 and ny < r.end.y + 20:
			var nr := Rect2(Vector2(r.position.x + nl * lw + lw * 0.2, ny - 14), Vector2(lw * 0.6, 28))
			ci.draw_rect(nr, Color("#3dfff0", 0.75))
			ArcadeIcon.paint(ci, "bolt", nr.grow(-4), Color("#0b2a3a"))
		var cy := float(Y.call(at))
		if cy < r.position.y - 80 or cy > r.end.y + 80:
			continue
		for l in sim.row_cars(k):
			_car(ci, Vector2(r.position.x + (l + 0.5) * lw, cy), lw, [Color("#6c8cff"), Color("#ffc93c"), Color("#5ee38a"), Color("#b46cff")][(k + l) % 4], Color("#f4f6ff"), 1.0)
	# ghosts
	for uid in sim.others.keys():
		var o: Dictionary = sim.others[uid]
		var gy := float(Y.call(float(o["shown"])))
		var col := RaRoom.color(slot_of(uid))
		var gx := r.position.x + (float(o["lane"]) + 0.5) * lw
		if gy < r.position.y + 30.0:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(gx, r.position.y + 6), Vector2(gx - 16, r.position.y + 30), Vector2(gx + 16, r.position.y + 30)]), col)
			ci.draw_string(ThemeDB.fallback_font, Vector2(gx - 60, r.position.y + 56), "+%d m" % int(float(o["shown"]) - d), HORIZONTAL_ALIGNMENT_CENTER, 120, 26, col)
		elif gy > r.end.y - 10.0:
			ci.draw_colored_polygon(PackedVector2Array([Vector2(gx, r.end.y - 6), Vector2(gx - 16, r.end.y - 30), Vector2(gx + 16, r.end.y - 30)]), col)
		else:
			_car(ci, Vector2(gx, gy), lw, col, Color.WHITE, 0.45)
	# me
	var blink := float(v.get("stun", 0.0)) > 0.0 and int(_elapsed * 12.0) % 2 == 0
	if not blink:
		_car(ci, Vector2(r.position.x + (float(v.get("lane_x", 1.0)) + 0.5) * lw, my_y), lw, _car_colors[0], _car_colors[1], 1.0)
	if float(v.get("nitro", 0.0)) > 0.0:
		var cx := r.position.x + (float(v.get("lane_x", 1.0)) + 0.5) * lw
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 10, my_y + lw * 0.75), Vector2(cx + 10, my_y + lw * 0.75), Vector2(cx, my_y + lw * 1.3)]), Color("#3dfff0"))
	# progress strip on the right edge: both drivers toward 2,000 m
	var px := r.end.x - 18
	ci.draw_line(Vector2(px, r.position.y + 20), Vector2(px, r.end.y - 20), Color(1, 1, 1, 0.35), 6.0)
	var P := func(m: float) -> Vector2: return Vector2(px, r.end.y - 20 - (r.size.y - 40) * clampf(m / HighwayDuelSim.RACE_M, 0, 1))
	for uid in sim.others.keys():
		ci.draw_circle(P.call(float(sim.others[uid]["shown"])), 9, RaRoom.color(slot_of(uid)))
	ci.draw_circle(P.call(d), 11, _car_colors[0])
	ci.draw_arc(P.call(d), 11, 0, TAU, 16, Color.WHITE, 2.0)
	var cd := float(v.get("countdown", 0.0))
	if cd > 0.0:
		var f := ThemeDB.fallback_font
		ci.draw_string(f, Vector2(r.position.x, r.position.y + r.size.y * 0.45), str(int(ceil(cd))), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 140, Color.WHITE)


func _car(ci: CanvasItem, c: Vector2, lw: float, body: Color, trim: Color, alpha: float) -> void:
	var w := lw * 0.56
	var h := lw * 1.0
	var b := body
	b.a = alpha
	var tr_ := trim
	tr_.a = alpha
	ci.draw_rect(Rect2(c - Vector2(w * 0.5 + 4, h * 0.36), Vector2(8, h * 0.22)), Color(0.08, 0.08, 0.1, alpha))
	ci.draw_rect(Rect2(c + Vector2(w * 0.5 - 4, -h * 0.36), Vector2(8, h * 0.22)), Color(0.08, 0.08, 0.1, alpha))
	ci.draw_rect(Rect2(c - Vector2(w * 0.5 + 4, -h * 0.16), Vector2(8, h * 0.22)), Color(0.08, 0.08, 0.1, alpha))
	ci.draw_rect(Rect2(c + Vector2(w * 0.5 - 4, h * 0.16), Vector2(8, h * 0.22)), Color(0.08, 0.08, 0.1, alpha))
	ci.draw_rect(Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), b)
	ci.draw_rect(Rect2(c - Vector2(w * 0.36, h * 0.28), Vector2(w * 0.72, h * 0.22)), tr_)
	ci.draw_rect(Rect2(c + Vector2(-w * 0.36, h * 0.12), Vector2(w * 0.72, h * 0.16)), tr_.darkened(0.2))
