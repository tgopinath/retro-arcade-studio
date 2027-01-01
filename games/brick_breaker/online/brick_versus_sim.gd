class_name BrickVersusSim
extends RefCounted
## Brick Breaker "Versus" (online multiplayer): both players get the same
## seeded wall at the same time. Every row you clear completely sends one
## grey "garbage" row to the top of the other player's wall, pushing it down.
## First to clear their whole wall wins (the server's clock decides who was
## first). You're out if your wall reaches the red line or you lose all 3
## balls; then the other player wins. After 3 minutes the one with fewer
## bricks left wins. Each phone plays its own wall; the other wall is shown
## small from its progress string ("left,sent,lives,out,depth,score,fin").

const COLS := 10
const FW := 100.0              # field width (units)
const FH := 160.0              # field height
const ROW_H := 5.0
const TOP := 8.0
const DANGER_Y := 98.0
const PADDLE_Y := 150.0
const PADDLE_W := 20.0
const BALL_R := 1.6
const BALL_SPEED := 78.0
const LIVES := 3
const LIMIT_S := 180.0
const COUNTDOWN_S := 3.0
const START_ROWS := 6
const STEP := 1.0 / 120.0

var seed_ := 1
var limit_s := LIMIT_S         # shorter in the end-to-end test
var me := ""
var t := 0.0
var countdown := COUNTDOWN_S
var rows: Array = []           # [{cells: [hp...COLS], garbage: bool, full: bool (had bricks)}], top first
var ball := Vector2(50, 140)
var vel := Vector2.ZERO
var stuck := true              # ball waiting on the paddle
var stuck_t := 0.8
var paddle := 50.0
var lives := LIVES
var out := false
var over := false
var score := 0
var sent := 0
var received := 0
var finished_at := -1.0
var others := {}               # uid -> parsed progress
var _rng := RandomNumberGenerator.new()
var _acc := 0.0


func setup(s: int, _roster: Array, _opt: int) -> void:
	seed_ = s
	_rng.seed = s
	rows.clear()
	var gen := RandomNumberGenerator.new()
	gen.seed = s * 13 + 5
	for r in START_ROWS:
		var cells: Array = []
		for c in COLS:
			cells.append(2 if gen.randf() < 0.18 + r * 0.02 else 1)
		rows.append({"cells": cells, "garbage": false})


func bricks_left() -> int:
	var n := 0
	for r in rows:
		for hp in r["cells"]:
			if int(hp) > 0:
				n += 1
	return n


## y of the bottom of the lowest row with a brick (the wall's reach).
func depth() -> float:
	var last := -1
	for i in rows.size():
		for hp in rows[i]["cells"]:
			if int(hp) > 0:
				last = i
	return TOP + float(last + 1) * ROW_H if last >= 0 else TOP


func brick_rect(r: int, c: int) -> Rect2:
	var w := FW / COLS
	return Rect2(Vector2(c * w, TOP + r * ROW_H), Vector2(w, ROW_H))


## Adds garbage rows at the top (one gap each, so they can be cleared too).
func add_garbage(n: int) -> void:
	for i in n:
		var gap := _rng.randi() % COLS
		var cells: Array = []
		for c in COLS:
			cells.append(0 if c == gap else 1)
		rows.push_front({"cells": cells, "garbage": true})
		received += 1
	if depth() >= DANGER_Y:
		_out()


func _out() -> void:
	if not out:
		out = true
		stuck = true


## input: target paddle x (0..100) or "" to keep it.
func race_update(dt: float, input: String) -> void:
	if over or out or finished_at >= 0.0:
		return
	if input != "" and input.is_valid_float():
		var tx := clampf(float(input), PADDLE_W * 0.5, FW - PADDLE_W * 0.5)
		paddle = move_toward(paddle, tx, 160.0 * dt)
	if countdown > 0.0:
		countdown -= dt
		if stuck:
			ball = Vector2(paddle, PADDLE_Y - BALL_R - 1.0)
		return
	t += dt
	_acc += minf(dt, 0.1)
	while _acc >= STEP:
		_acc -= STEP
		_tick(STEP)
	if bricks_left() == 0 and finished_at < 0.0:
		finished_at = t


