extends Node
## Global online leaderboards (autoload "GlobalBoards").
##
## The boards live on the Baniantree account (games.baniantreee.com, Firestore)
## and are defined there in src/data/boards.json; BOARDS below mirrors the ra-*
## entries (same ids, caps and periods). Games don't call this directly:
## BaseGame.end_game() calls report_run(), and the hub / game-over card open
## LeaderboardScreen, which calls top().
##
## Web build: the exported page loads the Baniantree SDK and a tiny shim
## (window.raBoards, see head_include in export_presets.cfg); JsBridge talks to
## it through JavaScriptBridge. Android and desktop have no SDK, so they keep
## local bests only and the screen says online boards are on the web version.
## Tests swap `bridge` for a fake.
##
## Only fair runs are posted: the board's own mode, Normal difficulty (Daily is
## always Normal), scores the run recorded (no practice, editor, ghost races or
## two-player), full game speed (the Assist slow-down setting doesn't count),
## and a score inside the board's cap.

signal posted(board: String, result: Dictionary)

const WEB_URL := "retro-arcade-studio.vercel.app"
const SITE_URL := "games.baniantreee.com/leaderboards"
const TIMEOUT := 15.0
const MAX_PENDING := 30
const ALL := ["all", "week", "day"]
const DAY := ["day"]
const WEEK := ["week"]
## Replies that mean "try again later"; anything else on an optional board is dropped.
const TRANSIENT := ["offline", "no-sdk", "timeout"]

## id: {game, mode, title, sub, max, periods}. min is 1 for every board (a 0 isn't posted).
## Keep in step with baniantree-games src/data/boards.json (tests check the ids and caps).
const BOARDS := {
	"ra-snake-classic": {"game": "snake_evolution", "mode": "classic", "title": "Classic", "sub": "Best Classic run on Normal", "max": 30000, "periods": ALL},
	"ra-snake-time": {"game": "snake_evolution", "mode": "time", "title": "Time challenge", "sub": "Best 60-second run on Normal", "max": 15000, "periods": ALL},
	"ra-block-classic": {"game": "block_master", "mode": "classic", "title": "Classic", "sub": "Best endless Classic game on Normal", "max": 5000000, "periods": ALL},
	"ra-block-time": {"game": "block_master", "mode": "time", "title": "Time challenge", "sub": "Best 2-minute game on Normal", "max": 200000, "periods": ALL},
	"ra-block-daily": {"game": "block_master", "mode": "daily", "title": "Daily puzzle", "sub": "Best score on today's seeded board", "max": 5000000, "periods": DAY},
	# Weekly Cup (games/block_master/block_cup.gd). "optional": registered on the Baniantree side
	# separately; until it exists, failed posts are dropped quietly and the local best still shows.
	"ra-block-cup": {"game": "block_master", "mode": "cup", "title": "Weekly Cup", "sub": "Best of 3 attempts on this week's pieces", "max": 5000000, "periods": WEEK, "optional": true},
	"ra-brick-endless": {"game": "brick_breaker", "mode": "endless", "title": "Endless", "sub": "Best Endless run on Normal", "max": 1000000, "periods": ALL},
	"ra-brick-daily": {"game": "brick_breaker", "mode": "daily", "title": "Daily wall", "sub": "Best score on today's wall", "max": 15000, "periods": DAY},
	"ra-highway-daily": {"game": "retro_highway", "mode": "daily", "title": "Daily drive", "sub": "Best score on today's road, stock car and no upgrades", "max": 500000, "periods": DAY},
	"ra-balloon-daily": {"game": "balloon_pop", "mode": "daily", "title": "Daily flight", "sub": "Best score on today's sky, classic balloon", "max": 500000, "periods": DAY},
	"ra-maze-daily": {"game": "maze_runner", "mode": "daily", "title": "Daily maze", "sub": "Best score in today's maze, Scout runner", "max": 30000, "periods": DAY},
	# Tank Cup (games/tank_battle/tank_cup.gd), optional like ra-block-cup. Points: kills + wave
	# bonuses + win bonus; the most any week allows is under 100,000 (tests check every week of 2 years).
	"ra-tank-cup": {"game": "tank_battle", "mode": "cup", "title": "Tank Cup", "sub": "Best of 3 attempts on this week's arena and waves", "max": 100000, "periods": WEEK, "optional": true},
	"ra-tank-daily": {"game": "tank_battle", "mode": "daily", "title": "Daily stage", "sub": "Best score on today's stage, starter tank and no upgrades", "max": 20000, "periods": DAY},
	"ra-circus-daily": {"game": "circus_jump", "mode": "daily", "title": "Daily act", "sub": "Best score in today's act (no camp perks)", "max": 10000, "periods": DAY},
	"ra-bomb-daily": {"game": "bomb_maze", "mode": "daily", "title": "Daily level", "sub": "Best score on today's level, no upgrades", "max": 30000, "periods": DAY},
	"ra-bomb-battle": {"game": "bomb_maze", "mode": "battle", "title": "Battle", "sub": "Best Battle score vs CPU bombers on Normal", "max": 15000, "periods": ALL},
	"ra-gold-time": {"game": "gold_escape", "mode": "time", "title": "Timer challenge", "sub": "Best Timer challenge run on Normal", "max": 300000, "periods": ALL},
	"ra-gold-daily": {"game": "gold_escape", "mode": "daily", "title": "Daily level", "sub": "Best score on today's level", "max": 50000, "periods": DAY},
}


