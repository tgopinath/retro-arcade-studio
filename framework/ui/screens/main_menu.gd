extends Screen
## Main menu / game selection. Lists every registered game as a card.

const HUB := "res://framework/ui/screens/game_hub.gd"
const SETTINGS := "res://framework/ui/screens/settings_screen.gd"
const ACHIEVEMENTS := "res://framework/ui/screens/achievements_screen.gd"


func _build() -> void:
	Audio.play_music(Audio.MENU_THEME)
	var gear := UIKit.icon_button("gear", func(): Router.goto(SETTINGS), "IconButton", 80)
	gear.name = "SettingsButton"
	var h := add_header("Arcade", false, true, [gear])
	h.get_child(0).text = "Retro Arcade"

	if Economy.daily_bonus_available():
		body.add_child(_bonus_card())

	body.add_child(section_title("Choose a game"))
	for g in Games.list():
		body.add_child(_game_card(g))
	if Games.list().is_empty():
		body.add_child(UIKit.label("No games installed yet.", "Muted", HORIZONTAL_ALIGNMENT_CENTER))

	body.add_child(UIKit.spacer(8))
	var row := UIKit.hbox(12)
	var ach := UIKit.button("Achievements", "Button", "trophy", func(): Router.goto(ACHIEVEMENTS))
	ach.name = "AchievementsButton"
	row.add_child(ach)
	var st := UIKit.button("Settings", "Button", "gear", func(): Router.goto(SETTINGS))
	st.name = "SettingsButton2"
	row.add_child(st)
	body.add_child(row)
	body.add_child(UIKit.spacer(12))


func _bonus_card() -> Control:
	var card := UIKit.card()
	card.name = "DailyBonusCard"
	var row := UIKit.hbox(16)
	row.add_child(ArcadeIcon.make("gift", 56, Tokens.ACCENT))
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(UIKit.label("Daily bonus", "Heading"))
	txt.add_child(UIKit.label("+%d coins, free every day" % Economy.DAILY_BONUS, "Muted"))
	row.add_child(txt)
	var claim := UIKit.button("Claim", "AccentButton", "", Callable(), Tokens.BUTTON_H_SM)
	claim.name = "ClaimBonus"
	claim.custom_minimum_size.x = 150
	claim.size_flags_horizontal = Control.SIZE_SHRINK_END
	claim.pressed.connect(func():
		var n := Economy.claim_daily_bonus()
		Audio.play("coin")
		UI.toast("+%d coins" % n, "coin", Tokens.ACCENT)
		var t := card.create_tween()
		t.tween_property(card, "modulate:a", 0.0, 0.2)
		t.tween_callback(card.queue_free))
	row.add_child(claim)
	card.add_child(row)
	return card


func _game_card(g: GameDescriptor) -> Control:
	var b := Button.new()
	b.theme_type_variation = "CardButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 168)
	b.name = "Game_" + g.id
	var row := UIKit.hbox(20)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -18
	row.offset_top = 16
	row.offset_bottom = -20
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(GameArt.make(g, 132))
	var info := UIKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_row := UIKit.hbox(10)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(UIKit.label(g.title, "Heading"))
	if g.dev_only:
		title_row.add_child(UIKit.badge("DEV", Tokens.SECONDARY))
	info.add_child(title_row)
	var tag := UIKit.label(g.tagline, "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(tag)
	var stats := UIKit.hbox(18)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(_stat("trophy", str(Scores.best(g.id))))
	stats.add_child(_stat("medal", "%d/%d" % [Achievements.unlocked_count(g.id), Achievements.defs(g.id).size()]))
	if Daily.is_done(g.id):
		stats.add_child(_stat("check", "Daily"))
	info.add_child(stats)
	row.add_child(info)
	row.add_child(ArcadeIcon.make("right", 30, Tokens.TEXT_MUTED))
	b.add_child(row)
	UIKit.juice(b)
	b.pressed.connect(func(): Router.goto(HUB, {"game_id": g.id}))
	return b


func _stat(icon: String, text: String) -> Control:
	var h := UIKit.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ArcadeIcon.make(icon, 24, Tokens.ACCENT))
	var l := UIKit.label(text, "Small")
	h.add_child(l)
	return h
