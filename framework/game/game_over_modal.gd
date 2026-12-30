class_name GameOverModal
extends Modal
## End-of-run summary: animated score, new-best badge, coins earned, optional
## double-coins reward, daily challenge result, level stars, and next actions.

var game: BaseGame
var result: Dictionary   # filled by BaseGame.end_game()
var _coins_label: Label
var _doubled := false


static func create(g: BaseGame, r: Dictionary) -> GameOverModal:
	var m := GameOverModal.new()
	m.game = g
	m.result = r
	m.title = r.get("title", "Game over")
	m.accent = Tokens.SUCCESS if r.get("won", false) else (g.game.color if g.game else Tokens.PRIMARY)
	m.icon = "trophy" if r.get("won", false) or r.get("is_best", false) else ""
	m.dismissable = false
	m.on_back = func(): g.quit_to_menu()
	return m


func _build() -> void:
	var score: int = result.get("score", 0)
	if game and game.game and not game.game.profile.is_empty():
		content.add_child(ProfileCard.make(game.game.id, false, true))
	if result.get("is_best", false) and score > 0:
		var b := UIKit.badge("NEW BEST!", Tokens.ACCENT)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(b)
		if not Settings.reduced_motion:
			b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
			var bt := b.create_tween().set_loops(4)
			bt.tween_property(b, "scale", Vector2(1.12, 1.12), 0.25)
			bt.tween_property(b, "scale", Vector2.ONE, 0.25)
	var score_l := UIKit.label("0", "Display", HORIZONTAL_ALIGNMENT_CENTER)
	score_l.add_theme_color_override("font_color", Tokens.ACCENT)
	score_l.add_theme_font_size_override("font_size", Tokens.fs(92))
	score_l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.1, 0.6))
	score_l.add_theme_constant_override("outline_size", 12)
	content.add_child(score_l)
	content.add_child(UIKit.label(tr("Best  %d") % int(result.get("best", 0)), "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	var tw := create_tween()
	tw.tween_method(func(v: float): score_l.text = str(int(v)), 0.0, float(score), 0.6 if not Settings.reduced_motion else 0.01)

	if result.has("stars"):
		var stars := UIKit.hbox(10)
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		for k in 3:
			var earned := k < int(result.stars)
			var st := ArcadeIcon.make("star" if earned else "star_empty", 64, Tokens.ACCENT if earned else Color(1, 1, 1, 0.3))
			stars.add_child(st)
			if earned and not Settings.reduced_motion:
				st.pivot_offset = Vector2(32, 32)
				st.scale = Vector2.ZERO
				var tw2 := st.create_tween()
				tw2.tween_interval(0.35 + k * 0.22)
				tw2.tween_callback(func(): Audio.play("coin", 1.0 + k * 0.15))
				tw2.tween_property(st, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		content.add_child(stars)

	var lines: Array = result.get("lines", [])
	if not lines.is_empty():
		var inset := UIKit.card("Inset")
		var lv := UIKit.vbox(6)
		for line in lines:
			var h := UIKit.hbox(8)
			var k := UIKit.label(str(line[0]), "Muted")
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(k)
			var v := UIKit.label(str(line[1]), "Small")
			h.add_child(v)
			lv.add_child(h)
		inset.add_child(lv)
		content.add_child(inset)

	var coins: int = result.get("coins", 0)
	var crow := UIKit.hbox(8)
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_child(ArcadeIcon.make("coin", 36, Tokens.ACCENT))
	_coins_label = UIKit.label(tr("+%d coins") % coins, "Heading")
	crow.add_child(_coins_label)
	content.add_child(crow)

	if result.has("daily_target"):
		var ok: bool = int(result.get("daily_reward", 0)) > 0
		var msg := (tr("Daily challenge complete!  +%d") % int(result.daily_reward)) if ok else \
			(tr("Daily target: %d") % int(result.daily_target)) + (tr("  (already done today)") if result.get("daily_already", false) else "")
		var dl := UIKit.label(msg, "", HORIZONTAL_ALIGNMENT_CENTER, true)
		dl.add_theme_color_override("font_color", Tokens.SUCCESS if ok else Tokens.TEXT_MUTED)
		content.add_child(dl)

	if coins > 0 and Monetization.rewarded_available():
		var dbl := UIKit.button("Double coins (optional ad)", "SecondaryButton", "ad", Callable(), Tokens.BUTTON_H_SM)
		dbl.name = "DoubleCoins"
		dbl.pressed.connect(func():
			if _doubled:
				return
			Monetization.show_rewarded("double_coins", func(ok: bool):
				if ok:
					_doubled = true
					Economy.add_coins(coins, "double_coins")
					Audio.play("coin")
					_coins_label.text = tr("+%d coins") % (coins * 2)
					dbl.queue_free()))
		content.add_child(dbl)

	if result.get("board", "") != "":
		content.add_child(_board_status())

	var acts := UIKit.vbox(12)
	if result.get("next_level", 0) > 0:
		var nx := UIKit.button("Next level", "PrimaryButton", "right", func(): game.goto_level(int(result.next_level)), Tokens.BUTTON_H, accent)
		(nx as ArcadeButton).pulse = true
		nx.name = "NextLevel"
		acts.add_child(nx)
	# Game-specific extra actions: result.buttons = [[text, icon, callable, node name], ...]
	for bt in result.get("buttons", []):
		var xb := UIKit.button(str(bt[0]), "SecondaryButton", str(bt[1]), bt[2], Tokens.BUTTON_H_SM)
		xb.name = str(bt[3]) if bt.size() > 3 else "Extra"
		acts.add_child(xb)
	if result.get("board", "") != "":
		var lb := UIKit.button("Leaderboard", "SecondaryButton", "medal", func():
			game.leave_to(LeaderboardScreen.PATH, {"game_id": game.game_id, "board": str(result.board)}), Tokens.BUTTON_H_SM)
		lb.name = "Leaderboard"
		acts.add_child(lb)
	var again := UIKit.button(str(result.get("again_text", "Retry" if result.get("won", false) else "Play again")), "PrimaryButton" if result.get("next_level", 0) == 0 else "Button", "restart", func(): game.restart(), Tokens.BUTTON_H, accent)
	again.name = "PlayAgain"
	acts.add_child(again)
	var menu := UIKit.button("Menu", "GhostButton", "home", func(): game.quit_to_menu())
	menu.name = "Menu"
	acts.add_child(menu)
	content.add_child(acts)


## One quiet line about the online board; it updates when the post is answered.
func _board_status() -> Label:
	var id := str(result.board)
	var l := UIKit.label("", "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
	l.name = "BoardStatus"
	if not result.get("board_posted", false):
		if result.get("board_reason", "") == "no-sdk":
			l.text = tr("Couldn't reach the online boards. Your score will be sent next time.")
		elif result.get("board_reason", "") == "offline-platform":
			l.text = tr("Online boards are on the web version.")
		return l
	l.text = tr("Posting to the online board…")
	var seq := int(result.get("board_seq", 0))
	var apply := func(r: Dictionary):
		if not is_instance_valid(l):
			return
		if bool(r.get("online", false)):
			var improved: Array = r.get("improved", []) if r.get("improved") is Array else []
			l.text = tr("New online best!") if bool(r.get("best", false)) or not improved.is_empty() \
				else tr("Posted. Your online best still stands.")
			l.add_theme_color_override("font_color", Tokens.SUCCESS)
		elif GlobalBoards.quiet_failure(id, r):
			l.text = tr("Your best is saved on this device.")
		else:
			l.text = tr("Offline for now. Your score will be sent next time you're online.")
	if not GlobalBoards.answer(seq).is_empty():
		apply.call(GlobalBoards.answer(seq))
		return l
	var on_posted := func(b: String, _r: Dictionary):
		if b == id and not GlobalBoards.answer(seq).is_empty():
			apply.call(GlobalBoards.answer(seq))
	GlobalBoards.posted.connect(on_posted)
	l.tree_exiting.connect(func():
		if GlobalBoards.posted.is_connected(on_posted):
			GlobalBoards.posted.disconnect(on_posted))
	return l
