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

const COLS := 10
const COUNT := 100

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
	return _generate(level)


## Test level used by automated tests: one brick of each kind.
static func test_level() -> Array:
	return ["1.2.3.#.x.", ">.1......."]


static func _generate(level: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * level + 17
	var d := clampf((level - 10) / 40.0, 0.0, 1.0)  # 0 at level 11 → 1 at level 50
	var d2 := clampf((level - 50) / 50.0, 0.0, 1.0) # 0 up to level 50 → 1 at level 100
	var n_rows := clampi(6 + level / 8, 6, 11)
	var pattern := level % 12
	var out: Array = []
	if is_boss(level):
		out.append("B.........")
		out.append("..........")
		n_rows = 3 + int(d * 3)
	for r in n_rows:
		var row := ""
		var moving := level >= 12 and rng.randf() < 0.15 + 0.3 * d + 0.2 * d2 and r % 2 == 1
		for c in COLS:
			if not _mask(pattern, c, r, n_rows):
				row += "."
				continue
			var roll := rng.randf()
			if roll < 0.04 + 0.08 * d + 0.04 * d2 and not moving:
				row += "#"
			elif roll < 0.1 + 0.1 * d + 0.04 * d2:
				row += "x"
			elif roll < 0.35 + 0.25 * d + 0.15 * d2:
				row += "3" if rng.randf() < 0.35 + 0.4 * d + 0.2 * d2 else "2"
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
		_: return mc > 1.0 or r % 3 == 0                 # gate
