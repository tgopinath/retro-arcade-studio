extends RefCounted
## Bomb Maze season pass: an offline, free reward track.
##
## A pass runs alongside each seasonal event in framework/game/seasons.gd
## (Winter Festival, Spring Bloom, Summer Splash, Festival of Lights), from
## the phone's date, and is keyed by the event ("winter-2026"). Every finished
## Bomb Maze run during the event earns play XP; XP fills 30 tiers. Each tier
## pays coins, and tiers 5/10/15/20/25/30 unlock pass-only cosmetics (bomb
## paints and bomber characters). There is only a free track: nothing is sold,
## and no tier can be bought or skipped. A cosmetic already owned from an
## earlier season pays OWNED_COINS instead. Rewards are granted the moment a
## tier is reached, so nothing can be missed when the season ends.
##
## Save: section "bomb_pass"[event_key] = {xp, tier}

const GAME := "bomb_maze"
const SECTION := "bomb_pass"
const TIERS := 30
const BASE_XP := 60          # XP from tier n-1 to tier n = BASE_XP + STEP_XP * (n - 1)
const STEP_XP := 5
const RUN_XP := 20           # every finished run
const SCORE_PER_XP := 40     # + 1 XP per 40 points ...
const SCORE_XP_CAP := 60     # ... up to 60
const WIN_XP := 20           # level cleared / round won
const OWNED_COINS := 150
const FINAL_COINS := 300     # tier 30 also pays this
## Pass-only cosmetics: tier -> {slot, id}. The items live in the descriptor
## with "earn" text and price -1, so the shop never sells them.
const COSMETICS := {
	5: {"slot": "bombpaint", "id": "bp_candy"},
	10: {"slot": "bomber", "id": "frost"},
	15: {"slot": "bombpaint", "id": "bp_neon"},
	20: {"slot": "bomber", "id": "comet"},
	25: {"slot": "bombpaint", "id": "bp_gold"},
	30: {"slot": "bomber", "id": "royal"},
}


## XP needed to climb from tier n-1 to tier n (n = 1..TIERS).
static func tier_xp(n: int) -> int:
	return BASE_XP + STEP_XP * (n - 1)


## Total XP needed to reach tier n.
static func total_xp(n: int) -> int:
	var s := 0
	for k in range(1, clampi(n, 0, TIERS) + 1):
		s += tier_xp(k)
	return s


static func tier_for(xp: int) -> int:
	var n := 0
	while n < TIERS and xp >= total_xp(n + 1):
		n += 1
	return n


## What tier n pays: {coins, slot, item}. item is "" for coin-only tiers.
static func reward(n: int) -> Dictionary:
	if COSMETICS.has(n):
		return {"coins": FINAL_COINS if n == TIERS else 0, "slot": COSMETICS[n].slot, "item": COSMETICS[n].id}
	return {"coins": 20 + n * 5, "slot": "", "item": ""}


static func item_name(id: String) -> String:
	var g: GameDescriptor = Games.get_game(GAME)
	if g:
		for s in g.skin_slots:
			for it in s.items:
				if it.id == id:
					return str(it.name)
	return id


## Short text for a tier's reward, e.g. "65 coins" or "Frost bomber".
static func reward_text(n: int) -> String:
	var r := reward(n)
	var parts: Array = []
	if r.item != "":
		parts.append(item_name(r.item) + (" bomber" if r.slot == "bomber" else " bomb paint"))
	if int(r.coins) > 0:
		parts.append("%d coins" % int(r.coins))
	return " + ".join(parts)


static func xp_for_run(score: int, won: bool) -> int:
	return RUN_XP + mini(maxi(score, 0) / SCORE_PER_XP, SCORE_XP_CAP) + (WIN_XP if won else 0)


static func _state(key: String) -> Dictionary:
	var s := SaveManager.section(SECTION)
	if not s.has(key):
		s[key] = {"xp": 0, "tier": 0}
	return s[key]


