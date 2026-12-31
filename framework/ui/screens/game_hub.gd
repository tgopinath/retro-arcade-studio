extends Screen
## Per-game menu: hero art, play modes, daily challenge, levels, how to play,
## high scores, skins and achievements. Params: {game_id}.

const SCORES := "res://framework/ui/screens/high_scores_screen.gd"
const SKINS := "res://framework/ui/screens/skins_screen.gd"
const ACHIEVEMENTS := "res://framework/ui/screens/achievements_screen.gd"
const LEVELS := "res://framework/ui/screens/level_select_screen.gd"
const SETTINGS := "res://framework/ui/screens/settings_screen.gd"
const UPGRADES := "res://framework/ui/screens/upgrades_screen.gd"

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game
	wide = true


func _build() -> void:
	if game == null:
		add_header("Missing game")
		return
	if not game.music.is_empty():
		Audio.play_music(game.music)
	var th := Tokens.game_theme(game)
	var gear := UIKit.icon_button("gear", func(): Router.goto(SETTINGS))
	gear.name = "SettingsButton"
	add_header(game.title, true, true, [gear])
	# Two columns on tablets / landscape, one stacked column on phones.
	var left := UIKit.vbox(Tokens.GAP)
	var right := UIKit.vbox(Tokens.GAP)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_wide():
		var cols := UIKit.hbox(24)
		cols.add_child(left)
		cols.add_child(right)
		body.add_child(cols)
	else:
		body.add_child(left)
		body.add_child(right)

	left.add_child(_hero(th))
	left.add_child(_stats_row())
	if not game.profile.is_empty():
		left.add_child(ProfileCard.make(game.id))

	# Play: the first mode is the hero CTA in the game's own colour.
	var first := true
	var modes := UIKit.vbox(12)
	for m in game.modes:
		if m.id == "daily" or m.get("hidden", false):
			continue
		if first:
			var b := UIKit.button(tr("PLAY  %s") % tr(str(m.title)).to_upper(), "PrimaryButton", m.get("icon", "play"), _start.bind(m.id), 112, th.primary)
			b.name = "Mode_" + m.id
			(b as ArcadeButton).pulse = true
			left.add_child(b)
			if game.difficulty_modes:
				left.add_child(_difficulty_row(th))
			first = false
		else:
			modes.add_child(_mode_card(m, th))
	if game.hub_extras != "":
		for c in load(game.hub_extras).build(game, th):
			left.add_child(c)
	# Online play (framework/online): rooms, quick match, friends; crews (clans / teams).
	if Online.supports(game.id):
		var on := _mode_card({"id": "online", "title": "Play online", "icon": "bolt",
			"desc": str(game.online.get("desc", "Play friends and other players on other phones."))}, th, func(): Router.goto(Online.HUB, {"game_id": game.id}))
		on.name = "OnlineButton"
		modes.add_child(on)
	if Online.CREWS.has(game.id) and not Online.supports(game.id):
		var cw := _mode_card({"id": "crew", "title": str(game.online.get("crew_title", "Team")), "icon": "medal",
			"desc": str(game.online.get("crew_desc", ""))}, th, func(): Router.goto(Online.CREW, {"game_id": game.id}))
		cw.name = "CrewButton"
		modes.add_child(cw)
	if game.level_count > 0:
		var lv := _mode_card({"id": "levels_btn", "title": "Level select", "icon": "grid",
			"desc": "%d / %d stars collected" % [Progression.total_stars(game.id), game.level_count * 3]}, th, func(): Router.goto(game.level_screen if game.level_screen != "" else LEVELS, {"game_id": game.id}))
		lv.name = "LevelsButton"
		modes.add_child(lv)
	if modes.get_child_count() > 0:
		right.add_child(section_title("Modes"))
		right.add_child(modes)
	if not game.daily.is_empty():
		right.add_child(_daily_card())
	right.add_child(_event_card())
	if not game.missions.is_empty():
		right.add_child(_missions_card())

	right.add_child(section_title("More"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var specs := [["How to play", "help", _how_to], ["High scores", "list", func(): Router.goto(SCORES, {"game_id": game.id})],
		["Skins", "palette", func(): Router.goto(SKINS, {"game_id": game.id})],
		["Achievements", "trophy", func(): Router.goto(ACHIEVEMENTS, {"game_id": game.id})]]
	if GlobalBoards.has_boards(game.id):
		specs.insert(2, ["Leaderboards", "medal", func(): Router.goto(LeaderboardScreen.PATH, {"game_id": game.id})])
	if not game.upgrades.is_empty():
		specs.append(["Upgrades", "bolt", func(): Router.goto(UPGRADES, {"game_id": game.id})])
	for spec in specs:
		var t := _icon_tile(spec[0], spec[1], spec[2], th)
		t.name = "Hub_" + str(spec[0]).replace(" ", "")
		grid.add_child(t)
	right.add_child(grid)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(left.get_children(), 0.05)
	UIKit.stagger_in(right.get_children(), 0.15)


func _hero(th: Dictionary) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 300)
	var art := GameArt.make(game, 0)
	art.animate = true
	art.radius = Tokens.RADIUS_LG
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(art)
	var info := UIKit.vbox(4)
	info.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info.offset_left = 26
	info.offset_right = -26
	info.offset_bottom = -22
	info.alignment = BoxContainer.ALIGNMENT_END
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := UIKit.label(game.tagline, "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	tag.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	info.add_child(tag)
	holder.add_child(info)
	return holder


func _stats_row() -> Control:
	var row := UIKit.hbox(10)
	row.add_child(_chip("trophy", "Best", str(Scores.best(game.id))))
	if game.level_count > 0:
		row.add_child(_chip("star", "Stars", "%d" % Progression.total_stars(game.id)))
	row.add_child(_chip("medal", "Awards", "%d/%d" % [Achievements.unlocked_count(game.id), Achievements.defs(game.id).size()]))
	return row


func _chip(icon: String, label_text: String, value: String) -> Control:
	var p := UIKit.card("Inset")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(10)
	h.add_child(ArcadeIcon.make(icon, 30, Tokens.ACCENT))
	var v := UIKit.vbox(0)
	v.add_child(UIKit.caption(label_text))
	var val := UIKit.label(value, "Heading")
	val.add_theme_font_size_override("font_size", Tokens.fs(28))
	v.add_child(val)
	h.add_child(v)
	p.add_child(h)
	return p


func _mode_card(m: Dictionary, th: Dictionary, cb := Callable()) -> Control:
	var b := UIKit.tile(136, th.primary)
	b.name = "Mode_" + str(m.id)
	var h := UIKit.hbox(16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(th.primary, 0.22)
	sb.set_corner_radius_all(999)
	sb.set_content_margin_all(14)
	badge.add_theme_stylebox_override("panel", sb)
	badge.add_child(ArcadeIcon.make(m.get("icon", "play"), 34, Color(th.primary).lightened(0.3)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(badge)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Title and description wrap; the card grows to fit them (ArcadeButton), so
	# long languages (Malayalam, Tamil, German...) are never cut off.
	var title := UIKit.label(str(m.title), "Heading", HORIZONTAL_ALIGNMENT_LEFT, true)
	title.name = "Title"
	v.add_child(title)
	if m.has("desc"):
		var d := UIKit.label(str(m.desc), "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
		d.name = "Desc"
		v.add_child(d)
	h.add_child(v)
	h.add_child(ArcadeIcon.make("right", 26, Tokens.TEXT_MUTED))
	b.content.add_child(h)
	b.pressed.connect(cb if cb.is_valid() else _start.bind(str(m.id)))
	return b


func _icon_tile(text: String, icon: String, cb: Callable, th: Dictionary) -> Control:
	var b := UIKit.tile(128, th.primary)
	var v := UIKit.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := ArcadeIcon.make(icon, 42, Color(th.primary).lightened(0.35))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := UIKit.label(text, "Small", HORIZONTAL_ALIGNMENT_CENTER, true)   # wraps; the tile grows
	l.name = "Text"
	v.add_child(l)
	b.content.add_child(v)
	b.pressed.connect(cb)
	return b


func _daily_card() -> Control:
	var c := Daily.challenge(game.id)
	var card := UIKit.card()
	var row := UIKit.hbox(16)
	row.add_child(ArcadeIcon.make("calendar", 52, Tokens.SUCCESS if c.done else Tokens.ACCENT))
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(UIKit.label(tr("Daily: %s") % tr(str(c.title)), "Heading", HORIZONTAL_ALIGNMENT_LEFT, true))   # wraps: long in some languages
	var sub := tr("Completed today. Back tomorrow!") if c.done else tr("Score %d  ·  reward %d coins · streak %d") % [c.target, c.reward, Daily.streak]
	txt.add_child(UIKit.label(sub, "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(txt)
	var play := UIKit.button("Play", "AccentButton", "play", _start.bind("daily"), Tokens.BUTTON_H_SM)
	play.name = "Mode_daily"
	play.custom_minimum_size.x = 130
	play.size_flags_horizontal = Control.SIZE_SHRINK_END
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # stays button-sized when the text beside it wraps
	row.add_child(play)
	card.add_child(row)
	return card


## Easy / Normal / Hard for this game. Remembered per game; daily and
## two-player runs ignore it.
func _difficulty_row(th: Dictionary) -> Control:
	var row := UIKit.hbox(10)
	row.name = "DifficultyRow"
	var cur := Difficulty.get_for(game.id)
	var btns: Array = []
	for d in Difficulty.IDS:
		var b := UIKit.button(Difficulty.label(d), "Button", Difficulty.ICONS[d], Callable(), Tokens.BUTTON_H_SM)
		b.name = "Difficulty_" + d
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("difficulty", d)
		btns.append(b)
		row.add_child(b)
	var paint := func(sel: String):
		for b in btns:
			var on: bool = b.get_meta("difficulty") == sel
			(b as ArcadeButton).face = Color(th.primary) if on else Tokens.SURFACE_3
	for b in btns:
		b.pressed.connect(func():
			Difficulty.set_for(game.id, str(b.get_meta("difficulty")))
			paint.call(str(b.get_meta("difficulty"))))
	paint.call(cur)
	return row


## Seasonal event: progress toward three reward tiers, or the next event's date.
func _event_card() -> Control:
	var card := UIKit.card()
	card.name = "EventCard"
	var v := UIKit.vbox(8)
	var pr := Seasons.progress(game.id)
	if not pr.active:
		var nx := Seasons.next_event()
		var row := UIKit.hbox(14)
		row.add_child(ArcadeIcon.make("calendar", 40, Tokens.TEXT_MUTED))
		var l := UIKit.label(tr("Next event: %s in %d days") % [tr(str(nx.get("title", "?"))), int(nx.get("days", 0))], "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		v.add_child(row)
		card.add_child(v)
		return card
	var e: Dictionary = pr.event
	var col := Color(e.color)
	var head := UIKit.hbox(14)
	head.add_child(ArcadeIcon.make(str(e.icon), 48, col))
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UIKit.label(tr(str(e.title)), "Heading")
	t.add_theme_color_override("font_color", col)
	txt.add_child(t)
	txt.add_child(UIKit.label(tr("%s  ·  %d days left") % [tr(str(e.desc)), int(e.days_left)], "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	head.add_child(txt)
	v.add_child(head)
	var goals: Array = pr.goals
	var tiers := UIKit.hbox(10)
	for i in goals.size():
		var got: bool = int(pr.tier) > i
		var chip := UIKit.badge("%d  ·  +%d¢" % [int(goals[i]), Seasons.TIER_COINS[i]],
			col if got else Tokens.SURFACE_3, Tokens.TEXT_ON_ACCENT if got else Tokens.TEXT)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiers.add_child(chip)
	v.add_child(tiers)
	var bar := UIKit.SegmentBar.new()
	bar.value = clampf(float(pr.pts) / float(goals.back()), 0.0, 1.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	v.add_child(UIKit.label(tr("%d points%s") % [int(pr.pts), tr("  ·  Event badge earned!") if pr.badge else ""], "Small"))
	card.add_child(v)
	return card


func _missions_card() -> Control:
	var card := UIKit.card()
	card.name = "MissionsCard"
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label("Missions", "Heading"))
	for m in Missions.active(game.id):
		var row := UIKit.hbox(12)
		row.add_child(ArcadeIcon.make("check", 28, Tokens.TEXT_MUTED))
		var l := UIKit.label(str(m.desc), "", HORIZONTAL_ALIGNMENT_LEFT, true)
		row.add_child(l)
		var p := mini(Missions.progress(game.id, m), int(m.goal))
		row.add_child(UIKit.label("%d/%d" % [p, int(m.goal)], "Small"))
		var r := UIKit.hbox(4)
		r.add_child(ArcadeIcon.make("coin", 22, Tokens.ACCENT))
		r.add_child(UIKit.label(str(m.get("coins", 25)), "Small"))
		row.add_child(r)
		v.add_child(row)
	card.add_child(v)
	return card


func _start(mode_id: String) -> void:
	var p := {"game_id": game.id, "mode": mode_id}
	if mode_id == "daily":
		p["seed"] = Daily.challenge(game.id).seed
	Router.goto(game.scene, p)


func _how_to() -> void:
	Router.push_modal(TutorialModal.create(game, false))
