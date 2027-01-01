class_name RaRoom
extends RefCounted
## Pure rules of an online room as Firebase holds it (ra_rooms/{CODE}, see
## firebase/ra.rules.jsonc and README "Online multiplayer"). No nodes, no network: the
## screens, RaRoomClient and the tests all read rooms through this.
##
##   meta    {game, host, max, seed, opt, pub, created, expires}
##   slots   {"0": uid, ...}        seats, write-once (caps the room)
##   players {uid: {slot, nk: {a, b}, seen, left}}
##   state   {phase: lobby|play|done, startAt, res: {w, r, s}}   host only
##   snap    {t, s, at}             host's compact snapshot (real-time games)
##   in      {uid: {q, i, at}}      each player's own input / progress slot
##   emo     {uid: {e, at}}         fixed emotes, no chat
##   fin     {uid: server time}     race finishes (Highway, Brick versus)
##   next    "CODE"                 the rematch room

const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ" # no I or O (look like 1 and 0)
const CODE_LEN := 6
const ROOM_MS := 7200000.0     # rooms expire after 2 hours
const OPEN_FRESH_MS := 60000.0 # quick-match entries older than this are hidden
const SEEN_MS := 30000.0       # no heartbeat for this long = away
const HOST_SILENT_MS := 6000.0 # no snapshot for this long in a real-time match = host gone
const SHARE_BASE := "https://retro-arcade-studio.vercel.app/"

## Per game: player counts, whether the host simulates (real-time) or each
## phone plays its own seeded run (race), and the options ("opt") offered.
const GAMES := {
	"snake_evolution": {"min": 2, "max": 6, "kind": "realtime", "sizes": [2, 3, 4, 5, 6], "screen": "res://games/snake_evolution/online/snake_arena_screen.gd"},
	"tank_battle": {"min": 2, "max": 4, "kind": "realtime", "sizes": [2, 4], "screen": "res://games/tank_battle/online/tank_pvp_screen.gd"},
	"bomb_maze": {"min": 2, "max": 4, "kind": "realtime", "sizes": [2, 3, 4], "screen": "res://games/bomb_maze/online/bomb_online_screen.gd"},
	"retro_highway": {"min": 2, "max": 2, "kind": "race", "sizes": [2], "screen": "res://games/retro_highway/online/highway_duel_screen.gd"},
	"brick_breaker": {"min": 2, "max": 2, "kind": "race", "sizes": [2], "screen": "res://games/brick_breaker/online/brick_versus_screen.gd"},
}

## Fixed emotes (drawn by RaEmote), never typed text.
const EMOTES := ["smile", "laugh", "wow", "oops", "heart", "star"]

## Generated nicknames (adjective + animal, never typed): kid-safe by design.
## Stored as two indexes, so nothing but these words can ever be shown.
const NICK_A := ["Brave", "Happy", "Sunny", "Lucky", "Swift", "Jolly", "Calm", "Bold", "Clever", "Cosy",
		"Merry", "Zippy", "Gentle", "Bright", "Bouncy", "Kind", "Quick", "Silly", "Proud", "Fuzzy",
		"Tiny", "Mighty", "Cheery", "Dizzy", "Plucky", "Sparky", "Snug", "Breezy", "Peppy", "Witty"]
const NICK_B := ["Otter", "Parrot", "Panda", "Tiger", "Koala", "Dolphin", "Rabbit", "Turtle", "Kitten", "Puppy",
		"Peacock", "Bunny", "Puffin", "Wombat", "Monkey", "Owl", "Fox", "Penguin", "Gecko", "Hippo",
		"Lemur", "Zebra", "Llama", "Robin", "Badger", "Beaver", "Camel", "Goat", "Myna", "Sparrow"]
## Player colours by seat.
const COLORS := [Color("#ff5a7a"), Color("#3ad1c8"), Color("#ffc93c"), Color("#b46cff"), Color("#5ee38a"), Color("#ff8f4a")]


static func cfg(game: String) -> Dictionary:
	return GAMES.get(game, {})


static func supports(game: String) -> bool:
	return GAMES.has(game)


