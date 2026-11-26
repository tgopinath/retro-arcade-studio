class_name GameHUD
extends CanvasLayer
## In-game overlay shared by all games: pause button, score + best, an info
## slot (lives / timer / level), countdown, banners and a container for
## optional on-screen controls. Respects the safe area.

var game: BaseGame
var root: Control
var top_bar: HBoxContainer
var controls: Control       # games add on-screen controls here
var pause_button: Button
var score_label: Label
var best_label: Label
var info_label: Label
var _center_label: Label
var _blockers: Array[Control] = []
var _shown_score := 0
var _countdown: Tween
var _banner: Label


func _init(g: BaseGame) -> void:
	game = g
	layer = 10


func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	controls = Control.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(controls)

	# Soft scrim so the score stays readable over bright game backgrounds.
	var scrim := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.04, 0.1, 0.55))
	grad.set_color(1, Color(0.03, 0.04, 0.1, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	scrim.texture = gt
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	scrim.offset_bottom = 170 + Router.safe_margins().y
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe := Router.safe_margins()
	margin.add_theme_constant_override("margin_left", int(16 + safe.x))
	margin.add_theme_constant_override("margin_right", int(16 + safe.z))
	margin.add_theme_constant_override("margin_top", int(14 + safe.y))
	root.add_child(margin)
	top_bar = UIKit.hbox(12)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(top_bar)

	pause_button = UIKit.icon_button("pause", func(): game.pause_game(), "IconButton", 84)
	pause_button.name = "PauseButton"
	top_bar.add_child(pause_button)
	add_blocker(pause_button)

	var mid := UIKit.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_label = UIKit.label("0", "Score", HORIZONTAL_ALIGNMENT_CENTER)
	best_label = UIKit.label("BEST %d" % Scores.best(game.game_id, game.mode_key()), "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	mid.add_child(score_label)
	mid.add_child(best_label)
	top_bar.add_child(mid)

	var info_pill := UIKit.card("Pill")
	info_pill.custom_minimum_size = Vector2(84, 0)
	info_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_label = UIKit.label("", "", HORIZONTAL_ALIGNMENT_CENTER)
	info_pill.add_child(info_label)
	top_bar.add_child(info_pill)

	_center_label = UIKit.label("", "Display", HORIZONTAL_ALIGNMENT_CENTER)
	_center_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_center_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_center_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_center_label.add_theme_font_size_override("font_size", 120)
	_center_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	_center_label.add_theme_constant_override("outline_size", 14)
	_center_label.visible = false
	root.add_child(_center_label)


func set_score(v: int) -> void:
	if score_label == null:
		return
	score_label.text = str(v)
	if v > _shown_score and not Settings.reduced_motion:
		score_label.pivot_offset = score_label.size * 0.5
		var t := score_label.create_tween()
		t.tween_property(score_label, "scale", Vector2(1.18, 1.18), 0.05)
		t.tween_property(score_label, "scale", Vector2.ONE, 0.12)
	_shown_score = v


func set_info(text: String) -> void:
	if info_label:
		info_label.text = text


## Registers a control whose area should not count as gameplay touches.
func add_blocker(c: Control) -> void:
	_blockers.append(c)


func is_over_ui(pos: Vector2) -> bool:
	for c in _blockers:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().grow(8).has_point(pos):
			return true
	return false


## 3-2-1-GO. Calls done when finished. Runs while the tree is paused.
func countdown(from: int, done: Callable) -> void:
	cancel_countdown()
	_center_label.visible = true
	_center_label.process_mode = Node.PROCESS_MODE_ALWAYS
	var t := _center_label.create_tween()
	_countdown = t
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for i in range(from, 0, -1):
		t.tween_callback(_flash.bind(str(i), Tokens.TEXT, "tick"))
		t.tween_interval(0.55)
	t.tween_callback(_flash.bind("GO!", Tokens.ACCENT, "go"))
	t.tween_interval(0.35)
	t.tween_callback(func():
		_center_label.visible = false
		done.call())


func cancel_countdown() -> void:
	if _countdown and _countdown.is_valid():
		_countdown.kill()
	_countdown = null
	if _center_label:
		_center_label.visible = false


func _flash(text: String, col: Color, sfx: String) -> void:
	_center_label.text = text
	_center_label.add_theme_color_override("font_color", col)
	_center_label.pivot_offset = _center_label.size * 0.5
	_center_label.scale = Vector2(1.4, 1.4)
	_center_label.modulate.a = 1.0
	Audio.play(sfx)
	var t := _center_label.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_center_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Short mid-screen banner ("LEVEL 2", "COMBO x4").
func banner(text: String, col := Tokens.ACCENT, dur := 0.9) -> void:
	if is_instance_valid(_banner):
		_banner.queue_free()   # newest banner wins; never stack text
	var l := UIKit.label(text, "Title", HORIZONTAL_ALIGNMENT_CENTER)
	_banner = l
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("outline_size", 10)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	l.position.y -= 160
	root.add_child(l)
	l.pivot_offset = l.size * 0.5
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.2).from(Vector2(0.6, 0.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(dur)
	t.tween_property(l, "modulate:a", 0.0, 0.25)
	t.tween_callback(l.queue_free)


## Places a control at the bottom of the safe area. side: "left" | "right" | "center"
## (mirrored when the left-handed setting is on).
func place_control(c: Control, side: String, margin := Vector2(36, 48)) -> void:
	if Settings.get_value("left_handed"):
		side = "right" if side == "left" else "left"
	controls.add_child(c)
	var safe := Router.safe_margins()
	var vp := root.get_viewport_rect().size
	var s := c.custom_minimum_size
	c.size = s
	c.position.y = vp.y - s.y - margin.y - safe.w
	if side == "center":
		c.position.x = (vp.x - s.x) * 0.5
	else:
		c.position.x = margin.x + safe.x if side == "left" else vp.x - s.x - margin.x - safe.z
	add_blocker(c)
