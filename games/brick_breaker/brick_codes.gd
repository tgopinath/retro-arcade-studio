extends RefCounted
## Custom Brick Breaker levels: share codes and the saved slots.
##
## A layout is the same row format BrickLevels uses (10 characters per row:
## . 1 2 3 # x, a leading ">" makes the row slide). A share code packs it as
##   "BB1-" + base64url([version, rows, (flags, 5 bytes of 4-bit cells) per row, fletcher16 hi, lo])
## so a full 12-row wall is about 100 characters and survives chat apps.
## Saved slots live in SaveManager section "brick_custom" = {slot: int, levels: {"1": [rows...]}}.

const PREFIX := "BB1-"
const VERSION := 1
const COLS := 10
const MAX_ROWS := 12
const SLOTS := 6
const CELLS := [".", "1", "2", "3", "#", "x"]


static func blank() -> Array:
	var out: Array = []
	for r in MAX_ROWS:
		out.append(".".repeat(COLS))
	return out


## Rows without the trailing empty rows (moving flags kept).
static func trimmed(rows: Array) -> Array:
	var out := rows.duplicate()
	while not out.is_empty() and str(out.back()).trim_prefix(">").replace(".", "") == "":
		out.pop_back()
	return out


## True if the layout has at least one brick the ball can break.
static func playable(rows: Array) -> bool:
	for row in rows:
		for ch in str(row).trim_prefix(">"):
			if ch in "123x":
				return true
	return false


static func encode(rows: Array) -> String:
	var t := trimmed(rows)
	var b := PackedByteArray([VERSION, t.size()])
	for row in t:
		var s := str(row)
		var moving := s.begins_with(">")
		s = s.trim_prefix(">")
		b.append(1 if moving else 0)
		for k in COLS / 2:
			var hi := maxi(0, CELLS.find(s[k * 2] if k * 2 < s.length() else "."))
			var lo := maxi(0, CELLS.find(s[k * 2 + 1] if k * 2 + 1 < s.length() else "."))
			b.append((hi << 4) | lo)
	var ck := _fletcher(b)
	b.append((ck >> 8) & 0xff)
	b.append(ck & 0xff)
	return PREFIX + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


## Returns the layout rows, or [] if the text holds no valid level code. The
## code may sit inside a longer message (the share text) or be split by line
## breaks a chat app added.
static func decode(text: String) -> Array:
	var tries := [text.strip_edges()]
	var found := extract(text)
	if found != "":
		tries.append(found)
	for t in tries:
		var rows := _decode_exact(t)
		if not rows.is_empty():
			return rows
	# Split over lines: glue the pieces after the prefix one by one until the
	# checksum and length agree (so words after the code don't get glued on).
	var at := text.find(PREFIX)
	if at >= 0:
		var segs := text.substr(at).replace("\n", " ").replace("\r", " ").replace("\t", " ").split(" ", false)
		var acc := ""
		for k in mini(segs.size(), 12):
			acc += segs[k]
			var rows := _decode_exact(acc)
			if rows.is_empty():
				var m := extract(acc)   # trailing punctuation after the last piece
				rows = _decode_exact(m) if m != acc else []
			if not rows.is_empty():
				return rows
	return []


## The first "BB<version>-..." token in a text, or "".
static func extract(text: String) -> String:
	var re := RegEx.create_from_string("BB[0-9]+-[A-Za-z0-9_\\-]+")
	var m := re.search(text)
	return m.get_string() if m else ""


## Why a pasted text was refused ("" when it holds a playable level).
static func problem(text: String) -> String:
	if text.strip_edges() == "":
		return "Paste a level code first."
	var rows := decode(text)
	if not rows.is_empty():
		return "" if playable(rows) else "That wall has no brick the ball can break."
	var code := extract(text)
	if code == "":
		code = extract(text.replace(" ", "").replace("\n", ""))
	if code == "":
		return "That isn't a Brick Breaker level code (they start with %s)." % PREFIX
	var v := code.get_slice("-", 0).trim_prefix("BB")
	if v.is_valid_int() and int(v) > VERSION:
		return "This wall was made in a newer version of the game. Update to play it."
	if v != str(VERSION):
		return "That isn't a Brick Breaker level code (they start with %s)." % PREFIX
	return "That code is damaged or incomplete. Ask your friend to share it again."


## The message sent through the share sheet.
static func share_text(code: String) -> String:
	return "Can you clear my Brick Breaker wall? Open Brick Breaker > Level editor > Import and paste: %s" % code


static func _decode_exact(code: String) -> Array:
	code = code.strip_edges().replace(" ", "").replace("\n", "")
	if not code.begins_with(PREFIX):
		return []
	var body := code.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	if body.is_empty() or not _b64_ok(body):
		return []
	while body.length() % 4 != 0:
		body += "="
	var b := Marshalls.base64_to_raw(body)
	if b.size() < 4 or b[0] != VERSION:
		return []
	var n := int(b[1])
	if n < 1 or n > MAX_ROWS or b.size() != 2 + n * 6 + 2:
		return []
	var data := b.slice(0, b.size() - 2)
	if _fletcher(data) != ((int(b[b.size() - 2]) << 8) | int(b[b.size() - 1])):
		return []
	var rows: Array = []
	for r in n:
		var o := 2 + r * 6
		if b[o] > 1:
			return []
		var s := ">" if b[o] == 1 else ""
		for k in COLS / 2:
			var v := int(b[o + 1 + k])
			var hi := (v >> 4) & 0xf
			var lo := v & 0xf
			if hi >= CELLS.size() or lo >= CELLS.size():
				return []
			s += CELLS[hi] + CELLS[lo]
		rows.append(s)
	return rows


static func _b64_ok(s: String) -> bool:
	const OK := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="
	for ch in s:
		if not ch in OK:
			return false
	return true


static func _fletcher(b: PackedByteArray) -> int:
	var s1 := 0
	var s2 := 0
	for v in b:
		s1 = (s1 + v) % 255
		s2 = (s2 + s1) % 255
	return (s2 << 8) | s1


# --- saved slots -------------------------------------------------------------

static func _data() -> Dictionary:
	var d := SaveManager.section("brick_custom")
	if not d.has("levels"):
		d["levels"] = {}
	if not d.has("slot"):
		d["slot"] = 1
	return d


static func current_slot() -> int:
	return clampi(SaveManager.as_int(_data().slot, 1), 1, SLOTS)


static func set_slot(n: int) -> void:
	_data().slot = clampi(n, 1, SLOTS)
	SaveManager.mark_dirty()


## Rows of a slot, padded to MAX_ROWS (blank if never saved).
static func load_slot(n: int) -> Array:
	var rows: Array = _data().levels.get(str(n), [])
	var out := blank()
	for r in mini(rows.size(), MAX_ROWS):
		out[r] = str(rows[r])
	return out


static func save_slot(n: int, rows: Array) -> void:
	_data().levels[str(n)] = trimmed(rows)
	SaveManager.mark_dirty()


static func has_slot(n: int) -> bool:
	return playable(_data().levels.get(str(n), []))
