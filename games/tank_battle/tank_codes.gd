extends RefCounted
## Custom Mini Tank Battle maps: rules, share codes and the saved slots.
##
## A map is 13 rows of 13 characters:
##   .  empty      1  brick     #  steel     ~  water     %  bush     *  barrel
##   B  the core (exactly one)   P  player start (exactly one)   S  enemy spawn (1-3)
## Rules (see problems()): one core, one player start, 1-3 enemy spawns, spawns at
## least MIN_SPAWN_DIST cells from the core and the player, and the core reachable
## from every spawn under the same rule the generated stages use
## (TankLevels.core_reachable: steel and water block, bricks can be shot through).
##
## A share code packs the map as
##   "TK1-" + base64url([version, 85 bytes of 4-bit cells, fletcher16 hi, lo])
## (about 120 characters). Saved slots live in SaveManager section
## "tank_custom" = {slot: int, maps: {"1": [rows...]}}.

const PREFIX := "TK1-"
const VERSION := 1
const W := 13
const H := 13
const SLOTS := 6
const MAX_SPAWNS := 3
const MIN_SPAWN_DIST := 4          # Manhattan distance from the core / player start
const CELLS := [".", "1", "#", "~", "%", "*", "B", "S", "P"]
const TILE := {".": 0, "1": 1, "#": 2, "~": 3, "%": 4, "*": 5, "B": 6}   # -> TankLevels tile ids
const BYTES := (W * H + 1) / 2
## Enemies on a custom map: a mixed squad, the same for every map.
const ROSTER := ["scout", "trooper", "trooper", "heavy", "scout", "sniper", "trooper", "heavy", "scout", "trooper", "sniper", "heavy"]


## A fresh map: open arena with the default core fort, player start and three spawns.
static func default_map() -> Array:
	var rows: Array = []
	for y in H:
		rows.append(".".repeat(W))
	var put := func(c: Vector2i, ch: String):
		rows[c.y] = str(rows[c.y]).substr(0, c.x) + ch + str(rows[c.y]).substr(c.x + 1)
	for s in TankLevels.SPAWNS:
		put.call(s, "S")
	for c in [Vector2i(5, 12), Vector2i(7, 12), Vector2i(5, 11), Vector2i(6, 11), Vector2i(7, 11)]:
		put.call(c, "1")
	put.call(TankLevels.BASE_CELL, "B")
	put.call(TankLevels.PLAYER_SPAWN, "P")
	return rows


