extends Screen
## Online room lobby: the room code (big) with Share, the seats (generated
## names, colours, host badge, teams in 2v2), fixed emotes, inviting people
## you played with, and Start for the host. When the host starts, every phone
## moves to the game's online match screen. Params: {game_id, code}.

var game: GameDescriptor
var gid := ""
var _seats: VBoxContainer
var _start: Button
var _wait: Label
var _invite_box: VBoxContainer
var _bubble_layer: Control
var _left := false
var _moved := false


func _init() -> void:
	gid = str(Router.params.get("game_id", ""))
	game = Games.get_game(gid)
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("Room", true, false)
	var code := Online.room.code
	var cc := UIKit.card()
	var cv := UIKit.vbox(10)
	cv.add_child(UIKit.caption(tr("ROOM CODE")))
	var cl := UIKit.label(code, "Display", HORIZONTAL_ALIGNMENT_CENTER)
	cl.name = "RoomCode"
	cl.add_theme_font_size_override("font_size", Tokens.fs(64))
	cl.add_theme_color_override("font_color", game.color if game else Tokens.ACCENT)
	cv.add_child(cl)
	var sh := UIKit.button("Share link", "SecondaryButton", "gift", func():
		var how := ShareKit.share(tr("Play %s with me! Room %s: %s") % [tr(game.title) if game else "", code, RaRoom.share_link(code)], tr("Retro Arcade"))
		if how == "copied":
			UI.toast(tr("Link copied"), "check"), Tokens.BUTTON_H_SM)
	sh.name = "ShareRoom"
	cv.add_child(sh)
	cc.add_child(cv)
	body.add_child(cc)

	body.add_child(section_title(tr("PLAYERS")))
	_seats = UIKit.vbox(8)
	_seats.name = "Seats"
	body.add_child(_seats)
	_wait = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
	_wait.name = "LobbyStatus"
	body.add_child(_wait)
	_start = UIKit.button("Start", "PrimaryButton", "play", _on_start, Tokens.BUTTON_H, game.color if game else Tokens.PRIMARY)
	_start.name = "StartMatch"
	body.add_child(_start)

	body.add_child(section_title(tr("SAY HI")))
	var er := RaEmote.row(_emote)
	er.name = "Emotes"
	body.add_child(er)

	_invite_box = UIKit.vbox(8)
	_invite_box.name = "InviteFriends"
	body.add_child(_invite_box)
	var fr := Online.friends()
	if not fr.is_empty():
		_invite_box.add_child(section_title(tr("INVITE")))
		for f in fr.slice(0, 5):
			var b := UIKit.button(tr("Invite %s") % f["nick"], "CardButton", "gift", Callable(), Tokens.BUTTON_H_SM)
			b.name = "Invite_" + str(f["uid"]).left(8)
			b.pressed.connect(func():
				var ok: bool = await Online.invite(str(f["uid"]))
				UI.toast(tr("Invite sent") if ok else tr("Couldn't send"), "check" if ok else "info"))
			_invite_box.add_child(b)

	var lv := UIKit.button("Leave room", "GhostButton", "close", _leave, Tokens.BUTTON_H_SM)
	lv.name = "LeaveRoom"
	body.add_child(lv)
	body.add_child(UIKit.spacer(16))

	_bubble_layer = Control.new()
	_bubble_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bubble_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubble_layer)
	Online.room.updated.connect(_on_room)
	Online.room.emoted.connect(_on_emote)
	_on_room(Online.room.room)


func _exit_tree() -> void:
	if Online.room.updated.is_connected(_on_room):
		Online.room.updated.disconnect(_on_room)
		Online.room.emoted.disconnect(_on_emote)


func _on_room(room: Variant) -> void:
	if _moved or not is_instance_valid(_seats):
		return
	if room == null:
		_wait.text = tr("Connecting...")
		_start.visible = false
		return
	if RaRoom.phase(room) == "play":
		_moved = true
		Router.replace(str(RaRoom.cfg(gid).get("screen", "")), {"game_id": gid, "code": Online.room.code})
		return
	if RaRoom.phase(room) == "done" or RaRoom.host_gone(room, Online.room.server_now(), 0.0):
		_moved = true
		UI.toast(tr("The host closed the room"), "info")
		_leave()
		return
	for ch in _seats.get_children():
		ch.queue_free()
	var ps := RaRoom.players(room)
	var teams := RaRoom.opt(room) == 1
	for i in RaRoom.max_players(room):
		var p: Dictionary = {}
		for q in ps:
			if int(q["slot"]) == i and not bool(q["left"]):
				p = q
		var row := UIKit.card("Inset")
		row.name = "Seat_%d" % i
		var h := UIKit.hbox(12)
		var dot := ColorRect.new()
		dot.color = RaRoom.color(i) if not p.is_empty() else Tokens.SURFACE_3
		dot.custom_minimum_size = Vector2(16, 40)
		h.add_child(dot)
		var nm := UIKit.label(str(p["nick"]) if not p.is_empty() else tr("Waiting..."), "Heading" if not p.is_empty() else "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		if teams:
			h.add_child(UIKit.badge(tr("Team A") if i % 2 == 0 else tr("Team B"), Tokens.SECONDARY if i % 2 == 0 else Tokens.ACCENT))
		if not p.is_empty() and str(p["uid"]) == RaRoom.host(room):
			h.add_child(UIKit.badge(tr("Host")))
		if not p.is_empty() and str(p["uid"]) == Online.room.me():
			h.add_child(UIKit.badge(tr("You"), Tokens.SURFACE_3, Tokens.TEXT))
		row.add_child(h)
		_seats.add_child(row)
	var host := Online.room.is_host()
	_start.visible = host
	_start.disabled = not RaRoom.can_start(room, Online.room.me())
	var n := RaRoom.present(room).size()
	if host:
		_wait.text = tr("Start when everyone is in (%d/%d).") % [n, RaRoom.max_players(room)] if RaRoom.can_start(room, Online.room.me()) else tr("Waiting for players (%d/%d)...") % [n, RaRoom.max_players(room)]
	else:
		_wait.text = tr("Waiting for the host to start...")
	_invite_box.visible = n < RaRoom.max_players(room)


func _on_start() -> void:
	_start.disabled = true
	if not await Online.room.start():
		_start.disabled = false
		UI.toast(tr("Couldn't start, try again"), "info")


func _emote(i: int) -> void:
	_show_bubble(Online.room.me(), i)
	Online.room.emote(i)


func _on_emote(uid: String, e: int) -> void:
	_show_bubble(uid, e)


func _show_bubble(uid: String, e: int) -> void:
	if not is_instance_valid(_bubble_layer):
		return
	var p := RaRoom.player(Online.room.room, uid)
	var em := RaEmote.make(e, 96)
	var seat := _seats.get_node_or_null("Seat_%d" % int(p.get("slot", 0))) as Control
	var at := seat.global_position + Vector2(seat.size.x - 120, -30) if seat else size * 0.5
	em.position = at
	_bubble_layer.add_child(em)
	var t := em.create_tween()
	t.tween_property(em, "position:y", at.y - 60, 1.2)
	t.parallel().tween_property(em, "modulate:a", 0.0, 1.2).set_delay(0.6)
	t.tween_callback(em.queue_free)


func _leave() -> void:
	if _left:
		return
	_left = true
	Online.room.leave()
	Router.pop()


func handle_back() -> bool:
	_leave()
	return true
