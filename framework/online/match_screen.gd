class_name RaMatchScreen
extends Control
## Base screen of an online match. Params: {game_id, code} for a room, or
## {game_id, preview: true, bots: n} to practise offline against bots (also
## used by the tests and screenshots).
##
## Real-time games ("realtime" in RaRoom.GAMES): the host's phone runs the
## sim through RaRealtime and publishes snapshots; guests send inputs and draw
## the interpolated snapshots. If the host leaves or goes silent the match
## ends with no winner for anyone (fair: nobody gains from a dropped host).
## A guest who leaves is taken out of the match by the host.
##
## Race games ("race"): every phone plays its own seeded run (same seed for
## everyone) and shares its progress through its input slot; finishing writes
## a server timestamp, so the first to finish is decided by the server clock.
##
## Subclasses: make_sim(), my_input(), draw_view(ci, rect, view),
## score_rows(view) -> [{uid, score, alive}], status_text(view) and, for race
## games, race_* hooks. Controls: `pad` (RaPad) or their own.

const RESULT_WAIT_S := 4.0

var gid := ""
var game: GameDescriptor
var preview := false
var kind := "realtime"
var me := ""
var is_host := true
var roster: Array = []          # [{uid, slot, team, nick, nk}]
var sim
var rt: RaRealtime
var board: Control
var pad: RaPad
var hud_row: HBoxContainer
var status: Label
var timer_label: Label
var overlay: Control
var ended := false
var result := {}
var bots: Array = []            # preview: bot uids
var bot_sims := {}              # race preview: uid -> own sim
var _last_sent := ""
var _sent_at := -1.0
var _gone := {}
var _elapsed := 0.0
var _recorded := false
var _bubbles: Control
var _done_wait := 0.0
var _snap_t := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gid = str(Router.params.get("game_id", ""))
	game = Games.get_game(gid)
	preview = bool(Router.params.get("preview", false))
	kind = str(RaRoom.cfg(gid).get("kind", "realtime"))
	if game and not game.music.is_empty():
		Audio.play_music(game.music)
	_setup_roster()
	sim = make_sim()
	sim.setup(_seed(), roster, _opt())
	if Router.params.has("round_ticks") and "round_ticks" in sim:
		sim.round_ticks = int(Router.params["round_ticks"]) # end-to-end tests play short matches
	if Router.params.has("limit_s") and "limit_s" in sim:
		sim.limit_s = float(Router.params["limit_s"])
	if kind == "realtime":
		rt = RaRealtime.new(sim, is_host, me)
	else:
		for b in bots:
			var s = make_sim()
			s.setup(_seed(), roster, _opt())
			bot_sims[b] = s
	_build_ui()
	if not preview:
		Online.room.set_realtime(kind == "realtime")
		Online.room.emoted.connect(_on_emote)


func _exit_tree() -> void:
	if not preview and Online.room.emoted.is_connected(_on_emote):
		Online.room.emoted.disconnect(_on_emote)


func _seed() -> int:
	return int(Router.params.get("seed", 1234)) if preview else RaRoom.seed_of(Online.room.room)


func _opt() -> int:
	return int(Router.params.get("opt", 0)) if preview else RaRoom.opt(Online.room.room)


func _setup_roster() -> void:
	if preview:
		me = "me"
		is_host = true
		var n := clampi(int(Router.params.get("bots", 1)), 1, 5)
		var teams := int(Router.params.get("opt", 0)) == 1
		roster.append({"uid": me, "slot": 0, "team": 0, "nick": Online.nick_text(), "nk": Online.nick()})
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in n:
			var uid := "bot%d" % (i + 1)
			var nk := RaRoom.random_nick(rng)
			roster.append({"uid": uid, "slot": i + 1, "team": (i + 1) % 2 if teams else i + 1, "nick": RaRoom.nick_text(nk), "nk": nk})
			bots.append(uid)
		return
	var room: Variant = Online.room.room
	me = Online.room.me()
	is_host = RaRoom.host(room) == me
	for p in RaRoom.present(room):
		roster.append(p)