static func at(rows: Array, c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.y >= rows.size() or c.x >= str(rows[c.y]).length():
		return ""
	return str(rows[c.y])[c.x]


static func find_all(rows: Array, ch: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in rows.size():
		var r := str(rows[y])
		for x in r.length():
			if r[x] == ch:
				out.append(Vector2i(x, y))
	return out


## The terrain grid TankLevels uses (markers become empty floor, the core stays).
static func to_grid(rows: Array) -> Array:
	var g := GridKit.make_grid(W, H, TankLevels.EMPTY)
	for y in mini(H, rows.size()):
		var r := str(rows[y])
		for x in mini(W, r.length()):
			GridKit.set_tile(g, Vector2i(x, y), int(TILE.get(r[x], TankLevels.EMPTY)))
	return g


## Everything wrong with a map, in plain words. Empty = playable.
static func problems(rows: Array) -> Array[String]:
	var out: Array[String] = []
	if rows.size() != H:
		out.append("Map must have %d rows" % H)
		return out
	for r in rows:
		if str(r).length() != W:
			out.append("Map rows must be %d cells" % W)
			return out
		for ch in str(r):
			if not ch in CELLS:
				out.append("Unknown tile '%s'" % ch)
				return out
	var cores := find_all(rows, "B")
	var players := find_all(rows, "P")
	var spawns := find_all(rows, "S")
	if cores.size() != 1:
		out.append("Place one core")
	if players.size() != 1:
		out.append("Place your start")
	if spawns.is_empty():
		out.append("Place an enemy spawn")
	elif spawns.size() > MAX_SPAWNS:
		out.append("At most %d enemy spawns" % MAX_SPAWNS)
	if not out.is_empty():
		return out
	var core: Vector2i = cores[0]
	for s in spawns:
		if _manhattan(s, core) < MIN_SPAWN_DIST:
			out.append("Spawns must be %d+ cells from the core" % MIN_SPAWN_DIST)
			break
	for s in spawns:
		if _manhattan(s, players[0]) < MIN_SPAWN_DIST:
			out.append("Spawns must be %d+ cells from your start" % MIN_SPAWN_DIST)
			break
	if out.is_empty() and not TankLevels.core_reachable(to_grid(rows), spawns, core):
		out.append("Enemies can't reach the core")
	return out


static func playable(rows: Array) -> bool:
	return problems(rows).is_empty()


static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Stage data for the game (same shape as TankLevels.build) plus the map's own
## core / spawns / player start. Call only on a playable map.
static func to_stage(rows: Array) -> Dictionary:
	var roster: Array[String] = []
	for k in ROSTER:
		roster.append(k)
	return {"grid": to_grid(rows), "roster": roster, "max_alive": 4, "iq": 0.55, "boss": false,
		"base": find_all(rows, "B")[0], "spawns": find_all(rows, "S"), "player": find_all(rows, "P")[0]}


# --- share codes ---------------------------------------------------------------

static func encode(rows: Array) -> String:
	var b := PackedByteArray([VERSION])
	var cells: Array[int] = []
	for y in H:
		for x in W:
			cells.append(maxi(0, CELLS.find(at(rows, Vector2i(x, y)))))
	while cells.size() < BYTES * 2:
		cells.append(0)
	for k in BYTES:
		b.append((cells[k * 2] << 4) | cells[k * 2 + 1])
	var ck := _fletcher(b)
	b.append((ck >> 8) & 0xff)
	b.append(ck & 0xff)
	return PREFIX + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")


## Returns the map rows, or [] if the code is damaged or not a map code.
## (A decoded map may still break the rules; check playable().)
static func decode(code: String) -> Array:
	code = code.strip_edges().replace(" ", "").replace("\n", "")
	if not code.begins_with(PREFIX):
		return []
	var body := code.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	if body.is_empty() or not _b64_ok(body):
		return []
	while body.length() % 4 != 0:
		body += "="
	var b := Marshalls.base64_to_raw(body)
	if b.size() != 1 + BYTES + 2 or b[0] != VERSION:
		return []
	var data := b.slice(0, b.size() - 2)
	if _fletcher(data) != ((int(b[b.size() - 2]) << 8) | int(b[b.size() - 1])):
		return []
	var cells: Array[int] = []
	for k in BYTES:
		cells.append((int(b[1 + k]) >> 4) & 0xf)
		cells.append(int(b[1 + k]) & 0xf)
	var rows: Array = []
	for y in H:
		var s := ""
		for x in W:
			var v := cells[y * W + x]
			if v >= CELLS.size():
				return []
			s += CELLS[v]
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


# --- saved slots -----------------------------------------------------------------

static func _data() -> Dictionary:
	var d := SaveManager.section("tank_custom")
	if not d.has("maps"):
		d["maps"] = {}
	if not d.has("slot"):
		d["slot"] = 1
	return d


static func current_slot() -> int:
	return clampi(SaveManager.as_int(_data().slot, 1), 1, SLOTS)


static func set_slot(n: int) -> void:
	_data().slot = clampi(n, 1, SLOTS)
	SaveManager.mark_dirty()


## Rows of a slot (the default map if never saved or unreadable).
static func load_slot(n: int) -> Array:
	var rows: Array = _data().maps.get(str(n), [])
	if rows.size() != H:
		return default_map()
	var out: Array = []
	for r in rows:
		var s := str(r)
		if s.length() != W:
			return default_map()
		out.append(s)
	return out


static func save_slot(n: int, rows: Array) -> void:
	_data().maps[str(n)] = rows.duplicate()
	SaveManager.mark_dirty()


static func has_slot(n: int) -> bool:
	return _data().maps.has(str(n))
