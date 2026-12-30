extends Node
## Automated test suite for the shared framework.
##
## Run headless (logic + UI flow):
##   godot --headless --path . res://tests/test_runner.tscn
## Run windowed to also save screenshots to tests/screenshots/:
##   godot --path . res://tests/test_runner.tscn -- --screens
##
## Exit code = number of failed checks (0 = all passed).

const SANDBOX := "sandbox"
var TEST_SAVE := "user://test_save.json"

var passed := 0
var failed := 0
var _screens := false
var _section := ""


func _ready() -> void:
	# Detach from current_scene so Router screen swaps don't free the runner.
	get_tree().current_scene = null
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screens = "--screens" in OS.get_cmdline_user_args()
	get_tree().create_timer(2700.0, true, false, true).timeout.connect(func():
		print("TIMEOUT: suite hung in section ", _section)
		get_tree().quit(99))
	BaseGame.pause_on_focus_loss = false   # windowed runs may lose focus
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):     # parallel runs need separate save files
			TEST_SAVE = "user://test_save_%s.json" % arg.trim_prefix("--save=")
	SaveManager.use_path(TEST_SAVE)
	SaveManager.reset_all()
	Settings.set_value("vibration", false)
	Settings.set_value("language", "en")   # suites read English text; tests/extra/highway_languages.gd switches it
	await _run()
	print("\n==== %d passed, %d failed ====" % [passed, failed])
	SaveManager.flush()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	get_tree().quit(failed)


func _run() -> void:
	# Optional: -- --only=maze  runs the unit tests plus one game's suite.
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	_test_scripts_load()
	_test_save_manager()
	_test_scores()
	_test_economy()
	_test_achievements()
	_test_daily()
	_test_progression()
	_test_monetization_rules()
	_test_audio()
	if only == "":
		await _test_screens()
		await _test_gameplay()
		await _test_levels_and_daily_flow()
		await _test_drag_scroll()
	var games := {"snake": _test_snake, "blocks": _test_blocks, "bricks": _test_bricks, "highway": _test_highway,
		"balloon": _test_balloon, "maze": _test_maze, "tank": _test_tank, "circus": _test_circus, "bomb": _test_bomb, "gold": _test_gold}
	for key in games:
		if only == "" or only == key:
			await games[key].call()
	# Extra suites: tests/extra/<key>_*.gd, each with func run(t) -> void
	# (t is this runner: t.check, t.section, t.until, t.wait, t.start_game...).
	# --only=<key> runs the ones whose file name starts with that key.
	for f in _extra_suites():
		var key: String = f.get_file().get_basename().get_slice("_", 0)
		if only == "" or only == key:
			var scr = load(f)
			if scr == null or not scr.can_instantiate():
				section("Extra suite " + f.get_file())
				check(false, "%s loads (parse error?)" % f.get_file())
				continue
			var suite = scr.new()
			await suite.run(self)
	if _screens and only == "":
		await _test_aspect_ratios()


# --- helpers ---------------------------------------------------------------

func _extra_suites() -> Array:
	var out: Array = []
	var d := DirAccess.open("res://tests/extra")
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append("res://tests/extra/" + f)
	out.sort()
	return out


func section(n: String) -> void:
	_section = n
	print("\n[%s]" % n)


func check(cond: bool, what: String) -> void:
	if cond:
		passed += 1
		print("  ok   ", what)
	else:
		failed += 1
		print("  FAIL ", what)
		push_error("TEST FAIL [%s] %s" % [_section, what])


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func until(cond: Callable, timeout := 5.0) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()


func goto_and_wait(path: String, params := {}) -> Node:
	Router.goto(path, params)
	await until(func(): return Router.current_path == path and not Router._busy, 3.0)
	await wait(0.35)
	return get_tree().current_scene


func scene() -> Node:
	return get_tree().current_scene


func find(root: Node, node_name: String) -> Node:
	if root == null:
		return null
	return root.find_child(node_name, true, false)


func buttons(root: Node) -> Array:
	var out: Array = []
	if root == null:
		return out
	for n in root.find_children("*", "BaseButton", true, false):
		if n.is_visible_in_tree():
			out.append(n)
	return out


## Every visible button must do something beyond the shared click feedback.
func check_buttons_wired(root: Node, where: String) -> void:
	var bad: Array = []
	for b in buttons(root):
		var n: int = b.pressed.get_connections().size()
		if b.toggle_mode:
			n = maxi(n, b.toggled.get_connections().size())
		if n < 2:
			bad.append(str(b.name))
	check(bad.is_empty(), "%s: all %d buttons wired %s" % [where, buttons(root).size(), "" if bad.is_empty() else str(bad)])
	# Touch targets: every visible button at least 60x60 px at the 720 base (~33dp+, ours aim for 48dp+).
	var small: Array = []
	for b in buttons(root):
		var sz: Vector2 = b.get_global_rect().size
		if sz.x > 0.0 and (sz.x < 60.0 or sz.y < 60.0):
			small.append("%s %dx%d" % [b.name, int(sz.x), int(sz.y)])
	check(small.is_empty(), "%s: touch targets >= 60px %s" % [where, "" if small.is_empty() else str(small)])


func press(b: Node) -> void:
	if b == null:
		check(false, "button exists")
		return
	b.pressed.emit()


func modal_button(label_text: String) -> Button:
	var m := Router.top_modal()
	if m == null:
		return null
	for b in buttons(m):
		for l in b.find_children("*", "Label", true, false):
			if l.text == label_text:
				return b
	return null


func shot(img_name: String) -> void:
	if not _screens:
		return
	# Wait for a drawn frame, but never hang if the OS stops drawing an occluded window.
	var drawn := [false]
	RenderingServer.frame_post_draw.connect(func(): drawn[0] = true, CONNECT_ONE_SHOT)
	var t := 0.0
	while not drawn[0] and t < 2.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/screenshots"))
	var gi := ProjectSettings.globalize_path("res://tests/screenshots/.gdignore")
	if not FileAccess.file_exists(gi):
		FileAccess.open(gi, FileAccess.WRITE).close()   # keep Godot from importing screenshots
	img.save_png(ProjectSettings.globalize_path("res://tests/screenshots/%s.png" % img_name))


func touch(pos: Vector2, pressed := true) -> void:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	get_viewport().push_input(e, true)


# --- unit tests --------------------------------------------------------------

func _test_scripts_load() -> void:
	section("All scripts compile")
	var files: Array = []
	_collect("res://framework", files)
	_collect("res://games", files)
	for f in files:
		var s = load(f)
		check(s != null and s.can_instantiate(), "compiles " + f.trim_prefix("res://"))


func _collect(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		_collect(dir + "/" + sub, out)


func _test_save_manager() -> void:
	section("SaveManager")
	SaveManager.section("probe")["x"] = 41
	SaveManager.mark_dirty()
	SaveManager.flush()
	SaveManager.data = {}
	SaveManager.load_data()
	check(SaveManager.as_int(SaveManager.section("probe").get("x")) == 41, "round-trips data through disk")
	var merged := SaveManager.import_blob(JSON.stringify({"probe": {"x": 99, "y": 1}}))
	check(merged and SaveManager.as_int(SaveManager.section("probe").x) == 99 and SaveManager.section("probe").has("y"), "cloud-merge keeps max values and unions keys")
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	SaveManager.load_data()
	check(SaveManager.data.is_empty(), "corrupt save falls back to fresh data")
	check(FileAccess.file_exists(TEST_SAVE + ".corrupt"), "corrupt save is backed up")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE + ".corrupt"))
	SaveManager.reset_all()


func _test_scores() -> void:
	section("Scores")
	var r := Scores.submit("t", "m", 50)
	check(r.is_best and r.rank == 1, "first score is best, rank 1")
	Scores.submit("t", "m", 80)
	Scores.submit("t", "m", 10)
	check(Scores.best("t", "m") == 80, "best tracks highest")
	check(Scores.top("t", "m").size() == 3 and SaveManager.as_int(Scores.top("t", "m")[0].s) == 80, "table sorted descending")
	for i in 15:
		Scores.submit("t", "m", i)
	check(Scores.top("t", "m").size() == Scores.TABLE_SIZE, "table capped at 10")
	check(Scores.plays("t") == 18, "play count")


func _test_economy() -> void:
	section("Economy")
	var start := Economy.coins
	Economy.add_coins(100)
	check(Economy.coins == start + 100, "add coins")
	check(not Economy.spend(1_000_000), "cannot overspend")
	check(Economy.buy("t", "hat", 60) and Economy.owns("t", "hat"), "buy item")
	check(Economy.coins == start + 40, "price deducted")
	check(Economy.buy("t", "hat", 60) and Economy.coins == start + 40, "re-buying owned item is free")
	Economy.equip("t", "head", "hat")
	check(Economy.equipped("t", "head") == "hat", "equip")
	check(Economy.daily_bonus_available() and Economy.claim_daily_bonus() == Economy.DAILY_BONUS, "daily bonus once")
	check(Economy.claim_daily_bonus() == 0, "daily bonus not twice")
	check(Games.get_game(SANDBOX) != null and Economy.owns(SANDBOX, "classic"), "free skins granted at startup")


func _test_achievements() -> void:
	section("Achievements")
	var c := Economy.coins
	Achievements.add_stat(SANDBOX, "pops", 99)
	check(not Achievements.is_unlocked(SANDBOX, "pops_100"), "not unlocked below goal")
	Achievements.add_stat(SANDBOX, "pops", 1)
	check(Achievements.is_unlocked(SANDBOX, "pops_100"), "auto-unlocks at goal")
	check(Economy.coins == c + 25, "pays achievement coins")
	check(not Achievements.unlock(SANDBOX, "pops_100"), "unlock is idempotent")


func _test_daily() -> void:
	section("Daily challenge")
	Daily.date_override = "2026-03-01"
	var ch := Daily.challenge(SANDBOX)
	check(ch.seed == Daily.seed_for(SANDBOX), "seed deterministic for the day")
	Daily.date_override = "2026-03-02"
	check(Daily.challenge(SANDBOX).seed != ch.seed, "seed changes next day")
	Daily.date_override = "2026-03-01"
	check(Daily.report(SANDBOX, ch.target - 1) == 0, "below target pays nothing")
	check(Daily.report(SANDBOX, ch.target) == ch.reward, "target met pays reward")
	check(Daily.report(SANDBOX, ch.target + 500) == 0, "pays once per day")
	check(Daily.streak == 1, "streak starts at 1")
	Daily.date_override = "2026-03-02"
	Daily.report(SANDBOX, 99999)
	check(Daily.streak == 2, "consecutive day extends streak")
	Daily.date_override = "2026-03-05"
	Daily.report(SANDBOX, 99999)
	check(Daily.streak == 1, "gap resets streak")
	Daily.date_override = ""


func _test_progression() -> void:
	section("Level progression")
	check(Progression.unlocked("t") == 1, "level 1 open by default")
	Progression.complete("t", 1, 2, 5)
	check(Progression.is_unlocked("t", 2) and not Progression.is_unlocked("t", 3), "completing unlocks next only")
	Progression.complete("t", 1, 1, 5)
	check(Progression.stars("t", 1) == 2, "keeps best stars")
	Progression.complete("t", 5, 3, 5)
	check(Progression.unlocked("t") <= 5, "never unlocks past last level")


