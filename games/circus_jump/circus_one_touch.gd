extends RefCounted
## Circus Jump one-touch mode: the hub switch (descriptor "hub_extras").
## The setting lives in Settings "circus_one_touch" (default off); the game
## reads it at the start of a run (see circus_game.gd _on_touch_one).

const KEY := "circus_one_touch"


static func enabled() -> bool:
	return bool(Settings.get_value(KEY))


static func build(_game: GameDescriptor, _th: Dictionary) -> Array:
	var row := UIKit.toggle_row("One-touch controls", KEY, "up",
		"Play every act with one tap anywhere. Balance and ducking are automatic.")
	row.name = "OneTouchRow"
	return [row]
