extends Node
## Languages. Translations are Gettext .po files in res://i18n (msgid = the
## English text), loaded into TranslationServer at start. Godot translates
## Label / Button text by itself; code that formats or draws text calls tr().
##
## Scope: only the games in SCOPED are translated so far (Retro Highway). On
## their screens (hub, game, career, garage, scores, awards, upgrades...) the
## locale is the chosen language; everywhere else it stays English, so no
## other game shows half-translated text. Router calls apply() on every
## screen change, before the new screen is built.
##
## Settings "language": "auto" (default) follows the device locale; otherwise
## one of CODES. The translations were machine-written and need native review.
##
## 19 languages. Scripts other than Latin / Cyrillic are drawn with bundled,
## subset Noto fonts (UI.SCRIPT_FONTS, built by tools/subset_fonts.py), so the
## web build has no tofu. Arabic is right-to-left: Godot's text server shapes
## and orders it, and menu screens mirror their layout (Screen checks is_rtl()).

const CODES := ["en", "ta", "hi", "es", "pt_BR", "id", "fr",
	"te", "kn", "ml", "bn", "mr", "gu", "ar", "de", "ja", "ru", "tr", "vi"]
## Each language's name in its own script, for the picker.
const NAMES := {
	"en": "English", "ta": "தமிழ்", "hi": "हिन्दी", "es": "Español",
	"pt_BR": "Português (Brasil)", "id": "Bahasa Indonesia", "fr": "Français",
	"te": "తెలుగు", "kn": "ಕನ್ನಡ", "ml": "മലയാളം", "bn": "বাংলা", "mr": "मराठी",
	"gu": "ગુજરાતી", "ar": "العربية", "de": "Deutsch", "ja": "日本語", "ru": "Русский",
	"tr": "Türkçe", "vi": "Tiếng Việt",
}
const RTL := ["ar"]
## Languages Fredoka (the display face) can't draw fully: titles use Nunito instead.
const NUNITO_DISPLAY := ["ru", "tr", "vi"]
const SCOPED := ["retro_highway"]
const DIR := "res://i18n"

var _loaded: Array[String] = []


func _ready() -> void:
	for code in CODES:
		var path := "%s/%s.po" % [DIR, code]
		if code != "en" and ResourceLoader.exists(path):
			var tr_res := load(path) as Translation
			if tr_res:
				tr_res.locale = code
				TranslationServer.add_translation(tr_res)
				_loaded.append(code)
	TranslationServer.set_locale("en")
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
	var c := chosen()
	return match_locale(OS.get_locale()) if c == "auto" else c


## Maps a device locale (ta_IN, pt_PT, in_ID, fr-CA...) to one of CODES.
static func match_locale(loc: String) -> String:
	var l := loc.replace("-", "_").to_lower()
	var base := l.get_slice("_", 0)
	match base:
		"pt":
			return "pt_BR"
		"in", "id":
			return "id"
		"ta", "hi", "es", "fr", "te", "kn", "ml", "bn", "mr", "gu", "ar", "de", "ja", "ru", "tr", "vi":
			return base
	return "en"


func is_scoped(params: Dictionary) -> bool:
	return str(params.get("game_id", "")) in SCOPED


## Sets the locale for a screen about to open with these Router params.
func apply(params: Dictionary) -> void:
	var loc := current() if is_scoped(params) else "en"
	if TranslationServer.get_locale() != loc:
		TranslationServer.set_locale(loc)
	UI.use_display_for(loc)


## True while the active language is written right to left (menu screens mirror).
func is_rtl() -> bool:
	return TranslationServer.get_locale() in RTL
