extends RefCounted
## Custom Circus Jump shows: layout, share codes, saved slots, the world the
## game builds from a layout, and an offline autopilot that proves a show can
## be finished.
##
## A layout is a strip of up to COLS columns x ROWS height rows. Every cell has
## a terrain piece and an item (two parallel arrays of ROWS strings, COLS
## characters each). Row ROWS-1 is floor level; each row up is RH pixels higher.
##   terrain  .  nothing      =  platform (floor row: solid ground)
##            ~  moving platform (bobs up and down)
##            T  trampoline   -  tightrope
##   item     .  nothing      O  hoop (stands on a platform or tightrope)
##            ^  hazard (a pot on a platform, a bird on a tightrope)
##            *  star (anywhere)
## The show always opens on START_LEN px of floor and closes with a finish
## stretch of floor after the last used column.
##
## Share code: "CJ1-" + base64url([version, columns, rows, run-length pairs
## (count, terrain << 4 | item) column by column, fletcher16 hi, lo]).
## Saved slots: SaveManager section "circus_custom" = {slot, levels: {"1": {t, i}}}.
##
## The autopilot (solve) steps the game's own physics constants at 60 Hz and
## searches where to run, tap-jump, hold-jump, hop and super-bounce. It keeps
## safety margins around hazards and platform edges so its plan also works in
## the real game, where tests replay it with the shared circus_bot.

const PREFIX := "CJ1-"
const VERSION := 1
const COLS := 40
const ROWS := 6
const SLOTS := 6
const TERRAIN := [".", "=", "~", "T", "-"]
const ITEMS := [".", "O", "^", "*"]
const CW := 110.0          # column width (px)
const RH := 80.0           # row height (px)
const START_LEN := 360.0   # opening floor
const END_LEN := 700.0     # closing floor
const FINISH_IN := 260.0   # finish flag this far into the closing floor
const RUN_SPEED := 300.0
const HOOP_R := 90.0
const HOOP_RISE := 170.0   # hoop centre above its surface
const STAR_RISE := 60.0
const BOB_AMP := 30.0
const BOB_SPEED := 1.4

# Physics, mirrored from circus_game.gd (kept in step by a test).
const GRAVITY := 2200.0
const HOLD_GRAVITY := 1150.0
const JUMP_V := -760.0
const HOP_V := -700.0
const TRAMP_V := -640.0
const SUPER_V := -1020.0
const H_STAND := 84.0
const W_BODY := 44.0
const FALL_DEPTH := 420.0
const DT := 1.0 / 60.0
# Autopilot safety margins.
const HAZ_MARGIN := 6.0
const EDGE_MARGIN := 14.0
const STEP_PX := 10.0
const LATE_PX := 10.0      # a planned jump must also work this much later
const MAX_NODES := 20000


# --- layout ------------------------------------------------------------------

static func blank() -> Dictionary:
	var t: Array = []
	var i: Array = []
	for r in ROWS:
		t.append(".".repeat(COLS))
		i.append(".".repeat(COLS))
	return {"t": t, "i": i}


static func terrain_at(lay: Dictionary, c: int, r: int) -> String:
	return str(lay.t[r])[c]


static func item_at(lay: Dictionary, c: int, r: int) -> String:
	return str(lay.i[r])[c]


static func _set_char(rows: Array, c: int, r: int, ch: String) -> void:
	var s := str(rows[r])
	rows[r] = s.substr(0, c) + ch + s.substr(c + 1)


## True if an item may sit on this terrain (stars go anywhere; hoops and
## hazards need a platform or a tightrope under them).
static func item_fits(item: String, terrain: String) -> bool:
	if item == "." or item == "*":
		return true
	return terrain == "=" or terrain == "-"


## Paints one cell. Terrain brushes keep a fitting item; "." clears both.
## Returns false if nothing changed (or the item can't go there).
static func paint(lay: Dictionary, c: int, r: int, brush: String) -> bool:
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return false
	var t := terrain_at(lay, c, r)
	var it := item_at(lay, c, r)
	if brush == ".":
		if t == "." and it == ".":
			return false
		_set_char(lay.t, c, r, ".")
		_set_char(lay.i, c, r, ".")
		return true
	if brush in TERRAIN:
		if t == brush:
			return false
		_set_char(lay.t, c, r, brush)
		if not item_fits(it, brush):
			_set_char(lay.i, c, r, ".")
		return true
	if brush in ITEMS:
		if it == brush or not item_fits(brush, t):
			return false
		_set_char(lay.i, c, r, brush)
		return true
	return false


