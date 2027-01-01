extends Screen
## Main menu / game selection: brand header, daily bonus, a featured game of
## the day and a responsive grid of illustrated game tiles (2 columns on
## phones, 3-4 on tablets and landscape).

const HUB := "res://framework/ui/screens/game_hub.gd"
const SETTINGS := "res://framework/ui/screens/settings_screen.gd"
const ACHIEVEMENTS := "res://framework/ui/screens/achievements_screen.gd"

var _grid: GridContainer
## Web build: the ?game=<id> page link is followed once per visit.
static var _link_checked := false


func _init() -> void:
	wide = true


func _build() -> void:
	Audio.play_music(Audio.MENU_THEME)
	if not _link_checked:
		_link_checked = true
		var linked := _linked_game()
		if linked != "":
			_open_linked.call_deferred(linked)
	_header()
	if Economy.daily_bonus_available():
		body.add_child(_bonus_card())
	var games := Games.list()
	if games.is_empty():
		body.add_child(UIKit.label("No games installed yet.", "Muted", HORIZONTAL_ALIGNMENT_CENTER))
		return
	body.add_child(_featured(_featured_game(games)))
	body.add_child(section_title("All games  ·  %d" % games.size()))
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	for g in games:
		_grid.add_child(_game_tile(g))
	body.add_child(_grid)
	resized.connect(_fit_columns)
	_fit_columns()
	body.add_child(UIKit.spacer(6))
	var row := UIKit.hbox(14)
	var ach := UIKit.button("Achievements", "Button", "trophy", func(): Router.goto(ACHIEVEMENTS), Tokens.BUTTON_H_SM)
	ach.name = "AchievementsButton"
	row.add_child(ach)
	var st := UIKit.button("Settings", "Button", "gear", func(): Router.goto(SETTINGS), Tokens.BUTTON_H_SM)
	st.name = "SettingsButton2"
	row.add_child(st)
	body.add_child(row)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(body.get_children(), 0.08)
	UIKit.stagger_in(_grid.get_children(), 0.2)


func _fit_columns() -> void:
	if _grid:
		var w := minf(size.x, Tokens.MAX_WIDE_W)
		_grid.columns = clampi(int(w / 330.0), 2, 4)


func _header() -> void:
	var h := UIKit.hbox(14)
	h.custom_minimum_size.y = Tokens.ICON_BTN
	var brand := UIKit.vbox(0)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UIKit.label("RETRO ARCADE", "Title")
	t.add_theme_color_override("font_color", Tokens.TEXT)
	brand.add_child(t)
	var sub := UIKit.caption("Studio  ·  %d original games" % Games.list().filter(func(g): return not g.dev_only).size())
	sub.add_theme_color_override("font_color", Tokens.SECONDARY)
	brand.add_child(sub)
	h.add_child(brand)
	var pill := UIKit.coin_pill()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pill)
	var gear := UIKit.icon_button("gear", func(): Router.goto(SETTINGS))
	gear.name = "SettingsButton"
	h.add_child(gear)
	column.add_child(h)
	column.move_child(h, 0)


func _featured_game(games: Array) -> GameDescriptor:
	var real := games.filter(func(g): return not g.dev_only)
	if real.is_empty():
		real = games
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	return real[day % real.size()]


func _featured(g: GameDescriptor) -> Control:
	var th := Tokens.game_theme(g)
	var b := UIKit.tile(300, th.primary)
	b.name = "Featured"
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.content.add_child(stack)
	var art := GameArt.make(g, 0)
	art.animate = true
	art.radius = Tokens.RADIUS_SM
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(art)
	var overlay := UIKit.vbox(6)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.offset_left = 24
	overlay.offset_right = -24
	overlay.offset_bottom = -20
	overlay.alignment = BoxContainer.ALIGNMENT_END
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(UIKit.badge("FEATURED TODAY", Tokens.ACCENT))
	var title := UIKit.label(g.title, "Title")
	overlay.add_child(title)
	var cta := UIKit.hbox(10)
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag := UIKit.label(g.tagline, "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	tag.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	if TranslationServer.get_locale() != "en":   # longer texts stay inside the card
		tag.max_lines_visible = 2
		tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cta.add_child(tag)
	var play := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = th.primary
	psb.set_corner_radius_all(999)
	psb.content_margin_left = 22
	psb.content_margin_right = 22
	psb.content_margin_top = 10
	psb.content_margin_bottom = 10
	play.add_theme_stylebox_override("panel", psb)
	var pl := UIKit.hbox(8)
	pl.add_child(ArcadeIcon.make("play", 24, Tokens.on_color(th.primary)))
	var pt := UIKit.label("PLAY", "Heading")
	pt.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_BODY))
	pt.add_theme_color_override("font_color", Tokens.on_color(th.primary))
	pl.add_child(pt)
	play.add_child(pl)
	play.size_flags_vertical = Control.SIZE_SHRINK_END
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cta.add_child(play)
	overlay.add_child(cta)
	stack.add_child(overlay)
	b.pressed.connect(func(): Router.goto(HUB, {"game_id": g.id}))
	return b


