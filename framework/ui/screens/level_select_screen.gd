extends Screen
## Level grid with stars and locks. Params: {game_id, first?, last?, title?}:
## first..last limits the grid to a range (a world picker opens one world).

var game: GameDescriptor
var _extras = null      # game.level_extras script (static level_note / summary), if any


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header(str(Router.params.get("title", "Levels")))
	if game == null:
		return
	var first := clampi(int(Router.params.get("first", 1)), 1, game.level_count)
	var last := clampi(int(Router.params.get("last", game.level_count)), first, game.level_count)
	if first == 1 and last == game.level_count:
		body.add_child(UIKit.label("%d / %d stars" % [Progression.total_stars(game.id), game.level_count * 3], "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var got := 0
		for lv in range(first, last + 1):
			got += Progression.stars(game.id, lv)
		var rl := UIKit.label("Levels %d-%d  ·  %d / %d stars" % [first, last, got, (last - first + 1) * 3], "Muted", HORIZONTAL_ALIGNMENT_CENTER)
		rl.name = "RangeStars"
		body.add_child(rl)
	if game.level_extras != "":
		_extras = load(game.level_extras)
		var sm := UIKit.label(_extras.summary(game.id), "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
		sm.name = "LevelExtrasSummary"
		body.add_child(sm)
	var grid := GridContainer.new()
	grid.columns = 4 if size.x < 900 else 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for i in range(first, last + 1):
		grid.add_child(_cell(i))
	body.add_child(grid)
	body.add_child(UIKit.spacer(12))


func _cell(level: int) -> Control:
	var open := game.free_levels or Progression.is_unlocked(game.id, level)
	var b := UIKit.tile(132, game.color if open else Color(0, 0, 0, 0))
	if open:
		b.face = Tokens.SURFACE_3.lerp(game.color, 0.35)
	if open and level == Progression.unlocked(game.id) and Progression.stars(game.id, level) == 0:
		b.pulse = true     # the next level to play glows
	b.name = "Level_%d" % level
	var v := UIKit.vbox(4)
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
		if _extras:
			var note := UIKit.label(_extras.level_note(game.id, level), "Small", HORIZONTAL_ALIGNMENT_CENTER)
			note.name = "LevelNote_%d" % level
			v.add_child(note)
	else:
		var ic := ArcadeIcon.make("lock", 40, Tokens.TEXT_MUTED)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
	b.content.add_child(v)
	b.pressed.connect(func():
		if open:
			Router.goto(game.scene, {"game_id": game.id, "mode": "levels", "level": level})
		else:
			UI.toast("Clear level %d to unlock" % (level - 1), "lock", Tokens.TEXT_MUTED))
	return b