static func new_code(rng: RandomNumberGenerator) -> String:
	var s := ""
	for i in CODE_LEN:
		s += CODE_CHARS[rng.randi() % CODE_CHARS.length()]
	return s


## Upper-cases and keeps only code letters; "" if it can't be a room code.
static func clean_code(raw: String) -> String:
	var s := ""
	for ch in raw.strip_edges().to_upper():
		if CODE_CHARS.contains(ch):
			s += ch
	return s if s.length() == CODE_LEN else ""


## The code from a share link (".../?room=ABCDEF") or a typed code.
static func code_from_link(text: String) -> String:
	var i := text.find("room=")
	if i >= 0:
		return clean_code(text.substr(i + 5, CODE_LEN))
	return clean_code(text)


static func share_link(code: String) -> String:
	return "%s?room=%s" % [SHARE_BASE, code]


static func random_nick(rng: RandomNumberGenerator) -> Dictionary:
	return {"a": rng.randi() % NICK_A.size(), "b": rng.randi() % NICK_B.size()}


static func nick_text(nk: Variant) -> String:
	if not (nk is Dictionary):
		return "Friend"
	var a := clampi(int(nk.get("a", 0)), 0, NICK_A.size() - 1)
	var b := clampi(int(nk.get("b", 0)), 0, NICK_B.size() - 1)
	return "%s %s" % [NICK_A[a], NICK_B[b]]


static func color(slot: int) -> Color:
	return COLORS[posmod(slot, COLORS.size())]


# ---------------------------------------------------------------- reading a room

static func _d(room: Variant, key: String) -> Dictionary:
	if room is Dictionary and room.get(key) is Dictionary:
		return room[key]
	return {}


static func meta(room: Variant) -> Dictionary:
	return _d(room, "meta")


static func state(room: Variant) -> Dictionary:
	return _d(room, "state")


static func phase(room: Variant) -> String:
	return str(state(room).get("phase", ""))


static func game(room: Variant) -> String:
	return str(meta(room).get("game", ""))


static func host(room: Variant) -> String:
	return str(meta(room).get("host", ""))


static func seed_of(room: Variant) -> int:
	return int(meta(room).get("seed", 0))


static func opt(room: Variant) -> int:
	return int(meta(room).get("opt", 0))


static func max_players(room: Variant) -> int:
	var c := cfg(game(room))
	return clampi(int(meta(room).get("max", 2)), int(c.get("min", 2)), int(c.get("max", 2)))


static func is_member(room: Variant, uid: String) -> bool:
	return _d(room, "players").has(uid)


## Players in seat order: [{uid, slot, nick, nk, left, seen, team}].
static func players(room: Variant) -> Array:
	var out: Array = []
	var ps := _d(room, "players")
	var teams := opt(room) == 1
	for uid in ps.keys():
		var p: Variant = ps[uid]
		if not (p is Dictionary):
			continue
		var slot := int(p.get("slot", 0))
		out.append({"uid": str(uid), "slot": slot, "nick": nick_text(p.get("nk")), "nk": p.get("nk", {}),
				"left": bool(p.get("left", false)), "seen": float(p.get("seen", 0)), "team": slot % 2 if teams else slot})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	return out


static func player(room: Variant, uid: String) -> Dictionary:
	for p in players(room):
		if p["uid"] == uid:
			return p
	return {}


## Players still in the room (not left).
static func present(room: Variant) -> Array:
	return players(room).filter(func(p: Dictionary) -> bool: return not bool(p["left"]))


## First free seat below the room's size, or -1 when full.
static func free_slot(room: Variant) -> int:
	var sl := _d(room, "slots")
	for i in max_players(room):
		if not sl.has(str(i)):
			return i
	return -1


static func expired(room: Variant, now_ms: float) -> bool:
	return float(meta(room).get("expires", 0)) < now_ms


