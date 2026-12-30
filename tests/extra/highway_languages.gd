extends RefCounted
## Retro Highway languages: Tamil, Hindi, Spanish, Portuguese (Brazil),
## Indonesian and French .po files (machine-written, see README), the picker on
## the Highway hub, device-locale default, English everywhere else, and fonts
## that can draw Tamil and Devanagari.

const ID := "retro_highway"
const HUB := "res://framework/ui/screens/game_hub.gd"
const Career := preload("res://games/retro_highway/highway_career.gd")
const HG := preload("res://games/retro_highway/highway_game.gd")
const LANGS := ["ta", "hi", "es", "pt_BR", "id", "fr"]


func run(t) -> void:
	t.section("Retro Highway: languages")
	_locales(t)
	_catalog(t)
	_fonts(t)
	await _screens(t)
	Settings.set_value("language", "en")


func _locales(t) -> void:
	var cases := {"ta_IN": "ta", "hi_IN": "hi", "es_MX": "es", "es": "es", "pt_PT": "pt_BR", "pt-BR": "pt_BR",
		"in_ID": "id", "id": "id", "fr_CA": "fr", "en_US": "en", "de_DE": "en", "": "en"}
	var ok := true
	for k in cases:
		ok = ok and Lang.match_locale(k) == cases[k]
	t.check(ok, "device locales map to the supported languages (anything else is English)")
	t.check(Lang.available().size() == 7 and LANGS.all(func(l): return l in Lang.available()), "all six translations load (%s)" % str(Lang.available()))
	Settings.set_value("language", "auto")
	t.check(Lang.chosen() == "auto" and Lang.current() == Lang.match_locale(OS.get_locale()), "by default the language follows the device (%s -> %s)" % [OS.get_locale(), Lang.current()])
	t.check(Settings.DEFAULTS.language == "auto", "the setting defaults to Auto")
	Settings.set_value("language", "en")


## Every Highway text a player reads has a translation in every language, and
## translations keep the format markers (%d, %s...) of the English text.
func _catalog(t) -> void:
	var g := Games.get_game(ID)
	var need: Array = [g.tagline, g.controls, g.daily.title]
	for m in g.modes:
		need.append(m.title)
		if m.has("desc"):
			need.append(m.desc)
	for it in g.instructions:
		need.append_array([it.title, it.text])
	for m in g.missions:
		need.append(m.desc)
	for a in g.achievements:
		need.append_array([a.title, a.desc])
	for u in g.upgrades:
		need.append_array([u.name, u.desc])
	for slot in g.skin_slots:
		need.append(slot.title)
		if slot.slot != "vehicle":      # vehicle names are product names
			for it in slot.items:
				need.append(it.name)
	for m in Career.MISSIONS:
		need.append_array([m.title, m.desc])
	for e in HG.ENVS:
		need.append(e.name)
	for k in Career.MODE_NAMES:
		need.append(Career.MODE_NAMES[k])
	var re := RegEx.create_from_string("%[-0-9.]*[dsf]")
	for code in LANGS:
		var tr_res := _translation(code)
		var missing: Array = []
		for s in need:
			if tr_res == null or str(tr_res.get_message(s)) == "":
				missing.append(s)
		t.check(missing.is_empty(), "%s: every Highway text is translated (%d checked) %s" % [code, need.size(), str(missing.slice(0, 3))])
		var bad: Array = []
		if tr_res:
			for id in tr_res.get_message_list():
				var a: Array = re.search_all(str(id)).map(func(m): return m.get_string())
				var b: Array = re.search_all(str(tr_res.get_message(id))).map(func(m): return m.get_string())
				if a != b:
					bad.append(id)
		t.check(tr_res != null and bad.is_empty(), "%s: translations keep the format markers %s" % [code, str(bad.slice(0, 3))])


func _translation(code: String) -> Translation:
	var r = load("res://i18n/%s.po" % code)
	return r as Translation


func _fonts(t) -> void:
	for spec in [["Tamil", "தமிழ்"], ["Devanagari", "हिन्दी"]]:
		var who := ""
		for f in UI.ui_font.fallbacks:
			var all := true
			for ch in str(spec[1]):
				all = all and f.has_char(ch.unicode_at(0))
			if all:
				who = f.get_font_name() if f.get_font_name() != "" else str(f)
				break
		t.check(who != "", "the UI font falls back to a font that draws %s (%s)" % [spec[0], who])


func _screens(t) -> void:
	Settings.set_value("language", "ta")
	var hub = await t.goto_and_wait(HUB, {"game_id": ID})
	t.check(TranslationServer.get_locale() == "ta" and hub.tr("Endless") == "முடிவற்றது", "the Highway hub opens in the chosen language")
	var b = t.find(hub, "LanguageButton")
	t.check(b != null and _btn_text(b) == "தமிழ்", "the hub shows a language picker with the current language")
	var tag = _label_with(hub, Games.get_game(ID).tagline)
	t.check(tag != null and tag.get_text() != "" and hub.tr(tag.text) != tag.text, "hub labels translate themselves")
	# Formatted text goes through tr().
	var cs = await t.goto_and_wait("res://games/retro_highway/highway_career_screen.gd", {"game_id": ID})
	var cnt = t.find(cs, "CareerCount")
	t.check(cnt != null and "பணிகள்" in cnt.text, "the career screen's counts are translated: %s" % (cnt.text if cnt else "?"))
	# Other games stay English.
	await t.goto_and_wait(HUB, {"game_id": "circus_jump"})
	t.check(TranslationServer.get_locale() == "en", "other games stay in English")
	# A run, and its game-over lines.
	var g = await t.start_game(ID, "endless")
	t.check(TranslationServer.get_locale() == "ta", "a Highway run plays in the chosen language")
	var lines: Array = g._result_lines()
	t.check(str(lines[0][0]) == "தூரம்", "result lines are translated (%s)" % str(lines[0][0]))
	await t.leave_game()
	# The picker cycles and the hub rebuilds in the new language.
	hub = await t.goto_and_wait(HUB, {"game_id": ID})
	t.press(t.find(hub, "LanguageButton"))
	await t.until(func(): return Router.current_path == HUB and not Router._busy and Lang.chosen() == "hi", 3.0)
	await t.wait(0.4)
	t.check(Lang.chosen() == "hi" and TranslationServer.get_locale() == "hi", "the picker moves to the next language (Hindi)")
	var b2 = t.find(t.scene(), "LanguageButton")
	t.check(b2 != null and _btn_text(b2) == "हिन्दी", "the hub rebuilds in the new language")
	for code in ["es", "pt_BR", "id", "fr", "auto"]:
		Settings.set_value("language", code)
		hub = await t.goto_and_wait(HUB, {"game_id": ID})
		var exp: String = Lang.match_locale(OS.get_locale()) if code == "auto" else code
		t.check(TranslationServer.get_locale() == exp and (exp == "en" or hub.tr("Endless") != "Endless"), "%s: the hub switches language" % code)
	await t.shot("highway_language_hub")
	Settings.set_value("language", "en")
	await t.goto_and_wait("res://framework/ui/screens/main_menu.gd")


func _label_with(root: Node, text: String) -> Label:
	for n in root.find_children("*", "Label", true, false):
		if n.text == text:
			return n
	return null


## UIKit buttons draw their text with a child Label.
func _btn_text(b: Node) -> String:
	var ls := b.find_children("*", "Label", true, false)
	return str(ls[0].text) if not ls.is_empty() else ""
