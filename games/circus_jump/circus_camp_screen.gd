extends Screen
## Circus Jump base-building screen (hub mode "camp", hosted by circus_game).
## A drawn camp at the top grows with every build; below it, one card per
## structure with its level, current perk, next level and a Build / Upgrade
## button. Costs are coins; each level also needs a number of Circus stars.

const Camp := preload("res://games/circus_jump/circus_camp.gd")
const GAME := "circus_jump"

var game: GameDescriptor
var view: CampView
var _summary: Label
var _cards := {}          # id -> {level: Label, now: Label, next: Label, btn: Button}


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Circus camp")
	view = CampView.new()
	view.name = "CampView"
	view.custom_minimum_size = Vector2(0, 340)
	body.add_child(view)
	_summary = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
	_summary.name = "CampSummary"
	body.add_child(_summary)
	body.add_child(UIKit.label("Perks work in Continue and Grand show. Daily, Practice, custom shows and ghost races stay fair.", "Small", HORIZONTAL_ALIGNMENT_CENTER, true))
	for s in Camp.STRUCTURES:
		body.add_child(_card(s))
	_refresh()


func _card(s: Dictionary) -> Control:
	var c := UIKit.card()
	c.name = "Camp_" + str(s.id)
	var h := UIKit.hbox(12)
	h.add_child(ArcadeIcon.make(str(s.icon), 44, Color(game.color2)))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIKit.hbox(8)
	var name_l := UIKit.label(str(s.name), "Heading")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	top.add_child(name_l)
	var lv_l := UIKit.label("", "Small")
	top.add_child(lv_l)
	v.add_child(top)
	var now_l := UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(now_l)
	var next_l := UIKit.label("", "Small", HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(next_l)
	h.add_child(v)
	var b := UIKit.button("Build", "PrimaryButton", "up", upgrade.bind(str(s.id)), Tokens.BUTTON_H_SM, game.color)
	b.name = "Upgrade_" + str(s.id)
	b.custom_minimum_size.x = 210
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	c.add_child(h)
	var btn_l: Label = b.content.get_children().filter(func(n): return n is Label)[0]
	btn_l.name = "Caption"
	_cards[s.id] = {"level": lv_l, "now": now_l, "next": next_l, "btn": b, "btn_l": btn_l}
	return c


## Builds / upgrades a structure. Returns true if it was built.
func upgrade(id: String) -> bool:
	var chk := Camp.can_upgrade(id)
	if not chk.ok:
		UI.toast(str(chk.reason), "close", Tokens.DANGER)
		return false
	var lv := Camp.level(id) + 1
	if not Camp.upgrade(id):
		return false
	Audio.play("levelup", 1.2)
	UI.haptic(20)
	UI.toast("%s %s" % [Camp.def(id).name, "built!" if lv == 1 else "upgraded to level %d" % lv], "check", Tokens.SUCCESS)
	view.flash(id)
	_refresh()
	return true


func _refresh() -> void:
	_summary.text = "Camp %d/%d · %d stars · %s" % [Camp.total_levels(), Camp.max_total(), Camp.stars(), Camp.perk_summary()]
	for s in Camp.STRUCTURES:
		var id: String = s.id
		var w: Dictionary = _cards[id]
		var lv := Camp.level(id)
		var mx := Camp.max_level(id)
		w.level.text = "Lv %d/%d" % [lv, mx]
		w.now.text = ("Now: " + str(s.levels[lv - 1].text)) if lv > 0 else "Not built yet"
		w.now.add_theme_color_override("font_color", Tokens.SUCCESS if lv > 0 else Tokens.TEXT_MUTED)
		var nx := Camp.next(id)
		var btn: ArcadeButton = w.btn
		if nx.is_empty():
			w.next.text = "Fully upgraded"
			w.next.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
			w.btn_l.text = "Max"
			btn.face = Tokens.SURFACE_3
			continue
		var chk := Camp.can_upgrade(id)
		w.next.text = ("Next: " + str(nx.text)) if chk.ok else str(chk.reason)
		w.next.add_theme_color_override("font_color", Tokens.TEXT_MUTED if chk.ok else Tokens.DANGER)
		w.btn_l.text = "%s %d" % ["Build" if lv == 0 else "Upgrade", int(nx.cost)]
		btn.face = game.color if chk.ok else Tokens.SURFACE_3
	view.queue_redraw()


## The camp itself, drawn in the game's style: a night field with the big top
## in the middle, grandstands, snack stalls, animal pens and spotlight poles.
## Empty plots show as dashed outlines; every level adds visible detail.
class CampView:
	extends Control
	var _flash_id := ""
	var _flash_t := 0.0
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func flash(id: String) -> void:
		_flash_id = id
		_flash_t = 0.8

	func _process(delta: float) -> void:
		_t += delta
		if _flash_t > 0.0:
			_flash_t = maxf(0.0, _flash_t - delta)
		if not Settings.reduced_motion or _flash_t > 0.0:
			queue_redraw()

	func _lv(id: String) -> int:
		return Camp.level(id)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var ground := h * 0.72
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1b1840"))
		for k in 24:   # stars
			var sp := Vector2(fposmod(k * 97.3, w), fposmod(k * 41.7, ground * 0.6))
			var tw := 0.6 + 0.4 * sin(_t * 2.0 + k)
			draw_circle(sp, 2.0, Color(1, 1, 0.85, 0.5 * tw))
		draw_rect(Rect2(Vector2(0, ground), Vector2(w, h - ground)), Color("#3a5a2a"))
		draw_rect(Rect2(Vector2(0, ground), Vector2(w, 6)), Color("#5a8a3a"))
		_lights(Rect2(Vector2(0, 0), Vector2(w, ground)), _lv("lights"))
		_stands(Rect2(Vector2(w * 0.02, ground - h * 0.34), Vector2(w * 0.26, h * 0.34)), _lv("stands"))
		_big_top(Vector2(w * 0.5, ground), minf(w * 0.22, h * 0.55), _lv("big_top"))
		_stalls(Rect2(Vector2(w * 0.73, ground - h * 0.2), Vector2(w * 0.25, h * 0.2)), _lv("stalls"))
		_pens(Rect2(Vector2(w * 0.05, ground + 8), Vector2(w * 0.36, h - ground - 14)), _lv("pens"))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, h - 8), tr("CIRCUS CAMP"), HORIZONTAL_ALIGNMENT_RIGHT, w - 12, 18, Color(1, 1, 1, 0.35))

	func _glow(id: String, r: Rect2) -> void:
		if _flash_id == id and _flash_t > 0.0:
			draw_rect(r.grow(10), Color(1, 0.85, 0.3, 0.35 * _flash_t))

	func _plot(r: Rect2, label: String) -> void:
		var c := Color(1, 1, 1, 0.35)
		var x := r.position.x
		while x < r.end.x:
			draw_line(Vector2(x, r.end.y), Vector2(minf(x + 8, r.end.x), r.end.y), c, 2)
			draw_line(Vector2(x, r.position.y), Vector2(minf(x + 8, r.end.x), r.position.y), c, 2)
			x += 16
		var y := r.position.y
		while y < r.end.y:
			draw_line(Vector2(r.position.x, y), Vector2(r.position.x, minf(y + 8, r.end.y)), c, 2)
			draw_line(Vector2(r.end.x, y), Vector2(r.end.x, minf(y + 8, r.end.y)), c, 2)
			y += 16
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.get_center().y + 7), "+ " + tr(label), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, c)

	func _big_top(base: Vector2, rad: float, lv: int) -> void:
		var r := Rect2(base - Vector2(rad, rad * 1.4), Vector2(rad * 2.0, rad * 1.4))
		_glow("big_top", r)
		if lv == 0:
			_plot(r.grow(-rad * 0.2), "BIG TOP")
			return
		var s: float = [0.7, 0.85, 1.0][lv - 1]
		var hw := rad * s
		var ht := rad * 1.25 * s
		var stripes := 4 + lv * 2
		# Canvas: alternating red / cream stripes on a scalloped bell.
		for i in stripes:
			var a0 := -hw + hw * 2.0 * i / stripes
			var a1 := -hw + hw * 2.0 * (i + 1) / stripes
			var col := Color("#e0413b") if i % 2 == 0 else Color("#f3e3c6")
			draw_colored_polygon(PackedVector2Array([base + Vector2(0, -ht), base + Vector2(a1, -ht * 0.35), base + Vector2(a1, 0), base + Vector2(a0, 0), base + Vector2(a0, -ht * 0.35)]), col)
		for i in stripes:
			var cx := -hw + hw * 2.0 * (i + 0.5) / stripes
			draw_circle(base + Vector2(cx, -ht * 0.35), hw / stripes, Color("#c23b3b"))
		# Entrance
		draw_colored_polygon(PackedVector2Array([base + Vector2(-hw * 0.18, 0), base + Vector2(0, -ht * 0.3), base + Vector2(hw * 0.18, 0)]), Color("#2a1630"))
		draw_line(base + Vector2(0, -ht), base + Vector2(0, -ht - 22), Color("#f4f6ff"), 3)
		draw_colored_polygon(PackedVector2Array([base + Vector2(0, -ht - 22), base + Vector2(20, -ht - 16), base + Vector2(0, -ht - 10)]), Color("#ffc93c"))
		if lv >= 2:   # bunting
			for i in 9:
				var p := base + Vector2(-hw + hw * 2.0 * i / 8.0, -ht * 0.35 - 6 - sin(i * 0.4) * 4)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(6, 0), p + Vector2(0, 10)]), Tokens.VIVID[i % Tokens.VIVID.size()])
		if lv >= 3:   # star on top
			ArcadeIcon.paint(self, "star", Rect2(base + Vector2(-16, -ht - 58), Vector2(32, 32)), Color("#ffc93c"))

	func _stands(r: Rect2, lv: int) -> void:
		_glow("stands", r)
		if lv == 0:
			_plot(r, "STANDS")
			return
		var tier_h := r.size.y / 3.0
		for k in lv:
			var y := r.end.y - tier_h * (k + 1)
			var x0 := r.position.x + k * r.size.x * 0.12
			draw_rect(Rect2(Vector2(x0, y), Vector2(r.end.x - x0, tier_h)), Color("#8a5a3a").lightened(k * 0.08))
			draw_rect(Rect2(Vector2(x0, y), Vector2(r.end.x - x0, 6)), Color("#c98f1c"))
			var n := int((r.end.x - x0) / 22.0)
			for j in n:   # the crowd
				var bob := 0.0 if Settings.reduced_motion else sin(_t * 4.0 + j + k) * 2.0
				draw_circle(Vector2(x0 + 11 + j * 22, y - 8 + bob), 7, Tokens.VIVID[(j + k) % Tokens.VIVID.size()])

	func _stalls(r: Rect2, lv: int) -> void:
		_glow("stalls", r)
		if lv == 0:
			_plot(r, "STALLS")
			return
		var sw := r.size.x / 3.0
		for k in lv:
			var x := r.end.x - sw * (k + 1)
			var box := Rect2(Vector2(x + 4, r.position.y + r.size.y * 0.35), Vector2(sw - 8, r.size.y * 0.65))
			draw_rect(box, Color("#f3e3c6"))
			draw_rect(Rect2(box.position + Vector2(6, 12), Vector2(box.size.x - 12, box.size.y * 0.3)), Color("#2a1630"))
			var cols := [Color("#3ad1c8"), Color("#ff8fb3"), Color("#ffc93c")]
			for j in 4:   # striped awning
				var ax := box.position.x + box.size.x * j / 4.0
				draw_rect(Rect2(Vector2(ax, box.position.y - 14), Vector2(box.size.x / 4.0, 16)), cols[k] if j % 2 == 0 else Color.WHITE)
			draw_circle(box.get_center() + Vector2(0, box.size.y * 0.25), 5, cols[k])

	func _pens(r: Rect2, lv: int) -> void:
		_glow("pens", r)
		if lv == 0:
			_plot(r, "PENS")
			return
		var fence := Color("#c98f1c")
		draw_line(Vector2(r.position.x, r.end.y - 6), Vector2(r.end.x, r.end.y - 6), fence, 4)
		draw_line(Vector2(r.position.x, r.position.y + 6), Vector2(r.end.x, r.position.y + 6), fence, 3)
		var x := r.position.x
		while x <= r.end.x:
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), fence, 4)
			x += 26
		var c := r.get_center()
		# A pony (level 1) and an elephant (level 2), drawn in blocks.
		var pony := c + Vector2(-r.size.x * 0.22, 4)
		draw_rect(Rect2(pony + Vector2(-16, -10), Vector2(32, 14)), Color("#f3e3c6"))
		draw_rect(Rect2(pony + Vector2(12, -20), Vector2(10, 14)), Color("#f3e3c6"))
		for lx in [-14, 10]:
			draw_rect(Rect2(pony + Vector2(lx, 4), Vector2(4, 8)), Color("#f3e3c6"))
		draw_rect(Rect2(pony + Vector2(8, -22), Vector2(6, 10)), Color("#ff5a7a"))
		if lv >= 2:
			var el := c + Vector2(r.size.x * 0.2, 2)
			draw_circle(el, 16, Color("#9aa3c7"))
			draw_circle(el + Vector2(16, -6), 10, Color("#9aa3c7"))
			draw_line(el + Vector2(24, -2), el + Vector2(28, 12), Color("#9aa3c7"), 5)
			for lx in [-10, 6]:
				draw_rect(Rect2(el + Vector2(lx, 10), Vector2(6, 8)), Color("#9aa3c7"))
			draw_rect(Rect2(el + Vector2(-8, -18), Vector2(16, 6)), Color("#ff5a7a"))

	func _lights(r: Rect2, lv: int) -> void:
		var spots := [r.size.x * 0.32, r.size.x * 0.68, r.size.x * 0.9]
		var plot := Rect2(Vector2(spots[0] - 20, r.end.y - r.size.y * 0.75), Vector2(40, r.size.y * 0.75))
		_glow("lights", plot)
		if lv == 0:
			draw_string(ThemeDB.fallback_font, Vector2(spots[0] - 70, r.position.y + 26), tr("+ SPOTLIGHTS"), HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color(1, 1, 1, 0.35))
			return
		for k in lv:
			var x: float = spots[k]
			var top := Vector2(x, r.end.y - r.size.y * 0.75)
			var sway := 0.0 if Settings.reduced_motion else sin(_t * 0.8 + k * 2.0) * 40.0
			draw_colored_polygon(PackedVector2Array([top + Vector2(-8, 0), top + Vector2(8, 0), top + Vector2(60 + sway, -top.y + r.position.y), top + Vector2(-60 + sway, -top.y + r.position.y)]), Color(1, 1, 0.8, 0.12))
			draw_line(top, Vector2(x, r.end.y), Color("#5a5a7a"), 5)
			draw_rect(Rect2(top + Vector2(-10, -8), Vector2(20, 12)), Color("#ffc93c"))
