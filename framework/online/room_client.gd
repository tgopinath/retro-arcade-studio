class_name RaRoomClient
extends Node
## One phone's connection to one online room (ra_rooms/{CODE}): creating,
## joining, quick-match listing, starting, snapshots (host) and inputs
## (players), emotes, finishing, leaving, a heartbeat, and a live copy of the
## room (one event stream, polling as a fallback). The stream is open only
## while this phone is in a room and closed again when it leaves.
## Rules of the room live in RaRoom; the per-game matches in games/*/online/.

signal updated(room: Variant)
signal emoted(uid: String, e: int)

const HEARTBEAT_S := 8.0
const ROOT := "ra_rooms"
const OPEN := "ra_open"

var auth: RaGuestAuth
var db: RaRtdb
var writer: RaFastWriter
var code := ""
var room: Variant = null
var server_offset_ms := 0.0 # server clock minus this phone's clock
var last_snap_ms := 0.0      # local time the latest snapshot arrived
var _last_snap_t := -1
var _hb := 0.0
var _seen_emo := {}
var _in_q := 0
var _listed := false
var _listed_n := 0
var rng := RandomNumberGenerator.new()


func setup(a: RaGuestAuth) -> void:
	auth = a
	db = RaRtdb.new()
	db.name = "Rtdb"
	db.auth = a
	add_child(db)
	db.changed.connect(_on_changed)
	writer = RaFastWriter.new()
	writer.name = "Writer"
	writer.setup(db)
	add_child(writer)
	rng.randomize()


func me() -> String:
	return auth.uid() if auth else ""


func now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func server_now() -> float:
	return now_ms() + server_offset_ms


func is_open() -> bool:
	return code != ""


func is_host() -> bool:
	return room != null and RaRoom.host(room) == me()


func path(sub: String = "") -> String:
	return ROOT + "/" + code + ("" if sub == "" else "/" + sub)


## Creates a room for `game` and opens it. pub: listed for quick match.
## Returns {code} or {error}.
func create(game: String, max_players: int, nk: Dictionary, pub: bool, opt := 0) -> Dictionary:
	var c := RaRoom.cfg(game)
	if c.is_empty():
		return {"error": "This game has no online play"}
	if not await auth.ensure():
		return {"error": "You're offline"}
	await _sync_clock()
	var sizes: Array = c["sizes"]
	if not sizes.has(max_players):
		max_players = int(sizes[-1])
	for attempt in 6:
		var cd := RaRoom.new_code(rng)
		var cur := await db.request("GET", "%s/%s/meta" % [ROOT, cd])
		if cur["code"] == 0:
			return {"error": "You're offline"}
		if cur["body"] is Dictionary and not RaRoom.expired({"meta": cur["body"]}, server_now()):
			continue # taken: try another code
		var body := {
			"meta": {"game": game, "host": me(), "max": max_players, "seed": rng.randi() % 1000000, "opt": clampi(opt, 0, 1),
					"pub": pub, "created": RaRtdb.now_value(), "expires": int(server_now() + RaRoom.ROOM_MS)},
			"slots": {"0": me()},
			"players": {me(): {"slot": 0, "nk": nk, "seen": RaRtdb.now_value()}},
			"state": {"phase": "lobby"},
		}
		var r := await db.request("PUT", "%s/%s" % [ROOT, cd], body, true)
		if r["code"] == 200:
			open(cd)
			if pub:
				await publish_open(1)
			return {"code": cd}
		if r["code"] == 0:
			return {"error": "You're offline"}
	return {"error": "Couldn't make a room, try again"}


## Looks at a room before joining: {meta, slots, state} (or {} if none).
func peek(c: String) -> Dictionary:
	var peek := {}
	for part in ["meta", "slots", "state"]:
		var r := await db.request("GET", "%s/%s/%s" % [ROOT, c, part])
		if r["code"] == 0:
			return {"offline": true}
		if r["body"] is Dictionary:
			peek[part] = r["body"]
	return peek