# ---------------------------------------------------------------- hooks

func make_sim():
	return null


func my_input() -> String:
	return ""


func draw_view(_ci: CanvasItem, _rect: Rect2, _view: Dictionary) -> void:
	pass


## [{uid, score, alive}] for the HUD chips.
func score_rows(_view: Dictionary) -> Array:
	return []


func status_text(_view: Dictionary) -> String:
	return ""


## Time left in seconds for the HUD timer (-1 hides it).
func time_left(view: Dictionary) -> float:
	return float(view.get("left", -1.0))


func build_controls(box: Control) -> void:
	pad = RaPad.new()
	pad.name = "Pad"
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.accent = game.color if game else Tokens.SECONDARY
	box.add_child(pad)


# ---------------------------------------------------------------- layout

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0b0f24")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var safe := Router.safe_margins()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", int(16 + safe.x))
	m.add_theme_constant_override("margin_right", int(16 + safe.z))
	m.add_theme_constant_override("margin_top", int(12 + safe.y))
	m.add_theme_constant_override("margin_bottom", int(12 + safe.w))
	add_child(m)
	var col := UIKit.vbox(10)
	m.add_child(col)
	var top := UIKit.hbox(10)
	var back := UIKit.icon_button("close", _ask_leave, "IconButton", 84)
	back.name = "LeaveMatch"
	top.add_child(back)
	timer_label = UIKit.label("", "Title", HORIZONTAL_ALIGNMENT_CENTER)
	timer_label.name = "MatchTimer"
	timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(timer_label)
	var emo := UIKit.icon_button("heart", _emote_menu, "IconButton", 84)
	emo.name = "EmoteButton"
	top.add_child(emo)
	col.add_child(top)
	hud_row = UIKit.hbox(6)
	hud_row.name = "Scores"
	col.add_child(hud_row)
	board = Control.new()
	board.name = "Board"
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.clip_contents = true
	board.draw.connect(_draw_board)
	col.add_child(board)
	status = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_CENTER, true)
	status.name = "MatchStatus"
	col.add_child(status)
	var ctl := HBoxContainer.new()
	ctl.name = "Controls"
	ctl.custom_minimum_size = Vector2(0, 300)
	col.add_child(ctl)
	build_controls(ctl)
	_bubbles = Control.new()
	_bubbles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bubbles)


## The square-ish area the board is drawn into, centred.
func board_rect(aspect := 1.0) -> Rect2:
	var s := board.size
	var w := minf(s.x, s.y * aspect)
	var h := w / aspect
	return Rect2((s - Vector2(w, h)) * 0.5, Vector2(w, h))


func _draw_board() -> void:
	var v := current_view()
	if v.is_empty():
		var f := ThemeDB.fallback_font
		board.draw_string(f, Vector2(0, board.size.y * 0.5), tr("Connecting..."), HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 32, Tokens.TEXT_MUTED)
		return
	draw_view(board, board_rect(view_aspect()), v)


func view_aspect() -> float:
	return 1.0


func current_view() -> Dictionary:
	if kind == "realtime":
		return rt.view() if rt else {}
	return sim.view() if sim else {}


func nick_of(uid: String) -> String:
	for p in roster:
		if p["uid"] == uid:
			return str(p["nick"])
	return "Friend"


func slot_of(uid: String) -> int:
	for p in roster:
		if p["uid"] == uid:
			return int(p["slot"])
	return 0


# ---------------------------------------------------------------- loop

func _process(dt: float) -> void:
	_elapsed += dt
	if not ended:
		if kind == "realtime":
			_realtime_step(dt)
		else:
			_race_step(dt)
	_refresh_hud()
	board.queue_redraw()


