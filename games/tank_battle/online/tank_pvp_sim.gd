class_name TankPvpSim
extends RefCounted
## Mini Tank Battle "Online PvP": 1v1 or 2v2 on a 13x13 arena made from the
## room's seed (point-symmetric, so both sides get the same map; bricks break,
## steel and water don't, grass hides tanks). Each tank has 3 lives and comes
## back 2 s after a hit with a 2 s shield. A team is out when all its tanks
## used their lives; after 3 minutes the team with more hits wins (draw if
## equal). No friendly fire in 2v2.
##
## Runs on the host's phone at 20 ticks a second, snapshot every 2nd tick
## (~10/s, ~80 bytes): brick bits, tanks (position in 1/16 tiles), bullets.
## The map itself is never sent: every phone builds it from the seed.
## Input string: "d,f" = held direction (0 none, 1 up, 2 right, 3 down,
## 4 left) and the number of fire presses so far (a press is never lost).

const TICK_HZ := 20
const SNAP_EVERY := 2
const N := 13
const U := 16                  # units per tile
const ROUND_TICKS := 3600      # 3 minutes
const LIVES := 3
const SPEED := 2
const BULLET_SPEED := 6
const RESPAWN_TICKS := 40
const SHIELD_TICKS := 40
const RELOAD_TICKS := 8
const TANK := 14               # tank box in units
const EMPTY := 0
const BRICK := 1
const STEEL := 2
const WATER := 3
const GRASS := 4
const DIRS := [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var rng := RandomNumberGenerator.new()
var round_ticks := ROUND_TICKS
var tick := 0
var over := false
var tiles: Array = []          # N*N kinds (fixed for the match)
var bricks: Array = []         # N*N bools (true = brick still standing)
var tanks: Array = []          # [{uid, slot, team, pos: Vector2i (units, top-left), dir, lives, kills, alive, wait, shield, reload, seen_f, gone}]
var bullets: Array = []        # [{pos: Vector2i (centre), dir, owner slot, team}]
var teams := false
var _rx_t := -1


func setup(seed_: int, roster: Array, opt: int) -> void:
	teams = opt == 1
	rng.seed = seed_
	_make_map(seed_)
	tanks.clear()
	var n := roster.size()
	for p in roster:
		var slot := int(p["slot"])
		var team := slot % 2
		var t := {"uid": str(p["uid"]), "slot": slot, "team": team, "pos": Vector2i.ZERO, "dir": 1, "lives": LIVES, "kills": 0,
				"alive": true, "wait": 0, "shield": 0, "reload": 0, "seen_f": 0, "gone": false}
		_spawn(t, n)
		t["shield"] = 0
		tanks.append(t)


## Spawn tile for a seat: team A (even seats) at the bottom, team B at the top.
static func spawn_tile(slot: int, n_players: int) -> Vector2i:
	var col := 6
	if n_players > 2:
		col = 3 if slot < 2 else 9
	return Vector2i(col, N - 1) if slot % 2 == 0 else Vector2i(N - 1 - col, 0)


func _spawn(t: Dictionary, n_players := -1) -> void:
	if n_players < 0:
		n_players = tanks.size()
	var st := spawn_tile(int(t["slot"]), n_players)
	t["pos"] = st * U + Vector2i(1, 1)
	t["dir"] = 1 if int(t["slot"]) % 2 == 0 else 3
	t["alive"] = true
	t["shield"] = SHIELD_TICKS
	t["wait"] = 0


func _make_map(seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	for attempt in 20:
		r.seed = seed_ * 31 + attempt
		tiles = []
		tiles.resize(N * N)
		tiles.fill(EMPTY)
		# upper half (rows 1..5), mirrored by a half turn onto the lower half
		for y in range(1, 6):
			for x in N:
				var roll := r.randf()
				var k := EMPTY
				if roll < 0.30:
					k = BRICK
				elif roll < 0.36:
					k = STEEL
				elif roll < 0.41:
					k = WATER
				elif roll < 0.48:
					k = GRASS
				tiles[y * N + x] = k
				tiles[(N - 1 - y) * N + (N - 1 - x)] = k
		# middle row: a few steel posts and bricks, symmetric
		for x in range(0, 7):
			var k: int = [EMPTY, BRICK, EMPTY, STEEL, EMPTY, BRICK, GRASS][r.randi() % 7] if x % 2 == 1 else EMPTY
			tiles[6 * N + x] = k
			tiles[6 * N + (N - 1 - x)] = k
		# spawns and the tiles next to them stay clear
		for n in [2, 4]:
			for s in n:
				var st := spawn_tile(s, n)
				for dx in [-1, 0, 1]:
					var cx: int = st.x + dx
					if cx >= 0 and cx < N:
						tiles[st.y * N + cx] = EMPTY
				var inward := st.y - 1 if st.y == N - 1 else st.y + 1
				tiles[inward * N + st.x] = EMPTY
		if _connected():
			break
	bricks = []
	for i in N * N:
		bricks.append(tiles[i] == BRICK)


## Every spawn reaches every other one (bricks count as passable: they break).
func _connected() -> bool:
	var start := spawn_tile(0, 4)
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var nc: Vector2i = c + d
			if nc.x < 0 or nc.y < 0 or nc.x >= N or nc.y >= N or seen.has(nc):
				continue
			var k: int = tiles[nc.y * N + nc.x]
			if k == STEEL or k == WATER:
				continue
			seen[nc] = true
			todo.append(nc)
	for n in [2, 4]:
		for s in n:
			if not seen.has(spawn_tile(s, n)):
				return false
	return true


func solid_at(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return true
	var i := c.y * N + c.x
	return tiles[i] == STEEL or tiles[i] == WATER or (tiles[i] == BRICK and bricks[i])


static func idle_input() -> String:
	return "0,0"


func _box_free(p: Vector2i, me: Dictionary) -> bool:
	if p.x < 0 or p.y < 0 or p.x + TANK > N * U or p.y + TANK > N * U:
		return false
	for cx in range(p.x / U, (p.x + TANK - 1) / U + 1):
		for cy in range(p.y / U, (p.y + TANK - 1) / U + 1):
			if solid_at(Vector2i(cx, cy)):
				return false
	for o in tanks:
		if o == me or not o["alive"] or o["gone"]:
			continue
		var op: Vector2i = o["pos"]
		if p.x < op.x + TANK and op.x < p.x + TANK and p.y < op.y + TANK and op.y < p.y + TANK:
			return false
	return true


func step(inputs: Dictionary) -> void:
	if over:
		return
	tick += 1
	for t in tanks:
		if t["gone"]:
			continue
		var parts := str(inputs.get(t["uid"], "0,%d" % int(t["seen_f"]))).split(",")
		var d := clampi(int(parts[0]), 0, 4) if parts.size() >= 1 else 0
		var f := int(parts[1]) if parts.size() >= 2 else int(t["seen_f"])
		var want_fire := f > int(t["seen_f"])
		t["seen_f"] = maxi(f, int(t["seen_f"]))
		if not t["alive"]:
			if int(t["lives"]) > 0:
				t["wait"] = int(t["wait"]) - 1
				if int(t["wait"]) <= 0:
					_spawn(t)
			continue
		t["shield"] = maxi(0, int(t["shield"]) - 1)
		t["reload"] = maxi(0, int(t["reload"]) - 1)
		if d != 0:
			if d != int(t["dir"]):
				# turning: line up on the half-tile grid so corridors are easy to enter
				var p: Vector2i = t["pos"]
				if (d == 1 or d == 3) and (int(t["dir"]) == 2 or int(t["dir"]) == 4):
					var snapped := Vector2i(int(round(float(p.x - 1) / 8.0)) * 8 + 1, p.y)
					if _box_free(snapped, t):
						t["pos"] = snapped
				elif (d == 2 or d == 4) and (int(t["dir"]) == 1 or int(t["dir"]) == 3):
					var snapped := Vector2i(p.x, int(round(float(p.y - 1) / 8.0)) * 8 + 1)
					if _box_free(snapped, t):
						t["pos"] = snapped
				t["dir"] = d
			var np: Vector2i = t["pos"] + DIRS[d] * SPEED
			if _box_free(np, t):
				t["pos"] = np
		if want_fire and int(t["reload"]) == 0 and not _has_bullet(int(t["slot"])):
			var c: Vector2i = t["pos"] + Vector2i(TANK / 2, TANK / 2) + DIRS[int(t["dir"])] * (TANK / 2)
			bullets.append({"pos": c, "dir": int(t["dir"]), "owner": int(t["slot"]), "team": int(t["team"])})
			t["reload"] = RELOAD_TICKS
	_move_bullets()
	_check_end()


func _has_bullet(slot: int) -> bool:
	for b in bullets:
		if int(b["owner"]) == slot:
			return true
	return false


func _move_bullets() -> void:
	var keep: Array = []
	for b in bullets:
		var hit := false
		for s in 3:
			b["pos"] = b["pos"] + DIRS[int(b["dir"])] * (BULLET_SPEED / 3)
			var p: Vector2i = b["pos"]
			if p.x < 0 or p.y < 0 or p.x >= N * U or p.y >= N * U:
				hit = true
				break
			var c := Vector2i(p.x / U, p.y / U)
			var i := c.y * N + c.x
			if tiles[i] == STEEL:
				hit = true
				break
			if tiles[i] == BRICK and bricks[i]:
				bricks[i] = false
				hit = true
				break
			for t in tanks:
				if not t["alive"] or t["gone"] or int(t["slot"]) == int(b["owner"]):
					continue
				var tp: Vector2i = t["pos"]
				if p.x >= tp.x and p.x < tp.x + TANK and p.y >= tp.y and p.y < tp.y + TANK:
					hit = true
					if int(t["team"]) != int(b["team"]) and int(t["shield"]) == 0:
						_destroy(t, int(b["owner"]))
					break
			if hit:
				break
		if not hit:
			keep.append(b)
	# bullets that meet cancel each other
	var out: Array = []
	for b in keep:
		var cancelled := false
		for o in keep:
			if o != b and int(o["team"]) != int(b["team"]) and (o["pos"] as Vector2i).distance_to(b["pos"]) < 6.0:
				cancelled = true
		if not cancelled:
			out.append(b)
	bullets = out


func _destroy(t: Dictionary, by_slot: int) -> void:
	t["alive"] = false
	t["lives"] = int(t["lives"]) - 1
	t["wait"] = RESPAWN_TICKS
	for o in tanks:
		if int(o["slot"]) == by_slot:
			o["kills"] = int(o["kills"]) + 1


func team_out(team: int) -> bool:
	for t in tanks:
		if int(t["team"]) == team and not t["gone"] and (t["alive"] or int(t["lives"]) > 0):
			return false
	return true


func _check_end() -> void:
	if team_out(0) or team_out(1) or tick >= round_ticks:
		over = true


func team_kills(team: int) -> int:
	var k := 0
	for t in tanks:
		if int(t["team"]) == team:
			k += int(t["kills"])
	return k


func remove_player(uid: String) -> void:
	for t in tanks:
		if t["uid"] == uid:
			t["gone"] = true
			t["alive"] = false
			t["lives"] = 0
	_check_end()


func result() -> Dictionary:
	var win_team := -1
	var a_out := team_out(0)
	var b_out := team_out(1)
	var reason := "time"
	if a_out != b_out:
		win_team = 1 if a_out else 0
		reason = "out"
	elif team_kills(0) != team_kills(1):
		win_team = 0 if team_kills(0) > team_kills(1) else 1
	var winners: Array = []
	var scores := {}
	for t in tanks:
		scores[t["uid"]] = int(t["kills"])
		if int(t["team"]) == win_team:
			winners.append(t["uid"])
	return {"winners": winners, "reason": reason if win_team >= 0 else "draw", "scores": scores}


# ---------------------------------------------------------------- snapshots

func encode() -> String:
	var w := RaCodec.new()
	w.u16(tick)
	w.u16(maxi(0, round_ticks - tick))
	w.bits(bricks)
	w.u8(tanks.size())
	for t in tanks:
		var fl := (1 if t["alive"] else 0) | (2 if int(t["shield"]) > 0 else 0) | (4 if t["gone"] else 0)
		w.u8(int(t["slot"]) | (int(t["team"]) << 4))
		w.u8(fl)
		w.u8(int(t["dir"]))
		w.u8(t["pos"].x)
		w.u8(t["pos"].y)
		w.u8(int(t["lives"]))
		w.u8(int(t["kills"]))
	w.u8(bullets.size())
	for b in bullets:
		w.u8(b["pos"].x)
		w.u8(b["pos"].y)
		w.u8(int(b["dir"]) | (int(b["owner"]) << 4))
	return w.text()


func decode(text: String) -> Dictionary:
	var r := RaCodec.reader(text)
	var t := r.r16()
	var left := r.r16()
	if r.bad or t <= _rx_t:
		return {}
	var br := r.rbits(N * N)
	var n := r.r8()
	var ts: Array = []
	for k in n:
		var st := r.r8()
		var fl := r.r8()
		var d := r.r8()
		var x := r.r8()
		var y := r.r8()
		ts.append({"slot": st & 15, "team": st >> 4, "alive": fl & 1 != 0, "shield": fl & 2 != 0, "gone": fl & 4 != 0,
				"dir": d, "pos": Vector2(x, y), "lives": r.r8(), "kills": r.r8()})
	var nb := r.r8()
	var bs: Array = []
	for k in nb:
		var x := r.r8()
		var y := r.r8()
		var dd := r.r8()
		bs.append({"pos": Vector2(x, y), "dir": dd & 15, "owner": dd >> 4})
	if r.bad:
		return {}
	_rx_t = t
	return {"t": t, "left": float(left) / TICK_HZ, "bricks": br, "tanks": ts, "bullets": bs}


func view() -> Dictionary:
	var ts: Array = []
	for t in tanks:
		ts.append({"slot": int(t["slot"]), "team": int(t["team"]), "alive": bool(t["alive"]), "shield": int(t["shield"]) > 0, "gone": bool(t["gone"]),
				"dir": int(t["dir"]), "pos": Vector2(t["pos"]), "lives": int(t["lives"]), "kills": int(t["kills"])})
	var bs: Array = []
	for b in bullets:
		bs.append({"pos": Vector2(b["pos"]), "dir": int(b["dir"]), "owner": int(b["owner"])})
	return {"t": tick, "left": float(maxi(0, round_ticks - tick)) / TICK_HZ, "bricks": bricks.duplicate(), "tanks": ts, "bullets": bs}


static func lerp_view(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var v := b.duplicate()
	var ts: Array = []
	for k in (b["tanks"] as Array).size():
		var tb: Dictionary = (b["tanks"][k] as Dictionary).duplicate()
		if k < (a["tanks"] as Array).size():
			var ta: Dictionary = a["tanks"][k]
			if ta["alive"] and tb["alive"] and (ta["pos"] as Vector2).distance_to(tb["pos"]) < 24.0:
				tb["pos"] = (ta["pos"] as Vector2).lerp(tb["pos"], f)
		ts.append(tb)
	v["tanks"] = ts
	var bs: Array = []
	for bb in b["bullets"]:
		var nb: Dictionary = (bb as Dictionary).duplicate()
		for ba in a["bullets"]:
			if int(ba["owner"]) == int(bb["owner"]) and (ba["pos"] as Vector2).distance_to(bb["pos"]) < 30.0:
				nb["pos"] = (ba["pos"] as Vector2).lerp(bb["pos"], f)
		bs.append(nb)
	v["bullets"] = bs
	v["left"] = lerpf(float(a["left"]), float(b["left"]), f)
	return v


# ---------------------------------------------------------------- bots

## Practice / test bot: drives toward the nearest enemy, fires when lined up
## or when a brick is in the way.
func bot_input(uid: String) -> String:
	var me: Dictionary = {}
	for t in tanks:
		if t["uid"] == uid:
			me = t
	if me.is_empty() or not me["alive"]:
		return "0,%d" % int(me.get("seen_f", 0))
	var mc: Vector2i = me["pos"] + Vector2i(TANK / 2, TANK / 2)
	var target := Vector2i(-1, -1)
	var best := 1e9
	for t in tanks:
		if int(t["team"]) == int(me["team"]) or not t["alive"] or t["gone"]:
			continue
		var c: Vector2i = t["pos"] + Vector2i(TANK / 2, TANK / 2)
		var dist := float((c - mc).length())
		if dist < best:
			best = dist
			target = c
	var f := int(me["seen_f"])
	if target.x < 0:
		return "0,%d" % f
	var dv := target - mc
	var d := 0
	if absi(dv.x) < 6:
		d = 3 if dv.y > 0 else 1
	elif absi(dv.y) < 6:
		d = 2 if dv.x > 0 else 4
	else:
		d = (2 if dv.x > 0 else 4) if (tick / 30 + int(me["slot"])) % 2 == 0 else (3 if dv.y > 0 else 1)
	var ahead: Vector2i = mc + DIRS[d] * U
	var aligned := absi(dv.x) < 6 or absi(dv.y) < 6
	var blocked := solid_at(Vector2i(ahead.x / U, ahead.y / U))
	if (aligned or blocked or tick % 20 == int(me["slot"])) and rng.randf() < 0.5:
		f += 1
	if blocked and tick % 40 > 30:
		d = [1, 2, 3, 4][(tick / 40 + int(me["slot"])) % 4]
	return "%d,%d" % [d, f]
