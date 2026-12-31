extends RaMatchScreen
## Bomb Maze online (BombOnlineSim): 2-4 bombers, last one standing wins.
## Hold the d-pad to walk, tap the bomb button (arrow keys / Space).


func make_sim():
	return BombOnlineSim.new()


func build_controls(box: Control) -> void:
	super.build_controls(box)
	pad.action_label = "bomb"
	pad.action_color = game.color if game else Color("#ff8f4a")


func my_input() -> String:
	return "%d,%d" % [pad.dir, pad.presses]


func view_aspect() -> float:
	return float(BombOnlineSim.W) / float(BombOnlineSim.H)


func _uid_of_slot(slot: int) -> String:
	for p in roster:
		if int(p["slot"]) == slot:
			return str(p["uid"])
	return ""


func score_rows(view: Dictionary) -> Array:
	var rows: Array = []
	for p in view.get("players", []):
		if not bool(p["gone"]):
			rows.append({"uid": _uid_of_slot(int(p["slot"])), "score": int(p["score"]), "alive": bool(p["alive"])})
	return rows


func status_text(view: Dictionary) -> String:
	for p in view.get("players", []):
		if _uid_of_slot(int(p["slot"])) == me:
			if not bool(p["alive"]):
				return tr("Caught in a blast! Watch the others finish.")
			return tr("Bombs %d  ·  Fire %d  ·  Speed %d") % [int(p["cap"]), int(p["fire"]), int(p["speed"])]
	return ""


func draw_view(ci: CanvasItem, r: Rect2, v: Dictionary) -> void:
	var W := BombOnlineSim.W
	var H := BombOnlineSim.H
	var cs := r.size.x / float(W)
	var k := cs / float(BombOnlineSim.U)
	ci.draw_rect(r, Color("#2a6b3a"))
	var crates: Array = v.get("crates", [])
	for y in H:
		for x in W:
			var cr := Rect2(r.position + Vector2(x, y) * cs, Vector2(cs, cs))
			if (x + y) % 2 == 0:
				ci.draw_rect(cr, Color("#2f7541"))
			if x == 0 or y == 0 or x == W - 1 or y == H - 1 or (x % 2 == 0 and y % 2 == 0):
				ci.draw_rect(cr.grow(-1), Color("#5d6678"))
				ci.draw_rect(Rect2(cr.position + Vector2(2, 2), cr.size * Vector2(1, 0.3)), Color("#8a93a6"))
			elif y * W + x < crates.size() and crates[y * W + x]:
				ci.draw_rect(cr.grow(-2), Color("#b07a3c"))
				ci.draw_rect(cr.grow(-2), Color("#6e4520"), false, 2.0)
				ci.draw_line(cr.position + Vector2(3, 3), cr.end - Vector2(3, 3), Color("#6e4520"), 2.0)
	for pu in v.get("pups", []):
		var c: Vector2i = pu[0]
		var cr := Rect2(r.position + Vector2(c) * cs, Vector2(cs, cs)).grow(-cs * 0.12)
		ci.draw_rect(cr, Color("#1d2440"))
		ArcadeIcon.paint(ci, ["bomb", "bomb", "bolt", "right"][clampi(int(pu[1]), 0, 3)], cr.grow(-cs * 0.1), [Color.WHITE, Color("#ffd23c"), Color("#ff6a3c"), Color("#5ee3ff")][clampi(int(pu[1]), 0, 3)])
	for b in v.get("bombs", []):
		var c := r.position + (Vector2(b["cell"]) + Vector2(0.5, 0.55)) * cs
		var pulse := 1.0 + 0.08 * sin(_elapsed * 12.0)
		ci.draw_circle(c, cs * 0.36 * pulse, Color("#1a1a22"))
		ci.draw_circle(c - Vector2(cs, cs) * 0.12, cs * 0.08, Color(1, 1, 1, 0.5))
		ci.draw_line(c + Vector2(cs * 0.15, -cs * 0.3), c + Vector2(cs * 0.28, -cs * 0.45), Color("#d9b27a"), 3.0)
		ci.draw_circle(c + Vector2(cs * 0.3, -cs * 0.48), cs * 0.08, Color("#ffd23c") if int(b["fuse"]) % 6 < 3 else Color("#ff5a3c"))
	for c in v.get("flames", []):
		var cr := Rect2(r.position + Vector2(c) * cs, Vector2(cs, cs))
		ci.draw_rect(cr.grow(-cs * 0.05), Color("#ff7a1a"))
		ci.draw_rect(cr.grow(-cs * 0.25), Color("#ffe07a"))
	for p in v.get("players", []):
		if not bool(p["alive"]) or bool(p["gone"]):
			continue
		var c: Vector2 = r.position + (p["pos"] as Vector2) * k
		var col := RaRoom.color(int(p["slot"]))
		ci.draw_circle(c + Vector2(0, cs * 0.06), cs * 0.4, col.darkened(0.4))
		ci.draw_circle(c, cs * 0.38, col)
		ci.draw_circle(c - Vector2(0, cs * 0.05), cs * 0.24, Color("#ffe8d0"))
		var dv := Vector2(BombOnlineSim.DIRS[int(p["dir"])]) if int(p["dir"]) > 0 else Vector2.DOWN
		for sg in [-1.0, 1.0]:
			ci.draw_circle(c + Vector2(sg * cs * 0.09, -cs * 0.06) + dv * cs * 0.05, cs * 0.05, Color("#1a1a2e"))
		if bool(p["shield"]):
			ci.draw_arc(c, cs * 0.5, 0, TAU, 20, Color(0.6, 0.9, 1.0, 0.6), 2.0)
		if _uid_of_slot(int(p["slot"])) == me:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -cs * 0.62), c + Vector2(5, -cs * 0.62), c + Vector2(0, -cs * 0.48)]), Color.WHITE)
