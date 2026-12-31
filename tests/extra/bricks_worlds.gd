extends RefCounted
## Brick Breaker 1,500 levels in 30 worlds (games/brick_breaker/brick_packs.gd):
## levels 1-500 unchanged, every pack level 501-1500 passes the Level of the day
## quality check (reachability, brick variety, steel and bomb limits), the packs
## are identical on every run (fingerprint), worlds unlock with the old
## level-by-level order so saves keep working, and the world picker screen.

const ID := "brick_breaker"
const LOTD := preload("res://games/brick_breaker/brick_daily.gd")
const Codes := preload("res://games/brick_breaker/brick_codes.gd")
const WORLDS := "res://games/brick_breaker/brick_worlds_screen.gd"
const LEVELS := "res://framework/ui/screens/level_select_screen.gd"
## md5 of str(BrickLevels.rows(1..500)) taken from the 500-level build (commit 29df4bf).
const V14_MD5 := "6f154fff38615eec258b2421a7d27b5b"
## md5 of str(BrickLevels.rows(501..1500)) when the packs were made: any change to
## the generator or the check that moves a level shows up here.
const PACKS_MD5 := "12046b448b089239b454e968e0746ffc"


func _all(a: int, b: int) -> String:
	var s := ""
	for lv in range(a, b + 1):
		s += str(BrickLevels.rows(lv))
	return s


