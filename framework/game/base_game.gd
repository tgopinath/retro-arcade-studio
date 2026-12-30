class_name BaseGame
extends Node2D
## Base class for every game. Owns the run lifecycle so games only write
## gameplay:
##
##   tutorial (first run) -> countdown -> PLAYING -> (PAUSED <-> PLAYING) -> OVER
##
## Override the virtual hooks below. Call add_score(), end_game() or
## complete_level() from gameplay. Scoring, coins, high scores, achievements
## (stats: games_played, best_score, total_score), daily challenge payout,
## Android pause/back handling, orientation and the assist speed setting are
## handled here.

signal state_changed(state: State)

enum State { INTRO, COUNTDOWN, PLAYING, PAUSED, OVER }

var game: GameDescriptor
var game_id := ""
var mode := ""
var level := 0
var seed_value := 0
var rng := RandomNumberGenerator.new()
var state := State.INTRO
var score := 0
## "easy" | "normal" | "hard" (see Difficulty). Daily and two-player runs are always "normal".
var difficulty := "normal"
## True in local two-player modes (descriptor mode entry with "players": 2).
var two_player := false
## Two-player matches and practice runs don't go into the high-score tables.
var record_score := true
var bonus_coins := 0          # extra coins collected in-game (on top of score conversion)
var run_time := 0.0
var hud: GameHUD
var fx: ParticlePool
var input: SwipeInput
var view_size := Vector2(720, 1280)
var countdown_from := 3
## Auto-pause when the app loses focus/backgrounds. The test harness turns it
## off while a desktop window may lose focus mid-test.
static var pause_on_focus_loss := true
var _shake := 0.0
var _base_pos := Vector2.ZERO


# --- Virtual hooks ---------------------------------------------------------

func _game_setup() -> void: pass               ## build the world once
func _game_reset() -> void: pass               ## reset state for a new run
func _game_start() -> void: pass               ## first frame of play
func _game_update(_delta: float) -> void: pass ## per frame while PLAYING
func _on_resize() -> void: pass                ## viewport size changed
func _game_paused(_paused: bool) -> void: pass
## Extra lines for the game-over card: [[label, value], ...]
func _result_lines() -> Array: return []
## Per-run stats reported to Missions at game over (score is added automatically).
func _run_stats() -> Dictionary: return {}


# --- Lifecycle -------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if game_id == "":
		game_id = str(Router.params.get("game_id", ""))
	game = Games.get_game(game_id)
	assert(game != null, "BaseGame: unknown game id '%s'" % game_id)
	mode = str(Router.params.get("mode", game.modes[0].id if not game.modes.is_empty() else "classic"))
	level = int(Router.params.get("level", 0))
	two_player = int(game.mode(mode).get("players", 1)) >= 2
	if game.difficulty_modes and mode != "daily" and not two_player:
		difficulty = str(Router.params.get("difficulty", Difficulty.get_for(game_id)))
		if not difficulty in Difficulty.IDS:
			difficulty = "normal"
	if two_player or bool(game.mode(mode).get("practice", false)):
		record_score = false
	if mode == "levels" and level <= 0 and game.level_count > 0:
		level = Progression.unlocked(game_id)   # "Continue" = highest unlocked level
	seed_value = int(Router.params.get("seed", randi()))
	rng.seed = seed_value
	Router.set_orientation(game.orientation)
	view_size = get_viewport_rect().size
	get_viewport().size_changed.connect(_on_viewport_resized)

	fx = ParticlePool.new()
	add_child(fx)
	hud = GameHUD.new(self)
	add_child(hud)
	input = SwipeInput.new()
	input.blocker = hud.is_over_ui
	add_child(input)
	if not game.music.is_empty():
		Audio.play_music(game.music)

	_game_setup()
	_game_reset()
	if TutorialModal.seen(game_id):
		_begin_countdown()
	else:
		var tut := TutorialModal.create(game, true)
		tut.on_back = func(): quit_to_menu()
		tut.finished.connect(_begin_countdown)
		Router.push_modal(tut)
	Analytics.track("game_start", {"game": game_id, "mode": mode, "level": level})


func _begin_countdown() -> void:
	_set_state(State.COUNTDOWN)
	if countdown_from <= 0:
		_start_playing()
	else:
		hud.countdown(countdown_from, _start_playing)


