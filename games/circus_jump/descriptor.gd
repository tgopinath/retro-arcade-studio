extends RefCounted
## Circus Jump — game 08. Five circus acts on one side-view performer engine.


static func make() -> Dictionary:
	return {
		"id": "circus_jump",
		"title": "Circus Jump",
		"tagline": "Five daring acts under the big top: bounce, balance, leap, hop and dodge.",
		"color": "#ff5a5a",
		"color2": "#ffc93c",
		"icon": "star",
		"orientation": "portrait",
		"theme": {"pattern": "tent"},
		"scene": "res://games/circus_jump/circus_game.gd",
		"coins_per_points": 40,
		"level_count": 40,
		"level_extras": "res://games/circus_jump/circus_tickets.gd",
		"modes": [
			{"id": "levels", "title": "Continue", "icon": "play", "desc": "The next act of your circus tour."},
			{"id": "time", "title": "Grand show", "icon": "bolt", "desc": "All five acts back to back against the clock."},
			{"id": "practice", "title": "Practice", "icon": "help", "practice": true, "desc": "Rehearse any act you've reached. No lives lost, respawn at checkpoints, optional slow motion. No score or coins."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Jump", "text": "Tap to jump. Hold for a higher jump. Swipe down to duck.", "icon": "up"},
			{"title": "Trampolines", "text": "Tap just as you land on a trampoline for a super bounce over wide gaps.", "icon": "up"},
			{"title": "Tightrope", "text": "Hold the left or right side of the screen to keep your balance in the wind. Swipe up to hop over birds.", "icon": "left"},
			{"title": "Rings & platforms", "text": "Leap through the middle of the hoops without touching the rim. Time your jumps onto moving platforms.", "icon": "restart"},
			{"title": "Dodge", "text": "Jump over low juggling balls and duck under high pies until the curtain falls.", "icon": "heart"},
			{"title": "Power-ups", "text": "Grab spring shoes (higher jumps), a safety net (saves one slip), slow-time and a star magnet. Active power-ups show under the score.", "icon": "bolt"},
			{"title": "Golden tickets", "text": "Every level hides 3 golden tickets off the usual path: hold a jump or a hop, or risk a super bounce, to reach them. You never need them to finish. Find all 24 in one act for a 250-coin bonus.", "icon": "gift"},
			{"title": "Tilt", "text": "Turn on Tilt controls in Settings to balance on the tightrope by tilting the phone.", "icon": "gear"},
			{"title": "Stars", "text": "Every act hides 3 stars, which decide your rating. Unlock new performers and costumes in Skins.", "icon": "star"},
		],
		"controls": "Tap / hold to jump, swipe down to duck, hold sides to balance",
		"skin_slots": [
			{"slot": "performer", "title": "Performers", "items": [
				{"id": "tumbler", "name": "Tumbler", "price": 0, "hat": "cap", "colors": ["#ff5a5a", "#ffc93c", "#5a3a2a"]},
				{"id": "juggler", "name": "Juggler", "price": 300, "hat": "jester", "colors": ["#b46cff", "#5ee38a", "#2a1630"]},
				{"id": "ringmaster", "name": "Ringmaster", "price": 500, "hat": "tophat", "colors": ["#3a3a5a", "#ff5a5a", "#1b1b2b"]},
				{"id": "mime", "name": "Mime", "price": 700, "hat": "beret", "colors": ["#f4f6ff", "#1b1b2b", "#1b1b2b"]},
			]},
			{"slot": "costume", "title": "Costume trim", "items": [
				{"id": "plain", "name": "Plain", "price": 0, "colors": ["#ffffff"]},
				{"id": "stars", "name": "Star sequins", "price": 200, "colors": ["#ffc93c"]},
				{"id": "teal", "name": "Teal stripes", "price": 250, "colors": ["#3ad1c8"]},
				{"id": "rose", "name": "Rose ribbon", "price": 300, "colors": ["#ff8fb3"]},
			]},
		],
		"missions": [
			{"id": "stars_3", "desc": "Collect 3 stars in one run", "stat": "stars", "goal": 3, "per_run": true, "coins": 40},
			{"id": "perfect_3", "desc": "3 super bounces in one run", "stat": "perfect", "goal": 3, "per_run": true, "coins": 40},
			{"id": "power_2", "desc": "Grab 2 power-ups in one run", "stat": "powerups", "goal": 2, "per_run": true, "coins": 40},
			{"id": "show_3", "desc": "Clear 3 acts in one Grand show", "stat": "acts", "goal": 3, "per_run": true, "coins": 60},
			{"id": "stars_total_30", "desc": "Collect 30 stars in total", "stat": "stars", "goal": 30, "coins": 80},
			{"id": "ticket_1", "desc": "Find a golden ticket", "stat": "tickets", "goal": 1, "per_run": true, "coins": 50},
			{"id": "show_5", "desc": "Finish a whole Grand show", "stat": "acts", "goal": 5, "per_run": true, "coins": 120},
		],
		"achievements": [
			{"id": "first_show", "title": "Opening night", "desc": "Finish your first act.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "all_acts", "title": "Five-ring circus", "desc": "Clear each of the five acts once.", "coins": 50, "stat": "acts_mask_count", "goal": 5},
			{"id": "stars_60", "title": "Star of the show", "desc": "Collect 60 stars.", "coins": 60, "stat": "stars", "goal": 60},
			{"id": "level_40", "title": "Grand finale", "desc": "Clear level 40.", "coins": 150, "stat": "top_level", "goal": 40},
			{"id": "ticket_act", "title": "Golden pass", "desc": "Find every golden ticket in one act.", "coins": 100, "stat": "ticket_acts", "goal": 1},
			{"id": "tickets_30", "title": "Ticket hunter", "desc": "Find 30 golden tickets.", "coins": 60, "stat": "tickets", "goal": 30},
			{"id": "super_25", "title": "Super bouncer", "desc": "Perform 25 perfect trampoline bounces.", "coins": 40, "stat": "perfect", "goal": 25},
		],
		"daily": {"title": "Daily act", "base_target": 600, "step": 100, "variants": 5, "reward": 50},
		"music": {
			"name": "circus", "bpm": 150, "root": 65, "lead_wave": "pulse", "bass_wave": "tri",
			"lead": [7, 6, 7, null, 12, null, 7, null, 5, 4, 5, null, 10, null, 5, null,
					4, 3, 4, null, 9, null, 7, 5, 4, null, 2, null, 0, -1, -1, null],
			"bass": [0, null, 7, null, 0, null, 7, null, -5, null, 2, null, -5, null, 2, null,
					-3, null, 4, null, -3, null, 4, null, -5, null, 2, null, 0, null, 7, null],
			"drums": "k.h.k.h.k.h.k.hsk.h.k.h.k.h.kshs",
		},
	}
