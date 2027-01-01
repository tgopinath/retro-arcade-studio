extends RefCounted
## Retro Highway languages: 18 machine-written .po files (see README) for
## Tamil, Hindi, Spanish, Portuguese (Brazil), Indonesian, French, Telugu,
## Kannada, Malayalam, Bengali, Marathi, Gujarati, Arabic, German, Japanese,
## Russian, Turkish and Vietnamese: no missing or empty keys in any of them, the
## picker screen, device-locale default, English everywhere else, bundled fonts
## that draw every script (no system fonts needed on the web), Arabic mirrored.

const ID := "retro_highway"
const HUB := "res://framework/ui/screens/game_hub.gd"
const Career := preload("res://games/retro_highway/highway_career.gd")
const HG := preload("res://games/retro_highway/highway_game.gd")
const LANG_SCREEN := "res://games/retro_highway/highway_language_screen.gd"
const LANGS := ["ta", "hi", "es", "pt_BR", "id", "fr", "te", "kn", "ml", "bn", "mr", "gu", "ar", "de", "ja", "ru", "tr", "vi"]


func run(t) -> void:
	t.section("Retro Highway: languages")
	_locales(t)
	_catalog(t)
	_fonts(t)
	await _screens(t)
	Settings.set_value("language", "en")


func _locales(t) -> void:
	var cases := {"ta_IN": "ta", "hi_IN": "hi", "es_MX": "es", "es": "es", "pt_PT": "pt_BR", "pt-BR": "pt_BR",
		"in_ID": "id", "id": "id", "fr_CA": "fr", "en_US": "en", "": "en", "te_IN": "te", "kn_IN": "kn",
		"ml_IN": "ml", "bn_BD": "bn", "mr_IN": "mr", "gu_IN": "gu", "ar_EG": "ar", "de_DE": "de", "ja_JP": "ja",
		"ru_RU": "ru", "tr_TR": "tr", "vi_VN": "vi", "ko_KR": "ko", "zh_CN": "zh", "it_IT": "en"}
	var ok := true
	for k in cases:
		ok = ok and Lang.match_locale(k) == cases[k]
	t.check(ok, "device locales map to the supported languages (anything else is English)")
	t.check(Lang.available().size() == 21 and LANGS.all(func(l): return l in Lang.available()), "all translations load, 21 languages with English (%s)" % str(Lang.available()))
	t.check(Lang.CODES.all(func(c): return Lang.NAMES.has(c)), "every language has its own name for the picker")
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
	# No missing keys: every language has every message any language has, none empty.
	var all_ids := {}
	for code in LANGS:
		var tr0 := _translation(code)
		if tr0:
			for id in tr0.get_message_list():
				all_ids[id] = true
	t.check(all_ids.size() >= 254, "the catalogue has %d messages" % all_ids.size())
	for code in LANGS:
		var tr1 := _translation(code)
		var gaps: Array = []
		for id in all_ids:
			if tr1 == null or str(tr1.get_message(id)).strip_edges() == "":
				gaps.append(id)
		t.check(gaps.is_empty(), "%s: no missing or empty keys (%d) %s" % [code, all_ids.size(), str(gaps.slice(0, 3))])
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


