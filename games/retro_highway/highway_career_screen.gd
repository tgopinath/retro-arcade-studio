extends Screen
## Retro Highway career list: progress bar and all 30 missions in order, each
## with its mode, goal and reward. Cleared missions show a tick (and can be
## replayed), the next one has a Play button, later ones are locked.
## Opened from the hub's "Career" mode card (highway_game hosts it).

const Career := preload("res://games/retro_highway/highway_career.gd")
const GAME := "retro_highway"

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Career")
	var head := UIKit.card()
	head.name = "CareerProgress"
	var hv := UIKit.vbox(8)
	var n := Career.done()
	var total := Career.count()
	var t := UIKit.label(tr("%d / %d missions complete") % [n, total], "Heading")
	t.name = "CareerCount"
	hv.add_child(t)
	var bar := UIKit.SegmentBar.new()
	bar.value = float(n) / float(total)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.add_child(bar)
	var next_txt := tr("Career complete! Replay any mission.") if n >= total else tr("Next: %d. %s") % [n + 1, tr(Career.mission(n + 1).title)]
	hv.add_child(UIKit.label(next_txt, "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	head.add_child(hv)
	body.add_child(head)
	for i in range(1, total + 1):
		body.add_child(_row(i))
	body.add_child(UIKit.spacer(12))


func _row(i: int) -> Control:
	var m := Career.mission(i)
	var done := Career.is_done(i)
	var open := Career.is_open(i)
	var card := UIKit.card("Card" if open else "Inset")
	card.name = "Career_%d" % i
	var row := UIKit.hbox(14)
	var num := UIKit.label(str(i), "Heading", HORIZONTAL_ALIGNMENT_CENTER)
	num.custom_minimum_size.x = 48
	row.add_child(num)
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(UIKit.label(str(m.title), "" if open else "Muted"))
	var sub := "%s · %s" % [tr(Career.mode_name(i)), tr(str(m.desc))]
	txt.add_child(UIKit.label(sub, "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	var reward := tr("+%d coins") % int(m.coins)
	if m.has("vehicle"):
		reward += " + " + str(_vehicle_name(str(m.vehicle)))
	txt.add_child(UIKit.label(reward, "Small"))
	row.add_child(txt)
	if done:
		row.add_child(ArcadeIcon.make("check", 34, Tokens.SUCCESS))
	if open:
		var b := UIKit.button("Replay" if done else "Play", "Button" if done else "AccentButton", "play", play.bind(i), Tokens.BUTTON_H_SM)
		b.name = "CareerPlay_%d" % i
		b.custom_minimum_size.x = 150
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		row.add_child(b)
	else:
		row.add_child(ArcadeIcon.make("lock", 34, Tokens.TEXT_MUTED))
	card.add_child(row)
	return card


func _vehicle_name(id: String) -> String:
	for it in game.skin_slot("vehicle").items:
		if it.id == id:
			return str(it.name)
	return id


## Starts mission i (only cleared missions and the next one are open).
func play(i: int) -> void:
	if not Career.is_open(i):
		UI.toast(tr("Clear mission %d first") % (i - 1), "lock", Tokens.TEXT_MUTED)
		return
	Router.goto(game.scene, {"game_id": GAME, "mode": "career", "mission": i})


func handle_back() -> bool:
	return false
