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
var _accent := Tokens.ACCENT
var _info_icon: ArcadeIcon
var _hearts: HBoxContainer
var _ring: _Ring
var _banner: Control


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

	var th := Tokens.game_theme(game.game) if game.game else Tokens.game_theme(null)
	_accent = Color(th.primary).lightened(0.25)
	pause_button = UIKit.icon_button("pause", func(): game.pause_game(), "IconButton", Tokens.ICON_BTN)
	pause_button.name = "PauseButton"
	pause_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_child(pause_button)
	add_blocker(pause_button)

	var mid := UIKit.vbox(-6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := UIKit.caption("Score")   # caption() translates, then upper-cases
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	mid.add_child(cap)
	score_label = UIKit.label("0", "Score", HORIZONTAL_ALIGNMENT_CENTER)
	score_label.add_theme_font_size_override("font_size", Tokens.fs(58))
	score_label.add_theme_color_override("font_color", Tokens.TEXT)
	score_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.1, 0.7))
	score_label.add_theme_constant_override("outline_size", 10)
	mid.add_child(score_label)
	var best_row := UIKit.hbox(6)
	best_row.alignment = BoxContainer.ALIGNMENT_CENTER
	best_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	best_row.add_child(ArcadeIcon.make("trophy", 20, Tokens.ACCENT))
	best_label = UIKit.label("%d" % Scores.best(game.game_id, game.mode_key()), "Small")
	best_label.add_theme_color_override("font_color", Tokens.ACCENT)
	best_row.add_child(best_label)
	mid.add_child(best_row)
	top_bar.add_child(mid)

	var info_pill := UIKit.card("Pill")
	info_pill.custom_minimum_size = Vector2(Tokens.ICON_BTN, Tokens.ICON_BTN - 20)
	info_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var info_row := UIKit.hbox(8)
	info_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_info_icon = ArcadeIcon.make("info", 26, _accent)
	_info_icon.visible = false
	info_row.add_child(_info_icon)
	_hearts = HBoxContainer.new()
	_hearts.add_theme_constant_override("separation", 2)
	_hearts.visible = false
	info_row.add_child(_hearts)
	info_label = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_CENTER)
	info_label.add_theme_font_override("font", UI.display_font)
	info_label.add_theme_font_size_override("font_size", Tokens.fs(26))
	info_row.add_child(info_label)
	info_pill.add_child(info_row)
	top_bar.add_child(info_pill)

	_center_label = UIKit.label("", "Display", HORIZONTAL_ALIGNMENT_CENTER)
	_center_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_center_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_center_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_center_label.add_theme_font_size_override("font_size", 120)
	_center_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	_center_label.add_theme_constant_override("outline_size", 14)
	_center_label.visible = false
	_ring = _Ring.new()
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.color = _accent
	_ring.visible = false
	_ring.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_ring)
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


## Generic info chip (text with an optional icon).
func set_info(text: String, icon := "") -> void:
	if info_label == null:
		return
	_hearts.visible = false
	_info_icon.visible = icon != ""
	if icon != "" and _info_icon.icon != icon:
		_info_icon.icon = icon
	info_label.visible = true
	if info_label.text != text:
		info_label.text = text


## Lives as a row of hearts (falls back to "♥ x N" style text when many).
func set_lives(n: int, max_n := 3) -> void:
	if _hearts == null:
		return
	_info_icon.visible = false
	if n > 5:
		set_info("x%d" % n, "heart")
		return
	_hearts.visible = true
	info_label.visible = false
	var want := maxi(n, mini(max_n, 5))
	while _hearts.get_child_count() < want:
		_hearts.add_child(ArcadeIcon.make("heart", 28, Tokens.DANGER))
	while _hearts.get_child_count() > want:
		var c := _hearts.get_child(_hearts.get_child_count() - 1)
		_hearts.remove_child(c)
		c.queue_free()
	for i in _hearts.get_child_count():
		var ic: ArcadeIcon = _hearts.get_child(i)
		ic.color = Tokens.DANGER if i < n else Color(1, 1, 1, 0.18)


## Countdown timer chip; turns red and pulses under 10 seconds.
func set_timer(seconds: float) -> void:
	var sec := maxi(0, ceili(seconds))
	set_info("%d:%02d" % [sec / 60, sec % 60] if sec >= 60 else "%ds" % sec, "restart")
	var low := sec <= 10
	info_label.add_theme_color_override("font_color", Tokens.DANGER if low else Tokens.TEXT)
	_info_icon.color = Tokens.DANGER if low else _accent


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
		_ring.visible = false
		done.call())


func cancel_countdown() -> void:
	if _countdown and _countdown.is_valid():
		_countdown.kill()
	_countdown = null
	if _center_label:
		_center_label.visible = false
	if _ring:
		_ring.visible = false


func _flash(text: String, col: Color, sfx: String) -> void:
	_ring.visible = true
	_ring.color = _accent if text != "GO!" else Tokens.ACCENT
	_ring.restart(0.5 if text != "GO!" else 0.35)
	_center_label.text = text
	_center_label.add_theme_color_override("font_color", col)
	_center_label.pivot_offset = _center_label.size * 0.5
	_center_label.scale = Vector2(1.4, 1.4)
	_center_label.modulate.a = 1.0
	Audio.play(sfx)
	var t := _center_label.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_center_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Short mid-screen banner ("LEVEL 2", "COMBO x4"): a glowing pill that
## pops in, holds, then floats up and fades. The newest banner replaces older ones.
func banner(text: String, col := Tokens.ACCENT, dur := 0.9) -> void:
	if is_instance_valid(_banner):
		_banner.queue_free()
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.14, 0.88)
	sb.set_corner_radius_all(999)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.shadow_color = Color(col, 0.45)
	sb.shadow_size = 16
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UIKit.label(text, "Title", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_size_override("font_size", Tokens.fs(40))
	l.add_theme_color_override("font_color", col.lightened(0.15))
	p.add_child(l)
	root.add_child(p)
	_banner = p
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.position.y = root.get_viewport_rect().size.y * 0.3
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	p.pivot_offset = p.size * 0.5
	p.position.x = (root.get_viewport_rect().size.x - p.size.x) * 0.5
	if Settings.reduced_motion:
		var t0 := p.create_tween()
		t0.tween_interval(dur + 0.2)
		t0.tween_callback(p.queue_free)
		return
	var t := p.create_tween()
	t.tween_property(p, "scale", Vector2.ONE, 0.22).from(Vector2(0.5, 0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(p, "modulate:a", 1.0, 0.12).from(0.0)
	t.tween_interval(dur)
	t.tween_property(p, "position:y", p.position.y - 40.0, 0.25)
	t.parallel().tween_property(p, "modulate:a", 0.0, 0.25)
	t.tween_callback(p.queue_free)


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


## Expanding ring behind countdown numbers.
class _Ring:
	extends Control
	var color := Tokens.ACCENT
	var _p := 1.0
	var _dur := 0.5

	func restart(dur: float) -> void:
		_dur = dur
		_p = 0.0
		set_process(true)

	func _process(delta: float) -> void:
		_p = minf(1.0, _p + delta / _dur)
		queue_redraw()
		if _p >= 1.0:
			set_process(false)

	func _draw() -> void:
		var c := size * 0.5
		var r := 90.0 + 50.0 * _p
		draw_arc(c, r, -PI / 2, -PI / 2 + TAU * (1.0 - _p), 48, Color(color, 0.9), 10, true)
		draw_circle(c, 86.0, Color(0.03, 0.04, 0.12, 0.55 * (1.0 - _p * 0.5)))
