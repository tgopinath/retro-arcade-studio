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
var max_width := 600.0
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
	dim.color = Color(0.03, 0.04, 0.1, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if dismissable and e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_card = UIKit.card()
	_card.custom_minimum_size.x = minf(max_width, get_viewport_rect().size.x - 48)
	center.add_child(_card)
	var col := UIKit.vbox(18)
	_card.add_child(col)
	if title != "":
		col.add_child(UIKit.label(title, "Title", HORIZONTAL_ALIGNMENT_CENTER, true))
	if body_text != "":
		col.add_child(UIKit.label(body_text, "", HORIZONTAL_ALIGNMENT_CENTER, true))
	content = UIKit.vbox(14)
	col.add_child(content)
	if not _actions.is_empty():
		var acts: BoxContainer = UIKit.vbox(12) if _actions.size() > 2 else UIKit.hbox(12)
		for a in _actions:
			acts.add_child(UIKit.button(a[0], a[1], a[3], a[2]))
		col.add_child(acts)
	_build()
	if not Settings.reduced_motion:
		_card.pivot_offset = _card.size * 0.5
		_card.resized.connect(func(): _card.pivot_offset = _card.size * 0.5)
		var t := create_tween()
		t.tween_property(_card, "scale", Vector2.ONE, 0.22).from(Vector2(0.85, 0.85)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
