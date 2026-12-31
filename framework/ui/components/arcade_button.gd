class_name ArcadeButton
extends Button
## The studio's signature button: soft drop shadow, a darker 3D "lip", a
## bevelled face with a glossy top highlight, and a press that physically
## sinks the face (and its label) into the lip. Variants are colours plus
## three shapes. Draws with a handful of reused StyleBoxes, and only redraws on
## state changes (or every frame while a CTA `pulse` glow is running).

enum Shape { PILL, ROUND, CARD }
const CARD_GLOSS_H := 24.0      # height of a card's top highlight band

var face := Tokens.PRIMARY:
	set(v):
		face = v
		queue_redraw()
var shape := Shape.PILL
var lip := Tokens.LIP
var ghost := false              # outline-only (secondary actions)
var glass := false              # translucent (icon buttons over game art)
var pulse := false:             # breathing glow for the main call-to-action
	set(v):
		pulse = v
		set_process(v)
## Moved down with the face when pressed. The button grows taller when its
## content needs more room than its minimum height (long or wrapped text in
## some languages), so text never spills over the card's edges.
var content: Control:
	set(v):
		content = v
		if v and not v.minimum_size_changed.is_connected(_queue_fit):
			v.minimum_size_changed.connect(_queue_fit)
		_queue_fit()

var _press := 0.0
## Text buttons: at least as wide as their icon + label plus `hug_pad`, so a
## long translation widens the button instead of spilling over its edges.
var hug_width := false
var hug_pad := 40.0
var _base_h := -1.0             # the minimum height (width) the caller asked for
var _base_w := -1.0
var _auto_h := -1.0             # the height (width) this button last set itself
var _auto_w := -1.0
var _fit_queued := false
var _hover := false
var _t := 0.0
var _sb_shadow := StyleBoxFlat.new()
var _sb_lip := StyleBoxFlat.new()
var _sb_face := StyleBoxFlat.new()
var _sb_gloss := StyleBoxFlat.new()
var _sb_glow := StyleBoxFlat.new()


func _init() -> void:
	flat = true
	# Focusable only with a game controller connected (d-pad/stick + A drive menus).
	focus_mode = Control.FOCUS_ALL if UI.has_gamepad() else Control.FOCUS_NONE
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for sb in [_sb_shadow, _sb_lip, _sb_face, _sb_gloss, _sb_glow]:
		sb.anti_aliasing = true
	mouse_entered.connect(func():
		_hover = true
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())
	button_down.connect(func(): _animate_press(1.0))
	button_up.connect(func(): _animate_press(0.0))
	resized.connect(_place_content)
	set_process(false)


func _ready() -> void:
	_place_content()
	_fit_height()


func _queue_fit() -> void:
	if _fit_queued:
		return
	_fit_queued = true
	_fit_height.call_deferred()


## Minimum height = the caller's height, or the content's height plus the lip
## (and with hug_width, the same for the width).
func _fit_height() -> void:
	_fit_queued = false
	if content == null or not is_instance_valid(content):
		return
	if _base_h < 0.0 or not is_equal_approx(custom_minimum_size.y, _auto_h):
		_base_h = custom_minimum_size.y   # set (or changed) by the caller
	var need := content.get_combined_minimum_size()
	var h := maxf(_base_h, ceilf(need.y + _depth()))
	_auto_h = h
	if not is_equal_approx(custom_minimum_size.y, h):
		custom_minimum_size.y = h
	if hug_width:
		if _base_w < 0.0 or not is_equal_approx(custom_minimum_size.x, _auto_w):
			_base_w = custom_minimum_size.x
		var w := maxf(_base_w, ceilf(need.x + hug_pad))
		_auto_w = w
		if not is_equal_approx(custom_minimum_size.x, w):
			custom_minimum_size.x = w


func _process(delta: float) -> void:
	if Settings.reduced_motion:
		return
	_t += delta
	queue_redraw()


func _animate_press(to: float) -> void:
	if Settings.reduced_motion:
		_set_press(to)
		return
	var t := create_tween()
	t.tween_method(_set_press, _press, to, Tokens.T_FAST * (0.6 if to > 0.5 else 1.0))


