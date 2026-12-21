extends RefCounted
## Brick themes for Brick Breaker, drawn in code. A theme is a skin item in the
## "bricks" slot (bought and equipped on the Skins screen); its id picks the
## colours and drawing style below.
##
## Readability rules every theme keeps:
## - HP: bricks with more than one hit left show one pip per hit, lighter
##   colours mean fewer hits left, and damaged bricks show a crack.
## - Steel always has rivets and a cross brace; explosive bricks always have a
##   pulsing core inside a hazard ring. Neither depends on colour alone.
## - Colour-blind setting: normal bricks use the Okabe–Ito palette in every
##   theme, and steel/explosive shape marks are shown even in Classic.
## - High contrast: dark outlines on every brick and the HP number printed on it.

const DEFAULT := "bt_classic"

const THEMES := {
	"bt_classic": {"style": "classic", "palette": [], "steel": "#8a93b8", "explode": "#ff6b3d", "field": "#10162e", "pip": "#000000"},
	"bt_neon": {"style": "neon", "palette": ["#ff3df2", "#3dfcff", "#7dff3d", "#ffe83d", "#ff8a3d", "#9a6bff"],
			"steel": "#c4cce8", "explode": "#ff3d3d", "field": "#07081a", "pip": "#ffffff"},
	"bt_candy": {"style": "candy", "palette": ["#ff9ec7", "#ffd36e", "#8fe8bb", "#9cc2ff", "#d7a8ff", "#ffb38a"],
			"steel": "#7d84a3", "explode": "#ff4a5a", "field": "#2a1838", "pip": "#3a2240"},
	"bt_temple": {"style": "temple", "palette": ["#e0c48e", "#c98f4a", "#d9a86a", "#b87a48", "#e8d4a8"],
			"steel": "#4c4f5e", "explode": "#d8452a", "field": "#1e140c", "pip": "#3a2614"},
	"bt_kolam": {"style": "kolam", "palette": ["#b5452f", "#2f7a5f", "#7a3f8a", "#c2801e", "#2f548f"],
			"steel": "#6e7488", "explode": "#ff5a2a", "field": "#1a1020", "pip": "#fff6e6"},
}

const KOLAM_WHITE := Color("#fff6e6")


static func get_theme(id: String) -> Dictionary:
	return THEMES.get(id, THEMES[DEFAULT])


## Colours for normal bricks: the theme's own palette, the studio palette for
## Classic, and always the colour-blind-safe palette when that setting is on.
static func brick_palette(id: String, base: Array) -> Array:
	if Settings.colorblind:
		return Tokens.CB_SAFE
	var p: Array = get_theme(id).palette
	return base if p.is_empty() else p


static func brick_color(id: String, br: Dictionary, base: Array) -> Color:
	var th := get_theme(id)
	match br.kind:
		"steel": return Color(th.steel)
		"explode": return Color(th.explode)
	var pal := brick_palette(id, base)
	return Color(pal[(br.r + br.max) % pal.size()]).lerp(Color.WHITE, 0.15 * (br.max - br.hp))


static func high_contrast() -> bool:
	return bool(Settings.get_value("high_contrast"))


## Draws one live brick into canvas `ci` (a CanvasItem). t = animation clock.
static func draw_brick(ci: CanvasItem, id: String, r: Rect2, br: Dictionary, col: Color, t: float, sb: StyleBoxFlat) -> void:
	var th := get_theme(id)
	var style: String = th.style
	match style:
		"neon": _neon(ci, r, col)
		"candy": _candy(ci, r, col, sb)
		"temple": _temple(ci, r, col)
		"kolam": _kolam(ci, r, col)
		_: _classic(ci, r, col)
	var marks := style != "classic" or high_contrast() or Settings.colorblind
	if br.kind == "steel":
		if marks:
			_steel_marks(ci, r, col)
	elif br.kind == "explode":
		if marks:
			ci.draw_arc(r.get_center(), 12.0, 0, TAU, 20, Color(0, 0, 0, 0.55), 3.0, true)
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4.0
				ci.draw_line(r.get_center() + Vector2.from_angle(a) * 13.0, r.get_center() + Vector2.from_angle(a) * 18.0, Color(0, 0, 0, 0.55), 3.0)
		ci.draw_circle(r.get_center(), 8 + sin(t * 8.0) * 2, Color("#fff2a8"))
	elif br.kind == "normal":
		if br.hp < br.max and style != "classic":
			_crack(ci, r, br.hp)
		if br.hp > 1:
			var pip := Color(th.pip)
			for k in br.hp:
				var p := r.get_center() + Vector2((k - (br.hp - 1) * 0.5) * 12, 0)
				if style == "classic":
					ci.draw_circle(p, 3, Color(0, 0, 0, 0.35))
				else:
					ci.draw_circle(p, 4.5, Color(pip, 0.9))
					ci.draw_circle(p, 2.5, col.lightened(0.35) if pip.get_luminance() < 0.5 else col.darkened(0.5))
	if high_contrast():
		ci.draw_rect(r, Color.BLACK, false, 2.0)
		if br.kind == "normal":
			var font := ThemeDB.fallback_font
			var fg := Color.BLACK if col.get_luminance() > 0.45 else Color.WHITE
			ci.draw_string(font, Vector2(r.end.x - 18, r.position.y + 17), str(br.hp), HORIZONTAL_ALIGNMENT_CENTER, 16, 16, fg)


