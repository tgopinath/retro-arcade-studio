extends Screen
## Balloon Pop "Sky events" screen: this week's event with a live countdown,
## its rules, the three reward tiers and your best, the events coming up and
## the event badges. Params: {game_id}.

const Events := preload("res://games/balloon_pop/balloon_events.gd")
const GAME := "balloon_pop"

var game: GameDescriptor
var _countdown: Label
var _tick := 0.0


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Sky events")
	var pr := Events.progress()
	var e: Dictionary = pr.event
	var col := Color(e.color)

	# This week's event
	var hero := UIKit.card()
	hero.name = "EventHero"
	var hv := UIKit.vbox(10)
	var top := UIKit.hbox(16)
	var em := PanelContainer.new()
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color(col, 0.22)
	esb.set_corner_radius_all(999)
	esb.set_content_margin_all(16)
	em.add_theme_stylebox_override("panel", esb)
	em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	em.add_child(ArcadeIcon.make(str(e.icon), 52, col.lightened(0.2)))
	top.add_child(em)
	var tv := UIKit.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UIKit.caption("THIS WEEK  ·  %s" % e.week))
	var title := UIKit.label(str(e.title), "Title")
	title.name = "EventTitle"
	title.add_theme_color_override("font_color", col.lightened(0.15))
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(title)
	top.add_child(tv)
	hv.add_child(top)
	hv.add_child(UIKit.label(str(e.desc), "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	var cd := UIKit.hbox(10)
	cd.add_child(ArcadeIcon.make("calendar", 30, Tokens.ACCENT))
	_countdown = UIKit.label("", "Heading")
	_countdown.name = "EventCountdown"
	_countdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cd.add_child(_countdown)
	hv.add_child(cd)
	_update_countdown()
	var play := UIKit.button("Play %s" % e.title, "PrimaryButton", "play", play_event, Tokens.BUTTON_H, col)
	play.name = "PlayEvent"
	(play as ArcadeButton).pulse = true
	hv.add_child(play)
	hero.add_child(hv)
	body.add_child(hero)

	# Rules
	body.add_child(section_title("RULES"))
	var rules := UIKit.card()
	var rv := UIKit.vbox(10)
	for r in e.rules:
		var row := UIKit.hbox(12)
		var ic := ArcadeIcon.make("check", 26, col)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		var l := UIKit.label(str(r), "", HORIZONTAL_ALIGNMENT_LEFT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		rv.add_child(row)
	rv.add_child(UIKit.label("Normal difficulty and the Classic balloon for everyone. Gadgets work as usual.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true))
	rules.add_child(rv)
	body.add_child(rules)

	# Rewards
	body.add_child(section_title("REWARDS THIS WEEK"))
	var rw := UIKit.card()
	rw.name = "EventRewards"
	var wv := UIKit.vbox(10)
	var tiers := UIKit.hbox(10)
	var goals: Array = pr.goals
	for i in goals.size():
		var got: bool = int(pr.tier) > i
		var chip := UIKit.badge("%d pts  ·  +%d¢" % [int(goals[i]), Events.TIER_COINS[i]],
			col if got else Tokens.SURFACE_3, Tokens.TEXT_ON_ACCENT if got else Tokens.TEXT)
		chip.name = "Tier_%d" % (i + 1)
		(chip.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiers.add_child(chip)
	wv.add_child(tiers)
	var bar := UIKit.SegmentBar.new()
	bar.value = clampf(float(pr.best) / float(goals.back()), 0.0, 1.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(bar)
	var best := UIKit.label("Your best this week: %d  ·  %d runs" % [int(pr.best), int(pr.runs)], "Small")
	best.name = "EventBest"
	wv.add_child(best)
	var bl := UIKit.label(("Badge earned: %s!" % e.badge) if pr.badge else ("Reach %d points to earn the %s badge." % [int(goals.back()), e.badge]), "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
	if pr.badge:
		bl.add_theme_color_override("font_color", Tokens.SUCCESS)
	wv.add_child(bl)
	rw.add_child(wv)
	body.add_child(rw)

	# Coming up
	body.add_child(section_title("COMING UP"))
	var up := UIKit.card()
	up.name = "EventSchedule"
	var uv := UIKit.vbox(12)
	var sched := Events.schedule(5)
	for k in range(1, sched.size()):
		var n: Dictionary = sched[k]
		var row := UIKit.hbox(14)
		row.add_child(ArcadeIcon.make(str(n.icon), 32, Color(n.color)))
		var nl := UIKit.label(str(n.title), "")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		row.add_child(nl)
		row.add_child(UIKit.label(WeekClock.short_date(str(n.starts)), "Small"))
		uv.add_child(row)
	uv.add_child(UIKit.label("Events change every Monday at midnight. Everyone plays the same event on the same week.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true))
	up.add_child(uv)
	body.add_child(up)

	# Badges
	body.add_child(section_title("EVENT BADGES  ·  %d / %d" % [Events.badge_count(), Events.EVENTS.size()]))
	var grid := GridContainer.new()
	grid.name = "EventBadges"
	grid.columns = 3   # the column is never wider than MAX_CONTENT_W
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for ev in Events.EVENTS:
		grid.add_child(_badge_tile(ev))
	body.add_child(grid)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(body.get_children(), 0.04)


func _badge_tile(ev: Dictionary) -> Control:
	var n := Events.badge_times(ev.id)
	var col := Color(ev.color)
	var p := UIKit.card("Inset")
	p.name = "Badge_" + str(ev.id)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UIKit.vbox(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := ArcadeIcon.make(str(ev.icon) if n > 0 else "lock", 44, col if n > 0 else Tokens.TEXT_FAINT)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := UIKit.label(str(ev.badge), "Small", HORIZONTAL_ALIGNMENT_CENTER)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if n == 0:
		l.add_theme_color_override("font_color", Tokens.TEXT_FAINT)
	v.add_child(l)
	v.add_child(UIKit.label(("x%d" % n) if n > 0 else str(ev.title), "Small", HORIZONTAL_ALIGNMENT_CENTER))
	p.add_child(v)
	return p


func play_event() -> void:
	Router.goto(game.scene, {"game_id": GAME, "mode": Events.MODE, "event": str(Events.event_for().id), "difficulty": "normal"})


func _update_countdown() -> void:
	if _countdown:
		_countdown.text = "Ends in %s" % WeekClock.countdown_text(WeekClock.seconds_left())


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		_update_countdown()
