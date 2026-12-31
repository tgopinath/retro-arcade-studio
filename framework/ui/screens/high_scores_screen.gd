extends Screen
## Top-10 local high scores per mode. Params: {game_id}.

var game: GameDescriptor
var _mode := ""
var _list: VBoxContainer
var _tabs: HFlowContainer
var _diff := "normal"
var _diff_tabs: HBoxContainer


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("High scores")
	if game == null:
		return
	# Mode tabs flow onto more rows when their names don't fit on one (long languages, phones).
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 10)
	_tabs.add_theme_constant_override("v_separation", 10)
	var modes := game.modes.duplicate()
	if game.level_count > 0 and not modes.any(func(m): return m.id == "levels"):
		modes.append({"id": "levels", "title": "Levels"})
	modes = modes.filter(func(m): return int(m.get("players", 1)) < 2 and not m.get("practice", false))
	for m in modes:
		var b := UIKit.button(str(m.title), "Button", "", _select.bind(m.id), Tokens.BUTTON_H_SM)
		b.name = "Tab_" + m.id
		b.set_meta("mode", m.id)
		_tabs.add_child(b)
	body.add_child(_tabs)
	_diff_tabs = UIKit.hbox(10)
	if game.difficulty_modes:
		for d in Difficulty.IDS:
			var b := UIKit.button(Difficulty.label(d), "Button", Difficulty.ICONS[d], func():
				_diff = d
				_select(_mode), Tokens.BUTTON_H_SM)
			b.name = "DiffTab_" + d
			b.set_meta("difficulty", d)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_diff_tabs.add_child(b)
		body.add_child(_diff_tabs)
	_list = UIKit.vbox(10)
	body.add_child(_list)
	_select(modes[0].id if not modes.is_empty() else "classic")


func _select(mode_id: String) -> void:
	_mode = mode_id
	for b in _tabs.get_children():
		var on: bool = b.get_meta("mode") == mode_id
		b.theme_type_variation = "SecondaryButton" if on else "Button"
		(b as ArcadeButton).face = game.color if on else Tokens.SURFACE_3
	for b in _diff_tabs.get_children():
		(b as ArcadeButton).face = game.color if b.get_meta("difficulty") == _diff else Tokens.SURFACE_3
	for c in _list.get_children():
		c.queue_free()
	var key := mode_id if mode_id == "daily" else Difficulty.score_key(mode_id, _diff)
	var rows := Scores.top(game.id, key)
	if rows.is_empty():
		var empty := UIKit.card()
		var v := UIKit.vbox(10)
		var ic := ArcadeIcon.make("trophy", 72, Tokens.TEXT_MUTED)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		v.add_child(UIKit.label("No scores yet. Play a round to set the first record!", "Muted", HORIZONTAL_ALIGNMENT_CENTER, true))
		empty.add_child(v)
		_list.add_child(empty)
		return
	for i in rows.size():
		var r: Dictionary = rows[i]
		var card := UIKit.card()
		var h := UIKit.hbox(16)
		var rank := UIKit.label("#%d" % (i + 1), "Heading")
		rank.custom_minimum_size.x = 72
		if i < 3:
			rank.add_theme_color_override("font_color", [Tokens.ACCENT, Color("#d9e1ff"), Color("#ff9f5a")][i])
		h.add_child(rank)
		var s := UIKit.label(str(SaveManager.as_int(r.get("s", 0))), "Heading")
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(s)
		h.add_child(UIKit.label(str(r.get("d", "")), "Muted"))
		card.add_child(h)
		_list.add_child(card)
