extends RefCounted
## Snake steering scheme (Swipe / D-pad / Joystick), picked on the Snake hub
## and saved in SaveManager section "snake_evolution"["controls"]. With no
## saved pick it follows Settings "onscreen_controls" (d-pad on, swipe off),
## exactly as before. Swipes work in every scheme. 2 players mode keeps its
## own scheme (a swipe half or d-pad per player).
##
## Also the hub hook (descriptor "hub_extras"): build() adds the selector row.

const SCHEMES := ["swipe", "dpad", "joystick"]
const NAMES := {"swipe": "Swipe", "dpad": "D-pad", "joystick": "Joystick"}
const ICONS := {"swipe": "right", "dpad": "grid", "joystick": "play"}
const DEAD_ZONE := 0.35
const SECTION := "snake_evolution"


static func scheme() -> String:
	var s := str(SaveManager.section(SECTION).get("controls", ""))
	if s in SCHEMES:
		return s
	return "dpad" if bool(Settings.get_value("onscreen_controls")) else "swipe"


static func set_scheme(s: String) -> bool:
	if not s in SCHEMES:
		return false
	SaveManager.section(SECTION)["controls"] = s
	SaveManager.mark_dirty()
	return true


static func clear_scheme() -> void:
	SaveManager.section(SECTION).erase("controls")
	SaveManager.mark_dirty()


## Maps an analogue stick vector to the nearest of the 4 grid directions.
## Returns Vector2i.ZERO inside the dead zone, and also for the direction
## straight back into the snake (`heading` reversed), so a flick can never
## reverse it instantly.
static func stick_dir(v: Vector2, heading: Vector2i, dead := DEAD_ZONE) -> Vector2i:
	if v.length() < dead:
		return Vector2i.ZERO
	var d := Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))
	if d == -heading:
		return Vector2i.ZERO
	return d


## Hub row: Swipe | D-pad | Joystick.
static func build(_game: GameDescriptor, th: Dictionary) -> Array:
	var box := UIKit.vbox(6)
	box.name = "ControlsRow"
	box.add_child(UIKit.caption("Controls"))
	var row := UIKit.hbox(10)
	var btns: Array = []
	for s in SCHEMES:
		var b := UIKit.button(NAMES[s], "Button", ICONS[s], Callable(), Tokens.BUTTON_H_SM)
		b.name = "Controls_" + s
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("scheme", s)
		btns.append(b)
		row.add_child(b)
	var paint := func(sel: String):
		for b in btns:
			(b as ArcadeButton).face = Color(th.primary) if b.get_meta("scheme") == sel else Tokens.SURFACE_3
	for b in btns:
		b.pressed.connect(func():
			set_scheme(str(b.get_meta("scheme")))
			paint.call(str(b.get_meta("scheme"))))
	paint.call(scheme())
	box.add_child(row)
	return [box]
