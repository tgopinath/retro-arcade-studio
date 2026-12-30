extends RefCounted
## Balloon Pop sky events: limited-time modes that rotate every week.
##
## One event runs per Monday-to-Sunday week, picked from the week number, so
## every player sees the same event on the same date without a server. Each
## event changes the rules of a run (mode "event"), has three score tiers that
## pay coins once per week, and the top tier earns the event's badge. A badge
## can be earned again in a later run of the same event (the count is shown).
##
## Save: section "balloon_events" = {
##   "weeks": {"2026-W53": {"event": id, "best": int, "tier": int, "runs": int}},
##   "badges": {event_id: times_earned}}

const MODE := "event"
const SCREEN := "res://games/balloon_pop/balloon_events_screen.gd"
const TIER_COINS := [40, 90, 180]
const GOLD_TIME := 75.0
const KEEP_WEEKS := 12
## Shifts the rotation so the first event of the cycle lands on a chosen week.
const ROTATION_OFFSET := 0

## Gameplay knobs read by BalloonGame: hazard (obstacle spacing multiplier),
## score_mult (pop points), timer (seconds, 0 = none).
const EVENTS := [
	{"id": "night", "title": "Night Flight", "icon": "star", "color": "#8fa8ff", "badge": "Night Owl",
		"desc": "The lights are out. Only the lantern glow around your balloon shows the way.",
		"rules": ["Darkness everywhere except a small glow around you", "Targets carry tiny lights so you can find them", "Every pop scores x1.5"],
		"goals": [400, 1200, 2400], "hazard": 1.15, "score_mult": 1.5, "timer": 0.0},
	{"id": "wind", "title": "Wind Storm", "icon": "restart", "color": "#7fe7ff", "badge": "Storm Chaser",
		"desc": "Gusts shove you up and down. Watch the arrows and ride them out.",
		"rules": ["An arrow warns which way the next gust will push", "Gusts last about a second and push hard", "Hazards come a little further apart"],
		"goals": [400, 1200, 2400], "hazard": 1.25, "score_mult": 1.0, "timer": 0.0},
	{"id": "reverse", "title": "Reverse Gravity", "icon": "down", "color": "#b46cff", "badge": "Upside Flyer",
		"desc": "The sky is upside down: you drift up, and holding pulls you down.",
		"rules": ["Let go to rise, hold to sink", "The ceiling is spiky, the ground is soft and bouncy", "Hazards come a little further apart"],
		"goals": [300, 900, 2000], "hazard": 1.3, "score_mult": 1.0, "timer": 0.0},
	{"id": "gold", "title": "Golden Rush", "icon": "coin", "color": "#ffc93c", "badge": "Gold Digger",
		"desc": "75 seconds of nothing but gold balloons. Every pop pays a coin.",
		"rules": ["75-second timer", "Every balloon is gold: +1 coin each", "Fewer hazards, so chain long combos"],
		"goals": [800, 2400, 4800], "hazard": 1.6, "score_mult": 1.0, "timer": GOLD_TIME},
	{"id": "kite", "title": "Boss Kite", "icon": "trophy", "color": "#ff5a7a", "badge": "Kite Tamer",
		"desc": "A giant kite rules the sky and fires thorn seeds. Pop balloons to tear its sail.",
		"rules": ["Every balloon you pop hits the kite", "Dodge the thorn seeds it fires at you", "Bring it down for +1000 points"],
		"goals": [600, 1500, 2800], "hazard": 1.4, "score_mult": 1.0, "timer": 0.0, "kite_hp": 24},
]


static func by_id(id: String) -> Dictionary:
	for e in EVENTS:
		if e.id == id:
			return e
	return {}


## The event running in the week of `date` (today if empty), with its week
## key, start (Monday) and end (next Monday) dates.
static func event_for(date := "") -> Dictionary:
	if date == "":
		date = WeekClock.today()
	var e: Dictionary = EVENTS[posmod(WeekClock.week_index(date) + ROTATION_OFFSET, EVENTS.size())].duplicate(true)
	var mon := WeekClock.monday(date)
	e["week"] = WeekClock.iso_week(date).key
	e["starts"] = mon
	e["ends"] = WeekClock.date_of(WeekClock.day_index(mon) + 7)
	return e


## This week's event and the next `count - 1`, in order.
static func schedule(count := 5, date := "") -> Array:
	if date == "":
		date = WeekClock.today()
	var mon := WeekClock.day_index(WeekClock.monday(date))
	var out: Array = []
	for k in count:
		out.append(event_for(WeekClock.date_of(mon + k * 7)))
	return out


## Run setup: an explicit id (tests, or a run that started before Monday)
## else this week's event. Always carries a week key.
static func for_run(id := "") -> Dictionary:
	var cur := event_for()
	if id == "" or id == cur.id:
		return cur
	var e := by_id(id)
	if e.is_empty():
		return cur
	e = e.duplicate(true)
	e["week"] = cur.week
	e["starts"] = cur.starts
	e["ends"] = cur.ends
	return e


