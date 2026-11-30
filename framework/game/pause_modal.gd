class_name PauseModal
extends Modal
## Pause menu: resume, restart, how to play, quick audio/haptic toggles, quit.

var game: BaseGame


static func create(g: BaseGame) -> PauseModal:
	var m := PauseModal.new()
	m.game = g
	m.title = "Paused"
	m.icon = "pause"
	m.accent = g.game.color if g.game else Tokens.PRIMARY
	m.dismissable = false
	m.on_back = func(): g.resume_game()
	return m


func _build() -> void:
	var resume := UIKit.button("Resume", "PrimaryButton", "play", func(): game.resume_game(), Tokens.BUTTON_H, accent)
	(resume as ArcadeButton).pulse = true
	resume.name = "Resume"
	content.add_child(resume)
	var restart := UIKit.button("Restart", "Button", "restart", func():
		UI.confirm("Restart run?", "Your current score will be lost.", "Restart", func(): game.restart(), "PrimaryButton"))
	restart.name = "Restart"
	content.add_child(restart)
	var help := UIKit.button("How to play", "Button", "help", func(): Router.push_modal(TutorialModal.create(game.game, false)))
	help.name = "HowToPlay"
	content.add_child(help)

	var quick := UIKit.hbox(12)
	quick.alignment = BoxContainer.ALIGNMENT_CENTER
	for spec in [["music_on", "music"], ["sfx_on", "sound"], ["vibration", "vibrate"]]:
		quick.add_child(_quick_toggle(spec[0], spec[1]))
	content.add_child(quick)

	var quit := UIKit.button("Quit to menu", "GhostButton", "home", func():
		UI.confirm("Quit this run?", "Your score won't be saved.", "Quit", func(): game.quit_to_menu()))
	quit.name = "Quit"
	content.add_child(quit)


func _quick_toggle(key: String, icon: String) -> Button:
	var b := UIKit.icon_button(icon, Callable(), "IconButton", 88)
	b.name = "Quick_" + key
	var refresh := func():
		b.modulate = Color.WHITE if Settings.get_value(key) else Color(1, 1, 1, 0.35)
	refresh.call()
	b.pressed.connect(func():
		Settings.toggle(key)
		refresh.call())
	return b
