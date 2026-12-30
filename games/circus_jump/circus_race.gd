extends RefCounted
## Circus Jump ghost races (Toad Rally style, no server). A race run plays a
## campaign level on fixed-step physics (STEP) with a fixed seed and a fixed
## world height, so the same inputs always give the same run. The run is kept
## as a compact input log: one event per tap / release / side change / swipe,
## stamped with its tick. The log, the level, the one-touch flag and the final
## score go into a "CJR1-" share code (base64url, FNV checksum).
##
## A friend pastes the code on the Ghost race screen. The code is checked
## (prefix, version, structure, checksum), then replayed headless on a hidden
## copy of the game: a code whose replay doesn't reach the score it claims is
## refused as well. The replay's per-tick track drives the translucent rival.
##
## Code bytes: [version, level, flags, varint score, varint ticks, varint n,
##   n x varint((tick delta << 3) | event), 3-byte FNV-1a]
## Save section "circus_race": {last: code, last_level, last_score, races, wins, level}.

const GAME := "circus_jump"
const GAME_SCRIPT := "res://games/circus_jump/circus_game.gd"
const PREFIX := "CJR1-"
const VERSION := 1
const LEVELS := 40
const STEP := 1.0 / 60.0
const MAX_STEPS_PER_FRAME := 6
const MAX_TICKS := 60 * 60 * 15        # 15 minutes
const MAX_EVENTS := 20000
const SIM_W := 720.0                     # dodge-act spawn width used by every device
const SIM_GY := 900.0                    # world floor line used by every device
const FLAG_ONE_TOUCH := 1
const FLAG_FINISHED := 2

## Input events (3 bits).
const TAP_L := 0
const TAP_R := 1
const HOLD_OFF := 2
const SIDE_L := 3
const SIDE_R := 4
const SWIPE_DOWN := 5
const SWIPE_UP := 6
const EVENT_COUNT := 7

static var _cache_code := ""
static var _cache: Dictionary = {}


static func seed_for(level: int) -> int:
	return 104729 + level * 7919


## Router params for a race run on `level` (ghost = a rival's code, or "").
static func params(level: int, ghost := "") -> Dictionary:
	var p := {"game_id": GAME, "mode": "ghost", "level": level, "seed": seed_for(level), "difficulty": "normal"}
	if ghost != "":
		p["ghost"] = ghost
	return p


# --- codes ---------------------------------------------------------------------

## run: {level, one_touch, finished, score, ticks, events: [[tick, code], ...]}
static func encode(run: Dictionary) -> String:
	var b := PackedByteArray([VERSION, clampi(int(run.level), 1, LEVELS)])
	var flags := (FLAG_ONE_TOUCH if run.get("one_touch", false) else 0) | (FLAG_FINISHED if run.get("finished", false) else 0)
	b.append(flags)
	_varint(b, maxi(0, int(run.score)))
	_varint(b, maxi(0, int(run.ticks)))
	var evs: Array = run.get("events", [])
	_varint(b, evs.size())
	var prev := 0
	for e in evs:
		_varint(b, ((int(e[0]) - prev) << 3) | (int(e[1]) & 7))
		prev = int(e[0])
	var h := fnv24(b)
	b.append((h >> 16) & 0xff)
	b.append((h >> 8) & 0xff)
	b.append(h & 0xff)
	return PREFIX + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


## Decodes a code. Always returns a Dictionary with "ok" and, if not ok, a
## player-facing "error". Never crashes on garbage.
static func decode(code: String) -> Dictionary:
	code = code.strip_edges().replace(" ", "").replace("\n", "").replace("\t", "")
	var bad := {"ok": false, "error": "That isn't a ghost race code. Race codes start with " + PREFIX}
	var prefix_v := code.get_slice("-", 0)
	if code.length() > 3 and code.begins_with("CJR") and prefix_v != PREFIX.trim_suffix("-"):
		var v := prefix_v.trim_prefix("CJR")
		if v.is_valid_int() and int(v) > VERSION:
			return {"ok": false, "error": "This race code is from a newer version of the game. Update to race it."}
	if not code.begins_with(PREFIX):
		return bad
	var damaged := {"ok": false, "error": "This race code is damaged or was changed. Ask your friend to copy it again."}
	var body := code.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	if body.length() < 8 or body.length() > MAX_EVENTS * 4:
		return damaged
	for ch in body:
		if not ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/":
			return damaged
	if body.length() % 4 == 1:
		return damaged
	while body.length() % 4 != 0:
		body += "="
	var b := Marshalls.base64_to_raw(body)
	if b.size() < 9 or Marshalls.raw_to_base64(b) != body:
		return damaged     # also catches changes hidden in the last character's spare bits
	var payload := b.slice(0, b.size() - 3)
	var want := (int(b[b.size() - 3]) << 16) | (int(b[b.size() - 2]) << 8) | int(b[b.size() - 1])
	if fnv24(payload) != want:
		return damaged
	if int(b[0]) > VERSION:
		return {"ok": false, "error": "This race code is from a newer version of the game. Update to race it."}
	if int(b[0]) != VERSION:
		return damaged
	var level := int(b[1])
	var flags := int(b[2])
	if level < 1 or level > LEVELS or flags & ~(FLAG_ONE_TOUCH | FLAG_FINISHED) != 0:
		return damaged
	var pos := [3]
	var score := _read_varint(payload, pos)
	var ticks := _read_varint(payload, pos)
	var n := _read_varint(payload, pos)
	if score < 0 or ticks < 1 or ticks > MAX_TICKS or n < 0 or n > MAX_EVENTS:
		return damaged
	var events: Array = []
	var t := 0
	for i in n:
		var v := _read_varint(payload, pos)
		if v < 0:
			return damaged
		var code_e := v & 7
		t += v >> 3
		if code_e >= EVENT_COUNT or t >= ticks:
			return damaged
		events.append([t, code_e])
	if pos[0] != payload.size():
		return damaged
	return {"ok": true, "error": "", "level": level, "one_touch": flags & FLAG_ONE_TOUCH != 0,
		"finished": flags & FLAG_FINISHED != 0, "score": score, "ticks": ticks, "events": events}


