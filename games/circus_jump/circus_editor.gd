extends Screen
## Circus Jump show editor, modelled on Brick Breaker's level editor. Paint a
## 40-column show (10 columns on screen, page with the arrows) with platforms,
## moving platforms, trampolines, tightrope, hoops, hazards and stars. Six
## slots are saved on every change. Check runs the autopilot (see
## circus_custom.gd); only shows it can finish can be shared as a "CJ1-" code.
## Opened from the hub's "Show editor" mode (circus_game hosts it).

const Custom := preload("res://games/circus_jump/circus_custom.gd")
const GAME := "circus_jump"
const VIEW_COLS := 10
const BRUSHES := [
	{"id": ".", "key": "erase", "name": "Erase"},
	{"id": "=", "key": "platform", "name": "Platform"},
	{"id": "~", "key": "moving", "name": "Moving"},
	{"id": "T", "key": "tramp", "name": "Trampoline"},
	{"id": "-", "key": "rope", "name": "Tightrope"},
	{"id": "O", "key": "hoop", "name": "Hoop"},
	{"id": "^", "key": "hazard", "name": "Hazard"},
	{"id": "*", "key": "star", "name": "Star"},
]
const COLORS := {"=": "#ffc93c", "~": "#ff9f5a", "T": "#3ad1c8", "-": "#e9dcc0", "O": "#ff5a7a", "^": "#3a7bd5", "*": "#ffd23c"}

var game: GameDescriptor
var slot := 1
var layout: Dictionary = {}
var brush := "="
var page := 0                 # first visible column = page * VIEW_COLS
var grid: ShowGrid
var last_check: Dictionary = {}
var _checked_code := ""      # code of the layout last_check belongs to
var _slot_btns: Array = []
var _brush_btns: Array = []
var _status: Label
var _check_l: Label
var _page_l: Label


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game
	scrolling = false


func _build() -> void:
	add_header("Show editor")
	slot = Custom.current_slot()
	layout = Custom.load_slot(slot)

	var slots := UIKit.hbox(8)
	for n in range(1, Custom.SLOTS + 1):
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
		b.name = "Brush_" + str(br.key)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("brush", br.id)
		pal.add_child(b)
		_brush_btns.append(b)
	body.add_child(pal)

	var nav := UIKit.hbox(10)
	var prev := UIKit.icon_button("left", func(): set_page(page - 1))
	prev.name = "PagePrev"
	nav.add_child(prev)
	_page_l = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	_page_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(_page_l)
	var nxt := UIKit.icon_button("right", func(): set_page(page + 1))
	nxt.name = "PageNext"
	nav.add_child(nxt)
	body.add_child(nav)

	grid = ShowGrid.new()
	grid.name = "ShowGrid"
	grid.editor = self
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.custom_minimum_size = Vector2(0, 300)
	body.add_child(grid)

	_status = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(_status)
	_check_l = UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_CENTER, true)
	_check_l.name = "CheckResult"
	body.add_child(_check_l)

	var acts := UIKit.hbox(10)
	var play := UIKit.button("Play", "PrimaryButton", "play", play_show, Tokens.BUTTON_H_SM, game.color)
	play.name = "PlayCustom"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(play)
	var chk := UIKit.button("Check", "SecondaryButton", "check", func(): run_check(true), Tokens.BUTTON_H_SM)
	chk.name = "CheckShow"
	chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(chk)
	var clear := UIKit.button("Clear", "GhostButton", "close", func():
		UI.confirm("Clear this show?", "Slot %d will be emptied." % slot, "Clear", clear_show), Tokens.BUTTON_H_SM)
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
	Custom.set_slot(n)
	layout = Custom.load_slot(n)
	page = 0
	_refresh()


func select_brush(id: String) -> void:
	brush = id
	_refresh()


func set_page(p: int) -> void:
	page = clampi(p, 0, Custom.COLS / VIEW_COLS - 1)
	_refresh()


## Paints a cell of the visible page (c is 0..VIEW_COLS-1). Returns true if it changed.
func paint(c: int, r: int, quiet := false) -> bool:
	if c < 0 or c >= VIEW_COLS:
		return false
	var col := page * VIEW_COLS + c
	if brush in ["O", "^"] and r >= 0 and r < Custom.ROWS and not Custom.item_fits(brush, Custom.terrain_at(layout, col, r)):
		if not quiet:
			UI.toast("Put hoops and hazards on a platform or tightrope", "info", Tokens.TEXT_MUTED)
		return false
	if not Custom.paint(layout, col, r, brush):
		return false
	Custom.save_slot(slot, layout)
	Audio.play("tick", 1.4, -8.0)
	_refresh()
	return true


func clear_show() -> void:
	layout = Custom.blank()
	Custom.save_slot(slot, layout)
	_refresh()


## Runs the autopilot on the current show (cached per layout).
func run_check(toast := false) -> Dictionary:
	var code := Custom.encode(layout)
	if code != _checked_code or last_check.is_empty():
		last_check = Custom.check(layout)
		_checked_code = code
	if toast:
		UI.toast(str(last_check.reason), "check" if last_check.ok else "close", Tokens.SUCCESS if last_check.ok else Tokens.DANGER)
	_refresh()
	return last_check


func play_show() -> void:
	if Custom.piece_count(layout) == 0:
		UI.toast("Paint some platforms first", "info", Tokens.DANGER)
		return
	Router.goto(game.scene, {"game_id": GAME, "mode": "custom", "code": Custom.encode(layout), "slot": slot})


## Copies the share code. Only shows the autopilot can finish are shared.
func copy_code() -> String:
	var res := run_check()
	if not res.ok:
		UI.toast(str(res.reason), "close", Tokens.DANGER)
		return ""
	var code := Custom.encode(layout)
	DisplayServer.clipboard_set(code)
	UI.toast("Show code copied", "check", Tokens.SUCCESS)
	return code


