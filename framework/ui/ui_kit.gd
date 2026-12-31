class_name UIKit
extends RefCounted
## Builders for the studio's responsive UI components. Screens are composed
## in code from these so every game shares the same look and touch sizes.


## Colour for a button variant (optionally tinted by a game theme colour).
static func variant_color(variant: String, tint := Color(0, 0, 0, 0)) -> Color:
	match variant:
		"PrimaryButton":
			return tint if tint.a > 0.0 else Tokens.PRIMARY
		"SecondaryButton":
			return Tokens.SECONDARY_DARK
		"AccentButton":
			return Tokens.ACCENT
		"DangerButton":
			return Tokens.DANGER
		"CardButton":
			return Tokens.SURFACE.lerp(tint, 0.18) if tint.a > 0.0 else Tokens.SURFACE
	return Tokens.SURFACE_3


## Large touch button. variant: Button | PrimaryButton | SecondaryButton |
## AccentButton | GhostButton | DangerButton | CardButton. `tint` re-colours
## primary/card buttons with a game's own colour.
static func button(text: String, variant := "PrimaryButton", icon := "", cb := Callable(), height := Tokens.BUTTON_H, tint := Color(0, 0, 0, 0)) -> Button:
	var b := ArcadeButton.new()
	b.theme_type_variation = variant
	b.face = variant_color(variant, tint)
	b.ghost = variant == "GhostButton"
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if height < Tokens.BUTTON_H:
		b.lip = 6.0
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fg := Tokens.on_color(b.face) if not b.ghost else Tokens.TEXT
	if icon != "":
		row.add_child(ArcadeIcon.make(icon, height * 0.36, fg))
	if text != "":
		var l := Label.new()
		l.text = text
		l.add_theme_font_override("font", UI.display_font)
		l.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_BODY + 2 if height >= Tokens.BUTTON_H else Tokens.FS_SMALL + 1))
		l.add_theme_color_override("font_color", fg)
		if variant != "GhostButton" and variant != "AccentButton":
			l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
			l.add_theme_constant_override("shadow_offset_y", 2)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
	b.add_child(row)
	b.hug_width = text != ""
	b.content = row
	b.set_meta("label_row", row)
	juice(b, "click")
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## Round icon-only button (pause, back, settings...). 88 px by default.
static func icon_button(icon: String, cb: Callable, variant := "IconButton", side := Tokens.ICON_BTN, sfx := "click") -> Button:
	var b := ArcadeButton.new()
	b.theme_type_variation = variant
	b.shape = ArcadeButton.Shape.ROUND
	b.glass = variant == "IconButton"
	b.face = variant_color(variant)
	b.custom_minimum_size = Vector2(side, side)
	b.tooltip_text = icon.capitalize()
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := ArcadeIcon.make(icon, side * 0.4, Tokens.TEXT)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := side * 0.29
	ic.offset_left = m
	ic.offset_top = m
	ic.offset_right = -m
	ic.offset_bottom = -m
	holder.add_child(ic)
	b.add_child(holder)
	b.content = holder
	juice(b, sfx)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## Card-shaped tappable container; add your layout to the returned `content`.
static func tile(height: float, tint := Color(0, 0, 0, 0)) -> ArcadeButton:
	var b := ArcadeButton.new()
	b.theme_type_variation = "CardButton"
	b.shape = ArcadeButton.Shape.CARD
	b.lip = 6.0
	b.face = variant_color("CardButton", tint)
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var holder := MarginContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Content starts below the top highlight band and keeps even padding below;
	# the card grows with its content (ArcadeButton), so long text never clips.
	holder.add_theme_constant_override("margin_left", 18)
	holder.add_theme_constant_override("margin_right", 18)
	holder.add_theme_constant_override("margin_top", int(ArcadeButton.CARD_GLOSS_H) + 6)
	holder.add_theme_constant_override("margin_bottom", 18)
	b.add_child(holder)
	b.content = holder
	juice(b, "click")
	return b


## Press feedback: a tiny squash (the lip does the rest), sound and haptic.
static func juice(b: BaseButton, sfx := "click") -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		if not Settings.reduced_motion:
			b.create_tween().tween_property(b, "scale", Vector2(0.97, 0.97), 0.06))
	b.button_up.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	b.pressed.connect(func():
		Audio.play(sfx)
		UI.haptic(12))


## Fades/slides a list of controls in one after another (menus, cards).
static func stagger_in(items: Array, delay := 0.05) -> void:
	if Settings.reduced_motion:
		return
	var i := 0
	for c in items:
		if not (c is CanvasItem):
			continue
		c.modulate.a = 0.0
		var t: Tween = c.create_tween()
		t.tween_interval(delay + i * Tokens.STAGGER)
		t.tween_property(c, "modulate:a", 1.0, Tokens.T_MED).set_ease(Tween.EASE_OUT)
		i += 1


## Section caption: small, wide-tracked, muted.
static func caption(text: String) -> Label:
	var l := label(TranslationServer.translate(text).to_upper(), "Caption")   # translate before upper-casing
	return l


## Translates a [format, args] pair: the format through tr(), and every arg that
## is itself a [format, args] pair the same way (numbers and text pass through).
## For text built from numbers, e.g. a garage card's "Spd 100 · Acc 120 · Grip 90".
static func tr_format(spec) -> String:
	if not spec is Array:
		return str(spec)
	var args: Array = []
	for a in spec[1]:
		args.append(tr_format(a) if a is Array else a)
	return TranslationServer.translate(str(spec[0])) % args


