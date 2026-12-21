extends Screen
## Mini Tank Battle map editor. Paint a 13x13 arena (bricks, steel, water,
## bushes, barrels) by tapping or dragging, move the core and your start, place
## 1-3 enemy spawns, keep up to 6 maps in slots (saved on every change), play a
## map, and share it as a checksummed text code. Opened from the hub's
## "Map editor" mode. A map only plays if it passes TankCodes.problems(), which
## includes the core being reachable from every spawn.

const Codes := preload("res://games/tank_battle/tank_codes.gd")
const GAME := "tank_battle"
const BRUSHES := [
	{"id": ".", "name": "Erase", "key": "erase"}, {"id": "1", "name": "Brick", "key": "brick"},
	{"id": "#", "name": "Steel", "key": "steel"}, {"id": "~", "name": "Water", "key": "water"},
	{"id": "%", "name": "Bush", "key": "bush"}, {"id": "*", "name": "Barrel", "key": "barrel"},
	{"id": "B", "name": "Core", "key": "core"}, {"id": "S", "name": "Spawn", "key": "spawn"},
	{"id": "P", "name": "Start", "key": "start"},
]
const CELL_COLORS := {"1": "#a8472e", "#": "#aab2d4", "~": "#2f8fb0", "%": "#3f9a5a", "*": "#e5483a",
	"B": "#3dfff0", "S": "#ff5a7a", "P": "#3dc5ff"}
const CELL_LABELS := {"1": "", "#": "", "~": "", "%": "", "*": "*", "B": "C", "S": "S", "P": "P"}
## Brushes that place one-of-a-kind markers: only on a tap, never by dragging.
const MARKERS := ["B", "S", "P"]

var game: GameDescriptor
var slot := 1
var rows: Array = []
var brush := "1"
var grid: MapGrid
var _slot_btns: Array = []
var _brush_btns: Array = []
var _status: Label


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game
	scrolling = false


func _build() -> void:
	add_header("Map editor")
	slot = Codes.current_slot()
	rows = Codes.load_slot(slot)

	var slots := UIKit.hbox(8)
	for n in range(1, Codes.SLOTS + 1):
		var b := UIKit.button(str(n), "Button", "", select_slot.bind(n), 60)
		b.name = "Slot_%d" % n
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots.add_child(b)
		_slot_btns.append(b)
	body.add_child(slots)

	var pal := GridContainer.new()
	pal.columns = 5
	pal.add_theme_constant_override("h_separation", 6)
	pal.add_theme_constant_override("v_separation", 6)
	for br in BRUSHES:
		var b := UIKit.button(str(br.name), "Button", "", select_brush.bind(str(br.id)), 58)
		b.name = "Brush_" + str(br.key)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("brush", br.id)
		pal.add_child(b)
		_brush_btns.append(b)
	body.add_child(pal)

	grid = MapGrid.new()
	grid.name = "MapGrid"
	grid.editor = self
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.custom_minimum_size = Vector2(0, 360)
	body.add_child(grid)

	_status = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
	body.add_child(_status)

	var acts := UIKit.hbox(10)
	var play := UIKit.button("Play", "PrimaryButton", "play", play_map, Tokens.BUTTON_H_SM, game.color)
	play.name = "PlayCustom"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(play)
	var clear := UIKit.button("Reset", "GhostButton", "close", func():
		UI.confirm("Reset this map?", "Slot %d goes back to an empty arena." % slot, "Reset", clear_map), Tokens.BUTTON_H_SM)
	clear.name = "ClearCustom"
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(clear)
	body.add_child(acts)
	var share := UIKit.hbox(10)
	var copy := UIKit.button("Copy code", "SecondaryButton", "list", copy_code, Tokens.BUTTON_H_SM)
	copy.name = "CopyCode"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.add_child(copy)
	var paste := UIKit.button("Paste code", "SecondaryButton", "down", func(): import_code(DisplayServer.clipboard_get()), Tokens.BUTTON_H_SM)
	paste.name = "PasteCode"
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.add_child(paste)
	body.add_child(share)
	_refresh()


# --- actions -----------------------------------------------------------------

func select_slot(n: int) -> void:
	slot = n
	Codes.set_slot(n)
	rows = Codes.load_slot(n)
	_refresh()


func select_brush(id: String) -> void:
	brush = id
	_refresh()


func _put_cell(c: Vector2i, ch: String) -> void:
	var r := str(rows[c.y])
	rows[c.y] = r.substr(0, c.x) + ch + r.substr(c.x + 1)


## Paints one cell with the current brush. Terrain can be dragged; the core and
## your start move to the tapped cell; spawns are added (max 3) and a tap on a
## spawn with the spawn brush removes it. Returns true if the map changed.
func paint(x: int, y: int, tap := true) -> bool:
	if y < 0 or y >= Codes.H or x < 0 or x >= Codes.W:
		return false
	var c := Vector2i(x, y)
	var cur := Codes.at(rows, c)
	if brush in MARKERS:
		if not tap:
			return false
		if brush == "S":
			if cur == "S":
				_put_cell(c, ".")
			elif Codes.find_all(rows, "S").size() >= Codes.MAX_SPAWNS:
				UI.toast("Up to %d enemy spawns" % Codes.MAX_SPAWNS, "info", Tokens.DANGER)
				return false
			elif cur == "B" or cur == "P":
				return false
			else:
				_put_cell(c, "S")
		else:
			if cur == brush or (cur in MARKERS):
				return false
			for old in Codes.find_all(rows, brush):
				_put_cell(old, ".")
			_put_cell(c, brush)
	else:
		if cur == brush or cur in MARKERS:
			return false      # markers are moved with their own brush, never painted over
		_put_cell(c, brush)
	Codes.save_slot(slot, rows)
	Audio.play("tick", 1.4, -8.0)
	_refresh()
	return true


