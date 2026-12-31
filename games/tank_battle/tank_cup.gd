extends RefCounted
## Mini Tank Battle "Tank Cup": a weekly tournament built like Block Master's
## Weekly Cup (block_cup.gd). One seed per ISO week, the same for every player
## (stable hash of the week key): it picks the arena (one of the generated
## stages 21-250, never a boss stage) and the 10 enemy waves. Three attempts a
## week; an attempt counts as soon as it starts and the best counts. Runs are
## on Normal with the stock Ranger tank and no upgrades, like the Daily.
##
## Score (cup points, what the board ranks): tank kills at their usual values
## (scout 100, trooper 200, sniper 300, heavy 400, boss 2000), plus WAVE_BONUS x
## the wave number for each wave cleared, plus WIN_BONUS and LIFE_BONUS per life
## left (up to 5) for clearing all 10 waves. max_score(seed) is the most a week
## can give; every week stays under BOARD_MAX (100,000), the cap on the board.
##
## The best goes to the Baniantree weekly board "ra-tank-cup" through
## GlobalBoards (optional board: if it isn't registered the post is dropped
## quietly and the best stays on this device).
##
## Save: section "tank_cup" = {"week": "2026-W53", "used": int, "scores": [int...],
##   "best": int, "history": {"2026-W52": best...}}

const MODE := "cup"
const BOARD := "ra-tank-cup"
const ATTEMPTS := 3
const SCREEN := "res://games/tank_battle/tank_cup_screen.gd"
const KEEP_WEEKS := 8
const WAVES := 10
const WAVE_BONUS := 500        # x wave number, per wave cleared (27,500 for all 10)
const WIN_BONUS := 3000        # clearing wave 10
const LIFE_BONUS := 500        # per life left at the end, up to MAX_LIFE_BONUS lives
const MAX_LIFE_BONUS := 5
const BOARD_MAX := 100000
const FIRST_ARENA := 21
const MAX_ALIVE := 4


## The cup for the week of `date` (today if empty): {key, year, week, seed, arena, starts, ends}.
static func cup_for(date := "") -> Dictionary:
	if date == "":
		date = WeekClock.today()
	var iso := WeekClock.iso_week(date)
	var mon := WeekClock.monday(date)
	var s := seed_for(iso.key)
	return {"key": iso.key, "year": iso.year, "week": iso.week, "seed": s, "arena": arena_for(s),
		"starts": mon, "ends": WeekClock.date_of(WeekClock.day_index(mon) + 7)}


## The week's seed ("2026-W53" -> int). Stable on every platform.
static func seed_for(week_key: String) -> int:
	return WeekClock.stable_hash("ra-tank-cup@" + week_key)


## The arena: a generated stage from FIRST_ARENA..COUNT that isn't a boss stage.
static func arena_for(s: int) -> int:
	var pool: Array = []
	for st in range(FIRST_ARENA, TankLevels.COUNT + 1):
		if not TankLevels.is_boss(st):
			pool.append(st)
	return int(pool[s % pool.size()])


## Enemy kinds for wave w (1..WAVES), the same for everyone this week.
## Waves grow from 6 to 20 tanks and lean heavier; waves 5 and 10 end with a boss.
static func wave_roster(s: int, w: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = (s + w * 104729) & 0x7fffffff
	var out: Array[String] = []
	var n := mini(4 + w * 2, 20)
	var t := (w - 1) / float(WAVES - 1)      # 0 on wave 1 -> 1 on wave 10
	for i in n:
		var r := rng.randf()
		var kind := "scout"
		if r < 0.05 + 0.25 * t:
			kind = "heavy"
		elif r < 0.12 + 0.38 * t:
			kind = "sniper"
		elif r < 0.55 + 0.2 * t:
			kind = "trooper"
		out.append(kind)
	if w % 5 == 0:
		out.append("boss")
	return out


static func wave_bonus(w: int) -> int:
	return WAVE_BONUS * w


static func win_bonus(lives: int) -> int:
	return WIN_BONUS + LIFE_BONUS * clampi(lives, 0, MAX_LIFE_BONUS)


## The most cup points this week's waves can give (every tank, every wave, 5 lives left).
static func max_score(s: int) -> int:
	var total := win_bonus(MAX_LIFE_BONUS)
	for w in range(1, WAVES + 1):
		total += wave_bonus(w)
		for k in wave_roster(s, w):
			total += int(TankLevels.KINDS[k].score)
	return total


static func data() -> Dictionary:
	var d := SaveManager.section("tank_cup")
	var key: String = WeekClock.iso_week(WeekClock.today()).key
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


## Uses one attempt. Returns {ok, attempt (1..3), week, seed, arena}; ok is false when none are left.
static func begin_attempt() -> Dictionary:
	var d := data()
	var c := cup_for()
	if used() >= ATTEMPTS:
		return {"ok": false, "attempt": ATTEMPTS, "week": c.key, "seed": c.seed, "arena": c.arena}
	d.used = used() + 1
	SaveManager.mark_dirty()
	SaveManager.flush()   # an attempt counts even if the app is closed mid-run
	Analytics.track("tank_cup_attempt", {"week": c.key, "attempt": d.used})
	return {"ok": true, "attempt": int(d.used), "week": c.key, "seed": c.seed, "arena": c.arena}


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
	b.name = "TankCup"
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
	var t := UIKit.label("Tank Cup  ·  week %d" % int(c.week), "Heading")
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var left := attempts_left()
	var sub := UIKit.label("%s  ·  best %d  ·  ends in %s" % [("%d of %d tries left" % [left, ATTEMPTS]) if left > 0 else "All tries used", best(),
		WeekClock.countdown_text(WeekClock.seconds_left()).get_slice(":", 0) + "h"], "Small")
	sub.name = "TankCupSub"
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(sub)
	h.add_child(v)
	h.add_child(ArcadeIcon.make("right", 26, Tokens.TEXT_MUTED))
	b.content.add_child(h)
	b.pressed.connect(func(): Router.goto(SCREEN, {"game_id": game.id}))
	return [b]
