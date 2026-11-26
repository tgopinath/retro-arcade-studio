class_name ArcadeBackground
extends Control
## Shared animated backdrop: vertical gradient, a soft retro horizon grid and
## slow drifting sparkles. Cheap to draw (a few dozen primitives) and static
## when reduced motion is on.

var tint := Tokens.PRIMARY
var top_color := Tokens.BG_TOP
var bottom_color := Tokens.BG_BOTTOM
var show_grid := true
var _t := 0.0
var _sparkles: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		_sparkles.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(1.5, 4.0)))


func _process(delta: float) -> void:
	if Settings.reduced_motion:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([top_color, top_color, bottom_color, bottom_color]))
	# Glow blob behind content
	for i in 3:
		var a := 0.05 - i * 0.012
		draw_circle(Vector2(w * 0.5, h * 0.3), w * (0.45 + i * 0.18), Color(tint, a))
	if show_grid:
		var horizon := h * 0.72
		var gc := Color(tint, 0.14)
		for i in 9:
			var y := horizon + pow(float(i) / 8.0, 1.8) * (h - horizon) + fmod(_t * 12.0, 1.0) * 0.0
			draw_line(Vector2(0, y), Vector2(w, y), gc, 2.0)
		for i in range(-8, 9):
			var x0 := w * 0.5 + i * w * 0.06
			var x1 := w * 0.5 + i * w * 0.32
			draw_line(Vector2(x0, horizon), Vector2(x1, h), gc, 2.0)
	for s in _sparkles:
		var y := fmod(s.y + _t * 0.01 * s.z, 1.0) * h
		var x: float = s.x * w + sin(_t * 0.6 + s.z * 3.0) * 6.0
		var alpha := 0.25 + 0.25 * sin(_t * 1.5 + s.x * 20.0)
		draw_circle(Vector2(x, h - y), s.z, Color(1, 1, 1, alpha))
