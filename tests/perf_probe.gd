extends Node
## Performance probe: plays every game with random taps and swipes and records
## frame time, CPU time, draw calls, memory and leaks.
##
##   godot --path . res://tests/perf_probe.tscn -- --secs=20 [--only=tank_battle] [--uncapped]
##
## --uncapped turns off vsync and the FPS cap, so frame time shows real cost
## (headroom) instead of being pinned to the display rate.
## Results are printed as a table and saved to user://perf_report.json.

const GAMES := [
	["snake_evolution", "endless"], ["block_master", "classic"], ["brick_breaker", "endless"],
	["retro_highway", "endless"], ["balloon_pop", "endless"], ["maze_runner", "time"],
	["tank_battle", "survival"], ["circus_jump", "time"], ["bomb_maze", "endless"],
	["gold_escape", "time"],
]

var secs := 20.0
var results: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	get_tree().current_scene = null
	process_mode = Node.PROCESS_MODE_ALWAYS
	BaseGame.pause_on_focus_loss = false
	SaveManager.use_path("user://perf_save.json")
	SaveManager.reset_all()
	Settings.set_value("vibration", false)
	Monetization._m["owned"]["remove_ads"] = true   # no interstitials during the probe
	_rng.seed = 1234
	var only := ""
	for a in _args():
		if a.begins_with("--secs="):
			secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a == "--uncapped":
			Engine.max_fps = 0
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(1.0)
	if "--layouts" in _args():
		await _layouts(only)
		get_tree().quit()
		return
	var base_mem := OS.get_static_memory_usage()
	for g in GAMES:
		if only == "" or only == g[0]:
			await _probe(g[0], g[1])
	_report(base_mem)
	get_tree().quit()


func _args() -> PackedStringArray:
	var extra: PackedStringArray = Engine.get_meta("probe_args", PackedStringArray())
	return OS.get_cmdline_args() + OS.get_cmdline_user_args() + extra


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _probe(id: String, mode: String) -> void:
	SaveManager.section("tutorials")[id] = true
	Router.reset_to(Router.MAIN_MENU)
	await _wait(0.8)
	var objs0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes0 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem0 := OS.get_static_memory_usage()
	var desc: GameDescriptor = Games.get_game(id)
	Router.goto(desc.scene, {"game_id": id, "mode": mode})
	var t0 := Time.get_ticks_msec()
	print("  -> ", id, " modal=", Router.top_modal(), " busy=", Router._busy)
	while not (get_tree().current_scene is BaseGame and not Router._busy):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 5000:
			print("  !! load timeout ", id, " scene=", get_tree().current_scene, " modal=", Router.top_modal())
			return
	var load_ms := Time.get_ticks_msec() - t0
	await _wait(4.0)   # countdown

	var frames: Array[float] = []
	var draws: Array[float] = []
	var mem_peak := 0
	var restarts := 0
	var next_input := 0.0
	var elapsed := 0.0
	var input_lag: Array[float] = []
	while elapsed < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		elapsed += dt
		frames.append(dt * 1000.0)
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		mem_peak = maxi(mem_peak, OS.get_static_memory_usage())
		var game := get_tree().current_scene as BaseGame
		var m := Router.top_modal()
		if m is GameOverModal:
			var again := m.find_child("PlayAgain", true, false)
			if again:
				again.pressed.emit()
				restarts += 1
				await _wait(4.5)
			continue
		if game == null or game.state != BaseGame.State.PLAYING:
			continue
		next_input -= dt
		if next_input <= 0.0:
			next_input = _rng.randf_range(0.08, 0.3)
			var t := Time.get_ticks_usec()
			_random_input(game.get_viewport_rect().size)
			input_lag.append((Time.get_ticks_usec() - t) / 1000.0)

	var game_nodes := get_tree().current_scene.find_children("*", "", true, false).size() if get_tree().current_scene else 0
	# Leave and let everything free.
	if get_tree().current_scene is BaseGame:
		(get_tree().current_scene as BaseGame).pause_game()
	Router.reset_to(Router.MAIN_MENU)
	await _wait(1.5)
	var objs1 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes1 := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var sorted := frames.duplicate()
	sorted.sort()
	var r := {
		"game": id, "mode": mode, "frames": frames.size(), "load_ms": load_ms,
		"fps": frames.size() / maxf(elapsed, 0.001),
		"frame_avg": _avg(frames), "frame_p99": sorted[int(sorted.size() * 0.99)] if sorted.size() > 0 else 0.0,
		"frame_max": sorted.back() if sorted.size() > 0 else 0.0,
		"draw_avg": _avg(draws), "draw_max": draws.max() if draws.size() > 0 else 0.0,
		"mem_mb": mem0 / 1048576.0, "mem_peak_mb": mem_peak / 1048576.0,
		"nodes_playing": game_nodes, "nodes_leaked": nodes1 - nodes0,
		"objects_leaked": objs1 - objs0, "orphans": orphans, "restarts": restarts,
		"input_ms": _avg(input_lag),
	}
	results.append(r)
	print("%-16s fps %6.1f  avg %5.2fms  p99 %5.2fms  max %6.1fms  draws %4.0f/%4.0f  mem %5.1f->%5.1fMB  nodes %d  leak n%+d o%+d orph %d  load %dms  runs %d" % [
		id, r.fps, r.frame_avg, r.frame_p99, r.frame_max, r.draw_avg, r.draw_max,
		r.mem_mb, r.mem_peak_mb, r.nodes_playing, r.nodes_leaked, r.objects_leaked, r.orphans, load_ms, restarts])


