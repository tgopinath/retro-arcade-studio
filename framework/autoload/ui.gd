extends Node
## Global UI services: builds the studio Theme from Tokens, registers input
## actions, and provides toasts, confirm dialogs, haptics and the simulated
## ad overlay used by the stub monetization provider.

var theme: Theme
var _toast_layer: CanvasLayer
var _toast_queue: Array = []
var _toast_busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	rebuild_theme()
	Settings.changed.connect(func(k, _v):
		if k in ["text_scale", "high_contrast"]:
			rebuild_theme())
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 100
	add_child(_toast_layer)
	Achievements.unlocked.connect(func(_g, def):
		Audio.play("achievement")
		toast("Achievement: " + str(def.get("title", "")) + ("   +%d" % int(def.coins) if int(def.get("coins", 0)) > 0 else ""), "trophy", Tokens.ACCENT))
	Missions.completed.connect(func(_g, m): toast("Mission done: " + str(m.desc), "check", Tokens.SUCCESS))
	Daily.completed.connect(func(_g, reward): toast("Daily challenge complete!  +%d" % reward, "calendar", Tokens.SUCCESS))


# --- Input -----------------------------------------------------------------

func _setup_input() -> void:
	var map := {
		"game_up": [KEY_UP, KEY_W], "game_down": [KEY_DOWN, KEY_S],
		"game_left": [KEY_LEFT, KEY_A], "game_right": [KEY_RIGHT, KEY_D],
		"game_action": [KEY_SPACE, KEY_ENTER], "game_pause": [KEY_P],
	}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in map[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)


# --- Theme -----------------------------------------------------------------

func rebuild_theme() -> void:
	theme = _build_theme()
	get_tree().root.theme = theme
	# CanvasLayers (modals, HUD, toasts) don't inherit the Window theme, so the
	# studio theme is also merged into Godot's default fallback theme.
	ThemeDB.get_default_theme().merge_with(theme)
	ThemeDB.fallback_font = theme.default_font
	ThemeDB.fallback_font_size = theme.default_font_size


static func _sb(bg: Color, radius := Tokens.RADIUS, pad_h := 24.0, pad_v := 14.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


## Chunky arcade button: coloured face with a darker "lip" that compresses on press.
func _button_styles(t: Theme, type_name: String, face: Color, lip: Color, radius := Tokens.RADIUS) -> void:
	var normal := _sb(face, radius)
	normal.border_color = lip
	normal.border_width_bottom = 7
	var hover := normal.duplicate()
	hover.bg_color = face.lightened(0.06)
	var pressed := normal.duplicate()
	pressed.bg_color = face.darkened(0.05)
	pressed.border_width_bottom = 2
	pressed.content_margin_top += 5
	pressed.expand_margin_top = -5
	var disabled := normal.duplicate()
	disabled.bg_color = face.darkened(0.45)
	disabled.border_color = lip.darkened(0.45)
	for st in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled],
			["hover_pressed", pressed], ["focus", StyleBoxEmpty.new()]]:
		t.set_stylebox(st[0], type_name, st[1])
	if type_name != "Button":
		t.set_type_variation(type_name, "Button")