func _tick(dt: float) -> void:
	if stuck:
		ball = Vector2(paddle, PADDLE_Y - BALL_R - 1.0)
		stuck_t -= dt
		if stuck_t <= 0.0:
			stuck = false
			var a := deg_to_rad(_rng.randf_range(-35.0, 35.0))
			vel = Vector2(sin(a), -cos(a)) * BALL_SPEED
		return
	var np := ball + vel * dt
	# walls
	if np.x < BALL_R or np.x > FW - BALL_R:
		vel.x = -vel.x
		np.x = clampf(np.x, BALL_R, FW - BALL_R)
	if np.y < BALL_R:
		vel.y = absf(vel.y)
		np.y = BALL_R
	# paddle
	if vel.y > 0.0 and np.y >= PADDLE_Y - BALL_R and ball.y < PADDLE_Y - BALL_R + 2.0 and absf(np.x - paddle) <= PADDLE_W * 0.5 + BALL_R:
		var off := clampf((np.x - paddle) / (PADDLE_W * 0.5), -1.0, 1.0)
		var sp := minf(vel.length() * 1.01, BALL_SPEED * 1.6)
		vel = Vector2(off * 0.8, -1.0).normalized() * sp
		np.y = PADDLE_Y - BALL_R
	# bricks
	var hit := false
	for r in rows.size():
		if hit:
			break
		var cells: Array = rows[r]["cells"]
		for c in COLS:
			if int(cells[c]) <= 0:
				continue
			var br := brick_rect(r, c).grow(BALL_R)
			if br.has_point(np):
				cells[c] = int(cells[c]) - 1
				score += 10 if not rows[r]["garbage"] else 5
				# bounce on the side we came from
				if ball.y < br.position.y or ball.y > br.end.y:
					vel.y = -vel.y
				else:
					vel.x = -vel.x
				np = ball + vel * dt
				hit = true
				if int(cells[c]) <= 0:
					_row_check(r)
				break
	ball = np
	if ball.y > FH + 4.0:
		lives -= 1
		if lives <= 0:
			_out()
		else:
			stuck = true
			stuck_t = 0.8


## A row cleared completely sends one garbage row to the other player.
func _row_check(r: int) -> void:
	for hp in rows[r]["cells"]:
		if int(hp) > 0:
			return
	sent += 1
	score += 50


func progress() -> String:
	return "%d,%d,%d,%d,%d,%d,%d" % [bricks_left(), sent, lives, 1 if out else 0, int(depth()), score, 1 if finished_at >= 0.0 else 0]


static func parse(p: String) -> Dictionary:
	var a := p.split(",")
	if a.size() < 7:
		return {"left": 999, "sent": 0, "lives": LIVES, "out": false, "depth": int(TOP), "score": 0, "fin": false}
	return {"left": clampi(int(a[0]), 0, 999), "sent": clampi(int(a[1]), 0, 500), "lives": clampi(int(a[2]), 0, LIVES), "out": a[3] == "1",
			"depth": clampi(int(a[4]), 0, int(FH)), "score": maxi(0, int(a[5])), "fin": a[6] == "1"}


## The other player's progress: garbage they sent lands on my wall.
func apply_others(o: Dictionary) -> void:
	var total := 0
	for uid in o.keys():
		var p := parse(str(o[uid]))
		others[uid] = p
		total += int(p["sent"])
	if total > received and not out and finished_at < 0.0:
		add_garbage(total - received)


func race_over(o: Dictionary, fins: Array) -> bool:
	if not fins.is_empty() or finished_at >= 0.0 or out:
		return true
	for uid in o.keys():
		var p := parse(str(o[uid]))
		if bool(p["out"]) or bool(p["fin"]):
			return true
	return t >= limit_s


func race_result(o: Dictionary, fins: Array) -> Dictionary:
	var scores := {me: score}
	var rows_: Array = [[me, out, bricks_left(), score, finished_at >= 0.0]]
	for uid in o.keys():
		var p := parse(str(o[uid]))
		scores[uid] = int(p["score"])
		rows_.append([uid, bool(p["out"]), int(p["left"]), int(p["score"]), bool(p["fin"])])
	if not fins.is_empty():
		return {"winners": [str(fins[0][0])], "reason": "clear", "scores": scores}
	for r in rows_:
		if r[4]:
			return {"winners": [r[0]], "reason": "clear", "scores": scores}
	var standing := rows_.filter(func(r: Array) -> bool: return not r[1])
	if standing.size() == 1:
		return {"winners": [standing[0][0]], "reason": "out", "scores": scores}
	var pool := standing if not standing.is_empty() else rows_
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or (a[2] == b[2] and a[3] > b[3]))
	if pool.size() > 1 and pool[0][2] == pool[1][2] and pool[0][3] == pool[1][3]:
		return {"winners": [], "reason": "draw", "scores": scores}
	return {"winners": [pool[0][0]], "reason": "time", "scores": scores}


func view() -> Dictionary:
	return {"rows": rows, "ball": ball, "paddle": paddle, "lives": lives, "out": out, "score": score, "sent": sent,
			"countdown": countdown, "left": maxf(0.0, limit_s - t), "bricks": bricks_left(), "finished": finished_at >= 0.0}


## Practice bot: follows the ball (a little late, so it can miss).
func bot_input(_uid: String) -> String:
	var target := ball.x + (vel.x * 0.06 if vel.y > 0.0 else 0.0) + _rng.randf_range(-6.0, 6.0)
	return "%.1f" % clampf(target, 0.0, FW)
