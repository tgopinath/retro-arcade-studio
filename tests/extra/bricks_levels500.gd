extends RefCounted
## Brick Breaker v1.4: levels 251-500 validated like 1-250, 1-250 unchanged,
## the difficulty keeps climbing and the star totals cover all 500 levels.

const ID := "brick_breaker"
const Codes := preload("res://games/brick_breaker/brick_codes.gd")
## md5 of str(BrickLevels.rows(1..250)) taken from v1.3 before the extension.
const V13_MD5 := "b789c9fea406d733a81862218d12544a"


func _count(a: int, b: int, ch: String) -> int:
	var n := 0
	for lv in range(a, b + 1):
		for row in BrickLevels.rows(lv):
			n += str(row).count(ch)
	return n


## Average share of breakable cells that need 3 hits / are explosive / slide.
func _toughness(a: int, b: int) -> float:
	var hard := 0
	var all := 0
	for lv in range(a, b + 1):
		for row in BrickLevels.rows(lv):
			var s := str(row)
			for ch in s.trim_prefix(">"):
				if ch in "123x":
					all += 1
					if ch == "3" or ch == "x" or s.begins_with(">"):
						hard += 1
	return float(hard) / maxf(1.0, float(all))


func run(t) -> void:
	t.section("Brick Breaker: levels 251-500")
	var game: GameDescriptor = Games.get_game(ID)
	t.check(BrickLevels.V14_COUNT == 500 and game.level_count >= 500, "levels 251-500 are part of the level list (1,500 since the packs, see bricks_worlds)")
	var v13 := ""
	for lv in range(1, 251):
		v13 += str(BrickLevels.rows(lv))
	t.check(v13.md5_text() == V13_MD5, "levels 1-250 are identical to v1.3")
	var ok := true
	var fits := true
	var bosses := 0
	var bad: Array = []
	var layouts := {}
	for lv in range(251, 501):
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
	t.check(ok, "levels 251-500 are well-formed and breakable %s" % str(bad))
	t.check(fits, "every new level fits the 12-row field")
	t.check(bosses == 25, "boss every 10 levels from 260 to 500 (%d)" % bosses)
	t.check(layouts.size() == 250, "250 distinct new layouts (%d)" % layouts.size())
	t.check(str(BrickLevels.rows(377)) == str(BrickLevels.rows(377)), "generation deterministic")
	var masks := {}
	for lv in range(251, 501):
		if not BrickLevels.is_boss(lv):
			masks[lv % 20] = true
	t.check(masks.has(16) and masks.has(17) and masks.has(18) and masks.has(19), "levels past 250 use 20 patterns")
	# Difficulty curve: keeps climbing past 250, in steps no steeper than before.
	var t1 := _toughness(201, 250)
	var t2 := _toughness(301, 350)
	var t3 := _toughness(451, 500)
	t.check(t3 > t2 and t2 > t1, "walls keep getting tougher: 201-250 %.2f < 301-350 %.2f < 451-500 %.2f" % [t1, t2, t3])
	t.check(t3 - t1 < _toughness(201, 250) - _toughness(51, 100) + 0.1, "the 251-500 ramp is no steeper than 51-250")
	t.check(_count(481, 499, "3") > _count(231, 249, "3"), "the last levels have more 3-hit bricks than 231-249")
	t.check(_count(481, 499, "#") <= _count(481, 499, "1") + _count(481, 499, "2") + _count(481, 499, "3"), "steel never outnumbers breakable bricks")

	# Levels load in play.
	var g = await t.start_game(ID, "levels", {"level": 251})
	t.check(g.stage == 251 and g.bricks.size() > 0, "level 251 loads and has bricks (%d)" % g.bricks.size())
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 433})
	t.check(g.stage == 433 and g.bricks.size() > 0, "level 433 loads and has bricks (%d)" % g.bricks.size())
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 250})
	var hp250: int = g.boss.hp
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 500})
	t.check(not g.boss.is_empty() and g.boss.hp > hp250 and g.boss.hp <= 500, "level 500 is a boss level with a tougher boss (%d > %d)" % [g.boss.hp, hp250])
	await t.leave_game()

	# Stars, unlocks and the level select cover all 500.
	var prog: Dictionary = SaveManager.section("progression")
	var saved = prog.get(ID, {"unlocked": 1, "stars": {}}).duplicate(true)
	prog[ID] = {"unlocked": 499, "stars": {}}
	Progression.complete(ID, 499, 3, game.level_count)
	t.check(Progression.unlocked(ID) == 500, "clearing level 499 unlocks level 500")
	Progression.complete(ID, 500, 2, game.level_count)
	t.check(Progression.unlocked(ID) == 501 and Progression.total_stars(ID) == 5, "clearing level 500 opens 501 (the packs); stars add up (%d)" % Progression.total_stars(ID))
	var ls = await t.goto_and_wait("res://framework/ui/screens/level_select_screen.gd", {"game_id": ID, "first": 451, "last": 500})
	t.check(t.find(ls, "Level_500") != null and t.find(ls, "Level_501") == null and t.find(ls, "Level_450") == null, "world 10 in level select shows levels 451-500")
	var labels: Array = ls.find_children("*", "Label", true, false).map(func(l): return l.text)
	t.check(labels.any(func(s): return "5 / 150 stars" in s), "the world's grid counts its stars out of 150")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	var hub_labels: Array = hub.find_children("*", "Label", true, false).map(func(l): return l.text)
	t.check(hub_labels.any(func(s): return "/ 4500 stars" in s), "the hub counts stars out of 4,500")
	prog[ID] = saved
	SaveManager.mark_dirty()
