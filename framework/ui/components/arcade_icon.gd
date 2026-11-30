class_name ArcadeIcon
extends Control
## Vector icon set drawn with primitives: one consistent rounded style, no
## image assets, crisp at any resolution.

@export var icon := "play":
	set(v):
		icon = v
		queue_redraw()
@export var color := Tokens.TEXT:
	set(v):
		color = v
		queue_redraw()

const NAMES := ["play", "pause", "gear", "trophy", "star", "star_empty", "coin", "back", "home", "restart",
	"info", "help", "lock", "check", "close", "sound", "music", "vibrate", "cart", "gift", "calendar",
	"list", "palette", "medal", "grid", "heart", "bolt", "up", "down", "left", "right", "rotate", "ad"]


static func make(icon_name: String, size_px := 36.0, col := Tokens.TEXT) -> ArcadeIcon:
	var i := ArcadeIcon.new()
	i.icon = icon_name
	i.color = col
	i.custom_minimum_size = Vector2(size_px, size_px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	paint(self, icon, Rect2(Vector2.ZERO, size), color)


## Draws icon `icon_name` into rect `r` on any CanvasItem.
static func paint(canvas: CanvasItem, icon_name: String, r: Rect2, c: Color) -> void:
	var s := minf(r.size.x, r.size.y)
	if s < 1.0:
		return   # too small to see; degenerate polygons also fail to triangulate
	var o := r.position + (r.size - Vector2(s, s)) * 0.5
	var w := maxf(2.0, s * 0.11)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match icon_name:
		"play":
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.3, 0.18), P.call(0.82, 0.5), P.call(0.3, 0.82)]), c)
		"pause":
			canvas.draw_rect(Rect2(P.call(0.24, 0.18), Vector2(0.18, 0.64) * s), c)
			canvas.draw_rect(Rect2(P.call(0.58, 0.18), Vector2(0.18, 0.64) * s), c)
		"gear":
			for k in 8:
				var a := k * TAU / 8.0
				canvas.draw_line(P.call(0.5, 0.5), P.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * 0.44, c, s * 0.16)
			canvas.draw_circle(P.call(0.5, 0.5), s * 0.32, c)
			canvas.draw_circle(P.call(0.5, 0.5), s * 0.13, Color(0, 0, 0, 0.45))
		"trophy":
			canvas.draw_rect(Rect2(P.call(0.26, 0.14), Vector2(0.48, 0.34) * s), c)
			canvas.draw_circle(P.call(0.5, 0.46), s * 0.24, c)
			canvas.draw_arc(P.call(0.22, 0.32), s * 0.12, PI * 0.5, PI * 1.5, 10, c, w)
			canvas.draw_arc(P.call(0.78, 0.32), s * 0.12, -PI * 0.5, PI * 0.5, 10, c, w)
			canvas.draw_rect(Rect2(P.call(0.44, 0.64), Vector2(0.12, 0.14) * s), c)
			canvas.draw_rect(Rect2(P.call(0.28, 0.78), Vector2(0.44, 0.1) * s), c)
		"star", "star_empty":
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI / 2 + k * PI / 5
				var rad := 0.46 if k % 2 == 0 else 0.2
				pts.append(P.call(0.5, 0.54) + Vector2(cos(a), sin(a)) * rad * s)
			if icon_name == "star":
				canvas.draw_colored_polygon(pts, c)
			else:
				pts.append(pts[0])
				canvas.draw_polyline(pts, c, w * 0.7, true)
		"coin":
			canvas.draw_circle(P.call(0.5, 0.5), s * 0.44, c)
			canvas.draw_circle(P.call(0.5, 0.5), s * 0.32, c.darkened(0.25))
			canvas.draw_rect(Rect2(P.call(0.44, 0.3), Vector2(0.12, 0.4) * s), c)
		"back", "left":
			canvas.draw_polyline(PackedVector2Array([P.call(0.62, 0.18), P.call(0.3, 0.5), P.call(0.62, 0.82)]), c, w * 1.2, true)
		"right":
			canvas.draw_polyline(PackedVector2Array([P.call(0.38, 0.18), P.call(0.7, 0.5), P.call(0.38, 0.82)]), c, w * 1.2, true)
		"up":
			canvas.draw_polyline(PackedVector2Array([P.call(0.18, 0.62), P.call(0.5, 0.3), P.call(0.82, 0.62)]), c, w * 1.2, true)
		"down":
			canvas.draw_polyline(PackedVector2Array([P.call(0.18, 0.38), P.call(0.5, 0.7), P.call(0.82, 0.38)]), c, w * 1.2, true)
		"home":
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.12), P.call(0.9, 0.48), P.call(0.1, 0.48)]), c)
			canvas.draw_rect(Rect2(P.call(0.22, 0.46), Vector2(0.56, 0.4) * s), c)
			canvas.draw_rect(Rect2(P.call(0.42, 0.6), Vector2(0.16, 0.26) * s), Color(0, 0, 0, 0.4))
		"restart", "rotate":
			canvas.draw_arc(P.call(0.5, 0.52), s * 0.32, -PI * 0.35, PI * 1.45, 24, c, w)
			var tip: Vector2 = P.call(0.5, 0.52) + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * s * 0.32
			canvas.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.16, -0.12) * s, tip + Vector2(0.14, -0.02) * s, tip + Vector2(-0.04, 0.18) * s]), c)
		"info":
			canvas.draw_circle(P.call(0.5, 0.24), s * 0.09, c)
			canvas.draw_rect(Rect2(P.call(0.42, 0.4), Vector2(0.16, 0.46) * s), c)
		"help":
			canvas.draw_arc(P.call(0.5, 0.34), s * 0.2, PI, TAU + PI * 0.35, 16, c, w)
			canvas.draw_line(P.call(0.6, 0.48), P.call(0.5, 0.6), c, w)
			canvas.draw_circle(P.call(0.5, 0.82), s * 0.08, c)
		"lock":
			canvas.draw_arc(P.call(0.5, 0.42), s * 0.2, PI, TAU, 14, c, w)
			canvas.draw_rect(Rect2(P.call(0.2, 0.42), Vector2(0.6, 0.44) * s), c)
		"check":
			canvas.draw_polyline(PackedVector2Array([P.call(0.16, 0.52), P.call(0.4, 0.76), P.call(0.86, 0.26)]), c, w * 1.3, true)
		"close":
			canvas.draw_line(P.call(0.2, 0.2), P.call(0.8, 0.8), c, w * 1.2)
			canvas.draw_line(P.call(0.8, 0.2), P.call(0.2, 0.8), c, w * 1.2)
		"sound":
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.1, 0.38), P.call(0.3, 0.38), P.call(0.52, 0.16), P.call(0.52, 0.84), P.call(0.3, 0.62), P.call(0.1, 0.62)]), c)
			canvas.draw_arc(P.call(0.52, 0.5), s * 0.18, -PI * 0.3, PI * 0.3, 8, c, w * 0.8)
			canvas.draw_arc(P.call(0.52, 0.5), s * 0.34, -PI * 0.3, PI * 0.3, 10, c, w * 0.8)
		"music":
			canvas.draw_circle(P.call(0.3, 0.74), s * 0.14, c)
			canvas.draw_circle(P.call(0.74, 0.64), s * 0.14, c)
			canvas.draw_line(P.call(0.42, 0.74), P.call(0.42, 0.2), c, w)
			canvas.draw_line(P.call(0.86, 0.64), P.call(0.86, 0.12), c, w)
			canvas.draw_line(P.call(0.42, 0.22), P.call(0.86, 0.12), c, w * 1.4)
		"vibrate":
			canvas.draw_rect(Rect2(P.call(0.32, 0.14), Vector2(0.36, 0.72) * s), c, false, w)
			canvas.draw_line(P.call(0.14, 0.34), P.call(0.14, 0.66), c, w)
			canvas.draw_line(P.call(0.86, 0.34), P.call(0.86, 0.66), c, w)
		"cart":
			canvas.draw_polyline(PackedVector2Array([P.call(0.08, 0.2), P.call(0.22, 0.2), P.call(0.32, 0.64), P.call(0.8, 0.64), P.call(0.9, 0.32), P.call(0.26, 0.32)]), c, w, true)
			canvas.draw_circle(P.call(0.36, 0.8), s * 0.08, c)
			canvas.draw_circle(P.call(0.76, 0.8), s * 0.08, c)
		"gift":
			canvas.draw_rect(Rect2(P.call(0.16, 0.38), Vector2(0.68, 0.48) * s), c)
			canvas.draw_rect(Rect2(P.call(0.1, 0.28), Vector2(0.8, 0.14) * s), c)
			canvas.draw_rect(Rect2(P.call(0.45, 0.28), Vector2(0.1, 0.58) * s), Color(0, 0, 0, 0.35))
			canvas.draw_arc(P.call(0.38, 0.22), s * 0.1, 0, TAU, 12, c, w * 0.7)
			canvas.draw_arc(P.call(0.62, 0.22), s * 0.1, 0, TAU, 12, c, w * 0.7)
		"calendar":
			canvas.draw_rect(Rect2(P.call(0.14, 0.2), Vector2(0.72, 0.66) * s), c)
			canvas.draw_rect(Rect2(P.call(0.2, 0.4), Vector2(0.6, 0.4) * s), Color(0, 0, 0, 0.35))
			canvas.draw_line(P.call(0.32, 0.1), P.call(0.32, 0.28), c, w)
			canvas.draw_line(P.call(0.68, 0.1), P.call(0.68, 0.28), c, w)
		"list":
			for k in 3:
				canvas.draw_circle(P.call(0.18, 0.26 + k * 0.24), s * 0.07, c)
				canvas.draw_line(P.call(0.34, 0.26 + k * 0.24), P.call(0.86, 0.26 + k * 0.24), c, w)
		"palette":
			canvas.draw_circle(P.call(0.5, 0.5), s * 0.42, c)
			for k in 4:
				var a := -PI * 0.9 + k * PI * 0.4
				canvas.draw_circle(P.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * 0.24, s * 0.08, Color(0, 0, 0, 0.4))
		"medal":
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.28, 0.08), P.call(0.44, 0.08), P.call(0.56, 0.42), P.call(0.42, 0.46)]), c.darkened(0.2))
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.72, 0.08), P.call(0.56, 0.08), P.call(0.44, 0.42), P.call(0.58, 0.46)]), c.darkened(0.2))
			canvas.draw_circle(P.call(0.5, 0.64), s * 0.26, c)
		"grid":
			for gx in 2:
				for gy in 2:
					canvas.draw_rect(Rect2(P.call(0.14 + gx * 0.4, 0.14 + gy * 0.4), Vector2(0.32, 0.32) * s), c)
		"heart":
			canvas.draw_circle(P.call(0.33, 0.38), s * 0.2, c)
			canvas.draw_circle(P.call(0.67, 0.38), s * 0.2, c)
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.14, 0.46), P.call(0.86, 0.46), P.call(0.5, 0.88)]), c)
		"bolt":
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.58, 0.06), P.call(0.2, 0.56), P.call(0.46, 0.56), P.call(0.4, 0.94), P.call(0.8, 0.42), P.call(0.54, 0.42)]), c)
		"snake":
			var pts := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				pts.append(P.call(0.12 + t * 0.62, 0.62 + sin(t * TAU) * 0.18))
			canvas.draw_polyline(pts, c, s * 0.16, true)
			canvas.draw_circle(P.call(0.8, 0.5), s * 0.13, c)
			canvas.draw_circle(P.call(0.84, 0.46), s * 0.035, Color(0, 0, 0, 0.6))
			canvas.draw_circle(P.call(0.2, 0.24), s * 0.08, c)
		"blocks":
			for q in [Vector2(0.14, 0.5), Vector2(0.38, 0.5), Vector2(0.62, 0.5), Vector2(0.38, 0.26)]:
				canvas.draw_rect(Rect2(P.call(q.x, q.y), Vector2(0.22, 0.22) * s), c)
			canvas.draw_rect(Rect2(P.call(0.62, 0.74), Vector2(0.22, 0.12) * s), Color(c, 0.5))
		"brick":
			for row in 2:
				for k in 3:
					canvas.draw_rect(Rect2(P.call(0.1 + k * 0.28 + row * 0.0, 0.14 + row * 0.16), Vector2(0.24, 0.12) * s), c)
			canvas.draw_circle(P.call(0.55, 0.58), s * 0.08, c)
			canvas.draw_rect(Rect2(P.call(0.3, 0.8), Vector2(0.4, 0.08) * s), c)
		"car":
			canvas.draw_rect(Rect2(P.call(0.3, 0.1), Vector2(0.4, 0.8) * s), c)
			canvas.draw_rect(Rect2(P.call(0.36, 0.24), Vector2(0.28, 0.16) * s), Color(0, 0, 0, 0.4))
			canvas.draw_rect(Rect2(P.call(0.36, 0.6), Vector2(0.28, 0.12) * s), Color(0, 0, 0, 0.4))
			for wq in [Vector2(0.22, 0.18), Vector2(0.7, 0.18), Vector2(0.22, 0.66), Vector2(0.7, 0.66)]:
				canvas.draw_rect(Rect2(P.call(wq.x, wq.y), Vector2(0.08, 0.16) * s), c)
		"bomb":
			canvas.draw_circle(P.call(0.45, 0.58), s * 0.32, c)
			canvas.draw_circle(P.call(0.35, 0.48), s * 0.08, Color(1, 1, 1, 0.45))
			canvas.draw_line(P.call(0.62, 0.32), P.call(0.74, 0.16), c, w)
			canvas.draw_circle(P.call(0.8, 0.12), s * 0.07, Color("#ffc93c"))
		"tank":
			canvas.draw_rect(Rect2(P.call(0.14, 0.3), Vector2(0.72, 0.5) * s), c)
			canvas.draw_rect(Rect2(P.call(0.08, 0.24), Vector2(0.12, 0.62) * s), c.darkened(0.3))
			canvas.draw_rect(Rect2(P.call(0.8, 0.24), Vector2(0.12, 0.62) * s), c.darkened(0.3))
			canvas.draw_circle(P.call(0.5, 0.55), s * 0.16, c.darkened(0.2))
			canvas.draw_line(P.call(0.5, 0.55), P.call(0.5, 0.06), c.darkened(0.2), w * 1.1)
		"balloon":
			canvas.draw_circle(P.call(0.5, 0.4), s * 0.3, c)
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.44, 0.7), P.call(0.56, 0.7), P.call(0.5, 0.78)]), c)
			canvas.draw_line(P.call(0.5, 0.78), P.call(0.46, 0.95), c, w * 0.4)
			canvas.draw_circle(P.call(0.4, 0.3), s * 0.07, Color(1, 1, 1, 0.4))
		"ad":
			canvas.draw_rect(Rect2(P.call(0.08, 0.22), Vector2(0.84, 0.56) * s), c, false, w)
			canvas.draw_colored_polygon(PackedVector2Array([P.call(0.42, 0.36), P.call(0.64, 0.5), P.call(0.42, 0.64)]), c)
		_:
			canvas.draw_circle(P.call(0.5, 0.5), s * 0.3, c)
