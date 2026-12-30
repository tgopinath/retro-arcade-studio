extends Screen
## Brick Breaker level editor. Paint a 10x12 wall by tapping or dragging
## across cells with the chosen brush, keep up to 6 layouts in slots (saved
## on every change), test-play a layout, and share it as a text code (system
## share sheet on the web, clipboard elsewhere). Import opens a box to paste a
## friend's code, with a reason when it's refused. Opened from the hub's
## "Level editor" mode.

const Codes := preload("res://games/brick_breaker/brick_codes.gd")
const GAME := "brick_breaker"
const BRUSHES := [
	{"id": ".", "name": "Erase"}, {"id": "1", "name": "1 hit"}, {"id": "2", "name": "2 hits"},
	{"id": "3", "name": "3 hits"}, {"id": "#", "name": "Steel"}, {"id": "x", "name": "Bomb"},
	{"id": ">", "name": "Slide row"},
]
const CELL_COLORS := {"1": "#f4f6ff", "2": "#3ad1c8", "3": "#ffc93c", "#": "#8a93b8", "x": "#ff6b3d"}

var game: GameDescriptor
var slot := 1
var rows: Array = []
var brush := "1"
var grid: BrickGrid
var _slot_btns: Array = []
var _brush_btns: Array = []
var _status: Label
var _import_modal: Modal
var _import_box: LineEdit
var _import_status: Label


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game
	scrolling = false


