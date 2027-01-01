extends Node
## Online play (autoload "Online"): friends on different phones (or the web
## version) play together through Firebase Realtime Database rooms in the
## shared project gopinath-apps, under the ra_* keys only (see
## firebase/ra.rules.jsonc and README "Online multiplayer"). There is no game server: in
## real-time games the host's phone runs the match (RaRealtime).
##
## Holds this phone's online identity (an anonymous guest, a generated
## nickname), the people it has played with (friends), invites, crews (Bomb
## Maze clans, Block Master teams) and the one RaRoomClient. Nothing here is
## typed by a player: nicknames and crew names are picked from fixed word
## lists, emotes are fixed faces, and there is no chat.
##
## Tests point it at the Firebase emulators with user args:
##   -- online_db=127.0.0.1:9000 online_auth=127.0.0.1:9099 online_ns=demo-retro-arcade-default-rtdb
##      online_guest=user://guest_a.json online_state=user://online_a.json

signal friends_changed
signal crew_changed(game: String)

const STATE_PATH := "user://ra_online.json"
const LOBBY := "res://framework/online/screens/online_lobby_screen.gd"
const HUB := "res://framework/online/screens/online_hub_screen.gd"
const CREW := "res://framework/online/screens/crew_screen.gd"
const EMU_NS := "demo-retro-arcade-default-rtdb"
const MAX_FRIENDS := 30
const INVITE_MAX_AGE_MS := 600000.0 # invites older than 10 minutes are ignored

## Crews: Bomb Maze clans (8) and Block Master teams (10). Points are weekly.
const CREWS := {
	"bomb_maze": {"max": 8, "word": "Clan", "goal": 60, "step": 5, "unit": "points"},
	"block_master": {"max": 10, "word": "Team", "goal": 1000, "step": 400, "unit": "lines"},
}
const CREW_A := ["Rocket", "Turbo", "Cosmic", "Golden", "Electric", "Sunny", "Mighty", "Lucky", "Crystal", "Thunder",
		"Rainbow", "Jolly", "Brave", "Super", "Pixel", "Neon", "Speedy", "Starry", "Happy", "Royal"]
const CREW_B := ["Comets", "Foxes", "Pandas", "Rockets", "Dragons", "Tigers", "Owls", "Stars", "Penguins", "Dolphins",
		"Falcons", "Koalas", "Otters", "Lions", "Robins", "Bears", "Beetles", "Sharks", "Parrots", "Hawks"]

var auth: RaGuestAuth
var room: RaRoomClient
var state := {}
var state_path := STATE_PATH
## A room code to join from a share link (web build: ?room=CODE).
var pending_code := ""
var rng := RandomNumberGenerator.new()
var _flushing := false


func _ready() -> void:
	rng.randomize()
	auth = RaGuestAuth.new()
	auth.name = "GuestAuth"
	add_child(auth)
	room = RaRoomClient.new()
	room.name = "Room"
	add_child(room)
	room.setup(auth)
	configure(OS.get_cmdline_user_args())
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('room') || ''", true)
		pending_code = RaRoom.clean_code(str(q)) if q != null else ""
		# local testing of the web build against the emulators: http://localhost:PORT/?emu=1
		var host: Variant = JavaScriptBridge.eval("(location.hostname === 'localhost' || location.hostname === '127.0.0.1') && new URLSearchParams(location.search).has('emu') ? location.hostname : ''", true)
		if host != null and str(host) != "":
			var dbp: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('emu_db') || '9000'", true)
			var aup: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('emu_auth') || '9099'", true)
			configure(PackedStringArray(["online_db=%s:%s" % [host, dbp], "online_auth=%s:%s" % [host, aup], "online_ns=" + EMU_NS,
					"online_guest=user://emu_guest.json", "online_state=user://emu_online.json"]))
			# debug web builds only: ?emu=1&online_selftest=host|guest[&code=ABCDEF] plays a short
			# snake match through the browser's network stack (checked by a Playwright script)
			var st: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('online_selftest') || ''", true)
			if OS.is_debug_build() and st != null and str(st) != "":
				var cd: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('code') || ''", true)
				_web_selftest.call_deferred(str(st), str(cd))


