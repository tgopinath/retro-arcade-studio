extends RefCounted
## Retro Highway language picker (descriptor "hub_extras"). The hub shows the
## current language; the button opens the language screen (highway_language_screen.gd),
## which lists Auto (device language) and all 19 languages, each written in its
## own script. The pick is saved in Settings "language". See Lang.

const SCREEN := "res://games/retro_highway/highway_language_screen.gd"


## The choices in picker order: "auto", then every language with a file.
static func choices() -> Array:
	return ["auto"] + Lang.available()


static func button_text(choice: String) -> String:
	if choice == "auto":
		return TranslationServer.translate("Auto: %s") % Lang.NAMES[Lang.match_locale(OS.get_locale())]
	return str(Lang.NAMES.get(choice, choice))


## Moves the setting to the next choice and returns it (keyboard/gamepad shortcut, tests).
static func cycle() -> String:
	var all := choices()
	var nxt: String = all[(all.find(Lang.chosen()) + 1) % all.size()]
	Settings.set_value("language", nxt)
	return nxt


## Names Fredoka can't draw whole (Русский, Türkçe, Tiếng Việt) use Nunito so a word isn't in two faces.
static func name_font(b: Button, choice: String) -> void:
	if choice in Lang.NUNITO_DISPLAY:
		for l in b.find_children("*", "Label", true, false):
			l.add_theme_font_override("font", UI.ui_font_heavy)


static func build(game: GameDescriptor, _th: Dictionary) -> Array:
	var box := UIKit.vbox(6)
	box.name = "LanguageRow"
	box.add_child(UIKit.caption("Language"))
	var b := UIKit.button(button_text(Lang.chosen()), "Button", "info", Callable(), Tokens.BUTTON_H_SM)
	b.name = "LanguageButton"
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # language names stay in their own script
	name_font(b, Lang.chosen())
	b.pressed.connect(func(): Router.goto(SCREEN, {"game_id": game.id}))
	box.add_child(b)
	return [box]
