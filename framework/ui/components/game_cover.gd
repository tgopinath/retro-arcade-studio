class_name GameCover
extends RefCounted
## Original key art for each game, painted with primitives so it's crisp at
## any size. Each cover is a tiny animated scene in the game's own colours;
## `t` is time in seconds (0 for a still).


static func paint(c: CanvasItem, g: GameDescriptor, r: Rect2, t := 0.0) -> void:
	var th := Tokens.game_theme(g)
	var top: Color = Color(th.primary).darkened(0.15)
	var bot: Color = Color(th.primary).darkened(0.55)
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top.lerp(bot, 0.3), bot, bot.lerp(top, 0.2)]))
	var P := func(x: float, y: float) -> Vector2: return r.position + Vector2(x, y) * r.size
	var s := minf(r.size.x, r.size.y)
	var pal := Tokens.VIVID
	match g.id:
		"snake_evolution":
			for k in 6:
				for j in 4:
					if (k + j) % 2 == 0:
						c.draw_rect(Rect2(P.call(k / 6.0, j / 4.0), r.size / Vector2(6, 4)), Color(1, 1, 1, 0.05))
			var pts := PackedVector2Array()
			for k in 14:
				var u := k / 13.0
				pts.append(P.call(0.12 + u * 0.66, 0.6 + sin(u * 7.0 + t * 3.0) * 0.12))
			c.draw_polyline(pts, Color("#c8ffd9"), s * 0.13, true)
			c.draw_polyline(pts, Color("#5ee38a"), s * 0.09, true)
			var head: Vector2 = pts[pts.size() - 1]
			c.draw_circle(head, s * 0.09, Color("#2fbf71"))
			c.draw_circle(head + Vector2(s * 0.03, -s * 0.03), s * 0.022, Color.WHITE)
			c.draw_circle(P.call(0.86, 0.3), s * 0.06, Color("#ff5a5a"))
			c.draw_line(P.call(0.86, 0.24), P.call(0.88, 0.19), Color("#5ee38a"), 3)
		"block_master":
			var shapes := [[0.1, 0.62, 0], [0.24, 0.62, 1], [0.38, 0.62, 2], [0.1, 0.76, 3], [0.52, 0.76, 4], [0.66, 0.62, 5]]
			var cs := s * 0.13
			for b in shapes:
				_block(c, P.call(b[0], b[1]), cs, pal[b[2]])
				_block(c, P.call(b[0], b[1]) + Vector2(cs, 0), cs, pal[b[2]])
			var fall := fmod(t * 0.3, 1.0)
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(1, -1)]:
				_block(c, P.call(0.42, 0.12 + fall * 0.3) + q * cs, cs, pal[5])
		"brick_breaker":
			for row in 3:
				for k in 6:
					var br := Rect2(P.call(0.08 + k * 0.142, 0.12 + row * 0.11), Vector2(r.size.x * 0.13, r.size.y * 0.08))
					c.draw_rect(br.grow(2), Color(pal[(row + k) % 7], 0.25))
					c.draw_rect(br, pal[(row + k) % 7])
			var bx := 0.5 + sin(t * 1.4) * 0.3
			c.draw_circle(P.call(bx, 0.6 + cos(t * 2.8) * 0.06), s * 0.045, Color.WHITE)
			c.draw_circle(P.call(bx, 0.6 + cos(t * 2.8) * 0.06), s * 0.08, Color(1, 1, 1, 0.18))
			c.draw_rect(Rect2(P.call(0.34 + sin(t * 1.4) * 0.25, 0.84), Vector2(r.size.x * 0.32, r.size.y * 0.06)), Color("#3ad1c8"))
		"retro_highway":
			c.draw_rect(Rect2(P.call(0.18, 0), Vector2(r.size.x * 0.64, r.size.y)), Color("#30364f"))
			var dash := fmod(t * 0.9, 0.25)
			for lane in [0.39, 0.61]:
				var y := -0.25 + dash
				while y < 1.0:
					c.draw_rect(Rect2(P.call(lane - 0.01, y), Vector2(r.size.x * 0.02, r.size.y * 0.12)), Color(1, 1, 1, 0.6))
					y += 0.25
			_car(c, P.call(0.5, 0.7), s * 0.16, Color("#ff5a7a"))
			_car(c, P.call(0.29, 0.25), s * 0.15, Color("#ffc93c"))
			_car(c, P.call(0.71, 0.4), s * 0.15, Color("#6c8cff"))
		"balloon_pop":
			c.draw_circle(P.call(0.2, 1.15), s * 0.6, Color("#4fa857"))
			c.draw_circle(P.call(0.85, 1.2), s * 0.55, Color("#6cc56b"))
			for k in 3:
				c.draw_circle(P.call(0.2 + k * 0.1, 0.22), s * 0.09, Color(1, 1, 1, 0.75))
			var by := sin(t * 2.0) * 0.04
			for b2 in [[0.3, 0.45, "#ff5a7a"], [0.62, 0.38, "#ffc93c"], [0.78, 0.6, "#3dc5ff"]]:
				var bp: Vector2 = P.call(b2[0], b2[1] + by)
				c.draw_line(bp + Vector2(0, s * 0.11), bp + Vector2(0, s * 0.25), Color(1, 1, 1, 0.7), 2)
				c.draw_circle(bp, s * 0.11, Color(b2[2]))
				c.draw_circle(bp - Vector2(s * 0.04, s * 0.04), s * 0.025, Color(1, 1, 1, 0.5))
		"maze_runner":
			var walls := ["#########", "#...#...#", "#.#.#.#.#", "#.#...#.#", "#.#####.#", "#.......#", "#########"]
			var cw := r.size.x / 9.0
			var ch := r.size.y / 7.0
			for y in walls.size():
				for x in 9:
					if walls[y][x] == "#":
						c.draw_rect(Rect2(r.position + Vector2(x * cw, y * ch), Vector2(cw, ch)), Color("#3f8f5a"))
						c.draw_rect(Rect2(r.position + Vector2(x * cw, y * ch), Vector2(cw, ch * 0.3)), Color("#5ec27a"))
					else:
						c.draw_circle(r.position + Vector2((x + 0.5) * cw, (y + 0.5) * ch), s * 0.012, Color("#ffc93c"))
			var run := fmod(t * 0.25, 1.0)
			c.draw_circle(r.position + Vector2((1.5 + run * 6.0) * cw, 5.5 * ch), minf(cw, ch) * 0.36, Color("#ffc93c"))
			c.draw_circle(r.position + Vector2(5.5 * cw, 3.5 * ch), minf(cw, ch) * 0.38, Color("#ff5a7a"))
		"tank_battle":
			for k in 4:
				c.draw_rect(Rect2(P.call(0.05 + k * 0.25, 0.2), Vector2(r.size.x * 0.12, r.size.y * 0.14)), Color("#a8472e"))
			c.draw_rect(Rect2(P.call(0.6, 0.55), Vector2(r.size.x * 0.3, r.size.y * 0.12)), Color("#2f8fb0"))
			_tank(c, P.call(0.3, 0.68), s * 0.22, Color("#3dc5ff"), -PI / 2 + sin(t) * 0.2)
			_tank(c, P.call(0.72, 0.3), s * 0.18, Color("#ffc93c"), PI / 2)
			var sy := fmod(t * 0.8, 1.0)
			c.draw_circle(P.call(0.3, 0.55 - sy * 0.4), s * 0.025, Color("#ffc93c"))
		"circus_jump":
			for k in 7:
				var x0 := k / 7.0
				c.draw_colored_polygon(PackedVector2Array([P.call(x0, 0), P.call(x0 + 1.0 / 14.0, 0), P.call(x0 + 0.07, 0.75), P.call(x0 + 0.01, 0.75)]), Color("#f3e3c6", 0.85))
			c.draw_rect(Rect2(P.call(0, 0.75), Vector2(r.size.x, r.size.y * 0.25)), Color("#8a5a3a"))
			var hp: Vector2 = P.call(0.62, 0.42)
			c.draw_arc(hp, s * 0.2, 0, TAU, 32, Color("#ff5a7a"), s * 0.04)
			var jy := absf(sin(t * 2.2)) * 0.18
			var pp: Vector2 = P.call(0.38, 0.62 - jy)
			c.draw_rect(Rect2(pp - Vector2(s * 0.05, s * 0.1), Vector2(s * 0.1, s * 0.12)), Color("#ff5a5a"))
			c.draw_circle(pp - Vector2(0, s * 0.15), s * 0.05, Color("#ffd9b8"))
			c.draw_rect(Rect2(P.call(0.27, 0.73), Vector2(r.size.x * 0.22, r.size.y * 0.03)), Color("#3ad1c8"))
		"bomb_maze":
			var cw2 := r.size.x / 7.0
			var ch2 := r.size.y / 5.0
			c.draw_rect(r, Color("#5aa35a"))
			for y in 5:
				for x in 7:
					var cr := Rect2(r.position + Vector2(x * cw2, y * ch2), Vector2(cw2, ch2))
					if x % 2 == 1 and y % 2 == 1:
						c.draw_rect(cr, Color("#7a8094"))
					elif (x * 3 + y) % 4 == 0:
						c.draw_rect(cr.grow(-2), Color("#e0a960"))
			var bp2 := r.position + Vector2(3.5 * cw2, 2.5 * ch2)
			var pulse := 1.0 + 0.1 * sin(t * 9.0)
			c.draw_circle(bp2, minf(cw2, ch2) * 0.36 * pulse, Color("#3a3f8f"))
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				c.draw_rect(Rect2(bp2 + d * cw2 - Vector2(cw2, ch2) * 0.4, Vector2(cw2, ch2) * 0.8), Color("#ffc93c", 0.35 + 0.2 * sin(t * 6.0)))
		"gold_escape":
			c.draw_rect(r, Color("#1f3b2c"))
			for fy in [0.3, 0.62, 0.92]:
				c.draw_rect(Rect2(P.call(0, fy), Vector2(r.size.x, r.size.y * 0.08)), Color("#c98f4a"))
			for lx in [0.2, 0.72]:
				c.draw_line(P.call(lx, 0.3), P.call(lx, 0.92), Color("#a8743a"), 4)
				c.draw_line(P.call(lx + 0.08, 0.3), P.call(lx + 0.08, 0.92), Color("#a8743a"), 4)
				for k in 5:
					c.draw_line(P.call(lx, 0.36 + k * 0.11), P.call(lx + 0.08, 0.36 + k * 0.11), Color("#c98f4a"), 3)
			for gx in [0.45, 0.6, 0.88]:
				c.draw_circle(P.call(gx, 0.57), s * 0.04, Color("#ffc93c"))
			var hx := 0.35 + sin(t * 1.2) * 0.12
			c.draw_rect(Rect2(P.call(hx, 0.48), Vector2(s * 0.08, s * 0.1)), Color("#8a5a3a"))
			c.draw_rect(Rect2(P.call(hx - 0.02, 0.44), Vector2(s * 0.12, s * 0.03)), Color("#ffc93c"))
		_:
			for k in 4:
				c.draw_circle(P.call(0.15 + k * 0.25, 0.75 - k * 0.12), s * (0.16 - k * 0.025), Color(th.secondary, 0.4))
			ArcadeIcon.paint(c, g.icon, Rect2(P.call(0.32, 0.28), r.size * 0.36), Color.WHITE)
	# Vignette + top shine for a polished "card art" finish.
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.18)), Color(1, 1, 1, 0.06))
	c.draw_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y - r.size.y * 0.35), Vector2(r.end.x, r.end.y - r.size.y * 0.35), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35)]))