func _test_drag_scroll() -> void:
	section("Touch drag scrolling")
	var st := await goto_and_wait("res://framework/ui/screens/settings_screen.gd")
	await wait(0.6)
	var sc: ScrollContainer = st.find_children("*", "ScrollContainer", true, false)[0]
	var r := sc.get_global_rect()
	var p := Vector2(r.get_center().x, r.position.y + r.size.y * 0.75)
	var fired := [0]
	for b: Node in st.find_children("*", "BaseButton", true, false):
		var bb := b as BaseButton
		if bb.get_global_rect().has_point(p):
			bb.pressed.connect(func(): fired[0] += 1)
	var xf := get_viewport().get_screen_transform()
	var before := sc.scroll_vertical
	_touch(xf * p, true)
	await wait(0.05)
	for k in 12:
		_drag(xf * (p - Vector2(0, 30.0 * (k + 1))))
		await wait(0.016)
	_touch(xf * (p - Vector2(0, 360)), false)
	await wait(0.2)
	check(sc.scroll_vertical > before + 150, "a finger drag that starts on a button scrolls the list")
	check(fired[0] == 0, "the button under the finger does not fire")
	# At the end of the list the content can't move, so the finger stays on the
	# same button for the whole drag — it still must not fire.
	await wait(0.6)
	sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
	await wait(0.1)
	var target: BaseButton = null
	for b: Node in st.find_children("*", "BaseButton", true, false):
		if b.name == "ResetTutorials":
			target = b
	var q := target.get_global_rect().get_center()
	var fired2 := [0]
	target.pressed.connect(func(): fired2[0] += 1)
	_touch(xf * q, true)
	await wait(0.05)
	for k in 6:
		_drag(xf * (q - Vector2(0, 6.0 * (k + 1))))
		await wait(0.016)
	_touch(xf * (q - Vector2(0, 36)), false)
	await wait(0.2)
	check(fired2[0] == 0, "dragging on a button at the end of the list doesn't press it")
	_touch(xf * q, true)
	await wait(0.05)
	_touch(xf * q, false)
	await wait(0.2)
	check(fired2[0] == 1, "a plain tap still presses the button")
	Router.reset_to(Router.MAIN_MENU)
	await wait(0.4)


func _touch(at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = down
	t.position = at
	Input.parse_input_event(t)


func _drag(at: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = at
	Input.parse_input_event(d)


func _test_monetization_rules() -> void:
	section("Monetization rules")
	Monetization.gameplay_active = true
	check(not Monetization.rewarded_available(), "no rewarded ads during gameplay")
	var shown := Monetization.maybe_show_interstitial("t")
	check(not shown, "no interstitial during gameplay")
	Monetization.gameplay_active = false
	var calls := [0]
	Monetization.maybe_show_interstitial("t", func(): calls[0] += 1)
	check(calls[0] == 1, "interstitial callback still runs when capped")
	check(Monetization.rewarded_available() == OS.is_debug_build(), "stub rewarded only in debug builds")
	# Caps, checked with a fake provider that is always ready.
	var fake := _FakeAds.new()
	var real_ads: Object = Monetization.ads
	var saved_runs: int = int(Monetization._m["runs"])
	var saved_since := Monetization._games_since_interstitial
	var saved_last := Monetization._last_interstitial
	Monetization.ads = fake
	Monetization._m["runs"] = 0
	Monetization._games_since_interstitial = 99
	Monetization._last_interstitial = -1e9
	check(not Monetization.maybe_show_interstitial("t"), "no interstitial for a brand-new player")
	Monetization._m["runs"] = Monetization.INTERSTITIAL_GRACE_RUNS
	check(Monetization.maybe_show_interstitial("t"), "interstitial allowed once grace runs are over")
	Monetization._games_since_interstitial = 99
	check(not Monetization.maybe_show_interstitial("t"), "min seconds between interstitials")
	Monetization._session_interstitials = Monetization.INTERSTITIAL_SESSION_CAP
	Monetization._games_since_interstitial = 99
	Monetization._last_interstitial = -1e9
	check(not Monetization.maybe_show_interstitial("t"), "per-session interstitial cap")
	Monetization._session_interstitials = 0
	Monetization._m["owned"]["remove_ads"] = true
	Monetization._games_since_interstitial = 99
	check(not Monetization.maybe_show_interstitial("t"), "no interstitials after Remove Ads")
	Monetization._m["owned"].erase("remove_ads")
	check(fake.shown == 1, "exactly one fake interstitial shown")
	Monetization.restore_purchases(func(_ids): pass)
	check(not Monetization.ads_removed, "restore with no purchases grants nothing")
	Monetization.ads = real_ads
	Monetization._m["runs"] = saved_runs
	Monetization._games_since_interstitial = saved_since
	Monetization._last_interstitial = saved_last
	Monetization._session_interstitials = 0


class _FakeAds:
	extends RefCounted
	var shown := 0
	func is_rewarded_ready() -> bool: return true
	func is_interstitial_ready() -> bool: return true
	func show_rewarded(cb: Callable) -> void: cb.call(true)
	func show_interstitial(cb: Callable) -> void:
		shown += 1
		cb.call()


func _test_audio() -> void:
	section("Audio")
	var w := Audio.synth([{"f0": 440, "dur": 0.1}], Audio.RATE)
	check(w.data.size() == (int(0.1 * Audio.RATE) + Audio.PAD_FRAMES) * 2, "synth produces 16-bit samples with a safety tail")
	var m := Audio._render_track(Audio.MENU_THEME)
	check(m.loop_mode == AudioStreamWAV.LOOP_FORWARD and m.loop_end == m.data.size() / 2 - Audio.PAD_FRAMES, "music loop ends before its padded tail")
	for n in ["click", "coin", "pop", "gameover", "achievement"]:
		check(Audio.has_sfx(n), "sfx '%s' registered" % n)


# --- UI flow -----------------------------------------------------------------

func _test_screens() -> void:
	section("Screens")
	Router.reset_to(Router.SPLASH)
	await until(func(): return Router.current_path == Router.SPLASH, 2.0)
	await wait(0.4)
	await shot("01_splash")
	check(scene() is Screen, "splash screen shows")
	await until(func(): return Router.current_path == Router.MAIN_MENU, 4.0)
	await wait(0.4)
	check(Router.current_path == Router.MAIN_MENU, "splash continues to main menu")
	# Bonus was claimed in unit tests; reset so the card is visible.
	SaveManager.section("economy").erase("last_bonus")
	Router.reset_to(Router.MAIN_MENU)
	await wait(0.6)
	await shot("02_main_menu")
	check(find(scene(), "Game_" + SANDBOX) != null, "game card listed")
	check_buttons_wired(scene(), "main menu")
	var c := Economy.coins
	press(find(scene(), "ClaimBonus"))
	check(Economy.coins == c + Economy.DAILY_BONUS, "claim daily bonus button")

	press(find(scene(), "Game_" + SANDBOX))
	await until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy)
	await wait(0.4)
	await shot("03_game_hub")
	check_buttons_wired(scene(), "game hub")
	press(find(scene(), "Hub_Howtoplay"))
	await wait(0.3)
	check(Router.top_modal() is TutorialModal, "how-to-play opens tutorial")
	await shot("04_how_to_play")
	check_buttons_wired(Router.top_modal(), "tutorial")
	press(find(Router.top_modal(), "TutorialNext"))
	Router.back()
	await wait(0.3)
	check(not Router.has_modal(), "back closes the tutorial")

	var hub_params := Router.params.duplicate()
	for spec in [["high_scores_screen.gd", "05_high_scores"], ["skins_screen.gd", "06_skins"],
			["achievements_screen.gd", "07_achievements"], ["level_select_screen.gd", "08_levels"]]:
		await goto_and_wait("res://framework/ui/screens/" + spec[0], hub_params)
		await shot(spec[1])
		check_buttons_wired(scene(), spec[0].get_basename())
		Router.back()
		await until(func(): return Router.current_path.ends_with("game_hub.gd") and not Router._busy)
		await wait(0.3)
	check(Router.current_path.ends_with("game_hub.gd"), "back returns to hub")

	# Skins purchase flow
	var skins := await goto_and_wait("res://framework/ui/screens/skins_screen.gd", hub_params)
	Economy.spend(Economy.coins)
	press(find(skins, "Item_neon"))
	await wait(0.1)
	check(not Economy.owns(SANDBOX, "neon"), "cannot buy skin without coins")
	Economy.add_coins(500)
	press(find(skins, "Item_neon"))
	await wait(0.3)
	press(modal_button("Unlock"))
	await wait(0.3)
	check(Economy.owns(SANDBOX, "neon") and Economy.equipped(SANDBOX, "bubbles") == "neon", "buy + equip skin via confirm dialog")
	await wait(0.2)
	press(find(scene(), "Item_classic"))
	await wait(0.1)
	check(Economy.equipped(SANDBOX, "bubbles") == "classic", "tap owned skin to equip")
	if Monetization.rewarded_available():
		var before := Economy.coins
		press(find(scene(), "WatchAd"))
		await wait(0.3)
		press(modal_button("Finish"))
		await wait(0.3)
		check(Economy.coins == before + 40, "optional rewarded ad grants bonus coins")

	# Settings
	var st := await goto_and_wait("res://framework/ui/screens/settings_screen.gd")
	await shot("09_settings")
	check_buttons_wired(st, "settings")
	var sw: BaseButton = find(st, "Switch_reduced_motion")
	sw.button_pressed = true
	check(Settings.reduced_motion, "reduced motion switch")
	sw.button_pressed = false
	press(find(st, "Choice_text_scale"))
	check(is_equal_approx(Settings.text_scale, 1.15), "text size choice cycles")
	await wait(0.2)
	press(find(scene(), "Choice_text_scale"))
	press(find(scene(), "Choice_text_scale"))
	check(is_equal_approx(Settings.text_scale, 1.0), "text size wraps around")
	await wait(0.2)
	var v0: float = Settings.get_value("sfx_volume")
	press(find(scene(), "Minus_sfx_volume"))
	check(Settings.get_value("sfx_volume") < v0, "volume down button")
	press(find(scene(), "Plus_sfx_volume"))
	press(find(scene(), "ResetTutorials"))
	check(not TutorialModal.seen(SANDBOX), "reset tutorials")
	press(find(scene(), "ResetProgress"))
	await wait(0.3)
	check(Router.top_modal() is Modal, "reset progress asks for confirmation")
	await shot("10_confirm")
	Router.back()
	await wait(0.3)
	check(not Router.has_modal(), "back cancels confirm")
	Router.back()
	await until(func(): return not Router.current_path.ends_with("settings_screen.gd") and not Router._busy)
	await wait(0.3)


func _test_gameplay() -> void:
	section("Gameplay: Pop Lab")
	var g: GameDescriptor = Games.get_game(SANDBOX)
	var coins0 := Economy.coins
	var came_from := Router.current_path
	await goto_and_wait(g.scene, {"game_id": SANDBOX, "mode": "endless"})
	var game: BaseGame = scene()
	check(game is BaseGame, "game scene loads")
	check(Router.top_modal() is TutorialModal, "first run shows tutorial")
	await shot("11_tutorial_first_run")
	check(game.state == BaseGame.State.INTRO, "game waits for tutorial")
	press(find(Router.top_modal(), "TutorialSkip"))
	check(TutorialModal.seen(SANDBOX), "tutorial marked seen")
	await until(func(): return game.state == BaseGame.State.PLAYING, 4.0)
	check(game.state == BaseGame.State.PLAYING, "countdown leads to play")
	check(Monetization.gameplay_active and not Monetization.rewarded_available(), "ads blocked while playing")
	await until(func(): return game.bubbles.size() > 0, 3.0)
	var b: Dictionary = game.bubbles[0]
	await wait(0.2)
	touch(b.pos)
	touch(b.pos, false)
	await wait(0.05)
	check(game.score > 0, "tapping a bubble scores (score=%d)" % game.score)
	await until(func(): return game.bubbles.size() >= 2, 3.0)
	await wait(0.3)
	await shot("12_gameplay")
	check_buttons_wired(game.hud.root, "HUD")

	Router.back()   # Android back button...
	Router.back()   # ...delivered twice in the same press, as Android does
	await wait(0.4)
	check(game.state == BaseGame.State.PAUSED and get_tree().paused, "back button pauses (duplicate delivery ignored)")
	check(Router.top_modal() is PauseModal, "pause menu shown")
	await shot("13_pause")
	check_buttons_wired(Router.top_modal(), "pause menu")
	press(find(Router.top_modal(), "Quick_music_on"))
	check(not Settings.get_value("music_on"), "pause quick toggle (music)")
	press(find(Router.top_modal(), "Quick_music_on"))
	press(find(Router.top_modal(), "Resume"))
	await until(func(): return game.state == BaseGame.State.PLAYING, 4.0)
	check(game.state == BaseGame.State.PLAYING and not get_tree().paused, "resume after countdown")

	await wait(0.35)
	BaseGame.pause_on_focus_loss = true
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	BaseGame.pause_on_focus_loss = false
	check(game.state == BaseGame.State.PAUSED, "app backgrounded -> auto pause")
	Router.back()   # back on the pause menu resumes
	await until(func(): return game.state == BaseGame.State.PLAYING, 4.0)
	check(game.state == BaseGame.State.PLAYING, "back on pause menu resumes")

	var score := game.score
	game.end_game()
	await until(func(): return Router.top_modal() is GameOverModal, 2.0)
	check(Router.top_modal() is GameOverModal, "game over card")
	await wait(0.7)
	await shot("14_game_over")
	check_buttons_wired(Router.top_modal(), "game over")
	check(not Monetization.gameplay_active, "gameplay flag cleared at game over")
	check(Scores.best(SANDBOX, "endless") == score, "high score saved")
	check(Economy.coins >= coins0, "coins awarded")
	check(Achievements.is_unlocked(SANDBOX, "first_run"), "first-run achievement")

	press(find(Router.top_modal(), "PlayAgain"))
	await until(func(): return scene() != game and scene() is BaseGame and not Router._busy, 3.0)
	var game2: BaseGame = scene()
	check(game2 != game and game2.score == 0, "play again starts a fresh run")
	await until(func(): return game2.state == BaseGame.State.PLAYING, 4.0)
	game2.pause_game()
	await wait(0.2)
	press(find(Router.top_modal(), "Quit"))
	await wait(0.3)
	press(modal_button("Quit"))
	await until(func(): return Router.current_path == came_from and not Router._busy, 3.0)
	check(Router.current_path == came_from, "quit returns to the previous screen")
	check(not get_tree().paused and is_equal_approx(Engine.time_scale, 1.0), "pause and time scale restored")


func _test_levels_and_daily_flow() -> void:
	section("Levels & daily flow")
	Monetization._m["runs"] = Monetization.INTERSTITIAL_GRACE_RUNS   # past the new-player grace
	var g: GameDescriptor = Games.get_game(SANDBOX)
	var lv := await goto_and_wait("res://framework/ui/screens/level_select_screen.gd", {"game_id": SANDBOX})
	press(find(lv, "Level_2"))
	await wait(0.2)
	check(Router.current_path.ends_with("level_select_screen.gd"), "locked level does not start")
	press(find(lv, "Level_1"))
	await until(func(): return scene() is BaseGame and not Router._busy, 3.0)
	var game: BaseGame = scene()
	check(game.mode == "levels" and game.level == 1, "level 1 starts")
	await until(func(): return game.state == BaseGame.State.PLAYING, 4.0)
	game.add_score(10000)
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(SANDBOX, 2), "clearing level 1 unlocks level 2")
	check(find(Router.top_modal(), "NextLevel") != null, "next level button offered")
	await shot("15_level_clear")
	press(find(Router.top_modal(), "NextLevel"))
	await wait(0.3)
	# 4th finished run: the capped interstitial may appear here, between runs only.
	var fin := modal_button("Finish")
	check(fin != null, "interstitial appears at a natural break (4th run)")
	press(fin)
	await until(func(): return scene() is BaseGame and scene() != game and not Router._busy, 3.0)
	check((scene() as BaseGame).level == 2, "next level loads level 2")

	var ch := Daily.challenge(SANDBOX)
	await goto_and_wait(g.scene, {"game_id": SANDBOX, "mode": "daily", "seed": ch.seed})
	var d: BaseGame = scene()
	check(d.seed_value == ch.seed, "daily run uses the day's seed")
	await until(func(): return d.state == BaseGame.State.PLAYING, 4.0)
	d.add_score(ch.target)
	var c := Economy.coins
	d.end_game()
	await until(func(): return Router.top_modal() is GameOverModal, 2.0)
	check(Daily.is_done(SANDBOX) and Economy.coins > c, "daily completion pays out")
	press(find(Router.top_modal(), "Menu"))
	await wait(0.6)


