class_name BrickLevels
extends RefCounted
## Level data for Brick Breaker. Each level is a list of 10-character rows:
##   .  empty        1 2 3  brick with that many hits
##   #  steel (unbreakable, not required to clear)
##   x  explosive (destroys neighbours)
##   B  boss marker (row content ignored; spawns the boss)
## A row starting with ">" slides side to side.
##
## Levels 1-10 are hand-made. Levels 11-100 are generated deterministically
## from 12 original pattern masks with difficulty rising per level, so
## the same level always has the same layout. Levels 51-100 (added later)
## keep 1-50 unchanged and add tougher bricks, more steel and more sliders.
## Levels 101-250 (v1.3) keep 1-100 unchanged, add 4 more masks (16 in all),
## taller walls and a final ramp in 3-hit bricks, sliders and explosives.
## Levels 251-500 (v1.4) keep 1-250 unchanged, add 4 more masks (20 in all),
## 10-12-row walls and a second, gentler ramp on top of the 250 difficulty.
## Levels 501-1500 are 20 themed, generated packs of 50 (BrickPacks), each level
## checked like the Level of the day; 1-500 are unchanged (fingerprint test).

const COLS := 10
const COUNT := 1500
const V14_COUNT := 500      # levels 1-500 are frozen too (BrickPacks starts after them)
const LEGACY_COUNT := 100   # levels 1-100 are frozen; never change their output
const V13_COUNT := 250      # levels 1-250 are frozen too (v1.3 fingerprint test)

const HANDMADE := {
	1: ["..........", ".11111111.", ".11111111.", ".11111111.", ".........."],
	2: ["1.1.1.1.1.", ".1.1.1.1.1", "1.1.1.1.1.", ".1.1.1.1.1", "2222222222"],
	3: ["....22....", "...2112...", "..211112..", ".21111112.", "2111111112"],
	4: ["1111111111", "1x111111x1", "1111111111", "2222222222", "..........", ">.111111.."],
	5: ["22......22", "212....212", "2112..2112", ".21122112.", "..211112..", "...2112..."],
	6: ["##......##", "1#111111#1", "1#2xx2.#1.", "1#111111#1", "##222222##"],
	7: [">111111111", "..........", ">.2222222.", "..........", ">..33333..", "..........", "1111111111"],
	8: ["3.3.3.3.3.", "2x2x2x2x2x", "1111111111", "1111111111", "#.#.#.#.#."],
	9: ["...3333...", "..322223..", ".32x11x23.", ".32111123.", "..322223..", "...3333...", ">#......#."],
	10: ["B.........", "..........", "1#1#11#1#1", "2222222222"],
}


static func is_boss(level: int) -> bool:
	return level % 10 == 0


static func rows(level: int) -> Array:
	if HANDMADE.has(level):
		return HANDMADE[level]
	if level > V14_COUNT:
		return BrickPacks.rows(level)
	return _generate(level)


## Test level used by automated tests: one brick of each kind.
static func test_level() -> Array:
	return ["1.2.3.#.x.", ">.1......."]


static func _generate(level: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * level + 17
	var d := clampf((level - 10) / 40.0, 0.0, 1.0)  # 0 at level 11 → 1 at level 50
	var d2 := clampf((level - 50) / 50.0, 0.0, 1.0) # 0 up to level 50 → 1 at level 100
	var late := level > LEGACY_COUNT
	var d3 := clampf((level - LEGACY_COUNT) / 150.0, 0.0, 1.0) # 0 up to level 100 → 1 at level 250
	var later := level > V13_COUNT
	var d4 := clampf((level - V13_COUNT) / 250.0, 0.0, 1.0)   # 0 up to level 250 → 1 at level 500
	var n_rows := clampi(6 + level / 8, 6, 11)
	var pattern := level % 12
	if late:
		pattern = level % 16
		n_rows = 9 + int(d3 * 3)   # 9-12 rows
	if later:
		pattern = level % 20
		n_rows = 10 + int(d4 * 2.99)   # 10-12 rows
	var out: Array = []
	if is_boss(level):
		out.append("B.........")
		out.append("..........")
		n_rows = 3 + int(d * 3) + (int(d3 * 2) if late else 0) + (int(d4 * 2.99) if later else 0)
	for r in n_rows:
		var row := ""
		var moving := level >= 12 and rng.randf() < 0.15 + 0.3 * d + 0.2 * d2 + 0.1 * d3 + 0.1 * d4 and r % 2 == 1
		for c in COLS:
			if not _mask(pattern, c, r, n_rows):
				row += "."
				continue
			var roll := rng.randf()
			if roll < 0.04 + 0.08 * d + 0.04 * d2 + 0.02 * d3 + 0.02 * d4 and not moving:
				row += "#"
			elif roll < 0.1 + 0.1 * d + 0.04 * d2 + 0.03 * d3 + 0.04 * d4:
				row += "x"
			elif roll < 0.35 + 0.25 * d + 0.15 * d2 + 0.1 * d3 + 0.1 * d4:
				row += "3" if rng.randf() < 0.35 + 0.4 * d + 0.2 * d2 + 0.05 * d3 + 0.15 * d4 else "2"
			else:
				row += "1"
		out.append((">" if moving else "") + row)
	# Guarantee something breakable.
	var any := false
	for row in out:
		for ch in str(row):
			if ch in "123xB":
				any = true
	if not any:
		out.append("1111111111")
	return out


static func _mask(pattern: int, c: int, r: int, n: int) -> bool:
	var mc := absf(c - 4.5)
	match pattern:
		0: return true                                   # full wall
		1: return mc <= r + 0.5                          # pyramid
		2: return mc + absf(r - n / 2.0) <= n / 2.0 + 1  # diamond
		3: return (c + r) % 2 == 0                       # checker
		4: return r % 2 == 0                             # stripes
		5: return c % 3 != 2                             # columns
		6: return r == 0 or r == n - 1 or c == 0 or c == COLS - 1 or (r == n / 2 and mc < 2)  # frame + core
		7: # an original "space critter"
			var art := ["..1....1..", "...1..1...", "..111111..", ".11.11.11.", "1111111111", "1.111111.1", "1.1....1.1", "...11.11.."]
			return r < art.size() and art[r][c] == "1"
		8: return (r < 3 and (absf(c - 2.5) <= 2 - r * 0.5 or absf(c - 6.5) <= 2 - r * 0.5)) or (r >= 2 and mc <= n - r)  # heart
		9: return (c + r * 2) % 5 < 3                    # zigzag
		10: return abs(int(round(sin(c * 0.9 + r) * 2))) <= 1  # waves
		12: return absf(mc - r * 0.5) < 1.5               # chevron
		13: return (r / 2 + c / 2) % 2 == 0               # big checker
		14: return absf(c - r) <= 1 or absf(c - (COLS - 1 - r)) <= 1  # cross
		15: return r < 2 or (c % 4 != 3 and r % 4 != 3)    # towers
		16: return int(maxf(mc, absf(r - (n - 1) / 2.0))) % 2 == 0   # nested rings
		17: return mc >= absf(r - (n - 1) / 2.0) - 0.5     # hourglass
		18: # an original "rocket"
			var ship := ["....11....", "...1111...", "...1..1...", "..111111..", "..1.11.1..", ".11111111.", "11.1111.11", "1..1..1..1", "...1..1..."]
			return r < ship.size() and ship[r][c] == "1"
		19: return (c * 7 + r * 3) % 4 != 0               # lattice
		_: return mc > 1.0 or r % 3 == 0                 # gate
