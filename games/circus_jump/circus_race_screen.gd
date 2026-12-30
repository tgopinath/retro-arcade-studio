extends Screen
## Circus Jump ghost races (hub mode "race", hosted by circus_game). Record a
## run on any level you've reached and share its code, or paste a friend's
## code to race their ghost on the same level. Codes are checked and replayed
## before the race starts (see circus_race.gd); bad ones get a clear message.

const Race := preload("res://games/circus_jump/circus_race.gd")
const GAME := "circus_jump"
const ACTS := ["Trampoline", "Tightrope", "Hoops", "Moving platforms", "Dodge"]

var game: GameDescriptor
var level := 1
var code_input: LineEdit
var _level_l: Label
var _status: Label
var _last_box: Control
var _last_l: Label
var _last_code_l: Label


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Ghost race")
	level = clampi(SaveManager.as_int(Race.data().get("level", Progression.unlocked(GAME)), 1), 1, Progression.unlocked(GAME))
	var intro := UIKit.label("Race a friend's ghost without being online at the same time: record a run, send its code, and they race your translucent performer on the same level.", "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
	body.add_child(intro)

	# Race a friend
	body.add_child(section_title("RACE A FRIEND"))
	var rc := UIKit.card()
	var rv := UIKit.vbox(12)
	code_input = LineEdit.new()
	code_input.name = "CodeInput"
	code_input.placeholder_text = "Paste a %s code" % Race.PREFIX
	code_input.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	code_input.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_SMALL))
	code_input.clear_button_enabled = true
	code_input.text_changed.connect(func(_t): check_code())
	rv.add_child(code_input)
	var row := UIKit.hbox(10)
	var paste := UIKit.button("Paste", "SecondaryButton", "down", paste_code, Tokens.BUTTON_H_SM)
	paste.name = "PasteRace"
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(paste)
	var go := UIKit.button("Race!", "PrimaryButton", "play", start_race, Tokens.BUTTON_H_SM, game.color)
	go.name = "StartRace"
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	rv.add_child(row)
	_status = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	_status.name = "CodeStatus"
	rv.add_child(_status)
	rc.add_child(rv)
	body.add_child(rc)

	# Record a run
	body.add_child(section_title("RECORD A RUN"))
	var card := UIKit.card()
	var v := UIKit.vbox(12)
	var nav := UIKit.hbox(10)
	var prev := UIKit.icon_button("left", func(): set_level(level - 1))
	prev.name = "RaceLevelPrev"
	nav.add_child(prev)
	_level_l = UIKit.label("", "Heading", HORIZONTAL_ALIGNMENT_CENTER)
	_level_l.name = "RaceLevel"
	_level_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_l.clip_text = true
	nav.add_child(_level_l)
	var nxt := UIKit.icon_button("right", func(): set_level(level + 1))
	nxt.name = "RaceLevelNext"
	nav.add_child(nxt)
	v.add_child(nav)
	var rec := UIKit.button("Record run", "PrimaryButton", "play", record_run, Tokens.BUTTON_H_SM, game.color)
	rec.name = "RecordRun"
	v.add_child(rec)
	var note := "One-touch controls: %s (the code remembers which you used)." % ("on" if bool(Settings.get_value("circus_one_touch")) else "off")
	v.add_child(UIKit.label(note + " Tilt balancing is off in races.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true))
	card.add_child(v)
	body.add_child(card)

	# Last recorded run
	_last_box = UIKit.vbox(10)
	_last_box.name = "LastRun"
	_last_box.add_child(section_title("YOUR LAST RUN"))
	var lc := UIKit.card()
	var lv := UIKit.vbox(10)
	_last_l = UIKit.label("", "", HORIZONTAL_ALIGNMENT_LEFT, true)
	lv.add_child(_last_l)
	_last_code_l = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	_last_code_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_last_code_l.add_theme_color_override("font_color", Tokens.TEXT_FAINT)
	_last_code_l.max_lines_visible = 3
	_last_code_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lv.add_child(_last_code_l)
	var share := UIKit.hbox(10)
	var cp := UIKit.button("Copy code", "SecondaryButton", "list", copy_last, Tokens.BUTTON_H_SM)
	cp.name = "CopyLast"
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.add_child(cp)
	var inv := UIKit.button("Invite text", "SecondaryButton", "gift", copy_invite, Tokens.BUTTON_H_SM)
	inv.name = "CopyInvite"
	inv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.add_child(inv)
	lv.add_child(share)
	lc.add_child(lv)
	_last_box.add_child(lc)
	body.add_child(_last_box)

	var s := Race.data()
	var stats := UIKit.label("Races %d  ·  wins %d" % [SaveManager.as_int(s.get("races", 0)), SaveManager.as_int(s.get("wins", 0))], "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	stats.name = "RaceStats"
	body.add_child(stats)
	_refresh()
	check_code()


func set_level(n: int) -> void:
	level = clampi(n, 1, Progression.unlocked(GAME))
	Race.data()["level"] = level
	SaveManager.mark_dirty()
	_refresh()


func record_run() -> void:
	Router.goto(game.scene, Race.params(level))


func paste_code() -> void:
	code_input.text = DisplayServer.clipboard_get().strip_edges()
	check_code()


## Checks the pasted code's format and checksum (cheap) and shows who you'd race.
func check_code() -> Dictionary:
	var txt := code_input.text.strip_edges()
	if txt == "":
		_status.text = "Ask a friend for their race code, then paste it here."
		_status.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
		return {"ok": false, "error": ""}
	var d := Race.decode(txt)
	_status.text = ("Rival: " + Race.describe(d)) if d.ok else str(d.error)
	_status.add_theme_color_override("font_color", Tokens.SUCCESS if d.ok else Tokens.DANGER)
	return d


## Verifies the code by replaying it, then starts the race. False if refused.
func start_race() -> bool:
	var txt := code_input.text.strip_edges()
	if txt == "":
		UI.toast("Paste a race code first", "info", Tokens.DANGER)
		return false
	var d := Race.verify(txt)
	if not d.ok:
		_status.text = str(d.error)
		_status.add_theme_color_override("font_color", Tokens.DANGER)
		UI.toast("Can't race that code", "close", Tokens.DANGER)
		return false
	Router.goto(game.scene, Race.params(int(d.level), txt))
	return true


func copy_last() -> void:
	if Race.last_code() == "":
		return
	DisplayServer.clipboard_set(Race.last_code())
	UI.toast("Race code copied", "check", Tokens.SUCCESS)


func copy_invite() -> void:
	if Race.last_code() == "":
		return
	DisplayServer.clipboard_set(Race.share_text(Race.last_code()))
	UI.toast("Invite copied: paste it in any chat", "check", Tokens.SUCCESS)


func _refresh() -> void:
	_level_l.text = "Level %d · %s" % [level, ACTS[(level - 1) % 5]]
	var code := Race.last_code()
	_last_box.visible = code != ""
	if code != "":
		var d := Race.decode(code)
		_last_l.text = Race.describe(d) if d.ok else "Level %d" % SaveManager.as_int(Race.data().get("last_level", 1))
		_last_code_l.text = code
