extends RaMatchScreen
## Brick Breaker online Versus (BrickVersusSim): the same wall for both
## players; cleared rows send garbage rows to the other wall. Drag on the
## field (or hold left / right) to move the paddle.

var target := 50.0
var _dragging := false


func make_sim():
	var s := BrickVersusSim.new()
	s.me = me
	return s


func _ready() -> void:
	super._ready()
	for b in bots:
		bot_sims[b].me = b
	if not preview:
		var start_at := float(RaRoom.state(Online.room.room).get("startAt", 0))
		if start_at > 0.0:
			sim.countdown = clampf((start_at + 3500.0 - Online.room.server_now()) / 1000.0, 0.5, 4.0)


func build_controls(box: Control) -> void:
	super.build_controls(box)
	box.custom_minimum_size.y = 220
	board.gui_input.connect(_board_input)
	board.mouse_filter = Control.MOUSE_FILTER_STOP


func _board_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_dragging = e.pressed
		if e.pressed:
			_to(e.position.x)
	elif e is InputEventScreenDrag and _dragging:
		_to(e.position.x)


func _to(x: float) -> void:
	var r := board_rect(view_aspect())
	target = clampf((x - r.position.x) / r.size.x * BrickVersusSim.FW, 0.0, BrickVersusSim.FW)


func my_input() -> String:
	if pad.dir == 2:
		target = minf(BrickVersusSim.FW, target + 2.2)
	elif pad.dir == 4:
		target = maxf(0.0, target - 2.2)
	return "%.1f" % target


func current_view() -> Dictionary:
	return sim.view()


func view_aspect() -> float:
	return BrickVersusSim.FW / BrickVersusSim.FH


func score_rows(v: Dictionary) -> Array:
	var rows: Array = [{"uid": me, "score": int(v.get("bricks", 0)), "alive": not bool(v.get("out", false))}]
	for p in roster:
		if p["uid"] != me:
			var o: Dictionary = sim.others.get(p["uid"], {})
			rows.append({"uid": p["uid"], "score": int(o.get("left", sim.bricks_left())), "alive": not bool(o.get("out", false))})
	return rows


func status_text(v: Dictionary) -> String:
	if float(v.get("countdown", 0)) > 0.0:
		return tr("Get ready...")
	if bool(v.get("out", false)):
		return tr("Out! Your wall reached the line or the balls ran out.")
	if bool(v.get("finished", false)):
		return tr("Wall cleared!")
	return tr("Bricks left: %d. Clear whole rows to send them to the other wall. Balls: %d") % [int(v.get("bricks", 0)), int(v.get("lives", 0))]


func draw_view(ci: CanvasItem, r: Rect2, v: Dictionary) -> void:
	var k := r.size.x / BrickVersusSim.FW
	ci.draw_rect(r, Color("#161b36"))
	var dy := r.position.y + BrickVersusSim.DANGER_Y * k
	for i in 12:
		var x := r.position.x + i * r.size.x / 12.0
		ci.draw_line(Vector2(x, dy), Vector2(x + r.size.x / 24.0, dy), Color("#ff5a7a"), 3.0)
	var pal := [Color("#ff5a7a"), Color("#ffc93c"), Color("#5ee38a"), Color("#3ad1c8"), Color("#6c8cff"), Color("#b46cff")]
	var rows: Array = v.get("rows", [])
	for ri in rows.size():
		var row: Dictionary = rows[ri]
		for c in BrickVersusSim.COLS:
			var hp := int(row["cells"][c])
			if hp <= 0:
				continue
			var br: Rect2 = sim.brick_rect(ri, c)
			var rr := Rect2(r.position + br.position * k, br.size * k).grow(-1.5)
			var col: Color = Color("#8d97a8") if row["garbage"] else pal[(ri + c / 3) % pal.size()]
			ci.draw_rect(rr, col if hp == 1 else col.darkened(0.3))
			ci.draw_rect(Rect2(rr.position, Vector2(rr.size.x, rr.size.y * 0.3)), Color(1, 1, 1, 0.25))
			if hp > 1:
				ci.draw_rect(rr, Color.WHITE, false, 2.0)
	var pc := Vector2(r.position.x + float(v.get("paddle", 50.0)) * k, r.position.y + BrickVersusSim.PADDLE_Y * k)
	var pw := BrickVersusSim.PADDLE_W * k
	ci.draw_rect(Rect2(pc - Vector2(pw * 0.5, 0), Vector2(pw, 3.0 * k)), game.color if game else Color("#ff8f4a"))
	if not bool(v.get("out", false)):
		ci.draw_circle(r.position + (v.get("ball", Vector2.ZERO) as Vector2) * k, BrickVersusSim.BALL_R * k, Color.WHITE)
	# the other wall, small, top right: how far down it reaches and what's left
	# below the red line on the right, where no brick ever is
	var bx := Rect2(Vector2(r.end.x - r.size.x * 0.26 - 6, r.position.y + r.size.y * 0.64), Vector2(r.size.x * 0.26, r.size.y * 0.2))
	ci.draw_rect(bx, Color(0, 0, 0, 0.45))
	for uid in sim.others.keys():
		var o: Dictionary = sim.others[uid]
		var col := RaRoom.color(slot_of(uid))
		var h := bx.size.y * clampf(float(o["depth"]) / BrickVersusSim.FH, 0.0, 1.0)
		ci.draw_rect(Rect2(bx.position + Vector2(6, 6), Vector2(bx.size.x - 12, h)), Color(col, 0.75))
		ci.draw_line(Vector2(bx.position.x, bx.position.y + bx.size.y * BrickVersusSim.DANGER_Y / BrickVersusSim.FH), Vector2(bx.end.x, bx.position.y + bx.size.y * BrickVersusSim.DANGER_Y / BrickVersusSim.FH), Color("#ff5a7a"), 2.0)
		ci.draw_string(ThemeDB.fallback_font, bx.position + Vector2(0, bx.size.y - 8), "%d" % int(o["left"]), HORIZONTAL_ALIGNMENT_CENTER, bx.size.x, 26, Color.WHITE)
	ci.draw_rect(bx, Color(1, 1, 1, 0.3), false, 2.0)
	var cd := float(v.get("countdown", 0.0))
	if cd > 0.0:
		ci.draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.position.y + r.size.y * 0.55), str(int(ceil(cd))), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 120, Color.WHITE)
