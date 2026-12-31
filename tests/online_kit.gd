class_name OnlineKit
extends RefCounted
## Helpers for the online suites (tests/extra/online_*.gd): a simulated
## network between a host and guests in one process (latency, jitter, lost and
## reordered snapshots), fake rooms, and screen checks at 360 px and tablets.


## Plays a real-time match host -> guests through a fake wire until the sim
## ends (or max_frames). Every player but the host is a bot whose input goes
## up through its own input slot with a growing sequence number (some sent
## twice / out of order to exercise the gate). Returns {host, guests, bytes,
## snaps, frames, max_len}.
static func wire_match(make_sim: Callable, roster: Array, seed_: int, opt := 0, max_frames := 20000, latency := 6, jitter := 4, drop_every := 0) -> Dictionary:
	var hs = make_sim.call()
	hs.setup(seed_, roster, opt)
	var host := RaRealtime.new(hs, true, str(roster[0]["uid"]))
	var guests: Array = []
	for k in range(1, roster.size()):
		var gs = make_sim.call()
		gs.setup(seed_, roster, opt)
		guests.append(RaRealtime.new(gs, false, str(roster[k]["uid"])))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 99
	var wire: Array = []     # [due frame, tick, text]
	var bytes := 0
	var max_len := 0
	var q := {}
	var remote := {}
	var frame := 0
	var sent := 0
	while frame < max_frames:
		frame += 1
		# guests' inputs (bots), sometimes resent with an old number
		for k in range(1, roster.size()):
			var uid := str(roster[k]["uid"])
			q[uid] = int(q.get(uid, 0)) + 1
			if frame % 17 == 0 and remote.has(uid):
				remote[uid] = {"q": int(remote[uid]["q"]) - 1, "i": "stale"}
			else:
				remote[uid] = {"q": q[uid], "i": hs.bot_input(uid)}
		var out: Array = host.host_update(1.0 / 60.0, hs.bot_input(str(roster[0]["uid"])), remote)
		for s in out:
			sent += 1
			bytes += str(s[1]).length()
			max_len = maxi(max_len, str(s[1]).length())
			if drop_every > 0 and sent % drop_every == 0 and not hs.over:
				continue
			wire.append([frame + latency + rng.randi_range(0, jitter), int(s[0]), str(s[1])])
		wire.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		while not wire.is_empty() and int(wire[0][0]) <= frame:
			var m: Array = wire.pop_front()
			for g in guests:
				g.guest_receive(int(m[1]), str(m[2]))
		for g in guests:
			g.guest_update(1.0 / 60.0)
		if hs.over and wire.is_empty():
			break
	for g in guests:
		for k in 120:
			g.guest_update(1.0 / 60.0)
	return {"host": host, "guests": guests, "bytes": bytes, "snaps": sent, "frames": frame, "max_len": max_len}


static func roster(n: int, teams := false) -> Array:
	var out: Array = []
	for i in n:
		out.append({"uid": "p%d" % i, "slot": i, "team": i % 2 if teams else i, "nick": "P%d" % i, "nk": {"a": i, "b": i}})
	return out


## A room as Firebase would hold it, for screen and logic tests.
static func fake_room(game: String, n: int, max_n: int, phase := "lobby", opt := 0) -> Dictionary:
	var slots := {}
	var players := {}
	for i in n:
		var uid := "p%d" % i
		slots[str(i)] = uid
		players[uid] = {"slot": i, "nk": {"a": i * 3, "b": i * 5}, "seen": Time.get_unix_time_from_system() * 1000.0}
	return {"meta": {"game": game, "host": "p0", "max": max_n, "seed": 4242, "opt": opt, "pub": true,
			"created": 0, "expires": Time.get_unix_time_from_system() * 1000.0 + 3600000.0},
			"slots": slots, "players": players, "state": {"phase": phase}}


## No visible Label wider than its parent card / the screen (360 px phone).
static func check_fit(t, root: Node, where: String) -> void:
	var vp: Vector2 = t.get_viewport().get_visible_rect().size
	var bad: Array = []
	for l in root.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text == "":
			continue
		var r: Rect2 = l.get_global_rect()
		if r.end.x > vp.x + 2.0 or r.position.x < -2.0:
			bad.append("%s '%s' %d..%d" % [l.name, l.text.left(20), int(r.position.x), int(r.end.x)])
	t.check(bad.is_empty(), "%s: every label fits the %d px wide screen %s" % [where, int(vp.x), "" if bad.is_empty() else str(bad.slice(0, 3))])


## Every online suite starts offline with a fresh online save of its own.
static func begin() -> void:
	Online.set_offline(true)
	Online.state_path = "user://test_ra_online.json"
	DirAccess.remove_absolute(Online.state_path)
	Online.load_state()


static func finish() -> void:
	DirAccess.remove_absolute(Online.state_path)
	Online.load_state()


## Screenshot for the online suites (only with -- --screens): forces a drawn
## frame first, so a window the OS isn't drawing (occluded, just resized)
## still gives a real picture. Saved to tests/screenshots/ like t.shot().
static func shot(t, img_name: String) -> void:
	if not t._screens:
		return
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	RenderingServer.force_draw(true, 0.0)
	var img: Image = t.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/screenshots"))
	var gi := ProjectSettings.globalize_path("res://tests/screenshots/.gdignore")
	if not FileAccess.file_exists(gi):
		FileAccess.open(gi, FileAccess.WRITE).close()
	img.save_png(ProjectSettings.globalize_path("res://tests/screenshots/%s.png" % img_name))