## Applies emulator / file settings from user args (see the header).
func configure(args: PackedStringArray) -> void:
	var db := ""
	var au := ""
	var ns_name := ""
	for a in args:
		var kv := a.split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"online_db":
				db = kv[1]
			"online_auth":
				au = kv[1]
			"online_ns":
				ns_name = kv[1]
			"online_guest":
				auth.state_path = kv[1]
			"online_state":
				state_path = kv[1]
	if db != "":
		room.db.use_emulator(db, ns_name if ns_name != "" else EMU_NS)
	if au != "":
		auth.use_emulator(au)
	auth.load_state()
	load_state()


func is_emulator() -> bool:
	return room.db.db_url != RaRtdb.LIVE_URL


## Off in the offline tests: nothing touches the network.
func set_offline(off: bool) -> void:
	room.db.enabled = not off
	auth.enabled = not off


func supports(game_id: String) -> bool:
	return RaRoom.supports(game_id)


## The share-link code waiting to be joined (once).
func take_pending() -> String:
	var c := pending_code
	pending_code = ""
	return c


## Opened from a share link: finds the room's game and opens its online
## screen, which joins the room. Does nothing without a pending code.
func open_pending() -> void:
	var c := take_pending()
	if c == "":
		return
	if not await auth.ensure():
		UI.toast("You're offline", "info")
		return
	var pk: Dictionary = await room.peek(c)
	var g := RaRoom.game(pk)
	if not RaRoom.supports(g):
		UI.toast("No room with that code", "info")
		return
	await get_tree().create_timer(0.4).timeout
	Router.goto(HUB, {"game_id": g, "join": c})


# ---------------------------------------------------------------- saved state

static func blank() -> Dictionary:
	return {"nk": {}, "friends": {}, "room": "", "room_at": 0, "played": 0, "won": 0, "crews": {}, "crew_q": {}}


func load_state() -> void:
	state = blank()
	if FileAccess.file_exists(state_path):
		var f := FileAccess.open(state_path, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
		if d is Dictionary:
			state = sanitize(d)
	if not (state["nk"] as Dictionary).has("a"):
		state["nk"] = RaRoom.random_nick(rng)
		save_state()


## Cleans a loaded (possibly hand-edited) online save.
static func sanitize(d: Dictionary) -> Dictionary:
	var out := blank()
	if d.get("nk") is Dictionary and d["nk"].has("a") and d["nk"].has("b"):
		out["nk"] = {"a": clampi(int(d["nk"]["a"]), 0, RaRoom.NICK_A.size() - 1), "b": clampi(int(d["nk"]["b"]), 0, RaRoom.NICK_B.size() - 1)}
	if d.get("friends") is Dictionary:
		for uid in (d["friends"] as Dictionary).keys():
			var f: Variant = d["friends"][uid]
			if not (f is Dictionary) or str(uid).length() > 128:
				continue
			out["friends"][str(uid)] = {"a": clampi(int(f.get("a", 0)), 0, RaRoom.NICK_A.size() - 1),
					"b": clampi(int(f.get("b", 0)), 0, RaRoom.NICK_B.size() - 1),
					"played": maxi(0, int(f.get("played", 0))), "won": maxi(0, int(f.get("won", 0))),
					"lost": maxi(0, int(f.get("lost", 0))), "last": int(f.get("last", 0)),
					"game": str(f.get("game", "")) if RaRoom.supports(str(f.get("game", ""))) else ""}
	out["room"] = RaRoom.clean_code(str(d.get("room", "")))
	out["room_at"] = int(d.get("room_at", 0))
	out["played"] = maxi(0, int(d.get("played", 0)))
	out["won"] = clampi(int(d.get("won", 0)), 0, out["played"])
	if d.get("crews") is Dictionary:
		for g in CREWS.keys():
			var c := RaRoom.clean_code(str(d["crews"].get(g, "")))
			if c != "":
				out["crews"][g] = c
	if d.get("crew_q") is Dictionary:
		for g in CREWS.keys():
			var q: Variant = d["crew_q"].get(g)
			if q is Dictionary:
				out["crew_q"][g] = {"week": str(q.get("week", "")), "p": maxi(0, int(q.get("p", 0))), "sent": maxi(0, int(q.get("sent", 0)))}
	return out


func save_state() -> void:
	var f := FileAccess.open(state_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))


