extends Screen
## Permanent per-game upgrades bought with coins. Params: {game_id}.
## Upgrades come from the descriptor's "upgrades" list; games read their
## level with Economy.upgrade_level(game_id, id).

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("Upgrades")
	if game == null:
		return
	_render()


func _render() -> void:
	for c in body.get_children():
		c.queue_free()
	for u in game.upgrades:
		body.add_child(_card(u))
	body.add_child(UIKit.label("Upgrades are permanent. Earn coins by playing. No purchase needed.", "Muted", HORIZONTAL_ALIGNMENT_CENTER, true))
	body.add_child(UIKit.spacer(12))


func _card(u: Dictionary) -> Control:
	var lv := Economy.upgrade_level(game.id, u.id)
	var prices: Array = u.prices
	var maxed := lv >= prices.size()
	var card := UIKit.card()
	var row := UIKit.hbox(16)
	row.add_child(ArcadeIcon.make(u.get("icon", "bolt"), 52, game.color))
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(str(u.name), "Heading"))
	v.add_child(UIKit.label(str(u.desc), "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	var pips := UIKit.hbox(6)
	for k in prices.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(30, 10)
		d.color = Tokens.SECONDARY if k < lv else Color(1, 1, 1, 0.15)
		pips.add_child(d)
	v.add_child(pips)
	row.add_child(v)
	var b: Button
	if maxed:
		b = UIKit.button("MAX", "Button", "check", func(): UI.toast(tr("%s is fully upgraded") % tr(str(u.name)), "check"), Tokens.BUTTON_H_SM)
	else:
		var price := int(prices[lv])
		b = UIKit.button(str(price), "AccentButton", "coin", func():
			if Economy.buy_upgrade(game.id, u.id, price):
				Audio.play("buy")
				UI.toast(tr("%s level %d") % [tr(str(u.name)), lv + 1], "bolt", Tokens.SUCCESS)
				_render()
			else:
				Audio.play("error")
				UI.toast(tr("You need %d more coins") % (price - Economy.coins), "coin", Tokens.DANGER), Tokens.BUTTON_H_SM)
	b.name = "Upgrade_" + str(u.id)
	b.custom_minimum_size.x = 150
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(b)
	card.add_child(row)
	return card
