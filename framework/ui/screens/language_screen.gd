extends Screen
## Language list of the whole app: Auto (device language) and Lang.STUDIO, each
## name in its own script. A pick is saved in Settings "language" and goes back.


func _build() -> void:
	add_header("Language", true, false)
	var grid := GridContainer.new()
	grid.name = "LanguageList"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	var cur := Lang.chosen()
	for code in ["auto"] + Lang.STUDIO:
		var on: bool = code == cur
		var b := UIKit.button(Lang.label_of(code), "PrimaryButton" if on else "Button", "check" if on else "", pick.bind(code), Tokens.BUTTON_H_SM)
		b.name = "Lang_" + code
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if code in Lang.NUNITO_DISPLAY:
			for l in b.find_children("*", "Label", true, false):
				l.add_theme_font_override("font", UI.ui_font_heavy)
		grid.add_child(b)
	body.add_child(grid)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(body.get_children(), 0.03)


func pick(code: String) -> void:
	Settings.set_value("language", code)
	Router.pop()