func _realtime_step(dt: float) -> void:
	if preview:
		var ins := {}
		for b in bots:
			ins[b] = {"q": int(_elapsed * 1000.0), "i": sim.bot_input(b)}
		rt.host_update(dt, my_input(), ins)
		if sim.over:
			_show_result(sim.result())
		return
	var room: Variant = Online.room.room
	if room == null:
		return
	if is_host:
		for p in RaRoom.players(room):
			var uid := str(p["uid"])
			var stale := Online.room.server_now() - float(p["seen"]) > RaRoom.SEEN_MS
			if uid != me and (bool(p["left"]) or stale) and not _gone.has(uid):
				_gone[uid] = true
				sim.remove_player(uid)
		for s in rt.host_update(dt, my_input(), RaRoom.inputs(room)):
			Online.room.send_snap(int(s[0]), str(s[1]))
		if sim.over:
			var r: Dictionary = sim.result()
			Online.room.finish(RaRoom.pack_result(r["winners"], str(r["reason"]), r["scores"]))
			_show_result(r)
		return
	var sn := RaRoom.snap(room)
	if not sn.is_empty() and int(sn.get("t", -1)) != _snap_t:
		_snap_t = int(sn.get("t", -1))
		rt.guest_receive(_snap_t, str(sn.get("s", "")))
	rt.guest_update(dt)
	_send_input(my_input())
	if RaRoom.phase(room) == "done":
		_show_result(RaRoom.result(room))
	elif RaRoom.host_gone(room, Online.room.server_now(), Online.room.last_snap_ms if Online.room.last_snap_ms > 0.0 else Online.room.now_ms() - _elapsed * 1000.0):
		_show_result({"winners": [], "reason": "host_left", "scores": {}})


## Inputs go out when they change, at most every 50 ms (the rules allow 30).
func _send_input(i: String) -> void:
	var now := _elapsed
	if i == _last_sent or now - _sent_at < 0.05:
		return
	_last_sent = i
	_sent_at = now
	Online.room.send_input(i)


# ---------------------------------------------------------------- race games

## Race games step their own sim every frame; progress goes out ~5 a second.
func _race_step(dt: float) -> void:
	sim.race_update(dt, my_input())
	for b in bots:
		bot_sims[b].race_update(dt, bot_sims[b].bot_input(b))
	var others := _race_others()
	sim.apply_others(others)
	if preview:
		for b in bots:
			bot_sims[b].apply_others({me: sim.progress()})
		var fins: Array = []
		if sim.finished_at >= 0.0:
			fins.append([me, sim.finished_at])
		for b in bots:
			if bot_sims[b].finished_at >= 0.0:
				fins.append([b, bot_sims[b].finished_at])
		fins.sort_custom(func(a: Array, c: Array) -> bool: return a[1] < c[1])
		if sim.race_over(others, fins):
			_show_result(sim.race_result(others, fins))
		return
	var room: Variant = Online.room.room
	if room == null:
		return
	if _elapsed - _sent_at >= 0.2:
		_sent_at = _elapsed
		Online.room.send_input(sim.progress())
	if sim.finished_at >= 0.0 and not sim.get_meta("fin_sent", false):
		sim.set_meta("fin_sent", true)
		Online.room.send_finish()
	var fins := RaRoom.finishes(room)
	if RaRoom.phase(room) == "done":
		_show_result(RaRoom.result(room))
		return
	var left := bool(RaRoom.player(room, _other_uid()).get("left", false))
	if sim.race_over(others, fins) or bool(left):
		var r: Dictionary = sim.race_result(others, fins)
		if bool(left) and not sim.out:
			r = {"winners": [me], "reason": "left", "scores": r["scores"]}
		if is_host:
			Online.room.finish(RaRoom.pack_result(r["winners"], str(r["reason"]), r["scores"]))
			_show_result(r)
		else:
			_done_wait += dt
			if _done_wait > RESULT_WAIT_S or bool(RaRoom.player(room, RaRoom.host(room)).get("left", false)):
				_show_result(r)