func _test_aspect_ratios() -> void:
	section("Aspect ratios (screenshots)")
	Router.reset_to(Router.MAIN_MENU)
	await wait(0.6)
	for s in [Vector2i(360, 800), Vector2i(450, 600), Vector2i(800, 450)]:
		get_window().size = s
		await wait(0.5)
		await shot("aspect_%dx%d" % [s.x, s.y])
		var vp := get_viewport().get_visible_rect().size
		check(vp.x >= 720 or vp.y >= 1280, "viewport keeps base size at %dx%d (%s)" % [s.x, s.y, vp])


# --- game 01: Snake Evolution ------------------------------------------------

func start_game(id: String, mode: String, extra := {}) -> BaseGame:
	SaveManager.section("tutorials")[id] = true
	var p := {"game_id": id, "mode": mode}
	p.merge(extra)
	var g: GameDescriptor = Games.get_game(id)
	await goto_and_wait(g.scene, p)
	var game: BaseGame = scene()
	await until(func(): return game.state == BaseGame.State.PLAYING, 5.0)
	return game


func leave_game() -> void:
	var m := Router.top_modal()
	if m is GameOverModal:
		press(find(m, "Menu"))
	else:
		(scene() as BaseGame).quit_to_menu()
	await wait(0.4)
	var fin := modal_button("Finish")   # capped interstitial may appear between runs
	if fin:
		press(fin)
	await until(func(): return not (scene() is BaseGame) and not Router._busy, 3.0)
	await wait(0.2)


func _test_snake() -> void:
	section("Game 01: Snake Evolution")
	const ID := "snake_evolution"
	check(Games.get_game(ID) != null, "snake registered")
	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	await shot("snake_01_hub")
	check_buttons_wired(hub, "snake hub")
	for m in ["classic", "endless", "obstacles", "time", "daily"]:
		check(find(hub, "Mode_" + m) != null, "hub offers mode " + m)

	var g = await start_game(ID, "classic")
	check(g.state == BaseGame.State.PLAYING, "classic starts")
	check(not OS.low_processor_usage_mode and (DisplayServer.screen_is_kept_on() or DisplayServer.get_name() == "headless"), "battery: full-rate rendering and screen kept on while playing")
	g.restart()
	await until(func(): return scene() is BaseGame and scene() != g and (scene() as BaseGame).state == BaseGame.State.PLAYING, 5.0)
	check(not OS.low_processor_usage_mode and (DisplayServer.screen_is_kept_on() or DisplayServer.get_name() == "headless"), "battery: power mode survives a restart (old run leaving)")
	g = scene()
	g.pause_game()
	check(OS.low_processor_usage_mode and not DisplayServer.screen_is_kept_on(), "battery: low-power redraw and screen may sleep while paused")
	g.resume_game()
	await until(func(): return g.state == BaseGame.State.PLAYING, 5.0)
	check(g.snake.size() == 4 and g.dir == Vector2i.RIGHT, "starts as 4 segments heading right")
	g._turn(Vector2i.LEFT)
	check(g.queue.is_empty(), "cannot reverse into itself")
	var head: Vector2i = g.snake[0]
	g.foods.clear()
	g.foods.append({"cell": head + Vector2i(2, 0), "kind": "apple", "age": 0.0})
	await until(func(): return g.score >= 10, 2.0)
	check(g.score == 10 and g.eaten == 1, "eating an apple scores 10")
	await until(func(): return g.snake.size() == 5, 1.0)
	check(g.snake.size() == 5, "snake grows after eating")
	check(g.foods.size() >= 1, "new food spawns")
	await wait(0.5)
	await shot("snake_02_classic")
	input_swipe(g, Vector2i.UP)
	await until(func(): return g.dir == Vector2i.UP, 1.0)
	check(g.dir == Vector2i.UP, "swipe up turns the snake")
	check_buttons_wired(g.hud.root, "snake HUD")
	g.foods.clear()
	await until(func(): return g.state == BaseGame.State.OVER, 8.0)
	check(g.state == BaseGame.State.OVER and g._dead, "hitting the wall ends a classic run")
	await until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await shot("snake_03_game_over")
	check(Scores.best(ID, "classic") >= 10, "snake high score saved")
	check(Achievements.is_unlocked(ID, "first_bite"), "first-run achievement")
	await leave_game()

	g = await start_game(ID, "endless")
	g.foods.clear()
	var x0: int = g.snake[0].x
	await wait(float(g.COLS - x0 + 2) * g.START_STEP + 0.4)
	check(g.state == BaseGame.State.PLAYING and g.snake[0].x < x0, "endless wraps through walls (head x %d)" % g.snake[0].x)
	# Tail rules, ticking manually.
	g.acc = -1000.0
	g.snake = [Vector2i(5, 5), Vector2i(5, 4), Vector2i(6, 4), Vector2i(6, 5), Vector2i(6, 6), Vector2i(5, 6)] as Array[Vector2i]
	g.prev = g.snake.duplicate()
	g.queue.clear()
	g.dir = Vector2i.DOWN
	g.grow = 0
	g._tick()
	check(not g._dead, "moving into the tail's old cell is allowed")
	g.snake = [Vector2i(5, 5), Vector2i(5, 4), Vector2i(6, 4), Vector2i(6, 5), Vector2i(6, 6), Vector2i(5, 6)] as Array[Vector2i]
	g.prev = g.snake.duplicate()
	g.dir = Vector2i.DOWN
	g.grow = 1
	g._tick()
	check(g._dead, "biting your own body ends the run")
	await leave_game()

	g = await start_game(ID, "obstacles")
	var mid_y: int = g.rows / 2
	var bad := false
	for r in g.rocks:
		if absi(r.y - mid_y) <= 2:
			bad = true
	check(g.rocks.size() > 5 and not bad, "obstacle mode places rocks away from the start lane (%d rocks)" % g.rocks.size())
	await wait(0.3)
	await shot("snake_04_obstacles")
	await leave_game()

	g = await start_game(ID, "time")
	var t0: float = g.time_left
	await wait(0.6)
	check(g.time_left < t0 and g.wraps, "time challenge counts down and wraps")
	g.foods.clear()
	g.foods.append({"cell": g.snake[0] + Vector2i(1, 0), "kind": "clock", "age": 0.0})
	var before: float = g.time_left
	await until(func(): return g.time_left > before, 1.0)
	check(g.time_left > before, "clock food adds time")
	g.time_left = 0.05
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "time up ends the run")
	await leave_game()

	var ch := Daily.challenge(ID)
	g = await start_game(ID, "daily", {"seed": ch.seed})
	var rocks_a: Array = g.rocks.keys()
	await leave_game()
	g = await start_game(ID, "daily", {"seed": ch.seed})
	check(g.rocks.keys() == rocks_a, "daily layout identical for the same day")
	await leave_game()

	Settings.set_value("onscreen_controls", true)
	g = await start_game(ID, "classic")
	check(g._dpad != null and g._dpad.is_visible_in_tree(), "on-screen d-pad shown when enabled")
	g._dpad.direction.emit(Vector2i.DOWN)
	await until(func(): return g.dir == Vector2i.DOWN, 1.0)
	check(g.dir == Vector2i.DOWN, "d-pad steers")
	await wait(0.2)
	await shot("snake_05_dpad")
	await leave_game()
	Settings.set_value("onscreen_controls", false)
	g = await start_game(ID, "classic")
	check(g._dpad == null, "d-pad hidden when disabled")
	await leave_game()


