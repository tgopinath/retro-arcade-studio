class_name GameArt
extends Control
## Cover art tile for a game: rounded gradient in the game's colours, a
## pattern of soft shapes and the game's icon. Used on cards and the hub.

var game: GameDescriptor
var radius := Tokens.RADIUS
var icon_scale := 0.5
var animate := false
var _t := 0.0


static func make(g: GameDescriptor, side := 120.0) -> GameArt:
	var a := GameArt.new()
	a.game = g
	a.custom_minimum_size = Vector2(side, side)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func _process(delta: float) -> void:
	if animate and not Settings.reduced_motion:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if game == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = game.color
	sb.set_corner_radius_all(radius)
	sb.border_color = game.color.darkened(0.3)
	sb.border_width_bottom = 6
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	# Diagonal stripes of the secondary colour for depth.
	var c2 := Color(game.color2, 0.35)
	for i in 4:
		var x := size.x * (0.15 + i * 0.3) + sin(_t + i) * 4.0
		draw_circle(Vector2(x, size.y * (0.8 - i * 0.12)), size.y * (0.18 - i * 0.025), c2)
	draw_circle(Vector2(size.x * 0.82, size.y * 0.2), size.y * 0.08, Color(1, 1, 1, 0.25))
	var s := minf(size.x, size.y) * icon_scale
	var bob := sin(_t * 2.0) * 4.0
	var r := Rect2((size - Vector2(s, s)) * 0.5 + Vector2(0, bob), Vector2(s, s))
	draw_set_transform(Vector2(0, 4))
	_draw_icon(r, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO)
	_draw_icon(r, Color.WHITE)


func _draw_icon(r: Rect2, col: Color) -> void:
	ArcadeIcon.paint(self, game.icon, r, col)