func _other_uid() -> String:
	for p in roster:
		if p["uid"] != me:
			return str(p["uid"])
	return ""


## The other racers' latest progress strings: {uid: String}.
func _race_others() -> Dictionary:
	var out := {}
	if preview:
		for b in bots:
			out[b] = bot_sims[b].progress()
		return out
	var ins := RaRoom.inputs(Online.room.room)
	for uid in ins.keys():
		if uid != me:
			out[uid] = str(ins[uid]["i"])
	return out


# ---------------------------------------------------------------- HUD, emotes, results

func _refresh_hud() -> void:
	var v := current_view()
	var rows := score_rows(v)
	if hud_row.get_child_count() != rows.size():
		for ch in hud_row.get_children():
			ch.queue_free()
		for r in rows:
			var chip := UIKit.card("Inset")
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var h := UIKit.hbox(6)
			var dot := ColorRect.new()
			dot.color = RaRoom.color(slot_of(str(r["uid"])))
			dot.custom_minimum_size = Vector2(10, 30)
			h.add_child(dot)
			var l := UIKit.label("", "Small")
			l.name = "Val"
			l.clip_text = true
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			chip.add_child(h)
			hud_row.add_child(chip)
	for k in mini(rows.size(), hud_row.get_child_count()):
		var r: Dictionary = rows[k]
		var l := hud_row.get_child(k).find_child("Val", true, false) as Label
		if l:
			var nm := nick_of(str(r["uid"])).get_slice(" ", 1)
			# 5-6 players at 360 px: the colour says who it is, the chip shows the score
			l.text = "%s %s" % [nm.left(7), str(r["score"])] if rows.size() <= 4 else str(r["score"])
			l.modulate.a = 1.0 if bool(r.get("alive", true)) else 0.45
	var tl := time_left(v)
	timer_label.text = "" if tl < 0.0 else "%d:%02d" % [int(tl) / 60, int(tl) % 60]
	var st := status_text(v)
	if not ended:
		status.text = st


func _emote_menu() -> void:
	var m := Modal.new()
	m.title = tr("Say something")
	m.accent = game.color if game else Tokens.PRIMARY
	Router.push_modal(m)
	var row := RaEmote.row(func(i: int):
		m.close()
		_emote(i), 76.0)
	m.content.add_child(row)


func _emote(i: int) -> void:
	_bubble(me, i)
	if not preview:
		Online.room.emote(i)


func _on_emote(uid: String, e: int) -> void:
	_bubble(uid, e)


func _bubble(uid: String, e: int) -> void:
	var em := RaEmote.make(e, 88)
	var k := 0
	for p in roster:
		if p["uid"] == uid:
			break
		k += 1
	var chip := hud_row.get_child(k) as Control if k < hud_row.get_child_count() else null
	var at := (chip.global_position + Vector2(chip.size.x * 0.5 - 44, chip.size.y)) if chip else size * 0.5
	em.position = at
	_bubbles.add_child(em)
	var t := em.create_tween()
	t.tween_property(em, "position:y", at.y + 70, 1.0)
	t.parallel().tween_property(em, "modulate:a", 0.0, 0.8).set_delay(0.8)
	t.tween_callback(em.queue_free)


func _ask_leave() -> void:
	if ended:
		_exit()
		return
	UI.confirm(tr("Leave the match?"), tr("You'll be out of this match.") if not is_host or preview else tr("You're the host: leaving ends the match for everyone."), tr("Leave"), _exit)


func handle_back() -> bool:
	_ask_leave()
	return true


func _exit() -> void:
	if not preview:
		Online.room.set_realtime(false)
		Online.room.leave()
	Router.pop()