func input_swipe(g: BaseGame, d: Vector2i) -> void:
	g.input.swiped.emit(d)


# --- game 02: Block Master ---------------------------------------------------

func _test_blocks() -> void:
	section("Game 02: Block Master")
	const ID := "block_master"
	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	await shot("blocks_01_hub")
	check_buttons_wired(hub, "blocks hub")
	Settings.set_value("onscreen_controls", true)
	var g = await start_game(ID, "classic")
	check(g.piece != "" and g.next_queue.size() == 3, "piece spawned with 3-piece preview")
	var y0: int = g.pos.y
	await wait(1.0)
	check(g.pos.y > y0, "gravity pulls the piece down")
	var x0: int = g.pos.x
	input_swipe(g, Vector2i.LEFT)
	check(g.pos.x == x0 - 1, "swipe left moves one cell")
	input_swipe(g, Vector2i.RIGHT)
	input_swipe(g, Vector2i.RIGHT)
	check(g.pos.x == x0 + 1, "swipe right moves")
	for i in 12:
		g._move(1)
	var maxx := 0
	for q in g.cells:
		maxx = maxi(maxx, q.x + g.pos.x)
	check(maxx == g.W - 1, "walls stop movement")
	if g.piece != "square":
		var before: Array = g.cells.duplicate()
		g.input.tapped.emit(Vector2(360, 600))
		check(g.cells != before, "tap rotates (with wall kick at the edge)")
	var filled := 0
	g._hard_drop()
	for row in g.grid:
		for v in row:
			if v != -1:
				filled += 1
	check(filled >= 2 and g.piece != "" and g.score > 0, "hard drop locks, scores and spawns the next piece")
	# Line clear + combo
	for y in [g.H - 1]:
		for x in g.W:
			g.grid[y][x] = 0
	lower_piece(g)
	g._lock()
	check(g.clearing.size() == 1, "full row detected")
	await until(func(): return g.clearing.is_empty(), 1.0)
	check(g.lines == 1 and not g.grid[g.H - 1].all(func(v): return v != -1), "row cleared and stack collapsed")
	await wait(0.1)
	for x in g.W:
		g.grid[g.H - 1][x] = 1
	var sc: int = g.score
	lower_piece(g)
	g._lock()
	check(g.combo >= 1, "back-to-back clears build a combo")
	await until(func(): return g.clearing.is_empty(), 1.0)
	check(g.score - sc >= 100 + 50, "combo bonus added")
	for y in range(g.H - 4, g.H):
		for x in g.W:
			g.grid[y][x] = 2
	lower_piece(g)
	g._lock()
	check(Achievements.stat(ID, "quads") >= 1, "four rows at once counts as a quad")
	await until(func(): return g.clearing.is_empty(), 1.0)
	await wait(0.4)
	await shot("blocks_02_classic")
	# On-screen buttons
	check(g._buttons.size() == 5, "on-screen controls shown")
	var px: int = g.pos.x
	g._buttons.left.pressed.emit()
	g._buttons.left.released.emit()
	check(g.pos.x == px - 1 or px == 0, "on-screen left button")
	g._buttons.hard.pressed.emit()
	check(g.piece != "", "on-screen drop button")
	# Top out
	for y in g.H:
		for x in g.W:
			g.grid[y][x] = 3 if x != y % g.W else -1
	g._spawn()
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "blocked spawn ends the game")
	await until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await shot("blocks_03_game_over")
	check(Scores.best(ID, "classic") > 0, "block score saved")
	await leave_game()

	g = await start_game(ID, "time")
	var t0: float = g.time_left
	await wait(0.5)
	check(g.time_left < t0 and g.hud.info_label.text.contains(":"), "time challenge counts down")
	g.time_left = 0.01
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "time up ends block game")
	await leave_game()

	var ch := Daily.challenge(ID)
	g = await start_game(ID, "daily", {"seed": ch.seed})
	var garbage := 0
	for v in g.grid[g.H - 1]:
		if v != -1:
			garbage += 1
	var seq: Array = [g.piece] + g.next_queue
	check(garbage > 0 and garbage < g.W, "daily puzzle starts with garbage rows")
	await wait(0.2)
	await shot("blocks_04_daily")
	await leave_game()
	g = await start_game(ID, "daily", {"seed": ch.seed})
	check(([g.piece] + g.next_queue) == seq, "daily piece order is identical for the same day")
	await leave_game()
	Settings.set_value("onscreen_controls", false)


## Moves the falling block to mid-board so a forced lock never sits above the top edge.
func lower_piece(g) -> void:
	g.pos.y = 6


# --- game 03: Brick Breaker --------------------------------------------------

func _test_bricks() -> void:
	section("Game 03: Brick Breaker")
	const ID := "brick_breaker"
	var ok_levels := true
	var bosses := 0
	var layouts := {}
	for lv in range(1, 51):
		var rows: Array = BrickLevels.rows(lv)
		var breakable := false
		for row in rows:
			for ch in str(row):
				if ch in "123xB":
					breakable = true
		ok_levels = ok_levels and breakable
		if str(rows[0]).begins_with("B"):
			bosses += 1
		layouts[str(rows)] = true
	check(ok_levels, "all 50 levels contain breakable bricks")
	check(bosses == 5, "boss stage every 10 levels (%d)" % bosses)
	check(layouts.size() == 50, "50 distinct layouts")
	check(BrickLevels.rows(23) == BrickLevels.rows(23), "generated levels are deterministic")

	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	check_buttons_wired(hub, "brick hub")
	check(find(hub, "LevelsButton") != null, "level select offered")
	var g = await start_game(ID, "test")
	check(g.bricks.size() == 6 and g.stuck, "test level loads with ball on paddle")
	check(g.row_motion.has(1), "moving row present")
	g.input.dragged.emit(Vector2(150, 900), Vector2.ZERO)
	await wait(0.4)
	check(absf(g.paddle_x - maxf(150.0, g.field.position.x + g.paddle_w * 0.5)) < 6.0, "dragging moves the paddle")
	g.input.tapped.emit(Vector2(360, 900))
	check(not g.stuck and g.balls[0].v.y < 0, "tap launches the ball upward")
	# Ball onto paddle
	var b: Dictionary = g.balls[0]
	b.p = Vector2(g.paddle_x, g._paddle_y() - 60)
	b.v = Vector2(0, 500)
	await until(func(): return b.v.y < 0, 1.0)
	check(b.v.y < 0, "paddle bounces the ball back up")
	# Hit a 2-hp brick
	var one: Dictionary = g.bricks.filter(func(x): return x.max == 1 and x.kind == "normal" and x.r == 0)[0]
	var r: Rect2 = g.brick_rect(one)
	# The sliding brick in row 2 can pass underneath and catch the ball first,
	# so re-aim a few times (a timing quirk of the test layout, not a game bug).
	for attempt in 4:
		b = g.balls[0]
		b.p = Vector2(r.get_center().x, r.end.y + g.BALL_R + 2)
		b.v = Vector2(0, -500)
		await until(func(): return not one.alive, 1.0)
		if not one.alive:
			break
	check(not one.alive and b.v.y > 0, "ball breaks a brick and bounces off it")
	var two: Dictionary = g.bricks.filter(func(x): return x.max == 2)[0]
	g._damage(two, Vector2.ZERO)
	check(two.hp == 1 and two.alive, "2-hit brick survives one hit")
	var steel: Dictionary = g.bricks.filter(func(x): return x.kind == "steel")[0]
	g._damage(steel, Vector2.ZERO)
	check(steel.alive, "steel bricks are unbreakable")
	# Explosive chain
	var ex: Dictionary = g.bricks.filter(func(x): return x.kind == "explode")[0]
	g.bricks.append({"c": ex.c + 1, "r": ex.r, "hp": 3, "max": 3, "kind": "normal", "alive": true})
	var nb: Dictionary = g.bricks.back()
	g._break(ex, Vector2.ZERO)
	check(not ex.alive and not nb.alive, "explosive brick destroys neighbours")
	# Power-ups
	g._apply_power("wide")
	await wait(0.1)
	check(g.paddle_w > g.PADDLE_W, "wide power-up enlarges the paddle")
	var nballs: int = g.balls.size()
	g._apply_power("multi")
	check(g.balls.size() == nballs * 3, "multi-ball splits every ball into three")
	var lv0: int = g.lives
	g._apply_power("life")
	check(g.lives == lv0 + 1, "life power-up")
	g._apply_power("laser")
	await until(func(): return g.lasers.size() > 0, 1.0)
	check(g.lasers.size() > 0, "laser power-up fires")
	g._apply_power("slow")
	check(g._speed_scale() < 1.0, "slow power-up")
	var drop_kind := "wide"
	g.drops.append({"p": Vector2(g.paddle_x, g._paddle_y() - 40), "kind": drop_kind})
	g.timers.wide = 0.0
	await until(func(): return g.timers.wide > 0.0, 1.0)
	check(g.timers.wide > 0.0, "catching a falling capsule applies it")
	await wait(0.2)
	await shot("bricks_01_test_level")
	# Lose all balls
	var lives_before: int = g.lives
	g.balls.clear()
	await wait(0.1)
	check(g.lives == lives_before - 1 and g.stuck, "losing the last ball costs a life and re-serves")
	g.lives = 1
	g.balls.clear()
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "no lives left ends the game")
	await leave_game()

	# Level clear in campaign mode
	g = await start_game(ID, "levels", {"level": 1})
	check(g.stage == 1 and g.bricks.size() > 0, "campaign level 1 loads")
	await wait(0.3)
	await shot("bricks_02_level1")
	for br in g.bricks:
		br.alive = false
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(ID, 2) and Progression.stars(ID, 1) == 3, "clearing stage 1 with no lives lost = 3 stars, unlocks 2")
	check(find(Router.top_modal(), "NextLevel") != null, "next stage offered")
	await shot("bricks_03_clear")
	await leave_game()

	# Continue mode resumes at the highest unlocked stage
	g = await start_game(ID, "levels")
	check(g.stage == Progression.unlocked(ID), "continue starts at highest unlocked stage (%d)" % g.stage)
	await leave_game()

	# Boss
	g = await start_game(ID, "levels", {"level": 10})
	check(not g.boss.is_empty(), "stage 10 has a boss")
	await wait(2.6)
	check(g.orbs.size() > 0 or g.boss.cd < 2.4, "boss attacks with orbs")
	await shot("bricks_04_boss")
	g._damage_boss(10000, Vector2.ZERO)
	check(g.boss.is_empty() and Achievements.stat(ID, "bosses") >= 1, "boss can be defeated")
	await leave_game()

	# Endless advances stages
	g = await start_game(ID, "endless")
	for br in g.bricks:
		br.alive = false
	await wait(0.2)
	check(g.stage == 2 and g.state == BaseGame.State.PLAYING, "endless mode continues to the next stage")
	await leave_game()


