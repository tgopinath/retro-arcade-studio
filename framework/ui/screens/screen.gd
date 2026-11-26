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


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg = ArcadeBackground.new()
	bg.tint = tint
	add_child(bg)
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


func _build() -> void:
	pass


func _layout() -> void:
	var safe := Router.safe_margins()
	var side := maxf(Tokens.PAD, (size.x - Tokens.MAX_CONTENT_W) * 0.5)
	frame.add_theme_constant_override("margin_left", int(side + safe.x))
	frame.add_theme_constant_override("margin_right", int(side + safe.z))
	frame.add_theme_constant_override("margin_top", int(Tokens.PAD + safe.y))
	frame.add_theme_constant_override("margin_bottom", int(Tokens.PAD + safe.w))


## Standard header: [back] Title ........ [coins] [extra]
func add_header(title: String, show_back := true, show_coins := true, extra: Array = []) -> HBoxContainer:
	var h := UIKit.hbox(12)
	h.custom_minimum_size.y = 84
	if show_back:
		var b := UIKit.icon_button("back", func(): Router.back(), "IconButton", 80, "back")
		b.name = "BackButton"
		h.add_child(b)
	var l := UIKit.label(title, "Title")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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


func section_title(text: String) -> Label:
	var l := UIKit.label(text.to_upper(), "Muted")
	l.add_theme_constant_override("line_spacing", 2)
	return l


## Return true to consume the back press.
func handle_back() -> bool:
	return false
