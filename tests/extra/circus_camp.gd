extends RefCounted
## Circus Jump base-building meta (Circus Camp): purchases with coins, star
## gates, levels, perks and their caps, where perks apply, persistence and
## cloud merge, and the camp screen.

const ID := "circus_jump"
const CAMP := preload("res://games/circus_jump/circus_camp.gd")


func run(t) -> void:
	t.section("Circus Jump: circus camp")
	var prog_before: Dictionary = SaveManager.section("progression").get(ID, {"unlocked": 1, "stars": {}}).duplicate(true)
	SaveManager.section("progression")[ID] = {"unlocked": 1, "stars": {}}
	CAMP.reset()
	Economy.spend(Economy.coins)
	t.check(CAMP.total_levels() == 0 and CAMP.max_total() == 14, "the camp starts empty: 5 structures, 14 levels in all")
	var p := CAMP.perks()
	t.check(int(p.coin_pct) == 0 and int(p.lives) == 0 and not p.net and int(p.power_pct) == 0 and int(p.act_coins) == 0, "no perks before building")
	for s in CAMP.STRUCTURES:
		var ok: bool = s.levels.size() >= 2 and s.levels.size() <= 3
		var prev := -1
		for l in s.levels:
			ok = ok and int(l.cost) > prev and str(l.text) != ""
			prev = int(l.cost)
		t.check(ok, "%s has %d levels with rising costs" % [s.name, s.levels.size()])

	# Purchases
	var r := CAMP.can_upgrade("big_top")
	t.check(not r.ok and str(r.reason).contains("coins"), "can't build without coins (%s)" % r.reason)
	t.check(not CAMP.upgrade("big_top") and CAMP.level("big_top") == 0, "a refused build changes nothing")
	Economy.add_coins(10000, "test")
	var c0: int = Economy.coins
	t.check(CAMP.upgrade("big_top") and CAMP.level("big_top") == 1 and Economy.coins == c0 - 150, "building the big top costs 150 coins")
	r = CAMP.can_upgrade("big_top")
	t.check(not r.ok and str(r.reason).contains("12 stars"), "level 2 needs 12 Circus stars (%s)" % r.reason)
	t.check(not CAMP.upgrade("pens") and str(CAMP.can_upgrade("pens").reason).contains("20 stars"), "the animal pens need 20 stars")
	for lv in range(1, 21):
		Progression.complete(ID, lv, 3, 40)        # 60 stars
	t.check(CAMP.stars() == 60, "stars come from Circus Jump levels (%d)" % CAMP.stars())
	c0 = Economy.coins
	t.check(CAMP.upgrade("big_top") and CAMP.upgrade("big_top") and CAMP.level("big_top") == 3 and Economy.coins == c0 - 1300, "the big top upgrades to level 3 (400 + 900)")
	t.check(not CAMP.upgrade("big_top") and CAMP.level("big_top") == 3 and str(CAMP.can_upgrade("big_top").reason) == "Fully upgraded", "no level past the last")
	t.check(not CAMP.upgrade("circus_bank"), "unknown structures are refused")
	var stars_after: int = CAMP.stars()
	t.check(stars_after == 60, "stars are needed, never spent")
	for id in ["stands", "stalls", "pens", "lights"]:
		while CAMP.upgrade(id):
			pass
	t.check(CAMP.total_levels() == CAMP.max_total(), "everything can be fully built (%d coins left)" % Economy.coins)
	p = CAMP.perks()
	t.check(int(p.coin_pct) == 8 and int(p.act_coins) == 15 and int(p.lives) == 1 and p.net and int(p.power_pct) == 15,
		"a full camp: +8%% coins, +15 per act, +1 life, Grand show net, power-ups +15%% (%s)" % CAMP.perk_summary(p))
	# Caps hold even if a save is edited.
	SaveManager.section(CAMP.SECTION)["big_top"] = 99
	SaveManager.section(CAMP.SECTION)["stands"] = 99
	SaveManager.section(CAMP.SECTION)["pens"] = 7
	p = CAMP.perks()
	t.check(CAMP.level("big_top") == 3 and int(p.coin_pct) <= CAMP.CAPS.coin_pct and int(p.lives) <= 1, "perks stay capped with an edited save (%s)" % CAMP.perk_summary(p))
	SaveManager.section(CAMP.SECTION)["big_top"] = 3
	SaveManager.section(CAMP.SECTION)["stands"] = 3
	SaveManager.section(CAMP.SECTION)["pens"] = 2

	# Persistence: saved with the rest of the progress; cloud merge keeps the higher level.
	SaveManager.flush()
	var on_disk = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.path))
	t.check(on_disk is Dictionary and SaveManager.as_int(on_disk.get(CAMP.SECTION, {}).get("lights", 0)) == 3, "the camp is written to the save file")
	# (Merged into a copy: import_blob swaps SaveManager.data, which other autoloads hold on to.)
	var merged: Dictionary = SaveManager._merge(SaveManager.data, {CAMP.SECTION: {"lights": 1, "stalls": 2, "pens": 2}})
	var mc: Dictionary = merged[CAMP.SECTION]
	t.check(SaveManager.as_int(mc.lights) == 3 and SaveManager.as_int(mc.stalls) == 3 and SaveManager.as_int(mc.pens) == 2, "a cloud merge never lowers a structure")

	# Where perks apply
	t.check(CAMP.applies("levels") and CAMP.applies("time") and not CAMP.applies("daily") and not CAMP.applies("ghost") and not CAMP.applies("practice") and not CAMP.applies("custom"), "perks apply to Continue and Grand show only")
	var g = await t.start_game(ID, "levels", {"level": 2})
	t.check(g.max_lives == 4 and g.lives == 4, "the pens add a life at the start of a show (%d)" % g.lives)
	t.check(not g.net, "the campaign doesn't get the Grand show net")
	g.activate("spring")
	t.check(is_equal_approx(g.spring_left, g.POWERUPS.spring.secs * 1.15), "spotlights make power-ups last 15%% longer (%.2f s)" % g.spring_left)
	g.add_score(4000)
	var coins0: int = Economy.coins
	g._act_complete()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var base: int = g.score / g.game.coins_per_points
	var pct := int(round(base * 0.08))
	t.check(g.bonus_coins == pct + 15 and Economy.coins - coins0 >= base + pct + 15, "a cleared act pays +8%% coins and +15 (bonus %d, expected %d)" % [g.bonus_coins, pct + 15])
	t.check(pct <= base * 0.08 + 1, "the coin bonus never exceeds 8%")
	var lines: Array = []
	for n in Router.top_modal().find_children("*", "Label", true, false):
		lines.append(n.text)
	t.check(" ".join(lines).contains("Circus camp +8%") and " ".join(lines).contains("+%d coins" % pct), "the result card shows the camp bonus")
	await t.leave_game()
	g = await t.start_game(ID, "time")
	t.check(g.net and g.lives == 4, "a Grand show starts with the camp's safety net and +1 life")
	await t.leave_game()
	g = await t.start_game(ID, "practice")
	t.check(g.camp_perks.is_empty(), "practice ignores the camp")
	await t.leave_game()
	var rp: Dictionary = preload("res://games/circus_jump/circus_race.gd").params(2)
	rp.erase("game_id")
	rp.erase("mode")
	g = await t.start_game(ID, "ghost", rp)
	t.check(g.camp_perks.is_empty() and g.lives == 3, "ghost races ignore the camp (fair races)")
	await t.leave_game()

	# The camp screen
	CAMP.reset()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check(t.find(hub, "Mode_camp") != null, "the hub offers Circus camp")
	t.press(t.find(hub, "Mode_camp"))
	await t.until(func(): return t.find(t.scene(), "CampView") != null, 3.0)
	await t.wait(0.4)
	var host = t.scene()
	t.check(t.find(host, "CampView") != null and t.find(host, "CampSummary") != null, "the camp screen draws the camp and a perk summary")
	var all_cards := true
	for s in CAMP.STRUCTURES:
		all_cards = all_cards and t.find(host, "Upgrade_" + s.id) != null
	t.check(all_cards, "every structure has a card with a build button")
	var b = t.find(host, "Upgrade_stalls")
	c0 = Economy.coins
	t.press(b)
	t.check(CAMP.level("stalls") == 1 and Economy.coins == c0 - 100, "Build on the snack stalls card builds them")
	var cap: String = t.find(b, "Caption").text
	t.check(cap == "Upgrade 250", "the button then offers the next level (%s)" % cap)
	t.check(t.find(host, "CampSummary").text.contains("+5 coins per act"), "the summary lists the new perk")
	Economy.spend(Economy.coins)
	t.press(t.find(host, "Upgrade_lights"))
	t.check(CAMP.level("lights") == 0, "a build you can't afford is refused")
	t.check_buttons_wired(host, "circus camp")
	await t.shot("circus_camp")

	CAMP.reset()
	SaveManager.section("progression")[ID] = prog_before
	SaveManager.mark_dirty()