## Number of columns in use (last non-empty column + 1).
static func used_cols(lay: Dictionary) -> int:
	var n := 0
	for r in ROWS:
		for c in COLS:
			if terrain_at(lay, c, r) != "." or item_at(lay, c, r) != ".":
				n = maxi(n, c + 1)
	return n


static func piece_count(lay: Dictionary) -> int:
	var n := 0
	for r in ROWS:
		for c in COLS:
			n += int(terrain_at(lay, c, r) != ".") + int(item_at(lay, c, r) != ".")
	return n


static func star_count(lay: Dictionary) -> int:
	var n := 0
	for r in ROWS:
		n += str(lay.i[r]).count("*")
	return n


## A layout normalised to COLS x ROWS (pads or cuts what it is given).
static func normalized(lay: Dictionary) -> Dictionary:
	var out := blank()
	for r in ROWS:
		for key in ["t", "i"]:
			var src: Array = lay.get(key, [])
			var s: String = str(src[r]) if r < src.size() else ""
			s = (s + ".".repeat(COLS)).substr(0, COLS)
			out[key][r] = s
	return out


# --- share codes ---------------------------------------------------------------

static func encode(lay: Dictionary) -> String:
	var n := maxi(1, used_cols(lay))
	var vals: Array = []
	for c in n:
		for r in ROWS:
			vals.append((maxi(0, TERRAIN.find(terrain_at(lay, c, r))) << 4) | maxi(0, ITEMS.find(item_at(lay, c, r))))
	var b := PackedByteArray([VERSION, n, ROWS])
	var k := 0
	while k < vals.size():
		var run := 1
		while k + run < vals.size() and vals[k + run] == vals[k] and run < 255:
			run += 1
		b.append(run)
		b.append(vals[k])
		k += run
	var ck := _fletcher(b)
	b.append((ck >> 8) & 0xff)
	b.append(ck & 0xff)
	return PREFIX + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


## The layout in a share code, or {} if the code is not a valid show.
static func decode(code: String) -> Dictionary:
	code = code.strip_edges().replace(" ", "").replace("\n", "")
	if not code.begins_with(PREFIX):
		return {}
	var body := code.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	if body.is_empty() or not _b64_ok(body):
		return {}
	while body.length() % 4 != 0:
		body += "="
	var b := Marshalls.base64_to_raw(body)
	if b.size() < 7 or b[0] != VERSION or b[2] != ROWS:
		return {}
	var n := int(b[1])
	if n < 1 or n > COLS or (b.size() - 5) % 2 != 0:
		return {}
	if _fletcher(b.slice(0, b.size() - 2)) != ((int(b[b.size() - 2]) << 8) | int(b[b.size() - 1])):
		return {}
	var vals: Array = []
	for k in range(3, b.size() - 2, 2):
		var run := int(b[k])
		if run < 1:
			return {}
		for j in run:
			vals.append(int(b[k + 1]))
	if vals.size() != n * ROWS:
		return {}
	var lay := blank()
	for idx in vals.size():
		var v: int = vals[idx]
		var ti := (v >> 4) & 0xf
		var ii := v & 0xf
		if ti >= TERRAIN.size() or ii >= ITEMS.size() or not item_fits(ITEMS[ii], TERRAIN[ti]):
			return {}
		_set_char(lay.t, idx / ROWS, idx % ROWS, TERRAIN[ti])
		_set_char(lay.i, idx / ROWS, idx % ROWS, ITEMS[ii])
	return lay


static func _b64_ok(s: String) -> bool:
	const OK := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="
	for ch in s:
		if not ch in OK:
			return false
	return true


static func _fletcher(b: PackedByteArray) -> int:
	var s1 := 0
	var s2 := 0
	for v in b:
		s1 = (s1 + v) % 255
		s2 = (s2 + s1) % 255
	return (s2 << 8) | s1


# --- saved slots ---------------------------------------------------------------

static func _data() -> Dictionary:
	var d := SaveManager.section("circus_custom")
	if not d.has("levels"):
		d["levels"] = {}
	if not d.has("slot"):
		d["slot"] = 1
	return d


static func current_slot() -> int:
	return clampi(SaveManager.as_int(_data().slot, 1), 1, SLOTS)