# --- game 04: Retro Highway --------------------------------------------------

func _test_highway() -> void:
	section("Game 04: Retro Highway")
	const ID := "retro_highway"
	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	await shot("highway_01_hub")
	check_buttons_wired(hub, "highway hub")
	check(find(hub, "MissionsCard") != null and find(hub, "Hub_Upgrades") != null, "hub shows missions and upgrades")
	check(Missions.active(ID).size() == 3, "three missions active")
	# Upgrades screen
	var up := await goto_and_wait("res://framework/ui/screens/upgrades_screen.gd", {"game_id": ID})
	await shot("highway_02_upgrades")
	check_buttons_wired(up, "upgrades screen")
	Economy.add_coins(1000)
	press(find(up, "Upgrade_armor"))
	check(Economy.upgrade_level(ID, "armor") == 1, "buy an upgrade level")
	await wait(0.1)
	Economy.spend(Economy.coins)
	press(find(scene(), "Upgrade_magnet"))
	check(Economy.upgrade_level(ID, "magnet") == 0, "cannot buy without coins")
	Router.back()
	await wait(0.4)

	var g = await start_game(ID, "endless")
	check(g.shield == 1, "armor upgrade gives a starting shield")
	var lane0: int = g.player_lane
	input_swipe(g, Vector2i.RIGHT)
	check(g.player_lane == lane0 + 1, "swipe right changes lane")
	input_swipe(g, Vector2i.LEFT)
	input_swipe(g, Vector2i.LEFT)
	input_swipe(g, Vector2i.LEFT)
	check(g.player_lane == 0, "cannot leave the road")
	await wait(0.5)
	check(g.distance > 3.0 and g.score > 0, "distance accumulates into score (%d m)" % int(g.distance))
	var s0: float = g.speed
	g.input.holding = true
	await wait(0.8)
	check(g.boosting and g.speed > s0 * 1.1, "holding the screen boosts")
	g.input.holding = false
	# Coin pickup
	g.pickups.append(Vector2(g.player_x, g.player_y - 30))
	var c0: int = g.coins_run
	await wait(0.15)
	check(g.coins_run == c0 + 1, "driving over a coin collects it")
	# Near miss: a car passing in the next lane
	g.traffic.clear()
	g.traffic.append({"lane": 1, "x": g._lane_x(1), "y": g.player_y - g.car_len * 1.2, "kind": "car", "color": Color.WHITE, "speed": 0.0, "near_done": false, "t": 9.0})
	var n0: int = g.near
	await until(func(): return g.near > n0, 2.0)
	check(g.near == n0 + 1, "passing close to a car scores a near miss")
	# Shield absorbs a crash
	g.traffic.append({"lane": 0, "x": g._lane_x(0), "y": g.player_y - g.car_len * 0.4, "kind": "truck", "color": Color.WHITE, "speed": 0.0, "near_done": true, "t": 9.0})
	await wait(0.2)
	check(g.state == BaseGame.State.PLAYING and g.shield == 0 and g.invuln > 0.0, "shield absorbs the first crash")
	await wait(1.6)
	await shot("highway_03_day")
	# Environments + night
	g.distance = g.ENV_LEN * 4 + 10
	await wait(0.2)
	check(g.is_night(), "night begins after the four day environments")
	g.distance = g.ENV_LEN + 10
	check(g.env().name == "Desert", "environment changes with distance")
	g.distance = 5
	# Crash without shield
	g.traffic.append({"lane": g.player_lane, "x": g.player_x, "y": g.player_y - g.car_len * 0.3, "kind": "car", "color": Color.WHITE, "speed": 0.0, "near_done": true, "t": 9.0})
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER and g.crashed, "collision ends the run")
	await until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await shot("highway_04_crash")
	check(Scores.best(ID, "endless") > 0, "highway score saved")
	await leave_game()

	# Missions complete from run stats
	var before := Economy.coins
	var done := Missions.report_run(ID, {"distance": 6000, "coins_run": 50, "near": 10, "night_distance": 2000})
	check(done.size() >= 1 and Economy.coins > before, "missions complete from run stats and pay coins (%d)" % done.size())
	check(Missions.active(ID).size() == 3, "completed missions are replaced")

	g = await start_game(ID, "night")
	check(g.is_night(), "night drive mode is always night")
	await wait(0.6)
	await shot("highway_05_night")
	var traffic_ok := true
	for k in 60:
		g._spawn_row()
	var by_y := {}
	for c in g.traffic:
		by_y[int(c.y)] = by_y.get(int(c.y), 0) + 1
	for y in by_y:
		if by_y[y] >= g.LANES:
			traffic_ok = false
	check(traffic_ok, "traffic never blocks all four lanes")
	await leave_game()

	Settings.set_value("onscreen_controls", true)
	g = await start_game(ID, "endless")
	check(g._btns.size() == 3, "on-screen steer + gas buttons")
	var l: int = g.player_lane
	g._btns.right.pressed.emit()
	check(g.player_lane == mini(l + 1, 3), "on-screen right button steers")
	await leave_game()
	Settings.set_value("onscreen_controls", false)


# --- game 05: Balloon Pop ----------------------------------------------------

func _test_balloon() -> void:
	section("Game 05: Balloon Pop")
	const ID := "balloon_pop"
	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	await shot("balloon_01_hub")
	check_buttons_wired(hub, "balloon hub")
	var g = await start_game(ID, "endless")
	g.obstacles.clear()
	g._obs_gap = 99999.0
	var y0: float = g.py
	g.input.holding = true
	await wait(0.35)
	check(g.py < y0 - 20, "holding makes the balloon rise")
	g.input.holding = false
	g.input.touch_up.emit(Vector2.ZERO)
	var y1: float = g.py
	await wait(0.6)
	check(g.py > y1, "releasing lets it descend")
	g.py = g.top_y + 10
	await wait(0.05)
	check(g.py >= g.top_y + g.PLAYER_R - 1 and g.state == BaseGame.State.PLAYING, "ceiling stops the balloon safely")
	# Combo targets
	g.py = 600.0
	g.vy = 0.0
	g._tgt_gap = 99999.0
	for k in 3:
		g.targets.append({"x": g.px + 40 + k * 70, "y": g.py, "kind": "target", "r": 30.0, "phase": 0.0})
	await until(func():
		g.py = 600.0   # hold altitude so the targets scroll into the balloon
		g.vy = 0.0
		return g.pops >= 3, 2.5)
	check(g.pops >= 3 and g.best_combo >= 3, "flying through targets pops them with a combo (x%d)" % g.best_combo)
	check(g.score >= 20 + 40 + 60, "combo multiplies points (%d)" % g.score)
	# Bonuses
	g._collect({"kind": "rainbow"}, Vector2(300, 600))
	check(g.shield > 0.0, "rainbow balloon gives a bubble shield")
	g.obstacles.append({"kind": "pinwheel", "x": g.px, "y": g.py, "base_y": g.py, "r": 46.0, "amp": 0.0, "phase": 0.0})
	await wait(0.1)
	check(g.state == BaseGame.State.PLAYING and g.obstacles.is_empty(), "shield pops through a hazard")
	var bc: int = g.bonus_coins
	g._collect({"kind": "gold"}, Vector2(300, 600))
	check(g.bonus_coins == bc + 2, "gold balloon drops coins")
	g._collect({"kind": "star"}, Vector2(300, 600))
	check(g.stars == 1, "stars collected")
	g._obs_gap = 0.0
	await wait(0.6)
	await shot("balloon_02_play")
	# Gate collision
	g.shield = 0.0
	g.obstacles.clear()
	g.obstacles.append({"kind": "gate", "x": g.px, "w": 70.0, "base_gap": g.py - 400, "gap": g.py - 400, "size": 200.0, "amp": 0.0, "speed": 1.0, "phase": 0.0})
	await until(func(): return g.state == BaseGame.State.OVER, 1.0)
	check(g.state == BaseGame.State.OVER, "hitting a vine gate pops the balloon")
	await until(func(): return Router.top_modal() is GameOverModal, 2.0)
	await shot("balloon_03_popped")
	check(Scores.best(ID, "endless") > 0, "balloon score saved")
	await leave_game()

	g = await start_game(ID, "endless")
	g.obstacles.clear()
	g._obs_gap = 99999.0
	g.input.holding = false
	await until(func(): return g.state == BaseGame.State.OVER, 4.0)
	check(g.state == BaseGame.State.OVER, "falling onto the spiky ground ends the run")
	await leave_game()

	g = await start_game(ID, "rush")
	check(g.hud._info_icon.visible and g.hud.info_label.text.contains(":"), "pop rush shows a timer")
	g.time_left = 0.02
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "pop rush ends on time")
	await leave_game()

	# Difficulty and environments
	g = await start_game(ID, "endless")
	g.distance = 1800.0
	await wait(0.1)
	check(g.speed > g.BASE_SPEED * 1.5, "scroll speed rises with distance")
	g.distance = g.ENV_LEN + 1
	check(g.env().name == "Sunset", "environments change with distance")
	for k in 40:
		g._spawn_obstacle()
	var kinds := {}
	for o in g.obstacles:
		kinds[o.kind] = true
	check(kinds.size() == 3, "all three obstacle types spawn")
	g.obstacles.clear()
	g.distance = 3 * g.ENV_LEN + 1
	g._obs_gap = 99999.0
	g.input.holding = true
	await wait(0.3)
	await shot("balloon_04_night")
	await leave_game()


