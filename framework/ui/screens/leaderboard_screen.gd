class_name LeaderboardScreen
extends Screen
## Global online leaderboard for one game: its boards (tabs), Today / This week /
## All time, the top 25 with your own row highlighted, and your rank. Offline, or
## outside the web build, it shows this device's best with a short note.
## Params: {game_id, board (optional)}.

const PATH := "res://framework/ui/screens/leaderboard_screen.gd"
const PERIOD_NAMES := {"day": "Today", "week": "This week", "all": "All time"}

var game: GameDescriptor
var board := ""
var period := ""
var _board_tabs: HFlowContainer
var _period_tabs: HBoxContainer
var _sub: Label
var _list: VBoxContainer
var _ask := 0   # ignores answers for a tab the player already left


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("Leaderboards")
	if game == null:
		return
	var ids := GlobalBoards.boards_for(game.id)
	if ids.is_empty():
		body.add_child(_message_card("No online boards for this game yet."))
		return
	board = str(Router.params.get("board", ""))
	if not board in ids:
		board = ids[0]
	_board_tabs = HFlowContainer.new()
	_board_tabs.name = "BoardTabs"
	_board_tabs.add_theme_constant_override("h_separation", 10)
	_board_tabs.add_theme_constant_override("v_separation", 10)
	for id in ids:
		var b := UIKit.button(str(GlobalBoards.board(id).title), "Button", "", _select_board.bind(id), Tokens.BUTTON_H_SM)
		b.name = "Board_" + id
		b.set_meta("board", id)
		_board_tabs.add_child(b)
	_board_tabs.visible = ids.size() > 1
	body.add_child(_board_tabs)
	_sub = UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
	_sub.name = "BoardSub"
	body.add_child(_sub)
	_period_tabs = UIKit.hbox(10)
	_period_tabs.name = "PeriodTabs"
	body.add_child(_period_tabs)
	_list = UIKit.vbox(10)
	_list.name = "Rows"
	body.add_child(_list)
	var foot := UIKit.label(tr("Every game's boards: %s") % GlobalBoards.SITE_URL, "Small", HORIZONTAL_ALIGNMENT_CENTER, true)
	foot.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
	body.add_child(foot)
	body.add_child(UIKit.spacer(12))
	_select_board(board)


func _select_board(id: String) -> void:
	board = id
	var b := GlobalBoards.board(id)
	for t in _board_tabs.get_children():
		_paint(t, t.get_meta("board") == id)
	_sub.text = tr(str(b.sub))
	for c in _period_tabs.get_children():
		c.queue_free()
	var order := ["day", "week", "all"].filter(func(p): return p in b.periods)
	for p in order:
		var t := UIKit.button(PERIOD_NAMES[p], "Button", "", _select_period.bind(p), Tokens.BUTTON_H_SM)
		t.name = "Period_" + p
		t.set_meta("period", p)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_period_tabs.add_child(t)
	_period_tabs.visible = order.size() > 1
	_select_period(period if period in order else order[0])


func _select_period(p: String) -> void:
	period = p
	for t in _period_tabs.get_children():
		if not t.is_queued_for_deletion():
			_paint(t, t.get_meta("period") == p)
	_clear()
	var loading := UIKit.label("Loading…", "Muted", HORIZONTAL_ALIGNMENT_CENTER)
	loading.name = "Loading"
	_list.add_child(loading)
	_ask += 1
	var ask := _ask
	GlobalBoards.top(board, p, func(r: Dictionary):
		if ask == _ask and is_instance_valid(_list):
			show_result(r))


func _paint(b: Node, on: bool) -> void:
	b.theme_type_variation = "SecondaryButton" if on else "Button"
	(b as ArcadeButton).face = game.color if on else Tokens.SURFACE_3


func _clear() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()


## Fills the list from a GlobalBoards.top() answer (public for tests).
func show_result(r: Dictionary) -> void:
	_clear()
	var period_name := tr(PERIOD_NAMES.get(str(r.get("period", period)), "")).to_lower()
	if not bool(r.get("online", false)):
		var card := _message_card(str(r.get("note", "")))
		card.name = "OfflineCard"
		_list.add_child(card)
		var best := int(r.get("local", 0))
		_list.add_child(_row("", tr("Your best on this device"), best, true) if best > 0 \
			else _message_card(tr("No score %s yet on this device.") % period_name))
		return
	var me = r.get("me")
	if me is Dictionary:
		var rank := _row("#%d" % int(me.rank), tr("Your rank %s") % period_name, int(me.value), true)
		rank.name = "MyRank"
		_list.add_child(rank)
	var entries: Array = r.get("entries", [])
	if entries.is_empty():
		_list.add_child(_message_card(tr("No scores %s yet. Play a round to set the first one!") % period_name))
		return
	for e in entries:
		_list.add_child(_row("#%d" % int(e.rank), str(e.name), int(e.value), bool(e.mine), int(e.rank)))
	if not me is Dictionary:
		var hint := UIKit.label(tr("Play a round to get on this board."), "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
		_list.add_child(hint)


func _row(rank_text: String, who: String, value: int, mine := false, rank := 0) -> Control:
	var card := UIKit.card("Card")
	card.name = "Row"
	if mine:
		card.name = "MineRow"
		var sb := card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if sb:
			sb.bg_color = game.color.darkened(0.45)
			sb.border_color = Tokens.ACCENT
			sb.set_border_width_all(3)
			card.add_theme_stylebox_override("panel", sb)
	var h := UIKit.hbox(14)
	if rank_text != "":
		var r := UIKit.label(rank_text, "Heading")
		r.custom_minimum_size.x = 84
		if rank >= 1 and rank <= 3:
			r.add_theme_color_override("font_color", [Tokens.ACCENT, Color("#d9e1ff"), Color("#ff9f5a")][rank - 1])
		h.add_child(r)
	var n := UIKit.label(who + ("  " + tr("(you)") if mine and rank > 0 else ""), "")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	if mine:
		n.add_theme_color_override("font_color", Tokens.ACCENT)
	h.add_child(n)
	h.add_child(UIKit.label(group(value), "Heading"))
	card.add_child(h)
	return card


func _message_card(text: String) -> Control:
	var card := UIKit.card()
	var v := UIKit.vbox(10)
	var ic := ArcadeIcon.make("medal", 64, Tokens.TEXT_MUTED)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(UIKit.label(text, "Muted", HORIZONTAL_ALIGNMENT_CENTER, true))
	card.add_child(v)
	return card


## 1234567 -> "1,234,567"
static func group(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < 0 else "") + s + out