static func _classic(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(r.grow(4), Color(col, 0.16))                   # glow
	ci.draw_rect(r, col.darkened(0.2))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y - 6)), col)
	ci.draw_rect(Rect2(r.position + Vector2(6, 4), Vector2(r.size.x * 0.4, 4)), Color(1, 1, 1, 0.4))


## Dark glass with a glowing tube outline.
static func _neon(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(r.grow(5), Color(col, 0.10))
	ci.draw_rect(r.grow(2), Color(col, 0.22))
	ci.draw_rect(r, col.darkened(0.78))
	ci.draw_rect(r.grow(-1.5), col, false, 3.0)
	ci.draw_rect(r.grow(-4), Color(col.lightened(0.6), 0.55), false, 1.0)


## Rounded sweets with diagonal sugar stripes.
static func _candy(ci: CanvasItem, r: Rect2, col: Color, sb: StyleBoxFlat) -> void:
	sb.bg_color = col
	sb.set_corner_radius_all(int(minf(r.size.y * 0.45, 12.0)))
	sb.border_color = col.darkened(0.25)
	sb.border_width_bottom = 5
	sb.border_width_top = 0
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.shadow_size = 0
	ci.draw_style_box(sb, r)
	var stripe := Color(1, 1, 1, 0.38)
	var h := r.size.y - 8.0
	var x := r.position.x + 6.0
	while x < r.end.x - 6.0:
		var a := Vector2(x, r.end.y - 6.0)
		var b := a + Vector2(h * 0.7, -h)
		if b.x > r.end.x - 6.0:
			var k := (r.end.x - 6.0 - a.x) / (b.x - a.x)
			b = a.lerp(b, k)
		ci.draw_line(a, b, stripe, 4.0)
		x += 16.0
	ci.draw_circle(r.position + Vector2(10, 8), 3, Color(1, 1, 1, 0.7))


## Sandstone block with mortar, carved border and chisel marks.
static func _temple(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(r, col.darkened(0.45))                             # mortar
	var inner := r.grow(-2)
	ci.draw_rect(inner, col)
	ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 3)), col.lightened(0.25))
	ci.draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - 4), Vector2(inner.size.x, 4)), col.darkened(0.25))
	ci.draw_rect(inner.grow(-5), col.darkened(0.22), false, 1.5)   # carved frame
	var cx := inner.get_center().x
	ci.draw_line(Vector2(cx - inner.size.x * 0.3, inner.position.y + 7), Vector2(cx - inner.size.x * 0.22, inner.end.y - 7), col.darkened(0.3), 1.5)
	ci.draw_line(Vector2(cx + inner.size.x * 0.26, inner.position.y + 7), Vector2(cx + inner.size.x * 0.32, inner.end.y - 7), col.darkened(0.3), 1.5)


## Rangoli kolam: rice-flour dot grid with loops around the dots.
static func _kolam(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_rect(r, col.darkened(0.15))
	ci.draw_rect(r.grow(-2), col)
	var n := maxi(2, int(r.size.x / 18.0))
	var cy := r.get_center().y
	var step := r.size.x / n
	for i in n:
		var p := Vector2(r.position.x + step * (i + 0.5), cy)
		ci.draw_circle(p, 2.0, KOLAM_WHITE)
		ci.draw_arc(p, minf(step * 0.38, r.size.y * 0.36), PI * 0.15 + (PI if i % 2 else 0.0), PI * 0.85 + (PI if i % 2 else 0.0), 10, Color(KOLAM_WHITE, 0.85), 1.6, true)
	ci.draw_rect(r.grow(-2), Color(KOLAM_WHITE, 0.5), false, 1.0)


static func _steel_marks(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var dark := col.darkened(0.55)
	ci.draw_line(r.position + Vector2(5, 5), r.end - Vector2(5, 5), Color(dark, 0.7), 2.0)
	ci.draw_line(Vector2(r.position.x + 5, r.end.y - 5), Vector2(r.end.x - 5, r.position.y + 5), Color(dark, 0.7), 2.0)
	for c in [r.position + Vector2(5, 5), Vector2(r.end.x - 5, r.position.y + 5), Vector2(r.position.x + 5, r.end.y - 5), r.end - Vector2(5, 5)]:
		ci.draw_circle(c, 3.0, col.lightened(0.45))
		ci.draw_circle(c, 1.5, dark)


static func _crack(ci: CanvasItem, r: Rect2, hp: int) -> void:
	var c := Color(0, 0, 0, 0.55)
	var a := r.position + Vector2(r.size.x * 0.62, 2)
	var b := r.position + Vector2(r.size.x * 0.55, r.size.y * 0.5)
	ci.draw_line(a, b, c, 2.0)
	ci.draw_line(b, r.position + Vector2(r.size.x * 0.68, r.size.y - 2), c, 2.0)
	if hp <= 1:
		ci.draw_line(b, r.position + Vector2(r.size.x * 0.4, r.size.y * 0.7), c, 2.0)
