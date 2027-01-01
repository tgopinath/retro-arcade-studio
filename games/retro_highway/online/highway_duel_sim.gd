class_name HighwayDuelSim
extends RefCounted
## Retro Highway "Online 1v1 race": both drivers race the same seeded road at
## the same time, each phone driving its own car (ghost-synced: you see the
## other car as a see-through ghost from its progress, ~5 updates a second).
## First to 2,000 m wins (the server's clock decides who finished first);
## after 2 minutes the one further along wins. Crashing into traffic doesn't
## put you out: the car slows to a stop and speeds up again (kid-friendly).
## Nitro strips on the road give a burst of speed.
##
## The road (traffic and nitro strips) is fixed in distance from the room's
## seed, so both drivers meet exactly the same cars at the same places.
## Progress string: "dist,lane,crashes,fin" (fin 1 when past the line).

const LANES := 4
const RACE_M := 2000.0
const LIMIT_S := 120.0
const COUNTDOWN_S := 3.0
const MAX_SPEED := 46.0        # m/s
const ACCEL := 16.0
const NITRO_SPEED := 62.0
const NITRO_S := 1.6
const CRASH_S := 1.2
const CAR_LEN := 7.0           # metres a car takes up on the road
const SEG := 30.0              # one traffic row every 30 m
const LANE_TIME := 0.16        # seconds to slide one lane

var seed_ := 1
var limit_s := LIMIT_S         # shorter in the end-to-end test
var t := 0.0                   # race clock (after the countdown)
var countdown := COUNTDOWN_S
var dist := 0.0
var speed := 0.0
var lane := 1
var lane_x := 1.0              # drawn lane position (slides)
var crashes := 0
var stun := 0.0
var nitro := 0.0
var finished_at := -1.0
var out := false               # never true: nobody is knocked out of a race
var over := false
var me := ""
var others := {}               # uid -> {dist, lane, crashes, fin, prev_dist, at}
var _last_dir := 0
var _hit_rows := {}
var _bot_rng := RandomNumberGenerator.new()


func setup(s: int, roster: Array, _opt: int) -> void:
	seed_ = s
	_bot_rng.seed = s + 17
	lane = 1
	lane_x = 1.0


## Traffic in row k (every SEG metres from 120 m): the lanes with a car, never
## all four (there's always a way through) and deterministic for the seed.
func row_cars(k: int) -> Array:
	if k < 4:
		return []
	var h := RaCodec.hash32("%d:%d" % [seed_, k])
	var n := 1 + int(h % 3) if k > 12 else 1
	var lanes: Array = []
	var pick := int(h >> 4)
	for i in n:
		var l := (pick + i * 2 + (h >> (8 + i)) % 2) % LANES
		if not lanes.has(l):
			lanes.append(l)
	if lanes.size() >= LANES:
		lanes.pop_back()
	return lanes


## A nitro strip in row k (between car rows), or -1.
func row_nitro(k: int) -> int:
	if k < 6:
		return -1
	var h := RaCodec.hash32("n%d:%d" % [seed_, k])
	return int(h % LANES) if h % 5 == 0 else -1


static func row_at(k: int) -> float:
	return 120.0 + float(k) * SEG


## dir: 2 right, 4 left (edges count once: hold doesn't keep sliding).
func race_update(dt: float, input: String) -> void:
	if over:
		return
	var d := int(input.split(",")[0]) if input != "" else 0
	if d != _last_dir and (d == 2 or d == 4):
		lane = clampi(lane + (1 if d == 2 else -1), 0, LANES - 1)
	_last_dir = d
	lane_x = move_toward(lane_x, float(lane), dt / LANE_TIME)
	if countdown > 0.0:
		countdown -= dt
		return
	t += dt
	if stun > 0.0:
		stun -= dt
		speed = move_toward(speed, 0.0, 80.0 * dt)
	else:
		var top := NITRO_SPEED if nitro > 0.0 else MAX_SPEED
		speed = move_toward(speed, top, ACCEL * dt * (2.0 if nitro > 0.0 else 1.0))
	nitro = maxf(0.0, nitro - dt)
	var before := dist
	dist += speed * dt
	# rows crossed this frame
	var k0 := int(floor((before - 120.0) / SEG))
	var k1 := int(floor((dist - 120.0) / SEG))
	for k in range(maxi(0, k0), k1 + 2):
		var at := row_at(k)
		var near: bool = absf(dist - at) < CAR_LEN * 0.5 or (before < at and dist >= at)
		var cur := int(round(lane_x))
		if near and row_cars(k).has(cur) and absf(lane_x - float(cur)) < 0.45 and not _hit_rows.has(k) and stun <= 0.0:
			_hit_rows[k] = true
			crashes += 1
			stun = CRASH_S
			nitro = 0.0
			dist = at - CAR_LEN * 0.6
		var nl := row_nitro(k)
		var mid := at + SEG * 0.5
		if nl >= 0 and before < mid and dist >= mid and int(round(lane_x)) == nl and stun <= 0.0:
			nitro = NITRO_S
	if dist >= RACE_M and finished_at < 0.0:
		finished_at = t
		dist = RACE_M
	if finished_at >= 0.0:
		speed = move_toward(speed, 0.0, 30.0 * dt)
		dist = RACE_M