static func set_slot(n: int) -> void:
	_data().slot = clampi(n, 1, SLOTS)
	SaveManager.mark_dirty()


static func load_slot(n: int) -> Dictionary:
	var raw = _data().levels.get(str(n), {})
	return normalized(raw if raw is Dictionary else {})


static func save_slot(n: int, lay: Dictionary) -> void:
	_data().levels[str(n)] = {"t": lay.t.duplicate(), "i": lay.i.duplicate()}
	SaveManager.mark_dirty()


static func has_slot(n: int) -> bool:
	return piece_count(load_slot(n)) > 0


# --- world ---------------------------------------------------------------------

static func col_x(c: int) -> float:
	return START_LEN + c * CW


## Surface height of a row (gy = floor line).
static func row_y(r: int, gy: float) -> float:
	return gy - (ROWS - 1 - r) * RH


static func _surf(x0: float, x1: float, y: float, kind: String) -> Dictionary:
	return {"x0": x0, "x1": x1, "y": y, "kind": kind, "base_y": y, "base_x": x0, "amp": 0.0, "axis": 0, "speed": 0.0, "phase": 0.0}


## The playable world: {surfaces, hazards, stars, finish_x, start_x}, in the
## same dictionary shapes circus_game.gd uses for its acts.
static func world(lay: Dictionary, gy: float) -> Dictionary:
	var n := used_cols(lay)
	var surfaces: Array[Dictionary] = []
	var hazards: Array[Dictionary] = []
	var stars: Array[Vector2] = []
	surfaces.append(_surf(0.0, START_LEN, gy, "ground"))
	for r in ROWS:
		var y := row_y(r, gy)
		var c := 0
		while c < n:
			var t := terrain_at(lay, c, r)
			if t == ".":
				c += 1
				continue
			var c1 := c
			while c1 + 1 < n and terrain_at(lay, c1 + 1, r) == t:
				c1 += 1
			var kind: String = {"=": "ground" if r == ROWS - 1 else "platform", "~": "platform", "T": "tramp", "-": "rope"}[t]
			var s := _surf(col_x(c), col_x(c1 + 1), y, kind)
			if t == "~":
				s.axis = 1
				s.amp = BOB_AMP
				s.speed = BOB_SPEED
				s.phase = c * 0.7 + r
			surfaces.append(s)
			c = c1 + 1
	for c in n:
		for r in ROWS:
			var it := item_at(lay, c, r)
			if it == ".":
				continue
			var y := row_y(r, gy)
			var cx := col_x(c) + CW * 0.5
			match it:
				"O":
					hazards.append({"kind": "hoop", "x": cx, "y": y - HOOP_RISE, "r": HOOP_R, "vx": 0.0})
				"^":
					if terrain_at(lay, c, r) == "-":
						hazards.append({"kind": "bird", "x": cx, "y": y - 26.0, "vx": 0.0, "phase": 0.0})
					else:
						hazards.append({"kind": "pot", "x": cx, "y": y, "w": 46.0, "h": 44.0, "vx": 0.0})
				"*":
					stars.append(Vector2(cx, y - STAR_RISE))
	var end_x := col_x(n)
	surfaces.append(_surf(end_x, end_x + END_LEN, gy, "ground"))
	return {"surfaces": surfaces, "hazards": hazards, "stars": stars, "finish_x": end_x + FINISH_IN, "start_x": 120.0}


# --- autopilot -----------------------------------------------------------------

## Checks a layout: {ok, reason, plan, stars, reached}. plan is a list of
## {k: "jump", x, hold, rope} and {k: "bounce", n, super} events for circus_bot.
static func check(lay: Dictionary) -> Dictionary:
	if piece_count(lay) == 0:
		return {"ok": false, "reason": "Empty show: paint some platforms first", "plan": [], "stars": 0, "reached": 0}
	var res := solve(lay)
	if res.ok:
		res["reason"] = "Playable: the autopilot reached the finish"
	else:
		res["reason"] = "Not passable: the autopilot got stuck near column %d" % (int(res.reached) + 1)
	return res


static func _y_at(s: Dictionary, t: float) -> float:
	if int(s.axis) == 1:
		return float(s.base_y) + sin(t * float(s.speed) + float(s.phase)) * float(s.amp)
	return float(s.y)


