extends Node
## Global UI services: builds the studio Theme from Tokens, registers input
## actions, and provides toasts, confirm dialogs, haptics and the simulated
## ad overlay used by the stub monetization provider.

var theme: Theme
var ui_font: Font           # Nunito Bold: body / UI text
var ui_font_heavy: Font     # Nunito ExtraBold: emphasis
var display_font: Font      # Fredoka SemiBold: titles, scores, buttons
var _toast_layer: CanvasLayer
var _toast_queue: Array = []
var _toast_busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_load_fonts()
	rebuild_theme()
	Settings.changed.connect(func(k, _v):
		if k in ["text_scale", "high_contrast"]:
			rebuild_theme())
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 100
	add_child(_toast_layer)
	Achievements.unlocked.connect(func(_g, def):
		Audio.play("achievement")
		toast(tr("Achievement: %s") % tr(str(def.get("title", ""))) + ("   +%d" % int(def.coins) if int(def.get("coins", 0)) > 0 else ""), "trophy", Tokens.ACCENT))
	Missions.completed.connect(func(_g, m): toast(tr("Mission done: %s") % tr(str(m.desc)), "check", Tokens.SUCCESS))
	Daily.completed.connect(func(_g, reward): toast(tr("Daily challenge complete!  +%d") % reward, "calendar", Tokens.SUCCESS))


# --- Input -----------------------------------------------------------------

