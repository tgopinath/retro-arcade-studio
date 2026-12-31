class_name BombOnlineSim
extends RefCounted
## Bomb Maze "Online multiplayer": 2-4 bombers in a 13x11 maze (stone
## pillars, crates from the room's seed, the four corners kept clear). Drop
## bombs (2.5 s fuse, chain reactions), break crates for power-ups (+1 bomb,
## +1 fire, speed), and be the last bomber standing. Everyone starts with a
## 1.5 s shield; after 2 minutes the bombers still standing share the win.
## Points: +1 per crate, +5 per bomber caught in your blast.
##
## Runs on the host's phone at 20 ticks a second, snapshot every 2nd tick
## (~10/s, 40-120 bytes). Input string: "d,b" = held direction and the number
## of bomb presses so far.

const TICK_HZ := 20
const SNAP_EVERY := 2
const W := 13
const H := 11
const U := 8                   # units per cell
const ROUND_TICKS := 2400      # 2 minutes
const FUSE := 50
const FLAME_TICKS := 10
const SHIELD_TICKS := 30
const MAX_BOMBS := 6
const MAX_FIRE := 6
const MAX_SPEED := 3
const EMPTY := 0
const STONE := 1
const CRATE := 2
const PU_BOMB := 1
const PU_FIRE := 2
const PU_SPEED := 3
const DIRS := [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const CORNERS := [Vector2i(1, 1), Vector2i(11, 9), Vector2i(11, 1), Vector2i(1, 9)]

var rng := RandomNumberGenerator.new()
var round_ticks := ROUND_TICKS
var tick := 0
var over := false
var grid: Array = []           # W*H: EMPTY, STONE, CRATE
var pups := {}                 # Vector2i -> kind (visible power-ups)
var bombs: Array = []          # [{cell, fuse, owner slot, fire}]
var flames := {}               # Vector2i -> ticks left
var players: Array = []        # [{uid, slot, pos: Vector2i (units, centre), dir, alive, gone, cap, fire, speed, seen_b, score, shield}]
var _rx_t := -1


func setup(seed_: int, roster: Array, _opt: int) -> void:
	rng.seed = seed_
	grid = []
	grid.resize(W * H)
	grid.fill(EMPTY)
	var gen := RandomNumberGenerator.new()
	gen.seed = seed_ * 7 + 3
	for y in H:
		for x in W:
			if x == 0 or y == 0 or x == W - 1 or y == H - 1 or (x % 2 == 0 and y % 2 == 0):
				grid[y * W + x] = STONE
			elif gen.randf() < 0.62:
				grid[y * W + x] = CRATE
	for c in CORNERS:
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var cc: Vector2i = c + d
			if grid[cc.y * W + cc.x] == CRATE:
				grid[cc.y * W + cc.x] = EMPTY
	players.clear()
	for p in roster:
		var slot := clampi(int(p["slot"]), 0, 3)
		var c: Vector2i = CORNERS[slot]
		players.append({"uid": str(p["uid"]), "slot": slot, "pos": c * U + Vector2i(U / 2, U / 2), "dir": 3, "alive": true, "gone": false,
				"cap": 1, "fire": 2, "speed": 1, "seen_b": 0, "score": 0, "shield": SHIELD_TICKS})


static func idle_input() -> String:
	return "0,0"


static func cell_of(pos: Vector2i) -> Vector2i:
	return Vector2i(pos.x / U, pos.y / U)


func kind_at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= W or c.y >= H:
		return STONE
	return grid[c.y * W + c.x]


func bomb_at(c: Vector2i) -> Dictionary:
	for b in bombs:
		if b["cell"] == c:
			return b
	return {}


func blocked(c: Vector2i) -> bool:
	return kind_at(c) != EMPTY or not bomb_at(c).is_empty()


func step(inputs: Dictionary) -> void:
	if over:
		return
	tick += 1
	for p in players:
		if not p["alive"] or p["gone"]:
			continue
		var parts := str(inputs.get(p["uid"], "0,%d" % int(p["seen_b"]))).split(",")
		var d := clampi(int(parts[0]), 0, 4)
		var nb := int(parts[1]) if parts.size() > 1 else int(p["seen_b"])
		var want_bomb := nb > int(p["seen_b"])
		p["seen_b"] = maxi(nb, int(p["seen_b"]))
		p["shield"] = maxi(0, int(p["shield"]) - 1)
		# the bomb goes where the bomber stood when pressing, then it walks on
		var bc := cell_of(p["pos"])
		if want_bomb and bomb_at(bc).is_empty() and _bombs_of(int(p["slot"])) < int(p["cap"]):
			bombs.append({"cell": bc, "fuse": FUSE, "owner": int(p["slot"]), "fire": int(p["fire"])})
		if d != 0:
			p["dir"] = d
			_move(p, d)
		var c := cell_of(p["pos"])
		if pups.has(c):
			match int(pups[c]):
				PU_BOMB: p["cap"] = mini(MAX_BOMBS, int(p["cap"]) + 1)
				PU_FIRE: p["fire"] = mini(MAX_FIRE, int(p["fire"]) + 1)
				PU_SPEED: p["speed"] = mini(MAX_SPEED, int(p["speed"]) + 1)
			pups.erase(c)
	# fuses and blasts (chain reactions in the same tick)
	for k in flames.keys():
		flames[k] = int(flames[k]) - 1
		if int(flames[k]) <= 0:
			flames.erase(k)
	for b in bombs:
		b["fuse"] = int(b["fuse"]) - 1
	var exploded := true
	while exploded:
		exploded = false
		for b in bombs.duplicate():
			if int(b["fuse"]) <= 0:
				bombs.erase(b)
				_explode(b)
				exploded = true
	for p in players:
		if p["alive"] and not p["gone"] and flames.has(cell_of(p["pos"])) and int(p["shield"]) == 0:
			_knock_out(p)
	var alive := 0
	for p in players:
		if p["alive"] and not p["gone"]:
			alive += 1
	if alive <= 1 or tick >= round_ticks:
		over = true


func _bombs_of(slot: int) -> int:
	var n := 0
	for b in bombs:
		if int(b["owner"]) == slot:
			n += 1
	return n


## Grid-lane movement with corner sliding: moving along one axis first
## centres the bomber on the other axis when the way ahead is open.
func _move(p: Dictionary, d: int) -> void:
	var dv: Vector2i = DIRS[d]
	for s in int(p["speed"]) + 0:
		var pos: Vector2i = p["pos"]
		var c := cell_of(pos)
		var center := c * U + Vector2i(U / 2, U / 2)
		var ahead := c + dv
		var off := (pos - center) * Vector2i(absi(dv.y), absi(dv.x)) # offset across the lane
		if off != Vector2i.ZERO:
			if blocked(ahead) and _dot(pos - center, dv) >= 0:
				return
			p["pos"] = pos - Vector2i(signi(off.x), signi(off.y))
			continue
		var np := pos + dv
		if _dot(np - center, dv) > 0 and blocked(ahead):
			return
		p["pos"] = np


func _explode(b: Dictionary) -> void:
	var c: Vector2i = b["cell"]
	flames[c] = FLAME_TICKS
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		for k in range(1, int(b["fire"]) + 1):
			var cc: Vector2i = c + d * k
			var kind := kind_at(cc)
			if kind == STONE:
				break
			flames[cc] = FLAME_TICKS
			if kind == CRATE:
				grid[cc.y * W + cc.x] = EMPTY
				_credit(int(b["owner"]), 1)
				var roll := rng.randf()
				if roll < 0.3:
					pups[cc] = [PU_BOMB, PU_FIRE, PU_SPEED][rng.randi() % 3]
				break
			pups.erase(cc)
			var other := bomb_at(cc)
			if not other.is_empty():
				other["fuse"] = 0
	for p in players:
		if p["alive"] and not p["gone"] and flames.has(cell_of(p["pos"])) and int(p["shield"]) == 0:
			if int(p["slot"]) != int(b["owner"]):
				_credit(int(b["owner"]), 5)
			_knock_out(p)


func _credit(slot: int, n: int) -> void:
	for p in players:
		if int(p["slot"]) == slot:
			p["score"] = int(p["score"]) + n


func _knock_out(p: Dictionary) -> void:
	p["alive"] = false


func remove_player(uid: String) -> void:
	for p in players:
		if p["uid"] == uid:
			p["gone"] = true
			p["alive"] = false


func result() -> Dictionary:
	var winners: Array = []
	var scores := {}
	for p in players:
		scores[p["uid"]] = int(p["score"])
		if p["alive"] and not p["gone"]:
			winners.append(p["uid"])
	var reason := "last" if winners.size() == 1 else ("time" if not winners.is_empty() else "draw")
	if winners.size() == players.filter(func(q): return not q["gone"]).size() and winners.size() > 1:
		reason = "draw"
	return {"winners": winners, "reason": reason, "scores": scores}


# ---------------------------------------------------------------- snapshots

func encode() -> String:
	var w := RaCodec.new()
	w.u16(tick)
	w.u16(maxi(0, round_ticks - tick))
	var crates: Array = []
	for i in W * H:
		crates.append(grid[i] == CRATE)
	w.bits(crates)
	w.u8(players.size())
	for p in players:
		w.u8(int(p["slot"]) | (1 << 2 if p["alive"] else 0) | (1 << 3 if p["gone"] else 0) | (1 << 4 if int(p["shield"]) > 0 else 0) | (int(p["dir"]) << 5))
		w.u8(p["pos"].x)
		w.u8(p["pos"].y)
		w.u8(int(p["cap"]) | (int(p["fire"]) << 3))
		w.u8(int(p["speed"]))
		w.u16(int(p["score"]))
	w.u8(bombs.size())
	for b in bombs:
		w.u8(b["cell"].y * W + b["cell"].x)
		w.u8(int(b["fuse"]))
	w.u8(flames.size())
	for c in flames.keys():
		w.u8(c.y * W + c.x)
	w.u8(pups.size())
	for c in pups.keys():
		w.u8(c.y * W + c.x)
		w.u8(int(pups[c]))
	return w.text()


func decode(text: String) -> Dictionary:
	var r := RaCodec.reader(text)
	var t := r.r16()
	var left := r.r16()
	if r.bad or t <= _rx_t:
		return {}
	var cr := r.rbits(W * H)
	var ps: Array = []
	for k in r.r8():
		var a := r.r8()
		var x := r.r8()
		var y := r.r8()
		var st := r.r8()
		ps.append({"slot": a & 3, "alive": a & 4 != 0, "gone": a & 8 != 0, "shield": a & 16 != 0, "dir": a >> 5, "pos": Vector2(x, y),
				"cap": st & 7, "fire": st >> 3, "speed": r.r8(), "score": r.r16()})
	var bs: Array = []
	for k in r.r8():
		var ci := r.r8()
		bs.append({"cell": Vector2i(ci % W, ci / W), "fuse": r.r8()})
	var fl: Array = []
	for k in r.r8():
		var ci := r.r8()
		fl.append(Vector2i(ci % W, ci / W))
	var pu: Array = []
	for k in r.r8():
		var ci := r.r8()
		pu.append([Vector2i(ci % W, ci / W), r.r8()])
	if r.bad:
		return {}
	_rx_t = t
	return {"t": t, "left": float(left) / TICK_HZ, "crates": cr, "players": ps, "bombs": bs, "flames": fl, "pups": pu}


func view() -> Dictionary:
	var crates: Array = []
	for i in W * H:
		crates.append(grid[i] == CRATE)
	var ps: Array = []
	for p in players:
		ps.append({"slot": int(p["slot"]), "alive": bool(p["alive"]), "gone": bool(p["gone"]), "shield": int(p["shield"]) > 0, "dir": int(p["dir"]),
				"pos": Vector2(p["pos"]), "cap": int(p["cap"]), "fire": int(p["fire"]), "speed": int(p["speed"]), "score": int(p["score"])})
	var bs: Array = []
	for b in bombs:
		bs.append({"cell": b["cell"], "fuse": int(b["fuse"])})
	var fl: Array = flames.keys()
	var pu: Array = []
	for c in pups.keys():
		pu.append([c, int(pups[c])])
	return {"t": tick, "left": float(maxi(0, round_ticks - tick)) / TICK_HZ, "crates": crates, "players": ps, "bombs": bs, "flames": fl, "pups": pu}


static func lerp_view(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var v := b.duplicate()
	var ps: Array = []
	for k in (b["players"] as Array).size():
		var pb: Dictionary = (b["players"][k] as Dictionary).duplicate()
		if k < (a["players"] as Array).size() and a["players"][k]["alive"] and pb["alive"]:
			pb["pos"] = (a["players"][k]["pos"] as Vector2).lerp(pb["pos"], f)
		ps.append(pb)
	v["players"] = ps
	v["left"] = lerpf(float(a["left"]), float(b["left"]), f)
	return v


# ---------------------------------------------------------------- bots

func _danger() -> Dictionary:
	var out := {}
	for c in flames.keys():
		out[c] = true
	for b in bombs:
		var c: Vector2i = b["cell"]
		out[c] = true
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			for k in range(1, int(b["fire"]) + 1):
				var cc: Vector2i = c + d * k
				if kind_at(cc) != EMPTY:
					break
				out[cc] = true
	return out


## First step toward the nearest cell where `goal` holds: [dir, distance] or [0, -1].
func _path(from: Vector2i, goal: Callable, avoid: Dictionary, max_d := 12) -> Array:
	var prev := {from: Vector2i(-1, -1)}
	var todo: Array = [[from, 0]]
	while not todo.is_empty():
		var it: Array = todo.pop_front()
		var c: Vector2i = it[0]
		if goal.call(c) and c != from:
			var step_c := c
			while prev[step_c] != from:
				step_c = prev[step_c]
			var dv := step_c - from
			return [DIRS.find(dv), int(it[1])]
		if int(it[1]) >= max_d:
			continue
		for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var nc: Vector2i = c + d
			if prev.has(nc) or blocked(nc) or avoid.has(nc):
				continue
			prev[nc] = c
			todo.append([nc, int(it[1]) + 1])
	return [0, -1]


## Practice / test bot: escapes blasts, bombs crates and rivals it can
## escape from, wanders toward the nearest crate or rival otherwise.
func bot_input(uid: String) -> String:
	var p: Dictionary = {}
	for q in players:
		if q["uid"] == uid:
			p = q
	if p.is_empty() or not p["alive"]:
		return "0,%d" % int(p.get("seen_b", 0))
	var c := cell_of(p["pos"])
	var nb := int(p["seen_b"])
	var danger := _danger()
	if danger.has(c):
		var esc := _path(c, func(x: Vector2i) -> bool: return not danger.has(x), flames, 8)
		return "%d,%d" % [int(esc[0]), nb]
	var near_target := false
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if kind_at(c + d) == CRATE:
			near_target = true
	for q in players:
		if q != p and q["alive"] and not q["gone"] and (cell_of(q["pos"]) - c).length() <= 2.0:
			near_target = true
	if near_target and _bombs_of(int(p["slot"])) < int(p["cap"]) and bomb_at(c).is_empty():
		# only if there is somewhere safe to go afterwards
		var with_bomb := danger.duplicate()
		with_bomb[c] = true
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			for k in range(1, int(p["fire"]) + 1):
				var cc: Vector2i = c + d * k
				if kind_at(cc) != EMPTY:
					break
				with_bomb[cc] = true
		var esc := _path(c, func(x: Vector2i) -> bool: return not with_bomb.has(x), {}, 6)
		if int(esc[1]) > 0 and rng.randf() < 0.6:
			return "%d,%d" % [int(esc[0]), nb + 1]
	var go := _path(c, func(x: Vector2i) -> bool:
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if kind_at(x + d) == CRATE:
				return true
		for q in players:
			if q != p and q["alive"] and cell_of(q["pos"]) == x:
				return true
		return pups.has(x), danger, 14)
	if int(go[0]) == 0 and rng.randf() < 0.3:
		var rd := rng.randi_range(1, 4)
		if not danger.has(c + DIRS[rd]):
			return "%d,%d" % [rd, nb]
	return "%d,%d" % [int(go[0]), nb]


static func _dot(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y