# --- game 06: Maze Runner ----------------------------------------------------

func _test_maze() -> void:
	section("Game 06: Maze Runner")
	const ID := "maze_runner"
	var eb := func(t): return MazeLevels.enemy_blocked(t)
	var all_ok := true
	var sizes := {}
	var first: Dictionary = MazeLevels.build(1)
	var last: Dictionary = MazeLevels.build(100)
	for lv in range(1, 101):
		var d: Dictionary = MazeLevels.build(lv)
		var reach: Dictionary = GridKit.bfs(d.grid, d.start, eb).dist
		if not reach.has(d.exit):
			all_ok = false
		for st in d.stars:
			if not reach.has(st):
				all_ok = false
		sizes[str(d.grid.size()) + "x" + str(d.grid[0].size())] = true
	check(all_ok, "all 100 mazes: exit and 3 stars reachable without secrets")
	check(MazeLevels.build(42).grid == MazeLevels.build(42).grid, "levels are deterministic")
	check(last.grid.size() > first.grid.size() and last.enemies.size() > first.enemies.size() and last.speed > first.speed, "difficulty grows (size, enemies, speed)")
	check(sizes.size() >= 5, "varied maze sizes (%d)" % sizes.size())
	var has_secret := false
	for row in MazeLevels.build(30).grid:
		if MazeLevels.SECRET in row:
			has_secret = true
	check(has_secret, "secret passages generated")

	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	check_buttons_wired(hub, "maze hub")
	var g = await start_game(ID, "test")
	check(g._player_can_enter(Vector2i(4, 4)) and not g._enemy_can_enter(Vector2i(4, 4)), "secret wall: player passes, enemies can't")
	# Enemy spots the player along a corridor and chases.
	g.player.place(Vector2i(1, 3))
	var e: Dictionary = g.enemies[0]
	await until(func(): return e.mode == "chase", 2.0)
	check(e.mode == "chase", "enemy switches from patrol to chase on sight")
	var lives0: int = g.lives
	await until(func(): return g.lives < lives0, 4.0)
	check(g.lives == lives0 - 1 and g.player.cell == g.data.start and g.invuln > 0.0, "being caught costs a life and respawns")
	# Freeze
	g.invuln = 0.0
	g.held = "freeze"
	g.use_power()
	var ep: Vector2 = e.m.pos
	await wait(0.4)
	check(g.active.freeze > 0.0 and e.m.pos == ep, "freeze power stops enemies")
	check(g.held == "", "power is consumed when used")
	# Ghost: overlap without being caught
	g.active.freeze = 0.0
	g.active.ghost = 3.0
	e.m.place(g.player.cell)
	await wait(0.2)
	check(g.lives == lives0 - 1, "ghost power lets you pass through enemies")
	g.active.ghost = 0.0
	e.m.place(Vector2i(7, 3))
	g.invuln = 5.0
	# Pick up the power-up on the row
	g.player.place(Vector2i(3, 3))
	g.player.want = Vector2i.RIGHT
	await until(func(): return g.held != "", 2.0)
	check(g.held == "freeze", "walking over a power-up stores it")
	# Secret passage to treasure
	g.player.place(Vector2i(4, 3))
	g.player.want = Vector2i.DOWN
	await until(func(): return g.player.cell.y == 5, 2.0)
	g.player.want = Vector2i.LEFT
	await until(func(): return g.treasures.is_empty(), 2.0)
	check(g.treasures.is_empty() and Achievements.stat(ID, "treasures") >= 1, "secret passage leads to treasure")
	await wait(0.2)
	await shot("maze_01_test")
	# Collect a star and reach the exit
	g.player.place(Vector2i(3, 1))
	g.player.want = Vector2i.RIGHT
	await until(func(): return g.state == BaseGame.State.OVER, 3.0)
	check(g.stars_got == 1 and g.state == BaseGame.State.OVER, "collect star, reaching the exit completes the maze")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 1})
	check(g.data.enemies.size() >= 1 and g.coins.size() > 10, "level 1 loads with coins and an enemy")
	await wait(0.4)
	await shot("maze_02_level1")
	g.invuln = 99.0
	for st in g.stars_left.duplicate():
		g._on_player_cell(st)
	g.player.place(g.data.exit)
	g._on_player_cell(g.data.exit)
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(ID, 2) and Progression.stars(ID, 1) == 3, "escaping with all stars = 3 stars, unlocks maze 2")
	await shot("maze_03_clear")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 61})
	check(g._world.name == "Volcano" and g.enemies.size() >= 5, "later worlds have themes and more enemies")
	await wait(0.3)
	await shot("maze_04_volcano")
	await leave_game()

	g = await start_game(ID, "time")
	var t0: float = g.time_left
	g.invuln = 99.0
	g._on_player_cell(g.data.exit)
	check(g.mazes_cleared == 1 and g.time_left > t0 and g.state == BaseGame.State.PLAYING, "time trial: exit adds time and loads the next maze")
	g.time_left = 0.01
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "time trial ends when time runs out")
	await leave_game()


# --- game 07: Mini Tank Battle -----------------------------------------------

func _test_tank() -> void:
	section("Game 07: Mini Tank Battle")
	const ID := "tank_battle"
	var T = TankLevels
	var ok := true
	var bosses := 0
	var hard := func(t): return t == T.STEEL or t == T.WATER
	for st in range(1, 51):
		var d: Dictionary = T.build(st)
		for sp in T.SPAWNS:
			if not GridKit.bfs(d.grid, sp, hard).dist.has(T.BASE_CELL + Vector2i(0, -1)):
				ok = false
		if d.boss:
			bosses += 1
		if GridKit.at(d.grid, T.BASE_CELL) != T.BASE:
			ok = false
	check(ok, "all 50 stages: core present and reachable from every spawn")
	check(bosses == 5, "boss tank every 10 stages")
	check(T.build(40).roster.size() > T.build(1).roster.size(), "later stages field more tanks")
	var left: Array = []
	var g0: Array = T.build(17).grid
	var sym := true
	for y in T.H:
		for x in T.W:
			if y < 11 and GridKit.at(g0, Vector2i(x, y)) != GridKit.at(g0, Vector2i(T.W - 1 - x, y)):
				sym = false
	check(sym, "arenas are mirror-symmetric")

	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	check_buttons_wired(hub, "tank hub")
	var g = await start_game(ID, "test")
	var y0: float = g.player.pos.y
	g._stick.set_direction(Vector2i.UP)
	await wait(0.4)
	check(g.player.pos.y < y0 - 0.5 and g.player.dir == Vector2i.UP, "joystick drives the tank")
	g._stick.set_direction(Vector2i.ZERO)
	var yp: float = g.player.pos.y
	await wait(0.2)
	check(absf(g.player.pos.y - yp) < 0.01, "releasing the stick stops the tank")
	g.player.pos = Vector2(4, 9)
	g.player.dir = Vector2i.UP
	g.player.shield = 99.0
	g._fire.is_down = true
	await until(func(): return GridKit.at(g.grid, Vector2i(4, 5)) == T.BRICK_CRACKED, 2.0)
	check(GridKit.at(g.grid, Vector2i(4, 5)) == T.BRICK_CRACKED, "shell cracks a brick")
	await until(func(): return GridKit.at(g.grid, Vector2i(4, 5)) == T.EMPTY, 2.0)
	g._fire.is_down = false
	check(GridKit.at(g.grid, Vector2i(4, 5)) == T.EMPTY, "second hit destroys it")
	# Steel needs power shells
	g.shells.clear()
	g.shells.append({"pos": Vector2(2, 5), "dir": Vector2i.UP, "speed": 10.0, "owner": "player", "power": 1})
	await wait(0.3)
	check(GridKit.at(g.grid, Vector2i(2, 3)) == T.STEEL, "normal shells bounce off steel")
	g.shells.append({"pos": Vector2(2, 5), "dir": Vector2i.UP, "speed": 10.0, "owner": "player", "power": 2})
	await wait(0.3)
	check(GridKit.at(g.grid, Vector2i(2, 3)) == T.EMPTY, "power shells break steel")
	# Water blocks tanks, not shells
	check(T.tank_blocked(T.WATER) and not T.shell_blocked(T.WATER), "water blocks tanks but not shells")
	# Barrel
	var b0 := Achievements.stat(ID, "barrels")
	g._explode(Vector2i(8, 5))
	check(GridKit.at(g.grid, Vector2i(8, 5)) == T.EMPTY and Achievements.stat(ID, "barrels") == b0 + 1, "barrels explode")
	# Enemies spawn and AI aims at the player
	await until(func(): return g.enemies.size() > 0 and g.enemies[0].spawn <= 0.0, 3.0)
	check(g.enemies.size() > 0, "enemy tanks spawn from the top")
	var e: Dictionary = g.enemies[0]
	e.pos = Vector2(10, 7)
	e.dir = Vector2i.UP
	e.reload = 0.0
	e.iq = 1.0
	g.player.pos = Vector2(10, 11)
	var shells_before: int = g.shells.size()
	for k in 20:
		g._think(e)
		if e.dir == Vector2i.DOWN:
			break
	check(e.dir == Vector2i.DOWN and g.shells.size() > shells_before, "enemy detects the player in line of sight, turns and fires")
	# Obstacle avoidance: facing water at (9,2)
	e.pos = Vector2(9, 4)
	e.dir = Vector2i.UP
	var nd: Vector2i = g._free_dir(e)
	check(nd != Vector2i.ZERO and not g._rect_blocked(e.pos + Vector2(nd) * 0.3, g.HALF, e), "enemy picks a free direction when blocked")
	var kills0: int = g.kills
	g._damage_tank(e, 10)
	check(g.kills == kills0 + 1 and g.score > 0, "destroying an enemy scores")
	# Power-ups
	for kind in ["shield", "star", "freeze", "shovel", "life"]:
		g.apply_power(kind)
	check(g.player.shield > 0.0 and g.player.power == 2 and g.freeze_t > 0.0 and g.lives == 4, "shield, star, freeze and life power-ups")
	check(GridKit.at(g.grid, Vector2i(6, 11)) == T.STEEL, "shovel turns the core's walls to steel")
	await until(func(): return g.enemies.size() > 0 and g.enemies[0].spawn <= 0.0, 3.0)
	var n_alive: int = g.enemies.size()
	g.apply_power("bomb")
	check(g.enemies.size() < n_alive or n_alive == 0, "bomb destroys enemies on the field")
	await wait(0.3)
	await shot("tank_01_test")
	# Player hit → life lost
	g.player.shield = 0.0
	var lives0: int = g.lives
	g._damage_tank(g.player, 5)
	check(g.lives == lives0 - 1 and g.player.shield > 0.0, "being destroyed costs a life and respawns with a shield")
	# Core destroyed
	g._destroy_base()
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "losing the core ends the battle")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 1})
	await wait(1.2)
	await shot("tank_02_stage1")
	g.roster.clear()
	g.enemies.clear()
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(ID, 2), "clearing all tanks completes the stage")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 10})
	check(g.stage_data.roster.has("boss"), "stage 10 includes a boss tank")
	await leave_game()

	g = await start_game(ID, "survival")
	await wait(0.2)
	check(g.wave == 1, "survival starts at wave 1")
	g.roster.clear()
	g.enemies.clear()
	await wait(0.2)
	check(g.wave == 2 and g.roster.size() > 0, "clearing a wave starts the next")
	await leave_game()