## Talks to window.raBoards in the exported web page.
class JsBridge:
	extends RefCounted
	var _shim = null
	var _cbs := {}
	var _n := 0

	func _init() -> void:
		if OS.has_feature("web"):
			_shim = JavaScriptBridge.get_interface("raBoards")

	## True when the page has the shim and the SDK hasn't failed to load.
	func available() -> bool:
		return _shim != null and str(_shim.state()) != "failed"

	func request(op: String, args: Dictionary, done: Callable) -> void:
		if _shim == null:
			done.call({"online": false, "reason": "no-sdk"})
			return
		_n += 1
		var id := _n
		var cb := JavaScriptBridge.create_callback(func(a: Array):
			_drop.call_deferred(id)   # keep the JS callback alive until it has returned
			var r = JSON.parse_string(str(a[0])) if a.size() > 0 else null
			done.call(r if r is Dictionary else {"online": false, "reason": "bad-reply"}))
		_cbs[id] = cb
		_shim.request(op, JSON.stringify(args), cb)

	func _drop(id: int) -> void:
		_cbs.erase(id)


## Any object with available() -> bool and request(op, args, done: Callable).
var bridge = null
## True in the web build (tests flip it): there a missing SDK means "offline", elsewhere "web only".
var web := OS.has_feature("web")
## Seconds before a request counts as offline (tests shorten it).
var timeout := TIMEOUT
var _d: Dictionary
var _seq := 0
var _answers := {}   # seq -> online answer, for the last few posts


func _ready() -> void:
	bridge = JsBridge.new()
	_bind()
	SaveManager.reset_done.connect(_bind)
	if OS.has_feature("web") and OS.is_debug_build():
		_debug_hook()


## Debug web builds only (end-to-end checks against the emulator): from the browser console,
## raBoardsDebug.run('submit', board, value, date) or raBoardsDebug.run('top', board, period)
## goes through this service; the answer lands in raBoardsDebug.last (JSON).
var _debug_cb = null
func _debug_hook() -> void:
	JavaScriptBridge.eval("window.raBoardsDebug = { last: null, runs: 0 };", true)
	var w = JavaScriptBridge.get_interface("raBoardsDebug")
	_debug_cb = JavaScriptBridge.create_callback(func(a: Array):
		var keep := func(r): w.last = JSON.stringify(r)
		w.runs = int(w.runs) + 1
		if str(a[0]) == "submit":
			keep.call(submit(str(a[1]), int(a[2]), str(a[3]) if a.size() > 3 and a[3] != null else "", keep))
		else:
			top(str(a[1]), str(a[2]), keep))
	w.run = _debug_cb


func _bind() -> void:
	_d = SaveManager.section("global_boards")
	if not _d.has("best"):
		_d["best"] = {}
	if not _d.has("pending"):
		_d["pending"] = []


# --- boards ------------------------------------------------------------------

func board(id: String) -> Dictionary:
	return BOARDS.get(id, {})


## Board ids for a game, in table order.
func boards_for(game_id: String) -> Array:
	var out := []
	for id in BOARDS:
		if BOARDS[id].game == game_id:
			out.append(id)
	return out


