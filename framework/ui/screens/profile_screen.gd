extends Screen
## Profile: pick an avatar, a frame and a title for one game. Locked items
## show what unlocks them. Params: {game_id}.

var game: GameDescriptor
var preview: ProfileCard

const SECTIONS := [["avatar", "Avatar"], ["frame", "Frame"], ["title", "Title"]]


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("Profile")
	if game == null or game.profile.is_empty():
		body.add_child(UIKit.label("This game has no profile.", "Muted", HORIZONTAL_ALIGNMENT_CENTER))
		return
	_render()


func _render() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	preview = ProfileCard.make(game.id, false)
	body.add_child(preview)
	for sec in SECTIONS:
		var kind: String = sec[0]
		var list := Profile.items(game.id, kind)
		if list.is_empty() or (kind == "frame" and list.size() < 2):
			continue
		body.add_child(section_title("%s  ·  %d/%d unlocked" % [sec[1], Profile.unlocked_count(game.id, kind), list.size()]))
		var grid := GridContainer.new()
		grid.name = "Grid_" + kind
		grid.columns = (3 if kind != "title" else 2) if size.x < 900 else (5 if kind != "title" else 3)
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		for it in list:
			grid.add_child(_tile(kind, it))
		body.add_child(grid)
	body.add_child(UIKit.spacer(12))


func _tile(kind: String, it: Dictionary) -> Control:
	var open := Profile.is_unlocked(game.id, it)
	var on: bool = Profile.selected(game.id, kind).get("id", "") == it.id
	var b := UIKit.tile(200 if kind != "title" else 120, game.color)
	b.name = "%s_%s" % [kind.capitalize(), it.id]
	if on:
		b.face = Tokens.SURFACE.lerp(game.color, 0.38)
	var v := UIKit.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind != "title":
		var bd := ProfileCard.Badge.new()
		bd.custom_minimum_size = Vector2(0, 110)
		bd.game_color = game.color
		bd.locked = not open
		if kind == "avatar":
			bd.avatar = it
			bd.frame = Profile.selected(game.id, "frame")
		else:
			bd.avatar = Profile.selected(game.id, "avatar")
			bd.frame = it
		v.add_child(bd)
	var nl := UIKit.label(str(it.name), "" if kind != "title" else "Heading", HORIZONTAL_ALIGNMENT_CENTER)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not open:
		nl.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
	v.add_child(nl)
	var st := UIKit.label("Selected" if on else ("Tap to use" if open else Profile.rule_text(game.id, it.get("unlock", {}))),
		"Small", HORIZONTAL_ALIGNMENT_CENTER, true)
	st.add_theme_color_override("font_color", Tokens.SUCCESS if on else Tokens.TEXT_MUTED)
	st.max_lines_visible = 2
	v.add_child(st)
	b.content.add_child(v)
	b.pressed.connect(func(): _pick(kind, it))
	return b


func _pick(kind: String, it: Dictionary) -> void:
	if not Profile.select(game.id, kind, str(it.id)):
		Audio.play("error")
		UI.toast("Locked: " + Profile.rule_text(game.id, it.get("unlock", {})), "lock", Tokens.DANGER)
		return
	Audio.play("coin")
	_render()