# --- game 08: Circus Jump ----------------------------------------------------

## Autopilot for one frame of an act. Returns true when the act has ended.
func circus_bot(g) -> bool:
	if g.state == BaseGame.State.OVER or g.act_time < 0.05:
		return g.state == BaseGame.State.OVER
	match g.act:
		0:
			# Hold through landings that must become super bounces.
			var cur_x: float = g.px
			var next_c := INF
			for sfc in g.surfaces:
				if sfc.kind == "tramp" and (sfc.x0 + sfc.x1) * 0.5 > cur_x + 30.0:
					next_c = minf(next_c, (sfc.x0 + sfc.x1) * 0.5)
			var d_n: float = g.run_speed * 2.0 * absf(g.TRAMP_V) / g.GRAVITY
			g.input.holding = g.vy > 0.0 and next_c != INF and next_c - cur_x > d_n * 1.3 and next_c - cur_x < d_n * 3.0
		1:
			g.input.holding = absf(g.balance) > 0.05
			g._touch_x = g.view_size.x * (0.15 if g.balance > 0.0 else 0.85)
			for h in g.hazards:
				if h.kind == "bird" and h.x - g.px > 40.0 and h.x - g.px < 120.0 and g.on_surface != -1:
					g._on_swipe(Vector2i.UP)
		2:
			for h in g.hazards:
				var ahead: float = h.x - g.px
				if h.kind == "hoop" and ahead > 100.0 and ahead < 125.0 and g.on_surface != -1:
					g.jump(g.JUMP_V)
				elif h.kind == "pot" and ahead > 40.0 and ahead < 90.0 and g.on_surface != -1:
					g.jump(g.JUMP_V)
		4:
			for h in g.hazards:
				var ahead2: float = h.x - g.px
				if h.kind == "ball" and ahead2 > 30.0 and ahead2 < 120.0 and g.on_surface != -1:
					g.jump(g.JUMP_V)
				elif h.kind == "pie" and ahead2 > 0.0 and ahead2 < 160.0:
					g.ducking = 0.3
		5:
			# Custom show: follow the editor autopilot's plan (g.custom_plan) and
			# balance on tightropes the same way as act 1.
			var plan: Array = g.custom_plan
			if g.act_time < float(g.get_meta("bot_t", 0.0)):
				g.set_meta("bot_i", 0)      # the show restarted after a slip
			g.set_meta("bot_t", g.act_time)
			var i: int = g.get_meta("bot_i", 0)
			while i < plan.size() and plan[i].k == "bounce" and g.bounces >= int(plan[i].n):
				i += 1
			var ev: Dictionary = plan[i] if i < plan.size() else {}
			if g.on_surface == -1:
				if g.vy < 0.0 and not g._tramp_flight:
					g.input.holding = bool(g.get_meta("bot_hold", false))
				else:
					g.input.holding = ev.get("k", "") == "bounce" and bool(ev.super)
			elif g.on_rope() and not (ev.get("k", "") == "bounce" and g.px > float(g.surfaces[g.on_surface].x1) - 20.0):
				g.input.holding = absf(g.balance) > 0.05
				g._touch_x = g.view_size.x * (0.15 if g.balance > 0.0 else 0.85)
			else:
				# Walking off onto a trampoline bounces in the same frame, so get ready early.
				g.input.holding = ev.get("k", "") == "bounce" and bool(ev.super)
			if ev.get("k", "") == "jump" and g.on_surface != -1 and g.px >= float(ev.x):
				g.set_meta("bot_hold", bool(ev.hold))
				g.input.holding = bool(ev.hold)
				if g.on_rope():
					g._on_swipe(Vector2i.UP)
				else:
					g.jump(g.JUMP_V)
				i += 1
			g.set_meta("bot_i", i)
	return false


func _test_circus() -> void:
	section("Game 08: Circus Jump")
	const ID := "circus_jump"
	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	check_buttons_wired(hub, "circus hub")
	var names := ["trampoline", "tightrope", "hoops", "platforms", "dodge"]
	for a in [0, 1, 2, 4]:
		var g = await start_game(ID, "test", {"act": a})
		if a == 4:
			g.dodge_left = 7.0
		var lives0: int = g.lives
		await until(func(): return circus_bot(g), 40.0)
		g.input.holding = false
		check(g.state == BaseGame.State.OVER and g.lives == lives0, "%s act is clearable by the autopilot without losing a life (lives %d) %s" % [names[a], g.lives, g.last_fail])
		if a == 0:
			check(Achievements.stat(ID, "perfect") >= 3, "super bounces performed over wide gaps")
		await shot("circus_0%d_%s" % [a + 1, names[a]])
		await leave_game()
	# Platforms: landing, carry and falling into the pit
	var g2 = await start_game(ID, "test", {"act": 3})
	var plat_i := -1
	for i in g2.surfaces.size():
		if g2.surfaces[i].kind == "platform":
			plat_i = i
			break
	var plat: Dictionary = g2.surfaces[plat_i]
	g2.run_speed = 0.0
	g2.px = (plat.x0 + plat.x1) * 0.5
	g2.py = plat.y - 120.0
	g2.vy = 10.0
	g2.on_surface = -1
	await until(func(): return g2.on_surface == plat_i, 2.0)
	check(g2.on_surface == plat_i, "falling onto a moving platform lands on it")
	await wait(0.4)
	check(absf(g2.py - g2.surfaces[plat_i].y) < 0.5, "performer rides the platform")
	await shot("circus_04_platforms")
	var lives1: int = g2.lives
	g2.px = g2.surfaces[plat_i].x1 + 60.0
	g2.on_surface = -1
	g2.py = g2.gy
	await until(func(): return g2.lives < lives1, 3.0)
	check(g2.lives == lives1 - 1, "falling into the pit costs a life and restarts the act")
	await leave_game()
	# Hoop rim collision
	var g3 = await start_game(ID, "test", {"act": 2})
	var hoop: Dictionary = g3.hazards.filter(func(h): return h.kind == "hoop")[0]
	var l3: int = g3.lives
	g3.px = hoop.x
	g3.py = hoop.y - hoop.r + 40.0     # head into the top rim
	g3.on_surface = -1
	g3.vy = -100.0
	await until(func(): return g3.lives < l3, 1.0)
	check(g3.lives == l3 - 1, "touching a hoop rim fails")
	await leave_game()
	# Campaign + grand show
	var g4 = await start_game(ID, "levels", {"level": 1})
	check(g4.act == 0 and g4.round_n == 0, "level 1 is the trampoline act")
	g4._act_complete()
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(ID, 2), "clearing an act unlocks the next level")
	await leave_game()
	g4 = await start_game(ID, "levels", {"level": 7})
	check(g4.act == 1 and g4.round_n == 1 and g4.env().name == "Night circus", "level 7 = tightrope, round 2 in the night circus")
	await leave_game()
	var g5 = await start_game(ID, "time")
	for k in 4:
		g5._act_complete()
	check(g5.acts_done == 4 and g5.act == 4 and g5.state == BaseGame.State.PLAYING, "grand show chains the five acts")
	g5._act_complete()
	await until(func(): return g5.state == BaseGame.State.OVER, 2.0)
	check(g5.state == BaseGame.State.OVER, "grand show ends after the fifth act")
	await leave_game()


# --- game 09: Bomb Maze ------------------------------------------------------