func progress() -> String:
	return "%d,%d,%d,%d" % [int(dist), lane, crashes, 1 if finished_at >= 0.0 else 0]


static func parse(p: String) -> Dictionary:
	var a := p.split(",")
	if a.size() < 4:
		return {"dist": 0.0, "lane": 1, "crashes": 0, "fin": false}
	return {"dist": clampf(float(a[0]), 0.0, RACE_M), "lane": clampi(int(a[1]), 0, LANES - 1), "crashes": maxi(0, int(a[2])), "fin": a[3] == "1"}


## The other drivers' progress strings: {uid: "dist,lane,crashes,fin"}.
func apply_others(o: Dictionary) -> void:
	for uid in o.keys():
		var p := parse(str(o[uid]))
		var cur: Dictionary = others.get(uid, {})
		if cur.is_empty() or float(p["dist"]) != float(cur.get("dist", -1.0)):
			p["prev_dist"] = float(cur.get("shown", p["dist"]))
			p["shown"] = p["prev_dist"]
			others[uid] = p
		else:
			p["prev_dist"] = cur.get("prev_dist", p["dist"])
			p["shown"] = cur.get("shown", p["dist"])
			others[uid] = p


## Ghost cars glide toward their latest reported distance.
func ghost_step(dt: float) -> void:
	for uid in others.keys():
		var o: Dictionary = others[uid]
		o["shown"] = move_toward(float(o["shown"]), float(o["dist"]), maxf(10.0, absf(float(o["dist"]) - float(o["shown"])) * 4.0) * dt)


## Over when anyone crossed the line, or the time ran out.
func race_over(o: Dictionary, fins: Array) -> bool:
	if not fins.is_empty() or finished_at >= 0.0:
		return true
	for uid in o.keys():
		if parse(str(o[uid]))["fin"]:
			return true
	return t >= limit_s


## Winner: the first finish by the server clock; if nobody finished, the one
## further along (equal distance: fewer crashes; still equal: a draw).
func race_result(o: Dictionary, fins: Array) -> Dictionary:
	var scores := {me: int(dist)}
	for uid in o.keys():
		scores[uid] = int(parse(str(o[uid]))["dist"])
	if not fins.is_empty():
		return {"winners": [str(fins[0][0])], "reason": "finish", "scores": scores}
	var rows: Array = [[me, dist, crashes]]
	for uid in o.keys():
		var p := parse(str(o[uid]))
		if bool(p["fin"]):
			return {"winners": [uid], "reason": "finish", "scores": scores}
		rows.append([uid, float(p["dist"]), int(p["crashes"])])
	if finished_at >= 0.0:
		return {"winners": [me], "reason": "finish", "scores": scores}
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] or (a[1] == b[1] and a[2] < b[2]))
	if rows.size() > 1 and float(rows[0][1]) == float(rows[1][1]) and int(rows[0][2]) == int(rows[1][2]):
		return {"winners": [], "reason": "draw", "scores": scores}
	return {"winners": [rows[0][0]], "reason": "time", "scores": scores}


func view() -> Dictionary:
	return {"dist": dist, "lane_x": lane_x, "speed": speed, "stun": stun, "nitro": nitro, "countdown": countdown,
			"left": maxf(0.0, limit_s - t), "finished": finished_at >= 0.0, "crashes": crashes}


## Practice bot: changes lane when a car is coming up in its lane, heads for
## nitro strips, and is a little slow to react.
func bot_input(_uid: String) -> String:
	var k := int(floor((dist - 120.0) / SEG)) + 1
	var ahead := row_at(k) - dist
	var d := 0
	if ahead < 26.0 and row_cars(k).has(lane) and _bot_rng.randf() < 0.85:
		for side in ([2, 4] if _bot_rng.randf() < 0.5 else [4, 2]):
			var nl := lane + (1 if side == 2 else -1)
			if nl >= 0 and nl < LANES and not row_cars(k).has(nl):
				d = side
				break
	elif row_nitro(k) >= 0 and row_nitro(k) != lane and _bot_rng.randf() < 0.05:
		d = 2 if row_nitro(k) > lane else 4
	if d == _last_dir:
		return "0"
	return str(d)
