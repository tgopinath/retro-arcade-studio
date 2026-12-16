class_name Seasons
extends RefCounted
## Seasonal events, fully offline and driven by the phone's calendar.
##
## Four events repeat every year. While one runs, every game shows an event
## card on its hub: points from every finished run (any mode, any difficulty)
## add up, and three reward tiers pay coins. Clearing the top tier earns the
## event's badge. Goals scale with each game's daily target, so a 30-point
## Snake run and a 3000-point Tank run feel the same.
##
## Save: section "seasons"[event_key] = {game_id: {pts, tier}, "badges": [game_id...]}
## where event_key is e.g. "winter-2026" (a December–January event keeps the
## key of the year it started in).

const EVENTS := [
	{"id": "winter", "title": "Winter Festival", "from": [12, 1], "to": [1, 15], "color": "#7fe7ff", "icon": "star",
		"desc": "Snow on the arcade! Every run adds festival points."},
	{"id": "spring", "title": "Spring Bloom", "from": [3, 1], "to": [4, 15], "color": "#ff9ad5", "icon": "heart",
		"desc": "Flowers everywhere. Play any mode to grow your bloom points."},
	{"id": "summer", "title": "Summer Splash", "from": [6, 1], "to": [7, 15], "color": "#ffc93c", "icon": "bolt",
		"desc": "Hot days, high scores. Every run counts toward the splash."},
	{"id": "lights", "title": "Festival of Lights", "from": [10, 15], "to": [11, 20], "color": "#ff9f5a", "icon": "medal",
		"desc": "Lamps and fireworks. Light all three lamps with points from any run."},
]
const TIER_MULT := [3, 10, 25]      # x the game's daily base target
const TIER_COINS := [60, 120, 250]

## Tests set this to fake a date ("YYYY-MM-DD").
static var date_override := ""


static func today() -> String:
	return date_override if date_override != "" else Time.get_date_string_from_system()


static func _md(date: String) -> Array:
	var p := date.split("-")
	return [int(p[0]), int(p[1]), int(p[2])]


static func _in_range(m: int, d: int, from: Array, to: Array) -> bool:
	var v := m * 100 + d
	var a: int = from[0] * 100 + from[1]
	var b: int = to[0] * 100 + to[1]
	if a <= b:
		return v >= a and v <= b
	return v >= a or v <= b      # wraps over New Year


## The running event, or {} between events. Adds key, days_left and end date.
static func current(date := "") -> Dictionary:
	var ymd := _md(date if date != "" else today())
	for e in EVENTS:
		if _in_range(ymd[1], ymd[2], e.from, e.to):
			var start_year: int = ymd[0]
			var wraps: bool = e.from[0] > e.to[0]
			if wraps and ymd[1] <= e.to[0]:
				start_year -= 1
			var end_year: int = start_year + (1 if wraps else 0)
			var end := "%04d-%02d-%02d" % [end_year, e.to[0], e.to[1]]
			var now := Time.get_unix_time_from_datetime_string("%04d-%02d-%02d" % ymd)
			var out: Dictionary = e.duplicate()
			out["key"] = "%s-%d" % [e.id, start_year]
			out["ends"] = end
			out["days_left"] = int((Time.get_unix_time_from_datetime_string(end) - now) / 86400) + 1
			return out
	return {}


## The next event to start and how many days away it is: {title, days}.
static func next_event(date := "") -> Dictionary:
	var ymd := _md(date if date != "" else today())
	var now := Time.get_unix_time_from_datetime_string("%04d-%02d-%02d" % ymd)
	var best := {}
	for e in EVENTS:
		for y in [ymd[0], ymd[0] + 1]:
			var t := Time.get_unix_time_from_datetime_string("%04d-%02d-%02d" % [y, e.from[0], e.from[1]])
			if t > now and (best.is_empty() or t < best.t):
				best = {"title": e.title, "t": t, "days": int((t - now) / 86400)}
	return best


static func goals(game_id: String) -> Array:
	var g: GameDescriptor = Games.get_game(game_id)
	var base := int(g.daily.get("base_target", 200)) if g else 200
	var out: Array = []
	for m in TIER_MULT:
		out.append(maxi(10, base * m))
	return out


static func _state(key: String, game_id: String) -> Dictionary:
	var s := SaveManager.section("seasons")
	if not s.has(key):
		s[key] = {}
	if not s[key].has(game_id):
		s[key][game_id] = {"pts": 0, "tier": 0}
	return s[key][game_id]


## Progress in the running event: {active, event, pts, tier, goals, badge}.
static func progress(game_id: String) -> Dictionary:
	var e := current()
	if e.is_empty():
		return {"active": false}
	var st := _state(e.key, game_id)
	return {"active": true, "event": e, "pts": SaveManager.as_int(st.pts), "tier": SaveManager.as_int(st.tier),
		"goals": goals(game_id), "badge": SaveManager.as_int(st.tier) >= TIER_MULT.size()}


## Called by BaseGame at game over. Adds points, pays any tiers reached and
## returns {event, added, pts, paid: [coins...]} ({} between events).
static func report(game_id: String, points: int) -> Dictionary:
	var e := current()
	if e.is_empty() or points <= 0:
		return {}
	var st := _state(e.key, game_id)
	st.pts = SaveManager.as_int(st.pts) + points
	var g := goals(game_id)
	var paid: Array = []
	while SaveManager.as_int(st.tier) < g.size() and st.pts >= g[SaveManager.as_int(st.tier)]:
		var t := SaveManager.as_int(st.tier)
		Economy.add_coins(TIER_COINS[t], "event:" + str(e.key))
		paid.append(TIER_COINS[t])
		st.tier = t + 1
		if st.tier >= g.size():
			Achievements.add_stat(game_id, "event_badges")
	SaveManager.mark_dirty()
	Analytics.track("event_points", {"game": game_id, "event": e.key, "points": points})
	return {"event": e, "added": points, "pts": st.pts, "paid": paid}


## Event badges earned across all games and years (shown on the main menu).
static func badge_count() -> int:
	var n := 0
	var s := SaveManager.section("seasons")
	for key in s:
		for gid in s[key]:
			if SaveManager.as_int(s[key][gid].get("tier", 0)) >= TIER_MULT.size():
				n += 1
	return n
