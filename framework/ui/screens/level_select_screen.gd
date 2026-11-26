extends Screen
## Level grid with stars and locks. Params: {game_id}.

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color


func _build() -> void:
	add_header("Levels")
	if game == null:
		return
	body.add_child(UIKit.label("%d / %d stars" % [Progression.total_stars(game.id), game.level_count * 3], "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 4 if size.x < 900 else 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for i in range(1, game.level_count + 1):
		grid.add_child(_cell(i))
	body.add_child(grid)
	body.add_child(UIKit.spacer(12))


func _cell(level: int) -> Control:
	var open := Progression.is_unlocked(game.id, level)
	var b := Button.new()
	b.theme_type_variation = "Button" if open else "CardButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 128)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = "Level_%d" % level
	var v := UIKit.vbox(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if open:
		v.add_child(UIKit.label(str(level), "Heading", HORIZONTAL_ALIGNMENT_CENTER))
		var stars := UIKit.hbox(2)
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		var n := Progression.stars(game.id, level)
		for k in 3:
			stars.add_child(ArcadeIcon.make("star" if k < n else "star_empty", 22, Tokens.ACCENT))
		v.add_child(stars)
	else:
		var ic := ArcadeIcon.make("lock", 40, Tokens.TEXT_MUTED)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
	b.add_child(v)
	UIKit.juice(b, "click" if open else "error")
	b.pressed.connect(func():
		if open:
			Router.goto(game.scene, {"game_id": game.id, "mode": "levels", "level": level})
		else:
			UI.toast("Clear level %d to unlock" % (level - 1), "lock", Tokens.TEXT_MUTED))
	return b
