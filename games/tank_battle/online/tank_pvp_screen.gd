extends RaMatchScreen
## Mini Tank Battle online PvP (TankPvpSim): 1v1 or 2v2, 3 lives each, 3
## minutes. Hold the d-pad to drive, tap the fire button (arrow keys / Space).


func make_sim():
	return TankPvpSim.new()


func build_controls(box: Control) -> void:
	super.build_controls(box)
	pad.action_label = "bolt"
	pad.action_color = game.color if game else Color("#ff8f4a")


func my_input() -> String:
	return "%d,%d" % [pad.dir, pad.presses]


func _uid_of_slot(slot: int) -> String:
	for p in roster:
		if int(p["slot"]) == slot:
			return str(p["uid"])
	return ""


func score_rows(view: Dictionary) -> Array:
	var rows: Array = []
	for t in view.get("tanks", []):
		if not bool(t["gone"]):
			rows.append({"uid": _uid_of_slot(int(t["slot"])), "score": int(t["kills"]), "alive": int(t["lives"]) > 0 or bool(t["alive"])})
	return rows


func status_text(view: Dictionary) -> String:
	for t in view.get("tanks", []):
		if _uid_of_slot(int(t["slot"])) == me:
			if not bool(t["alive"]):
				return tr("Hit! Back in a moment...") if int(t["lives"]) > 0 else tr("Out of lives. Cheer your team on!")
	var lives := 0
	for t in view.get("tanks", []):
		if _uid_of_slot(int(t["slot"])) == me:
			lives = int(t["lives"])
	if sim.teams:
		return tr("Lives %d. Team A (bottom) vs Team B (top), no friendly fire.") % lives
	return tr("Lives %d. Most hits after 3 minutes wins.") % lives


func draw_view(ci: CanvasItem, r: Rect2, v: Dictionary) -> void:
	var N := TankPvpSim.N
	var ts := r.size.x / float(N)
	var k := ts / float(TankPvpSim.U)
	ci.draw_rect(r, Color("#151a2c"))
	var bricks: Array = v.get("bricks", [])
	var grass: Array = []
	for y in N:
		for x in N:
			var i := y * N + x
			var tr_ := Rect2(r.position + Vector2(x, y) * ts, Vector2(ts, ts))
			match int(sim.tiles[i]):
				TankPvpSim.BRICK:
					if i < bricks.size() and bricks[i]:
						ci.draw_rect(tr_.grow(-1), Color("#b8532e"))
						for row in 4:
							var yy := tr_.position.y + (row + 0.5) * ts / 4.0
							ci.draw_line(Vector2(tr_.position.x, yy), Vector2(tr_.end.x, yy), Color("#6e2c16"), 2.0)
				TankPvpSim.STEEL:
					ci.draw_rect(tr_.grow(-1), Color("#8d97a8"))
					ci.draw_rect(tr_.grow(-ts * 0.22), Color("#c3cbd6"))
				TankPvpSim.WATER:
					ci.draw_rect(tr_, Color("#1f5fc2"))
					var wv := sin(_elapsed * 3.0 + x + y) * ts * 0.08
					ci.draw_line(tr_.position + Vector2(ts * 0.15, ts * 0.5 + wv), tr_.position + Vector2(ts * 0.85, ts * 0.5 - wv), Color("#6fa8ff"), 2.0)
				TankPvpSim.GRASS:
					grass.append(tr_)
	for t in v.get("tanks", []):
		if not bool(t["alive"]) or bool(t["gone"]):
			continue
		var p: Vector2 = r.position + (t["pos"] as Vector2) * k
		var sz := TankPvpSim.TANK * k
		var col := RaRoom.color(int(t["slot"]))
		var c := p + Vector2(sz, sz) * 0.5
		var dv := Vector2(TankPvpSim.DIRS[int(t["dir"])])
		var side := Vector2(-dv.y, dv.x)
		# tracks, hull, turret, barrel
		for sg in [-1.0, 1.0]:
			var tc: Vector2 = c + side * sz * 0.38 * sg
			ci.draw_rect(Rect2(tc - (dv.abs() * sz * 0.5 + side.abs() * sz * 0.12), dv.abs() * sz + side.abs() * sz * 0.24), Color("#2a2a35"))
		ci.draw_rect(Rect2(c - Vector2(sz, sz) * 0.3, Vector2(sz, sz) * 0.6), col)
		ci.draw_circle(c, sz * 0.2, col.lightened(0.25))
		ci.draw_line(c, c + dv * sz * 0.55, col.lightened(0.25), sz * 0.14)
		if sim.teams:
			ci.draw_arc(c, sz * 0.62, 0, TAU, 20, Tokens.SECONDARY if int(t["team"]) == 0 else Tokens.ACCENT, 2.0)
		if bool(t["shield"]):
			ci.draw_arc(c, sz * 0.72, 0, TAU, 24, Color(0.6, 0.9, 1.0, 0.5 + 0.4 * sin(_elapsed * 10.0)), 3.0)
		if _uid_of_slot(int(t["slot"])) == me:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -sz * 0.8), c + Vector2(6, -sz * 0.8), c + Vector2(0, -sz * 0.62)]), Color.WHITE)
	for b in v.get("bullets", []):
		ci.draw_circle(r.position + (b["pos"] as Vector2) * k, maxf(3.0, ts * 0.09), Color("#fff3a0"))
	for g in grass:
		ci.draw_rect(g, Color("#2f8f3c", 0.85))
		for j in 3:
			ci.draw_circle(g.position + Vector2(g.size.x * (0.25 + 0.25 * j), g.size.y * (0.3 + 0.2 * (j % 2))), g.size.x * 0.16, Color("#49b357", 0.9))
	ci.draw_rect(r, Color(game.color if game else Color.WHITE, 0.6), false, 3.0)