static func label(text: String, variation := "", align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func card(variation := "Card") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	return p


static func vbox(gap := Tokens.GAP) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


static func hbox(gap := Tokens.GAP) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h


static func spacer(h := 0.0, expand := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func badge(text: String, col := Tokens.ACCENT, fg := Tokens.TEXT_ON_ACCENT) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, "Small")
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Live coin counter pill.
static func coin_pill() -> PanelContainer:
	var p := card("Pill")
	var row := hbox(8)
	row.add_child(ArcadeIcon.make("coin", 32, Tokens.ACCENT))
	var l := label(str(Economy.coins), "Heading")
	l.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_BODY))
	row.add_child(l)
	p.add_child(row)
	var on_change := func(total: int, delta: int):
		l.text = str(total)
		if delta > 0 and not Settings.reduced_motion and p.is_inside_tree():
			p.pivot_offset = p.size * 0.5
			var t := p.create_tween()
			t.tween_property(p, "scale", Vector2(1.15, 1.15), 0.08)
			t.tween_property(p, "scale", Vector2.ONE, 0.15)
	Economy.coins_changed.connect(on_change)
	p.tree_exiting.connect(func(): Economy.coins_changed.disconnect(on_change))
	return p


## A settings row with a large ON/OFF switch bound to a Settings key.
static func toggle_row(title: String, key: String, icon := "", desc := "") -> Control:
	var row := hbox(16)
	row.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	if icon != "":
		row.add_child(ArcadeIcon.make(icon, 34, Tokens.TEXT_MUTED))
	var texts := vbox(2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_child(label(title))
	if desc != "":
		texts.add_child(label(desc, "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(texts)
	var sw := SwitchButton.new()
	sw.set_pressed_no_signal(bool(Settings.get_value(key)))
	sw.toggled.connect(func(on: bool): Settings.set_value(key, on))
	sw.name = "Switch_" + key
	row.add_child(sw)
	return row


## A row cycling through fixed choices (text size, game speed...).
static func choice_row(title: String, key: String, values: Array, names: Array, icon := "") -> Control:
	var row := hbox(16)
	row.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	if icon != "":
		row.add_child(ArcadeIcon.make(icon, 34, Tokens.TEXT_MUTED))
	var l := label(title)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var idx := values.find(Settings.get_value(key))
	var b := button(str(names[max(0, idx)]), "Button", "", Callable(), Tokens.BUTTON_H_SM)
	b.custom_minimum_size.x = 190
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.name = "Choice_" + key
	b.pressed.connect(func():
		var i := (values.find(Settings.get_value(key)) + 1) % values.size()
		Settings.set_value(key, values[i])
		var lab: Label = b.get_meta("label_row").get_child(0)
		lab.text = str(names[i]))
	row.add_child(b)
	return row


## Volume row: - [segments] + with big targets (sliders are fiddly on phones).
static func volume_row(title: String, key: String, icon := "") -> Control:
	var row := hbox(12)
	row.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	if icon != "":
		row.add_child(ArcadeIcon.make(icon, 34, Tokens.TEXT_MUTED))
	var l := label(title)
	l.custom_minimum_size.x = 120
	row.add_child(l)
	var bar := SegmentBar.new()
	bar.value = float(Settings.get_value(key))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var set_v := func(v: float):
		v = clampf(snappedf(v, 0.1), 0.0, 1.0)
		Settings.set_value(key, v)
		bar.value = v
	var minus := icon_button("left", func(): set_v.call(float(Settings.get_value(key)) - 0.1), "IconButton", 64)
	var plus := icon_button("right", func(): set_v.call(float(Settings.get_value(key)) + 0.1), "IconButton", 64)
	minus.name = "Minus_" + key
	plus.name = "Plus_" + key
	bar.changed_by_touch.connect(func(v: float): set_v.call(v))
	row.add_child(minus)
	row.add_child(bar)
	row.add_child(plus)
	return row


## Small horizontal segmented meter (also tappable).
class SegmentBar:
	extends Control
	signal changed_by_touch(v: float)
	var value := 0.5:
		set(v):
			value = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(160, 44)

	func _draw() -> void:
		var n := 10
		var gap := 4.0
		var w := (size.x - gap * (n - 1)) / n
		for i in n:
			var on := i < int(round(value * n))
			var r := Rect2(Vector2(i * (w + gap), size.y * 0.2), Vector2(w, size.y * 0.6))
			draw_rect(r, Tokens.SECONDARY if on else Color(1, 1, 1, 0.12))

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			changed_by_touch.emit(clampf(ceilf(e.position.x / size.x * 10.0) / 10.0, 0.0, 1.0))
			accept_event()


## Big pill switch.
class SwitchButton:
	extends Button
	var _knob := 0.0

	func _init() -> void:
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		flat = true
		custom_minimum_size = Vector2(104, 60)
		toggled.connect(func(on: bool):
			Audio.play("click")
			UI.haptic(10)
			var t := create_tween()
			t.tween_method(_set_knob, _knob, 1.0 if on else 0.0, 0.12))

	func _set_knob(v: float) -> void:
		_knob = v
		queue_redraw()

	func _ready() -> void:
		_knob = 1.0 if button_pressed else 0.0

	func _draw() -> void:
		var r := Rect2(Vector2(4, (size.y - 48) * 0.5), Vector2(size.x - 8, 48))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Tokens.SECONDARY.lerp(Color(1, 1, 1, 0.16), 1.0 - _knob)
		sb.set_corner_radius_all(24)
		draw_style_box(sb, r)
		var x := lerpf(r.position.x + 24, r.end.x - 24, _knob)
		draw_circle(Vector2(x, r.get_center().y), 19, Tokens.TEXT)