## One 60 Hz step of the performer, in the same order as circus_game._game_update.
## Returns "" (keep going), "fail", "finish", "land" (on a solid surface) or
## "tramp" (feet on a trampoline: the caller picks the bounce).
static func _step(w: Dictionary, s: Dictionary) -> String:
	s.t += DT
	s.px += RUN_SPEED * DT
	var surfs: Array = w.surfaces
	var out := ""
	if s.on != -1:
		var sf: Dictionary = surfs[s.on]
		if s.px < sf.x0 - W_BODY * 0.3 or s.px > sf.x1 + W_BODY * 0.3:
			s.on = -1
		else:
			s.py = _y_at(sf, s.t)
			s.vy = 0.0
	if s.on == -1:
		var g := HOLD_GRAVITY if (s.hold and s.vy < 0.0 and not s.tf) else GRAVITY
		var prev: float = s.py
		s.vy += g * DT
		s.py += s.vy * DT
		if s.vy > 0.0:
			for i in surfs.size():
				var s2: Dictionary = surfs[i]
				var y := _y_at(s2, s.t)
				if prev <= y + 1.0 and s.py >= y:
					var lo: float = s2.x0 - W_BODY * 0.3
					var hi: float = s2.x1 + W_BODY * 0.3
					var from_above := prev < y - 0.5    # a real fall, not a step off a ledge
					if s.px >= lo and s.px <= hi:
						if from_above and (s.px < lo + EDGE_MARGIN or s.px > hi - EDGE_MARGIN):
							if not _edge_is_joined(surfs, i, s.px, y):
								return "fail"     # too close to an edge to trust
						s.py = y
						if s2.kind == "tramp":
							s.bounce_on = i
							out = "tramp"
						else:
							s.on = i
							s.vy = 0.0
							s.tf = false
							out = "land"
						break
					elif from_above and s.px >= lo - EDGE_MARGIN and s.px <= hi + EDGE_MARGIN:
						return "fail"             # a near miss of an edge: too close to call
	if s.py > float(w.gy) + FALL_DEPTH:
		return "fail"
	if _hits(w, s):
		return "fail"
	if s.px >= float(w.finish_x):
		return "finish"
	return out


## Two pieces of the same height touching end to end act as one long surface,
## so a landing at their seam is safe.
static func _edge_is_joined(surfs: Array, i: int, px: float, y: float) -> bool:
	for j in surfs.size():
		if j == i:
			continue
		var o: Dictionary = surfs[j]
		if int(o.axis) == 1 or int(surfs[i].axis) == 1 or absf(float(o.y) - y) > 0.5 or o.kind == "tramp" or surfs[i].kind == "tramp":
			continue
		if absf(float(o.x0) - float(surfs[i].x1)) < 1.0 or absf(float(o.x1) - float(surfs[i].x0)) < 1.0:
			if px >= float(o.x0) - W_BODY * 0.3 - EDGE_MARGIN and px <= float(o.x1) + W_BODY * 0.3 + EDGE_MARGIN:
				return true
	return false


static func _hits(w: Dictionary, s: Dictionary) -> bool:
	var br := Rect2(Vector2(s.px - W_BODY * 0.5, s.py - H_STAND), Vector2(W_BODY, H_STAND)).grow(-4 + HAZ_MARGIN)
	for h in w.hazards:
		if absf(float(h.x) - s.px) > 160.0:
			continue
		match h.kind:
			"hoop":
				for rim in [Vector2(h.x, h.y - h.r), Vector2(h.x, h.y + h.r)]:
					if _circle_hits(rim, 12.0, br):
						return true
			"pot":
				if Rect2(Vector2(h.x - h.w * 0.5, h.y - h.h), Vector2(h.w, h.h)).intersects(br):
					return true
			"bird":
				var by: float = h.y + sin(s.t * 3.0 + h.phase) * 6.0
				if _circle_hits(Vector2(h.x, by), 22.0, br):
					return true
	return false


static func _circle_hits(c: Vector2, r: float, rect: Rect2) -> bool:
	var cx := clampf(c.x, rect.position.x, rect.end.x)
	var cy := clampf(c.y, rect.position.y, rect.end.y)
	return c.distance_to(Vector2(cx, cy)) < r