## {active, event, key, xp, tier, into, need, days_left}. Between events:
## {active: false, next: Seasons.next_event()}.
static func progress(date := "") -> Dictionary:
	var e := Seasons.current(date)
	if e.is_empty():
		return {"active": false, "next": Seasons.next_event(date)}
	var st := _state(e.key)
	var xp := SaveManager.as_int(st.xp)
	var tier := SaveManager.as_int(st.tier)
	var into := xp - total_xp(tier)
	var need := tier_xp(tier + 1) if tier < TIERS else 0
	return {"active": true, "event": e, "key": e.key, "xp": xp, "tier": tier, "into": into, "need": need,
		"days_left": int(e.days_left)}


## Adds XP to the running season and pays every tier reached.
## Returns {added, tiers: [n...], coins, items: [id...], tier} ({} between events).
static func add_xp(xp: int, date := "") -> Dictionary:
	var e := Seasons.current(date)
	if e.is_empty() or xp <= 0:
		return {}
	var st := _state(e.key)
	st.xp = SaveManager.as_int(st.xp) + xp
	var out := {"added": xp, "tiers": [], "coins": 0, "items": [], "tier": 0}
	var target := tier_for(SaveManager.as_int(st.xp))
	while SaveManager.as_int(st.tier) < target:
		var n := SaveManager.as_int(st.tier) + 1
		st.tier = n
		var r := reward(n)
		var coins := int(r.coins)
		if r.item != "":
			if Economy.owns(GAME, r.item):
				coins += OWNED_COINS
			else:
				Economy.grant(GAME, r.item)
				out.items.append(r.item)
		if coins > 0:
			Economy.add_coins(coins, "pass:%s:%d" % [e.key, n])
			out.coins += coins
		out.tiers.append(n)
		if n == TIERS:
			Achievements.add_stat(GAME, "pass_complete")
	out.tier = SaveManager.as_int(st.tier)
	SaveManager.mark_dirty()
	Analytics.track("pass_xp", {"event": e.key, "xp": xp, "tier": out.tier})
	return out


# --- hub hook (descriptor "hub_extras") -----------------------------------------

const SCREEN := "res://games/bomb_maze/bomb_pass_screen.gd"


## Hub card: season name, tier and an XP bar; tapping opens the pass screen.
static func build(game: GameDescriptor, th: Dictionary) -> Array:
	var pr := progress()
	var b := UIKit.tile(150, Color(th.primary))
	b.name = "SeasonPass"
	var v := UIKit.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := UIKit.hbox(10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(ArcadeIcon.make("medal", 36, Color(pr.event.color) if pr.active else Tokens.TEXT_MUTED))
	var title := UIKit.label("Season pass" + ("  ·  " + str(pr.event.title) if pr.active else ""), "Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	head.add_child(title)
	v.add_child(head)
	if pr.active:
		var bar := UIKit.SegmentBar.new()
		bar.value = 1.0 if int(pr.tier) >= TIERS else clampf(float(pr.into) / float(maxi(1, int(pr.need))), 0.0, 1.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0, 28)
		v.add_child(bar)
		var sub := "Tier %d / %d  ·  %s" % [int(pr.tier), TIERS, ("complete!" if int(pr.tier) >= TIERS else "%d / %d XP" % [int(pr.into), int(pr.need)])]
		var l := UIKit.label(sub + "  ·  %d days left" % int(pr.days_left), "Small")
		l.name = "PassTier"
		v.add_child(l)
	else:
		var l2 := UIKit.label("Next season: %s in %d days. Free rewards, no purchases." % [str(pr.next.get("title", "?")), int(pr.next.get("days", 0))], "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
		l2.name = "PassTier"
		v.add_child(l2)
	b.content.add_child(v)
	b.pressed.connect(func(): Router.goto(SCREEN, {"game_id": game.id}))
	return [b]
