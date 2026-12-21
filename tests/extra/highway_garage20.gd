extends RefCounted
## Retro Highway v1.3: the garage grows from 12 to 20 vehicles, each with its
## own body drawing and a stat set no other vehicle shares.

const ID := "retro_highway"
const DT := 1.0 / 60.0
const NEW := ["zippy", "pebble", "sunset", "trail", "gala", "parcel", "bastion", "comet"]


func run(t) -> void:
	t.section("Retro Highway: 20-vehicle garage")
	var items: Array = Games.get_game(ID).skin_slot("vehicle").items
	var ids: Array = items.map(func(it): return it.id)
	t.check(items.size() == 20, "garage has 20 vehicles (%d)" % items.size())
	t.check(NEW.all(func(v): return v in ids), "the 8 new vehicles are in the shop")
	var tuples := {}
	var shapes := {}
	for it in items:
		var s: Dictionary = it.stats
		tuples[str([s.top, s.accel, s.grip, s.w, s.len, s.armor])] = true
		shapes[it.shape] = true
	t.check(tuples.size() == 20 and shapes.size() == 20, "20 distinct stat sets and 20 body shapes")
	var hs = load("res://games/retro_highway/highway_game.gd")
	t.check(items.all(func(it): return it.shape in ["coupe", "muscle", "buggy", "van", "super"] or it.shape in hs.SPECIAL_SHAPES), "every body shape has drawing code")
	var by := {}
	for it in items:
		by[it.id] = it.stats
	t.check(by.comet.top == items.map(func(it): return it.stats.top).max() and by.comet.accel == items.map(func(it): return it.stats.accel).max(), "Comet hypercar is the fastest and quickest")
	t.check(by.zippy.grip == items.map(func(it): return it.stats.grip).max() and by.zippy.w == items.map(func(it): return it.stats.w).min(), "Zippy scooter is the nimblest and slimmest")
	t.check(by.bastion.armor == 2 and items.all(func(it): return it.id == "bastion" or int(it.stats.armor) < 2), "Bastion armored car alone starts with 2 shield charges")
	t.check(by.gala.len > 1.5 and by.gala.grip < by.zip.grip, "Gala limousine is long and slow to change lanes")
	t.check(items.all(func(it): return it.id == "zip" or int(it.price) > 0), "every new vehicle costs coins")
	var desc: GameDescriptor = Games.get_game(ID)
	t.check(desc.instructions.any(func(i): return "20 vehicles" in str(i.text)), "the tutorial mentions 20 vehicles")

	# The stats are really used on the road.
	var top := {}
	var lane := {}
	for vid in ["apex", "comet", "zip", "zippy", "bastion", "gala"]:
		Economy.grant(ID, vid)
		Economy.equip(ID, "vehicle", vid)
		var g = await t.start_game(ID, "endless")
		t.check(g._vehicle.id == vid and g.shield == Economy.upgrade_level(ID, "armor") + int(by[vid].armor), "%s: equipped, %d shield charge(s)" % [vid, g.shield])
		g.set_process(false)
		g.traffic.clear()
		g._spawn_gap = 1e9
		g.invuln = 1e9
		g.speed = g.BASE_SPEED
		g.distance = 0.0
		for k in 90:
			g._game_update(DT)
		top[vid] = g.speed
		g.player_lane = 1
		g.player_x = g._lane_x(1)
		g._on_swipe(Vector2i.RIGHT)
		for k in 6:
			g._game_update(DT)
		lane[vid] = (g.player_x - g._lane_x(1)) / g.lane_w
		g.queue_redraw()
		g.set_process(true)
		await t.wait(0.1)      # draws the new body at least once
		await t.leave_game()
	t.check(top.comet > top.apex and top.apex > top.zip, "Comet out-runs the Apex racer (%.0f > %.0f > %.0f)" % [top.comet, top.apex, top.zip])
	t.check(lane.zippy > lane.zip and lane.zip > lane.gala, "scooter changes lanes fastest, limousine slowest (%.2f > %.2f > %.2f)" % [lane.zippy, lane.zip, lane.gala])
	Economy.equip(ID, "vehicle", "zip")
