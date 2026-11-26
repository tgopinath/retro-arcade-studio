class_name ParticlePool
extends Node2D
## Reusable effects for every game: particle bursts, floating score text and
## shockwave rings. Everything is pre-allocated and recycled round-robin, so
## effects never allocate nodes during gameplay. Reduced-motion lowers counts.

const BURSTS := 8                # per size tier
const SMALL_PARTICLES := 12
const MAX_PARTICLES := 28
const TEXTS := 8
const RINGS := 6

var _bursts: Array[CPUParticles2D] = []      # large tier
var _small: Array[CPUParticles2D] = []       # small tier
var _si := 0
var _texts: Array[Label] = []
var _rings: Array[_Ring] = []
var _bi := 0
var _ti := 0
var _ri := 0


func _ready() -> void:
	z_index = 100
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0, 1))
	scale_curve.add_point(Vector2(1, 0.2))
	for i in BURSTS * 2:
		var p := CPUParticles2D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = MAX_PARTICLES if i < BURSTS else SMALL_PARTICLES
		p.lifetime = 0.6
		p.direction = Vector2.UP
		p.spread = 180.0
		p.gravity = Vector2(0, 520)
		p.initial_velocity_min = 120
		p.initial_velocity_max = 320
		p.damping_min = 40
		p.damping_max = 80
		p.scale_amount_min = 5
		p.scale_amount_max = 11
		p.scale_amount_curve = scale_curve
		p.color_ramp = ramp
		p.local_coords = false
		add_child(p)
		(_bursts if i < BURSTS else _small).append(p)
	for i in TEXTS:
		var l := Label.new()
		l.visible = false
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("outline_size", 8)
		l.size = Vector2(240, 60)
		add_child(l)
		_texts.append(l)
	for i in RINGS:
		var r := _Ring.new()
		r.visible = false
		add_child(r)
		_rings.append(r)


## Particle burst. amount <= 12 uses the small tier, otherwise 28. speed in px/s.
func burst(pos: Vector2, color: Color, amount := 16, speed := 260.0, gravity := 520.0) -> void:
	# Two fixed-size tiers instead of resizing `amount` (which reallocates).
	var p: CPUParticles2D
	if amount <= SMALL_PARTICLES or Settings.reduced_motion:
		p = _small[_si]
		_si = (_si + 1) % _small.size()
	else:
		p = _bursts[_bi]
		_bi = (_bi + 1) % _bursts.size()
	p.global_position = pos
	p.color = color
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, gravity)
	p.restart()
	p.emitting = true


## Rising, fading text ("+50", "COMBO x3").
func float_text(pos: Vector2, text: String, color := Tokens.ACCENT, font_size := 36) -> void:
	var l := _texts[_ti]
	_ti = (_ti + 1) % _texts.size()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.global_position = pos - l.size * 0.5
	l.visible = true
	l.modulate.a = 1.0
	l.scale = Vector2.ONE
	var t := l.create_tween()
	t.tween_property(l, "global_position:y", l.global_position.y - 70, 0.7).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	t.tween_callback(func(): l.visible = false)


## Expanding ring shockwave.
func ring(pos: Vector2, color: Color, radius := 80.0, dur := 0.35) -> void:
	if Settings.reduced_motion:
		return
	var r := _rings[_ri]
	_ri = (_ri + 1) % _rings.size()
	r.global_position = pos
	r.color = color
	r.visible = true
	var t := r.create_tween()
	t.tween_method(r.set_progress.bind(radius), 0.0, 1.0, dur)
	t.tween_callback(func(): r.visible = false)


class _Ring:
	extends Node2D
	var color := Color.WHITE
	var _p := 0.0
	var _radius := 80.0

	func set_progress(p: float, radius: float) -> void:
		_p = p
		_radius = radius
		queue_redraw()

	func _draw() -> void:
		draw_arc(Vector2.ZERO, _radius * _p, 0, TAU, 32, Color(color, 1.0 - _p), 6.0 * (1.0 - _p) + 1.0, true)
