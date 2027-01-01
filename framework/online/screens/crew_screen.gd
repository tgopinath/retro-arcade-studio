extends Screen
## Crews: Bomb Maze clans (up to 8, weekly points from online matches) and
## Block Master teams (up to 10, a weekly goal of lines cleared together).
## Without a crew: make one (the name is generated), join with a code, or
## pick an open one. With a crew: its code and Share, this week's progress to
## the goal, the members and their points, fixed emotes, the crew board, and
## Leave. Params: {game_id}.

var game: GameDescriptor
var gid := ""
var cfg := {}
var _box: VBoxContainer
var _status: Label
var _code_input: LineEdit
var _busy := false


func _init() -> void:
	gid = str(Router.params.get("game_id", ""))
	game = Games.get_game(gid)
	cfg = Online.CREWS.get(gid, {})
	if game:
		tint = game.color
		theme_game = game


func _word() -> String:
	return str(cfg.get("word", "Team"))


func _build() -> void:
	add_header(tr("Your clan") if _word() == "Clan" else tr("Your team"), true, false)
	if cfg.is_empty():
		body.add_child(UIKit.label("No crews in this game.", "Muted"))
		return
	_status = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	_status.name = "CrewStatus"
	_box = UIKit.vbox(Tokens.GAP)
	_box.name = "CrewBox"
	body.add_child(_box)
	body.add_child(_status)
	body.add_child(UIKit.spacer(16))
	_render()


func _say(t: String) -> void:
	if is_instance_valid(_status):
		_status.text = tr(t)


func _clear() -> void:
	for ch in _box.get_children():
		ch.queue_free()


func _render() -> void:
	_clear()
	if Online.crew_id(gid) == "":
		_render_none()
	else:
		_render_mine()


func _rules_text() -> String:
	if gid == "block_master":
		return tr("Up to 10 players. Every line you clear in Classic, Time challenge or the Weekly Cup counts toward the team's weekly goal of %d lines.") % int(cfg["goal"])
	return tr("Up to 8 players. Every online match earns your clan 1 point, and a win 3 more. Points reset every Monday.")


