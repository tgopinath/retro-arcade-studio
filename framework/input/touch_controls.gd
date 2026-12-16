class_name TouchControls
extends RefCounted
## Optional on-screen controls (shown when Settings.onscreen_controls is on).
## They read raw multi-touch so a d-pad and an action button can be held at
## the same time, which emulated mouse input can't do.


## Four-way pad. Emits `direction(dir)` on press, repeating while held if repeat_ms > 0.
class DPad:
	extends Control
	signal direction(dir: Vector2i)
	signal released
	var repeat_ms := 0
	var color := Tokens.TEXT
	var _active := Vector2i.ZERO
	var _index := -1
	var _next_repeat := 0

	func _init() -> void:
		custom_minimum_size = Vector2(240, 240)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if e is InputEventScreenTouch:
			if e.pressed and _index == -1 and get_global_rect().has_point(e.position):
				_index = e.index
				_press(_dir_at(e.position))
				get_viewport().set_input_as_handled()
			elif not e.pressed and e.index == _index:
				_index = -1
				_active = Vector2i.ZERO
				released.emit()
				queue_redraw()
		elif e is InputEventScreenDrag and e.index == _index:
			var d := _dir_at(e.position)
			if d != _active:
				_press(d)

	func _process(_d: float) -> void:
		if repeat_ms > 0 and _active != Vector2i.ZERO and Time.get_ticks_msec() >= _next_repeat:
			_next_repeat = Time.get_ticks_msec() + repeat_ms
			direction.emit(_active)

	func _press(d: Vector2i) -> void:
		_active = d
		_next_repeat = Time.get_ticks_msec() + maxi(repeat_ms * 2, 1)
		direction.emit(d)
		UI.haptic(8)
		queue_redraw()

	func _dir_at(p: Vector2) -> Vector2i:
		return SwipeInput._dir(p - get_global_rect().get_center())

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(0, 0, 0, 0.28))
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var p := c + Vector2(d) * r * 0.58
			var on: bool = d == _active
			draw_circle(p, r * 0.3, Color(1, 1, 1, 0.35 if on else 0.14))
			var names := {Vector2i.UP: "up", Vector2i.DOWN: "down", Vector2i.LEFT: "left", Vector2i.RIGHT: "right"}
			ArcadeIcon.paint(self, names[d], Rect2(p - Vector2(r, r) * 0.18, Vector2(r, r) * 0.36), Color(color, 0.9))


## Floating virtual joystick. `vector` is the analog value (-1..1, length
## ≤ 1); `direction` is the dominant 4-way direction (Vector2i.ZERO in the
## dead zone). The knob appears where the finger lands inside the control.
class Joystick:
	extends Control
	signal changed(dir: Vector2i)
	var vector := Vector2.ZERO
	var direction := Vector2i.ZERO
	var dead_zone := 0.28
	var color := Tokens.TEXT
	var _index := -1
	var _center := Vector2.ZERO
	var _knob := Vector2.ZERO

	func _init() -> void:
		custom_minimum_size = Vector2(280, 280)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func radius() -> float:
		return minf(size.x, size.y) * 0.42

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if e is InputEventScreenTouch:
			if e.pressed and _index == -1 and get_global_rect().has_point(e.position):
				_index = e.index
				_center = e.position - global_position
				_center = _center.clamp(Vector2.ONE * radius(), size - Vector2.ONE * radius())
				_move(e.position)
				get_viewport().set_input_as_handled()
			elif not e.pressed and e.index == _index:
				_index = -1
				release()
		elif e is InputEventScreenDrag and e.index == _index:
			_move(e.position)

	func release() -> void:
		vector = Vector2.ZERO
		_knob = Vector2.ZERO
		_center = size * 0.5
		_set_dir(Vector2i.ZERO)
		queue_redraw()

	func _move(p: Vector2) -> void:
		var off := p - global_position - _center
		_knob = off.limit_length(radius())
		vector = _knob / radius()
		if vector.length() < dead_zone:
			_set_dir(Vector2i.ZERO)
		else:
			_set_dir(SwipeInput._dir(vector))
		queue_redraw()

	## For keyboard/tests: drive the stick directly.
	func set_direction(d: Vector2i) -> void:
		vector = Vector2(d)
		_knob = vector * radius()
		_set_dir(d)
		queue_redraw()

	func _set_dir(d: Vector2i) -> void:
		if d != direction:
			direction = d
			changed.emit(d)
			if d != Vector2i.ZERO:
				UI.haptic(6)

	func _ready() -> void:
		_center = size * 0.5
		resized.connect(_recenter)

	func _recenter() -> void:
		if _index == -1:
			_center = size * 0.5

	func _draw() -> void:
		var r := radius()
		draw_circle(_center, r, Color(0, 0, 0, 0.28))
		draw_arc(_center, r, 0, TAU, 40, Color(1, 1, 1, 0.18), 3, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var on: bool = Vector2(direction) == d
			draw_circle(_center + d * r * 0.78, 7, Color(1, 1, 1, 0.6 if on else 0.15))
		draw_circle(_center + _knob, r * 0.42, Color(color, 0.85 if _index != -1 or direction != Vector2i.ZERO else 0.45))


## Round action button with hold support.
class ActionButton:
	extends Control
	signal pressed
	signal released
	var icon := "bolt"
	var color := Tokens.PRIMARY
	var is_down := false
	var _index := -1

	func _init() -> void:
		custom_minimum_size = Vector2(150, 150)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if e is InputEventScreenTouch:
			if e.pressed and _index == -1 and get_global_rect().has_point(e.position):
				_index = e.index
				is_down = true
				pressed.emit()
				UI.haptic(10)
				queue_redraw()
				get_viewport().set_input_as_handled()
			elif not e.pressed and e.index == _index:
				_index = -1
				is_down = false
				released.emit()
				queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c + Vector2(0, 6), r * 0.92, Color(0, 0, 0, 0.3))
		draw_circle(c + Vector2(0, 3 if is_down else 0), r * 0.92, Color(color, 0.75 if is_down else 0.55))
		ArcadeIcon.paint(self, icon, Rect2(c - Vector2(r, r) * 0.4, Vector2(r, r) * 0.8), Color.WHITE)


## Invisible multi-touch swipe area for local two-player: each player swipes
## inside their own zone (e.g. the left and right halves of the screen) and
## both can swipe at the same time. Also emits taps. Tinted faintly so each
## player can see their side.
class SwipeZone:
	extends Control
	signal swiped(dir: Vector2i)
	signal tapped(pos: Vector2)
	var min_swipe_px := 36.0
	var color := Color(1, 1, 1, 0.0)
	var _index := -1
	var _anchor := Vector2.ZERO
	var _start := Vector2.ZERO
	var _start_ms := 0
	var _moved := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if e is InputEventScreenTouch:
			if e.pressed and _index == -1 and get_global_rect().has_point(e.position):
				_index = e.index
				_anchor = e.position
				_start = e.position
				_start_ms = Time.get_ticks_msec()
				_moved = false
			elif not e.pressed and e.index == _index:
				_index = -1
				if not _moved and e.position.distance_to(_start) < 24.0 and Time.get_ticks_msec() - _start_ms < 300:
					tapped.emit(e.position)
		elif e is InputEventScreenDrag and e.index == _index:
			var d: Vector2 = e.position - _anchor
			if d.length() >= min_swipe_px:
				_moved = true
				_anchor = e.position
				swiped.emit(SwipeInput._dir(d))
				UI.haptic(6)

	func _draw() -> void:
		if color.a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), color)
