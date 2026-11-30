class_name GameArt
extends Panel
## A game's cover art (GameCover) clipped to a rounded card shape. The rounded
## Panel acts as a mask via clip_children, so the art keeps soft corners
## without extra textures. Animates gently when `animate` is on.

var game: GameDescriptor
var radius := Tokens.RADIUS
var icon_scale := 0.5      # kept for older callers; covers draw their own scene
var animate := false
var _t := 0.0
var _painter: Control


static func make(g: GameDescriptor, side := 120.0) -> GameArt:
	var a := GameArt.new()
	a.game = g
	a.custom_minimum_size = Vector2(side, side)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	add_theme_stylebox_override("panel", sb)
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_painter = _Painter.new()
	_painter.art = self
	_painter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_painter)
	set_process(animate)


func _process(delta: float) -> void:
	if Settings.reduced_motion or not is_visible_in_tree():
		return
	_t += delta
	_painter.queue_redraw()


class _Painter:
	extends Control
	var art: GameArt

	func _draw() -> void:
		if art and art.game:
			GameCover.paint(self, art.game, Rect2(Vector2.ZERO, size), art._t)
