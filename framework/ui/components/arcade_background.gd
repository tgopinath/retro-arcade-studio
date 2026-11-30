class_name ArcadeBackground
extends Control
## Shared animated backdrop: theme gradient, a soft glow, a per-game pattern
## (grid, dots, bricks, stripes, clouds, maze, diamonds, tent, stars) and
## drifting sparkles. Redraws at ~30 fps (static with reduced motion) to keep
## menus light on battery.

var tint := Tokens.PRIMARY
var top_color := Tokens.BG_TOP
var bottom_color := Tokens.BG_BOTTOM
var pattern := "grid"
var show_grid := true        # legacy flag: false hides the pattern
var _t := 0.0
var _acc := 0.0
var _sparkles: Array = []


func apply_theme(th: Dictionary) -> void:
	tint = th.get("glow", tint)
	top_color = th.get("bg_top", top_color)
	bottom_color = th.get("bg_bottom", bottom_color)
	pattern = th.get("pattern", pattern)
	queue_redraw()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 22:
		_sparkles.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(1.5, 3.6)))


func _process(delta: float) -> void:
	if Settings.reduced_motion:
		return
	_t += delta
	_acc += delta
	if _acc >= 1.0 / 30.0:
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([top_color, top_color, bottom_color, bottom_color]))
	for i in 3:
		draw_circle(Vector2(w * 0.5, h * 0.22), w * (0.42 + i * 0.2), Color(tint, 0.055 - i * 0.015))
	if show_grid:
		_draw_pattern(w, h)
	for s in _sparkles:
		var y := fmod(s.y + _t * 0.01 * s.z, 1.0) * h
		var x: float = s.x * w + sin(_t * 0.6 + s.z * 3.0) * 6.0
		draw_circle(Vector2(x, h - y), s.z, Color(1, 1, 1, 0.18 + 0.2 * sin(_t * 1.5 + s.x * 20.0)))


func _draw_pattern(w: float, h: float) -> void:
	var c := Color(tint, 0.1)
	var faint := Color(1, 1, 1, 0.035)
	match pattern:
		"dots":
			var step := 46.0
			var off := fmod(_t * 6.0, step)
			for y in range(0, int(h / step) + 2):
				for x in range(0, int(w / step) + 2):
					draw_circle(Vector2(x * step + (y % 2) * step * 0.5, y * step - off), 3.0, faint)
		"bricks":
			var bw := 90.0
			var bh := 40.0
			for y in range(int(h * 0.55 / bh), int(h / bh) + 1):
				for x in range(-1, int(w / bw) + 1):
					draw_rect(Rect2(Vector2(x * bw + (y % 2) * bw * 0.5, y * bh), Vector2(bw - 6, bh - 6)), Color(tint, 0.07), false, 2)
		"stripes":
			var sw := 70.0
			var off2 := fmod(_t * 30.0, sw * 2.0)
			var x2 := -h - sw * 2 + off2
			while x2 < w:
				draw_colored_polygon(PackedVector2Array([Vector2(x2, h), Vector2(x2 + sw, h), Vector2(x2 + sw + h * 0.6, 0), Vector2(x2 + h * 0.6, 0)]), faint)
				x2 += sw * 2
		"clouds":
			for k in 6:
				var cx := fposmod(k * 190.0 + _t * (8.0 + k * 2.0), w + 300.0) - 150.0
				var cy := h * (0.15 + 0.12 * k)
				for j in 3:
					draw_circle(Vector2(cx + (j - 1) * 50.0, cy - absf(j - 1) * -10.0), 46.0, Color(1, 1, 1, 0.035))
		"maze":
			var m := 60.0
			for y in range(0, int(h / m) + 1):
				for x in range(0, int(w / m) + 1):
					var hsh := (x * 73 + y * 151) % 4
					var p := Vector2(x, y) * m
					if hsh == 0:
						draw_line(p, p + Vector2(m, 0), faint, 6)
					elif hsh == 1:
						draw_line(p, p + Vector2(0, m), faint, 6)
		"diamonds":
			var d := 64.0
			for y in range(0, int(h / d) + 2):
				for x in range(0, int(w / d) + 2):
					var p2 := Vector2(x * d + (y % 2) * d * 0.5, y * d * 0.6)
					draw_colored_polygon(PackedVector2Array([p2 + Vector2(0, -8), p2 + Vector2(8, 0), p2 + Vector2(0, 8), p2 + Vector2(-8, 0)]), faint)
		"tent":
			var n := 8
			for k in n:
				var x0 := w * k / n
				if k % 2 == 0:
					draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, -h * 0.15), Vector2(x0, h), Vector2(x0 + w / n, h)]), Color(tint, 0.06))
		"stars":
			for k in 40:
				var sx := fmod(k * 137.0, w)
				var sy := fmod(k * 263.0, h)
				var a := 0.08 + 0.08 * sin(_t * 2.0 + k)
				draw_circle(Vector2(sx, sy), 2.0, Color(1, 0.95, 0.7, a))
		_:
			var horizon := h * 0.72
			for i in 9:
				var y := horizon + pow(float(i) / 8.0, 1.8) * (h - horizon)
				draw_line(Vector2(0, y), Vector2(w, y), c, 2.0)
			for i in range(-8, 9):
				draw_line(Vector2(w * 0.5 + i * w * 0.06, horizon), Vector2(w * 0.5 + i * w * 0.32, h), c, 2.0)