func clear_map() -> void:
	rows = Codes.default_map()
	Codes.save_slot(slot, rows)
	_refresh()


## Starts a run on this map if it passes every rule. Returns false (with a toast) if not.
func play_map() -> bool:
	var probs := Codes.problems(rows)
	if not probs.is_empty():
		UI.toast(probs[0], "info", Tokens.DANGER)
		return false
	Router.goto(game.scene, {"game_id": GAME, "mode": "custom", "code": Codes.encode(rows), "slot": slot})
	return true


func copy_code() -> String:
	var probs := Codes.problems(rows)
	if not probs.is_empty():
		UI.toast(probs[0], "info", Tokens.DANGER)
		return ""
	var code := Codes.encode(rows)
	DisplayServer.clipboard_set(code)
	UI.toast("Map code copied", "check", Tokens.SUCCESS)
	return code


## Loads a share code into the current slot. Returns false (with a toast) if
## the code is damaged or the map breaks the rules.
func import_code(code: String) -> bool:
	var got := Codes.decode(code)
	if got.is_empty() or not Codes.playable(got):
		UI.toast("That isn't a valid map code", "close", Tokens.DANGER)
		return false
	rows = got
	Codes.save_slot(slot, rows)
	UI.toast("Map loaded into slot %d" % slot, "check", Tokens.SUCCESS)
	_refresh()
	return true


func status_text() -> String:
	var probs := Codes.problems(rows)
	var n := 0
	for r in rows:
		for ch in str(r):
			if ch in "1#~%*":
				n += 1
	return "Slot %d  ·  %d tiles  ·  %s" % [slot, n, "ready to play" if probs.is_empty() else probs[0]]


func _refresh() -> void:
	for i in _slot_btns.size():
		var on := i + 1 == slot
		(_slot_btns[i] as ArcadeButton).face = game.color if on else (Tokens.SURFACE_3 if Codes.has_slot(i + 1) else Tokens.SURFACE_2)
	for b in _brush_btns:
		(b as ArcadeButton).face = game.color2 if b.get_meta("brush") == brush else Tokens.SURFACE_3
	if _status:
		_status.text = status_text()
	if grid:
		grid.queue_redraw()


func handle_back() -> bool:
	return false


## The paintable arena. Tap or drag to paint terrain; markers move on a tap.
class MapGrid:
	extends Control
	var editor
	var _last := Vector2i(-1, -1)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func cell_size() -> float:
		return floorf(minf(size.x, size.y) / 13.0)

	func origin() -> Vector2:
		var cs := cell_size()
		return Vector2((size.x - cs * 13.0) * 0.5, 0)

	func cell_at(p: Vector2) -> Vector2i:
		var cs := maxf(1.0, cell_size())
		var q := (p - origin()) / cs
		return Vector2i(floori(q.x), floori(q.y))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_last = cell_at(e.position)
				editor.paint(_last.x, _last.y, true)
			accept_event()
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var c := cell_at(e.position)
			if c != _last:
				_last = c
				editor.paint(c.x, c.y, false)
			accept_event()

	func _draw() -> void:
		var cs := cell_size()
		var o := origin()
		var full := Rect2(o, Vector2(cs, cs) * 13.0)
		draw_rect(full.grow(6), Color("#0e1424"))
		draw_rect(full, Color("#2a3550"))
		draw_rect(full.grow(6), Color(editor.game.color, 0.35), false, 3)
		var font := ThemeDB.fallback_font
		for y in editor.rows.size():
			var s: String = str(editor.rows[y])
			for x in mini(13, s.length()):
				var rr := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs)).grow(-1.5)
				var ch := s[x]
				if ch == ".":
					if (x + y) % 2 == 0:
						draw_rect(rr, Color(1, 1, 1, 0.03))
					continue
				var col := Color(CELL_COLORS[ch])
				if ch == "B" or ch == "S" or ch == "P":
					draw_circle(rr.get_center(), cs * 0.42, Color(col, 0.3))
					draw_circle(rr.get_center(), cs * 0.3, col)
				elif ch == "*":
					draw_circle(rr.get_center(), cs * 0.38, col)
				else:
					draw_rect(rr, col)
					if ch == "1":
						draw_line(rr.position + Vector2(0, rr.size.y * 0.5), rr.position + Vector2(rr.size.x, rr.size.y * 0.5), Color("#6e2a1a"), 2)
					elif ch == "~":
						draw_line(rr.position + Vector2(3, rr.size.y * 0.4), rr.end - Vector2(3, rr.size.y * 0.6), Color(1, 1, 1, 0.35), 2)
				# Label markers so they never rely on colour alone.
				var txt: String = CELL_LABELS.get(ch, "")
				if txt != "":
					draw_string(font, rr.position + Vector2(0, rr.size.y * 0.7), txt, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, int(cs * 0.5), Tokens.BG_BOTTOM)