func _start_playing() -> void:
	if state == State.OVER or state == State.PAUSED:
		return
	var first := run_time == 0.0
	_set_state(State.PLAYING)
	Monetization.gameplay_active = true
	Engine.time_scale = float(Settings.get_value("game_speed"))
	if first:
		_game_start()


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 40.0)
		position = _base_pos + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		if _shake == 0.0:
			position = _base_pos
	if state == State.PLAYING:
		run_time += delta
		_game_update(delta)


func _set_state(s: State) -> void:
	state = s
	_power_owner = self
	_set_power_mode(s == State.PLAYING or s == State.COUNTDOWN)
	state_changed.emit(s)


## Battery: during play render every frame (capped at 60) and keep the screen
## on. Everywhere else (pause, game over, menus) only redraw when something
## changes and let the screen sleep normally.
## The run that last changed the power mode. On "Play again" the new run
## starts before the old one leaves the tree, so only the owner may reset it.
static var _power_owner: BaseGame = null


static func _set_power_mode(active: bool) -> void:
	OS.low_processor_usage_mode = not active
	DisplayServer.screen_set_keep_on(active)


func is_playing() -> bool:
	return state == State.PLAYING


## Score bucket used for high scores (levels share one table). Normal keeps
## the plain mode name so older saves stay valid; Easy/Hard get "mode@easy".
func mode_key() -> String:
	return Difficulty.score_key(mode, difficulty)


## Picks a tuning value by difficulty: diff(easy, normal, hard).
func diff(easy, normal, hard):
	return Difficulty.pick(difficulty, easy, normal, hard)


# --- Scoring ---------------------------------------------------------------

func add_score(points: int, at := Vector2.INF, col := Tokens.ACCENT) -> void:
	if state == State.OVER:
		return
	score = maxi(0, score + points)
	hud.set_score(score)
	if at != Vector2.INF and points != 0:
		fx.float_text(at, ("+%d" % points) if points > 0 else str(points), col)


func add_bonus_coins(n: int, at := Vector2.INF) -> void:
	bonus_coins += n
	Audio.play_varied("coin")
	if at != Vector2.INF:
		fx.float_text(at, "+%d ¢" % n, Tokens.ACCENT, 30)


## Ends the run and shows the game-over card.
## extra: {title, won, stars, next_level, lines}
func end_game(extra: Dictionary = {}) -> void:
	if state == State.OVER:
		return
	_set_state(State.OVER)
	Monetization.gameplay_active = false
	Engine.time_scale = 1.0
	var coins := int(round((score / maxi(1, game.coins_per_points)) * float(Difficulty.COIN_MULT.get(difficulty, 1.0)))) + bonus_coins
	Economy.add_coins(coins, "run:" + game_id)
	var sub := {"is_best": false, "previous_best": Scores.best(game_id, mode_key())}
	if record_score:
		sub = Scores.submit(game_id, mode_key(), score)
		Achievements.add_stat(game_id, "total_score", score)
		Achievements.set_stat_max(game_id, "best_score", score)
	Achievements.add_stat(game_id, "games_played")
	# Global online boards: only fair runs of a board's own mode go up (see GlobalBoards).
	var online := GlobalBoards.report_run(self)
	var result := {
		"title": extra.get("title", "Game over"),
		"score": score, "best": max(score, sub.previous_best), "is_best": sub.is_best,
		"coins": coins, "lines": _result_lines() + extra.get("lines", []),
	}
	if difficulty != "normal":
		result.lines.push_front(["Difficulty", Difficulty.label(difficulty)])
	if record_score or two_player:
		var ev := Seasons.report(game_id, score)
		if not ev.is_empty():
			result.lines.append([tr("%s points") % tr(str(ev.event.title)), "+%d" % int(ev.added)])
			for c in ev.paid:
				result.lines.append(["Event reward", "+%d" % int(c)])
				coins += int(c)
			result["coins"] = coins
	if online.board != "":
		result["board"] = online.board
		result["board_posted"] = online.posted
		result["board_seq"] = int(online.get("seq", 0))
		result["board_reason"] = str(online.get("reason", ""))
	for k in ["won", "stars", "next_level", "buttons", "again_text"]:
		if extra.has(k):
			result[k] = extra[k]
	var run := _run_stats()
	run["score"] = score
	for m in Missions.report_run(game_id, run):
		result.lines.append(["Mission complete", "+%d" % int(m.get("coins", 25))])
	if mode == "daily":
		var c := Daily.challenge(game_id)
		result["daily_already"] = c.done
		result["daily_target"] = c.target
		result["daily_reward"] = Daily.report(game_id, score)
	Analytics.track("game_over", {"game": game_id, "mode": mode, "score": score, "time": int(run_time)})
	Audio.play("levelup" if extra.get("won", false) else "gameover")
	UI.haptic(60)
	var t := create_tween()
	t.tween_interval(0.7)
	t.tween_callback(func(): Router.push_modal(GameOverModal.create(self, result)))