# --- progress and rewards ------------------------------------------------------

static func data() -> Dictionary:
	var d := SaveManager.section("balloon_events")
	if not d.has("weeks"):
		d["weeks"] = {}
	if not d.has("badges"):
		d["badges"] = {}
	return d


static func _week_state(week: String, event_id: String) -> Dictionary:
	var weeks: Dictionary = data().weeks
	if not weeks.has(week) or str(weeks[week].get("event", "")) != event_id:
		weeks[week] = {"event": event_id, "best": 0, "tier": 0, "runs": 0}
		# Keep the save small: only the latest weeks.
		var keys := weeks.keys()
		keys.sort()
		while keys.size() > KEEP_WEEKS:
			weeks.erase(keys.pop_front())
	return weeks[week]


## {event, best, tier, runs, goals, badge (earned this week), badges (times ever)}.
static func progress(date := "") -> Dictionary:
	var e := event_for(date)
	var st: Dictionary = data().weeks.get(e.week, {})
	var mine: bool = str(st.get("event", "")) == str(e.id)
	var tier := SaveManager.as_int(st.get("tier", 0)) if mine else 0
	return {"event": e, "best": SaveManager.as_int(st.get("best", 0)) if mine else 0, "tier": tier,
		"runs": SaveManager.as_int(st.get("runs", 0)) if mine else 0, "goals": e.goals,
		"badge": tier >= TIER_COINS.size(), "badges": badge_times(e.id)}


## Tier reached by a score (0..3).
static func tier_for(event_id: String, points: int) -> int:
	var goals: Array = by_id(event_id).get("goals", [])
	var t := 0
	for g in goals:
		if points >= int(g):
			t += 1
	return t


## Called at the end of an event run. Pays newly reached tiers (once per week)
## and grants the badge on the top tier. Returns {best, new_best, tier, paid: [coins], badge}.
static func report(event_id: String, week: String, points: int) -> Dictionary:
	var e := by_id(event_id)
	if e.is_empty():
		return {}
	var st := _week_state(week, event_id)
	st.runs = SaveManager.as_int(st.runs) + 1
	var new_best := points > SaveManager.as_int(st.best)
	st.best = maxi(SaveManager.as_int(st.best), points)
	var before := SaveManager.as_int(st.tier)
	var reached := tier_for(event_id, points)
	var paid: Array = []
	var badge := false
	for t in range(before, reached):
		Economy.add_coins(TIER_COINS[t], "event:" + event_id)
		paid.append(TIER_COINS[t])
		if t == TIER_COINS.size() - 1:
			badge = true
			var b: Dictionary = data().badges
			b[event_id] = SaveManager.as_int(b.get(event_id, 0)) + 1
			Achievements.add_stat("balloon_pop", "event_badges")
	st.tier = maxi(before, reached)
	SaveManager.mark_dirty()
	Analytics.track("sky_event_run", {"event": event_id, "week": week, "score": points, "tier": st.tier})
	return {"best": st.best, "new_best": new_best, "tier": st.tier, "paid": paid, "badge": badge}


static func badge_times(event_id: String) -> int:
	return SaveManager.as_int(data().badges.get(event_id, 0))


## How many different event badges this player has.
static func badge_count() -> int:
	var n := 0
	for e in EVENTS:
		if badge_times(e.id) > 0:
			n += 1
	return n


# --- hub hook (descriptor "hub_extras") ----------------------------------------

## Hub card: this week's event, its countdown and your best; opens the events screen.
static func build(game: GameDescriptor, _th: Dictionary) -> Array:
	var pr := progress()
	var e: Dictionary = pr.event
	var col := Color(e.color)
	var b := UIKit.tile(150, col)
	b.name = "SkyEvents"
	var h := UIKit.hbox(16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.22)
	sb.set_corner_radius_all(999)
	sb.set_content_margin_all(14)
	badge.add_theme_stylebox_override("panel", sb)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(ArcadeIcon.make(str(e.icon), 38, col.lightened(0.2)))
	h.add_child(badge)
	var v := UIKit.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := UIKit.label("Sky event: %s" % e.title, "Heading")
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.add_theme_color_override("font_color", col.lightened(0.15))
	v.add_child(t)
	var sub := UIKit.label("Ends in %s  ·  best %d  ·  %d/3 rewards" % [WeekClock.countdown_text(WeekClock.seconds_left()).get_slice(":", 0) + "h", int(pr.best), int(pr.tier)], "Small")
	sub.name = "SkyEventsSub"
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(sub)
	h.add_child(v)
	h.add_child(ArcadeIcon.make("right", 26, Tokens.TEXT_MUTED))
	b.content.add_child(h)
	b.pressed.connect(func(): Router.goto(SCREEN, {"game_id": game.id}))
	return [b]
