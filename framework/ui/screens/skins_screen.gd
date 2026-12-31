extends Screen
## Skins & rewards: buy and equip cosmetics with coins, earn optional bonus
## coins from a rewarded ad (never required). Params: {game_id}.

const FREE_COINS := 40
const FREE_COINS_PER_DAY := 5

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(str(Router.params.get("game_id", "")))
	if game:
		tint = game.color
		theme_game = game


func _build() -> void:
	add_header("Skins & rewards")
	if game == null:
		return
	_render()


func _render() -> void:
	for c in body.get_children():
		c.queue_free()
	if Monetization.rewarded_available() and _free_left() > 0:
		body.add_child(_reward_card())
	if game.skin_slots.is_empty():
		body.add_child(UIKit.label("This game has no skins yet.", "Muted", HORIZONTAL_ALIGNMENT_CENTER))
	for slot in game.skin_slots:
		body.add_child(section_title(slot.title))
		var grid := GridContainer.new()
		# Columns by the width the cards really get (the column is capped at MAX_CONTENT_W).
		grid.columns = 3 if minf(size.x - 2 * Tokens.PAD, _content_w) >= 900 else 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		for it in slot.items:
			grid.add_child(_item_card(slot.slot, it))
		body.add_child(grid)
	body.add_child(UIKit.spacer(12))


func _free_left() -> int:
	var s := SaveManager.section("free_coins")
	if str(s.get("date", "")) != Time.get_date_string_from_system():
		return FREE_COINS_PER_DAY
	return FREE_COINS_PER_DAY - SaveManager.as_int(s.get("n", 0))


func _reward_card() -> Control:
	var card := UIKit.card()
	var row := UIKit.hbox(16)
	row.add_child(ArcadeIcon.make("ad", 52, Tokens.SECONDARY))
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(UIKit.label("Bonus coins", "Heading", HORIZONTAL_ALIGNMENT_LEFT, true))   # wraps: long in some languages
	txt.add_child(UIKit.label(tr("Optional: watch a short ad for +%d coins (%d left today)") % [FREE_COINS, _free_left()], "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	row.add_child(txt)
	var b := UIKit.button("Watch", "SecondaryButton", "", Callable(), Tokens.BUTTON_H_SM)
	b.name = "WatchAd"
	b.custom_minimum_size.x = 140
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.pressed.connect(func():
		Monetization.show_rewarded("skins_free_coins", func(ok: bool):
			if not ok:
				UI.toast("Ad not available right now", "info")
				return
			var s := SaveManager.section("free_coins")
			var today := Time.get_date_string_from_system()
			if str(s.get("date", "")) != today:
				s["date"] = today
				s["n"] = 0
			s["n"] = SaveManager.as_int(s.get("n", 0)) + 1
			Economy.add_coins(FREE_COINS, "rewarded")
			Audio.play("coin")
			_render()))
	row.add_child(b)
	card.add_child(row)
	return card


func _item_card(slot: String, it: Dictionary) -> Control:
	var owned := Economy.owns(game.id, it.id)
	var equipped: bool = game.equipped_item(slot).get("id", "") == it.id
	var price := int(it.get("price", 0))
	var has_desc := it.has("desc")   # optional gameplay note (e.g. a runner's passive)
	var b := UIKit.tile(262 + (70 if has_desc else 0), game.color)
	if equipped:
		b.face = Tokens.SURFACE.lerp(game.color, 0.38)
	b.name = "Item_" + it.id
	var v := UIKit.vbox(8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sw := _Swatch.new()
	sw.colors = it.get("colors", [game.color])
	sw.locked = not owned
	sw.custom_minimum_size = Vector2(0, 120)
	v.add_child(sw)
	var name_l := UIKit.label(str(it.name), "", HORIZONTAL_ALIGNMENT_CENTER, true)   # wraps; the card grows
	v.add_child(name_l)
	if has_desc:
		var dl := UIKit.label(UIKit.tr_format(it.desc_format) if it.has("desc_format") else str(it.desc), "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
		dl.name = "Desc_" + it.id
		v.add_child(dl)
	var status := UIKit.hbox(6)
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if equipped:
		status.add_child(ArcadeIcon.make("check", 24, Tokens.SUCCESS))
		status.add_child(_status_label("Equipped", "Small"))
	elif owned:
		status.add_child(_status_label("Tap to equip", "Muted"))
	elif it.has("earn"):     # earned in play only (e.g. a season pass tier), never sold
		status.add_child(ArcadeIcon.make("lock", 24, Tokens.TEXT_MUTED))
		var el := _status_label(str(it.earn), "Small")
		el.name = "Earn_" + it.id
		status.add_child(el)
	else:
		status.add_child(ArcadeIcon.make("coin", 24, Tokens.ACCENT))
		var pl := UIKit.label(str(price), "Small")
		if not Economy.can_afford(price):
			pl.add_theme_color_override("font_color", Tokens.TEXT_MUTED)
		status.add_child(pl)
	v.add_child(status)
	b.content.add_child(v)
	b.pressed.connect(func(): _on_item(slot, it))
	return b


## A card's status line wraps (centred) when a translation is wider than the card.
func _status_label(text: String, variation: String) -> Label:
	return UIKit.label(text, variation, HORIZONTAL_ALIGNMENT_CENTER, true)   # fills the row beside its icon


func _on_item(slot: String, it: Dictionary) -> void:
	var price := int(it.get("price", 0))
	if Economy.owns(game.id, it.id):
		Economy.equip(game.id, slot, it.id)
		_render()
		return
	if it.has("earn"):
		Audio.play("error")
		UI.toast("Earn it: " + str(it.earn), "lock", Tokens.TEXT_MUTED)
		return
	if not Economy.can_afford(price):
		Audio.play("error")
		UI.toast(tr("You need %d more coins") % (price - Economy.coins), "coin", Tokens.DANGER)
		return
	UI.confirm(tr("Unlock %s?") % tr(str(it.name)), tr("Spend %d coins on this cosmetic.") % price, "Unlock", func():
		if Economy.buy(game.id, it.id, price):
			Audio.play("buy")
			Economy.equip(game.id, slot, it.id)
			UI.toast(tr("Unlocked %s") % tr(str(it.name)), "palette", Tokens.SUCCESS)
			_render(), "AccentButton")


class _Swatch:
	extends Control
	var colors: Array = []
	var locked := false

	func _draw() -> void:
		var n: int = max(1, colors.size())
		var r := minf(size.y * 0.32, size.x / (n * 2.4))
		for i in n:
			var cx := size.x * (i + 0.5) / n
			draw_circle(Vector2(cx, size.y * 0.5 + 3), r, Color(0, 0, 0, 0.25))
			draw_circle(Vector2(cx, size.y * 0.5), r, Color(colors[i]))
			draw_circle(Vector2(cx - r * 0.3, size.y * 0.5 - r * 0.3), r * 0.25, Color(1, 1, 1, 0.35))
		if locked:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
			ArcadeIcon.paint(self, "lock", Rect2(size * 0.5 - Vector2(24, 24), Vector2(48, 48)), Tokens.TEXT)