## For level-based games: records stars, unlocks the next level, ends the run.
func complete_level(stars: int, extra: Dictionary = {}) -> void:
	Progression.complete(game_id, level, stars, game.level_count)
	extra["won"] = true
	extra["stars"] = stars
	extra["title"] = extra.get("title", "Level %d clear!" % level)
	if level < game.level_count:
		extra["next_level"] = level + 1
	end_game(extra)


# --- Pause / navigation ----------------------------------------------------

func pause_game() -> void:
	if state != State.PLAYING and state != State.COUNTDOWN:
		return
	_set_state(State.PAUSED)
	hud.cancel_countdown()
	get_tree().paused = true
	Engine.time_scale = 1.0
	Monetization.gameplay_active = false
	Audio.duck(true)
	_game_paused(true)
	Router.push_modal(PauseModal.create(self))


func resume_game() -> void:
	if state != State.PAUSED:
		return
	var top := Router.top_modal()
	if top is PauseModal:
		top.close()
	Audio.duck(false)
	_set_state(State.COUNTDOWN)
	var go := func():
		if state != State.COUNTDOWN:
			return
		get_tree().paused = false
		_game_paused(false)
		_start_playing()
	if countdown_from > 0:
		hud.countdown(mini(countdown_from, 3), go)
	else:
		go.call()


func restart() -> void:
	var p := Router.params
	_leave(func(): Router.replace(game.scene, p))


func goto_level(n: int) -> void:
	var p := Router.params.duplicate()
	p["level"] = n
	_leave(func(): Router.replace(game.scene, p))


## Leaves the run for another screen (e.g. the online leaderboard); Back then returns to the hub.
func leave_to(path: String, p: Dictionary = {}) -> void:
	_leave(func(): Router.replace(path, p))


func quit_to_menu() -> void:
	_leave(func(): Router.pop())


## Natural break between runs: the only place an (optional, capped)
## interstitial may appear. Never during play.
func _leave(then: Callable) -> void:
	get_tree().paused = false
	Audio.duck(false)
	if state == State.OVER:
		Monetization.maybe_show_interstitial("after_run:" + game_id, then)
	else:
		then.call()


func _unhandled_input(e: InputEvent) -> void:
	# P on a keyboard, Start on a gamepad.
	if e.is_action_pressed("game_pause") and not e.is_echo():
		if state == State.PLAYING or state == State.COUNTDOWN:
			get_viewport().set_input_as_handled()
			pause_game()


func handle_back() -> bool:
	if state == State.PLAYING or state == State.COUNTDOWN:
		pause_game()
		return true
	return true


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if pause_on_focus_loss:
				pause_game()
			SaveManager.flush()
		NOTIFICATION_EXIT_TREE:
			if _power_owner == self or not is_instance_valid(_power_owner):
				_power_owner = null
				_set_power_mode(false)
			get_tree().paused = false
			Engine.time_scale = 1.0
			Monetization.gameplay_active = false
			Router.set_orientation("portrait")


func _on_viewport_resized() -> void:
	view_size = get_viewport_rect().size
	_on_resize()


# --- Helpers ---------------------------------------------------------------

func shake(amount := 10.0) -> void:
	if Settings.reduced_motion:
		return
	if _shake == 0.0:
		_base_pos = position
	_shake = maxf(_shake, amount)


func palette() -> Array:
	return Tokens.game_palette()


func equipped(slot: String) -> Dictionary:
	return game.equipped_item(slot)


func onscreen_controls_enabled() -> bool:
	return bool(Settings.get_value("onscreen_controls"))
