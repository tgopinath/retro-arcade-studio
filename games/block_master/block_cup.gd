extends RefCounted
## Block Master "Weekly Cup": one seeded piece order per ISO week, the same for
## every player (the seed comes from the week key through a stable hash), three
## attempts a week and the best score counts. An attempt is used as soon as it
## starts, so quitting doesn't give a free retry. The best score goes to the
## Baniantree weekly board "ra-block-cup" through GlobalBoards; if that board
## isn't reachable (offline, Android, or not registered yet) the cup still
## works and keeps the best on this device.
##
## Save: section "block_cup" = {"week": "2026-W53", "used": int, "scores": [int...],
##   "best": int, "history": {"2026-W52": best...}}

const MODE := "cup"
const BOARD := "ra-block-cup"
const ATTEMPTS := 3
const SCREEN := "res://games/block_master/block_cup_screen.gd"
const KEEP_WEEKS := 8


## The cup for the week of `date` (today if empty): {key, year, week, seed, starts, ends}.
static func cup_for(date := "") -> Dictionary:
	if date == "":
		date = WeekClock.today()
	var iso := WeekClock.iso_week(date)
	var mon := WeekClock.monday(date)
	return {"key": iso.key, "year": iso.year, "week": iso.week, "seed": seed_for(iso.key),
		"starts": mon, "ends": WeekClock.date_of(WeekClock.day_index(mon) + 7)}


## The piece-order seed for a week key ("2026-W53"). Stable on every platform.
static func seed_for(week_key: String) -> int:
	return WeekClock.stable_hash("ra-block-cup@" + week_key)


static func data() -> Dictionary:
	var d := SaveManager.section("block_cup")
	var key: String = cup_for().key
	if str(d.get("week", "")) != key:
		# A new week: file last week's best and start fresh.
		if not d.has("history"):
			d["history"] = {}
		if str(d.get("week", "")) != "" and SaveManager.as_int(d.get("best", 0)) > 0:
			d.history[str(d.week)] = SaveManager.as_int(d.best)
			var keys: Array = d.history.keys()
			keys.sort()
			while keys.size() > KEEP_WEEKS:
				d.history.erase(keys.pop_front())
		d["week"] = key
		d["used"] = 0
		d["scores"] = []
		d["best"] = 0
	if not d.has("history"):
		d["history"] = {}
	return d


static func used() -> int:
	return clampi(SaveManager.as_int(data().get("used", 0)), 0, ATTEMPTS)


static func attempts_left() -> int:
	return ATTEMPTS - used()


static func best() -> int:
	return SaveManager.as_int(data().get("best", 0))


static func scores() -> Array:
	return data().get("scores", [])


## Uses one attempt. Returns {ok, attempt (1..3), week, seed}; ok is false when none are left.
static func begin_attempt() -> Dictionary:
	var d := data()
	var c := cup_for()
	if used() >= ATTEMPTS:
		return {"ok": false, "attempt": ATTEMPTS, "week": c.key, "seed": c.seed}
	d.used = used() + 1
	SaveManager.mark_dirty()
	SaveManager.flush()   # an attempt counts even if the app is closed mid-run
	Analytics.track("cup_attempt", {"week": c.key, "attempt": d.used})
	return {"ok": true, "attempt": int(d.used), "week": c.key, "seed": c.seed}


## Records a finished attempt for its week. Returns {best, new_best}.
static func record(week_key: String, points: int) -> Dictionary:
	var d := data()
	if str(d.week) != week_key:
		# The week rolled over mid-run: it counts for the week it started in.
		var h: Dictionary = d.history
		var was := SaveManager.as_int(h.get(week_key, 0))
		h[week_key] = maxi(was, points)
		SaveManager.mark_dirty()
		return {"best": maxi(was, points), "new_best": points > was}
	(d.scores as Array).append(points)
	var nb := points > SaveManager.as_int(d.best)
	d.best = maxi(SaveManager.as_int(d.best), points)
	SaveManager.mark_dirty()
	return {"best": int(d.best), "new_best": nb}


## Past weeks, newest first: [[week_key, best], ...].
static func history() -> Array:
	var h: Dictionary = data().history
	var keys := h.keys()
	keys.sort()
	keys.reverse()
	var out: Array = []
	for k in keys:
		out.append([str(k), SaveManager.as_int(h[k])])
	return out


# --- hub hook (descriptor "hub_extras") ----------------------------------------

static func build(game: GameDescriptor, th: Dictionary) -> Array:
	var c := cup_for()
	var col := Color(th.primary)
	var b := UIKit.tile(150, col)
	b.name = "WeeklyCup"
	var h := UIKit.hbox(16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Tokens.ACCENT, 0.2)
	sb.set_corner_radius_all(999)
	sb.set_content_margin_all(14)
	badge.add_theme_stylebox_override("panel", sb)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(ArcadeIcon.make("trophy", 38, Tokens.ACCENT))
	h.add_child(badge)
	var v := UIKit.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := UIKit.label("Weekly Cup  ·  week %d" % int(c.week), "Heading")
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var left := attempts_left()
	var sub := UIKit.label("%s  ·  best %d  ·  ends in %s" % [("%d of %d tries left" % [left, ATTEMPTS]) if left > 0 else "All tries used", best(),
		WeekClock.countdown_text(WeekClock.seconds_left()).get_slice(":", 0) + "h"], "Small")
	sub.name = "WeeklyCupSub"
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(sub)
	h.add_child(v)
	h.add_child(ArcadeIcon.make("right", 26, Tokens.TEXT_MUTED))
	b.content.add_child(h)
	b.pressed.connect(func(): Router.goto(SCREEN, {"game_id": game.id}))
	return [b]
