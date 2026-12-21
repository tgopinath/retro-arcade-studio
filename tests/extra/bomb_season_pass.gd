extends RefCounted
## Bomb Maze v1.3: offline season pass on the seasons.gd event dates.
## 30 free tiers earned by play XP, coin and cosmetic rewards, nothing to buy.

const ID := "bomb_maze"
const Pass := preload("res://games/bomb_maze/bomb_pass.gd")


func run(t) -> void:
	t.section("Bomb Maze: season pass")
	SaveManager.section("bomb_pass").clear()
	for it in ["frost", "comet", "royal", "bp_candy", "bp_neon", "bp_gold"]:
		Economy._e["owned"].erase(ID + ":" + it)
	var old_date: String = Seasons.date_override

	# Track shape
	t.check(Pass.TIERS == 30, "30 reward tiers")
	var rising := true
	for n in range(2, 31):
		rising = rising and Pass.tier_xp(n) > Pass.tier_xp(n - 1)
	t.check(rising and Pass.total_xp(30) == 3975, "each tier needs a little more XP (%d XP for all 30)" % Pass.total_xp(30))
	var coin_tiers := 0
	var cos_tiers := 0
	for n in range(1, 31):
		var r := Pass.reward(n)
		if int(r.coins) > 0:
			coin_tiers += 1
		if r.item != "":
			cos_tiers += 1
	t.check(cos_tiers == 6 and coin_tiers == 25, "6 cosmetic tiers (every 5th) and 25 coin tiers (tier 30 pays both)")
	var desc: GameDescriptor = Games.get_game(ID)
	var cos_ok := true
	for n in Pass.COSMETICS:
		var c: Dictionary = Pass.COSMETICS[n]
		var it: Dictionary = {}
		for x in desc.skin_slot(c.slot).items:
			if x.id == c.id:
				it = x
		cos_ok = cos_ok and not it.is_empty() and it.has("earn") and int(it.price) < 0
	t.check(cos_ok, "every pass cosmetic is in the shop list as earn-only (never sold)")
	t.check(desc.skin_slot("bombpaint").items.size() == 4 and desc.skin_slot("bomber").items.size() == 7, "4 bomb paints and 3 pass-only bombers")
	t.check(Monetization.PRODUCTS.keys() == ["remove_ads"], "no store product for the pass: free track only")
	t.check(Pass.xp_for_run(0, false) == 20 and Pass.xp_for_run(4000, true) == 100 and Pass.xp_for_run(400, false) == 30, "run XP: 20 per run, +1 per 40 points (max 60), +20 for a win")

	# Season dates come from seasons.gd
	Seasons.date_override = "2026-08-10"
	t.check(not Pass.progress().active and Pass.add_xp(500).is_empty(), "between events there is no season and no XP")
	t.check(str(Pass.progress().next.get("title", "")) == "Festival of Lights", "off-season shows the next event")
	Seasons.date_override = "2026-12-21"
	var pr := Pass.progress()
	t.check(pr.active and pr.key == "winter-2026" and pr.tier == 0 and pr.xp == 0, "Winter Festival 2026 runs a fresh pass")

	# Tiers and rewards
	var c0 := Economy.coins
	var res := Pass.add_xp(Pass.total_xp(4))
	t.check(res.tiers == [1, 2, 3, 4] and res.coins == 25 + 30 + 35 + 40 and Economy.coins == c0 + res.coins, "reaching tiers 1-4 pays their coins at once (%d)" % res.coins)
	res = Pass.add_xp(Pass.tier_xp(5) - 1)
	t.check(res.tiers.is_empty() and Pass.progress().tier == 4, "one XP short of a tier pays nothing")
	res = Pass.add_xp(1)
	t.check(res.tiers == [5] and res.items == ["bp_candy"] and Economy.owns(ID, "bp_candy"), "tier 5 unlocks the Candy bomb paint")
	c0 = Economy.coins
	res = Pass.add_xp(99999)
	t.check(Pass.progress().tier == 30 and res.tiers.size() == 25 and res.items.size() == 5, "XP keeps paying through tier 30 (%d tiers, items %s)" % [res.tiers.size(), str(res.items)])
	t.check(["frost", "comet", "royal", "bp_neon", "bp_gold"].all(func(i): return Economy.owns(ID, i)), "all pass bombers and paints unlocked")
	t.check(Achievements.stat(ID, "pass_complete") >= 1, "finishing the pass counts toward Season legend")
	res = Pass.add_xp(5000)
	t.check(res.tiers.is_empty() and res.coins == 0 and Pass.progress().tier == 30, "no tiers beyond 30")
	t.check(SaveManager.as_int(SaveManager.section("bomb_pass")["winter-2026"].tier) == 30, "progress is saved per season")

	# Next season: fresh track, owned cosmetics pay coins instead.
	Seasons.date_override = "2027-03-05"
	pr = Pass.progress()
	t.check(pr.active and pr.key == "spring-2027" and pr.tier == 0, "Spring Bloom starts a new pass from tier 0")
	c0 = Economy.coins
	res = Pass.add_xp(Pass.total_xp(5))
	t.check(res.items.is_empty() and res.coins == 25 + 30 + 35 + 40 + Pass.OWNED_COINS and Economy.coins == c0 + res.coins, "a cosmetic you already own pays %d coins instead" % Pass.OWNED_COINS)
	t.check(SaveManager.as_int(SaveManager.section("bomb_pass")["winter-2026"].tier) == 30, "the old season keeps its record")

	# Skins screen: earn-only items can't be bought.
	Economy._e["owned"].erase(ID + ":royal")
	Economy.add_coins(5000)
	var coins_before := Economy.coins
	var sk = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	t.check(t.find(sk, "Earn_royal") != null and t.find(sk, "Item_bp_neon") != null, "skins screen shows pass items with how to earn them")
	t.press(t.find(sk, "Item_royal"))
	await t.wait(0.3)
	t.check(not Economy.owns(ID, "royal") and Economy.coins == coins_before and Router.top_modal() == null, "tapping a locked pass item never offers to buy it")
	Economy.grant(ID, "royal")

	# Game over pays XP; the hub card and the pass screen show it.
	SaveManager.section("bomb_pass").clear()
	Seasons.date_override = "2026-12-21"
	var g = await t.start_game(ID, "levels", {"level": 1})
	g.score = 800
	g.end_game({"title": "Escaped!", "won": true})
	t.check(int(g.pass_result.get("added", 0)) == 60 and Pass.progress().xp == 60 and Pass.progress().tier == 1, "a finished run earns pass XP (%s)" % str(g.pass_result))
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	var lines: Array = Router.top_modal().result.lines if Router.top_modal() is GameOverModal else []
	t.check(lines.any(func(l): return str(l[0]) == "Season pass XP") and lines.any(func(l): return str(l[0]) == "Pass tier 1"), "the game-over card shows XP and the tier reached")
	await t.leave_game()
	g = await t.start_game(ID, "test")
	g.end_game({"title": "x"})
	t.check(g.pass_result.is_empty() and Pass.progress().xp == 60, "test mazes don't earn XP")
	await t.leave_game()
	var hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	var card = t.find(hub, "SeasonPass")
	t.check(card != null and "Tier 1 / 30" in str(t.find(card, "PassTier").text), "the hub shows a Season pass card with the tier")
	t.check_buttons_wired(hub, "bomb hub with pass")
	t.press(card)
	await t.until(func(): return Router.current_path.ends_with("bomb_pass_screen.gd") and not Router._busy, 3.0)
	await t.wait(0.3)
	var ps = t.scene()
	t.check(Router.current_path.ends_with("bomb_pass_screen.gd") and t.find(ps, "Tier_30") != null and t.find(ps, "PassRules") != null, "the pass screen lists all 30 tiers and the rules")
	t.check("Tier 1 / 30" in str(t.find(ps, "PassSummary").text), "the pass screen shows the current tier")
	t.check(t.buttons(ps).all(func(b): return not ("Buy" in str(b.text) or "Unlock" in str(b.text))), "no buy buttons on the pass")
	await t.shot("bomb_10_season_pass")
	Router.back()
	await t.until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy, 3.0)
	Seasons.date_override = "2026-08-10"
	hub = await t.goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	t.check("Next season" in str(t.find(t.find(hub, "SeasonPass"), "PassTier").text), "off-season the card names the next season")
	Seasons.date_override = old_date
	SaveManager.section("bomb_pass").clear()
