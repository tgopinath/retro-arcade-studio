class_name Modal
extends Control
## Centered dialog card over a dimmed backdrop. Used for confirms, pause,
## game over, tutorials and the debug ad sheet. Pushed via Router.push_modal()
## so the Android back button closes the top-most modal first.

signal closed

var title := ""
var body_text := ""
var dismissable := true          # back button / backdrop tap closes it
var on_back: Callable            # optional override for back behaviour
var max_width := 620.0
var accent := Tokens.PRIMARY      # ribbon colour (games pass their own)
var icon := ""                    # optional emblem above the title
var content: VBoxContainer       # add custom controls here (after _ready)
var _actions: Array = []
var _card: PanelContainer
var _closing := false


func add_action(text: String, variant: String, cb: Callable, icon := "") -> void:
	_actions.append([text, variant, cb, icon])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Tokens.SCRIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if dismissable and e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	var sb := UI.card_style(Tokens.SURFACE, bool(Settings.get_value("high_contrast")))
	sb.set_corner_radius_all(Tokens.RADIUS_LG)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 0
	sb.content_margin_bottom = 28
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(0, 14)
	_card.add_theme_stylebox_override("panel", sb)
	_card.custom_minimum_size.x = minf(max_width, get_viewport_rect().size.x - 40)
	center.add_child(_card)
	var col := UIKit.vbox(18)
	_card.add_child(col)
	# Accent ribbon across the top of the card.
	var ribbon := ColorRect.new()
	ribbon.color = accent
	ribbon.custom_minimum_size = Vector2(0, 10)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ribbon_wrap := MarginContainer.new()
	ribbon_wrap.add_theme_constant_override("margin_left", 80)
	ribbon_wrap.add_theme_constant_override("margin_right", 80)
	ribbon_wrap.add_child(ribbon)
	col.add_child(ribbon_wrap)
	if icon != "":
		var em := PanelContainer.new()
		var esb := StyleBoxFlat.new()
		esb.bg_color = Color(accent, 0.2)
		esb.set_corner_radius_all(999)
		esb.set_content_margin_all(16)
		em.add_theme_stylebox_override("panel", esb)
		em.add_child(ArcadeIcon.make(icon, 52, accent.lightened(0.25)))
		em.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(em)
	if title != "":
		col.add_child(UIKit.label(title, "Title", HORIZONTAL_ALIGNMENT_CENTER, true))
	if body_text != "":
		var bl := UIKit.label(body_text, "", HORIZONTAL_ALIGNMENT_CENTER, true)
		bl.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
		col.add_child(bl)
	content = UIKit.vbox(14)
	col.add_child(content)
	if not _actions.is_empty():
		var acts: BoxContainer = UIKit.vbox(12) if _actions.size() > 2 else UIKit.hbox(12)
		for a in _actions:
			acts.add_child(UIKit.button(a[0], a[1], a[3], a[2], Tokens.BUTTON_H, accent if a[1] == "PrimaryButton" else Color(0, 0, 0, 0)))
		col.add_child(acts)
	_build()
	if UI.has_gamepad():
		UI.focus_first.call_deferred(self)
	if not Settings.reduced_motion:
		_card.pivot_offset = _card.size * 0.5
		_card.resized.connect(func(): _card.pivot_offset = _card.size * 0.5)
		var t := create_tween()
		t.tween_property(_card, "scale", Vector2.ONE, Tokens.T_SLOW * 0.75).from(Vector2(0.82, 0.82)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(self, "modulate:a", 1.0, 0.15).from(0.0)


## Override in subclasses to add custom content to `content`.
func _build() -> void:
	pass


func handle_back() -> bool:
	if on_back.is_valid():
		on_back.call()
	elif dismissable:
		close()
	return true


func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()
	if Settings.reduced_motion:
		queue_free()
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.12)
	t.tween_callback(queue_free)
