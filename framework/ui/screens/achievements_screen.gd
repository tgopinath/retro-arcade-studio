extends Screen
## Achievements for one game (params {game_id}) or all games.

func _init() -> void:
	var g := Games.get_game(str(Router.params.get("game_id", "")))
	if g:
		tint = g.color
		theme_game = g


func _build() -> void:
	add_header("Achievements")
	var gid := str(Router.params.get("game_id", ""))
	var ids: Array = [gid] if gid != "" else Games.list().map(func(g): return g.id)
	var any := false
	for id in ids:
		var g := Games.get_game(id)
		if g == null or g.achievements.is_empty():
			continue
		any = true
		body.add_child(section_title("%s  ·  %d / %d" % [tr(g.title), Achievements.unlocked_count(id), g.achievements.size()]))
		for d in g.achievements:
			body.add_child(_row(id, d))
	if not any:
		body.add_child(UIKit.label("No achievements yet.", "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	body.add_child(UIKit.spacer(12))


func _row(game_id: String, d: Dictionary) -> Control:
	var done := Achievements.is_unlocked(game_id, d.id)
	var card := UIKit.card()
	var h := UIKit.hbox(16)
	h.add_child(ArcadeIcon.make("trophy" if done else "lock", 48, Tokens.ACCENT if done else Tokens.TEXT_MUTED))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(str(d.title), "Heading"))
	v.add_child(UIKit.label(str(d.desc), "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	if not done and d.has("stat"):
		var p := Achievements.stat(game_id, d.stat)
		v.add_child(UIKit.label("%d / %d" % [mini(p, int(d.goal)), int(d.goal)], "Small"))
	h.add_child(v)
	if int(d.get("coins", 0)) > 0:
		var r := UIKit.hbox(4)
		r.add_child(ArcadeIcon.make("coin", 24, Tokens.ACCENT))
		r.add_child(UIKit.label(str(d.coins), "Small"))
		h.add_child(r)
	card.add_child(h)
	if not done:
		card.modulate = Color(1, 1, 1, 0.75)
	return card