func _build_theme() -> Theme:
	var hc: bool = Settings.get_value("high_contrast")
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Nunito", "Varela Round", "SF Pro Rounded", "Avenir Next", "Roboto", "Noto Sans", "Helvetica Neue", "Arial"])
	font.font_weight = 700
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	t.default_font = font
	t.default_font_size = Tokens.fs(Tokens.FS_BODY)

	var text_col := Color.WHITE if hc else Tokens.TEXT
	var muted := Color("#dfe3ff") if hc else Tokens.TEXT_MUTED
	t.set_color("font_color", "Label", text_col)
	t.set_color("font_color", "Button", text_col)
	t.set_color("font_pressed_color", "Button", text_col)
	t.set_color("font_hover_color", "Button", text_col)

	for v in [["Display", Tokens.FS_DISPLAY, text_col], ["Title", Tokens.FS_TITLE, text_col],
			["Heading", Tokens.FS_HEADING, text_col], ["Muted", Tokens.FS_SMALL, muted],
			["Small", Tokens.FS_SMALL, text_col], ["Score", Tokens.FS_TITLE, Tokens.ACCENT]]:
		t.set_type_variation(v[0], "Label")
		t.set_font_size("font_size", v[0], Tokens.fs(v[1]))
		t.set_color("font_color", v[0], v[2])
		if v[0] in ["Display", "Title", "Score"]:
			t.set_color("font_shadow_color", v[0], Color(0, 0, 0, 0.35))
			t.set_constant("shadow_offset_y", v[0], 4)
			t.set_constant("shadow_offset_x", v[0], 0)
	t.set_font_size("font_size", "Label", Tokens.fs(Tokens.FS_BODY))

	var surface2 := Tokens.SURFACE_2.lightened(0.1) if hc else Tokens.SURFACE_2
	_button_styles(t, "Button", surface2, surface2.darkened(0.35))
	_button_styles(t, "PrimaryButton", Tokens.PRIMARY, Tokens.PRIMARY_DARK)
	_button_styles(t, "SecondaryButton", Tokens.SECONDARY_DARK, Tokens.SECONDARY_DARK.darkened(0.35))
	_button_styles(t, "AccentButton", Tokens.ACCENT, Tokens.ACCENT.darkened(0.3))
	_button_styles(t, "DangerButton", Tokens.DANGER, Tokens.DANGER.darkened(0.35))
	_button_styles(t, "IconButton", Color(1, 1, 1, 0.12), Color(0, 0, 0, 0.25), 999)
	_button_styles(t, "CardButton", Tokens.SURFACE if not hc else Tokens.SURFACE_HC, Color(0, 0, 0, 0.35), Tokens.RADIUS)
	var ghost := _sb(Color(0, 0, 0, 0))
	ghost.border_color = Color(1, 1, 1, 0.5 if hc else 0.22)
	ghost.set_border_width_all(3)
	t.set_type_variation("GhostButton", "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(st, "GhostButton", ghost)
	t.set_stylebox("focus", "GhostButton", StyleBoxEmpty.new())

	var card := _sb(Tokens.SURFACE_HC if hc else Tokens.SURFACE, Tokens.RADIUS, Tokens.PAD, Tokens.PAD)
	if hc:
		card.border_color = Color(1, 1, 1, 0.6)
		card.set_border_width_all(2)
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", card)
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	var pill := _sb(Color(0, 0, 0, 0.35), 999, 18, 8)
	t.set_type_variation("Pill", "PanelContainer")
	t.set_stylebox("panel", "Pill", pill)

	var sb_scroll := StyleBoxFlat.new()
	sb_scroll.bg_color = Color(1, 1, 1, 0.25)
	sb_scroll.set_corner_radius_all(6)
	t.set_stylebox("grabber", "VScrollBar", sb_scroll)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_scroll)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb_scroll)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TooltipPanel", _sb(Tokens.SURFACE_2, 10, 12, 8))
	return t


# --- Feedback --------------------------------------------------------------

func haptic(ms := 20) -> void:
	if Settings.get_value("vibration") and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, 0.5)


## Slide-down toast at the top of the screen. Queued so they never overlap.
func toast(text: String, icon := "info", col := Tokens.SECONDARY) -> void:
	_toast_queue.append([text, icon, col])
	if not _toast_busy:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var item = _toast_queue.pop_front()
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var safe := Router.safe_margins()
	# In-game, drop below the HUD so the score stays visible.
	var below_hud := 130 if get_tree().current_scene is BaseGame else 0
	root.add_theme_constant_override("margin_top", int(safe.y) + 20 + below_hud)
	root.add_theme_constant_override("margin_left", 24)
	root.add_theme_constant_override("margin_right", 24)
	var card := UIKit.card("Card")
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = theme.get_stylebox("panel", "Card").duplicate()
	sb.border_color = item[2]
	sb.border_width_left = 8
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", sb)
	var row := UIKit.hbox(14)
	row.add_child(ArcadeIcon.make(item[1], 34, item[2]))
	var l := UIKit.label(item[0])
	l.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_SMALL + 2))
	row.add_child(l)
	card.add_child(row)
	root.add_child(card)
	_toast_layer.add_child(root)
	root.modulate.a = 0.0
	var t := root.create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.18)
	t.parallel().tween_property(root, "position:y", 0.0, 0.25).from(-40.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.0)
	t.tween_property(root, "modulate:a", 0.0, 0.25)
	t.tween_callback(func():
		root.queue_free()
		_next_toast())


## Modal confirm dialog. on_ok runs when confirmed.
func confirm(title: String, body: String, ok_text: String, on_ok: Callable, ok_variant := "DangerButton", cancel_text := "Cancel") -> Modal:
	var m := Modal.new()
	m.title = title
	m.body_text = body
	m.add_action(cancel_text, "GhostButton", func(): m.close())
	m.add_action(ok_text, ok_variant, func():
		m.close()
		on_ok.call())
	Router.push_modal(m)
	return m


## Full-screen fake ad / purchase sheet used by the stub provider in debug builds.
func show_ad_simulation(text: String, on_done: Callable) -> void:
	var m := Modal.new()
	m.title = "Debug build"
	m.body_text = text + "\n\nA real SDK would show its own screen here."
	m.dismissable = false
	m.add_action("Finish", "SecondaryButton", func():
		m.close()
		on_done.call())
	Router.push_modal(m)
