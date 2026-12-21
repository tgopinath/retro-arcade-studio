extends Screen
## Bomb Maze season pass: the current season, XP progress and all 30 tiers
## with their rewards (reached tiers show a tick; rewards are already paid).
## Opened from the hub's Season pass card. Free track only: no buy buttons.

const Pass := preload("res://games/bomb_maze/bomb_pass.gd")
const GAME := "bomb_maze"

var game: GameDescriptor


func _init() -> void:
	game = Games.get_game(GAME)
	tint = game.color
	theme_game = game


func _build() -> void:
	add_header("Season pass")
	var pr := Pass.progress()
	var head := UIKit.card()
	head.name = "PassHead"
	var hv := UIKit.vbox(8)
	if pr.active:
		var t := UIKit.label(str(pr.event.title), "Heading")
		t.add_theme_color_override("font_color", Color(pr.event.color))
		hv.add_child(t)
		var tier_l := UIKit.label("Tier %d / %d  ·  %d XP  ·  %d days left" % [int(pr.tier), Pass.TIERS, int(pr.xp), int(pr.days_left)], "")
		tier_l.name = "PassSummary"
		hv.add_child(tier_l)
		var bar := UIKit.SegmentBar.new()
		bar.value = 1.0 if int(pr.tier) >= Pass.TIERS else clampf(float(pr.into) / float(maxi(1, int(pr.need))), 0.0, 1.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hv.add_child(bar)
		var nxt := "Every tier is unlocked!" if int(pr.tier) >= Pass.TIERS else "Next: tier %d in %d XP" % [int(pr.tier) + 1, int(pr.need) - int(pr.into)]
		hv.add_child(UIKit.label(nxt, "Muted"))
	else:
		var l := UIKit.label("No season running. Next: %s in %d days." % [str(pr.next.get("title", "?")), int(pr.next.get("days", 0))], "Heading", HORIZONTAL_ALIGNMENT_LEFT, true)
		l.name = "PassSummary"
		hv.add_child(l)
	var how := UIKit.label("Free for everyone. Every finished run earns XP: %d per run, +1 per %d points (up to %d) and +%d for a win. Rewards are paid the moment you reach a tier. Nothing to buy." % [Pass.RUN_XP, Pass.SCORE_PER_XP, Pass.SCORE_XP_CAP, Pass.WIN_XP], "Muted", HORIZONTAL_ALIGNMENT_LEFT, true)
	how.name = "PassRules"
	hv.add_child(how)
	head.add_child(hv)
	body.add_child(head)
	var tier := int(pr.get("tier", 0))
	for n in range(1, Pass.TIERS + 1):
		body.add_child(_row(n, tier, pr.active))
	body.add_child(UIKit.spacer(12))


func _row(n: int, tier: int, active: bool) -> Control:
	var got := n <= tier and active
	var r := Pass.reward(n)
	var card := UIKit.card("Card" if got or n == tier + 1 else "Inset")
	card.name = "Tier_%d" % n
	var row := UIKit.hbox(14)
	var num := UIKit.label(str(n), "Heading", HORIZONTAL_ALIGNMENT_CENTER)
	num.custom_minimum_size.x = 48
	row.add_child(num)
	row.add_child(ArcadeIcon.make("palette" if r.item != "" else "coin", 34, Tokens.ACCENT if r.item != "" else Tokens.TEXT_MUTED))
	var txt := UIKit.vbox(2)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(UIKit.label(Pass.reward_text(n), ""))
	txt.add_child(UIKit.label("%d XP" % Pass.total_xp(n), "Small"))
	row.add_child(txt)
	row.add_child(ArcadeIcon.make("check" if got else "lock", 34, Tokens.SUCCESS if got else Tokens.TEXT_MUTED))
	card.add_child(row)
	return card


func handle_back() -> bool:
	return false
