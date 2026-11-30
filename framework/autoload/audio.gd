extends Node
## Sound effects and music, synthesized at runtime.
##
## Every sound is generated from short oscillator "segments", so the studio
## ships no third-party audio and all SFX/music are original. Games can add
## their own sounds with register_sfx() and their own loops with play_music().

const RATE := 22050
const MUSIC_RATE := 16000
const SFX_VOICES := 10
## Extra frames appended after every buffer. The native mixer's resampler reads
## a few frames past the play position; without a tail it could read past the
## buffer end and segfault on Android (seen on the API 36 emulator).
const PAD_FRAMES := 512

var _sfx: Dictionary = {}          # name -> AudioStreamWAV
var _sfx_defs: Dictionary = {}     # name -> Array (lazy synth)
var _music_cache: Dictionary = {}  # name -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_name := ""
var _pending_music := ""
var _music_bus := -1
var _sfx_bus := -1
var _tasks: Dictionary = {}        # name -> WorkerThreadPool task id


## Silence everything while the app is in the background (home button, call,
## notification shade); restore the user's volumes when it returns.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			AudioServer.set_bus_mute(0, true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			AudioServer.set_bus_mute(0, false)


func _exit_tree() -> void:
	for id in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_bus = _ensure_bus("Music")
	_sfx_bus = _ensure_bus("SFX")
	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_register_defaults()
	_apply_volumes()
	prewarm_sfx()
	Settings.changed.connect(func(_k, _v): _apply_volumes())