func _render_none() -> void:
	var intro := UIKit.card()
	var iv := UIKit.vbox(10)
	iv.add_child(UIKit.label(_rules_text(), "", HORIZONTAL_ALIGNMENT_LEFT, true))
	iv.add_child(UIKit.label("Names are made up for you. No chat: only the fixed faces.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true))
	var mk := UIKit.button(tr("Start a clan") if _word() == "Clan" else tr("Start a team"), "PrimaryButton", "home", _create, Tokens.BUTTON_H_SM, game.color)
	mk.name = "CrewCreate"
	iv.add_child(mk)
	intro.add_child(iv)
	_box.add_child(intro)
	_box.add_child(section_title(tr("JOIN WITH A CODE")))
	var jc := UIKit.card()
	var jv := UIKit.vbox(10)
	_code_input = LineEdit.new()
	_code_input.name = "CrewCode"
	_code_input.placeholder_text = tr("6-letter code")
	_code_input.max_length = 80
	_code_input.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	jv.add_child(_code_input)
	var jb := UIKit.button("Join", "PrimaryButton", "play", func(): _join(_code_input.text), Tokens.BUTTON_H_SM, game.color)
	jb.name = "CrewJoin"
	jv.add_child(jb)
	jc.add_child(jv)
	_box.add_child(jc)
	_box.add_child(section_title(tr("OPEN TO JOIN")))
	var list := UIKit.vbox(8)
	list.name = "OpenCrews"
	list.add_child(UIKit.label("Looking...", "Muted"))
	_box.add_child(list)
	_box.add_child(_board_card())
	var open: Array = await Online.crew_open(gid)
	if not is_instance_valid(list):
		return
	for ch in list.get_children():
		ch.queue_free()
	if open.is_empty():
		list.add_child(UIKit.label("None open right now. Start one!", "Muted"))
	for c in open.slice(0, 6):
		var b := UIKit.button("%s  ·  %d/%d" % [c["name"], c["n"], c["max"]], "CardButton", "play", _join.bind(str(c["id"])), Tokens.BUTTON_H_SM)
		b.name = "Open_" + str(c["id"])
		list.add_child(b)


func _render_mine() -> void:
	var id := Online.crew_id(gid)
	Online.crew_flush(gid)
	var hero := UIKit.card()
	var hv := UIKit.vbox(10)
	hv.name = "CrewHero"
	var title := UIKit.label("...", "Title", HORIZONTAL_ALIGNMENT_LEFT, true)
	title.name = "CrewName"
	hv.add_child(title)
	var code_row := UIKit.hbox(10)
	var cl := UIKit.label(tr("Code %s") % id, "Heading")
	cl.name = "CrewCodeLabel"
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(cl)
	var sh := UIKit.button("Share", "SecondaryButton", "gift", func():
		if ShareKit.share(tr("Join my %s in Retro Arcade %s! Code: %s") % [tr(_word()).to_lower(), tr(game.title), id], tr("Retro Arcade")) == "copied":
			UI.toast(tr("Code copied"), "check"), Tokens.BUTTON_H_SM)
	sh.name = "CrewShare"
	sh.size_flags_horizontal = Control.SIZE_SHRINK_END
	code_row.add_child(sh)
	hv.add_child(code_row)
	var goal := int(cfg["goal"])
	var bar := ProgressBar.new()
	bar.name = "GoalBar"
	bar.max_value = goal
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 28)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Tokens.SURFACE_3
	bg.set_corner_radius_all(14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = game.color if game else Tokens.ACCENT
	fill.set_corner_radius_all(14)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	hv.add_child(bar)
	var gl := UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	gl.name = "GoalText"
	hv.add_child(gl)
	hv.add_child(UIKit.label(_rules_text(), "Small", HORIZONTAL_ALIGNMENT_LEFT, true))
	hero.add_child(hv)
	_box.add_child(hero)
	_box.add_child(section_title(tr("THIS WEEK")))
	var mem := UIKit.vbox(6)
	mem.name = "Members"
	_box.add_child(mem)
	_box.add_child(section_title(tr("CHEER")))
	var er := RaEmote.row(func(i: int):
		var ok: bool = await Online.crew_emote(gid, i)
		if not ok:
			UI.toast(tr("Wait a moment"), "info"))
	er.name = "CrewEmotes"
	_box.add_child(er)
	_box.add_child(_board_card())
	var lv := UIKit.button(tr("Leave clan") if _word() == "Clan" else tr("Leave team"), "GhostButton", "close", func():
		UI.confirm(tr("Leave?"), tr("Your points this week stay with them."), tr("Leave"), func():
			await Online.crew_leave(gid)
			_render()), Tokens.BUTTON_H_SM)
	lv.name = "CrewLeave"
	_box.add_child(lv)

	var c := await Online.crew_load(gid, id)
	var week := await Online.crew_week(gid)
	if not is_instance_valid(title):
		return
	if c.is_empty():
		title.text = tr("Not found")
		_say("That crew is gone. Start or join another.")
		return
	title.text = str(c["name"])
	var pts: Dictionary = week.get(id, {})
	var total := 0
	for uid in pts.keys():
		total += int(pts[uid])
	var mine := Online.crew_mine(gid)
	if mine > int(pts.get(Online.auth.uid(), 0)):
		total += mine - int(pts.get(Online.auth.uid(), 0))
		pts[Online.auth.uid()] = mine
	bar.value = mini(total, goal)
	gl.text = tr("%d / %d %s this week") % [total, goal, tr(str(cfg["unit"]))] + ("  ·  " + tr("Goal reached!") if total >= goal else "")
	var rows: Array = []
	for uid in (c["members"] as Dictionary).keys():
		rows.append([uid, RaRoom.nick_text(c["members"][uid].get("nk")), int(pts.get(uid, 0))])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]))
	for r in rows:
		var h := UIKit.hbox(10)
		var nm := UIKit.label(str(r[1]) + (tr("  (you)") if r[0] == Online.auth.uid() else ""), "", HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		h.add_child(UIKit.label(str(r[2]), "Heading"))
		mem.add_child(h)


## This week's top crews of the game.
func _board_card() -> Control:
	var v := UIKit.vbox(8)
	v.add_child(section_title(tr("CLAN BOARD") if _word() == "Clan" else tr("TEAM BOARD")))
	var card := UIKit.card()
	var list := UIKit.vbox(6)
	list.name = "CrewBoard"
	list.add_child(UIKit.label("Loading...", "Muted"))
	card.add_child(list)
	v.add_child(card)
	_fill_board(list)
	return v


func _fill_board(list: VBoxContainer) -> void:
	var week := await Online.crew_week(gid)
	var rows := Online.crew_board(week)
	if not is_instance_valid(list):
		return
	for ch in list.get_children():
		ch.queue_free()
	if rows.is_empty():
		list.add_child(UIKit.label("No points yet this week.", "Muted"))
		return
	var k := 0
	for r in rows.slice(0, 10):
		k += 1
		var c := await Online.crew_load(gid, str(r["id"]))
		if not is_instance_valid(list):
			return
		var h := UIKit.hbox(10)
		h.add_child(UIKit.label("%d." % k, "Muted"))
		var nm := UIKit.label(str(c.get("name", r["id"])), "Heading" if r["id"] == Online.crew_id(gid) else "", HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		h.add_child(UIKit.label(str(r["total"]), "Heading"))
		list.add_child(h)


func _create() -> void:
	if _busy:
		return
	_busy = true
	_say("Making it...")
	var r: Dictionary = await Online.crew_create(gid)
	_busy = false
	_say(str(r.get("error", "")))
	if r.has("id"):
		_render()


func _join(raw: String) -> void:
	if _busy:
		return
	_busy = true
	_say("Joining...")
	var r: Dictionary = await Online.crew_join(gid, raw)
	_busy = false
	_say(str(r.get("error", "")))
	if r.has("id"):
		_render()
