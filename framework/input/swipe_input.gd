class_name SwipeInput
extends Node
## Touch gesture reader shared by all games: swipes (4 directions), taps,
## hold/release, drags and optional tilt. Keyboard actions (arrows/WASD,
## Space) are mapped to the same signals for desktop testing.
## Touches that start on HUD buttons or on-screen controls are ignored.

signal swiped(dir: Vector2i)
signal tapped(pos: Vector2)
signal touch_down(pos: Vector2)
signal touch_up(pos: Vector2)
signal dragged(pos: Vector2, relative: Vector2)

var min_swipe_px := 48.0          # distance in viewport px
var max_tap_px := 24.0
var max_tap_ms := 260
var continuous_swipes := true     # emit more swipes while the finger keeps moving
var blocker: Callable             # func(pos) -> bool, true if pos is over UI
var enabled := true
var holding := false

var _start := Vector2.ZERO
var _anchor := Vector2.ZERO
var _start_ms := 0
var _index := -1
var _swiped_this_touch := false


func _unhandled_input(e: InputEvent) -> void:
	if not enabled:
		return
	if e is InputEventScreenTouch:
		if e.pressed and _index == -1:
			if blocker.is_valid() and blocker.call(e.position):
				return
			_index = e.index
			_start = e.position
			_anchor = e.position
			_start_ms = Time.get_ticks_msec()
			_swiped_this_touch = false
			holding = true
			touch_down.emit(e.position)
		elif not e.pressed and e.index == _index:
			_index = -1
			holding = false
			touch_up.emit(e.position)
			if not _swiped_this_touch and e.position.distance_to(_start) <= max_tap_px \
					and Time.get_ticks_msec() - _start_ms <= max_tap_ms:
				tapped.emit(e.position)
	elif e is InputEventScreenDrag and e.index == _index:
		dragged.emit(e.position, e.relative)
		var d: Vector2 = e.position - _anchor
		if d.length() >= min_swipe_px and (continuous_swipes or not _swiped_this_touch):
			_swiped_this_touch = true
			_anchor = e.position
			swiped.emit(_dir(d))
	else:
		_keyboard(e)


func _keyboard(e: InputEvent) -> void:
	if e.is_echo():
		return
	for pair in [["game_up", Vector2i.UP], ["game_down", Vector2i.DOWN], ["game_left", Vector2i.LEFT], ["game_right", Vector2i.RIGHT]]:
		if e.is_action_pressed(pair[0]):
			swiped.emit(pair[1])
			return
	if e.is_action_pressed("game_action"):
		holding = true
		touch_down.emit(get_viewport().get_visible_rect().size * 0.5)
		tapped.emit(get_viewport().get_visible_rect().size * 0.5)
	elif e.is_action_released("game_action"):
		holding = false
		touch_up.emit(get_viewport().get_visible_rect().size * 0.5)


static func _dir(d: Vector2) -> Vector2i:
	if absf(d.x) > absf(d.y):
		return Vector2i.RIGHT if d.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if d.y > 0 else Vector2i.UP


## -1..1 tilt from the accelerometer (0 when tilt is disabled or unavailable).
static func tilt() -> float:
	if not Settings.get_value("tilt_controls"):
		return 0.0
	var a := Input.get_accelerometer()
	return clampf(a.x / 5.0, -1.0, 1.0)