## A board registered on the Baniantree side after this build shipped: it may not exist yet.
func is_optional(id: String) -> bool:
	return bool(board(id).get("optional", false))


## True when a failed reply on this board should stay quiet (board not there yet).
func quiet_failure(id: String, r: Dictionary) -> bool:
	return is_optional(id) and not bool(r.get("online", false)) and not str(r.get("reason", "")) in TRANSIENT


func has_boards(game_id: String) -> bool:
	return not boards_for(game_id).is_empty()


## The board a finished run may post to, or "" with the reason in why[0].
func board_for_run(game_id: String, mode: String, difficulty: String, recorded: bool, why := [""]) -> String:
	var id := ""
	for b in boards_for(game_id):
		if BOARDS[b].mode == mode:
			id = b
	if id == "":
		why[0] = "no-board"
		return ""
	if not recorded:
		why[0] = "not-recorded"
		return ""
	if mode != "daily" and difficulty != "normal":
		why[0] = "difficulty"
		return ""
	if float(Settings.get_value("game_speed")) < 1.0:
		why[0] = "assist"
		return ""
	return id


func value_ok(id: String, value: int) -> bool:
	var b := board(id)
	return not b.is_empty() and value >= 1 and value <= int(b.max)


## True when online boards can work here (the web build with the SDK loaded or loading).
func online_capable() -> bool:
	return bridge != null and bridge.available()


# --- posting -----------------------------------------------------------------

## Called by BaseGame.end_game(). Returns {board, posted, reason}: posted means
## the score was sent (or queued) for that board; the online answer arrives later
## through the `posted` signal.
func report_run(g) -> Dictionary:
	var why := [""]
	var id := board_for_run(g.game_id, g.mode, g.difficulty, g.record_score and not g.two_player, why)
	if id == "":
		return {"board": "", "posted": false, "reason": why[0]}
	var date := Daily.today() if g.mode == "daily" else ""
	# A game may post a different value than this run's score (the Weekly Cup posts its best attempt).
	var value := int(g.board_value()) if g.has_method("board_value") else int(g.score)
	return submit(id, value, date)


## Posts a score (kept as a local best too). date pins a daily board's day.
func submit(id: String, value: int, date := "", done := Callable()) -> Dictionary:
	if not value_ok(id, value):
		return {"board": id, "posted": false, "reason": "out-of-range" if BOARDS.has(id) else "unknown-board"}
	var best := _remember(id, value, date)
	if not online_capable():
		if web:   # the SDK didn't load (offline or blocked): try again next time
			_queue(id, value, date)
			return {"board": id, "posted": false, "reason": "no-sdk", "local_best": best}
		return {"board": id, "posted": false, "reason": "offline-platform", "local_best": best}
	_seq += 1
	var seq := _seq
	_send(id, value, date, done, seq)
	return {"board": id, "posted": true, "reason": "", "local_best": best, "seq": seq}


## The online answer to a post (by the seq submit() returned), or {} while it's on its way.
func answer(seq: int) -> Dictionary:
	return _answers.get(seq, {})


func _send(id: String, value: int, date: String, done := Callable(), seq := 0) -> void:
	var args := {"board": id, "value": value}
	if date != "":
		args["date"] = date
	_call("submit", args, func(r: Dictionary):
		if not bool(r.get("online", false)) and r.get("reason", "") != "out-of-range" and r.get("reason", "") != "unknown-board" \
				and not (is_optional(id) and not str(r.get("reason", "")) in TRANSIENT):
			_queue(id, value, date)
		elif bool(r.get("online", false)):
			_flush()
		if seq > 0:
			_answers[seq] = r
			_answers.erase(seq - 20)
		posted.emit(id, r)
		if done.is_valid():
			done.call(r))


## Offline posts are kept (best per board and day) and sent once a request gets through.
func _queue(id: String, value: int, date: String) -> void:
	var p: Array = _d["pending"]
	for e in p:
		if e.b == id and str(e.get("d", "")) == date:
			e.v = maxi(int(e.v), value)
			SaveManager.mark_dirty()
			return
	p.append({"b": id, "v": value, "d": date})
	while p.size() > MAX_PENDING:
		p.pop_front()
	SaveManager.mark_dirty()


func pending() -> Array:
	return _d["pending"]