func _ensure_bus(bus_name: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _apply_volumes() -> void:
	var mv: float = Settings.get_value("music_volume")
	var sv: float = Settings.get_value("sfx_volume")
	AudioServer.set_bus_volume_db(_music_bus, linear_to_db(max(mv, 0.0001)))
	AudioServer.set_bus_volume_db(_sfx_bus, linear_to_db(max(sv, 0.0001)))
	AudioServer.set_bus_mute(_music_bus, not Settings.get_value("music_on") or mv <= 0.01)
	AudioServer.set_bus_mute(_sfx_bus, not Settings.get_value("sfx_on") or sv <= 0.01)


# --- SFX -------------------------------------------------------------------

## segments: Array of Dictionaries {f0, f1, dur, wave, vol, attack, duty}
## wave: "square" | "tri" | "saw" | "sine" | "noise"
func register_sfx(sfx_name: String, segments: Array) -> void:
	_sfx_defs[sfx_name] = segments
	_sfx.erase(sfx_name)


func has_sfx(sfx_name: String) -> bool:
	return _sfx_defs.has(sfx_name)


func play(sfx_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _sfx_defs.has(sfx_name):
		push_warning("Audio: unknown sfx '%s'" % sfx_name)
		return
	if not _sfx.has(sfx_name):
		_sfx[sfx_name] = synth(_sfx_defs[sfx_name], RATE)
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sfx[sfx_name]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


## Plays with a small random pitch spread so repeated sounds don't fatigue.
func play_varied(sfx_name: String, spread := 0.08) -> void:
	play(sfx_name, 1.0 + randf_range(-spread, spread))


func synth(segments: Array, rate: int) -> AudioStreamWAV:
	return _wav(_synth_pcm(segments, rate, RandomNumberGenerator.new()), rate)


## Renders every registered effect on a worker thread so the first explosion
## of a run doesn't stall a frame (GDScript synthesis of a 0.45 s noise burst
## takes tens of ms on a phone). play() still synthesises on demand if an
## effect is needed before the worker finishes.
func prewarm_sfx() -> void:
	var todo := {}
	for n in _sfx_defs:
		if not _sfx.has(n):
			todo[n] = _sfx_defs[n].duplicate(true)
	if todo.is_empty() or _tasks.has("__sfx"):
		return
	_tasks["__sfx"] = WorkerThreadPool.add_task(func():
		var rng := RandomNumberGenerator.new()
		var out := {}
		for n in todo:
			out[n] = _synth_pcm(todo[n], RATE, rng)
		call_deferred("_on_sfx_ready", out))


func _on_sfx_ready(pcm: Dictionary) -> void:
	if _tasks.has("__sfx"):
		WorkerThreadPool.wait_for_task_completion(_tasks["__sfx"])
		_tasks.erase("__sfx")
	for n in pcm:
		if not _sfx.has(n) and _sfx_defs.has(n):
			_sfx[n] = _wav(pcm[n], RATE)


func _wav(bytes: PackedByteArray, rate: int) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	return w


## Pure function of its inputs: safe to run on a worker thread.
func _synth_pcm(segments: Array, rate: int, rng: RandomNumberGenerator) -> PackedByteArray:
	var total := 0
	for s in segments:
		total += int(float(s.get("dur", 0.1)) * rate)
	var bytes := PackedByteArray()
	bytes.resize((total + PAD_FRAMES) * 2)  # zero-filled silent tail
	var i := 0
	var phase := 0.0
	var noise_val := 0.0
	for s in segments:
		var n := int(float(s.get("dur", 0.1)) * rate)
		var f0: float = s.get("f0", 440.0)
		var f1: float = s.get("f1", f0)
		var vol: float = s.get("vol", 0.5)
		var wave: String = s.get("wave", "square")
		var duty: float = s.get("duty", 0.5)
		var attack: float = max(1.0, float(s.get("attack", 0.005)) * rate)
		for j in n:
			var t := float(j) / maxi(1, n)
			var f := lerpf(f0, f1, t)
			phase += f / rate
			if phase >= 1.0:
				phase -= floor(phase)
				noise_val = rng.randf() * 2.0 - 1.0
			var v := 0.0
			match wave:
				"square": v = 1.0 if phase < duty else -1.0
				"tri": v = 4.0 * absf(phase - 0.5) - 1.0
				"saw": v = 2.0 * phase - 1.0
				"sine": v = sin(phase * TAU)
				"noise": v = noise_val
			var env := minf(1.0, j / attack) * pow(1.0 - t, 1.6)
			bytes.encode_s16(i * 2, int(clampf(v * env * vol, -1.0, 1.0) * 32000.0))
			i += 1
	return bytes


func _register_defaults() -> void:
	register_sfx("click", [{"f0": 880, "f1": 1320, "dur": 0.045, "vol": 0.25, "wave": "square", "duty": 0.25}])
	register_sfx("back", [{"f0": 700, "f1": 420, "dur": 0.06, "vol": 0.25, "wave": "square", "duty": 0.25}])
	register_sfx("coin", [{"f0": 988, "dur": 0.06, "vol": 0.3}, {"f0": 1318, "dur": 0.2, "vol": 0.3}])
	register_sfx("pop", [{"f0": 500, "f1": 1400, "dur": 0.07, "vol": 0.5, "wave": "sine"}, {"f0": 3000, "dur": 0.04, "vol": 0.15, "wave": "noise"}])
	register_sfx("hit", [{"f0": 2500, "f1": 600, "dur": 0.08, "vol": 0.35, "wave": "noise"}, {"f0": 180, "f1": 70, "dur": 0.1, "vol": 0.35, "wave": "square"}])
	register_sfx("explode", [{"f0": 1800, "f1": 120, "dur": 0.45, "vol": 0.55, "wave": "noise"}])
	register_sfx("powerup", [{"f0": 523, "dur": 0.06, "vol": 0.3}, {"f0": 659, "dur": 0.06, "vol": 0.3}, {"f0": 784, "dur": 0.06, "vol": 0.3}, {"f0": 1046, "dur": 0.16, "vol": 0.3}])
	register_sfx("levelup", [{"f0": 523, "dur": 0.1, "wave": "tri", "vol": 0.5}, {"f0": 784, "dur": 0.1, "wave": "tri", "vol": 0.5}, {"f0": 1046, "dur": 0.1, "wave": "tri", "vol": 0.5}, {"f0": 1568, "dur": 0.3, "wave": "tri", "vol": 0.5}])
	register_sfx("gameover", [{"f0": 392, "dur": 0.16, "vol": 0.3, "duty": 0.3}, {"f0": 330, "dur": 0.16, "vol": 0.3, "duty": 0.3}, {"f0": 262, "dur": 0.16, "vol": 0.3, "duty": 0.3}, {"f0": 196, "f1": 150, "dur": 0.5, "vol": 0.3, "duty": 0.3}])
	register_sfx("eat", [{"f0": 300, "f1": 760, "dur": 0.07, "vol": 0.45, "wave": "tri"}])
	register_sfx("move", [{"f0": 240, "dur": 0.025, "vol": 0.15, "duty": 0.25}])
	register_sfx("rotate", [{"f0": 520, "f1": 660, "dur": 0.04, "vol": 0.2, "duty": 0.25}])
	register_sfx("clear", [{"f0": 400, "f1": 1600, "dur": 0.25, "vol": 0.3, "duty": 0.25}, {"f0": 1600, "dur": 0.1, "vol": 0.2, "wave": "tri"}])
	register_sfx("whoosh", [{"f0": 600, "f1": 3000, "dur": 0.2, "vol": 0.2, "wave": "noise", "attack": 0.08}])
	register_sfx("bounce", [{"f0": 520, "f1": 480, "dur": 0.05, "vol": 0.4, "wave": "sine"}])
	register_sfx("tick", [{"f0": 660, "dur": 0.1, "vol": 0.3, "wave": "square", "duty": 0.25}])
	register_sfx("go", [{"f0": 990, "dur": 0.25, "vol": 0.35, "wave": "square", "duty": 0.25}])
	register_sfx("achievement", [{"f0": 784, "dur": 0.08, "wave": "tri", "vol": 0.5}, {"f0": 988, "dur": 0.08, "wave": "tri", "vol": 0.5}, {"f0": 1175, "dur": 0.08, "wave": "tri", "vol": 0.5}, {"f0": 1568, "dur": 0.35, "wave": "tri", "vol": 0.5}])
	register_sfx("error", [{"f0": 160, "dur": 0.15, "vol": 0.3, "duty": 0.4}])
	register_sfx("buy", [{"f0": 660, "dur": 0.05, "vol": 0.3}, {"f0": 880, "dur": 0.05, "vol": 0.3}, {"f0": 1320, "dur": 0.22, "vol": 0.3, "wave": "tri"}])


# --- Music -----------------------------------------------------------------

## track: {name, bpm, root (midi), lead: Array[int|null], bass: Array[int|null],
##         drums: String ("k" kick, "s" snare, "h" hat, "." rest), lead_wave, bass_wave}
## One array entry = one 16th note. Generation happens on a worker thread.
func play_music(track: Dictionary) -> void:
	var track_name: String = track.get("name", "untitled")
	if track_name == _music_name and _music.playing:
		return
	_music_name = track_name
	if _music_cache.has(track_name):
		_start_music(_music_cache[track_name])
		return
	_pending_music = track_name
	if _tasks.has(track_name):
		return
	# The worker only produces raw PCM; the AudioStreamWAV resource is built on
	# the main thread (building/swapping it off-thread crashed the Android audio thread).
	_tasks[track_name] = WorkerThreadPool.add_task(func():
		var pcm := _render_pcm(track)
		call_deferred("_on_music_ready", track_name, pcm))


func _on_music_ready(track_name: String, pcm: PackedByteArray) -> void:
	if _tasks.has(track_name):
		WorkerThreadPool.wait_for_task_completion(_tasks[track_name])
		_tasks.erase(track_name)
	var stream := _make_loop(pcm)
	_music_cache[track_name] = stream
	if _pending_music == track_name:
		_pending_music = ""
		_start_music(stream)


func _start_music(stream: AudioStreamWAV) -> void:
	_music.stop()
	_music.stream = stream
	_music.volume_db = -4.0
	_music.play()


func stop_music() -> void:
	_music_name = ""
	_pending_music = ""
	_music.stop()


func duck(on: bool) -> void:
	_music.volume_db = -14.0 if on else -4.0


func _render_track(track: Dictionary) -> AudioStreamWAV:
	return _make_loop(_render_pcm(track))


func _make_loop(pcm: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MUSIC_RATE
	w.data = pcm
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = pcm.size() / 2 - PAD_FRAMES
	return w


## Thread-safe: pure computation, returns 16-bit mono PCM.
func _render_pcm(track: Dictionary) -> PackedByteArray:
	var bpm: float = track.get("bpm", 120)
	var step_len := 60.0 / bpm / 4.0
	var lead: Array = track.get("lead", [])
	var bass: Array = track.get("bass", [])
	var drums: String = track.get("drums", "")
	var steps: int = max(lead.size(), max(bass.size(), drums.length()))
	var root: int = track.get("root", 60)
	var spl := int(step_len * MUSIC_RATE)
	var total := spl * steps
	var buf := PackedFloat32Array()
	buf.resize(total)
	var rng := RandomNumberGenerator.new()  # thread-local RNG for drum noise
	_render_voice(buf, lead, root, spl, track.get("lead_wave", "square"), 0.16, 0.9)
	_render_voice(buf, bass, root - 24, spl, track.get("bass_wave", "tri"), 0.28, 1.0)
	for s in drums.length():
		var c := drums[s]
		if c == ".":
			continue
		var start := s * spl
		var n := mini(spl * 2, total - start)
		for j in n:
			var t := float(j) / MUSIC_RATE
			var v := 0.0
			if c == "k":
				v = sin(TAU * (60.0 + 90.0 * exp(-t * 30.0)) * t) * exp(-t * 18.0) * 0.5
			elif c == "s":
				v = rng.randf_range(-1.0, 1.0) * exp(-t * 22.0) * 0.22
			elif c == "h":
				v = rng.randf_range(-1.0, 1.0) * exp(-t * 70.0) * 0.08
			buf[start + j] += v
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in total:
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 30000.0))
	# Tail = copy of the loop start, so read-ahead past loop_end stays seamless and in bounds.
	var tail := bytes.slice(0, PAD_FRAMES * 2)
	bytes.append_array(tail)
	return bytes


func _render_voice(buf: PackedFloat32Array, notes: Array, root: int, spl: int, wave: String, vol: float, gate: float) -> void:
	var s := 0
	while s < notes.size():
		var note = notes[s]
		if note == null:
			s += 1
			continue
		# Consecutive "-1" entries sustain the previous note.
		var length := 1
		while s + length < notes.size() and notes[s + length] is int and notes[s + length] == -1:
			length += 1
		var freq := 440.0 * pow(2.0, (root + int(note) - 69) / 12.0)
		var n := int(spl * length * gate)
		var start := s * spl
		var phase := 0.0
		for j in mini(n, buf.size() - start):
			phase = fmod(phase + freq / MUSIC_RATE, 1.0)
			var v := 0.0
			match wave:
				"square": v = 1.0 if phase < 0.5 else -1.0
				"pulse": v = 1.0 if phase < 0.25 else -1.0
				"tri": v = 4.0 * absf(phase - 0.5) - 1.0
				"saw": v = 2.0 * phase - 1.0
				_: v = sin(phase * TAU)
			var env := minf(1.0, j / 80.0) * (1.0 - 0.6 * float(j) / n)
			buf[start + j] += v * env * vol
		s += length


## The studio's original menu theme.
const MENU_THEME := {
	"name": "studio_menu", "bpm": 112, "root": 60, "lead_wave": "pulse", "bass_wave": "tri",
	"lead": [7, null, 10, null, 12, -1, 10, null, 7, null, 5, null, 3, -1, -1, null,
			5, null, 7, null, 10, -1, 7, null, 5, null, 3, null, 0, -1, -1, null,
			7, null, 10, null, 12, -1, 15, null, 14, null, 12, null, 10, -1, -1, null,
			12, null, 10, null, 7, -1, 5, null, 3, null, 5, null, 7, -1, -1, -1],
	"bass": [0, null, 0, null, 7, null, 0, null, 8, null, 8, null, 3, null, 8, null,
			5, null, 5, null, 12, null, 5, null, 7, null, 7, null, 2, null, 7, null,
			0, null, 0, null, 7, null, 0, null, 8, null, 8, null, 3, null, 8, null,
			5, null, 5, null, 7, null, 7, null, 0, null, 7, null, 0, null, -1, null],
	"drums": "k.h.s.h.k.k.s.h.k.h.s.h.k.h.s.hhk.h.s.h.k.k.s.h.k.h.s.h.k.h.shss",
}
