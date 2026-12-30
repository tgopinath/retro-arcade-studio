class_name TutorialModal
extends Modal
## Paged "How to play" sheet built from GameDescriptor.instructions.
## Shown automatically before a player's first run (first_run = true), and
## from the hub / pause menu on demand.

signal finished

var game: GameDescriptor
var first_run := false
var _page := 0
var _icon: ArcadeIcon
var _title: Label
var _text: Label
var _dots: HBoxContainer
var _next: Button
var _prev: Button


static func create(g: GameDescriptor, is_first_run: bool) -> TutorialModal:
	var m := TutorialModal.new()
	m.game = g
	m.first_run = is_first_run
	m.title = "How to play"
	m.accent = g.color
	m.dismissable = not is_first_run
	return m


func _build() -> void:
	var pages := _pages()
	_icon = ArcadeIcon.make("help", 96, game.color)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(_icon)
	_title = UIKit.label("", "Heading", HORIZONTAL_ALIGNMENT_CENTER, true)
	content.add_child(_title)
	_text = UIKit.label("", "", HORIZONTAL_ALIGNMENT_CENTER, true)
	_text.custom_minimum_size.y = 130
	content.add_child(_text)
	_dots = UIKit.hbox(10)
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(_dots)
	if game.controls != "":
		var ctl := UIKit.label(tr("Controls: %s") % tr(game.controls), "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
		content.add_child(ctl)
	var nav := UIKit.hbox(12)
	_prev = UIKit.button("Back", "GhostButton", "left", func(): _go(_page - 1))
	_prev.name = "TutorialPrev"
	_next = UIKit.button("Next", "PrimaryButton", "right", func():
		if _page >= pages.size() - 1:
			_finish()
		else:
			_go(_page + 1))
	_next.name = "TutorialNext"
	nav.add_child(_prev)
	nav.add_child(_next)
	content.add_child(nav)
	if first_run:
		var skip := UIKit.button("Skip tutorial", "GhostButton", "", _finish, Tokens.BUTTON_H_SM)
		skip.name = "TutorialSkip"
		content.add_child(skip)
	_go(0)


func _pages() -> Array:
	return game.instructions if not game.instructions.is_empty() else [{"title": game.title, "text": game.tagline, "icon": game.icon}]


func _go(i: int) -> void:
	var pages := _pages()
	_page = clampi(i, 0, pages.size() - 1)
	var p: Dictionary = pages[_page]
	_icon.icon = p.get("icon", "help")
	_title.text = str(p.get("title", ""))
	_text.text = str(p.get("text", ""))
	for c in _dots.get_children():
		c.queue_free()
	for k in pages.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(28 if k == _page else 12, 12)
		d.color = game.color if k == _page else Color(1, 1, 1, 0.25)
		_dots.add_child(d)
	_prev.disabled = _page == 0
	var lab: Label = _next.get_meta("label_row").get_child(1)
	lab.text = ("Let's go!" if first_run else "Done") if _page == pages.size() - 1 else "Next"


func _finish() -> void:
	var s := SaveManager.section("tutorials")
	s[game.id] = true
	SaveManager.mark_dirty()
	close()
	finished.emit()


static func seen(game_id: String) -> bool:
	return bool(SaveManager.section("tutorials").get(game_id, false))
