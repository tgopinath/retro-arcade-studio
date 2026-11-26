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
	m.dismissable = false
	m.on_back = func(): g.quit_to_menu()
	return m


func _build() -> void:
	var score: int = result.get("score", 0)
	if result.get("is_best", false) and score > 0:
		var b := UIKit.badge("NEW BEST!", Tokens.ACCENT)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		content.add_child(b)
	var score_l := UIKit.label("0", "Display", HORIZONTAL_ALIGNMENT_CENTER)
	score_l.add_theme_color_override("font_color", Tokens.ACCENT)
	content.add_child(score_l)
	content.add_child(UIKit.label("Best  %d" % int(result.get("best", 0)), "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	var tw := create_tween()
	tw.tween_method(func(v: float): score_l.text = str(int(v)), 0.0, float(score), 0.6 if not Settings.reduced_motion else 0.01)

	if result.has("stars"):
		var stars := UIKit.hbox(8)
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		for k in 3:
			stars.add_child(ArcadeIcon.make("star" if k < int(result.stars) else "star_empty", 56, Tokens.ACCENT))
		content.add_child(stars)

	for line in result.get("lines", []):
		var h := UIKit.hbox(8)
		var k := UIKit.label(str(line[0]), "Muted")
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(k)
		h.add_child(UIKit.label(str(line[1])))
		content.add_child(h)

	var coins: int = result.get("coins", 0)
	var crow := UIKit.hbox(8)
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_child(ArcadeIcon.make("coin", 36, Tokens.ACCENT))
	_coins_label = UIKit.label("+%d coins" % coins, "Heading")
	crow.add_child(_coins_label)
	content.add_child(crow)

	if result.has("daily_target"):
		var ok: bool = int(result.get("daily_reward", 0)) > 0
		var msg := ("Daily challenge complete!  +%d" % int(result.daily_reward)) if ok else \
			("Daily target: %d" % int(result.daily_target)) + ("  (already done today)" if result.get("daily_already", false) else "")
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
					_coins_label.text = "+%d coins" % (coins * 2)
					dbl.queue_free()))
		content.add_child(dbl)

	var acts := UIKit.vbox(12)
	if result.get("next_level", 0) > 0:
		var nx := UIKit.button("Next level", "PrimaryButton", "right", func(): game.goto_level(int(result.next_level)))
		nx.name = "NextLevel"
		acts.add_child(nx)
	var again := UIKit.button("Retry" if result.get("won", false) else "Play again", "PrimaryButton" if result.get("next_level", 0) == 0 else "Button", "restart", func(): game.restart())
	again.name = "PlayAgain"
	acts.add_child(again)
	var menu := UIKit.button("Menu", "GhostButton", "home", func(): game.quit_to_menu())
	menu.name = "Menu"
	acts.add_child(menu)
	content.add_child(acts)
