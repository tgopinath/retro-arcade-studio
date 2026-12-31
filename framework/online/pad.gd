class_name RaPad
extends Control
## On-screen controls for online matches: a d-pad on the left (hold a
## direction, or tap it once in snake) and an optional round action button on
## the right (fire, bomb...). Multi-touch, so moving and firing work together;
## arrow keys / WASD and Space / Enter work too (web, desktop, keyboards).
##   dir      0 none, 1 up, 2 right, 3 down, 4 left (held now)
##   last_dir the latest direction pressed (stays after release)
##   turns    how many direction presses so far (snake queues them)
##   presses  how many action presses so far

signal turned(d: int)
signal acted

const DIRS := [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var action_label := ""   # icon name for the action button ("" = no button)
var action_color := Color("#ff5a7a")
var accent := Color("#3ad1c8")
var dir := 0
var last_dir := 0
var turns := 0
var presses := 0
var _touches := {}      # index -> "pad" | "act"
var _key_dir := 0
var _key_act := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, 300)


func pad_center() -> Vector2:
	return Vector2(minf(size.x * 0.27, size.y * 0.5 + 10), size.y * 0.5)


func pad_radius() -> float:
	return minf(size.y * 0.46, size.x * 0.24)


func act_center() -> Vector2:
	return Vector2(size.x - minf(size.x * 0.2, size.y * 0.42), size.y * 0.5)


func act_radius() -> float:
	return minf(size.y * 0.34, size.x * 0.17)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if action_label != "" and e.position.distance_to(act_center()) < act_radius() * 1.3:
				_touches[e.index] = "act"
				_act()
			elif e.position.x < size.x * 0.6:
				_touches[e.index] = "pad"
				_set_dir(_dir_at(e.position))
		else:
			if _touches.get(e.index, "") == "pad":
				_set_dir(0)
			_touches.erase(e.index)
		accept_event()
	elif e is InputEventScreenDrag:
		if _touches.get(e.index, "") == "pad":
			_set_dir(_dir_at(e.position))
		accept_event()


func _dir_at(p: Vector2) -> int:
	var v := p - pad_center()
	if v.length() < pad_radius() * 0.18:
		return dir
	if absf(v.x) > absf(v.y):
		return 2 if v.x > 0 else 4
	return 3 if v.y > 0 else 1


func _set_dir(d: int) -> void:
	if d == dir:
		return
	dir = d
	if d != 0:
		last_dir = d
		turns += 1
		turned.emit(d)
	queue_redraw()


func _act() -> void:
	presses += 1
	acted.emit()
	queue_redraw()


func _process(_delta: float) -> void:
	var kd := 0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		kd = 1
	elif Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		kd = 2
	elif Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		kd = 3
	elif Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		kd = 4
	if kd != _key_dir:
		_key_dir = kd
		if not _touches.values().has("pad"):
			_set_dir(kd)
	var ka := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	if ka and not _key_act and action_label != "":
		_act()
	_key_act = ka


## Tests and bots press directions / the action like a finger would.
func press_dir(d: int) -> void:
	_set_dir(d)


func release_dir() -> void:
	_set_dir(0)


func _draw() -> void:
	var c := pad_center()
	var r := pad_radius()
	draw_circle(c, r, Color(1, 1, 1, 0.07))
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.16), 3.0)
	for d in [1, 2, 3, 4]:
		var v := Vector2(DIRS[d])
		var tip := c + v * r * 0.82
		var base := c + v * r * 0.42
		var side := Vector2(-v.y, v.x) * r * 0.24
		var col := accent if dir == d else Color(1, 1, 1, 0.55)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), col)
	if action_label != "":
		var a := act_center()
		var ar := act_radius()
		var held := _touches.values().has("act") or _key_act
		draw_circle(a + Vector2(0, 6), ar, action_color.darkened(0.45))
		draw_circle(a + (Vector2(0, 4) if held else Vector2.ZERO), ar, action_color)
		ArcadeIcon.paint(self, action_label, Rect2(a - Vector2(ar, ar) * 0.55 + (Vector2(0, 4) if held else Vector2.ZERO), Vector2(ar, ar) * 1.1), Color.WHITE)
