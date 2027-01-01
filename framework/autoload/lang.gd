extends Node
## Languages. Translations are Gettext .po files in res://i18n (msgid = the
## English text), loaded into TranslationServer at start. Godot translates
## Label / Button text by itself; code that formats or draws text calls tr().
##
## Scope: the languages in STUDIO work on every screen and in every game. Their
## text comes from res://lang/<code>.json ({"English": "translated"}, looked up by
## lang/lang_dict.gd: whole text, patterns with values, pieces); Retro Highway's
## .po files are asked first. The other languages only have Retro Highway's .po,
## so the rest of the app is English in them. Router calls apply() on every
## screen change, before the new screen is built.
##
## Web: ?lang=xx in the page address is used and remembered.
##
## Settings "language": "auto" (default) follows the device locale; otherwise
## one of CODES. The translations were machine-written and need native review.
##
## 21 languages. Scripts other than Latin / Cyrillic are drawn with bundled,
## subset Noto fonts (UI.SCRIPT_FONTS, built by tools/subset_fonts.py), so the
## web build has no tofu. Arabic is right-to-left: Godot's text server shapes
## and orders it, and Retro Highway's menu
## screens mirror their layout (Screen checks is_rtl()); other screens keep their sides.

const CODES := ["en", "ta", "hi", "es", "pt_BR", "id", "fr",
	"te", "kn", "ml", "bn", "mr", "gu", "ar", "de", "ja", "ru", "tr", "vi", "zh", "ko"]
## Each language's name in its own script, for the picker.
const NAMES := {
	"en": "English", "ta": "தமிழ்", "hi": "हिन्दी", "es": "Español",
	"pt_BR": "Português (Brasil)", "id": "Bahasa Indonesia", "fr": "Français",
	"te": "తెలుగు", "kn": "ಕನ್ನಡ", "ml": "മലയാളം", "bn": "বাংলা", "mr": "मराठी",
	"gu": "ગુજરાતી", "ar": "العربية", "de": "Deutsch", "ja": "日本語", "ru": "Русский",
	"tr": "Türkçe", "vi": "Tiếng Việt", "zh": "中文", "ko": "한국어",
}
## Languages of the whole app, in the order of the Settings list.
const STUDIO := ["en", "zh", "ja", "es", "fr", "de", "pt_BR", "ru", "ar", "hi", "ta", "id", "ko"]
const RTL := ["ar"]
## Languages Fredoka (the display face) can't draw fully: titles use Nunito instead.
const NUNITO_DISPLAY := ["ru", "tr", "vi"]
const SCOPED := ["retro_highway"]
const DIR := "res://i18n"
const DICT_DIR := "res://lang"

var _loaded: Array[String] = []
var _dicts := {}
var _mirror := false


func _ready() -> void:
	for code in CODES:
		var path := "%s/%s.po" % [DIR, code]
		if code != "en" and ResourceLoader.exists(path):
			var tr_res := load(path) as Translation
			if tr_res:
				tr_res.locale = code
				TranslationServer.add_translation(tr_res)
				_loaded.append(code)
	for code in STUDIO:
		if code != "en" and not code in _loaded and FileAccess.file_exists(_dict_path(code)):
			_loaded.append(code)
	TranslationServer.set_locale("en")
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("(new URLSearchParams(location.search).get('lang')||'').slice(0,2).toLowerCase()", true)
		if q is String and (q == "en" or match_locale(q) != "en"):
			Settings.set_value("language", match_locale(q))
	Settings.changed.connect(func(key: String, _v):
		if key == "language":
			apply(Router.params))


## Languages with a translation file, plus English.
func available() -> Array:
	return ["en"] + _loaded


## The setting: "auto" or a language code.
func chosen() -> String:
	var c := str(Settings.get_value("language"))
	return c if c == "auto" or c in CODES else "auto"


## The language in use for translated games: the pick, or the device's.
func current() -> String:
	var env := OS.get_environment("GAME_LANG")   # screenshots
	if env in CODES:
		return env
	var c := chosen()
	return match_locale(OS.get_locale()) if c == "auto" else c


## What a language button shows: the language's own name, or "Auto: <device language>".
func label_of(choice: String) -> String:
	if choice == "auto":
		return TranslationServer.translate("Auto: %s") % NAMES[match_locale(OS.get_locale())]
	return str(NAMES.get(choice, choice))


## Maps a device locale (ta_IN, pt_PT, in_ID, fr-CA...) to one of CODES.
static func match_locale(loc: String) -> String:
	var l := loc.replace("-", "_").to_lower()
	var base := l.get_slice("_", 0)
	match base:
		"pt":
			return "pt_BR"
		"in", "id":
			return "id"
		"ta", "hi", "es", "fr", "te", "kn", "ml", "bn", "mr", "gu", "ar", "de", "ja", "ru", "tr", "vi", "zh", "ko":
			return base
	return "en"


func is_scoped(params: Dictionary) -> bool:
	return str(params.get("game_id", "")) in SCOPED


## Sets the locale for a screen about to open with these Router params.
func apply(params: Dictionary) -> void:
	var scoped := is_scoped(params)
	var loc := current()
	if not scoped and not loc in STUDIO:
		loc = "en"
	_load_dict(loc)
	_mirror = scoped and loc in RTL
	get_tree().root.set_layout_direction(Window.LAYOUT_DIRECTION_RTL if _mirror else Window.LAYOUT_DIRECTION_LTR)
	if TranslationServer.get_locale() != loc:
		TranslationServer.set_locale(loc)
	UI.use_display_for(loc)


## True while the active language is written right to left (menu screens mirror).
func is_rtl() -> bool:
	return _mirror


## The app's dictionary for a language, read when it is first used.
func _load_dict(code: String) -> void:
	if code == "en" or not code in STUDIO or _dicts.has(code):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(_dict_path(code)))
	if not d is Dictionary:
		return
	var t := preload("res://lang/lang_dict.gd").new()
	t.locale = code
	t.setup(d)
	_dicts[code] = t
	TranslationServer.add_translation(t)   # after the .po files: they are asked first


## The dictionaries are script objects: let go of them before the engine shuts scripts down.
func _exit_tree() -> void:
	for t in _dicts.values():
		TranslationServer.remove_translation(t)
	_dicts.clear()


static func _dict_path(code: String) -> String:
	return "%s/%s.json" % [DICT_DIR, code.left(2)]