## Joins a room by code (or comes back to one this phone is in).
## want_game: refuse codes of other games ("" = any). Returns {code, game} or {error}.
func join(c: String, nk: Dictionary, want_game := "") -> Dictionary:
	c = RaRoom.clean_code(c)
	if c == "":
		return {"error": "Codes have 6 letters"}
	if not await auth.ensure():
		return {"error": "You're offline"}
	await _sync_clock()
	for attempt in 4:
		var pk := await peek(c)
		if pk.has("offline"):
			return {"error": "You're offline"}
		var mine := await db.request("GET", "%s/%s/players/%s" % [ROOT, c, me()])
		if mine["code"] == 200 and mine["body"] is Dictionary:
			pk["players"] = {me(): mine["body"]}
		var err := RaRoom.join_error(pk, me(), server_now(), want_game)
		if err != "":
			return {"error": err}
		if RaRoom.is_member(pk, me()):
			open(c)
			return {"code": c, "game": RaRoom.game(pk)}
		var slot := RaRoom.free_slot(pk)
		var upd := {"slots/%d" % slot: me(), "players/" + me(): {"slot": slot, "nk": nk, "seen": RaRtdb.now_value()}}
		var w := await db.request("PATCH", "%s/%s" % [ROOT, c], upd, true)
		if w["code"] == 200:
			open(c)
			return {"code": c, "game": RaRoom.game(pk)}
		if w["code"] == 0:
			return {"error": "You're offline"}
		# someone took that seat a moment ago: look again
	return {"error": "That room is full"}


## Open rooms of a game for quick match: [{code, n, max, nick}].
func list_open(game: String) -> Array:
	if not await auth.ensure():
		return []
	await _sync_clock()
	var r := await db.request("GET", "%s/%s" % [OPEN, game])
	if r["code"] != 200:
		return []
	return RaRoom.open_rooms(r["body"], server_now())


## Host: (re)announces the room in the quick-match list with n players.
func publish_open(n: int) -> void:
	if room != null and not bool(RaRoom.meta(room).get("pub", false)):
		return
	_listed = true
	_listed_n = n
	var game := RaRoom.game(room) if room != null else ""
	if game == "":
		var m := await db.request("GET", path("meta"))
		game = str(m["body"].get("game", "")) if m["body"] is Dictionary else ""
	if game == "":
		return
	var nk: Dictionary = Online.nick() if Online else {"a": 0, "b": 0}
	var mx := RaRoom.max_players(room) if room != null else 2
	await db.request("PUT", "%s/%s/%s" % [OPEN, game, code], {"n": n, "max": mx, "nk": nk, "at": RaRtdb.now_value()}, true)


func unlist() -> void:
	if not _listed or code == "":
		return
	_listed = false
	var game := RaRoom.game(room)
	if game != "":
		await db.request("DELETE", "%s/%s/%s" % [OPEN, game, code], null, true)


func open(c: String) -> void:
	code = c
	room = null
	_seen_emo.clear()
	_hb = 0.0
	_in_q = int(Time.get_unix_time_from_system() * 10.0) # increasing across reconnects
	_last_snap_t = -1
	last_snap_ms = 0.0
	db.poll_seconds = RaRtdb.POLL_SECONDS
	db.listen(path())
	if Online:
		Online.remember_room(c)


## Host only: everyone in the lobby now plays.
func start() -> bool:
	if not RaRoom.can_start(room, me()):
		return false
	var r := await db.request("PUT", path("state"), {"phase": "play", "startAt": RaRtdb.now_value()}, true)
	if r["code"] == 200:
		await unlist()
		db.refresh()
	return r["code"] == 200


## Host: the newest snapshot (tick t, encoded state s). Latest wins.
func send_snap(t: int, s: String) -> void:
	writer.put(path("snap"), {"t": t, "s": s, "at": RaRtdb.now_value()})


## This phone's input / progress (string up to 64 chars). Latest wins; the
## sequence number only grows, so the receiver can drop stale ones.
func send_input(i: String) -> void:
	_in_q += 1
	writer.put(path("in/" + me()), {"q": _in_q, "i": i.left(64), "at": RaRtdb.now_value()})