## Runs the performer until the next decision (landed, about to bounce,
## finished or failed). max_px stops a plain run early (a running "step").
static func _advance(w: Dictionary, s: Dictionary, max_px := INF) -> String:
	for k in 600:
		var r := _step(w, s)
		if r != "" or (s.on != -1 and s.px >= max_px):
			return r if r != "" else "step"
	return "fail"


static func _copy(s: Dictionary) -> Dictionary:
	return s.duplicate()


## Depth-first search over runs, jumps and bounces (see check()).
static func solve(lay: Dictionary) -> Dictionary:
	var w := world(lay, 0.0)
	w["gy"] = 0.0
	var surfs: Array = w.surfaces
	var start := {"px": 120.0, "py": 0.0, "vy": 0.0, "on": 0, "t": 0.0, "tf": false, "hold": false, "bounce_on": -1, "bounces": 0, "stars": 0}
	# Node: {s, kind: "ground" | "tramp", plan: [...]}
	# Ground nodes are expanded lazily: first just keep running (phase 0);
	# jumps from that spot are only tried if everything after it fails (phase 1).
	var stack: Array = [{"s": start, "kind": "ground", "plan": [], "phase": 0}]
	var seen := {}
	var nodes := 0
	var best_x := 120.0
	while not stack.is_empty() and nodes < MAX_NODES:
		var node: Dictionary = stack.pop_back()
		var s: Dictionary = node.s
		var children: Array = []
		if int(node.get("phase", 0)) == 0:
			var key := "%s|%d|%d|%d" % [node.kind, int(s.on if node.kind == "ground" else s.bounce_on), int(round(s.px / 5.0)), int(round(s.py / 10.0))]
			if seen.has(key):
				continue
			seen[key] = true
			nodes += 1
			best_x = maxf(best_x, s.px)
		if node.kind == "tramp":
			for sup in [false, true]:
				var s2 := _copy(s)
				s2.vy = SUPER_V if sup else TRAMP_V
				s2.on = -1
				s2.tf = true
				s2.hold = false
				s2.bounces = int(s.bounces) + 1
				var plan2: Array = node.plan.duplicate()
				plan2.append({"k": "bounce", "n": s2.bounces, "super": sup})
				children.append(_follow(w, s2, plan2))
		elif int(node.get("phase", 0)) == 0:
			stack.append({"s": s, "kind": "ground", "plan": node.plan, "phase": 1})
			var r := _copy(s)
			var rr := _advance(w, r, s.px + STEP_PX)
			children.append(_wrap(r, rr, node.plan.duplicate()))
		else:
			var on_rope: bool = surfs[s.on].kind == "rope"
			for hold in [true, false]:
				var a := _copy(s)
				var late := _copy(s)
				var ra := _jump(w, a, hold, on_rope)
				var rl := "fail"
				if _advance(w, late, s.px + LATE_PX) == "step":
					rl = _jump(w, late, hold, on_rope)
				if ra == "fail" or rl == "fail":
					continue
				if ra != rl or (ra == "land" and a.on != late.on):
					continue
				var plan3: Array = node.plan.duplicate()
				plan3.append({"k": "jump", "x": s.px, "hold": hold, "rope": on_rope})
				children.append(_wrap(a, ra, plan3))
		for ch in children:
			if ch.kind == "finish":
				return {"ok": true, "plan": ch.plan, "nodes": nodes, "reached": used_cols(lay), "stars": star_count(lay)}
			if ch.kind != "fail":
				stack.append(ch)
	var reached := clampi(int((best_x - START_LEN) / CW), 0, maxi(0, used_cols(lay) - 1))
	return {"ok": false, "plan": [], "nodes": nodes, "reached": reached, "stars": star_count(lay)}


static func _jump(w: Dictionary, s: Dictionary, hold: bool, rope: bool) -> String:
	s.vy = HOP_V if rope else JUMP_V
	s.on = -1
	s.tf = false
	s.hold = hold
	return _advance(w, s)


static func _follow(w: Dictionary, s: Dictionary, plan: Array) -> Dictionary:
	return _wrap(s, _advance(w, s), plan)


static func _wrap(s: Dictionary, r: String, plan: Array) -> Dictionary:
	match r:
		"finish":
			return {"kind": "finish", "plan": plan}
		"tramp":
			return {"kind": "tramp", "s": s, "plan": plan}
		"land", "step":
			s.hold = false
			return {"kind": "ground", "s": s, "plan": plan, "phase": 0}
	return {"kind": "fail"}
