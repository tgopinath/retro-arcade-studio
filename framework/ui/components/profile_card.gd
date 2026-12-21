class_name ProfileCard
extends PanelContainer
## Player profile card: avatar inside a frame, the chosen title and a short
## stat line. Shown on a game's hub (with an Edit button that opens the
## profile screen) and, in compact form, on the game-over card. Everything is
## drawn in code. Data comes from Profile.

const PROFILE_SCREEN := "res://framework/ui/screens/profile_screen.gd"
const FRAME_STYLES := ["ring", "double", "scales", "spikes", "laurel", "crown", "rays", "stars"]

var game_id := ""
var badge: Badge
var title_label: Label


## Full hub card (editable) or compact strip for result screens.
static func make(gid: String, editable := true, compact := false) -> ProfileCard:
	var c := ProfileCard.new()
	c.name = "ProfileCard"
	c.game_id = gid
	c.theme_type_variation = "Inset" if compact else "Card"
	var g := Games.get_game(gid)
	var row := UIKit.hbox(16 if not compact else 12)
	c.badge = Badge.new()
	c.badge.name = "ProfileBadge"
	c.badge.custom_minimum_size = Vector2.ONE * (72.0 if compact else 116.0)
	c.badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.badge.game_color = g.color if g else Tokens.PRIMARY
	row.add_child(c.badge)
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	c.title_label = UIKit.label("", "Heading")
	c.title_label.name = "ProfileTitle"
	c.title_label.clip_text = true
	c.title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	txt.add_child(c.title_label)
	if not compact:
		var sub := UIKit.label(_stat_line(gid), "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
		sub.name = "ProfileStats"
		txt.add_child(sub)
	row.add_child(txt)
	if editable:
		var b := UIKit.button("Edit", "Button", "palette", func(): Router.goto(PROFILE_SCREEN, {"game_id": gid}), Tokens.BUTTON_H_SM)
		b.name = "EditProfile"
		b.custom_minimum_size.x = 150
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	c.add_child(row)
	c.refresh()
	return c


static func _stat_line(gid: String) -> String:
	var parts: Array = ["Best %d" % Scores.best(gid)]
	var frames := Profile.items(gid, "frame").size()
	if frames > 1:
		parts.append("%d/%d frames" % [Profile.unlocked_count(gid, "frame"), frames])
	var titles := Profile.items(gid, "title").size()
	if titles > 0:
		parts.append("%d/%d titles" % [Profile.unlocked_count(gid, "title"), titles])
	return "  ·  ".join(parts)


## Re-reads the saved picks.
func refresh() -> void:
	badge.avatar = Profile.selected(game_id, "avatar")
	badge.frame = Profile.selected(game_id, "frame")
	badge.queue_redraw()
	var t := Profile.selected(game_id, "title")
	if not t.is_empty():
		title_label.text = str(t.name)
	elif not badge.avatar.is_empty():
		title_label.text = str(badge.avatar.name)
	else:
		title_label.text = "Player"


## Avatar + frame, drawn in code. Set `avatar`/`frame` to item dictionaries.
class Badge:
	extends Control
	var avatar: Dictionary = {}
	var frame: Dictionary = {}
	var game_color := Tokens.PRIMARY
	var locked := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 * 0.74
		var fc := Color(frame.get("color", game_color))
		ProfileCard.paint_frame_back(self, str(frame.get("style", "ring")), c, r, fc)
		if avatar.is_empty():
			draw_circle(c, r, Color(game_color, 0.35))
			ArcadeIcon.paint(self, "heart", Rect2(c - Vector2(r, r) * 0.5, Vector2(r, r)), Tokens.TEXT)
		else:
			ProfileCard.paint_avatar(self, str(avatar.id), c, r, avatar.get("colors", []))
		ProfileCard.paint_frame(self, str(frame.get("style", "ring")), c, r, fc)
		if locked:
			draw_circle(c, r * 1.2, Color(0, 0, 0, 0.5))
			ArcadeIcon.paint(self, "lock", Rect2(c - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9), Tokens.TEXT)


# --- painters ------------------------------------------------------------------

static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), col)


static func _ellipse(c: Vector2, rx: float, ry: float, n := 20) -> Array:
	var out: Array = []
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


