extends Screen
## Studio splash: animated logo, then the game selection screen.
## Tap anywhere to skip.

var _done := false


func _init() -> void:
	scrolling = false


func _build() -> void:
	Audio.play_music(Audio.MENU_THEME)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	var logo := _Logo.new()
	logo.custom_minimum_size = Vector2(260, 220)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(logo)
	var title := UIKit.label("RETRO ARCADE", "Display", HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(title)
	var sub := UIKit.label("S T U D I O", "Heading", HORIZONTAL_ALIGNMENT_CENTER)
	sub.add_theme_color_override("font_color", Tokens.SECONDARY)
	body.add_child(sub)
	body.add_child(UIKit.spacer(60))
	var hint := UIKit.label("Tap to start", "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(hint)
	for c in [logo, title, sub, hint]:
		c.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(logo, "modulate:a", 1.0, 0.35)
	t.parallel().tween_property(logo, "position:y", 0.0, 0.5).from(-60.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(title, "modulate:a", 1.0, 0.25)
	t.tween_property(sub, "modulate:a", 1.0, 0.25)
	t.tween_property(hint, "modulate:a", 1.0, 0.25)
	t.tween_interval(1.4)
	t.tween_callback(_continue)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_continue()


func _continue() -> void:
	if _done:
		return
	_done = true
	Router.reset_to(Router.MAIN_MENU)
	Online.open_pending.call_deferred()   # a shared room link (?room=CODE) opens that game's online screen


func handle_back() -> bool:
	_continue()
	return true


## Original studio mark: an arcade cabinet screen with a joystick.
class _Logo:
	extends Control
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sb := StyleBoxFlat.new()
		sb.bg_color = Tokens.PRIMARY
		sb.set_corner_radius_all(40)
		sb.border_color = Tokens.PRIMARY_DARK
		sb.border_width_bottom = 12
		draw_style_box(sb, Rect2(w * 0.08, h * 0.25, w * 0.84, h * 0.7))
		var scr := StyleBoxFlat.new()
		scr.bg_color = Tokens.BG_BOTTOM
		scr.set_corner_radius_all(22)
		draw_style_box(scr, Rect2(w * 0.18, h * 0.35, w * 0.64, h * 0.36))
		# Pixel invader-style sprite of our own design, bobbing on the screen.
		var px := w * 0.035
		var cx := w * 0.5
		var cy := h * 0.53 + sin(_t * 3.0) * 4.0
		var rows := ["0011100", "0111110", "1101011", "1111111", "0101010"]
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "1":
					draw_rect(Rect2(cx + (x - 3.5) * px, cy + (y - 2.5) * px, px - 1, px - 1), Tokens.SECONDARY)
		# Joystick
		draw_line(Vector2(w * 0.5, h * 0.25), Vector2(w * 0.5 + sin(_t * 2.0) * 10.0, h * 0.08), Tokens.TEXT, 10)
		draw_circle(Vector2(w * 0.5 + sin(_t * 2.0) * 10.0, h * 0.08), 18, Tokens.ACCENT)
		draw_circle(Vector2(w * 0.3, h * 0.84), 12, Tokens.ACCENT)
		draw_circle(Vector2(w * 0.7, h * 0.84), 12, Tokens.SECONDARY)
