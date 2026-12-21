extends RefCounted
## Mini Tank Battle v1.3: stages 101-250 under the same rules as 1-100
## (core reachable from every spawn, mirror symmetry, a boss every 10),
## and stages 1-100 byte-for-byte unchanged.

const ID := "tank_battle"
## md5 of str(TankLevels.build(1..100)) taken from v1.2 before the extension.
const LEGACY_MD5 := "6681930614ab3a9fb1e572fdcd22b7db"


func run(t) -> void:
	t.section("Tank: stages 101-250")
	var T = TankLevels
	t.check(T.COUNT == 250 and Games.get_game(ID).level_count == 250, "250 stages in level select")
	var legacy := ""
	for st in range(1, 101):
		legacy += str(T.build(st))
	t.check(legacy.md5_text() == LEGACY_MD5, "stages 1-100 are identical to v1.2")
	var reach_ok := true
	var sym_ok := true
	var start_ok := true
	var bosses := 0
	var twin := 0
	var layouts := {}
	var bad: Array = []
	for st in range(101, 251):
		var d: Dictionary = T.build(st)
		var g: Array = d.grid
		if not T.core_reachable(g, T.SPAWNS, T.BASE_CELL + Vector2i(0, -1)):
			reach_ok = false
			bad.append(st)
		for y in 11:
			for x in T.W:
				if GridKit.at(g, Vector2i(x, y)) != GridKit.at(g, Vector2i(T.W - 1 - x, y)):
					sym_ok = false
		if GridKit.at(g, T.BASE_CELL) != T.BASE or GridKit.at(g, T.PLAYER_SPAWN) != T.EMPTY:
			start_ok = false
		for sp in T.SPAWNS:
			if GridKit.at(g, sp) != T.EMPTY:
				start_ok = false
		if d.boss:
			bosses += 1
			if d.roster.count("boss") == 2:
				twin += 1
		layouts[str(g)] = true
	t.check(reach_ok, "stages 101-250: the core is reachable from every spawn %s" % str(bad))
	t.check(sym_ok, "stages 101-250 are all mirror-symmetric")
	t.check(start_ok, "stages 101-250: core present, player start and spawns clear")
	t.check(bosses == 15 and twin == 3, "a boss every 10 stages (15), twin bosses on 150/200/250 (%d, %d)" % [bosses, twin])
	t.check(layouts.size() == 150, "150 distinct new arenas (%d)" % layouts.size())
	t.check(str(T.build(177)) == str(T.build(177)), "new stages are deterministic")
	var heavy := func(a: int, b: int) -> float:
		var n := 0
		var tot := 0
		for st in range(a, b + 1):
			for k in T.build(st).roster:
				tot += 1
				if k in ["heavy", "sniper"]:
					n += 1
		return float(n) / tot
	t.check(heavy.call(201, 250) > heavy.call(51, 100), "late stages field more heavies and snipers (%.2f vs %.2f)" % [heavy.call(201, 250), heavy.call(51, 100)])
	var g2 = await t.start_game(ID, "levels", {"level": 250})
	t.check(g2.stage == 250 and g2.stage_data.boss and g2.roster.count("boss") + g2.enemies.filter(func(e): return e.kind == "boss").size() == 2, "stage 250 loads with its twin bosses")
	await t.leave_game()
