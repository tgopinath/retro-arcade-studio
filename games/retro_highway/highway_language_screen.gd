extends Screen
## Retro Highway language screen: Auto (device language) and the 19 languages,
## each name in its own script, two columns on wide screens. Picking one saves
## Settings "language" and goes back to the hub, which rebuilds in that language.
## Params: {game_id}.

const Picker := preload("res://games/retro_highway/highway_language.gd")
const GAME := "retro_highway"

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Language")
	var note := UIKit.label("Translations were machine-written and still need review by native speakers.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	note.name = "LanguageNote"
	body.add_child(note)
	var grid := GridContainer.new()
	grid.name = "LanguageList"
	grid.columns = 2 if size.x >= 700 else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	var cur := Lang.chosen()
	for code in Picker.choices():
		var on: bool = code == cur
		var b := UIKit.button(Picker.button_text(code), "PrimaryButton" if on else "Button", "check" if on else "", pick.bind(code), Tokens.BUTTON_H_SM, game.color if on else Color(0, 0, 0, 0))
		b.name = "Lang_" + code
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # each name stays in its own script
		Picker.name_font(b, code)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	body.add_child(grid)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(body.get_children(), 0.03)


func pick(code: String) -> void:
	Settings.set_value("language", code)
	Router.pop()