func _bonus_card() -> Control:
	var card := UIKit.card()
	card.name = "DailyBonusCard"
	var row := UIKit.hbox(16)
	var ic := PanelContainer.new()
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(Tokens.ACCENT, 0.18)
	isb.set_corner_radius_all(999)
	isb.set_content_margin_all(12)
	ic.add_theme_stylebox_override("panel", isb)
	ic.add_child(ArcadeIcon.make("gift", 44, Tokens.ACCENT))
	row.add_child(ic)
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.add_child(UIKit.label("Daily bonus", "Heading"))
	txt.add_child(UIKit.label("+%d coins, free every day" % Economy.DAILY_BONUS, "Muted"))
	row.add_child(txt)
	var claim := UIKit.button("Claim", "AccentButton", "", Callable(), Tokens.BUTTON_H_SM)
	claim.name = "ClaimBonus"
	claim.custom_minimum_size.x = 160
	claim.size_flags_horizontal = Control.SIZE_SHRINK_END
	claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(claim as ArcadeButton).pulse = true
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


func _game_tile(g: GameDescriptor) -> Control:
	var th := Tokens.game_theme(g)
	var b := UIKit.tile(318, th.primary)   # buttons don't size to children: fixed tile height
	b.name = "Game_" + g.id
	var v := UIKit.vbox(10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := GameArt.make(g, 0)
	art.custom_minimum_size = Vector2(0, 176)
	art.radius = Tokens.RADIUS_SM
	v.add_child(art)
	var title_row := UIKit.hbox(8)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tl := UIKit.label(g.title, "Heading")
	tl.add_theme_font_size_override("font_size", Tokens.fs(28))
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(tl)
	if g.dev_only:
		title_row.add_child(UIKit.badge("DEV", Tokens.SECONDARY))
	v.add_child(title_row)
	var stats := UIKit.hbox(14)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(_stat("trophy", str(Scores.best(g.id))))
	if g.level_count > 0:
		stats.add_child(_stat("star", "%d/%d" % [Progression.total_stars(g.id), g.level_count * 3]))
	else:
		stats.add_child(_stat("medal", "%d/%d" % [Achievements.unlocked_count(g.id), Achievements.defs(g.id).size()]))
	if Daily.is_done(g.id):
		stats.add_child(_stat("check", ""))
	v.add_child(stats)
	b.content.add_child(v)
	b.pressed.connect(func(): Router.goto(HUB, {"game_id": g.id}))
	return b


func _stat(icon: String, text: String) -> Control:
	var h := UIKit.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ArcadeIcon.make(icon, 22, Tokens.ACCENT))
	if text != "":
		var l := UIKit.label(text, "Small")
		l.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
		h.add_child(l)
	return h


## The game named in the page URL (?game=<id>) on the web build, or "".
## games.baniantreee.com links each game this way so Play opens that game.
static func _linked_game() -> String:
	if not OS.has_feature("web"):
		return ""
	var id = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('game') || ''", true)
	if typeof(id) != TYPE_STRING or id == "" or Games.get_game(id) == null:
		return ""
	return id


func _open_linked(game_id: String) -> void:
	await get_tree().create_timer(0.25).timeout
	if is_inside_tree() and Router.current_path == Router.MAIN_MENU:
		Router.goto(HUB, {"game_id": game_id})
