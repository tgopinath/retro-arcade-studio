extends RefCounted
## Brick Breaker "Level of the day": one generated wall per calendar date, the
## same on every device (seeded from the date with a stable hash, not the
## engine's hash()). Every candidate wall goes through check(); a wall that
## fails is thrown away and the next sub-seed is tried, so the level everyone
## gets has passed the same checks:
##   * every breakable brick can be reached by the ball (no brick sealed off
##     behind steel; flood fill from the open space under the wall)
##   * no steel on sliding rows, at most a quarter steel, a handful of bombs
##   * enough bricks to be a real level, at least 3 kinds of breakable brick
##   * the bottom row has a breakable brick, so the first shot hits something
## The wall gets a little tougher from Monday to Sunday.
##
## Save: section "brick_lotd" = {"date": "YYYY-MM-DD", "stars": int, "paid": bool, "best": int}

const Codes := preload("res://games/brick_breaker/brick_codes.gd")
const MODE := "lotd"
const COLS := 10
const MAX_TRIES := 64
const REWARD := 60
const MIN_BRICKS := 18
const MAX_BRICKS := 100
const MAX_BOMBS := 10
const NAMES := ["Monday warm-up", "Tuesday tumble", "Wednesday wall", "Thursday thunder", "Friday fortress", "Saturday showdown", "Sunday summit"]


static func seed_for(date: String) -> int:
	return WeekClock.stable_hash("bb-lotd@" + date)


## The level for a date: {date, title, rows, seed, tries, report}. Deterministic.
static func level_for(date := "") -> Dictionary:
	if date == "":
		date = Daily.today()
	var base := seed_for(date)
	var d := WeekClock.weekday(date) / 6.0
	for k in MAX_TRIES:
		var s := (base + k * 7919) & 0x7fffffff
		var rows := generate(s, d)
		var rep := check(rows)
		if rep.ok:
			return {"date": date, "title": NAMES[WeekClock.weekday(date)], "rows": rows, "seed": s, "tries": k + 1, "report": rep}
	# Never seen in testing (730 days all pass within a few tries), but stay safe.
	var fb := BrickLevels.rows(3)
	return {"date": date, "title": NAMES[WeekClock.weekday(date)], "rows": fb, "seed": base, "tries": MAX_TRIES + 1, "report": check(fb)}


## One candidate wall from a seed. d (0..1) is the day's toughness.
static func generate(s: int, d: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var n_rows := rng.randi_range(6, 9) + int(round(d * 2.0))
	var pattern := rng.randi_range(0, 19)
	var mirror := rng.randf() < 0.75
	var out: Array = []
	for r in n_rows:
		var moving := r % 2 == 1 and rng.randf() < 0.1 + 0.2 * d
		var cells: Array = []
		cells.resize(COLS)
		cells.fill(".")
		var width := COLS / 2 if mirror else COLS
		for c in width:
			if not BrickLevels._mask(pattern, c, r, n_rows):
				continue
			var roll := rng.randf()
			var ch := "1"
			if roll < 0.03 + 0.05 * d and not moving:
				ch = "#"
			elif roll < 0.08 + 0.06 * d:
				ch = "x"
			elif roll < 0.3 + 0.25 * d:
				ch = "3" if rng.randf() < 0.3 + 0.4 * d else "2"
			cells[c] = ch
			if mirror:
				cells[COLS - 1 - c] = ch
		out.append((">" if moving else "") + "".join(PackedStringArray(cells)))
	return Codes.trimmed(out)


## Quality and solvability report: {ok, reasons: [], bricks, breakable, steel, bombs, kinds}.
static func check(rows: Array) -> Dictionary:
	var reasons: Array = []
	var grid: Array = []
	var breakable := 0
	var steel := 0
	var bombs := 0
	var kinds := {}
	for r in rows.size():
		var s := str(rows[r])
		var moving := s.begins_with(">")
		s = s.trim_prefix(">")
		if s.length() != COLS:
			reasons.append("row %d is not %d cells" % [r, COLS])
		grid.append(s)
		for ch in s:
			if ch in "123x":
				breakable += 1
				kinds[ch] = true
				if ch == "x":
					bombs += 1
			elif ch == "#":
				steel += 1
				if moving:
					reasons.append("steel on sliding row %d" % r)
			elif ch != ".":
				reasons.append("unknown cell '%s'" % ch)
	if rows.is_empty() or rows.size() > Codes.MAX_ROWS:
		reasons.append("needs 1-%d rows" % Codes.MAX_ROWS)
	if breakable < MIN_BRICKS:
		reasons.append("only %d breakable bricks" % breakable)
	if breakable > MAX_BRICKS:
		reasons.append("too many bricks (%d)" % breakable)
	if steel * 4 > breakable + steel:
		reasons.append("too much steel (%d)" % steel)
	if bombs > MAX_BOMBS:
		reasons.append("too many bombs (%d)" % bombs)
	if kinds.size() < 3:
		reasons.append("only %d kinds of brick" % kinds.size())
	if not rows.is_empty():
		var last := str(rows.back()).trim_prefix(">")
		if not (last.contains("1") or last.contains("2") or last.contains("3") or last.contains("x")):
			reasons.append("bottom row has nothing to hit")
	var sealed := unreachable(grid)
	if sealed > 0:
		reasons.append("%d bricks sealed off by steel" % sealed)
	return {"ok": reasons.is_empty(), "reasons": reasons, "bricks": breakable + steel, "breakable": breakable,
		"steel": steel, "bombs": bombs, "kinds": kinds.size()}


## Breakable bricks the ball can never reach: flood fill from the open space
## below the wall through anything that isn't steel (bricks break and open up).
static func unreachable(grid: Array) -> int:
	var h := grid.size()
	var seen := {}
	var todo: Array[Vector2i] = []
	for c in COLS:
		todo.append(Vector2i(c, h))   # the open row under the wall
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		for dlt in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + dlt
			if q.x < 0 or q.x >= COLS or q.y < 0 or q.y > h or seen.has(q):
				continue
			if q.y < h and str(grid[q.y]).length() > q.x and str(grid[q.y])[q.x] == "#":
				continue
			todo.append(q)
	var n := 0
	for r in h:
		var s := str(grid[r])
		for c in mini(COLS, s.length()):
			if s[c] in "123x" and not seen.has(Vector2i(c, r)):
				n += 1
	return n


# --- today's result --------------------------------------------------------------

static func data() -> Dictionary:
	var d := SaveManager.section("brick_lotd")
	if str(d.get("date", "")) != Daily.today():
		d["date"] = Daily.today()
		d["stars"] = 0
		d["paid"] = false
		d["best"] = 0
	return d


## Records a finished run of today's level. Returns {stars, reward} (reward paid once a day on the first clear).
static func report(stars: int, points: int) -> Dictionary:
	var d := data()
	d.stars = maxi(SaveManager.as_int(d.stars), stars)
	d.best = maxi(SaveManager.as_int(d.best), points)
	var reward := 0
	if stars > 0 and not bool(d.paid):
		d.paid = true
		reward = REWARD
		Economy.add_coins(REWARD, "lotd")
	SaveManager.mark_dirty()
	return {"stars": SaveManager.as_int(d.stars), "reward": reward}