func _set_press(v: float) -> void:
	_press = v
	_place_content()
	queue_redraw()


func _depth() -> float:
	return 0.0 if (ghost or glass) else lip


func _place_content() -> void:
	if content == null:
		return
	var d := _depth()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 0
	content.offset_right = 0
	content.offset_top = d * _press
	content.offset_bottom = -d + d * _press


func _radius() -> int:
	match shape:
		Shape.ROUND:
			return int(minf(size.x, size.y) * 0.5)
		Shape.CARD:
			return Tokens.RADIUS
	return int(minf(Tokens.RADIUS, size.y * 0.5))


func _draw() -> void:
	var r := _radius()
	var d := _depth()
	var col := face
	if disabled:
		col = Color(face.lerp(Color(0.4, 0.42, 0.55), 0.65), face.a)
	elif _hover and _press < 0.5:
		col = face.lightened(0.07)
	var body := Rect2(Vector2.ZERO, size)
	if ghost:
		_sb_face.bg_color = Color(1, 1, 1, 0.04 + 0.05 * _press)
		_sb_face.set_corner_radius_all(r)
		_sb_face.border_color = Color(1, 1, 1, 0.32 if not Settings.get_value("high_contrast") else 0.7)
		_sb_face.set_border_width_all(3)
		_sb_face.shadow_size = 0
		draw_style_box(_sb_face, body)
		return
	# Breathing glow for the hero CTA.
	if pulse and not disabled:
		var k := 0.5 + 0.5 * sin(_t * 3.2)
		_sb_glow.bg_color = Color(col, 0.0)
		_sb_glow.set_corner_radius_all(r)
		_sb_glow.shadow_color = Color(col, 0.28 + 0.22 * k)
		_sb_glow.shadow_size = int(10 + 10 * k)
		draw_style_box(_sb_glow, Rect2(body.position, body.size - Vector2(0, d)))
	# Soft drop shadow
	_sb_shadow.bg_color = Color(0, 0, 0, 0)
	_sb_shadow.set_corner_radius_all(r)
	_sb_shadow.shadow_color = Tokens.SHADOW
	_sb_shadow.shadow_size = int(8 - 5 * _press) if not glass else 4
	_sb_shadow.shadow_offset = Vector2(0, 6 - 3 * _press)
	draw_style_box(_sb_shadow, Rect2(body.position + Vector2(0, d * 0.5), body.size - Vector2(0, d * 0.5)))
	# Lip (3D base)
	if d > 0.0:
		_sb_lip.bg_color = col.darkened(0.42)
		_sb_lip.set_corner_radius_all(r)
		draw_style_box(_sb_lip, Rect2(body.position + Vector2(0, d), body.size - Vector2(0, d)))
	# Face
	var face_rect := Rect2(body.position + Vector2(0, d * _press), body.size - Vector2(0, d))
	_sb_face.bg_color = col if not glass else Color(1, 1, 1, 0.13 + 0.08 * _press)
	_sb_face.set_corner_radius_all(r)
	_sb_face.border_color = col.lightened(0.38) if not glass else Color(1, 1, 1, 0.22)
	_sb_face.set_border_width_all(0)
	_sb_face.border_width_top = 2
	_sb_face.shadow_size = 0
	draw_style_box(_sb_face, face_rect)
	# Controller focus ring
	if has_focus():
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_corner_radius_all(r + 4)
		ring.border_color = Tokens.ACCENT
		ring.set_border_width_all(4)
		draw_style_box(ring, body.grow(5))
	# Gloss: the upper half of pills; on cards a fixed band along the top edge,
	# above the content (UIKit.tile starts its content below it), however tall the card grows.
	if not glass:
		var keep := face_rect.size.y * 0.52 if shape != Shape.CARD else maxf(0.0, face_rect.size.y - CARD_GLOSS_H)
		var g := face_rect.grow_individual(-5, -3, -5, -keep)
		_sb_gloss.bg_color = Color(1, 1, 1, 0.16 - 0.06 * _press)
		_sb_gloss.set_corner_radius_all(maxi(2, r - 5))
		draw_style_box(_sb_gloss, g)
