extends Node
## Screen navigation, modal stack, transitions and Android back handling.
##
## goto(path, params) swaps the current screen (a .tscn or a .gd script whose
## class extends Control/Node). Params are readable as Router.params in the
## new screen's _ready(). The back button / Escape key runs, in order:
##   1. the top modal's handle_back()
##   2. the current screen's handle_back() (if it returns true, stop)
##   3. pop the history stack
##   4. at the root, ask to quit

signal screen_changed(path: String)

const SPLASH := "res://framework/ui/screens/splash_screen.gd"
const MAIN_MENU := "res://framework/ui/screens/main_menu.gd"

var params: Dictionary = {}
var current_path := ""
var _history: Array = []
var _modal_layer: CanvasLayer
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _busy := false
var _last_back_ms := -10000
const BACK_DEBOUNCE_MS := 250


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 50
	add_child(_modal_layer)
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 90
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Tokens.BG_BOTTOM
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	_fade_layer.add_child(_fade)


# --- Screens ---------------------------------------------------------------

func goto(path: String, p: Dictionary = {}) -> void:
	if current_path != "":
		_history.append({"path": current_path, "params": params})
	_switch(path, p)


func replace(path: String, p: Dictionary = {}) -> void:
	_switch(path, p)


func reset_to(path: String, p: Dictionary = {}) -> void:
	_history.clear()
	_switch(path, p)


func can_go_back() -> bool:
	return not _history.is_empty()


func back() -> void:
	# Android can deliver one back press twice (go-back notification + key
	# event); without this the second one instantly undoes the first (pause -> resume).
	var now := Time.get_ticks_msec()
	if now - _last_back_ms < BACK_DEBOUNCE_MS:
		print_verbose("[Router] duplicate back ignored")
		return
	_last_back_ms = now
	if _busy:
		return
	var top := top_modal()
	if top:
		top.handle_back()
		return
	var scr := get_tree().current_scene
	if scr and scr.has_method("handle_back") and scr.handle_back():
		return
	if _history.is_empty():
		if OS.has_feature("web"):
			return   # a browser tab can't quit; the root screen just stays put
		UI.confirm("Leave the arcade?", "Your progress is saved.", "Quit", func(): get_tree().quit())
		return
	Audio.play("back")
	var prev: Dictionary = _history.pop_back()
	_switch(prev.path, prev.params)


## Leaves the current screen for the previous one, skipping back handlers
## (used by in-game "Quit to menu").
func pop() -> void:
	if _history.is_empty():
		reset_to(MAIN_MENU)
		return
	var prev: Dictionary = _history.pop_back()
	_switch(prev.path, prev.params)


func _switch(path: String, p: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	close_all_modals()
	var dur := 0.06 if Settings.reduced_motion else 0.16
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, dur)
	await t.finished
	get_tree().paused = false
	Engine.time_scale = 1.0
	Monetization.gameplay_active = false
	var old := get_tree().current_scene
	params = p
	current_path = path
	Lang.apply(p)     # translated games get their language before the screen builds
	var node := _instantiate(path)
	if old:
		old.queue_free()
	get_tree().root.add_child(node)
	get_tree().current_scene = node
	screen_changed.emit(path)
	Analytics.track("screen", {"path": path.get_file().get_basename()})
	t = create_tween()
	t.tween_property(_fade, "modulate:a", 0.0, dur)
	_busy = false


func _instantiate(path: String) -> Node:
	var res = load(path)
	if res is PackedScene:
		return res.instantiate()
	return res.new()


# --- Modals ----------------------------------------------------------------

func push_modal(m: Control) -> void:
	_modal_layer.add_child(m)


func top_modal() -> Control:
	for i in range(_modal_layer.get_child_count() - 1, -1, -1):
		var c := _modal_layer.get_child(i)
		if not c.is_queued_for_deletion() and not c.get("_closing"):
			return c
	return null


func has_modal() -> bool:
	return top_modal() != null


func close_all_modals() -> void:
	for c in _modal_layer.get_children():
		c.queue_free()


# --- Platform --------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


## Safe-area insets (notches, rounded corners) in viewport units: Vector4(left, top, right, bottom).
func safe_margins() -> Vector4:
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var vp := get_viewport().get_visible_rect().size
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0:
		return Vector4.ZERO
	var k := vp.x / float(win.x)
	var origin := DisplayServer.window_get_position()
	var left := maxf(0, safe.position.x - origin.x) * k
	var top := maxf(0, safe.position.y - origin.y) * k
	var right := maxf(0, (origin.x + win.x) - safe.end.x) * k
	var bottom := maxf(0, (origin.y + win.y) - safe.end.y) * k
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	return Vector4(left, top, right, bottom)


func set_orientation(orientation: String) -> void:
	if not OS.has_feature("mobile"):
		return
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE if orientation == "landscape" else DisplayServer.SCREEN_PORTRAIT)