## Decodes and replays a code. ok only if the replay reaches the score and
## length the code claims. Adds "replay" (see replay()) to the result.
static func verify(code: String) -> Dictionary:
	code = code.strip_edges()
	if code == _cache_code and not _cache.is_empty():
		return _cache
	var d := decode(code)
	if not d.ok:
		return d
	var rp := replay(d)
	if int(rp.score) != int(d.score) or int(rp.ticks) != int(d.ticks) or bool(rp.finished) != bool(d.finished):
		return {"ok": false, "error": "This race code doesn't match its run (it may have been edited, or made by another version of the game)."}
	d["replay"] = rp
	_cache_code = code
	_cache = d
	return d


## Short description of a decoded run, e.g. "Level 5 · Hoops · 1,234 pts · one-touch".
static func describe(d: Dictionary) -> String:
	var acts := ["Trampoline", "Tightrope", "Hoops", "Moving platforms", "Dodge"]
	var s := "Level %d · %s · %d pts" % [int(d.level), acts[(int(d.level) - 1) % 5], int(d.score)]
	if not d.get("finished", false):
		s += " · didn't finish"
	if d.get("one_touch", false):
		s += " · one-touch"
	return s


# --- replay ----------------------------------------------------------------------

## Plays a decoded run on a hidden copy of the game (no HUD, sound, effects or
## stats). Returns {score, ticks, finished, px, py, bal (PackedFloat32Array per
## tick), flags (PackedByteArray: 1 = in the air, 2 = ducking, 4 = slipping),
## scores (PackedInt32Array)}.
static func replay(d: Dictionary) -> Dictionary:
	var g = load(GAME_SCRIPT).new()
	g.setup_sim(int(d.level), bool(d.get("one_touch", false)), d.get("events", []))
	var px := PackedFloat32Array()
	var py := PackedFloat32Array()
	var bal := PackedFloat32Array()
	var fl := PackedByteArray()
	var sc := PackedInt32Array()
	while g.state != BaseGame.State.OVER and g.race_tick < MAX_TICKS:
		g.race_step()
		px.append(g.px)
		py.append(g.py)
		bal.append(g.balance)
		fl.append((1 if g.on_surface == -1 else 0) | (2 if g.ducking > 0.0 else 0) | (4 if g._failing else 0))
		sc.append(g.score)
	var out := {"score": g.score, "ticks": g.race_tick, "finished": g.race_finished,
		"px": px, "py": py, "bal": bal, "flags": fl, "scores": sc}
	g.free()
	return out


# --- saved results ---------------------------------------------------------------

static func data() -> Dictionary:
	return SaveManager.section("circus_race")


static func save_last(code: String, level: int, score: int) -> void:
	var s := data()
	s["last"] = code
	s["last_level"] = level
	s["last_score"] = score
	SaveManager.mark_dirty()


static func last_code() -> String:
	return str(data().get("last", ""))


## Records a finished race against a ghost: "win" | "draw" | "lose".
static func note_result(res: String) -> void:
	var s := data()
	s["races"] = SaveManager.as_int(s.get("races", 0)) + 1
	if res == "win":
		s["wins"] = SaveManager.as_int(s.get("wins", 0)) + 1
	SaveManager.mark_dirty()


static func share_text(code: String) -> String:
	var d := decode(code)
	var what := describe(d) if d.ok else "a Circus Jump run"
	return "Race my ghost in Retro Arcade Studio! Circus Jump · %s.\nOpen Circus Jump > Ghost race, then paste this code:\n%s" % [what, code]


# --- bytes -----------------------------------------------------------------------

static func _varint(b: PackedByteArray, v: int) -> void:
	while v >= 0x80:
		b.append((v & 0x7f) | 0x80)
		v >>= 7
	b.append(v)


## Reads a varint at pos[0] (advanced). -1 if truncated or too long.
static func _read_varint(b: PackedByteArray, pos: Array) -> int:
	var v := 0
	var shift := 0
	while true:
		if pos[0] >= b.size() or shift > 28:
			return -1
		var c := int(b[pos[0]])
		pos[0] += 1
		v |= (c & 0x7f) << shift
		if c < 0x80:
			return v
		shift += 7
	return -1


static func fnv24(b: PackedByteArray) -> int:
	var h := 2166136261
	for v in b:
		h = ((h ^ int(v)) * 16777619) & 0xffffffff
	return ((h >> 24) ^ h) & 0xffffff
