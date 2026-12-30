extends RefCounted
## Retro Highway language picker (descriptor "hub_extras"). One button cycles
## Auto (device language) -> English -> தமிழ் -> हिन्दी -> Español ->
## Português (Brasil) -> Bahasa Indonesia -> Français. The pick is saved in
## Settings "language" and the hub rebuilds in the new language. See Lang.


## The choices in picker order: "auto", then every language with a file.
static func choices() -> Array:
	return ["auto"] + Lang.available()


static func button_text(choice: String) -> String:
	if choice == "auto":
		return TranslationServer.translate("Auto: %s") % Lang.NAMES[Lang.match_locale(OS.get_locale())]
	return str(Lang.NAMES.get(choice, choice))


## Moves the setting to the next choice and returns it.
static func cycle() -> String:
	var all := choices()
	var nxt: String = all[(all.find(Lang.chosen()) + 1) % all.size()]
	Settings.set_value("language", nxt)
	return nxt


static func build(game: GameDescriptor, _th: Dictionary) -> Array:
	var box := UIKit.vbox(6)
	box.name = "LanguageRow"
	box.add_child(UIKit.caption("Language"))
	var b := UIKit.button(button_text(Lang.chosen()), "Button", "info", Callable(), Tokens.BUTTON_H_SM)
	b.name = "LanguageButton"
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # language names stay in their own script
	b.pressed.connect(func():
		cycle()
		Router.replace(Router.current_path, {"game_id": game.id}))
	box.add_child(b)
	return [box]
