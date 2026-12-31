extends RefCounted
## Retro Highway in every language: walks every Highway screen (hub, career,
## language picker, garage/skins, awards, high scores, upgrades, leaderboards,
## how to play, the run's HUD, pause, restart confirm, game over) in all 19
## languages and fails on
##   * a visible text that is still English (compared with the same screen in
##     English; proper nouns, numbers and deliberately identical translations
##     such as French "Missions" are allowed), and
##   * a Label whose text doesn't fit: wider than its rect without wrapping,
##     wrapped lines that are hidden, or a label that spills out of the card /
##     button it sits on (the old mode cards pushed titles above the card top).
## Text checks run at a 360 px phone; fit checks also at two tablet sizes (menu
## screens; the run's HUD and modals at the phone size).
## `-- --langs=ml,ta` limits the languages while working on one.

const ID := "retro_highway"
const HUB := "res://framework/ui/screens/game_hub.gd"
const CAREER := "res://games/retro_highway/highway_career_screen.gd"
const LANG_SCREEN := "res://games/retro_highway/highway_language_screen.gd"
const SKINS := "res://framework/ui/screens/skins_screen.gd"
const AWARDS := "res://framework/ui/screens/achievements_screen.gd"
const SCORES := "res://framework/ui/screens/high_scores_screen.gd"
const UPGRADES := "res://framework/ui/screens/upgrades_screen.gd"
const LANGS := ["ta", "hi", "es", "pt_BR", "id", "fr", "te", "kn", "ml", "bn", "mr", "gu", "ar", "de", "ja", "ru", "tr", "vi"]
## 360 x 780 phone (720 px viewport), portrait tablet (960 px), landscape tablet (two columns).
const SIZES := [Vector2i(360, 780), Vector2i(768, 1024), Vector2i(1024, 768)]

var t
var _english := {}        # screen key -> {displayed text: true} in English
var _nouns := {}          # proper nouns that stay as they are
var _same := {}           # locale -> {UPPER msgid: true} where the translation equals the English


func run(runner) -> void:
	t = runner
	t.section("Retro Highway: every screen in every language (text + fit)")
	var win_size: Vector2i = t.get_window().size
	var rm = Settings.get_value("reduced_motion")
	Settings.set_value("reduced_motion", true)   # no entrance slides while measuring
	SaveManager.section("tutorials")[ID] = true
	_prepare()
	var langs: Array = LANGS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--langs="):
			langs = Array(a.trim_prefix("--langs=").split(","))
	# English first: the reference texts (and English must fit too).
	t.get_window().size = SIZES[0]
	await t.wait(0.3)
	await _walk("en", SIZES[0], true)
	for code in langs:
		await _walk(code, SIZES[0], false)
	for sz in SIZES.slice(1):
		t.get_window().size = sz
		await t.wait(0.3)
		for code in ["en"] + langs:
			await _walk(code, sz, false, true)
	Settings.set_value("language", "en")
	Settings.set_value("reduced_motion", rm)
	t.get_window().size = win_size
	await t.wait(0.3)
	await t.goto_and_wait("res://framework/ui/screens/main_menu.gd")


func _prepare() -> void:
	var g := Games.get_game(ID)
	_nouns[g.title] = true
	for slot in g.skin_slots:
		if slot.slot == "vehicle":
			for it in slot.items:
				_nouns[str(it.name)] = true
	for c in Lang.NAMES:
		_nouns[str(Lang.NAMES[c])] = true
		_nouns["Auto: " + str(Lang.NAMES[c])] = true
	for code in LANGS:
		var s := {}
		var tr_res := load("res://i18n/%s.po" % code) as Translation
		for id in tr_res.get_message_list():
			if str(tr_res.get_message(id)).to_upper() == str(id).to_upper():
				s[str(id).to_upper()] = true
		_same[code] = s


## Opens every Highway screen in one language and checks it.
func _walk(code: String, sz: Vector2i, reference: bool, fit_only := false) -> void:
	Settings.set_value("language", code)
	var where := "%s %dx%d" % [code, sz.x, sz.y]
	var screens := [["hub", HUB], ["career", CAREER], ["language", LANG_SCREEN], ["skins", SKINS],
		["awards", AWARDS], ["scores", SCORES], ["upgrades", UPGRADES]]
	if GlobalBoards.has_boards(ID):
		screens.append(["leaderboards", LeaderboardScreen.PATH])
	for s in screens:
		var root = await t.goto_and_wait(s[1], {"game_id": ID})
		await _settle()
		_inspect(root, s[0], code, where, reference, fit_only)
	# How to play (from the hub).
	var hub = await t.goto_and_wait(HUB, {"game_id": ID})
	t.press(t.find(hub, "Hub_Howtoplay"))
	await t.until(func(): return Router.top_modal() is TutorialModal, 2.0)
	await _settle()
	_inspect(Router.top_modal(), "how_to", code, where, reference, fit_only)
	if Router.top_modal():
		Router.top_modal().close()
	await t.wait(0.3)
	if sz != SIZES[0]:
		return     # the run's HUD and modals are checked at the phone size (modals keep a capped width)
	# A run: HUD, pause, restart confirm, game over.
	var g = await t.start_game(ID, "endless")
	await t.wait(0.6)
	_inspect(g.hud.root, "hud", code, where, reference, fit_only)
	g.pause_game()
	await t.until(func(): return Router.top_modal() is PauseModal, 2.0)
	await _settle()
	_inspect(Router.top_modal(), "pause", code, where, reference, fit_only)
	t.press(t.find(Router.top_modal(), "Restart"))
	await t.wait(0.4)
	await _settle()
	_inspect(Router.top_modal(), "confirm", code, where, reference, fit_only)
	Router.top_modal().close()
	await t.wait(0.3)
	g.resume_game()
	await t.until(func(): return g.state == BaseGame.State.PLAYING, 5.0)
	g.score = 1234
	g.end_game()
	await t.until(func(): return Router.top_modal() is GameOverModal, 3.0)
	await t.wait(0.8)   # the score counts up
	_inspect(Router.top_modal(), "game_over", code, where, reference, fit_only)
	await t.leave_game()


