class_name Screen
extends Control
## Base class for every menu screen. Provides the shared background, a
## safe-area aware centered column (max 680 px wide so tablets and landscape
## stay readable), a standard header and an optional scroll area.
## Subclasses implement _build() and add controls to `body`.

var bg: ArcadeBackground
var frame: MarginContainer
var column: VBoxContainer       # header + body
var body: VBoxContainer         # main content (inside a scroll container if scrolling)
var scrolling := true
var tint := Tokens.PRIMARY
var theme_game: GameDescriptor     # set in _init to skin the screen with a game's theme
var wide := false                  # allow a wider column (game grids, hubs)
var _content_w := Tokens.MAX_CONTENT_W


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Right-to-left languages (Arabic) mirror the menu layout; text is shaped by the text server.
	layout_direction = Control.LAYOUT_DIRECTION_RTL if Lang.is_rtl() else Control.LAYOUT_DIRECTION_INHERITED
	bg = ArcadeBackground.new()
	bg.tint = tint
	if theme_game:
		bg.apply_theme(Tokens.game_theme(theme_game))
	add_child(bg)
	_content_w = Tokens.MAX_WIDE_W if wide else Tokens.MAX_CONTENT_W
	frame = MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	column = UIKit.vbox(Tokens.GAP + 4)
	frame.add_child(column)
	if scrolling:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.follow_focus = false
		DragScroll.attach(sc)
		column.add_child(sc)
		body = UIKit.vbox(Tokens.GAP)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(body)
	else:
		body = UIKit.vbox(Tokens.GAP)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(body)
	resized.connect(_layout)
	_layout()
	_build()
	if TranslationServer.get_locale() != "en":
		column.minimum_size_changed.connect(_queue_fit)
		resized.connect(_queue_fit)
		_queue_fit()
	_enter()
	if UI.has_gamepad():
		UI.focus_first.call_deferred(self)


## Screen entrance: content rises in over the background.
func _enter() -> void:
	if Settings.reduced_motion:
		return
	frame.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(frame, "modulate:a", 1.0, Tokens.T_MED)
	t.tween_property(frame, "position:y", frame.position.y, Tokens.T_SLOW).from(frame.position.y + 28.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## True when there's room for multi-column layouts (tablets, landscape).
func is_wide() -> bool:
	return size.x >= 1000.0


func _build() -> void:
	pass


func _layout() -> void:
	var safe := Router.safe_margins()
	var side := maxf(Tokens.PAD, (size.x - _content_w) * 0.5)
	frame.add_theme_constant_override("margin_left", int(side + safe.x))
	frame.add_theme_constant_override("margin_right", int(side + safe.z))
	frame.add_theme_constant_override("margin_top", int(Tokens.PAD + safe.y))
	frame.add_theme_constant_override("margin_bottom", int(Tokens.PAD + safe.w))


var _fit_queued := false


func _queue_fit() -> void:
	if not _fit_queued:
		_fit_queued = true
		_fit_text.call_deferred()


## Translated text can be longer than the English: where a row is too wide for the
## column, its longest one-line labels get smaller until everything fits.
func _fit_text() -> void:
	_fit_queued = false
	if not is_inside_tree() or size.x <= 0.0:
		return
	var room := size.x - frame.get_theme_constant("margin_left") - frame.get_theme_constant("margin_right")
	for i in 400:
		if column.get_combined_minimum_size().x <= room + 0.5:
			return
		var l := _widest_label(column)
		if l == null:
			return
		l.add_theme_font_size_override("font_size", l.get_theme_font_size("font_size") - 1)
		var p := l.get_parent()
		while p and p != column:   # a button hugs its text, but only on the next frame
			if p is ArcadeButton:
				p._fit_height()
			p = p.get_parent()


## The label to shrink: one-line, still above 14 px, in the widest branch that has one.
func _widest_label(n: Node) -> Label:
	if n is Label:
		return n if n.autowrap_mode == TextServer.AUTOWRAP_OFF and not n.clip_text and n.get_theme_font_size("font_size") > 14 else null
	var kids := n.get_children().filter(func(c): return c is Control and c.visible and not c.top_level and not c.is_queued_for_deletion())
	kids.sort_custom(func(a, b): return a.get_combined_minimum_size().x > b.get_combined_minimum_size().x)
	for c in kids:
		var l := _widest_label(c)
		if l:
			return l
	return null


## Standard header: [back] Title ........ [coins] [extra]
func add_header(title: String, show_back := true, show_coins := true, extra: Array = []) -> HBoxContainer:
	var h := UIKit.hbox(14)
	h.custom_minimum_size.y = Tokens.ICON_BTN
	if show_back:
		var b := UIKit.icon_button("back", func(): Router.back(), "IconButton", Tokens.ICON_BTN, "back")
		b.name = "BackButton"
		h.add_child(b)
	# Wraps instead of cutting off: some languages need two lines at 360 px.
	var l := UIKit.label(title, "Title", HORIZONTAL_ALIGNMENT_LEFT, true)
	l.name = "HeaderTitle"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	if show_coins:
		var pill := UIKit.coin_pill()
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pill)
	for e in extra:
		h.add_child(e)
	column.add_child(h)
	column.move_child(h, 0)
	return h


func section_title(text: String) -> Control:
	var h := UIKit.hbox(10)
	h.custom_minimum_size.y = 36
	var accent := ColorRect.new()
	accent.color = theme_game.color if theme_game else Tokens.PRIMARY
	accent.custom_minimum_size = Vector2(6, 22)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(accent)
	var l := UIKit.caption(text)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## Return true to consume the back press.
func handle_back() -> bool:
	return false