func nick() -> Dictionary:
	return state["nk"]


func nick_text() -> String:
	return RaRoom.nick_text(state["nk"])


## A new generated nickname (the only way to change it).
func reroll_nick() -> void:
	var old: Dictionary = state["nk"]
	var n := old
	while n.hash() == old.hash():
		n = RaRoom.random_nick(rng)
	state["nk"] = n
	save_state()


## The room to offer "Rejoin" for (left mid-game, app closed), or "".
func rejoin_code() -> String:
	var age := Time.get_unix_time_from_system() * 1000.0 - float(state["room_at"])
	return str(state["room"]) if age < RaRoom.ROOM_MS else ""


func remember_room(c: String) -> void:
	state["room"] = c
	state["room_at"] = int(Time.get_unix_time_from_system() * 1000.0) if c != "" else 0
	save_state()


# ---------------------------------------------------------------- friends

## People this phone has played online with, most recent first:
## [{uid, nick, nk, played, won, lost, game}] (won/lost = matches against them).
func friends() -> Array:
	var out: Array = []
	for uid in (state["friends"] as Dictionary).keys():
		var f: Dictionary = state["friends"][uid]
		out.append({"uid": uid, "nick": RaRoom.nick_text(f), "nk": {"a": f["a"], "b": f["b"]},
				"played": int(f["played"]), "won": int(f["won"]), "lost": int(f["lost"]), "last": int(f["last"]), "game": str(f.get("game", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["last"]) > int(b["last"]) or (int(a["last"]) == int(b["last"]) and str(a["nick"]) < str(b["nick"])))
	return out


func forget_friend(uid: String) -> void:
	(state["friends"] as Dictionary).erase(uid)
	save_state()
	friends_changed.emit()


## Records a finished online match once: everyone in it becomes a friend.
## players: RaRoom.players(room); winners: [uid]. Returns true if I won.
func record_match(game_id: String, players: Array, winners: Array, me: String) -> bool:
	var i_won := winners.has(me)
	var now := int(Time.get_unix_time_from_system())
	for p in players:
		var uid := str(p["uid"])
		if uid == me:
			continue
		var f: Dictionary = state["friends"].get(uid, {"a": 0, "b": 0, "played": 0, "won": 0, "lost": 0, "last": 0, "game": ""})
		var nk: Dictionary = p.get("nk", {}) if p.get("nk") is Dictionary else {}
		f["a"] = clampi(int(nk.get("a", f["a"])), 0, RaRoom.NICK_A.size() - 1)
		f["b"] = clampi(int(nk.get("b", f["b"])), 0, RaRoom.NICK_B.size() - 1)
		f["played"] = int(f["played"]) + 1
		if i_won and not winners.has(uid):
			f["won"] = int(f["won"]) + 1
		elif winners.has(uid) and not i_won:
			f["lost"] = int(f["lost"]) + 1
		f["last"] = now
		f["game"] = game_id
		state["friends"][uid] = f
	var fr := friends()
	for k in range(MAX_FRIENDS, fr.size()):
		(state["friends"] as Dictionary).erase(fr[k]["uid"])
	state["played"] = int(state["played"]) + 1
	if i_won:
		state["won"] = int(state["won"]) + 1
	save_state()
	# Bomb Maze clans earn weekly points from online matches: 1 for playing, 3 more for a win.
	if game_id == "bomb_maze" and crew_id(game_id) != "":
		crew_add(game_id, 1 + (3 if i_won else 0))
	friends_changed.emit()
	return i_won


# ---------------------------------------------------------------- invites

## Asks a friend to join the room this phone is in (lobby only).
func invite(friend_uid: String) -> bool:
	if not room.is_open():
		return false
	var r := await room.db.request("PUT", "ra_inbox/%s/%s" % [friend_uid, auth.uid()],
			{"code": room.code, "game": RaRoom.game(room.room), "nk": nick(), "at": RaRtdb.now_value()}, true)
	return r["code"] == 200


## Invites waiting for this phone: [{from, nick, code, game}] (recent ones only).
func invites() -> Array:
	if not await auth.ensure():
		return []
	var r := await room.db.request("GET", "ra_inbox/" + auth.uid())
	var out: Array = []
	if r["code"] != 200 or not (r["body"] is Dictionary):
		return out
	var now := room.server_now()
	for from in (r["body"] as Dictionary).keys():
		var v: Variant = r["body"][from]
		if not (v is Dictionary):
			continue
		if now - float(v.get("at", 0)) > INVITE_MAX_AGE_MS:
			room.db.request("DELETE", "ra_inbox/%s/%s" % [auth.uid(), from], null, true)
			continue
		out.append({"from": str(from), "nick": RaRoom.nick_text(v.get("nk")), "code": RaRoom.clean_code(str(v.get("code", ""))), "game": str(v.get("game", ""))})
	return out


func clear_invite(from: String) -> void:
	await room.db.request("DELETE", "ra_inbox/%s/%s" % [auth.uid(), from], null, true)


# ---------------------------------------------------------------- crews (clans / teams)

static func crew_name(nm: Variant) -> String:
	if not (nm is Dictionary):
		return "Crew"
	return "%s %s" % [CREW_A[clampi(int(nm.get("a", 0)), 0, CREW_A.size() - 1)], CREW_B[clampi(int(nm.get("b", 0)), 0, CREW_B.size() - 1)]]


static func week_key() -> String:
	return str(WeekClock.iso_week(WeekClock.today()).key)


func crew_id(game_id: String) -> String:
	return str(state["crews"].get(game_id, ""))


func _crew_path(game_id: String, id: String) -> String:
	return "ra_crews/%s/%s" % [game_id, id]


## Makes a new crew (generated name) and joins it. {id} or {error}.
func crew_create(game_id: String) -> Dictionary:
	if not CREWS.has(game_id):
		return {"error": "No crews in this game"}
	if not await auth.ensure():
		return {"error": "You're offline"}
	for attempt in 6:
		var id := RaRoom.new_code(rng)
		var cur := await room.db.request("GET", _crew_path(game_id, id) + "/owner")
		if cur["code"] == 0:
			return {"error": "You're offline"}
		if cur["body"] != null:
			continue
		var body := {"nm": {"a": rng.randi() % CREW_A.size(), "b": rng.randi() % CREW_B.size()}, "owner": auth.uid(),
				"max": int(CREWS[game_id]["max"]), "created": RaRtdb.now_value(),
				"seats": {"0": auth.uid()}, "members": {auth.uid(): {"nk": nick(), "seat": 0}}}
		var r := await room.db.request("PUT", _crew_path(game_id, id), body, true)
		if r["code"] == 200:
			state["crews"][game_id] = id
			save_state()
			crew_changed.emit(game_id)
			return {"id": id}
	return {"error": "Couldn't make one, try again"}


## Joins a crew by its code. {id} or {error}.
func crew_join(game_id: String, raw: String) -> Dictionary:
	var id := RaRoom.clean_code(raw)
	if id == "":
		return {"error": "Codes have 6 letters"}
	if not await auth.ensure():
		return {"error": "You're offline"}
	var c := await crew_load(game_id, id)
	if c.is_empty():
		return {"error": "No %s with that code" % str(CREWS[game_id]["word"]).to_lower()}
	if (c["members"] as Dictionary).has(auth.uid()):
		state["crews"][game_id] = id
		save_state()
		return {"id": id}
	var seat := crew_free_seat(c)
	if seat < 0:
		return {"error": "That %s is full" % str(CREWS[game_id]["word"]).to_lower()}
	if crew_id(game_id) != "":
		await crew_leave(game_id)
	var upd := {"seats/%d" % seat: auth.uid(), "members/" + auth.uid(): {"nk": nick(), "seat": seat}}
	var w := await room.db.request("PATCH", _crew_path(game_id, id), upd, true)
	if w["code"] != 200:
		return {"error": "Couldn't join, try again"}
	state["crews"][game_id] = id
	save_state()
	crew_changed.emit(game_id)
	return {"id": id}


static func crew_free_seat(c: Dictionary) -> int:
	var seats: Dictionary = c.get("seats", {}) if c.get("seats") is Dictionary else {}
	for i in int(c.get("max", 8)):
		if not seats.has(str(i)):
			return i
	return -1


func crew_leave(game_id: String) -> void:
	var id := crew_id(game_id)
	if id == "":
		return
	var c := await crew_load(game_id, id)
	var mine: Dictionary = c.get("members", {}).get(auth.uid(), {}) if c.get("members") is Dictionary else {}
	if not mine.is_empty():
		await room.db.request("PATCH", _crew_path(game_id, id), {"seats/%d" % int(mine.get("seat", 0)): null, "members/" + auth.uid(): null}, true)
	state["crews"].erase(game_id)
	state["crew_q"].erase(game_id)
	save_state()
	crew_changed.emit(game_id)


## A crew as stored, normalized: {id, name, nm, owner, max, members: {uid: {nk, seat}}, seats}. {} if none.
func crew_load(game_id: String, id: String) -> Dictionary:
	var r := await room.db.request("GET", _crew_path(game_id, id))
	if r["code"] != 200 or not (r["body"] is Dictionary) or not r["body"].has("owner"):
		return {}
	var c: Dictionary = r["body"]
	c["id"] = id
	c["name"] = crew_name(c.get("nm"))
	if not (c.get("members") is Dictionary):
		c["members"] = {}
	return c


## This week's points of every crew of a game: {crew id: {uid: points}}.
func crew_week(game_id: String, week := "") -> Dictionary:
	if week == "":
		week = week_key()
	var r := await room.db.request("GET", "ra_crewpts/%s/%s" % [game_id, week])
	var out := {}
	if r["code"] != 200 or not (r["body"] is Dictionary):
		return out
	for cid in r["body"].keys():
		var m: Variant = r["body"][cid]
		if not (m is Dictionary):
			continue
		out[str(cid)] = {}
		for uid in m.keys():
			out[str(cid)][str(uid)] = int(m[uid].get("p", 0)) if m[uid] is Dictionary else 0
	return out


## Crew board rows from crew_week(): [{id, total, members}], best first.
static func crew_board(week: Dictionary) -> Array:
	var rows: Array = []
	for cid in week.keys():
		var total := 0
		for uid in week[cid].keys():
			total += int(week[cid][uid])
		rows.append({"id": cid, "total": total, "members": (week[cid] as Dictionary).size()})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["total"] > b["total"] or (a["total"] == b["total"] and a["id"] < b["id"]))
	return rows


## Adds points to my weekly crew total (kept on this phone, sent in steps the
## rules allow; offline points wait for the next try). Returns the new total.
func crew_add(game_id: String, pts: int) -> int:
	if crew_id(game_id) == "" or pts <= 0:
		return 0
	var wk := week_key()
	var q: Dictionary = state["crew_q"].get(game_id, {"week": wk, "p": 0, "sent": 0})
	if str(q["week"]) != wk:
		q = {"week": wk, "p": 0, "sent": 0}
	q["p"] = int(q["p"]) + pts
	state["crew_q"][game_id] = q
	save_state()
	crew_flush(game_id)
	return int(q["p"])


## My points this week (counted on this phone).
func crew_mine(game_id: String) -> int:
	var q: Dictionary = state["crew_q"].get(game_id, {})
	return int(q.get("p", 0)) if str(q.get("week", "")) == week_key() else 0


## Sends unsent crew points (one step per call; the rules cap each step).
func crew_flush(game_id: String) -> bool:
	if _flushing or crew_id(game_id) == "":
		return false
	var q: Dictionary = state["crew_q"].get(game_id, {})
	if q.is_empty() or int(q["p"]) <= int(q["sent"]):
		return true
	_flushing = true
	var step := int(CREWS[game_id]["step"])
	var target := mini(int(q["p"]), int(q["sent"]) + step)
	var r := await room.db.request("PUT", "ra_crewpts/%s/%s/%s/%s" % [game_id, q["week"], crew_id(game_id), auth.uid()], {"p": target, "at": RaRtdb.now_value()}, true)
	_flushing = false
	if r["code"] == 200:
		q["sent"] = target
		save_state()
		return true
	return false


func crew_emote(game_id: String, e: int) -> bool:
	var id := crew_id(game_id)
	if id == "":
		return false
	var r := await room.db.request("PUT", _crew_path(game_id, id) + "/emo/" + auth.uid(), {"e": clampi(e, 0, RaRoom.EMOTES.size() - 1), "at": RaRtdb.now_value()}, true)
	return r["code"] == 200


## Crews of a game with a free seat, for quick join: [{id, name, n, max}].
func crew_open(game_id: String) -> Array:
	var r := await room.db.request("GET", "ra_crews/" + game_id)
	var out: Array = []
	if r["code"] != 200 or not (r["body"] is Dictionary):
		return out
	for cid in r["body"].keys():
		var c: Variant = r["body"][cid]
		if not (c is Dictionary):
			continue
		var n: int = (c.get("members", {}) as Dictionary).size() if c.get("members") is Dictionary else 0
		if n < int(c.get("max", 8)) and n > 0:
			out.append({"id": str(cid), "name": crew_name(c.get("nm")), "n": n, "max": int(c.get("max", 8))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["n"] > b["n"] or (a["n"] == b["n"] and a["id"] < b["id"]))
	return out


# ---------------------------------------------------------------- web self test (debug builds)

func _js_set(k: String, v: Variant) -> void:
	JavaScriptBridge.eval("window.raOnline = window.raOnline || {}; window.raOnline[%s] = %s;" % [JSON.stringify(k), JSON.stringify(v)], true)


func _web_selftest(role: String, code: String) -> void:
	auth.forget()
	await get_tree().create_timer(4.0).timeout
	var game := "snake_evolution"
	if role == "host":
		var r: Dictionary = await room.create(game, 2, nick(), false)
		_js_set("code", str(r.get("code", "")))
		_js_set("error", str(r.get("error", "")))
		while room.room == null or RaRoom.present(room.room).size() < 2:
			await get_tree().create_timer(0.2).timeout
		await get_tree().create_timer(0.5).timeout
		await room.start()
	else:
		var j: Dictionary = await room.join(code, nick(), game)
		_js_set("joined", str(j))
	while room.room == null or RaRoom.phase(room.room) != "play":
		await get_tree().create_timer(0.1).timeout
	Router.goto(str(RaRoom.cfg(game)["screen"]), {"game_id": game, "code": room.code, "round_ticks": 160})
	await get_tree().create_timer(1.0).timeout
	var scr = get_tree().current_scene
	_js_set("playing", true)
	while scr and not scr.ended:
		await get_tree().create_timer(0.3).timeout
		if scr.pad:
			scr.pad.press_dir(randi_range(1, 4))
			scr.pad.release_dir()
		_js_set("mode", room.db.mode())
	_js_set("result", {"reason": str(scr.result.get("reason", "")), "winners": scr.result.get("winners", []), "mode": room.db.mode(),
			"snaps": scr.rt.snaps_out if role == "host" else scr.rt.snaps_in, "bytes_in": room.db.bytes_in, "bytes_out": room.db.bytes_out,
			"writer_sent": room.writer.sent, "writer_failed": room.writer.failed})