static func _block(c: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(1, 1), Vector2(s - 2, s - 2)), col.darkened(0.25))
	c.draw_rect(Rect2(p + Vector2(1, 1), Vector2(s - 2, s * 0.8)), col)
	c.draw_rect(Rect2(p + Vector2(s * 0.15, s * 0.15), Vector2(s * 0.3, s * 0.12)), Color(1, 1, 1, 0.4))


static func _car(c: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	var r := Rect2(p - Vector2(s * 0.3, s * 0.55), Vector2(s * 0.6, s * 1.1))
	c.draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.3))
	c.draw_rect(r, col)
	c.draw_rect(Rect2(r.position + Vector2(s * 0.08, s * 0.2), Vector2(s * 0.44, s * 0.22)), Color("#1d2a4a"))


static func _tank(c: CanvasItem, p: Vector2, s: float, col: Color, ang: float) -> void:
	c.draw_set_transform(p, ang + PI / 2)
	c.draw_rect(Rect2(Vector2(-s * 0.5, -s * 0.45), Vector2(s * 0.2, s * 0.9)), Color("#1b1b2b"))
	c.draw_rect(Rect2(Vector2(s * 0.3, -s * 0.45), Vector2(s * 0.2, s * 0.9)), Color("#1b1b2b"))
	c.draw_rect(Rect2(Vector2(-s * 0.32, -s * 0.35), Vector2(s * 0.64, s * 0.7)), col)
	c.draw_line(Vector2.ZERO, Vector2(0, -s * 0.65), col.darkened(0.4), s * 0.14)
	c.draw_circle(Vector2.ZERO, s * 0.18, col.darkened(0.3))
	c.draw_set_transform(Vector2.ZERO)
