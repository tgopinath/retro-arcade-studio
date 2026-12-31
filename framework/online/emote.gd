class_name RaEmote
extends Control
## One of the fixed emotes (RaRoom.EMOTES), drawn in code: smile, laugh, wow,
## oops, heart, star. Used on emote buttons and in the pop-up bubbles above
## players. No text, nothing typed.

var kind := 0
var tint := Color("#ffc93c")


static func make(k: int, side := 56.0) -> RaEmote:
	var e := RaEmote.new()
	e.kind = clampi(k, 0, RaRoom.EMOTES.size() - 1)
	e.custom_minimum_size = Vector2(side, side)
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func _draw() -> void:
	paint(self, kind, Rect2(Vector2.ZERO, size), tint)


static func paint(ci: CanvasItem, k: int, r: Rect2, col := Color("#ffc93c")) -> void:
	var s := minf(r.size.x, r.size.y)
	var c := r.position + r.size * 0.5
	var ink := Color("#3a2410")
	var w := maxf(2.0, s * 0.07)
	match RaRoom.EMOTES[clampi(k, 0, RaRoom.EMOTES.size() - 1)]:
		"heart":
			var h := Color("#ff5a7a")
			ci.draw_circle(c + Vector2(-s * 0.17, -s * 0.08), s * 0.2, h)
			ci.draw_circle(c + Vector2(s * 0.17, -s * 0.08), s * 0.2, h)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.36, -s * 0.02), c + Vector2(s * 0.36, -s * 0.02), c + Vector2(0, s * 0.4)]), h)
			return
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				pts.append(c + Vector2(cos(a), sin(a)) * s * (0.44 if i % 2 == 0 else 0.19))
			ci.draw_colored_polygon(pts, Color("#ffc93c"))
			return
	ci.draw_circle(c, s * 0.44, col)
	ci.draw_arc(c, s * 0.44, 0, TAU, 32, col.darkened(0.25), w * 0.6)
	var eye_l := c + Vector2(-s * 0.15, -s * 0.1)
	var eye_r := c + Vector2(s * 0.15, -s * 0.1)
	match RaRoom.EMOTES[k]:
		"smile":
			ci.draw_circle(eye_l, s * 0.05, ink)
			ci.draw_circle(eye_r, s * 0.05, ink)
			ci.draw_arc(c + Vector2(0, s * 0.02), s * 0.22, 0.2, PI - 0.2, 14, ink, w)
		"laugh":
			ci.draw_arc(eye_l, s * 0.07, PI, TAU, 8, ink, w * 0.8)
			ci.draw_arc(eye_r, s * 0.07, PI, TAU, 8, ink, w * 0.8)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.24, s * 0.06), c + Vector2(s * 0.24, s * 0.06), c + Vector2(0, s * 0.3)]), ink)
		"wow":
			ci.draw_circle(eye_l, s * 0.06, ink)
			ci.draw_circle(eye_r, s * 0.06, ink)
			ci.draw_circle(c + Vector2(0, s * 0.18), s * 0.1, ink)
		"oops":
			ci.draw_line(eye_l + Vector2(-s * 0.05, -s * 0.05), eye_l + Vector2(s * 0.05, s * 0.05), ink, w * 0.7)
			ci.draw_line(eye_l + Vector2(-s * 0.05, s * 0.05), eye_l + Vector2(s * 0.05, -s * 0.05), ink, w * 0.7)
			ci.draw_line(eye_r + Vector2(-s * 0.05, -s * 0.05), eye_r + Vector2(s * 0.05, s * 0.05), ink, w * 0.7)
			ci.draw_line(eye_r + Vector2(-s * 0.05, s * 0.05), eye_r + Vector2(s * 0.05, -s * 0.05), ink, w * 0.7)
			ci.draw_line(c + Vector2(-s * 0.16, s * 0.2), c + Vector2(s * 0.16, s * 0.16), ink, w)


## A row of emote buttons; on_pick(index) is called on tap.
static func row(on_pick: Callable, side := 84.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in RaRoom.EMOTES.size():
		var b := UIKit.tile(side)
		b.name = "Emote_%s" % RaRoom.EMOTES[i]
		b.custom_minimum_size = Vector2(side * 0.9, side)
		b.tooltip_text = RaRoom.EMOTES[i]
		var e := RaEmote.make(i, side * 0.5)
		e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.content.add_child(e)
		b.pressed.connect(on_pick.bind(i))
		h.add_child(b)
	return h