static func _star(c: Vector2, r_out: float, r_in: float, points := 5) -> Array:
	var out: Array = []
	for i in points * 2:
		var a := -PI * 0.5 + PI * i / points
		var rr := r_out if i % 2 == 0 else r_in
		out.append(c + Vector2(cos(a), sin(a)) * rr)
	return out


## Avatar face inside a circle of radius r. colors = [background, main, accent].
static func paint_avatar(ci: CanvasItem, id: String, c: Vector2, r: float, colors: Array) -> void:
	var bg := Color(colors[0]) if colors.size() > 0 else Tokens.SURFACE
	var main := Color(colors[1]) if colors.size() > 1 else Tokens.TEXT
	var acc := Color(colors[2]) if colors.size() > 2 else Tokens.ACCENT
	var ink := Color("#1b1b2b")
	ci.draw_circle(c, r, bg)
	match id:
		"fox":
			_poly(ci, [c + Vector2(-0.75, -0.15) * r, c + Vector2(-0.6, -0.85) * r, c + Vector2(-0.2, -0.5) * r], main)
			_poly(ci, [c + Vector2(0.75, -0.15) * r, c + Vector2(0.6, -0.85) * r, c + Vector2(0.2, -0.5) * r], main)
			_poly(ci, [c + Vector2(-0.72, -0.35) * r, c + Vector2(0.72, -0.35) * r, c + Vector2(0, 0.72) * r], main)
			_poly(ci, [c + Vector2(-0.3, 0.1) * r, c + Vector2(0.3, 0.1) * r, c + Vector2(0, 0.72) * r], acc)
			ci.draw_circle(c + Vector2(-0.28, -0.12) * r, r * 0.09, ink)
			ci.draw_circle(c + Vector2(0.28, -0.12) * r, r * 0.09, ink)
			ci.draw_circle(c + Vector2(0, 0.62) * r, r * 0.09, ink)
		"cat":
			_poly(ci, [c + Vector2(-0.62, -0.25) * r, c + Vector2(-0.55, -0.85) * r, c + Vector2(-0.15, -0.55) * r], main)
			_poly(ci, [c + Vector2(0.62, -0.25) * r, c + Vector2(0.55, -0.85) * r, c + Vector2(0.15, -0.55) * r], main)
			ci.draw_circle(c + Vector2(0, 0.05) * r, r * 0.62, main)
			_poly(ci, [c + Vector2(-0.08, 0.15) * r, c + Vector2(0.08, 0.15) * r, c + Vector2(0, 0.25) * r], acc)
			for s in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(0.24 * s, -0.08) * r, r * 0.1, Color("#5ee38a"))
				ci.draw_circle(c + Vector2(0.24 * s, -0.08) * r, r * 0.04, ink)
				ci.draw_line(c + Vector2(0.18 * s, 0.25) * r, c + Vector2(0.78 * s, 0.15) * r, Color(1, 1, 1, 0.7), maxf(1.0, r * 0.03))
				ci.draw_line(c + Vector2(0.18 * s, 0.3) * r, c + Vector2(0.78 * s, 0.38) * r, Color(1, 1, 1, 0.7), maxf(1.0, r * 0.03))
		"robot":
			ci.draw_line(c + Vector2(0, -0.55) * r, c + Vector2(0, -0.82) * r, main, maxf(2.0, r * 0.06))
			ci.draw_circle(c + Vector2(0, -0.85) * r, r * 0.1, acc)
			ci.draw_rect(Rect2(c + Vector2(-0.55, -0.55) * r, Vector2(1.1, 1.05) * r), main)
			ci.draw_rect(Rect2(c + Vector2(-0.42, -0.32) * r, Vector2(0.84, 0.3) * r), ink)
			ci.draw_circle(c + Vector2(-0.2, -0.17) * r, r * 0.09, acc)
			ci.draw_circle(c + Vector2(0.2, -0.17) * r, r * 0.09, acc)
			for i in 4:
				ci.draw_rect(Rect2(c + Vector2(-0.32 + i * 0.17, 0.2) * r, Vector2(0.11, 0.14) * r), ink)
		"ghost":
			var pts: Array = []
			for i in 13:
				var a := PI + PI * i / 12.0
				pts.append(c + Vector2(cos(a) * 0.55, -0.05 + sin(a) * 0.6) * r)
			for i in 7:
				var x := 0.55 - i * (1.1 / 6.0)
				pts.append(c + Vector2(x, 0.62 if i % 2 == 0 else 0.45) * r)
			_poly(ci, pts, main)
			ci.draw_circle(c + Vector2(-0.2, -0.12) * r, r * 0.12, acc)
			ci.draw_circle(c + Vector2(0.2, -0.12) * r, r * 0.12, acc)
			ci.draw_circle(c + Vector2(0, 0.18) * r, r * 0.08, ink)
		"alien":
			_poly(ci, _ellipse(c + Vector2(0, -0.02) * r, 0.55 * r, 0.7 * r), main)
			for s in [-1.0, 1.0]:
				var e := _ellipse(c + Vector2(0.24 * s, -0.08) * r, 0.18 * r, 0.26 * r, 14)
				_poly(ci, e, acc)
				ci.draw_circle(c + Vector2(0.2 * s, -0.16) * r, r * 0.05, Color(1, 1, 1, 0.8))
			ci.draw_line(c + Vector2(-0.12, 0.4) * r, c + Vector2(0.12, 0.4) * r, acc, maxf(2.0, r * 0.05))
		"frog":
			_poly(ci, _ellipse(c + Vector2(0, 0.15) * r, 0.72 * r, 0.5 * r), main)
			for s in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(0.36 * s, -0.3) * r, r * 0.24, main)
				ci.draw_circle(c + Vector2(0.36 * s, -0.3) * r, r * 0.15, Color.WHITE)
				ci.draw_circle(c + Vector2(0.36 * s, -0.27) * r, r * 0.08, ink)
				ci.draw_circle(c + Vector2(0.5 * s, 0.22) * r, r * 0.09, Color(acc, 0.6))
			ci.draw_arc(c + Vector2(0, 0.08) * r, r * 0.38, 0.35, PI - 0.35, 16, ink, maxf(2.0, r * 0.05))
		"owl":
			_poly(ci, [c + Vector2(-0.6, -0.4) * r, c + Vector2(-0.5, -0.78) * r, c + Vector2(-0.25, -0.5) * r], main)
			_poly(ci, [c + Vector2(0.6, -0.4) * r, c + Vector2(0.5, -0.78) * r, c + Vector2(0.25, -0.5) * r], main)
			_poly(ci, _ellipse(c + Vector2(0, 0.05) * r, 0.62 * r, 0.68 * r), main)
			for s in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(0.26 * s, -0.12) * r, r * 0.24, Color("#fff1e0"))
				ci.draw_circle(c + Vector2(0.26 * s, -0.12) * r, r * 0.12, acc)
				ci.draw_circle(c + Vector2(0.26 * s, -0.12) * r, r * 0.06, ink)
			_poly(ci, [c + Vector2(-0.09, 0.08) * r, c + Vector2(0.09, 0.08) * r, c + Vector2(0, 0.3) * r], acc)
		"astronaut":
			ci.draw_circle(c, r * 0.72, main)
			_poly(ci, _ellipse(c + Vector2(0, -0.04) * r, 0.5 * r, 0.38 * r), Color("#1b2a5a"))
			_poly(ci, _ellipse(c + Vector2(-0.16, -0.14) * r, 0.14 * r, 0.08 * r, 12), Color(acc, 0.8))
			ci.draw_rect(Rect2(c + Vector2(-0.12, 0.42) * r, Vector2(0.24, 0.12) * r), acc)
		"panda":
			for s in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(0.48 * s, -0.48) * r, r * 0.2, acc)
			ci.draw_circle(c + Vector2(0, 0.05) * r, r * 0.64, main)
			for s in [-1.0, 1.0]:
				_poly(ci, _ellipse(c + Vector2(0.24 * s, -0.04) * r, 0.14 * r, 0.19 * r, 12), acc)
				ci.draw_circle(c + Vector2(0.24 * s, -0.08) * r, r * 0.05, Color.WHITE)
			ci.draw_circle(c + Vector2(0, 0.22) * r, r * 0.08, acc)
		"dragon":
			for s in [-1.0, 1.0]:
				_poly(ci, [c + Vector2(0.3 * s, -0.45) * r, c + Vector2(0.55 * s, -0.9) * r, c + Vector2(0.5 * s, -0.35) * r], acc)
			_poly(ci, _ellipse(c + Vector2(0, 0.0) * r, 0.6 * r, 0.6 * r), main)
			_poly(ci, _ellipse(c + Vector2(0, 0.3) * r, 0.38 * r, 0.24 * r, 14), main.lightened(0.25))
			for s in [-1.0, 1.0]:
				_poly(ci, _ellipse(c + Vector2(0.24 * s, -0.15) * r, 0.12 * r, 0.09 * r, 12), acc)
				ci.draw_line(c + Vector2(0.24 * s, -0.22) * r, c + Vector2(0.24 * s, -0.08) * r, Color("#1b1b2b"), maxf(1.5, r * 0.04))
				ci.draw_circle(c + Vector2(0.1 * s, 0.3) * r, r * 0.04, Color("#1b1b2b"))
		_:
			ci.draw_circle(c, r * 0.5, main)