func _build() -> void:
	add_header("Level editor")
	slot = Codes.current_slot()
	rows = Codes.load_slot(slot)

	var slots := UIKit.hbox(8)
	for n in range(1, Codes.SLOTS + 1):
		var b := UIKit.button(str(n), "Button", "", select_slot.bind(n), 64)
		b.name = "Slot_%d" % n
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots.add_child(b)
		_slot_btns.append(b)
	body.add_child(slots)

	var pal := GridContainer.new()
	pal.columns = 4
	pal.add_theme_constant_override("h_separation", 8)
	pal.add_theme_constant_override("v_separation", 8)
	for br in BRUSHES:
		var b := UIKit.button(str(br.name), "Button", "", select_brush.bind(str(br.id)), 64)
		b.name = "Brush_" + {".": "erase", "#": "steel", "x": "bomb", ">": "slide"}.get(br.id, str(br.id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("brush", br.id)
		pal.add_child(b)
		_brush_btns.append(b)
	body.add_child(pal)

	grid = BrickGrid.new()
	grid.name = "BrickGrid"
	grid.editor = self
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.custom_minimum_size = Vector2(0, 360)
	body.add_child(grid)

	_status = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(_status)

	var acts := UIKit.hbox(10)
	var play := UIKit.button("Play", "PrimaryButton", "play", play_level, Tokens.BUTTON_H_SM, game.color)
	play.name = "PlayCustom"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(play)
	var clear := UIKit.button("Clear", "GhostButton", "close", func():
		UI.confirm("Clear this wall?", "Slot %d will be emptied." % slot, "Clear", clear_level), Tokens.BUTTON_H_SM)
	clear.name = "ClearCustom"
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(clear)
	body.add_child(acts)
	var share := UIKit.hbox(10)
	var sh := UIKit.button("Share", "SecondaryButton", "gift", share_level, Tokens.BUTTON_H_SM)
	sh.name = "ShareCode"
	sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.add_child(sh)
	var copy := UIKit.button("Copy", "SecondaryButton", "list", copy_code, Tokens.BUTTON_H_SM)
	copy.name = "CopyCode"
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.add_child(copy)
	var paste := UIKit.button("Import", "SecondaryButton", "down", func(): open_import(), Tokens.BUTTON_H_SM)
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


## Paints one cell with the current brush (the slide brush toggles the row).
func paint(c: int, r: int, toggle_row := true) -> void:
	if r < 0 or r >= rows.size() or c < 0 or c >= Codes.COLS:
		return
	var s := str(rows[r])
	var moving := s.begins_with(">")
	s = s.trim_prefix(">")
	if brush == ">":
		if not toggle_row:
			return
		moving = not moving
	else:
		if s[c] == brush:
			return
		s = s.substr(0, c) + brush + s.substr(c + 1)
	rows[r] = (">" if moving else "") + s
	Codes.save_slot(slot, rows)
	Audio.play("tick", 1.4, -8.0)
	_refresh()


func clear_level() -> void:
	rows = Codes.blank()
	Codes.save_slot(slot, rows)
	_refresh()


func play_level() -> void:
	if not Codes.playable(rows):
		UI.toast("Add at least one brick that can break", "info", Tokens.DANGER)
		return
	Router.goto(game.scene, {"game_id": GAME, "mode": "custom", "code": Codes.encode(rows), "slot": slot})


func copy_code() -> String:
	if not Codes.playable(rows):
		UI.toast("Add at least one brick that can break", "info", Tokens.DANGER)
		return ""
	var code := Codes.encode(rows)
	DisplayServer.clipboard_set(code)
	UI.toast("Level code copied", "check", Tokens.SUCCESS)
	return code


## Shares this wall through the system share sheet (web) or the clipboard.
## Returns the code ("" if the wall can't be shared yet).
func share_level() -> String:
	if not Codes.playable(rows):
		UI.toast("Add at least one brick that can break", "info", Tokens.DANGER)
		return ""
	var code := Codes.encode(rows)
	var how := ShareKit.share(Codes.share_text(code), "Brick Breaker wall")
	UI.toast("Share your wall" if how == "sheet" else "Level code copied: paste it in any chat", "check", Tokens.SUCCESS)
	return code


## Import dialog: a code box, Paste (clipboard) and Load. Prefilled from the
## clipboard when it already holds a level code (not on the web, where reading
## the clipboard needs the player's tap).
func open_import(prefill := "") -> Modal:
	if prefill == "" and not OS.has_feature("web"):
		var clip := DisplayServer.clipboard_get()
		if Codes.extract(clip) != "":
			prefill = clip
	var m := Modal.new()
	m.name = "ImportModal"
	m.title = "Import a wall"
	m.body_text = "Paste a friend's %s code. It replaces the wall in slot %d." % [Codes.PREFIX, slot]
	m.accent = game.color
	Router.push_modal(m)
	_import_modal = m
	_import_box = LineEdit.new()
	_import_box.name = "ImportInput"
	_import_box.placeholder_text = "%s..." % Codes.PREFIX
	_import_box.custom_minimum_size = Vector2(0, Tokens.BUTTON_H_SM)
	_import_box.add_theme_font_size_override("font_size", Tokens.fs(Tokens.FS_SMALL))
	_import_box.clear_button_enabled = true
	_import_box.text = prefill
	_import_box.text_changed.connect(_import_check)
	m.content.add_child(_import_box)
	_import_status = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	_import_status.name = "ImportStatus"
	m.content.add_child(_import_status)
	_import_check(prefill)
	var row := UIKit.hbox(10)
	var paste := UIKit.button("Paste", "SecondaryButton", "down", import_paste, Tokens.BUTTON_H_SM)
	paste.name = "ImportPaste"
	paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(paste)
	var load_b := UIKit.button("Load", "PrimaryButton", "check", import_load, Tokens.BUTTON_H_SM, game.color)
	load_b.name = "ImportLoad"
	load_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(load_b)
	m.content.add_child(row)
	return m


## Import dialog: fills the box from the clipboard.
func import_paste() -> void:
	ShareKit.read_clipboard(func(t: String):
		if is_instance_valid(_import_box):
			_import_box.text = t.strip_edges()
			_import_check(_import_box.text))


## Import dialog: loads the code in the box, or says why it can't.
func import_load() -> bool:
	if not is_instance_valid(_import_box):
		return false
	var t := _import_box.text
	if import_code(t):
		if is_instance_valid(_import_modal):
			_import_modal.close()
		return true
	_import_status.text = Codes.problem(t)
	_import_status.add_theme_color_override("font_color", Tokens.DANGER)
	return false


func _import_check(t: String) -> void:
	if not is_instance_valid(_import_status):
		return
	if t.strip_edges() == "":
		_import_status.text = ""
		return
	var why := Codes.problem(t)
	_import_status.text = why if why != "" else "Looks good: a %d-row wall. Tap Load." % Codes.trimmed(Codes.decode(t)).size()
	_import_status.add_theme_color_override("font_color", Tokens.DANGER if why != "" else Tokens.SUCCESS)


## Loads a share code into the current slot. Returns false (with a toast) if invalid.
func import_code(code: String) -> bool:
	var got := Codes.decode(code)
	if got.is_empty() or not Codes.playable(got):
		UI.toast("That isn't a valid level code", "close", Tokens.DANGER)
		Analytics.track("brick_import_refused", {"why": Codes.problem(code).left(40)})
		return false
	rows = Codes.blank()
	for r in got.size():
		rows[r] = got[r]
	Codes.save_slot(slot, rows)
	UI.toast("Level loaded into slot %d" % slot, "check", Tokens.SUCCESS)
	_refresh()
	return true


func _refresh() -> void:
	for i in _slot_btns.size():
		var on := i + 1 == slot
		(_slot_btns[i] as ArcadeButton).face = game.color if on else (Tokens.SURFACE_3 if Codes.has_slot(i + 1) else Tokens.SURFACE_2)
	for b in _brush_btns:
		(b as ArcadeButton).face = game.color2 if b.get_meta("brush") == brush else Tokens.SURFACE_3
	var n := 0
	for row in rows:
		for ch in str(row).trim_prefix(">"):
			if ch != ".":
				n += 1
	if _status:
		_status.text = "Slot %d  ·  %d bricks%s" % [slot, n, "" if Codes.playable(rows) else "  ·  needs a breakable brick"]
	if grid:
		grid.queue_redraw()


func handle_back() -> bool:
	return false


## The paintable wall. Tap or drag to paint; the slide brush toggles a row once per touch.
class BrickGrid:
	extends Control
	var editor
	var _last := Vector2i(-1, -1)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func cell_size() -> Vector2:
		# Taller than in-game bricks so each cell is a comfortable touch target on phones.
		return Vector2(size.x / 10.0, minf(size.y / 12.0, size.x / 10.0 * 0.85))

	func cell_at(p: Vector2) -> Vector2i:
		var cs := cell_size()
		return Vector2i(int(p.x / cs.x), int(p.y / cs.y))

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
		var full := Rect2(Vector2.ZERO, Vector2(cs.x * 10, cs.y * 12))
		draw_rect(full.grow(6), Color("#10162e"))
		draw_rect(full.grow(6), Color(editor.game.color, 0.35), false, 3)
		var font := ThemeDB.fallback_font
		for r in editor.rows.size():
			var s: String = str(editor.rows[r])
			var moving := s.begins_with(">")
			s = s.trim_prefix(">")
			if moving:
				draw_rect(Rect2(Vector2(0, r * cs.y), Vector2(full.size.x, cs.y)), Color(editor.game.color2, 0.12))
			for c in mini(10, s.length()):
				var rr := Rect2(Vector2(c, r) * cs, cs).grow(-3)
				var ch := s[c]
				if ch == ".":
					draw_rect(rr, Color(1, 1, 1, 0.04))
					continue
				var col := Color(CELL_COLORS[ch])
				draw_rect(rr, col.darkened(0.2))
				draw_rect(Rect2(rr.position, Vector2(rr.size.x, rr.size.y - 5)), col)
				# Label every brick so types never rely on colour alone.
				var txt: String = {"#": "S", "x": "*"}.get(ch, ch)
				draw_string(font, rr.position + Vector2(0, rr.size.y * 0.72), txt, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, int(cs.y * 0.55), Tokens.BG_BOTTOM)
			if moving:   # sliding row: arrows at both ends
				var y: float = r * cs.y + cs.y * 0.5
				for sx in [1.0, -1.0]:
					var x: float = 4.0 if sx > 0 else full.end.x - 4.0
					draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 10 * sx, y - 7), Vector2(x + 10 * sx, y + 7)]), Color(editor.game.color2))
