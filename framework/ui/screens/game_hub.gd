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


func _build() -> void:
	if game == null:
		add_header("Missing game")
		return
	if not game.music.is_empty():
		Audio.play_music(game.music)
	var gear := UIKit.icon_button("gear", func(): Router.goto(SETTINGS), "IconButton", 80)
	gear.name = "SettingsButton"
	add_header(game.title, true, true, [gear])

	var hero := UIKit.card()
	var hv := UIKit.vbox(12)
	var art := GameArt.make(game, 220)
	art.custom_minimum_size = Vector2(0, 220)
	art.icon_scale = 0.42
	art.animate = true
	hv.add_child(art)
	hv.add_child(UIKit.label(game.tagline, "", HORIZONTAL_ALIGNMENT_CENTER, true))
	var best := UIKit.hbox(8)
	best.alignment = BoxContainer.ALIGNMENT_CENTER
	best.add_child(ArcadeIcon.make("trophy", 30, Tokens.ACCENT))
	best.add_child(UIKit.label("Best  %d" % Scores.best(game.id), "Heading"))
	hv.add_child(best)
	hero.add_child(hv)
	body.add_child(hero)

	# Play modes (first is the hero action).
	var first := true
	for m in game.modes:
		if m.id == "daily":
			continue
		var b := UIKit.button(("PLAY  " if first else "") + str(m.title).to_upper(), "PrimaryButton" if first else "Button", m.get("icon", "play"),
			_start.bind(m.id))
		b.name = "Mode_" + m.id
		body.add_child(b)
		if m.has("desc") and not first:
			var d := UIKit.label(m.desc, "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
			body.add_child(d)
		first = false
	if game.level_count > 0:
		var lv := UIKit.button("LEVELS  (%d★)" % Progression.total_stars(game.id), "SecondaryButton", "grid", func(): Router.goto(LEVELS, {"game_id": game.id}))
		lv.name = "LevelsButton"
		body.add_child(lv)

	if not game.daily.is_empty():
		body.add_child(_daily_card())
	if not game.missions.is_empty():
		body.add_child(_missions_card())

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for spec in [["How to play", "help", _how_to], ["High scores", "list", func(): Router.goto(SCORES, {"game_id": game.id})],
			["Skins", "palette", func(): Router.goto(SKINS, {"game_id": game.id})],
			["Achievements", "trophy", func(): Router.goto(ACHIEVEMENTS, {"game_id": game.id})]] \
			+ ([["Upgrades", "bolt", func(): Router.goto(UPGRADES, {"game_id": game.id})]] if not game.upgrades.is_empty() else []):
		var b := UIKit.button(spec[0], "Button", spec[1], spec[2], Tokens.BUTTON_H)
		b.name = "Hub_" + str(spec[0]).replace(" ", "")
		grid.add_child(b)
	body.add_child(grid)
	body.add_child(UIKit.spacer(12))


func _daily_card() -> Control:
	var c := Daily.challenge(game.id)
	var card := UIKit.card()
	var row := UIKit.hbox(16)
	row.add_child(ArcadeIcon.make("calendar", 52, Tokens.SUCCESS if c.done else Tokens.ACCENT))
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(UIKit.label("Daily: " + str(c.title), "Heading"))
	var sub := "Completed today. Back tomorrow!" if c.done else "Score %d  ·  reward %d coins · streak %d" % [c.target, c.reward, Daily.streak]
	txt.add_child(UIKit.label(sub, "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(txt)
	var play := UIKit.button("Play", "AccentButton", "", _start.bind("daily"), Tokens.BUTTON_H_SM)
	play.name = "Mode_daily"
	play.custom_minimum_size.x = 130
	play.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(play)
	card.add_child(row)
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