## Loads a share code into the current slot. Returns false (with a toast) if invalid.
func import_code(code: String) -> bool:
	var got := Custom.decode(code)
	if got.is_empty() or Custom.piece_count(got) == 0:
		UI.toast("That isn't a valid show code", "close", Tokens.DANGER)
		return false
	layout = got
	Custom.save_slot(slot, layout)
	page = 0
	UI.toast("Show loaded into slot %d" % slot, "check", Tokens.SUCCESS)
	run_check()
	return true


func _refresh() -> void:
	for i in _slot_btns.size():
		var on := i + 1 == slot
		(_slot_btns[i] as ArcadeButton).face = game.color if on else (Tokens.SURFACE_3 if Custom.has_slot(i + 1) else Tokens.SURFACE_2)
	for b in _brush_btns:
		(b as ArcadeButton).face = game.color2 if b.get_meta("brush") == brush else Tokens.SURFACE_3
	if _page_l:
		_page_l.text = "Columns %d-%d of %d" % [page * VIEW_COLS + 1, page * VIEW_COLS + VIEW_COLS, Custom.COLS]
	if _status:
		_status.text = "Slot %d  ·  %d pieces  ·  %d stars  ·  %d columns" % [slot, Custom.piece_count(layout), Custom.star_count(layout), Custom.used_cols(layout)]
	if _check_l:
		var fresh := not last_check.is_empty() and _checked_code == Custom.encode(layout)
		_check_l.text = str(last_check.reason) if fresh else "Not checked yet: tap Check to let the autopilot try it"
		_check_l.add_theme_color_override("font_color", (Tokens.SUCCESS if last_check.ok else Tokens.DANGER) if fresh else Tokens.TEXT_MUTED)
	if grid:
		grid.queue_redraw()


func handle_back() -> bool:
	return false


## The paintable page: 10 columns x 6 rows. Tap or drag to paint.
class ShowGrid:
	extends Control
	var editor
	var _last := Vector2i(-1, -1)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func cell_size() -> Vector2:
		return Vector2(size.x / VIEW_COLS, minf(size.y / Custom.ROWS, size.x / VIEW_COLS))

	func cell_at(p: Vector2) -> Vector2i:
		var cs := cell_size()
		return Vector2i(int(p.x / cs.x), int(p.y / cs.y))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_last = cell_at(e.position)
				editor.paint(_last.x, _last.y)
			accept_event()
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var c := cell_at(e.position)
			if c != _last:
				_last = c
				editor.paint(c.x, c.y, true)
			accept_event()

	func _draw() -> void:
		var cs := cell_size()
		var full := Rect2(Vector2.ZERO, Vector2(cs.x * VIEW_COLS, cs.y * Custom.ROWS))
		draw_rect(full.grow(6), Color("#2d2a6b"))
		draw_rect(full.grow(6), Color(editor.game.color, 0.35), false, 3)
		var font := ThemeDB.fallback_font
		var lay: Dictionary = editor.layout
		var c0: int = editor.page * VIEW_COLS
		for c in VIEW_COLS:
			var col := c0 + c
			draw_string(font, Vector2(c * cs.x, full.end.y + 22), str(col + 1), HORIZONTAL_ALIGNMENT_CENTER, cs.x, 16, Color(1, 1, 1, 0.4))
			for r in Custom.ROWS:
				var rr := Rect2(Vector2(c, r) * cs, cs).grow(-2)
				draw_rect(rr, Color(1, 1, 1, 0.04 if r < Custom.ROWS - 1 else 0.08))
				var t: String = Custom.terrain_at(lay, col, r)
				var it: String = Custom.item_at(lay, col, r)
				var bar := Rect2(Vector2(rr.position.x, rr.end.y - cs.y * 0.22), Vector2(rr.size.x, cs.y * 0.22))
				match t:
					"=", "~":
						draw_rect(bar, Color(COLORS[t]))
						if t == "~":
							draw_string(font, bar.position + Vector2(0, bar.size.y * 0.9), "~", HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, int(cs.y * 0.22), Tokens.BG_BOTTOM)
					"T":
						draw_rect(bar, Color("#1b1b2b"))
						draw_rect(Rect2(bar.position, Vector2(bar.size.x, 5)), Color(COLORS.T))
					"-":
						draw_line(Vector2(rr.position.x, bar.position.y + 4), Vector2(rr.end.x, bar.position.y + 4), Color(COLORS["-"]), 4)
				var mid := rr.get_center() - Vector2(0, cs.y * 0.12)
				var ir := cs.y * 0.26
				match it:
					"O":
						draw_arc(mid, ir, 0, TAU, 20, Color(COLORS.O), 4)
					"^":
						if t == "-":
							draw_circle(mid + Vector2(0, ir * 0.6), ir * 0.6, Color("#f4f6ff"))
						else:
							draw_rect(Rect2(mid + Vector2(-ir * 0.6, 0), Vector2(ir * 1.2, ir)), Color(COLORS["^"]))
					"*":
						ArcadeIcon.paint(self, "star", Rect2(mid - Vector2(ir, ir), Vector2(ir, ir) * 2.0), Color(COLORS["*"]))
				# Label every piece so it never relies on colour alone.
				if t != "." or it != ".":
					draw_string(font, rr.position + Vector2(3, 14), t + it, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.55))
		if editor.page == 0:   # the opening floor and the performer start to the left of column 1
			draw_rect(Rect2(Vector2(0, full.end.y - 4), Vector2(6, 4)), Color("#5ee38a"))
