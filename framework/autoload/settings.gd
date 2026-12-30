extends Node
## Player preferences: audio, haptics and accessibility.
## Values persist in SaveManager section "settings". Listen to `changed`
## (key, value) to react live.

signal changed(key: String, value)

const DEFAULTS := {
	"music_volume": 0.6,
	"sfx_volume": 0.8,
	"music_on": true,
	"sfx_on": true,
	"vibration": true,
	"reduced_motion": false,   # no screen shake, fewer particles, short transitions
	"high_contrast": false,    # stronger panel/text contrast
	"colorblind": false,       # games switch to a deuteranopia-safe palette
	"text_scale": 1.0,         # 1.0 / 1.15 / 1.3
	"game_speed": 1.0,         # assist: 1.0 / 0.85 / 0.7 applied during gameplay
	"onscreen_controls": true, # show d-pads / buttons where a game supports them
	"left_handed": false,      # mirror on-screen controls
	"tilt_controls": false,    # optional tilt steering where a game supports it
	"language": "auto",        # "auto" = device locale, or a Lang.CODES code (translated games only)
	"circus_one_touch": false, # Circus Jump: play every act with a single tap (hub switch)
}

var _s: Dictionary


func _ready() -> void:
	_s = SaveManager.section("settings")
	SaveManager.reset_done.connect(func(): _s = SaveManager.section("settings"))


func get_value(key: String):
	if _s.has(key):
		var v = _s[key]
		if typeof(DEFAULTS.get(key)) == TYPE_BOOL:
			return bool(v)
		if typeof(DEFAULTS.get(key)) == TYPE_FLOAT:
			return float(v)
		return v
	return DEFAULTS.get(key)


func set_value(key: String, value) -> void:
	if get_value(key) == value:
		return
	_s[key] = value
	SaveManager.mark_dirty()
	changed.emit(key, value)


func toggle(key: String) -> bool:
	var v := not bool(get_value(key))
	set_value(key, v)
	return v


func reset_to_defaults() -> void:
	for k in DEFAULTS:
		set_value(k, DEFAULTS[k])


# Convenience accessors used across the framework.
var reduced_motion: bool:
	get: return get_value("reduced_motion")
var text_scale: float:
	get: return get_value("text_scale")
var colorblind: bool:
	get: return get_value("colorblind")