## Why this phone can't join (or "" if it can). A member coming back is fine.
static func join_error(room: Variant, uid: String, now_ms: float, want_game := "") -> String:
	if not (room is Dictionary) or meta(room).is_empty():
		return "No room with that code"
	if expired(room, now_ms):
		return "That room has closed"
	if want_game != "" and game(room) != want_game:
		return "That code is for another game"
	if is_member(room, uid) and not bool(player(room, uid).get("left", false)):
		return ""
	if phase(room) != "lobby":
		return "That game has already started"
	if free_slot(room) < 0:
		return "That room is full"
	return ""


static func can_start(room: Variant, uid: String) -> bool:
	if phase(room) != "lobby" or host(room) != uid:
		return false
	var n := present(room).size()
	var c := cfg(game(room))
	if n < int(c.get("min", 2)):
		return false
	if opt(room) == 1: # teams: even numbers only (1v1 or 2v2)
		return n % 2 == 0
	return true


## The host left the room, or (in a real-time match) went silent.
static func host_gone(room: Variant, now_ms: float, last_snap_ms: float) -> bool:
	var h := player(room, host(room))
	if h.is_empty() or bool(h["left"]):
		return true
	if phase(room) == "play" and str(cfg(game(room)).get("kind", "")) == "realtime" and last_snap_ms > 0.0:
		return now_ms - last_snap_ms > HOST_SILENT_MS
	return false


## Latest input of each player: {uid: {q, i}}.
static func inputs(room: Variant) -> Dictionary:
	var out := {}
	var d := _d(room, "in")
	for uid in d.keys():
		if d[uid] is Dictionary:
			out[str(uid)] = {"q": int(d[uid].get("q", 0)), "i": str(d[uid].get("i", ""))}
	return out


static func snap(room: Variant) -> Dictionary:
	return _d(room, "snap")


## Finish times of a race: [[uid, server ms], ...] earliest first.
static func finishes(room: Variant) -> Array:
	var d := _d(room, "fin")
	var out: Array = []
	for uid in d.keys():
		out.append([str(uid), float(d[uid])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] or (a[1] == b[1] and a[0] < b[0]))
	return out


## The result the host wrote: {winners: [uid], reason, scores: {uid: int}}.
static func result(room: Variant) -> Dictionary:
	var r: Dictionary = state(room).get("res", {}) if state(room).get("res") is Dictionary else {}
	var w: Array = []
	for u in str(r.get("w", "")).split(",", false):
		w.append(u)
	var sc := {}
	for kv in str(r.get("s", "")).split(",", false):
		var p := kv.split(":")
		if p.size() == 2:
			sc[p[0]] = int(p[1])
	return {"winners": w, "reason": str(r.get("r", "")), "scores": sc}


## Packs a result for state/res.
static func pack_result(winners: Array, reason: String, scores: Dictionary) -> Dictionary:
	var s := PackedStringArray()
	for uid in scores.keys():
		s.append("%s:%d" % [uid, int(scores[uid])])
	return {"w": ",".join(PackedStringArray(winners)), "r": reason.left(24), "s": ",".join(s)}


## Quick-match entries still worth showing: [{code, n, max, nick, at}], newest first.
static func open_rooms(listing: Variant, now_ms: float) -> Array:
	var out: Array = []
	if not (listing is Dictionary):
		return out
	for code in listing.keys():
		var e: Variant = listing[code]
		if not (e is Dictionary) or clean_code(str(code)) == "":
			continue
		var at := float(e.get("at", 0))
		if now_ms - at > OPEN_FRESH_MS or int(e.get("n", 0)) >= int(e.get("max", 0)):
			continue
		out.append({"code": str(code), "n": int(e.get("n", 1)), "max": int(e.get("max", 2)), "nick": nick_text(e.get("nk")), "at": at})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] > b["at"])
	return out


## Accepts a player's input only when its sequence number moved on (inputs
## that arrive late or twice are ignored). One gate per receiving phone.
class InputGate:
	extends RefCounted
	var last := {}

	## The new input for `uid`, or null if it's not newer than the last one taken.
	func take(uid: String, q: int, i: String) -> Variant:
		if q <= int(last.get(uid, 0)):
			return null
		last[uid] = q
		return i

	func reset() -> void:
		last.clear()
