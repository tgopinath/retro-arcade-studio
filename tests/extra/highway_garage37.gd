extends RefCounted
## Retro Highway v1.4: the garage grows from 20 to 37 vehicles. Every new one
## has its own body drawing, its own stat set and a coin price inside the
## existing economy (cheaper than the Comet, dearer than the free starter).

const ID := "retro_highway"
const DT := 1.0 / 60.0
const NEW := ["kei", "bubble", "kart", "wagon", "tractor", "scoop", "sidecar", "camper", "medic",
	"rally", "tanker", "blaze", "volt", "stomper", "streak", "grand", "nitro"]


func run(t) -> void:
	t.section("Retro Highway: 37-vehicle garage")
	var items: Array = Games.get_game(ID).skin_slot("vehicle").items
	var ids: Array = items.map(func(it): return it.id)
	t.check(items.size() == 37, "garage has 37 vehicles (%d)" % items.size())
	t.check(NEW.size() == 17 and NEW.all(func(v): return v in ids), "the 17 new vehicles are in the shop")
	var uniq := {}
	for id in ids:
		uniq[id] = true
	t.check(uniq.size() == items.size(), "vehicle ids are unique")
	var hs = load("res://games/retro_highway/highway_game.gd")
	var by := {}
	for it in items:
		by[it.id] = it
	t.check(NEW.all(func(v): return by[v].shape in hs.SPECIAL_SHAPES), "every new body shape has its own drawing code")
	var new_shapes := {}
	for v in NEW:
		new_shapes[by[v].shape] = true
	t.check(new_shapes.size() == NEW.size(), "17 new body shapes, one per vehicle")
	# Stats stay inside the garage's existing range and keep the old records.
	var ok_range := true
	for v in NEW:
		var s: Dictionary = by[v].stats
		ok_range = ok_range and s.top >= 0.75 and s.top < by.comet.stats.top and s.accel < by.comet.stats.accel \
			and s.grip < by.zippy.stats.grip and s.w > by.zippy.stats.w and s.w <= 0.7 and int(s.armor) <= 1 and s.len <= 1.8
	t.check(ok_range, "new stats stay in range: Comet still fastest, Zippy still nimblest, Bastion alone has 2 shields")
	var prices: Array = NEW.map(func(v): return int(by[v].price))
	t.check(prices.all(func(pr): return pr >= 300 and pr < int(by.comet.price)), "new prices sit between 300 and the Comet's %d coins" % int(by.comet.price))
	t.check(int(by.nitro.price) > int(by.rally.price) and int(by.grand.price) > int(by.volt.price) and int(by.kei.price) < int(by.stomper.price),
		"quicker and tougher vehicles cost more")
	t.check(by.nitro.stats.top > by.apex.stats.top and by.nitro.stats.grip < by.zip.stats.grip, "Nitro dragster: very fast in a line, slow to change lanes")
	t.check(by.tanker.stats.len == items.map(func(it): return it.stats.len).max(), "Fuel tanker is the longest vehicle")
	t.check(by.kart.stats.len == items.map(func(it): return it.stats.len).min(), "Kart is the shortest vehicle")
	t.check(items.all(func(it): return str(it.desc).begins_with("Spd ")), "every shop card shows its stats")
	var desc: GameDescriptor = Games.get_game(ID)
	t.check(desc.instructions.any(func(i): return "37 vehicles" in str(i.text)), "the tutorial mentions 37 vehicles")

	# Buying works with coins, and the shop lists the new vehicles.
	var saved: int = Economy.coins
	SaveManager.section("economy")["owned"].erase("%s:%s" % [ID, "nitro"])
	Economy.spend(Economy.coins)
	t.check(not Economy.buy(ID, "nitro", int(by.nitro.price)), "the Nitro dragster can't be bought without coins")
	Economy.add_coins(int(by.nitro.price))
	t.check(Economy.buy(ID, "nitro", int(by.nitro.price)) and Economy.owns(ID, "nitro") and Economy.coins == 0, "buying the Nitro spends exactly its price")
	Economy.add_coins(saved)
	var skins = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(skins, "Item_kei") != null and t.find(skins, "Item_nitro") != null, "the Garage lists the new vehicles")

	# Every new vehicle drives with its own stats and draws without errors.
	var all_ok := true
	var bad: Array = []
	for v in NEW:
		Economy.grant(ID, v)
		Economy.equip(ID, "vehicle", v)
		var g = await t.start_game(ID, "endless")
		var s: Dictionary = by[v].stats
		var ok: bool = g._vehicle.id == v and g.stats.top == s.top and g.stats.grip == s.grip \
			and g.shield == Economy.upgrade_level(ID, "armor") + int(s.armor)
		var pr: Rect2 = g._player_rect()
		ok = ok and absf(pr.size.x - g.lane_w * float(s.w)) < 1.0
		g.queue_redraw()
		await t.wait(0.05)      # draws the new body at least once
		if not ok:
			bad.append(v)
		all_ok = all_ok and ok
		await t.leave_game()
	t.check(all_ok, "all 17 new vehicles drive with their own stats, size and shields %s" % str(bad))
	# The fast ones really are faster on the road.
	var top := {}
	for v in ["nitro", "tractor"]:
		Economy.equip(ID, "vehicle", v)
		var g = await t.start_game(ID, "endless")
		g.set_process(false)
		g.traffic.clear()
		g._spawn_gap = 1e9
		g.invuln = 1e9
		g.speed = g.BASE_SPEED
		for k in 120:
			g._game_update(DT)
		top[v] = g.speed
		g.set_process(true)
		await t.leave_game()
	t.check(top.nitro > top.tractor, "the Nitro dragster out-runs the tractor (%.0f > %.0f)" % [top.nitro, top.tractor])
	Economy.equip(ID, "vehicle", "zip")