func _flush() -> void:
	var p: Array = _d["pending"].duplicate()
	_d["pending"].clear()
	SaveManager.mark_dirty()
	var today := _day_index(Daily.today())
	for e in p:
		var d := str(e.get("d", ""))
		if d != "" and _day_index(d) < today - 1:
			continue   # the rules only take yesterday's daily or newer
		_send(str(e.b), int(e.v), d)


# --- reading -----------------------------------------------------------------

## Top scores for a board and period ("all" | "week" | "day"). done gets
## {online, board, period, entries: [{rank, name, value, mine}], me: {rank, value} | null, local, note}.
func top(id: String, period: String, done: Callable, limit := 25) -> void:
	var b := board(id)
	if b.is_empty():
		done.call(_offline(id, period, "Unknown board."))
		return
	if not period in b.periods:
		period = b.periods[0]
	if not online_capable():
		done.call(_offline(id, period, "", not web))
		return
	var args := {"board": id, "period": period, "limit": limit}
	if b.mode == "daily":
		args["date"] = Daily.today()
	_call("top", args, func(r: Dictionary):
		if not bool(r.get("online", false)):
			var note := str(r.get("note", "")) if r.get("note") != null else ""
			if note == "" and quiet_failure(id, r):
				note = tr("This board opens soon. Your best on this device is below.")
			done.call(_offline(id, period, note))
			return
		if not _d["pending"].is_empty():
			_flush()
		var rows: Array = []
		for e in r.get("entries", []):
			if e is Dictionary:
				rows.append({"rank": int(e.get("rank", 0)), "name": str(e.get("name", "Player")), "value": int(e.get("value", 0)), "mine": bool(e.get("mine", false))})
		var me = r.get("me")
		done.call({"online": true, "board": id, "period": period, "entries": rows,
			"me": {"rank": int(me.get("rank", 0)), "value": int(me.get("value", 0))} if me is Dictionary else null,
			"local": local_best(id, period), "note": ""}))


func _offline(id: String, period: String, note: String, platform := false) -> Dictionary:
	if note == "":
		note = (tr("Online boards are on the web version (%s). Your best on this device is below.") % WEB_URL) if platform \
			else tr("You're offline, so this shows your best on this device. It will count once you're back online.")
	return {"online": false, "board": id, "period": period, "entries": [], "me": null,
		"local": local_best(id, period), "note": note, "platform": platform}


## One request with our own timeout, so a stuck page never leaves the UI waiting.
func _call(op: String, args: Dictionary, done: Callable) -> void:
	var fired := [false]
	var finish := func(r):
		if fired[0]:
			return
		fired[0] = true
		done.call(r if r is Dictionary else {"online": false, "reason": "bad-reply"})
	if is_inside_tree():
		get_tree().create_timer(timeout, true, false, true).timeout.connect(func(): finish.call({"online": false, "reason": "timeout"}))
	bridge.request(op, args, finish)


# --- local bests ---------------------------------------------------------------

func _day_index(date: String) -> int:
	return int(floor(Time.get_unix_time_from_datetime_string(date) / 86400.0))


func _period_key(period: String, date: String) -> String:
	if period == "all":
		return "all"
	var d := _day_index(date if date != "" else Time.get_date_string_from_system())
	return ("d%d" % d) if period == "day" else ("w%d" % int(floor((d + 3) / 7.0)))


## Keeps the best per board and period on this device. Returns true for a new all-time
## (or, on day-only boards, today's) best.
func _remember(id: String, value: int, date: String) -> bool:
	var b := board(id)
	var all: Dictionary = _d["best"]
	if not all.has(id):
		all[id] = {}
	var x: Dictionary = all[id]
	var is_best := false
	for p in b.periods:
		var k := _period_key(p, date)
		var cur: Dictionary = x.get(p, {})
		if str(cur.get("k", "")) != k or value > int(cur.get("v", 0)):
			x[p] = {"k": k, "v": value}
			if p == b.periods[0]:
				is_best = true
	SaveManager.mark_dirty()
	return is_best


## This device's best on a board for a period (today / this week / all time), or 0.
func local_best(id: String, period: String) -> int:
	var b := board(id)
	if b.is_empty():
		return 0
	var cur: Dictionary = _d["best"].get(id, {}).get(period, {})
	var date := Daily.today() if b.mode == "daily" else ""
	if cur.is_empty() or str(cur.get("k", "")) != _period_key(period, date):
		return 0
	return int(cur.get("v", 0))