func _settle() -> void:
	for i in 4:
		await t.get_tree().process_frame


func _inspect(root: Node, key: String, code: String, where: String, reference: bool, fit_only: bool) -> void:
	if root == null:
		t.check(false, "%s %s: screen opened" % [where, key])
		return
	var texts := _visible_texts(root)
	if reference:
		var e := {}
		for s in texts:
			e[s] = true
		_english[key] = e
	elif not fit_only and code != "en":
		var left: Array = []
		for s in texts:
			if _is_english_leftover(s, key, code):
				left.append(s)
		t.check(left.is_empty(), "%s %s: every visible text is translated %s" % [where, key, str(left.slice(0, 6))])
	var bad := _clipped(root)
	t.check(bad.is_empty(), "%s %s: no label is clipped or overflows (%d labels) %s" % [where, key, texts.size(), str(bad.slice(0, 4))])


## What the player reads: Label / Button text as drawn (auto-translated).
func _visible_texts(root: Node) -> Array:
	var out: Array = []
	for n in [root] + root.find_children("*", "Control", true, false):
		if not (n is Control) or not n.is_visible_in_tree():
			continue
		var s := ""
		if n is Label:
			s = _shown(n)
		elif n is Button and n.text != "":
			s = n.atr(n.text)
		elif n is RichTextLabel:
			s = n.get_parsed_text()
		if s.strip_edges() != "":
			out.append(s)
	return out


func _shown(l: Label) -> String:
	var s := l.atr(l.text) if l.can_auto_translate() else l.text
	return s.to_upper() if l.uppercase else s


func _is_english_leftover(s: String, key: String, code: String) -> bool:
	if not _english.get(key, {}).has(s):
		return false        # differs from English (or only numbers changed)
	var rest := s
	var nouns: Array = _nouns.keys()
	nouns.sort_custom(func(a, b): return a.length() > b.length())   # "Auto: English" before "English"
	for n in nouns:            # proper nouns may sit inside a line, e.g. "RETRO HIGHWAY  ·  3 / 7"
		rest = rest.replace(n, "").replace(n.to_upper(), "")
	if not RegEx.create_from_string("[A-Za-z]{2,}").search(rest):
		return false        # numbers, symbols, units, proper nouns
	if _same[code].has(s.to_upper()):
		return false        # the translation is deliberately the same word
	return true


## Labels whose text doesn't fit. Returns readable descriptions.
func _clipped(root: Node) -> Array:
	var out: Array = []
	var vp: Rect2 = root.get_viewport().get_visible_rect()
	for n in [root] + root.find_children("*", "Label", true, false):
		if not (n is Label) or not n.is_visible_in_tree():
			continue
		var l := n as Label
		var s := _shown(l)
		if s.strip_edges() == "" or l.size.x <= 0.0:
			continue
		var font := l.get_theme_font("font")
		var fsz := l.get_theme_font_size("font_size")
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var need := font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			if need > l.size.x + 2.0:
				out.append("'%s' needs %d px, has %d" % [s.left(40), int(need), int(l.size.x)])
				continue
		else:
			var vis := l.get_visible_line_count()
			if l.get_line_count() > vis:
				out.append("'%s' shows %d of %d lines" % [s.left(40), vis, l.get_line_count()])
				continue
			if l.get_minimum_size().y > l.size.y + 2.0:
				out.append("'%s' is %d px tall in %d" % [s.left(40), int(l.get_minimum_size().y), int(l.size.y)])
				continue
		var r := l.get_global_rect()
		var host := _host(l)
		if host:
			var hr := host.get_global_rect()
			if host is ArcadeButton:
				hr.size.y -= (host as ArcadeButton)._depth()   # the lip under the face
			if not hr.grow(1.0).encloses(r):
				out.append("'%s' spills out of its %s (%s in %s)" % [s.left(40), host.get_class(), _rs(r), _rs(hr)])
				continue
		if r.position.x < vp.position.x - 1.0 or r.end.x > vp.end.x + 1.0:
			out.append("'%s' runs off the screen sideways (%s)" % [s.left(40), _rs(r)])
	return out


## The card or button a label is drawn on.
func _host(l: Control) -> Control:
	var p := l.get_parent()
	while p and p is Control:
		if p is ArcadeButton or (p is PanelContainer and (p as PanelContainer).theme_type_variation in ["Card", "Inset"]):
			return p
		p = p.get_parent()
	return null


func _rs(r: Rect2) -> String:
	return "%d,%d %dx%d" % [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)]