func _setup_input() -> void:
	# Keyboard + any gamepad drive the shared game_* actions. The p1_/p2_
	# actions split them for local two-player: P1 = WASD/Space or the first
	# gamepad, P2 = arrows/Enter or the second gamepad.
	var map := {
		"game_up": [KEY_UP, KEY_W], "game_down": [KEY_DOWN, KEY_S],
		"game_left": [KEY_LEFT, KEY_A], "game_right": [KEY_RIGHT, KEY_D],
		"game_action": [KEY_SPACE, KEY_ENTER], "game_pause": [KEY_P],
		"p1_up": [KEY_W], "p1_down": [KEY_S], "p1_left": [KEY_A], "p1_right": [KEY_D], "p1_action": [KEY_SPACE],
		"p2_up": [KEY_UP], "p2_down": [KEY_DOWN], "p2_left": [KEY_LEFT], "p2_right": [KEY_RIGHT], "p2_action": [KEY_ENTER],
	}
	var pads := {
		"up": [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
		"left": [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0], "right": [JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
	}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.45)
		for k in map[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		var parts: PackedStringArray = action.split("_")
		var device := -1 if parts[0] == "game" else (0 if parts[0] == "p1" else 1)
		var what := parts[1]
		if pads.has(what):
			var b := InputEventJoypadButton.new()
			b.device = device
			b.button_index = pads[what][0]
			InputMap.action_add_event(action, b)
			var m := InputEventJoypadMotion.new()
			m.device = device
			m.axis = pads[what][1]
			m.axis_value = pads[what][2]
			InputMap.action_add_event(action, m)
		elif what == "action":
			for btn in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER]:
				var b := InputEventJoypadButton.new()
				b.device = device
				b.button_index = btn
				InputMap.action_add_event(action, b)
		elif what == "pause":
			var b := InputEventJoypadButton.new()
			b.device = device
			b.button_index = JOY_BUTTON_START
			InputMap.action_add_event(action, b)


## Gives keyboard/controller focus to the first focusable button under root.
func focus_first(root: Node) -> void:
	if not is_instance_valid(root):
		return
	for b in root.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and b.focus_mode != Control.FOCUS_NONE and not b.disabled:
			b.grab_focus()
			return


## True when a game controller is connected (menus then take focus so the
## d-pad / stick and A / B can drive them).
func has_gamepad() -> bool:
	return not Input.get_connected_joypads().is_empty()


# --- Theme -----------------------------------------------------------------

func rebuild_theme() -> void:
	theme = _build_theme()
	get_tree().root.theme = theme
	# CanvasLayers (modals, HUD, toasts) don't inherit the Window theme, so the
	# studio theme is also merged into Godot's default fallback theme.
	ThemeDB.get_default_theme().merge_with(theme)
	ThemeDB.fallback_font = theme.default_font
	ThemeDB.fallback_font_size = theme.default_font_size


## Bundled SIL-OFL fonts (framework/ui/fonts). Variable fonts are pinned to a
## weight with FontVariation. Nunito covers Latin, Cyrillic and Vietnamese;
## every other script the translations use falls back to a bundled
## Noto font, subset by tools/subset_fonts.py (Bold, whole script block; Japanese:
## kana plus the kanji our texts use; Chinese and Korean: the characters our texts use), so web builds draw them without system fonts.
## The phone's own fonts stay in the chain after them for anything else.
const SCRIPT_FONTS := [
	{"file": "res://framework/ui/fonts/NotoSansTamil.ttf", "system": ["Noto Sans Tamil", "Noto Sans Tamil UI", "Tamil Sangam MN", "Tamil MN", "Latha", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansDevanagari.ttf", "system": ["Noto Sans Devanagari", "Noto Sans Devanagari UI", "Kohinoor Devanagari", "Devanagari Sangam MN", "Mangal", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansTelugu.ttf", "system": ["Noto Sans Telugu", "Noto Sans Telugu UI", "Telugu Sangam MN", "Gautami", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansKannada.ttf", "system": ["Noto Sans Kannada", "Noto Sans Kannada UI", "Kannada Sangam MN", "Tunga", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansMalayalam.ttf", "system": ["Noto Sans Malayalam", "Noto Sans Malayalam UI", "Malayalam Sangam MN", "Kartika", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansBengali.ttf", "system": ["Noto Sans Bengali", "Noto Sans Bengali UI", "Bangla Sangam MN", "Vrinda", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansGujarati.ttf", "system": ["Noto Sans Gujarati", "Noto Sans Gujarati UI", "Gujarati Sangam MN", "Shruti", "Nirmala UI"]},
	{"file": "res://framework/ui/fonts/NotoSansArabic.ttf", "system": ["Noto Sans Arabic", "Noto Naskh Arabic", "Geeza Pro", "Segoe UI"]},
	{"file": "res://framework/ui/fonts/NotoSansJP.ttf", "system": ["Noto Sans CJK JP", "Noto Sans JP", "Hiragino Sans", "Yu Gothic", "Meiryo"]},
	{"file": "res://framework/ui/fonts/NotoSansSC.ttf", "system": ["Noto Sans CJK SC", "Noto Sans SC", "PingFang SC", "Microsoft YaHei"]},
	{"file": "res://framework/ui/fonts/NotoSansKR.ttf", "system": ["Noto Sans CJK KR", "Noto Sans KR", "Apple SD Gothic Neo", "Malgun Gothic"]},
]

var _nunito: FontFile
var _fredoka: FontFile
var _zh_first := false


func _load_fonts() -> void:
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["Roboto", "Noto Sans", "Helvetica Neue", "Arial"])
	var chain: Array[Font] = []
	var sys_chain: Array[Font] = [fallback]
	for sf in SCRIPT_FONTS:
		if ResourceLoader.exists(sf.file):
			chain.append(load(sf.file))
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(sf.system)
		sys_chain.append(sys)
	chain.append_array(sys_chain)
	_nunito = load("res://framework/ui/fonts/Nunito.ttf")
	_fredoka = load("res://framework/ui/fonts/Fredoka.ttf")
	ui_font = _weight(_nunito, 700, chain)
	ui_font_heavy = _weight(_nunito, 850, chain)
	# Fredoka has no Cyrillic, Turkish or Vietnamese letters: Nunito covers them.
	var display_chain: Array[Font] = [_weight(_nunito, 800, [] as Array[Font])]
	display_chain.append_array(chain)
	display_font = _weight(_fredoka, 600, display_chain)


## Titles and scores use Fredoka, except in languages it can't draw whole words
## of (Lang.NUNITO_DISPLAY), where they switch to Nunito ExtraBold so a word
## isn't drawn in two faces. Lang.apply() calls this on every screen change.
func use_display_for(locale: String) -> void:
	if display_font == null or _nunito == null:
		return
	_order_fonts(locale)
	var want: FontFile = _nunito if locale in Lang.NUNITO_DISPLAY else _fredoka
	if display_font.base_font != want:
		display_font.base_font = want
		var ts := TextServerManager.get_primary_interface()
		display_font.variation_opentype = {ts.name_to_tag("wght"): 800 if want == _nunito else 600}


## Chinese and Japanese draw some characters differently: Chinese text asks its own font first.
func _order_fonts(locale: String) -> void:
	var zh := locale == "zh"
	if zh == _zh_first:
		return
	_zh_first = zh
	for f: Font in [ui_font, ui_font_heavy, display_font]:
		var list := f.fallbacks
		var jp := -1
		var sc := -1
		for i in list.size():
			if list[i].resource_path.ends_with("NotoSansJP.ttf"):
				jp = i
			elif list[i].resource_path.ends_with("NotoSansSC.ttf"):
				sc = i
		if jp >= 0 and sc >= 0:
			var t := list[jp]
			list[jp] = list[sc]
			list[sc] = t
			f.fallbacks = list


static func _weight(base: FontFile, w: int, fallbacks: Array[Font]) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	var ts := TextServerManager.get_primary_interface()
	f.variation_opentype = {ts.name_to_tag("wght"): w}
	f.fallbacks = fallbacks
	return f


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


## Elevated card: surface, hairline top highlight and a soft shadow.
static func card_style(bg: Color, hc := false) -> StyleBoxFlat:
	var c := _sb(bg, Tokens.RADIUS, Tokens.PAD, Tokens.PAD - 2)
	c.border_color = Color(1, 1, 1, 0.6) if hc else Color(1, 1, 1, 0.08)
	c.set_border_width_all(2 if hc else 0)
	c.border_width_top = 2
	c.shadow_color = Tokens.SHADOW
	c.shadow_size = 12
	c.shadow_offset = Vector2(0, 6)
	return c


func _build_theme() -> Theme:
	var hc: bool = Settings.get_value("high_contrast")
	var t := Theme.new()
	t.default_font = ui_font
	t.default_font_size = Tokens.fs(Tokens.FS_BODY)
	var text_col := Color.WHITE if hc else Tokens.TEXT
	var muted := Color("#e3e7ff") if hc else Tokens.TEXT_MUTED
	t.set_color("font_color", "Label", text_col)
	t.set_font_size("font_size", "Label", Tokens.fs(Tokens.FS_BODY))
	t.set_constant("line_spacing", "Label", 2)
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", text_col)
	t.set_font("font", "Button", display_font)
	# Type ramp: [variation, size, colour, font, shadow?]
	for v in [["Display", Tokens.FS_DISPLAY, text_col, display_font, true],
			["Title", Tokens.FS_TITLE, text_col, display_font, true],
			["Heading", Tokens.FS_HEADING, text_col, display_font, false],
			["Score", Tokens.FS_TITLE, Tokens.ACCENT, display_font, true],
			["Muted", Tokens.FS_SMALL, muted, ui_font, false],
			["Small", Tokens.FS_SMALL, text_col, ui_font_heavy, false],
			["Caption", Tokens.FS_CAPTION, Tokens.TEXT_FAINT if not hc else muted, ui_font_heavy, false]]:
		t.set_type_variation(v[0], "Label")
		t.set_font_size("font_size", v[0], Tokens.fs(v[1]))
		t.set_color("font_color", v[0], v[2])
		t.set_font("font", v[0], v[3])
		if v[4]:
			t.set_color("font_shadow_color", v[0], Color(0.02, 0.02, 0.1, 0.45))
			t.set_constant("shadow_offset_y", v[0], 4)
			t.set_constant("shadow_offset_x", v[0], 0)
			t.set_constant("shadow_outline_size", v[0], 2)
	# Buttons are custom-drawn (ArcadeButton); plain Buttons get flat styles.
	var plain := _sb(Tokens.SURFACE_3, Tokens.RADIUS_SM)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(st, "Button", plain)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for v2 in ["PrimaryButton", "SecondaryButton", "AccentButton", "DangerButton", "IconButton", "CardButton", "GhostButton"]:
		t.set_type_variation(v2, "Button")
	# Panels
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", card_style(Tokens.SURFACE_HC if hc else Tokens.SURFACE, hc))
	t.set_type_variation("Inset", "PanelContainer")
	t.set_stylebox("panel", "Inset", _sb(Color(0, 0, 0, 0.28), Tokens.RADIUS_SM, 18, 12))
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	var pill := _sb(Color(0.02, 0.03, 0.1, 0.55), 999, 18, 8)
	pill.border_color = Color(1, 1, 1, 0.1)
	pill.set_border_width_all(2)
	t.set_type_variation("Pill", "PanelContainer")
	t.set_stylebox("panel", "Pill", pill)
	var sb_scroll := StyleBoxFlat.new()
	sb_scroll.bg_color = Color(1, 1, 1, 0.22)
	sb_scroll.set_corner_radius_all(6)
	sb_scroll.content_margin_left = 3
	sb_scroll.content_margin_right = 3
	for k2 in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k2, "VScrollBar", sb_scroll)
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
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _sb(Color(0.05, 0.06, 0.16, 0.94), 999, 14, 10)
	sb.border_color = Color(item[2], 0.7)
	sb.set_border_width_all(2)
	sb.shadow_color = Tokens.SHADOW
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override("panel", sb)
	var row := UIKit.hbox(12)
	var badge := PanelContainer.new()
	var bsb := _sb(item[2], 999, 8, 8)
	badge.add_theme_stylebox_override("panel", bsb)
	badge.add_child(ArcadeIcon.make(item[1], 28, Tokens.on_color(item[2])))
	row.add_child(badge)
	var l := UIKit.label(item[0])
	l.add_theme_font_override("font", ui_font_heavy)
	l.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_SMALL + 1))
	row.add_child(l)
	row.add_child(UIKit.spacer(4))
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