## Things drawn behind the avatar (rays sit behind the circle).
static func paint_frame_back(ci: CanvasItem, style: String, c: Vector2, r: float, col: Color) -> void:
	if style == "rays":
		for i in 16:
			var a := TAU * i / 16.0
			var w := 0.09
			_poly(ci, [c + Vector2(cos(a - w), sin(a - w)) * r, c + Vector2(cos(a), sin(a)) * r * (1.34 if i % 2 == 0 else 1.22), c + Vector2(cos(a + w), sin(a + w)) * r], Color(col, 0.9 if i % 2 == 0 else 0.6))


## Frame around an avatar of radius r.
static func paint_frame(ci: CanvasItem, style: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(3.0, r * 0.1)
	match style:
		"double":
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col, w * 0.8, true)
			ci.draw_arc(c, r + w * 1.6, 0, TAU, 48, col.lightened(0.3), w * 0.5, true)
		"scales":
			ci.draw_arc(c, r + w * 0.5, 0, TAU, 48, col.darkened(0.2), w, true)
			for i in 18:
				var a := TAU * i / 18.0
				var p := c + Vector2(cos(a), sin(a)) * (r + w * 0.6)
				ci.draw_circle(p, w * 0.75, col if i % 2 == 0 else col.lightened(0.3))
		"spikes":
			for i in 12:
				var a := TAU * i / 12.0
				var d := Vector2(cos(a), sin(a))
				var side := Vector2(-d.y, d.x)
				_poly(ci, [c + d * r + side * w * 0.9, c + d * (r + w * 2.4), c + d * r - side * w * 0.9], col.lightened(0.15))
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col, w, true)
		"laurel":
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col.darkened(0.3), w * 0.6, true)
			for s in [-1.0, 1.0]:
				for i in 6:
					var a: float = PI * 0.5 + s * (0.35 + i * 0.36)
					var p := c + Vector2(cos(a), sin(a)) * (r + w * 1.2)
					var tdir: Vector2 = Vector2(-sin(a), cos(a)) * s
					var leaf: Array = []
					for k in 8:
						var t := TAU * k / 8.0
						leaf.append(p + tdir * cos(t) * w * 1.1 + tdir.orthogonal() * sin(t) * w * 0.45)
					_poly(ci, leaf, col if i % 2 == 0 else col.lightened(0.25))
		"crown":
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col, w, true)
			var top := c + Vector2(0, -r - w * 0.2)
			var cw := r * 0.9
			var ch := r * 0.55
			_poly(ci, [top + Vector2(-cw * 0.5, 0), top + Vector2(-cw * 0.5, -ch), top + Vector2(-cw * 0.25, -ch * 0.45),
				top + Vector2(0, -ch * 1.1), top + Vector2(cw * 0.25, -ch * 0.45), top + Vector2(cw * 0.5, -ch), top + Vector2(cw * 0.5, 0)], col)
			ci.draw_circle(top + Vector2(0, -ch * 1.1), w * 0.6, Tokens.PRIMARY)
			ci.draw_circle(top + Vector2(0, -ch * 0.25), w * 0.55, Tokens.SECONDARY)
		"rays":
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col.lightened(0.2), w, true)
		"stars":
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col, w * 0.8, true)
			for i in 6:
				var a := -PI * 0.5 + TAU * i / 6.0
				var p := c + Vector2(cos(a), sin(a)) * (r + w * 0.5)
				_poly(ci, _star(p, w * 1.5, w * 0.65), Color.WHITE.lerp(col, 0.3))
		_:  # "ring"
			ci.draw_arc(c, r + w * 0.4, 0, TAU, 48, col, w, true)
