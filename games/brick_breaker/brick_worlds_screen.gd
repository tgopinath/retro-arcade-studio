extends Screen
## Brick Breaker world picker (descriptor "level_screen"): 30 worlds of 50
## levels. Worlds 1-10 are the original 500 levels, 11-30 the themed packs
## (BrickPacks). Each card shows the world's name, its levels, stars and a lock
## until its first level is unlocked; it opens the level grid for that world.
## Params: {game_id}.

const GAME := "brick_breaker"
const LEVELS := "res://framework/ui/screens/level_select_screen.gd"

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Worlds")
	var top := UIKit.label("%d / %d stars  ·  %d worlds" % [Progression.total_stars(GAME), game.level_count * 3, BrickPacks.world_count()], "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	top.name = "WorldsStars"
	body.add_child(top)
	var cur := BrickPacks.world_of(Progression.unlocked(GAME))
	var grid := GridContainer.new()
	grid.name = "WorldGrid"
	grid.columns = 2 if size.x < 1000 else 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for i in range(1, BrickPacks.world_count() + 1):
		grid.add_child(_card(i, i == cur))
	body.add_child(grid)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in([top, grid], 0.05)
	_scroll_to_current.call_deferred(cur)


func _card(i: int, current: bool) -> Control:
	var w := BrickPacks.world(i)
	var open := BrickPacks.world_open(GAME, i)
	var accent := Color(w.accent)
	var b := UIKit.tile(178, accent if open else Color(0, 0, 0, 0))
	b.name = "World_%d" % i
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if open:
		b.face = Tokens.SURFACE_3.lerp(accent, 0.3)
	b.pulse = current
	var v := UIKit.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var cap := UIKit.caption(("WORLD %d" % i) + ("  ·  NEW" if w.pack else ""))
	cap.add_theme_color_override("font_color", accent.lightened(0.2) if open else Tokens.TEXT_MUTED)
	v.add_child(cap)
	var nm := UIKit.label(str(w.name), "Heading")
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var row := UIKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if open:
		row.add_child(ArcadeIcon.make("star", 22, Tokens.ACCENT))
		var st := UIKit.label("%d / %d" % [BrickPacks.world_stars(GAME, i), BrickPacks.WORLD_SIZE * 3], "Small")
		st.name = "WorldStars_%d" % i
		row.add_child(st)
	else:
		row.add_child(ArcadeIcon.make("lock", 22, Tokens.TEXT_MUTED))
		row.add_child(UIKit.label("%d-%d" % [w.first, w.last], "Small"))
	v.add_child(row)
	if open:
		v.add_child(UIKit.label("Levels %d-%d" % [w.first, w.last], "Small"))
	b.content.add_child(v)
	b.pressed.connect(func():
		if open:
			Router.goto(LEVELS, {"game_id": GAME, "first": w.first, "last": w.last, "title": str(w.name)})
		else:
			UI.toast("Clear level %d to open %s" % [w.first - 1, w.name], "lock", Tokens.TEXT_MUTED))
	return b


## Brings the world being played into view on long lists.
func _scroll_to_current(i: int) -> void:
	var sc := body.get_parent() as ScrollContainer
	var card := find_child("World_%d" % i, true, false) as Control
	if sc and card and i > 4:
		await get_tree().process_frame
		sc.scroll_vertical = int(maxf(0.0, card.global_position.y - body.global_position.y - 40.0))
