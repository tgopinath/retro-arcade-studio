extends Node
## End-to-end online match: run TWO of these (host and guest, separate Godot
## processes) against the Firebase emulators (Auth + Realtime Database with
## firebase/ra.rules.jsonc on the stand-in shared rules). They sign in as
## anonymous guests; the host makes a public room, the guest finds it in the
## quick-match list and joins it by code, the host starts, and both play the
## game's real online match screen (inputs pressed like a finger would) to the
## end. Each writes what it saw to dir/<role>.json; tests/e2e/run_online_e2e.sh
## compares them.  Args: role=host|guest game=<game id> dir=<tmp> scenario=full|host_leaves

var role := "host"
var game := "snake_evolution"
var dir := "/tmp"
var scenario := "full"
var passed := 0
var failed := 0
var rng := RandomNumberGenerator.new()


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("PASS  %s: %s" % [role, what])
	else:
		failed += 1
		print("FAIL  %s: %s" % [role, what])


func secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _ready() -> void:
	get_tree().current_scene = null
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			match kv[0]:
				"role": role = kv[1]
				"game": game = kv[1]
				"dir": dir = kv[1]
				"scenario": scenario = kv[1]
	rng.seed = 5 if role == "host" else 6
	get_tree().create_timer(240.0, true, false, true).timeout.connect(func() -> void:
		print("FAIL  %s: timed out" % role)
		get_tree().quit(3))
	BaseGame.pause_on_focus_loss = false
	SaveManager.use_path("user://e2e_%s_save.json" % role)
	SaveManager.reset_all()
	Online.auth.forget()
	DirAccess.remove_absolute(Online.state_path)
	Online.load_state()
	ok(Online.is_emulator(), "talking to the emulator, not the live database")
	if scenario == "crew":
		_finish(await _crew())
		return
	var code := await _enter_room()
	if code == "":
		_finish({})
		return
	var out := await _play(code)
	_finish(out)


func _enter_room() -> String:
	var code_file := dir.path_join("code.txt")
	var max_n := 2
	if role == "host":
		var r: Dictionary = await Online.room.create(game, max_n, Online.nick(), true)
		ok(r.has("code"), "room created %s" % str(r))
		if not r.has("code"):
			return ""
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(str(r["code"]))
		f.close()
		var t0 := Time.get_ticks_msec()
		while (Online.room.room == null or RaRoom.present(Online.room.room).size() < 2) and Time.get_ticks_msec() - t0 < 60000:
			await secs(0.2)
		ok(RaRoom.can_start(Online.room.room, Online.room.me()), "the guest is in; the host can start")
		Online.room.emote(2)
		await secs(0.5)
		ok(await Online.room.start(), "started the match")
		return str(r["code"])
	while not FileAccess.file_exists(code_file):
		await secs(0.2)
	var code := FileAccess.get_file_as_string(code_file).strip_edges()
	var listed: Array = await Online.room.list_open(game)
	ok(listed.any(func(e: Dictionary) -> bool: return e["code"] == code), "the host's room is in the quick-match list")
	var bad: Dictionary = await Online.room.join("ZZZZZZ", Online.nick(), game)
	ok(bad.has("error"), "a wrong code is refused (%s)" % str(bad.get("error", "")))
	var j: Dictionary = await Online.room.join(code, Online.nick(), game)
	ok(j.get("code", "") == code, "joined room %s by its code" % code)
	return code


func _play(code: String) -> Dictionary:
	while Online.room.room == null or RaRoom.phase(Online.room.room) != "play":
		await secs(0.1)
	var screen := str(RaRoom.cfg(game)["screen"])
	var params := {"game_id": game, "code": code}
	if game == "snake_evolution":
		params["round_ticks"] = 160      # 20 s
	elif game == "tank_battle":
		params["round_ticks"] = 400      # 20 s
	elif game == "bomb_maze":
		params["round_ticks"] = 400
	elif game == "brick_breaker":
		params["limit_s"] = 25.0
	Router.goto(screen, params)
	var t0 := Time.get_ticks_msec()
	while Router.current_path != screen and Time.get_ticks_msec() - t0 < 5000:
		await get_tree().process_frame
	await secs(0.3)
	var scr = get_tree().current_scene
	ok(scr is RaMatchScreen, "on the %s online match screen" % game)
	var emotes := [0]
	Online.room.emoted.connect(func(_u: String, _e: int) -> void: emotes[0] += 1)
	var t_end := Time.get_ticks_msec() + 120000
	var left_at := 6000 if scenario == "host_leaves" else -1
	var started := Time.get_ticks_msec()
	while not scr.ended and Time.get_ticks_msec() < t_end:
		await secs(0.25 + rng.randf() * 0.3)
		_press(scr)
		if role == "host" and not scr.has_meta("emoted") and Time.get_ticks_msec() - started > 2500:
			scr.set_meta("emoted", true)
			scr._emote(2)
		if left_at > 0 and role == "host" and Time.get_ticks_msec() - started > left_at:
			ok(true, "the host leaves mid-match")
			Online.room.leave()
			await secs(1.0)
			return {"left": true}
	ok(scr.ended, "the match ended (%s)" % str(scr.result.get("reason", "")))
	var out := {"role": role, "game": game, "code": code, "result": scr.result, "mode": Online.room.db.mode(),
			"bytes_in": Online.room.db.bytes_in, "bytes_out": Online.room.db.bytes_out, "emotes": emotes[0],
			"secs": (Time.get_ticks_msec() - started) / 1000.0, "writer_sent": Online.room.writer.sent, "writer_failed": Online.room.writer.failed}
	if scr.kind == "realtime":
		var v: Dictionary = scr.sim.view() if role == "host" else (scr.rt.interp.frames[-1][1] if not scr.rt.interp.frames.is_empty() else {})
		out["final"] = JSON.stringify(_comparable(v))
		out["snaps"] = scr.rt.snaps_out if role == "host" else scr.rt.snaps_in
		out["ticks"] = scr.rt.tick
	else:
		out["progress"] = scr.sim.progress()
	if role == "guest":
		ok(emotes[0] >= 1 or scenario == "host_leaves", "saw the host's emote")
	ok(Online.friends().size() == 1 or scr.result.get("reason", "") == "host_left", "the other player is now a friend")
	return out


