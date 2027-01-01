extends RaMatchScreen
## Snake Evolution online arena (SnakeArenaSim): 2-6 players, 2 minutes,
## most points wins. Swipe on the arena or use the d-pad / arrow keys.

var turns := 0
var hist := [0, 0]
var _swipe_from := Vector2.ZERO
var _swiping := false


func make_sim():
	return SnakeArenaSim.new()


func build_controls(box: Control) -> void:
	super.build_controls(box)
	pad.turned.connect(_turn)
	board.gui_input.connect(_board_input)
	board.mouse_filter = Control.MOUSE_FILTER_STOP


func _turn(d: int) -> void:
	turns += 1
	hist = [hist[1], d]


func _board_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_swiping = e.pressed
		_swipe_from = e.position
	elif e is InputEventScreenDrag and _swiping:
		var v: Vector2 = e.position - _swipe_from
		if v.length() > 36.0:
			_turn((2 if v.x > 0 else 4) if absf(v.x) > absf(v.y) else (3 if v.y > 0 else 1))
			_swipe_from = e.position


func my_input() -> String:
	return "%d:%d%d" % [turns, hist[0], hist[1]]


func _uid_of_slot(slot: int) -> String:
	for p in roster:
		if int(p["slot"]) == slot:
			return str(p["uid"])
	return ""


func score_rows(view: Dictionary) -> Array:
	var rows: Array = []
	for s in view.get("snakes", []):
		if not bool(s["gone"]):
			rows.append({"uid": _uid_of_slot(int(s["slot"])), "score": int(s["score"]), "alive": bool(s["alive"])})
	return rows


func status_text(view: Dictionary) -> String:
	for s in view.get("snakes", []):
		if _uid_of_slot(int(s["slot"])) == me:
			if not bool(s["alive"]):
				return tr("Crashed! Back in a moment...")
			if bool(s["ghost"]):
				return tr("Ghost: you can pass through snakes for a moment")
	return tr("Eat to grow. Make others bump into you for +5.")


func draw_view(ci: CanvasItem, r: Rect2, v: Dictionary) -> void:
	var W := SnakeArenaSim.W
	var cs := r.size.x / float(W)
	ci.draw_rect(r, Color("#111833"))
	for k in range(0, W + 1, 4):
		ci.draw_line(r.position + Vector2(k * cs, 0), r.position + Vector2(k * cs, r.size.y), Color(1, 1, 1, 0.04), 1.0)
		ci.draw_line(r.position + Vector2(0, k * cs), r.position + Vector2(r.size.x, k * cs), Color(1, 1, 1, 0.04), 1.0)
	ci.draw_rect(r, Color(game.color if game else Color.WHITE, 0.7), false, 4.0)
	var P := func(c: Vector2) -> Vector2: return r.position + (c + Vector2(0.5, 0.5)) * cs
	for fd in v.get("food", []):
		var c: Vector2i = fd[0]
		if int(fd[1]) >= 3:
			RaEmote.paint(ci, 5, Rect2(P.call(Vector2(c)) - Vector2(cs, cs) * 0.6, Vector2(cs, cs) * 1.2))
		else:
			ci.draw_circle(P.call(Vector2(c)), cs * 0.32, Color("#5ee38a"))
	var nxt: Dictionary = v.get("next", {})
	var f := float(v.get("f", 0.0))
	var next_by_slot := {}
	for s in nxt.get("snakes", []):
		next_by_slot[int(s["slot"])] = s
	for s in v.get("snakes", []):
		var body: Array = s["body"]
		if not bool(s["alive"]) or body.is_empty():
			continue
		var col := RaRoom.color(int(s["slot"]))
		if bool(s["ghost"]):
			col.a = 0.4
		var pts: Array = []
		for c in body:
			pts.append(Vector2(c))
		# slide toward the next frame: head moves forward, tail follows
		var ns: Dictionary = next_by_slot.get(int(s["slot"]), {})
		if not ns.is_empty() and bool(ns["alive"]) and not (ns["body"] as Array).is_empty():
			var nh := Vector2(ns["body"][0])
			if nh.distance_to(pts[0]) <= 1.01:
				pts.push_front(pts[0].lerp(nh, f))
				if (ns["body"] as Array).size() <= body.size() and pts.size() > 2:
					pts[-1] = pts[-1].lerp(pts[-2], f)
		var wid := cs * 0.78
		for k in range(pts.size() - 1, 0, -1):
			if pts[k].distance_to(pts[k - 1]) <= 1.01:
				ci.draw_line(P.call(pts[k]), P.call(pts[k - 1]), col.darkened(0.15 if k % 2 == 0 else 0.0), wid)
			ci.draw_circle(P.call(pts[k]), wid * 0.5, col.darkened(0.15 if k % 2 == 0 else 0.0))
		var hp: Vector2 = P.call(pts[0])
		ci.draw_circle(hp, cs * 0.5, col)
		var dv := Vector2(SnakeArenaSim.DIRS[int(s["dir"])])
		var side := Vector2(-dv.y, dv.x)
		for sg in [-1.0, 1.0]:
			var e: Vector2 = hp + dv * cs * 0.18 + side * cs * 0.2 * sg
			ci.draw_circle(e, cs * 0.14, Color.WHITE)
			ci.draw_circle(e + dv * cs * 0.05, cs * 0.07, Color("#1a1a2e"))
		if _uid_of_slot(int(s["slot"])) == me:
			ci.draw_arc(hp, cs * 0.75, 0, TAU, 20, Color(1, 1, 1, 0.7), 2.0)