func _random_input(size: Vector2) -> void:
	var a := Vector2(_rng.randf_range(0.1, 0.9) * size.x, _rng.randf_range(0.3, 0.9) * size.y)
	var vp := get_viewport()
	var t := InputEventScreenTouch.new()
	t.position = a
	t.pressed = true
	vp.push_input(t, true)
	if _rng.randf() < 0.5:
		var dir: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][_rng.randi() % 4]
		for i in 4:
			var d := InputEventScreenDrag.new()
			d.position = a + dir * 30.0 * (i + 1)
			d.relative = dir * 30.0
			d.velocity = dir * 1200.0
			vp.push_input(d, true)
		a += dir * 120.0
	var u := InputEventScreenTouch.new()
	u.position = a
	u.pressed = false
	vp.push_input(u, true)


func _avg(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()


func _report(base_mem: int) -> void:
	var f := FileAccess.open("user://perf_report.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"device": OS.get_model_name(), "screen": DisplayServer.screen_get_size(),
		"window": get_window().size, "base_mem_mb": base_mem / 1048576.0, "results": results}, "  "))
	f.close()
	print("PERF_REPORT ", ProjectSettings.globalize_path("user://perf_report.json"))


# --- layout matrix -----------------------------------------------------------

## Window sizes (portrait): tall 20:9 phone, 16:9 phone, 4:3 tablet, and a
## near-square foldable inner screen. Each game is screenshotted at each size
## into one contact sheet per size, and HUD/board bounds are checked.
const LAYOUTS := [Vector2i(360, 800), Vector2i(405, 720), Vector2i(480, 640), Vector2i(560, 620)]
var layout_issues: Array = []


func _layouts(only: String) -> void:
	var dir := ProjectSettings.globalize_path("res://tests/screenshots/layouts")
	DirAccess.make_dir_recursive_absolute(dir)
	for sz in LAYOUTS:
		get_window().size = sz
		await _wait(0.4)
		var thumbs: Array[Image] = []
		for g in GAMES:
			if only != "" and only != g[0]:
				continue
			SaveManager.section("tutorials")[g[0]] = true
			var desc: GameDescriptor = Games.get_game(g[0])
			Router.reset_to(desc.scene, {"game_id": g[0], "mode": g[1]})
			await _wait(4.2)
			var game := get_tree().current_scene as BaseGame
			if game == null:
				layout_issues.append("%s %s: did not load" % [g[0], sz])
				continue
			for i in 12:
				if not is_instance_valid(game) or game.state != BaseGame.State.PLAYING:
					break
				_random_input(game.get_viewport_rect().size)
				await _wait(0.05)
			await _wait(0.4)
			game = get_tree().current_scene as BaseGame
			if game == null:
				continue
			_check_layout(game, g[0], sz)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(int(img.get_width() * 300.0 / img.get_height()), 300, Image.INTERPOLATE_BILINEAR)
			thumbs.append(img)
		if thumbs.is_empty():
			continue
		var w := 0
		for t in thumbs:
			w += t.get_width() + 6
		var sheet := Image.create(w, 300, false, thumbs[0].get_format())
		sheet.fill(Color(0.1, 0.1, 0.1))
		var x := 0
		for t in thumbs:
			sheet.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(x, 0))
			x += t.get_width() + 6
		sheet.save_png("%s/layout_%dx%d.png" % [dir, sz.x, sz.y])
	Router.reset_to(Router.MAIN_MENU)
	print("LAYOUT ISSUES: ", layout_issues.size())
	for l in layout_issues:
		print("  ", l)


func _check_layout(game: BaseGame, id: String, sz: Vector2i) -> void:
	var vp := game.get_viewport_rect()
	var bar_bottom := 0.0
	for c in game.hud.root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or ctl.size == Vector2.ZERO:
			continue
		var r := ctl.get_global_rect()
		if ctl is BaseButton or ctl is Label:
			if not vp.grow(1.0).encloses(r):
				layout_issues.append("%s %s: %s '%s' outside viewport %s" % [id, sz, ctl.get_class(), ctl.name, r])
	if game.hud.top_bar:
		bar_bottom = game.hud.top_bar.get_global_rect().end.y
	var board := Rect2()
	if "field" in game and game.get("field") is Rect2:
		board = game.get("field")
	elif "origin" in game and "cell" in game:
		var dims := Vector2i.ZERO
		if "grid" in game and game.get("grid") is Array and not (game.get("grid") as Array).is_empty():
			var gr: Array = game.get("grid")
			dims = Vector2i((gr[0] as PackedInt32Array).size() if gr[0] is PackedInt32Array else (gr[0] as Array).size(), gr.size())
		elif "rows" in game:
			dims = Vector2i(game.get_script().get_script_constant_map().get("COLS", 0), int(game.get("rows")))
		else:
			var k: Dictionary = game.get_script().get_script_constant_map()
			dims = Vector2i(int(k.get("W", 0)), int(k.get("H", 0)))
		if dims.x > 0:
			board = Rect2(game.get("origin"), Vector2(dims) * float(game.get("cell")))
	if board.size != Vector2.ZERO:
		if not vp.grow(1.0).encloses(board):
			layout_issues.append("%s %s: board %s outside viewport %s" % [id, sz, board, vp.size])
		if board.position.y < bar_bottom - 2.0:
			layout_issues.append("%s %s: board top %.0f under HUD bar (%.0f)" % [id, sz, board.position.y, bar_bottom])
		if board.size.x < vp.size.x * 0.6:
			layout_issues.append("%s %s: board only %.0f%% of width" % [id, sz, board.size.x / vp.size.x * 100.0])
