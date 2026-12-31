extends Screen
## "Play online" for one game: your generated nickname, Quick match (open
## public rooms, or a new one if none), a private room with a code and share
## link, joining by code, invites from friends, the people you played with,
## and (Bomb Maze) your clan. Params: {game_id, join?: CODE}.

var game: GameDescriptor
var gid := ""
var _status: Label
var _code_input: LineEdit
var _open_list: VBoxContainer
var _invites_box: VBoxContainer
var _busy := false
var _size := 2


func _init() -> void:
	gid = str(Router.params.get("game_id", ""))
	game = Games.get_game(gid)
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("Play online", true, false)
	var c := RaRoom.cfg(gid)
	if game == null or c.is_empty():
		body.add_child(UIKit.label("This game has no online play yet.", "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
		return
	var sizes: Array = c["sizes"]
	_size = int(Router.params.get("size", int(sizes[0]) if gid != "snake_evolution" else 4))

	# Who you are
	var me := UIKit.card()
	var mv := UIKit.hbox(14)
	var dot := ColorRect.new()
	dot.color = game.color
	dot.custom_minimum_size = Vector2(14, 56)
	mv.add_child(dot)
	var nv := UIKit.vbox(0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_child(UIKit.caption(tr("YOUR NAME")))
	var nl := UIKit.label(Online.nick_text(), "Heading", HORIZONTAL_ALIGNMENT_LEFT, true)
	nl.name = "NickLabel"
	nv.add_child(nl)
	mv.add_child(nv)
	var rr := UIKit.button("New name", "SecondaryButton", "rotate", func():
		Online.reroll_nick()
		nl.text = Online.nick_text(), Tokens.BUTTON_H_SM)
	rr.name = "RerollNick"
	rr.size_flags_horizontal = Control.SIZE_SHRINK_END
	mv.add_child(rr)
	me.add_child(mv)
	body.add_child(me)
	body.add_child(UIKit.label("Names are made up for you. There is no chat: only the fixed faces.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true))

	_status = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	_status.name = "OnlineStatus"

	# Rejoin a room left by accident
	var rj := Online.rejoin_code()
	if rj != "":
		var rb := UIKit.button(tr("Rejoin room %s") % rj, "AccentButton", "play", func(): _join(rj), Tokens.BUTTON_H_SM)
		rb.name = "Rejoin"
		body.add_child(rb)

	# Quick match
	var qm := UIKit.button("Quick match", "PrimaryButton", "bolt", _quick, Tokens.BUTTON_H, game.color)
	qm.name = "QuickMatch"
	(qm as ArcadeButton).pulse = true
	body.add_child(qm)
	body.add_child(_status)
	var pr := UIKit.button("Practice with bots", "SecondaryButton", "play", func():
		Router.goto(str(c["screen"]), {"game_id": gid, "preview": true, "bots": maxi(1, mini(3, int(sizes[-1]) - 1)) if gid != "tank_battle" else 1}), Tokens.BUTTON_H_SM)
	pr.name = "PracticeBots"
	body.add_child(pr)

	# Open rooms
	body.add_child(section_title(tr("OPEN ROOMS")))
	_open_list = UIKit.vbox(10)
	_open_list.name = "OpenRooms"
	body.add_child(_open_list)
	var refresh := UIKit.button("Refresh", "GhostButton", "rotate", _refresh_open, Tokens.BUTTON_H_SM)
	refresh.name = "RefreshOpen"
	body.add_child(refresh)

	# Private room
	body.add_child(section_title(tr("PLAY WITH FRIENDS")))
	var pc := UIKit.card()
	var pv := UIKit.vbox(12)
	if sizes.size() > 1:
		pv.add_child(UIKit.caption(tr("PLAYERS")))
		var row := UIKit.hbox(8)
		row.name = "SizeRow"
		for n in sizes:
			var label := ("1v1" if n == 2 else "2v2") if gid == "tank_battle" else str(n)
			var b := UIKit.button(label, "SecondaryButton" if n != _size else "PrimaryButton", "", Callable(), Tokens.BUTTON_H_SM, game.color if n == _size else Color(0, 0, 0, 0))
			b.name = "Size_%d" % n
			b.pressed.connect(func():
				_size = int(n)
				Router.replace(Router.current_path, Router.params.merged({"size": _size}, true)))
			row.add_child(b)
		pv.add_child(row)
	var mk := UIKit.button("Make a room", "PrimaryButton", "home", _create_private, Tokens.BUTTON_H_SM, game.color)
	mk.name = "CreateRoom"
	pv.add_child(mk)
	pv.add_child(UIKit.label("You get a code and a link to send. Friends join with either.", "Small", HORIZONTAL_ALIGNMENT_LEFT, true))
	_code_input = LineEdit.new()
	_code_input.name = "CodeInput"
	_code_input.placeholder_text = tr("Room code")
	_code_input.max_length = 80
	_code_input.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	_code_input.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_BODY))
	_code_input.text_submitted.connect(func(_t): _join_typed())
	pv.add_child(_code_input)
	var jr := UIKit.hbox(10)
	var paste := UIKit.button("Paste", "SecondaryButton", "down", func():
		ShareKit.read_clipboard(func(t: String): _code_input.text = RaRoom.code_from_link(t) if RaRoom.code_from_link(t) != "" else t), Tokens.BUTTON_H_SM)
	paste.name = "PasteCode"
	jr.add_child(paste)
	var jb := UIKit.button("Join", "PrimaryButton", "play", _join_typed, Tokens.BUTTON_H_SM, game.color)
	jb.name = "JoinCode"
	jr.add_child(jb)
	pv.add_child(jr)
	pc.add_child(pv)
	body.add_child(pc)

	# Invites
	_invites_box = UIKit.vbox(10)
	_invites_box.name = "Invites"
	body.add_child(_invites_box)

	# Friends: people you played with
	var fr := Online.friends()
	body.add_child(section_title(tr("PLAYED WITH")))
	var fc := UIKit.card()
	var fv := UIKit.vbox(8)
	fv.name = "Friends"
	if fr.is_empty():
		fv.add_child(UIKit.label("People you play with show up here. Invite them from a room.", "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	for f in fr.slice(0, 8):
		var row := UIKit.hbox(10)
		var nm := UIKit.label(str(f["nick"]), "", HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		row.add_child(UIKit.label("%d-%d" % [int(f["won"]), int(f["lost"])], "Muted"))
		fv.add_child(row)
	fc.add_child(fv)
	body.add_child(fc)

	if Online.CREWS.has(gid):
		var word := str(Online.CREWS[gid]["word"])
		var cb := UIKit.button(tr("Your clan") if word == "Clan" else tr("Your team"), "SecondaryButton", "medal", func(): Router.goto(Online.CREW, {"game_id": gid}), Tokens.BUTTON_H_SM)
		cb.name = "CrewButton"
		body.add_child(cb)
	body.add_child(UIKit.spacer(16))
	UIKit.stagger_in(body.get_children(), 0.03)
	_refresh_open()
	_load_invites()
	var pend := str(Router.params.get("join", ""))
	Router.params.erase("join")   # once: coming back from the lobby doesn't join again
	if pend != "":
		_join(pend)


func _say(t: String) -> void:
	if is_instance_valid(_status):
		_status.text = tr(t)


func _refresh_open() -> void:
	if not is_instance_valid(_open_list):
		return
	for ch in _open_list.get_children():
		ch.queue_free()
	var wait := UIKit.label("Looking for rooms...", "Muted")
	_open_list.add_child(wait)
	var rooms: Array = await Online.room.list_open(gid)
	if not is_instance_valid(_open_list):
		return
	for ch in _open_list.get_children():
		ch.queue_free()
	if rooms.is_empty():
		_open_list.add_child(UIKit.label("No open rooms right now. Quick match makes one.", "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	for r in rooms.slice(0, 6):
		var b := UIKit.button(tr("%s  ·  %d/%d") % [r["nick"], r["n"], r["max"]], "CardButton", "play", _join.bind(str(r["code"])), Tokens.BUTTON_H_SM)
		b.name = "Open_" + str(r["code"])
		_open_list.add_child(b)


func _load_invites() -> void:
	var inv: Array = await Online.invites()
	if not is_instance_valid(_invites_box):
		return
	for i in inv:
		if str(i["game"]) != gid or str(i["code"]) == "":
			continue
		var b := UIKit.button(tr("%s invites you") % i["nick"], "AccentButton", "gift", func():
			Online.clear_invite(str(i["from"]))
			_join(str(i["code"])), Tokens.BUTTON_H_SM)
		b.name = "Invite_" + str(i["code"])
		_invites_box.add_child(b)


## Joins the newest open room, or makes a public one when there is none.
func _quick() -> void:
	if _busy:
		return
	_busy = true
	_say("Looking for a room...")
	var rooms: Array = await Online.room.list_open(gid)
	for r in rooms:
		var j: Dictionary = await Online.room.join(str(r["code"]), Online.nick(), gid)
		if j.has("code"):
			_busy = false
			_go_lobby()
			return
	var sizes: Array = RaRoom.cfg(gid)["sizes"]
	var res: Dictionary = await Online.room.create(gid, int(sizes[-1]) if gid != "tank_battle" else 2, Online.nick(), true)
	_busy = false
	if res.has("code"):
		_go_lobby()
	else:
		_say(str(res.get("error", "Couldn't connect")))


func _create_private() -> void:
	if _busy:
		return
	_busy = true
	_say("Making a room...")
	var res: Dictionary = await Online.room.create(gid, _size, Online.nick(), false, 1 if gid == "tank_battle" and _size == 4 else 0)
	_busy = false
	if res.has("code"):
		_go_lobby()
	else:
		_say(str(res.get("error", "Couldn't connect")))


func _join_typed() -> void:
	var c := RaRoom.code_from_link(_code_input.text)
	if c == "":
		_say("Codes have 6 letters")
		return
	_join(c)


func _join(c: String) -> void:
	if _busy:
		return
	_busy = true
	_say("Joining...")
	var j: Dictionary = await Online.room.join(c, Online.nick(), "")
	_busy = false
	if not j.has("code"):
		_say(str(j.get("error", "Couldn't connect")))
		return
	var g := str(j.get("game", gid))
	if g != gid:
		Router.replace(Online.LOBBY, {"game_id": g, "code": j["code"]})
		return
	_go_lobby()


func _go_lobby() -> void:
	Router.goto(Online.LOBBY, {"game_id": gid, "code": Online.room.code})
