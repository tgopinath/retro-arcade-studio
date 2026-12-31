extends Screen
## Mini Tank Battle "Tank Cup" screen (built like Block Master's Weekly Cup
## screen): this week's cup with a live countdown, the arena and waves, the three
## attempts, your best, the rules and scoring, the weekly board and past cups.
## Params: {game_id}.

const Cup := preload("res://games/tank_battle/tank_cup.gd")
const GAME := "tank_battle"

var game: GameDescriptor
var _countdown: Label
var _tick := 0.0
var _week := ""


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Tank Cup")
	var c := Cup.cup_for()
	_week = str(c.key)
	var left := Cup.attempts_left()

	var hero := UIKit.card()
	hero.name = "CupHero"
	var hv := UIKit.vbox(12)
	var top := UIKit.hbox(16)
	var em := PanelContainer.new()
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color(Tokens.ACCENT, 0.2)
	esb.set_corner_radius_all(999)
	esb.set_content_margin_all(16)
	em.add_theme_stylebox_override("panel", esb)
	em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	em.add_child(ArcadeIcon.make("trophy", 52, Tokens.ACCENT))
	top.add_child(em)
	var tv := UIKit.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UIKit.caption("%s  ·  %s TO %s" % [c.key, WeekClock.short_date(str(c.starts)).to_upper(), WeekClock.short_date(WeekClock.date_of(WeekClock.day_index(str(c.ends)) - 1)).to_upper()]))
	var title := UIKit.label("Week %d cup" % int(c.week), "Title")
	title.clip_text = true
	tv.add_child(title)
	var arena := UIKit.label("Arena: stage %d  ·  %d waves" % [int(c.arena), Cup.WAVES], "Muted")
	arena.name = "CupArena"
	arena.clip_text = true
	arena.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(arena)
	top.add_child(tv)
	hv.add_child(top)
	var cd := UIKit.hbox(10)
	cd.add_child(ArcadeIcon.make("calendar", 30, Tokens.ACCENT))
	_countdown = UIKit.label("", "Heading")
	_countdown.name = "CupCountdown"
	_countdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cd.add_child(_countdown)
	hv.add_child(cd)
	_update_countdown()

	# Best score and the three attempt pips
	var stats := UIKit.hbox(12)
	var bestc := UIKit.card("Inset")
	bestc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bv := UIKit.vbox(0)
	bv.add_child(UIKit.caption("YOUR BEST"))
	var best := UIKit.label(str(Cup.best()), "Display")
	best.name = "CupBest"
	best.add_theme_font_size_override("font_size", Tokens.fs(56))
	best.add_theme_color_override("font_color", Tokens.ACCENT)
	bv.add_child(best)
	bestc.add_child(bv)
	stats.add_child(bestc)
	var triesc := UIKit.card("Inset")
	triesc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var trv := UIKit.vbox(8)
	trv.add_child(UIKit.caption("ATTEMPTS"))
	var pips := UIKit.hbox(10)
	pips.name = "CupPips"
	var sc := Cup.scores()
	for i in Cup.ATTEMPTS:
		var used := i < Cup.used()
		var pip := UIKit.badge(str(sc[i]) if i < sc.size() else ("•" if used else str(i + 1)),
			Tokens.SURFACE_3 if used else game.color, Tokens.TEXT if used else Tokens.on_color(game.color))
		pip.name = "Pip_%d" % (i + 1)
		(pip.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pips.add_child(pip)
	trv.add_child(pips)
	triesc.add_child(trv)
	stats.add_child(triesc)
	hv.add_child(stats)

	var play: Button
	if left > 0:
		play = UIKit.button("Start attempt %d of %d" % [Cup.used() + 1, Cup.ATTEMPTS], "PrimaryButton", "play", play_cup, Tokens.BUTTON_H, game.color)
		(play as ArcadeButton).pulse = true
	else:
		play = UIKit.button("No attempts left  ·  new cup Monday", "Button", "lock", func():
			UI.toast("All 3 attempts used. A new cup starts Monday.", "lock", Tokens.TEXT_MUTED), Tokens.BUTTON_H)
	play.name = "PlayCup"
	hv.add_child(play)
	hero.add_child(hv)
	body.add_child(hero)

	# Rules
	body.add_child(section_title("RULES"))
	var rules := UIKit.card()
	var rv := UIKit.vbox(10)
	for r in ["Everyone gets the same arena and the same 10 enemy waves this week",
			"3 attempts per week. An attempt counts as soon as it starts",
			"Normal, the stock Ranger tank and no upgrades, so every tank is equal",
			"Points: every tank you destroy, plus %d x the wave number for each wave cleared" % Cup.WAVE_BONUS,
			"Clear all %d waves for +%d and +%d per life left. Your best attempt is your cup score" % [Cup.WAVES, Cup.WIN_BONUS, Cup.LIFE_BONUS]]:
		var row := UIKit.hbox(12)
		var ic := ArcadeIcon.make("check", 26, game.color)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		var l := UIKit.label(r, "", HORIZONTAL_ALIGNMENT_LEFT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		rv.add_child(row)
	rules.add_child(rv)
	body.add_child(rules)

	# Board
	var lb := UIKit.button("Weekly board", "SecondaryButton", "medal", func():
		Router.goto(LeaderboardScreen.PATH, {"game_id": GAME, "board": Cup.BOARD}), Tokens.BUTTON_H_SM)
	lb.name = "CupBoard"
	body.add_child(lb)
	var note := UIKit.label("Your best goes up on the weekly board on the web version. Offline, it's kept on this device and sent later.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	body.add_child(note)

	# Past cups
	var hist := Cup.history()
	if not hist.is_empty():
		body.add_child(section_title("PAST CUPS"))
		var hc := UIKit.card()
		hc.name = "CupHistory"
		var hcv := UIKit.vbox(8)
		for e in hist.slice(0, 4):
			var row := UIKit.hbox(12)
			var k := UIKit.label(str(e[0]), "Muted")
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(k)
			row.add_child(UIKit.label(str(e[1]), "Heading"))
			hcv.add_child(row)
		hc.add_child(hcv)
		body.add_child(hc)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(body.get_children(), 0.04)


func play_cup() -> void:
	if Cup.attempts_left() <= 0:
		UI.toast("All 3 attempts used. A new cup starts Monday.", "lock", Tokens.TEXT_MUTED)
		return
	Router.goto(game.scene, {"game_id": GAME, "mode": Cup.MODE, "difficulty": "normal"})


func _update_countdown() -> void:
	if _countdown:
		_countdown.text = "Ends in %s" % WeekClock.countdown_text(WeekClock.seconds_left())


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		if Cup.cup_for().key != _week:
			Router.replace(Cup.SCREEN, Router.params)   # a new cup started while this was open
			return
		_update_countdown()
