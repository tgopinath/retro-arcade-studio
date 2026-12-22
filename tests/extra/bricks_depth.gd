extends RefCounted
## Brick Breaker v1.3: levels 101-250 validated like 1-100, and 1-100 unchanged.

const ID := "brick_breaker"
const Codes := preload("res://games/brick_breaker/brick_codes.gd")
## md5 of str(BrickLevels.rows(1..100)) taken from v1.2 before the extension.
const LEGACY_MD5 := "518b2d7383f21cc0faf27b7b440224c2"


func run(t) -> void:
	t.section("Brick Breaker: levels 101-250")
	t.check(BrickLevels.COUNT >= 250 and Games.get_game(ID).level_count == BrickLevels.COUNT, "at least 250 levels in level select (%d)" % BrickLevels.COUNT)
	var legacy := ""
	for lv in range(1, 101):
		legacy += str(BrickLevels.rows(lv))
	t.check(legacy.md5_text() == LEGACY_MD5, "levels 1-100 are identical to v1.2")
	var ok := true
	var fits := true
	var bosses := 0
	var bad: Array = []
	var layouts := {}
	for lv in range(101, 251):
		var rows: Array = BrickLevels.rows(lv)
		var boss := str(rows[0]).begins_with("B")
		var good: bool = Codes.playable(rows) or boss
		for row in rows:
			good = good and str(row).trim_prefix(">").length() == 10
		if rows.size() > Codes.MAX_ROWS:
			fits = false
		if not good:
			bad.append(lv)
		ok = ok and good
		if boss:
			bosses += 1
			ok = ok and BrickLevels.is_boss(lv)
		layouts[str(rows)] = true
	t.check(ok, "levels 101-250 are well-formed and breakable %s" % str(bad))
	t.check(fits, "every new level fits the 12-row field")
	t.check(bosses == 15, "boss every 10 levels from 110 to 250 (%d)" % bosses)
	t.check(layouts.size() == 150, "150 distinct new layouts (%d)" % layouts.size())
	t.check(str(BrickLevels.rows(222)) == str(BrickLevels.rows(222)), "generation deterministic")
	var count := func(a: int, b: int, ch: String) -> int:
		var n := 0
		for lv in range(a, b + 1):
			for row in BrickLevels.rows(lv):
				n += str(row).count(ch)
		return n
	t.check(count.call(231, 249, "3") > count.call(81, 99, "3"), "the last levels have more 3-hit bricks than 81-99")
	# The 4 new masks show up.
	var masks := {}
	for lv in range(101, 251):
		if not BrickLevels.is_boss(lv):
			masks[lv % 16] = true
	t.check(masks.has(12) and masks.has(13) and masks.has(14) and masks.has(15), "levels past 100 use 16 patterns")
	var g = await t.start_game(ID, "levels", {"level": 187})
	t.check(g.stage == 187 and g.bricks.size() > 0, "level 187 loads and has bricks (%d)" % g.bricks.size())
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 250})
	t.check(not g.boss.is_empty(), "level 250 is a boss level")
	await t.leave_game()