## Shows the result once: winners, scores, Play again / Back.
func _show_result(r: Dictionary) -> void:
	if ended:
		return
	ended = true
	result = r
	var winners: Array = r.get("winners", [])
	var reason := str(r.get("reason", ""))
	var players := roster
	if not preview and not _recorded and reason != "host_left":
		_recorded = true
		Online.record_match(gid, players, winners, me)
	if not preview:
		# the match is over: close the live stream (it only reopens for a rematch room)
		Online.room.set_realtime(false)
		if not is_host or kind != "realtime":
			Online.room.disconnect_room()
		else:
			get_tree().create_timer(1.5).timeout.connect(Online.room.disconnect_room) # let the result go out first
	var tie := winners.is_empty() or (winners.size() > 1 and winners.size() == players.size())
	var title := tr("Host left") if reason == "host_left" else (tr("Draw") if tie else (tr("You win!") if winners.has(me) else tr("Good game!")))
	status.text = tr("The host left, so this match has no winner.") if reason == "host_left" else ""
	var m := Modal.new()
	m.name = "ResultModal"
	m.title = title
	m.icon = "trophy"
	m.dismissable = false
	m.accent = game.color if game else Tokens.PRIMARY
	if reason == "host_left":
		m.body_text = tr("The host left, so this match has no winner.")
	m.add_action(tr("Play again"), "PrimaryButton", _again, "play")
	m.add_action(tr("Back"), "Button", _exit, "back")
	Router.push_modal(m)
	var list := UIKit.vbox(6)
	list.name = "ResultList"
	var sc: Dictionary = r.get("scores", {})
	var order := players.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var wa := winners.has(a["uid"])
		var wb := winners.has(b["uid"])
		if wa != wb:
			return wa
		return int(sc.get(a["uid"], 0)) > int(sc.get(b["uid"], 0)))
	for p in order:
		var h := UIKit.hbox(10)
		var dot := ColorRect.new()
		dot.color = RaRoom.color(int(p["slot"]))
		dot.custom_minimum_size = Vector2(12, 34)
		h.add_child(dot)
		var nm := UIKit.label(str(p["nick"]), "Heading" if winners.has(p["uid"]) else "", HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		if winners.has(p["uid"]) and not tie:
			h.add_child(ArcadeIcon.make("trophy", 30, Tokens.ACCENT))
		if sc.has(p["uid"]):
			h.add_child(UIKit.label(str(sc[p["uid"]]), "Heading"))
		list.add_child(h)
	m.content.add_child(list)


## Play again: preview restarts; online, the first phone to ask makes the
## rematch room and points the old one at it, the others follow.
func _again() -> void:
	Router.close_all_modals()
	if preview:
		Router.replace(Router.current_path, Router.params)
		return
	var old: Variant = Online.room.room
	var nxt := str(old.get("next", "")) if old is Dictionary else ""
	var max_n := RaRoom.max_players(old)
	var opt := RaRoom.opt(old)
	Online.room.set_realtime(false)
	if nxt == "":
		var old_code := Online.room.code
		await Online.room.leave()
		var res: Dictionary = await Online.room.create(gid, max_n, Online.nick(), false, opt)
		if res.has("code"):
			var mine := str(res["code"])
			var r := await Online.room.db.request("PUT", "ra_rooms/%s/next" % old_code, mine, true)
			if r["code"] != 200:
				# someone else was quicker: follow them instead
				var other := await Online.room.db.request("GET", "ra_rooms/%s/next" % old_code)
				if other["body"] is String:
					await Online.room.leave()
					await Online.room.join(str(other["body"]), Online.nick(), gid)
			Router.replace(Online.LOBBY, {"game_id": gid, "code": Online.room.code})
			return
		Router.pop()
		return
	await Online.room.leave()
	var j: Dictionary = await Online.room.join(nxt, Online.nick(), gid)
	if j.has("code"):
		Router.replace(Online.LOBBY, {"game_id": gid, "code": Online.room.code})
	else:
		UI.toast(str(j.get("error", "")), "info")
		Router.pop()
