extends RefCounted
## Gold Escape — game 10. Side-view treasure puzzle: ladders, ropes, digging, guards.


static func make() -> Dictionary:
	return {
		"id": "gold_escape",
		"title": "Gold Escape",
		"tagline": "Grab every nugget, dig traps for the guards and slip out the door. 150 levels.",
		"color": "#ffc93c",
		"color2": "#c98f4a",
		"icon": "coin",
		"orientation": "portrait",
		"theme": {"pattern": "stars"},
		"scene": "res://games/gold_escape/gold_game.gd",
		"coins_per_points": 80,
		"level_count": 150,
		"free_levels": true,
		"modes": [
			{"id": "levels", "title": "Continue", "icon": "play", "desc": "Resume at your highest unlocked level."},
			{"id": "time", "title": "Timer challenge", "icon": "bolt", "desc": "Escape level after level. Each exit adds 30 seconds."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Move & climb", "text": "Use the joystick to run, climb ladders and swing along ropes. Swiping works too. The Stick button (top right) switches to a d-pad or swipe only.", "icon": "up"},
			{"title": "Collect the gold", "text": "Pick up every gold pile. Then the door unlocks, so head for it.", "icon": "coin"},
			{"title": "Dig", "text": "Tap the dig button to open a hole in the brick in front of your feet. Holes refill after a few seconds, so don't get buried!", "icon": "down"},
			{"title": "Guards", "text": "Guards chase you over ladders and ledges. Trap them in a hole to walk across them, or keep them there until it refills.", "icon": "help"},
			{"title": "Gold thieves", "text": "Guards grab gold they walk over and carry it. Trap a guard in a hole to make it drop the gold. The door stays locked until every nugget is yours.", "icon": "coin"},
			{"title": "Zoom", "text": "The zoom button (top right) cycles 1x, 1.5x and 2x and follows your hunter.", "icon": "grid"},
			{"title": "Traps & secrets", "text": "Cracked bricks crumble under your feet and spikes are deadly. Some bricks glint because a gem is hidden inside.", "icon": "star"},
		],
		"controls": "Joystick, d-pad or swipe + dig button",
		"skin_slots": [
			{"slot": "hunter", "title": "Treasure hunters", "items": [
				{"id": "classic", "name": "Explorer", "price": 0, "colors": ["#ffc93c", "#8a5a3a"]},
				{"id": "jungle", "name": "Jungle", "price": 250, "colors": ["#5ee38a", "#2f6b45"]},
				{"id": "royal", "name": "Royal", "price": 450, "colors": ["#b46cff", "#3a2f7a"]},
				{"id": "frost", "name": "Frost", "price": 650, "colors": ["#7fe7ff", "#2f5a7a"]},
			]},
			{"slot": "palette", "title": "Colour palettes", "items": [
				{"id": "pal_classic", "name": "Classic", "price": 0, "colors": ["#1f3b2c", "#c98f4a", "#ffc93c"]},
				{"id": "pal_amber", "name": "Amber CRT", "price": 0, "colors": ["#140900", "#a87400", "#ffd27a"]},
				{"id": "pal_green", "name": "Green phosphor", "price": 0, "colors": ["#001406", "#22a844", "#9dffb4"]},
				{"id": "pal_pastel", "name": "Pastel", "price": 0, "colors": ["#dfe3f3", "#f2a7b8", "#f2b632"]},
				{"id": "pal_night", "name": "Night", "price": 0, "colors": ["#0a0e22", "#3d4f86", "#ffd75e"]},
			]},
		],
		"achievements": [
			{"id": "first_haul", "title": "First haul", "desc": "Finish your first run.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "gold_200", "title": "Gold rush", "desc": "Collect 200 gold piles.", "coins": 50, "stat": "gold", "goal": 200},
			{"id": "trap_20", "title": "Trapper", "desc": "Bury 20 guards.", "coins": 50, "stat": "trapped", "goal": 20},
			{"id": "gems_10", "title": "Gem finder", "desc": "Dig up 10 hidden gems.", "coins": 40, "stat": "gems", "goal": 10},
			{"id": "level_75", "title": "Master thief", "desc": "Clear level 75.", "coins": 200, "stat": "top_level", "goal": 75},
		],
		"daily": {"title": "Daily heist", "base_target": 1800, "step": 300, "variants": 5, "reward": 50},
		"music": {
			"name": "gold", "bpm": 120, "root": 59, "lead_wave": "square", "bass_wave": "tri",
			"lead": [0, null, 3, 5, 7, null, 5, 3, 0, null, -2, null, 0, -1, -1, null,
					3, null, 5, 7, 10, null, 7, 5, 3, null, 2, null, 3, -1, -1, null],
			"bass": [0, null, 7, null, 0, null, 7, null, -4, null, 3, null, -4, null, 3, null,
					-2, null, 5, null, -2, null, 5, null, -5, null, 2, null, -5, null, 2, null],
			"drums": "k.h.s.h.k.k.s.h.k.h.s.h.k.h.s.ss",
		},
	}