## The parts of a view both phones must agree on at the end.
func _comparable(v: Dictionary) -> Dictionary:
	var c := v.duplicate(true)
	for k in ["next", "f", "left", "t"]:
		c.erase(k)
	return c


func _press(scr) -> void:
	if scr.pad == null:
		return
	if game == "retro_highway" or game == "brick_breaker":
		scr.pad.press_dir([2, 4][rng.randi() % 2])
		await secs(0.1)
		scr.pad.release_dir()
		return
	var d := rng.randi_range(1, 4)
	scr.pad.press_dir(d)
	if game != "snake_evolution" and rng.randf() < 0.4:
		scr.pad._act()
	if game == "snake_evolution":
		scr.pad.release_dir()


## Crews against the real rules: the host starts one, the guest joins by its
## code, both add points (sent in rule-sized steps), and both read the same
## weekly total and board; the guest leaves again.
func _crew() -> Dictionary:
	var id_file := dir.path_join("crew.txt")
	# block teams take 400 lines a step, bomb clans 5 points a step
	var amounts: Array = [450, 30] if game == "block_master" else [8, 4]
	var mine: int = amounts[0] if role == "host" else amounts[1]
	var expect: int = amounts[0] + amounts[1]
	if role == "host":
		var r: Dictionary = await Online.crew_create(game)
		ok(r.has("id"), "%s created %s" % [game, str(r)])
		var f := FileAccess.open(id_file, FileAccess.WRITE)
		f.store_string(str(r.get("id", "")))
		f.close()
	else:
		while not FileAccess.file_exists(id_file):
			await secs(0.2)
		var id := FileAccess.get_file_as_string(id_file).strip_edges()
		var bad: Dictionary = await Online.crew_join(game, "ZZZZZZ")
		ok(bad.has("error"), "a wrong crew code is refused (%s)" % str(bad.get("error", "")))
		var j: Dictionary = await Online.crew_join(game, id)
		ok(j.get("id", "") == id, "joined crew %s by its code" % id)
	Online.crew_add(game, mine)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		await secs(1.0)
		await Online.crew_flush(game)
		var q: Dictionary = Online.state["crew_q"].get(game, {})
		if int(q.get("sent", 0)) >= mine:
			break
	ok(int(Online.state["crew_q"][game]["sent"]) == mine, "my %d points reached the crew (in steps the rules allow)" % mine)
	await secs(8.0)
	var week: Dictionary = await Online.crew_week(game)
	var board := Online.crew_board(week)
	var total := int(board[0]["total"]) if not board.is_empty() else -1
	ok(total == expect, "both see the crew's weekly total %d + %d = %d" % [amounts[0], amounts[1], total])
	var c: Dictionary = await Online.crew_load(game, Online.crew_id(game))
	ok((c.get("members", {}) as Dictionary).size() == 2, "2 members, generated name %s" % str(c.get("name", "")))
	ok(await Online.crew_emote(game, 1), "a cheer (fixed face) goes through")
	if role == "guest":
		await secs(4.0) # let the host count us first
		await Online.crew_leave(game)
		var c2: Dictionary = await Online.crew_load(game, str(c.get("id", "")))
		ok(not (c2.get("members", {}) as Dictionary).has(Online.auth.uid()) and Online.crew_id(game) == "", "left the crew: seat and entry gone")
	else:
		await secs(4.0)
	return {"role": role, "game": game, "total": total, "expect": expect, "result": {}}


func _finish(out: Dictionary) -> void:
	out["passed"] = passed
	out["failed"] = failed
	var f := FileAccess.open(dir.path_join(role + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("%s: result %s" % [role, JSON.stringify(out)])
	Online.room.leave()
	await secs(0.5)
	get_tree().quit(failed)
