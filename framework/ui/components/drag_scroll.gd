class_name DragScroll
extends Node
## Finger-drag scrolling for a ScrollContainer whose content is covered by
## buttons and cards. Godot only scrolls on drags that reach the container,
## and controls with MOUSE_FILTER_STOP swallow them, so on a phone a list of
## tiles could not be scrolled at all.
##
## Once a touch moves past DEADZONE vertically, this takes over: the pressed
## button is cancelled (it receives a release far off-screen, so it never
## fires), the content follows the finger, and it keeps gliding with momentum
## after release. Taps that don't move still reach buttons normally.

const DEADZONE := 18.0
const FRICTION := 5.0          # per second; higher stops sooner
const MIN_SPEED := 30.0

var sc: ScrollContainer
var _index := -1
var _start := Vector2.ZERO
var _start_scroll := 0.0
var _dragging := false
var _velocity := 0.0
var _last_y := 0.0
var _last_t := 0


static func attach(container: ScrollContainer) -> DragScroll:
	var d := DragScroll.new()
	d.sc = container
	container.add_child(d, false, Node.INTERNAL_MODE_FRONT)
	return d


func _ready() -> void:
	set_process(false)


func _input(e: InputEvent) -> void:
	if not sc.is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.position.x < -1000.0:
			return   # echo of our own off-screen cancel (touch emulated from mouse)
		if t.pressed and _index == -1 and sc.get_global_rect().has_point(t.position):
			_index = t.index
			_start = t.position
			_start_scroll = sc.scroll_vertical
			_dragging = false
			_velocity = 0.0
			_last_y = t.position.y
			_last_t = Time.get_ticks_msec()
			set_process(false)
		elif not t.pressed and t.index == _index:
			_index = -1
			if _dragging:
				_dragging = false
				get_viewport().set_input_as_handled()
				if absf(_velocity) > MIN_SPEED:
					set_process(true)
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index != _index:
			return
		var dy := d.position.y - _start.y
		if not _dragging and absf(dy) > DEADZONE and absf(dy) > absf(d.position.x - _start.x):
			_dragging = true
			_start = d.position
			_start_scroll = sc.scroll_vertical
			_cancel_press()
		if _dragging:
			sc.scroll_vertical = int(_start_scroll - (d.position.y - _start.y))
			var now := Time.get_ticks_msec()
			var dt := maxf((now - _last_t) / 1000.0, 0.001)
			_velocity = lerpf(_velocity, -(d.position.y - _last_y) / dt, 0.4)
			_last_y = d.position.y
			_last_t = now
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_velocity *= exp(-FRICTION * delta)
	var before := sc.scroll_vertical
	sc.scroll_vertical = int(sc.scroll_vertical + _velocity * delta)
	if absf(_velocity) < MIN_SPEED or sc.scroll_vertical == before:
		set_process(false)


## Cancel the press on the button under the finger. A BaseButton fires on
## release if the pointer was last seen inside it, so first move the pointer
## far off-screen (it is still captured by the button), then release there.
func _cancel_press() -> void:
	var far := Vector2(-10000, -10000)
	var mv := InputEventMouseMotion.new()
	mv.position = far
	mv.global_position = far
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mv.device = InputEvent.DEVICE_ID_EMULATION   # don't re-emulate as a touch
	Input.parse_input_event(mv)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = far
	up.global_position = far
	up.device = InputEvent.DEVICE_ID_EMULATION
	Input.parse_input_event(up)