func _test_bomb() -> void:
	section("Game 09: Bomb Maze")
	const ID := "bomb_maze"
	var BL = BombLevels
	var ok := true
	var bosses := 0
	var floor_only := func(t): return t == BL.WALL
	for lv in range(1, 76):
		var d: Dictionary = BL.build(lv)
		if GridKit.at(d.grid, d.exit) != BL.CRATE:
			ok = false
		if not GridKit.bfs(d.grid, BL.START, floor_only).dist.has(d.exit):
			ok = false
		for c in [BL.START, BL.START + Vector2i.RIGHT, BL.START + Vector2i.DOWN]:
			if GridKit.at(d.grid, c) != BL.FLOOR:
				ok = false
		if d.enemies.any(func(e): return e.kind == "boss"):
			bosses += 1
	check(ok, "all 75 levels: exit hidden under a crate and reachable, start corner clear")
	# A bomb dropped at the start (any range) must leave a reachable safe cell.
	var safe_ok := true
	for lv in range(1, 76):
		var d2: Dictionary = BL.build(lv)
		var r2: Dictionary = GridKit.bfs(d2.grid, BL.START, func(t): return t != BL.FLOOR)
		var found := false
		for c in r2.dist:
			if c.x != BL.START.x and c.y != BL.START.y and r2.dist[c] <= 4:
				found = true
		safe_ok = safe_ok and found
	check(safe_ok, "every level: the first bomb at the start has an off-axis escape within 4 steps")
	check(bosses == 5, "boss every 15 levels (%d)" % bosses)
	check(BL.build(70).enemies.size() > BL.build(1).enemies.size(), "enemy count grows")

	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	check_buttons_wired(hub, "bomb hub")
	var g = await start_game(ID, "test")
	g.invuln = 0.0
	g._stick.set_direction(Vector2i.RIGHT)
	await until(func(): return g.player.cell.x >= 3, 2.0)
	g._stick.set_direction(Vector2i.ZERO)
	await wait(0.4)
	check(g.player.cell == Vector2i(3, 1) and not g.player.moving, "joystick walks; releasing stops at the next cell")
	check(not g._player_can_enter(Vector2i(4, 1)), "crates block movement")
	g._bomb_btn.pressed.emit()
	check(g.bombs.size() == 1 and g.bombs[0].cell == Vector2i(3, 1), "bomb button drops a bomb")
	g._bomb_btn.pressed.emit()
	check(g.bombs.size() == 1, "bomb limit respected")
	check(g.blast_cells(g.bombs[0]).has(Vector2i(4, 1)) and not g.blast_cells(g.bombs[0]).has(Vector2i(5, 1)), "blast preview stops at the first crate")
	check(not g.blast_cells(g.bombs[0]).has(Vector2i(3, 0)), "blasts stop at stone walls")
	# Walk off the bomb, then away from the blast
	g._on_swipe(Vector2i.LEFT)
	await until(func(): return g.player.cell.x <= 1, 2.0)
	g._on_swipe(Vector2i.DOWN)
	await until(func(): return g.player.cell.y >= 3, 2.0)
	await wait(0.2)
	await shot("bomb_01_fuse")
	await until(func(): return g.bombs.is_empty(), 3.0)
	check(GridKit.at(g.grid, Vector2i(4, 1)) == BL.FLOOR and GridKit.at(g.grid, Vector2i(3, 3)) == BL.FLOOR and g.crates_broken == 2, "the blast breaks crates in both arms of the cross")
	check(g.lives == 3, "player out of range is unharmed")
	await until(func(): return g.items.has(Vector2i(4, 1)), 1.5)
	check(g.items.get(Vector2i(4, 1), "") == "range", "crate revealed a hidden power-up")
	# Chain reaction
	g.bombs.append({"cell": Vector2i(7, 5), "fuse": 0.01, "range": 2, "owner_inside": false})
	g.bombs.append({"cell": Vector2i(9, 5), "fuse": 9.0, "range": 2, "owner_inside": false})
	await until(func(): return g.bombs.is_empty(), 2.0)
	check(g.bombs.is_empty() and Achievements.stat(ID, "best_chain") >= 2, "blasts chain into other bombs")
	# Damage + invulnerability
	g.invuln = 0.0
	g.shield_t = 0.0
	var l0: int = g.lives
	g.flames[Vector2i(roundi(g.player.pos.x), roundi(g.player.pos.y))] = 0.5
	await wait(0.1)
	check(g.lives == l0 - 1 and g.invuln > 0.0, "standing in a blast costs a life, then brief invulnerability")
	g.flames[Vector2i(roundi(g.player.pos.x), roundi(g.player.pos.y))] = 0.5
	await wait(0.1)
	check(g.lives == l0 - 1, "no double damage while invulnerable")
	# Enemies die in blasts; exit opens when all are gone
	if g.enemies.is_empty():
		g.enemies.append({"m": GridKit.Mover.new(Vector2i(11, 5)), "kind": "wanderer", "hp": 1, "hit_t": 0.0, "think": 0.0})
	var e: Dictionary = g.enemies[0]
	g.flames[Vector2i(roundi(e.m.pos.x), roundi(e.m.pos.y))] = 0.5
	await until(func(): return g.enemies.is_empty(), 1.0)
	check(g.enemies.is_empty() and g.score > 0, "enemy popped by a blast")
	g._break_crate(g.exit_cell)
	check(g.exit_revealed, "exit revealed from its crate")
	await wait(0.3)
	await shot("bomb_02_exit")
	g.invuln = 99.0
	g.player.place(g.exit_cell + Vector2i.LEFT)
	g._on_swipe(Vector2i.RIGHT)
	await until(func(): return g.state == BaseGame.State.OVER, 2.0)
	check(g.state == BaseGame.State.OVER, "walking onto the open exit completes the level")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 1})
	await wait(0.5)
	await shot("bomb_03_level1")
	g.invuln = 99.0
	g.enemies.clear()
	g._break_crate(g.exit_cell)
	g.player.place(g.exit_cell)
	g.player.update(0.0, g._player_can_enter)
	g._level_clear()
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(ID, 2), "clearing level 1 unlocks level 2")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 15})
	check(g.enemies.any(func(x): return x.kind == "boss"), "level 15 has a boss")
	var boss: Dictionary = g.enemies.filter(func(x): return x.kind == "boss")[0]
	for k in 6:
		boss.hit_t = 0.0
		g.flames[Vector2i(roundi(boss.m.pos.x), roundi(boss.m.pos.y))] = 0.3
		await wait(0.05)
		g.flames.clear()
	check(not g.enemies.has(boss) and Achievements.stat(ID, "bosses") >= 1, "boss takes 6 blasts to defeat")
	await leave_game()

	g = await start_game(ID, "endless")
	g.max_bombs = 3
	g.enemies.clear()
	g._break_crate(g.exit_cell)
	g._level_clear()
	check(g.level_n == 2 and g.max_bombs == 3 and g.state == BaseGame.State.PLAYING, "endless continues with power-ups kept")
	await leave_game()


# --- game 10: Gold Escape ----------------------------------------------------

func _test_gold() -> void:
	section("Game 10: Gold Escape")
	const ID := "gold_escape"
	var GL = GoldLevels
	var ok := true
	var spikes_ok := true
	var traps := 0
	for lv in range(1, 76):
		var d: Dictionary = GL.build(lv)
		var r: Dictionary = GL.reach(d.grid, d.start)
		if not r.dist.has(d.exit) or d.gold.is_empty():
			ok = false
		for gc in d.gold:
			if not r.dist.has(gc):
				ok = false
		if not GL._spikes_avoidable(d.grid, d.start, d.exit, d.gold):
			spikes_ok = false
		for row in d.grid:
			for t in row:
				if t == GL.CRUMBLE or t == GL.SPIKES:
					traps += 1
	check(ok, "all 75 levels: every gold pile and the door reachable under the movement rules")
	check(spikes_ok, "spikes are always avoidable")
	check(traps > 30, "levels contain traps (%d)" % traps)
	check(GL.build(33).grid == GL.build(33).grid, "levels are deterministic")
	check(GL.build(70).guards.size() > GL.build(1).guards.size(), "more guards later")

	var hub := await goto_and_wait("res://framework/ui/screens/game_hub.gd", {"game_id": ID})
	check_buttons_wired(hub, "gold hub")
	var g = await start_game(ID, "test")
	var guard: Dictionary = g.guards[0]
	g.invuln = 99.0
	g._stick.set_direction(Vector2i.RIGHT)
	await until(func(): return g.gold.size() == 1, 3.0)
	check(g.gold.size() == 1 and g.score >= 100, "running over gold collects it")
	await until(func(): return g.player.cell.x == 12, 4.0)
	g._stick.set_direction(Vector2i.UP)
	await until(func(): return g.player.cell.y == 10, 3.0)
	check(g.player.cell == Vector2i(12, 10), "climbs the ladder to the upper floor")
	g._stick.set_direction(Vector2i.LEFT)
	await until(func(): return g.player.cell.x <= 9, 3.0)
	g._stick.set_direction(Vector2i.ZERO)
	await wait(0.3)
	check(g.state == BaseGame.State.PLAYING, "locked door doesn't end the level while gold remains")
	# Dig and gem
	g.player = g._actor(Vector2i(6, 10), g.RUN_SPEED)
	g.player.facing = -1
	g.dig()
	check(g.holes.has(Vector2i(5, 11)) and GridKit.at(g.grid, Vector2i(5, 11)) == GL.EMPTY, "digging opens a hole in the brick in front")
	check(g.loose_gems.has(Vector2i(5, 11)), "a hidden gem is revealed by digging")
	g.player.facing = 1
	g.dig()
	check(GridKit.at(g.grid, Vector2i(7, 11)) == GL.EMPTY, "can dig on either side")
	g.holes[Vector2i(7, 11)] = 0.05
	await wait(0.2)
	check(GridKit.at(g.grid, Vector2i(7, 11)) == GL.BRICK, "holes refill")
	await wait(0.2)
	await shot("gold_01_dig")
	# Guard AI chases, falls into a hole and gets stuck
	guard.cell = Vector2i(1, 10)
	guard.pos = Vector2(1, 10)
	guard.target = guard.cell
	g.player = g._actor(Vector2i(8, 10), g.RUN_SPEED)
	g.holes.erase(Vector2i(5, 11))
	GridKit.set_tile(g.grid, Vector2i(5, 11), GL.BRICK)
	GridKit.set_tile(g.grid, Vector2i(3, 11), GL.EMPTY)
	g.holes[Vector2i(3, 11)] = 6.0
	await until(func(): return guard.stuck > 0.0, 4.0)
	check(guard.stuck > 0.0 and guard.cell == Vector2i(3, 11), "guard chases the player and falls into the hole")
	check(GL.supported(g.grid, Vector2i(3, 10), g._guard_floor()), "a trapped guard is safe to walk over")
	var s0: int = g.score
	g.holes[Vector2i(3, 11)] = 0.05
	await wait(0.2)
	check(g.score > s0 and guard.cell.y < 6 and guard.stuck <= 0.0, "hole refilling on a guard buries it (bonus, drops back in from the top)")
	# Collect last gold and exit
	g.player = g._actor(Vector2i(4, 10), g.RUN_SPEED)
	guard.cell = Vector2i(13, 0)
	guard.pos = Vector2(13, 0)
	guard.target = guard.cell
	g._stick.set_direction(Vector2i.LEFT)
	await until(func(): return g.gold.is_empty(), 2.0)
	check(g.gold.is_empty(), "all gold collected unlocks the door")
	g._stick.set_direction(Vector2i.RIGHT)
	await until(func(): return g.state == BaseGame.State.OVER, 4.0)
	check(g.state == BaseGame.State.OVER, "reaching the open door escapes")
	await leave_game()

	# Hazards: crumble, spikes, caught
	g = await start_game(ID, "test")
	g.invuln = 0.0
	g.guards.clear()
	GridKit.set_tile(g.grid, Vector2i(2, 13), GL.CRUMBLE)
	g._on_player_cell(Vector2i(2, 12))
	await wait(0.6)
	check(GridKit.at(g.grid, Vector2i(2, 13)) == GL.EMPTY, "cracked bricks crumble after you step on them")
	g.crumbling[Vector2i(2, 13)].t = 0.01
	g.player = g._actor(Vector2i(6, 12), g.RUN_SPEED)
	await wait(0.1)
	check(GridKit.at(g.grid, Vector2i(2, 13)) == GL.CRUMBLE, "...and come back later")
	var l0: int = g.lives
	GridKit.set_tile(g.grid, Vector2i(7, 12), GL.SPIKES)
	g.player = g._actor(Vector2i(6, 12), g.RUN_SPEED)
	g._stick.set_direction(Vector2i.RIGHT)
	await until(func(): return g.lives < l0, 2.0)
	g._stick.set_direction(Vector2i.ZERO)
	check(g.lives == l0 - 1, "spikes cost a life")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 1})
	await wait(0.4)
	await shot("gold_02_level1")
	g.invuln = 99.0
	g.gold.clear()
	g.player = g._actor(g.data.exit, g.RUN_SPEED)
	g._on_player_cell(g.data.exit)
	await until(func(): return Router.top_modal() is GameOverModal, 3.0)
	check(Progression.is_unlocked(ID, 2), "escaping level 1 unlocks level 2")
	await leave_game()

	g = await start_game(ID, "levels", {"level": 50})
	check(g._world.name == "Lava mine" and g.guards.size() >= 4, "later worlds: themes and more guards")
	await wait(0.4)
	await shot("gold_03_lava")
	await leave_game()

	g = await start_game(ID, "time")
	var t0: float = g.time_left
	g.gold.clear()
	g.invuln = 99.0
	g._on_player_cell(g.data.exit)
	check(g.levels_cleared == 1 and g.time_left > t0 and g.state == BaseGame.State.PLAYING, "timer challenge: exit adds time, next level loads")
	await leave_game()