## Race games: this phone reached the finish (server time decides who was first).
func send_finish() -> bool:
	var r := await db.request("PUT", path("fin/" + me()), RaRtdb.now_value(), true)
	return r["code"] == 200


## Host: the match is over with this result (RaRoom.pack_result).
func finish(res: Dictionary) -> bool:
	var r := await db.request("PATCH", path("state"), {"phase": "done", "res": res}, true)
	if r["code"] == 200:
		db.refresh()
	return r["code"] == 200


func emote(e: int) -> bool:
	var r := await db.request("PUT", path("emo/" + me()), {"e": clampi(e, 0, RaRoom.EMOTES.size() - 1), "at": RaRtdb.now_value()}, true)
	return r["code"] == 200


## Points everyone at a rematch room. False if someone else set one first.
func set_next(next_code: String) -> bool:
	var r := await db.request("PUT", path("next"), next_code, true)
	return r["code"] == 200


## A real-time match is on: poll fast if the stream isn't available.
func set_realtime(on: bool) -> void:
	db.poll_seconds = RaRtdb.FAST_POLL_SECONDS if on else RaRtdb.POLL_SECONDS


## Leaves for good (the stream closes; the others see "left").
func leave() -> void:
	if code == "":
		return
	var c := code
	var was_host := is_host()
	if was_host:
		await unlist()
	code = ""
	writer.close()
	db.close()
	room = null
	if Online:
		Online.remember_room("")
	await db.request("PUT", "%s/%s/players/%s/left" % [ROOT, c, me()], true, true)


## Stops listening without leaving (app in the background, a test dropping
## the connection). open() again to come back.
func disconnect_room() -> void:
	writer.close()
	db.close()


func heartbeat() -> void:
	if code == "":
		return
	var t0 := now_ms()
	var r := await db.request("PUT", path("players/%s/seen" % me()), RaRtdb.now_value())
	if r["code"] == 200 and (r["body"] is float or r["body"] is int):
		server_offset_ms = float(r["body"]) - (t0 + now_ms()) * 0.5
	# keep the quick-match entry fresh while waiting in a public lobby
	if is_host() and RaRoom.phase(room) == "lobby" and bool(RaRoom.meta(room).get("pub", false)):
		var n := RaRoom.present(room).size()
		if n < RaRoom.max_players(room):
			publish_open(n)
		elif _listed:
			unlist()


## Learns the server clock once (a write of the server timestamp to our own
## spot in ra_clock, echoed back), so expiry checks don't trust the phone clock.
func _sync_clock() -> void:
	if server_offset_ms != 0.0 or me() == "":
		return
	var t0 := now_ms()
	var r := await db.request("PUT", "ra_clock/" + me(), RaRtdb.now_value())
	if r["code"] == 200 and (r["body"] is float or r["body"] is int):
		server_offset_ms = float(r["body"]) - (t0 + now_ms()) * 0.5


func _process(delta: float) -> void:
	if code == "":
		return
	_hb -= delta
	if _hb <= 0.0:
		_hb = HEARTBEAT_S
		heartbeat()


func _on_changed(p: String, data: Variant) -> void:
	if p != path():
		return
	var had_room := room != null
	room = data
	var sn := RaRoom.snap(data)
	if not sn.is_empty() and int(sn.get("t", -1)) != _last_snap_t:
		_last_snap_t = int(sn.get("t", -1))
		last_snap_ms = now_ms()
	# emotes: show the ones that arrive while we're here, not old ones on (re)joining
	var ed: Dictionary = data.get("emo", {}) if data is Dictionary and data.get("emo") is Dictionary else {}
	for uid in ed.keys():
		var at := float(ed[uid].get("at", 0)) if ed[uid] is Dictionary else 0.0
		if had_room and float(_seen_emo.get(uid, -1.0)) != at and str(uid) != me():
			emoted.emit(str(uid), int(ed[uid].get("e", 0)))
		_seen_emo[uid] = at
	updated.emit(room)
