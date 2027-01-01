class_name RaRealtime
extends RefCounted
## Host-authoritative real-time match loop, independent of the network so it
## can be tested in one process:
##   host   steps the game's sim at its fixed tick rate with everyone's latest
##          input and hands out a compact snapshot every SNAP_EVERY ticks
##          (~10 a second); it renders its own sim through the same buffer
##   guest  feeds received snapshots into an interpolation buffer and renders
##          a smoothed view a little in the past (jitter buffer)
## A sim (games/*/online/*_sim.gd) provides:
##   const TICK_HZ, SNAP_EVERY
##   setup(seed, roster: [{uid, slot, team}], opt), step(inputs: {uid: String})
##   encode() -> String, static decode(String) -> Dictionary (view, {} if bad)
##   view() -> Dictionary (same shape as decode(encode()))
##   static lerp_view(a, b, f) -> Dictionary
##   remove_player(uid), over: bool, result() -> {winners: [uid], reason, scores: {uid: int}}
##   static idle_input() -> String

var sim
var is_host := false
var me := ""
var tick := 0
var interp: Interp
var gate := RaRoom.InputGate.new()
var latest := {}          # uid -> input string the host uses
var snaps_out := 0
var snaps_in := 0
var _acc := 0.0
var _final_sent := false
var _dt := 0.05


func _init(s, host: bool, my_uid: String) -> void:
	sim = s
	is_host = host
	me = my_uid
	_dt = 1.0 / float(s.TICK_HZ)
	# guests watch ~2 snapshots behind (smooth through jitter); the host 1 tick
	interp = Interp.new(s, float(s.TICK_HZ), float(s.SNAP_EVERY) * 2.2 if not host else 1.0)
	if host:
		interp.push(0, s.view())


## Host: advance by dt with my input and the room's inputs ({uid: {q, i}}).
## Returns the snapshots to publish this frame: [[tick, text], ...] (usually 0 or 1).
func host_update(dt: float, my_input: String, remote: Dictionary) -> Array:
	var out: Array = []
	for uid in remote.keys():
		if uid == me:
			continue
		var i: Variant = gate.take(uid, int(remote[uid]["q"]), str(remote[uid]["i"]))
		if i != null:
			latest[uid] = i
	latest[me] = my_input
	_acc += minf(dt, 0.25)
	while _acc >= _dt and not sim.over:
		_acc -= _dt
		sim.step(latest)
		_consume_once()
		tick += 1
		interp.push(tick, sim.view())
		if tick % int(sim.SNAP_EVERY) == 0 or sim.over:
			out.append([tick, sim.encode()])
			snaps_out += 1
	if sim.over and not _final_sent:
		_final_sent = true
		if out.is_empty() or int(out[-1][0]) != tick:
			out.append([tick, sim.encode()])
	interp.advance(dt)
	return out


## One-shot parts of inputs (a fire press counted once) are kept as counters
## inside the input strings, so nothing needs clearing here; hook for sims.
func _consume_once() -> void:
	pass


## Guest: a snapshot arrived.
func guest_receive(t: int, text: String) -> bool:
	var v: Dictionary = sim.decode(text)
	if v.is_empty():
		return false
	if interp.push(t, v):
		snaps_in += 1
		tick = maxi(tick, t)
		return true
	return false


func guest_update(dt: float) -> void:
	interp.advance(dt)


## The view to draw this frame.
func view() -> Dictionary:
	return interp.current()


## Interpolation / jitter buffer over (tick, view) frames.
class Interp:
	extends RefCounted
	var sim
	var hz := 20.0
	var delay := 2.0     # in ticks
	var frames: Array = [] # [[t, view]], increasing t
	var play_t := -1.0

	func _init(s, tick_hz: float, delay_ticks: float) -> void:
		sim = s
		hz = tick_hz
		delay = delay_ticks

	## False for an old or repeated frame.
	func push(t: int, v: Dictionary) -> bool:
		if not frames.is_empty() and t <= int(frames[-1][0]):
			return false
		frames.append([t, v])
		if play_t < 0.0:
			play_t = float(t) - delay
		while frames.size() > 2 and float(frames[1][0]) < play_t - 1.0:
			frames.pop_front()
		while frames.size() > 40:
			frames.pop_front()
		return true

	func latest_t() -> int:
		return -1 if frames.is_empty() else int(frames[-1][0])

	func advance(dt: float) -> void:
		if frames.is_empty():
			return
		play_t += dt * hz
		var target := float(frames[-1][0]) - delay
		var err := target - play_t
		if absf(err) > maxf(6.0, delay * 3.0):
			play_t = target # far off (a stall, a jump): snap
		else:
			play_t += err * minf(1.0, dt * 2.5) # ease toward the target
		play_t = minf(play_t, float(frames[-1][0])) # never run past the newest snapshot

	func current() -> Dictionary:
		if frames.is_empty():
			return {}
		if play_t <= float(frames[0][0]):
			return frames[0][1]
		for k in range(frames.size() - 1, -1, -1):
			if float(frames[k][0]) <= play_t:
				if k == frames.size() - 1:
					return frames[k][1]
				var a: Array = frames[k]
				var b: Array = frames[k + 1]
				var f := (play_t - float(a[0])) / maxf(1.0, float(b[0]) - float(a[0]))
				return sim.lerp_view(a[1], b[1], clampf(f, 0.0, 1.0))
		return frames[0][1]
