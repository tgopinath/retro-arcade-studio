extends RefCounted
## Circus Jump base-building meta: the Circus Camp. Coins (earned in runs) pay
## for building and upgrading five camp structures, and each level also needs
## a number of Circus Jump level stars (earned, never spent). Every structure
## gives a small perk in Continue (campaign levels) and Grand show runs only;
## Daily, Practice, custom shows and ghost races are never affected, so scores
## there stay comparable. Perks are deliberately modest and hard-capped (CAPS).
## Save section "circus_camp" = {structure_id: level}, kept with the rest of
## the progress (and merged by cloud sync, which keeps the higher level).

const GAME := "circus_jump"
const SECTION := "circus_camp"
## Every level: cost (coins), stars (needed, not spent), perk (the value at
## that level) and text. Perk keys: coin_pct, act_coins, lives, net, power_pct.
const STRUCTURES := [
	{"id": "big_top", "name": "Big top tent", "icon": "star", "perk": "coin_pct", "levels": [
		{"cost": 150, "stars": 0, "value": 2, "text": "+2% coins from runs"},
		{"cost": 400, "stars": 12, "value": 4, "text": "+4% coins from runs"},
		{"cost": 900, "stars": 30, "value": 5, "text": "+5% coins from runs"},
	]},
	{"id": "stalls", "name": "Snack stalls", "icon": "coin", "perk": "act_coins", "levels": [
		{"cost": 100, "stars": 0, "value": 5, "text": "+5 coins per act cleared"},
		{"cost": 250, "stars": 8, "value": 10, "text": "+10 coins per act cleared"},
		{"cost": 600, "stars": 25, "value": 15, "text": "+15 coins per act cleared"},
	]},
	{"id": "pens", "name": "Animal pens", "icon": "heart", "perk": "lives", "levels": [
		{"cost": 500, "stars": 20, "value": 1, "text": "+1 life at the start of a show"},
		{"cost": 1200, "stars": 50, "value": 1, "text": "+1 life, and a safety net at the start of a Grand show", "net": true},
	]},
	{"id": "lights", "name": "Spotlights", "icon": "bolt", "perk": "power_pct", "levels": [
		{"cost": 150, "stars": 5, "value": 5, "text": "Power-ups last 5% longer"},
		{"cost": 350, "stars": 20, "value": 10, "text": "Power-ups last 10% longer"},
		{"cost": 800, "stars": 45, "value": 15, "text": "Power-ups last 15% longer"},
	]},
	{"id": "stands", "name": "Grandstands", "icon": "trophy", "perk": "coin_pct", "levels": [
		{"cost": 120, "stars": 0, "value": 1, "text": "+1% coins from runs"},
		{"cost": 300, "stars": 15, "value": 2, "text": "+2% coins from runs"},
		{"cost": 700, "stars": 40, "value": 3, "text": "+3% coins from runs"},
	]},
]
## Hard caps on the combined perks, whatever the save says.
const CAPS := {"coin_pct": 8, "act_coins": 15, "lives": 1, "power_pct": 15}


static func ids() -> Array:
	return STRUCTURES.map(func(s): return s.id)


static func def(id: String) -> Dictionary:
	for s in STRUCTURES:
		if s.id == id:
			return s
	return {}


static func max_level(id: String) -> int:
	return def(id).get("levels", []).size()


static func level(id: String) -> int:
	return clampi(SaveManager.as_int(SaveManager.section(SECTION).get(id, 0)), 0, max_level(id))


static func total_levels() -> int:
	var n := 0
	for s in STRUCTURES:
		n += level(s.id)
	return n


static func max_total() -> int:
	var n := 0
	for s in STRUCTURES:
		n += s.levels.size()
	return n


static func stars() -> int:
	return Progression.total_stars(GAME)


## The next level's {cost, stars, value, text}, or {} when maxed.
static func next(id: String) -> Dictionary:
	var lv := level(id)
	var lvls: Array = def(id).get("levels", [])
	return lvls[lv] if lv < lvls.size() else {}


## {ok, reason} for building / upgrading a structure now.
static func can_upgrade(id: String) -> Dictionary:
	if def(id).is_empty():
		return {"ok": false, "reason": "Unknown structure"}
	var nx := next(id)
	if nx.is_empty():
		return {"ok": false, "reason": "Fully upgraded"}
	if stars() < int(nx.stars):
		return {"ok": false, "reason": "Needs %d stars (you have %d)" % [int(nx.stars), stars()]}
	if not Economy.can_afford(int(nx.cost)):
		return {"ok": false, "reason": "Needs %d coins" % int(nx.cost)}
	return {"ok": true, "reason": ""}


## Builds the next level. Returns true if paid and saved.
static func upgrade(id: String) -> bool:
	if not can_upgrade(id).ok:
		return false
	var nx := next(id)
	if not Economy.spend(int(nx.cost), "camp:%s:%d" % [id, level(id) + 1]):
		return false
	SaveManager.section(SECTION)[id] = level(id) + 1
	SaveManager.mark_dirty()
	return true


## Combined perks of the current camp, capped:
## {coin_pct: int %, act_coins: int, lives: int, net: bool, power_pct: int %}.
static func perks() -> Dictionary:
	var out := {"coin_pct": 0, "act_coins": 0, "lives": 0, "net": false, "power_pct": 0}
	for s in STRUCTURES:
		var lv := level(s.id)
		if lv <= 0:
			continue
		var cur: Dictionary = s.levels[lv - 1]
		out[s.perk] = int(out[s.perk]) + int(cur.value)
		if cur.get("net", false):
			out.net = true
	for k in CAPS:
		out[k] = clampi(int(out[k]), 0, int(CAPS[k]))
	return out


## Modes that use the camp perks.
static func applies(mode: String) -> bool:
	return mode == "levels" or mode == "time"


## One line for the hub / camp screen, e.g. "+5% coins · +1 life".
static func perk_summary(p := {}) -> String:
	if p.is_empty():
		p = perks()
	var parts: Array = []
	if int(p.coin_pct) > 0: parts.append("+%d%% coins" % int(p.coin_pct))
	if int(p.act_coins) > 0: parts.append("+%d coins per act" % int(p.act_coins))
	if int(p.lives) > 0: parts.append("+%d life" % int(p.lives))
	if p.net: parts.append("Grand show safety net")
	if int(p.power_pct) > 0: parts.append("power-ups +%d%%" % int(p.power_pct))
	return "No perks yet" if parts.is_empty() else " · ".join(parts)


static func reset() -> void:
	SaveManager.section(SECTION).clear()
	SaveManager.mark_dirty()
