class_name SnakeArenaSim
extends RefCounted
## Snake Evolution "Online arena": 2-6 snakes in one 28x28 arena for two
## minutes. Eat food to grow (+1, golden +3); a snake that runs into a wall or
## another body crashes, drops its body as food and comes back after 2 s as a
## see-through "ghost" for 2 s (nobody is out for good, kid-friendly). Running
## into another snake's body gives that snake +5. Highest score at the end wins.
##
## Runs on the host's phone (RaRealtime) at 8 ticks a second, one cell per
## tick. Snapshots: full bodies in a keyframe every 16 ticks (and for short
## snakes), otherwise each snake's last 3 heads + length (guests rebuild the
## bodies; up to 2 lost snapshots in a row are covered), food only when it
## changed. ~100 bytes for 6 snakes.
## Input string: "n:ab" = n direction presses so far, a and b the last two
## (1 up, 2 right, 3 down, 4 left), so quick double turns are never lost.

const TICK_HZ := 8
const SNAP_EVERY := 1
const W := 28
const H := 28
const ROUND_TICKS := 960       # 2 minutes
const START_LEN := 4
const MAX_LEN := 60
const RESPAWN_TICKS := 16
const GHOST_TICKS := 16
const KEYFRAME := 16
const MAX_FOOD := 40
const KILL_POINTS := 5
const DIRS := [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const SPAWNS := [[Vector2i(4, 4), 2], [Vector2i(23, 23), 4], [Vector2i(23, 4), 3], [Vector2i(4, 23), 1], [Vector2i(14, 3), 3], [Vector2i(13, 24), 1]]

var rng := RandomNumberGenerator.new()
var round_ticks := ROUND_TICKS   # shorter in the end-to-end test
var tick := 0
var over := false
var snakes: Array = []          # [{uid, slot, body: [Vector2i] head first, dir, queue, seen_n, alive, ghost, wait, grow, score, gone}]
var food := {}                  # Vector2i -> kind (1 normal, 3 golden)
var _food_changed := true
var _base_food := 4
# guest-side decoder state
var _rx_t := -1
var _rx_bodies := {}
var _rx_food: Array = []


func setup(seed_: int, roster: Array, _opt: int) -> void:
	rng.seed = seed_
	snakes.clear()
	for p in roster:
		var slot := clampi(int(p["slot"]), 0, 5)
		var s := {"uid": str(p["uid"]), "slot": slot, "body": [], "dir": 2, "queue": [], "seen_n": 0, "alive": true,
				"ghost": 0, "wait": 0, "grow": 0, "score": 0, "gone": false}
		_spawn(s)
		s["ghost"] = 0
		snakes.append(s)
	_base_food = 3 + snakes.size()
	for i in _base_food:
		_add_food(1)


func _spawn(s: Dictionary) -> void:
	var sp: Array = SPAWNS[int(s["slot"])]
	var head: Vector2i = sp[0]
	var d := int(sp[1])
	var body: Array = []
	for k in START_LEN:
		body.append(head - DIRS[d] * k)
	s["body"] = body
	s["dir"] = d
	s["queue"] = []
	s["alive"] = true
	s["wait"] = 0
	s["grow"] = 0
	s["ghost"] = GHOST_TICKS


static func idle_input() -> String:
	return "0:00"


func _occupied() -> Dictionary:
	var occ := {}
	for s in snakes:
		if s["alive"] and not s["gone"]:
			for c in s["body"]:
				occ[c] = true
	return occ


func _add_food(kind: int) -> void:
	var occ := _occupied()
	for attempt in 60:
		var c := Vector2i(rng.randi_range(1, W - 2), rng.randi_range(1, H - 2))
		if not occ.has(c) and not food.has(c):
			food[c] = kind
			_food_changed = true
			return


## Turns arriving in the input string are queued (at most 2 new ones per tick).
func _read_input(s: Dictionary, i: String) -> void:
	var parts := i.split(":")
	if parts.size() != 2:
		return
	var n := int(parts[0])
	var new := clampi(n - int(s["seen_n"]), 0, 2)
	s["seen_n"] = maxi(n, int(s["seen_n"]))
	var dd := parts[1]
	for k in range(dd.length() - new, dd.length()):
		if k >= 0:
			var d := int(dd[k])
			if d >= 1 and d <= 4 and (s["queue"] as Array).size() < 3:
				s["queue"].append(d)


func step(inputs: Dictionary) -> void:
	if over:
		return
	tick += 1
	for s in snakes:
		if s["gone"]:
			continue
		if inputs.has(s["uid"]):
			_read_input(s, str(inputs[s["uid"]]))
		if not s["alive"]:
			s["wait"] = int(s["wait"]) - 1
			if int(s["wait"]) <= 0:
				_spawn(s)
			continue
		if int(s["ghost"]) > 0:
			s["ghost"] = int(s["ghost"]) - 1
		while not (s["queue"] as Array).is_empty():
			var d := int(s["queue"].pop_front())
			if d != int(s["dir"]) and DIRS[d] != -DIRS[int(s["dir"])]:
				s["dir"] = d
				break
	# move heads
	var new_heads := {}
	for s in snakes:
		if s["gone"] or not s["alive"]:
			continue
		var head: Vector2i = s["body"][0] + DIRS[int(s["dir"])]
		new_heads[s["uid"]] = head
		s["body"].push_front(head)
		var f := int(food.get(head, 0))
		if f > 0:
			food.erase(head)
			_food_changed = true
			s["grow"] = int(s["grow"]) + f
			s["score"] = int(s["score"]) + f
		if int(s["grow"]) > 0 and (s["body"] as Array).size() <= MAX_LEN:
			s["grow"] = int(s["grow"]) - 1
		else:
			s["body"].pop_back()
	# collisions (ghosts pass through and can't be hit)
	var dead: Array = []
	for s in snakes:
		if not new_heads.has(s["uid"]):
			continue
		var head: Vector2i = new_heads[s["uid"]]
		if head.x < 0 or head.y < 0 or head.x >= W or head.y >= H:
			dead.append([s, null])
			continue
		if int(s["ghost"]) > 0:
			continue
		for o in snakes:
			if o["gone"] or not o["alive"] or int(o["ghost"]) > 0:
				continue
			var b: Array = o["body"]
			var from := 1 if o == s else 0
			var hit := false
			for k in range(from, b.size()):
				if b[k] == head:
					hit = true
					break
			if hit:
				dead.append([s, o if o != s and b[0] != head else null])
				break
	for d in dead:
		var s: Dictionary = d[0]
		if not s["alive"]:
			continue
		if d[1] != null:
			d[1]["score"] = int(d[1]["score"]) + KILL_POINTS
		_crash(s)
	var n_food := 0
	for c in food.keys():
		n_food += 1
	if n_food < _base_food:
		_add_food(3 if rng.randf() < 0.12 else 1)
	if tick >= round_ticks:
		over = true


func _crash(s: Dictionary) -> void:
	var b: Array = s["body"]
	for k in range(1, b.size(), 2):
		var c: Vector2i = b[k]
		if food.size() < MAX_FOOD and c.x >= 0 and c.y >= 0 and c.x < W and c.y < H:
			food[c] = 1
			_food_changed = true
	s["alive"] = false
	s["body"] = []
	s["wait"] = RESPAWN_TICKS


## A player left: their snake leaves the arena (its body becomes food).
func remove_player(uid: String) -> void:
	for s in snakes:
		if s["uid"] == uid and not s["gone"]:
			if s["alive"]:
				_crash(s)
			s["gone"] = true


func result() -> Dictionary:
	var best := -1
	var scores := {}
	for s in snakes:
		scores[s["uid"]] = int(s["score"])
		if not s["gone"]:
			best = maxi(best, int(s["score"]))
	var winners: Array = []
	for s in snakes:
		if not s["gone"] and int(s["score"]) == best:
			winners.append(s["uid"])
	return {"winners": winners, "reason": "time", "scores": scores}


func ticks_left() -> int:
	return maxi(0, round_ticks - tick)


# ---------------------------------------------------------------- snapshots

## Flags: 1 alive, 2 ghost, 4 gone, 8 full body follows (else 3 heads).
func encode() -> String:
	var w := RaCodec.new()
	var key := tick % KEYFRAME == 0 or over
	w.u16(tick)
	w.u16(ticks_left())
	w.u8(snakes.size())
	w.u8(1 if (key or _food_changed) else 0)
	for s in snakes:
		var b: Array = s["body"]
		var full: bool = key or b.size() <= 6 or not s["alive"]
		var fl := (1 if s["alive"] else 0) | (2 if int(s["ghost"]) > 0 else 0) | (4 if s["gone"] else 0) | (8 if full else 0)
		w.u8(int(s["slot"]))
		w.u8(fl)
		w.u8(int(s["dir"]))
		w.u16(int(s["score"]))
		w.u16(b.size())
		if full:
			for c in b:
				w.u16(c.y * W + c.x)
		else:
			for k in 3:
				var c: Vector2i = b[mini(k, b.size() - 1)]
				w.u16(c.y * W + c.x)
	if key or _food_changed:
		w.u8(food.size())
		for c in food.keys():
			w.u16(c.y * W + c.x)
			w.u8(int(food[c]))
		_food_changed = false
	return w.text()


static func _cell(v: int) -> Vector2i:
	return Vector2i(v % W, v / W)


## Rebuilds the view from a snapshot; deltas use the bodies decoded before.
## {} when it can't be used yet (missed too much: wait for the next keyframe).
func decode(text: String) -> Dictionary:
	var r := RaCodec.reader(text)
	var t := r.r16()
	var left := r.r16()
	var n := r.r8()
	var has_food := r.r8() == 1
	if r.bad or t <= _rx_t:
		return {}
	var gap := t - _rx_t
	var out_snakes: Array = []
	var bodies := {}
	var usable := true
	for k in n:
		var slot := r.r8()
		var fl := r.r8()
		var d := r.r8()
		var sc := r.r16()
		var ln := r.r16()
		var body: Array = []
		if fl & 8:
			for j in ln:
				body.append(_cell(r.r16()))
		else:
			var heads: Array = []
			for j in 3:
				heads.append(_cell(r.r16()))
			var prev: Array = _rx_bodies.get(slot, [])
			if prev.is_empty() or gap > 3 or _rx_t < 0:
				usable = false
			else:
				# heads[0] is the newest: the last `gap` heads go in front of the old body
				body = heads.slice(0, mini(gap, 3))
				body.append_array(prev)
				body = body.slice(0, ln)
		bodies[slot] = body
		out_snakes.append({"slot": slot, "alive": fl & 1 != 0, "ghost": fl & 2 != 0, "gone": fl & 4 != 0, "dir": d, "score": sc, "body": body})
	if has_food:
		var nf := r.r8()
		var fl2: Array = []
		for j in nf:
			fl2.append([_cell(r.r16()), r.r8()])
		_rx_food = fl2
	if r.bad or not usable:
		return {}
	_rx_t = t
	_rx_bodies = bodies
	return {"t": t, "left": float(left) / TICK_HZ, "snakes": out_snakes, "food": _rx_food.duplicate()}


func view() -> Dictionary:
	var out: Array = []
	for s in snakes:
		out.append({"slot": int(s["slot"]), "alive": bool(s["alive"]), "ghost": int(s["ghost"]) > 0, "gone": bool(s["gone"]),
				"dir": int(s["dir"]), "score": int(s["score"]), "body": (s["body"] as Array).duplicate()})
	var fd: Array = []
	for c in food.keys():
		fd.append([c, int(food[c])])
	return {"t": tick, "left": float(ticks_left()) / TICK_HZ, "snakes": out, "food": fd}


## Cell movement is drawn sliding: the view keeps the next frame and the fraction.
static func lerp_view(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var v := a.duplicate()
	v["next"] = b
	v["f"] = f
	v["left"] = lerpf(float(a.get("left", 0)), float(b.get("left", 0)), f)
	return v


# ---------------------------------------------------------------- bots

## A simple bot (practice and tests): heads for the nearest food, avoids
## walls and bodies one step ahead.
func bot_input(uid: String) -> String:
	var s: Dictionary = {}
	for q in snakes:
		if q["uid"] == uid:
			s = q
	if s.is_empty() or not s["alive"] or (s["body"] as Array).is_empty():
		return "%d:00" % int(s.get("seen_n", 0))
	var head: Vector2i = s["body"][0]
	var occ := _occupied()
	var target := head
	var best := 99999
	for c in food.keys():
		var dist: int = absi(c.x - head.x) + absi(c.y - head.y)
		if dist < best:
			best = dist
			target = c
	var options: Array = []
	for d in [1, 2, 3, 4]:
		if DIRS[d] == -DIRS[int(s["dir"])]:
			continue
		var nc: Vector2i = head + DIRS[d]
		if nc.x < 0 or nc.y < 0 or nc.x >= W or nc.y >= H or occ.has(nc):
			continue
		var score: int = -(absi(target.x - nc.x) + absi(target.y - nc.y)) * 10 + rng.randi_range(0, 3)
		options.append([score, d])
	if options.is_empty():
		return "%d:%d%d" % [int(s["seen_n"]), int(s["dir"]), int(s["dir"])]
	options.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var want := int(options[0][1])
	if want == int(s["dir"]):
		return "%d:%d%d" % [int(s["seen_n"]), want, want]
	return "%d:%d%d" % [int(s["seen_n"]) + 1, int(s["dir"]), want]