## Every character of every translation is drawn by a bundled font (Nunito or a
## Noto file in framework/ui/fonts), never only by a system font: the web build
## has no system fonts. Also: the display face switches to Nunito where Fredoka
## lacks letters, and the bundled fonts stay small.
func _fonts(t) -> void:
	var bundled: Array[Font] = [UI._nunito]
	for f in UI.ui_font.fallbacks:
		if f is FontFile:
			bundled.append(f)
	t.check(bundled.size() == UI.SCRIPT_FONTS.size() + 1, "%d script fonts are bundled" % (bundled.size() - 1))
	for code in LANGS:
		var tr_res := _translation(code)
		var miss := {}
		for id in tr_res.get_message_list():
			for ch in str(tr_res.get_message(id)):
				var cp := ch.unicode_at(0)
				if cp < 0x20 or cp in [0x200C, 0x200D]:
					continue
				if not bundled.any(func(f): return f.has_char(cp)):
					miss[ch] = true
		t.check(miss.is_empty(), "%s: every character has a bundled font %s" % [code, str(miss.keys().slice(0, 8))])
	var name_miss := {}
	for c in Lang.NAMES:
		for ch in str(Lang.NAMES[c]):
			if not bundled.any(func(f): return f.has_char(ch.unicode_at(0))):
				name_miss[ch] = true
	t.check(name_miss.is_empty(), "every language name in the picker has a bundled font %s" % str(name_miss.keys()))
	for spec in [["Tamil", "தமிழ்"], ["Devanagari", "हिन्दी मराठी"], ["Telugu", "తెలుగు"], ["Kannada", "ಕನ್ನಡ"], ["Malayalam", "മലയാളം"],
			["Bengali", "বাংলা"], ["Gujarati", "ગુજરાતી"], ["Arabic", "العربية"], ["Japanese", "日本語のスコア"]]:
		var who := ""
		for f in UI.ui_font.fallbacks:
			if not f is FontFile:
				continue
			var all := true
			for ch in str(spec[1]).replace(" ", ""):
				all = all and f.has_char(ch.unicode_at(0))
			if all:
				who = f.resource_path.get_file()
				break
		t.check(who != "", "the UI font falls back to a bundled font that draws %s (%s)" % [spec[0], who])
	var total := 0
	for sf in UI.SCRIPT_FONTS:
		total += FileAccess.get_file_as_bytes(sf.file).size() if FileAccess.file_exists(sf.file) else 0
	t.check(total > 0 and total < 1_500_000, "the bundled script fonts add %d KB (under 1.5 MB)" % (total / 1024))
	UI.use_display_for("ru")
	var ru_ok: bool = UI.display_font.base_font == UI._nunito
	UI.use_display_for("ta")
	t.check(ru_ok and UI.display_font.base_font == UI._fredoka, "titles use Nunito for Russian/Turkish/Vietnamese and Fredoka otherwise")
	UI.use_display_for(TranslationServer.get_locale())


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
	# The app's languages work in every game; Highway-only languages leave the others English.
	var other = await t.goto_and_wait(HUB, {"game_id": "circus_jump"})
	t.check(TranslationServer.get_locale() == "ta" and other.tr("Settings") != "Settings", "other games are translated too")
	Settings.set_value("language", "ml")
	await t.goto_and_wait(HUB, {"game_id": "circus_jump"})
	t.check(TranslationServer.get_locale() == "en", "a language only Highway has leaves other games in English")
	Settings.set_value("language", "ar")
	other = await t.goto_and_wait(HUB, {"game_id": "circus_jump"})
	t.check(TranslationServer.get_locale() == "ar" and not other.is_layout_rtl(), "Arabic keeps the layout of other games")
	Settings.set_value("language", "ta")
	# A run, and its game-over lines.
	var g = await t.start_game(ID, "endless")
	t.check(TranslationServer.get_locale() == "ta", "a Highway run plays in the chosen language")
	var lines: Array = g._result_lines()
	t.check(str(lines[0][0]) == "தூரம்", "result lines are translated (%s)" % str(lines[0][0]))
	await t.leave_game()
	# The button opens the language screen; a pick goes back and the hub rebuilds in it.
	hub = await t.goto_and_wait(HUB, {"game_id": ID})
	t.press(t.find(hub, "LanguageButton"))
	await t.until(func(): return Router.current_path == LANG_SCREEN and not Router._busy, 3.0)
	await t.wait(0.3)
	var ls = t.scene()
	t.check(Router.current_path == LANG_SCREEN and t.find(ls, "Lang_auto") != null and LANGS.all(func(c): return t.find(ls, "Lang_" + c) != null),
		"the language screen lists Auto and all 19 languages")
	t.check(_btn_text(t.find(ls, "Lang_ml")) == "മലയാളം" and _btn_text(t.find(ls, "Lang_ja")) == "日本語", "language names are written in their own script")
	t.check(t.find(ls, "LanguageNote") != null and ls.tr(t.find(ls, "LanguageNote").text) != t.find(ls, "LanguageNote").text, "the machine-translation note is shown in the current language")
	t.check_buttons_wired(ls, "language screen")
	t.press(t.find(ls, "Lang_ml"))
	await t.until(func(): return Router.current_path == HUB and not Router._busy and Lang.chosen() == "ml", 3.0)
	await t.wait(0.4)
	t.check(Lang.chosen() == "ml" and TranslationServer.get_locale() == "ml", "picking Malayalam saves it and returns to the hub")
	var b2 = t.find(t.scene(), "LanguageButton")
	t.check(b2 != null and _btn_text(b2) == "മലയാളം" and t.scene().tr("Endless") == "അനന്തം", "the hub rebuilds in the new language")
	await t.shot("highway_hub_ml")
	# Arabic: right to left.
	Settings.set_value("language", "ar")
	hub = await t.goto_and_wait(HUB, {"game_id": ID})
	t.check(Lang.is_rtl() and hub.is_layout_rtl(), "Arabic mirrors the hub layout (right to left)")
	await t.shot("highway_hub_ar")
	Settings.set_value("language", "ja")
	hub = await t.goto_and_wait(HUB, {"game_id": ID})
	t.check(not Lang.is_rtl() and not hub.is_layout_rtl() and hub.tr("Endless") == "エンドレス", "Japanese is left to right")
	await t.shot("highway_hub_ja")
	for code in LANGS + ["auto"]:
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