func run(t) -> void:
	t.section("Brick Breaker: 1,500 levels")
	var game: GameDescriptor = Games.get_game(ID)
	t.check(BrickLevels.COUNT == 1500 and game.level_count == 1500 and BrickPacks.LAST == 1500, "1,500 levels")
	t.check(_all(1, 500).md5_text() == V14_MD5, "levels 1-500 are identical to the 500-level build")
	var bad: Array = []
	var bosses := 0
	var fits := true
	var kinds := {}
	var steel_max := 0.0
	var bombs_max := 0
	for lv in range(BrickPacks.FIRST_PACK, BrickPacks.LAST + 1):
		var rows: Array = BrickLevels.rows(lv)
		var boss := str(rows[0]).begins_with("B")
		if boss:
			bosses += 1
			if not BrickLevels.is_boss(lv):
				bad.append(lv)
		var rep: Dictionary = LOTD.check(BrickPacks.wall_rows(rows))
		if not rep.ok:
			bad.append(lv)
		fits = fits and rows.size() <= Codes.MAX_ROWS
		kinds[rep.kinds] = true
		steel_max = maxf(steel_max, float(rep.steel) / maxf(1.0, float(rep.bricks)))
		bombs_max = maxi(bombs_max, int(rep.bombs))
	t.check(bad.is_empty(), "all 1,000 pack levels pass the Level of the day check %s" % str(bad.slice(0, 5)))
	t.check(fits, "every pack level fits the 12-row field (boss levels included)")
	t.check(bosses == 100, "a boss every 10 levels from 510 to 1500 (%d)" % bosses)
	t.check(steel_max <= 0.25 and bombs_max <= LOTD.MAX_BOMBS and not kinds.has(1) and not kinds.has(2), "steel at most a quarter (max %.2f), at most %d bombs, 3+ brick kinds" % [steel_max, bombs_max])
	var a := _all(501, 1500)
	t.check(a.md5_text() == PACKS_MD5, "the packs are the same on every run (fingerprint %s)" % a.md5_text())
	t.check(_all(501, 1500) == a and str(BrickPacks.rows(1234)) == str(BrickPacks.level_info(1234).rows), "generating twice gives the same levels")
	var layouts := {}
	for lv in range(1, 1501):
		layouts[str(BrickLevels.rows(lv))] = true
	t.check(layouts.size() == 1500, "1,500 distinct layouts (%d)" % layouts.size())
	var hard := func(f: int, l: int) -> float:
		var h := 0
		var n := 0
		for lv in range(f, l + 1):
			for row in BrickLevels.rows(lv):
				for ch in str(row).trim_prefix(">"):
					if ch in "123x":
						n += 1
						if ch == "3":
							h += 1
		return float(h) / maxf(1.0, n)
	var h1: float = hard.call(501, 600)
	var h2: float = hard.call(1401, 1500)
	t.check(h2 > h1, "later packs have more 3-hit bricks (%.2f -> %.2f)" % [h1, h2])

	t.section("Brick Breaker: worlds")
	t.check(BrickPacks.world_count() == 30 and BrickPacks.world_of(1) == 1 and BrickPacks.world_of(500) == 10 and BrickPacks.world_of(501) == 11 and BrickPacks.world_of(1500) == 30, "30 worlds of 50 levels")
	var names := {}
	for i in range(1, 31):
		names[BrickPacks.world(i).name] = true
	t.check(names.size() == 30 and BrickPacks.world(11).pack and not BrickPacks.world(10).pack, "every world has its own name; 11-30 are the new packs")
	var prog: Dictionary = SaveManager.section("progression")
	var saved = prog.get(ID, {"unlocked": 1, "stars": {}}).duplicate(true)
	# An old save that reached level 500 with some stars: nothing is lost and world 11 opens after 500.
	prog[ID] = {"unlocked": 500, "stars": {"1": 3, "250": 2, "499": 1}}
	t.check(Progression.total_stars(ID) == 6 and BrickPacks.world_open(ID, 10) and not BrickPacks.world_open(ID, 11), "an old save keeps its stars; world 11 is locked until level 500 is cleared")
	Progression.complete(ID, 500, 3, game.level_count)
	t.check(Progression.unlocked(ID) == 501 and BrickPacks.world_open(ID, 11) and not BrickPacks.world_open(ID, 12), "clearing level 500 opens world 11")
	t.check(BrickPacks.world_stars(ID, 10) == 4 and BrickPacks.world_stars(ID, 1) == 3, "stars counted per world")

	var g = await t.start_game(ID, "levels", {"level": 501})
	t.check(g.stage == 501 and g.bricks.size() >= LOTD.MIN_BRICKS, "level 501 loads (%d bricks)" % g.bricks.size())
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 1500})
	t.check(not g.boss.is_empty() and g.boss.hp == 600, "level 1500 is a boss level (%d hp)" % (g.boss.hp if not g.boss.is_empty() else 0))
	await t.leave_game()
	g = await t.start_game(ID, "levels", {"level": 500})
	t.check(g.boss.hp == 500, "level 500's boss is unchanged (500 hp)")
	await t.leave_game()

	t.section("Brick Breaker: world picker")
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.press(t.find(hub, "LevelsButton"))
	await t.until(func(): return Router.current_path == WORLDS and not Router._busy, 3.0)
	await t.wait(0.5)
	var ws = t.scene()
	t.check(Router.current_path == WORLDS and t.find(ws, "World_1") != null and t.find(ws, "World_30") != null, "Level select opens the world picker with 30 worlds")
	t.check(t.find(ws, "WorldStars_11") != null and t.find(ws, "WorldStars_12") == null, "open worlds show stars, locked ones a lock")
	t.check(t.find(ws, "WorldsStars").text.contains("/ 4500 stars"), "the picker counts stars out of 4,500")
	t.check_buttons_wired(ws, "world picker")
	await t.shot("brick_worlds")
	t.press(t.find(ws, "World_12"))
	await t.wait(0.3)
	t.check(Router.current_path == WORLDS, "a locked world stays shut")
	t.press(t.find(ws, "World_11"))
	await t.until(func(): return Router.current_path == LEVELS and not Router._busy, 3.0)
	await t.wait(0.4)
	var ls = t.scene()
	t.check(t.find(ls, "Level_501") != null and t.find(ls, "Level_550") != null and t.find(ls, "Level_500") == null and t.find(ls, "Level_551") == null, "a world opens its own 50 levels")
	t.check(t.find(ls, "RangeStars") != null and t.find(ls, "RangeStars").text.contains("501-550"), "the grid shows the world's range and stars")
	t.press(t.find(ls, "Level_501"))
	await t.until(func(): return t.scene() is BaseGame and t.scene().state == BaseGame.State.PLAYING, 5.0)
	t.check(t.scene() is BaseGame and t.scene().stage == 501, "a level in a world starts")
	await t.leave_game()
	prog[ID] = saved
	SaveManager.mark_dirty()
	await t.goto_and_wait(Router.MAIN_MENU)
