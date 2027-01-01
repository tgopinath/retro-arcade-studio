extends RefCounted
## Block Master — game 02. Falling-block puzzle with an original shape set.


static func make() -> Dictionary:
	return {
		"id": "block_master",
		"title": "Block Master",
		"tagline": "Stack, spin and clear lines. Chain clears for big combos.",
		"color": "#6c8cff",
		"color2": "#ff8f4a",
		"icon": "blocks",
		"orientation": "portrait",
		"theme": {"pattern": "grid"},
		"scene": "res://games/block_master/block_game.gd",
		"hub_extras": "res://games/block_master/block_cup.gd",
		"coins_per_points": 150,
		"level_count": 32,
		"online": {"crew_title": "Team goals", "crew_desc": "Join a team of up to 10. Clear lines together toward a weekly goal."},
		"modes": [
			{"id": "classic", "title": "Classic", "icon": "play", "desc": "Endless. Every 10 lines the drop speed rises."},
			{"id": "time", "title": "Time challenge", "icon": "bolt", "desc": "Score as much as you can in 2 minutes."},
			# Weekly Cup (block_cup.gd): started from the cup screen, not a hub card.
			{"id": "cup", "title": "Weekly Cup", "icon": "trophy", "hidden": true, "desc": "The same pieces for everyone this week. 3 attempts, best score counts."},
			{"id": "levels", "title": "Puzzles", "icon": "grid", "desc": "32 hand-made puzzles: a set board, a fixed piece list and one goal."},
			{"id": "daily", "title": "Daily puzzle"},
		],
		"instructions": [
			{"title": "Move", "text": "Swipe left or right to slide the falling block. Drag further to move several cells.", "icon": "left"},
			{"title": "Rotate", "text": "Tap anywhere on the board to rotate. Blocks nudge off walls if they need to.", "icon": "rotate"},
			{"title": "Drop", "text": "Swipe down for a fast drop. Swipe up to slam it instantly. The ghost outline shows where it lands.", "icon": "down"},
			{"title": "Clear & combo", "text": "Fill a whole row to clear it. Clear rows on back-to-back drops to build a combo bonus.", "icon": "star"},
			{"title": "Weekly Cup", "text": "Every week everyone gets the same piece order. You have 3 attempts; your best score counts and goes up on the weekly board. A new cup starts every Monday.", "icon": "trophy"},
			{"title": "Puzzles", "text": "Each puzzle gives you a board and a fixed list of blocks. Clear the board (or the lines asked for) before the blocks run out. Use fewer blocks for more stars.", "icon": "grid"},
		],
		"controls": "Swipe, tap, or on-screen buttons",
		"profile": {"avatars": true},   # 10 code-drawn avatars, shown on the hub and game-over card
		"skin_slots": [
			{"slot": "blocks", "title": "Block themes", "items": [
				{"id": "jewel", "name": "Jewel", "price": 0, "colors": ["#ff5a7a", "#ffc93c", "#5ee38a", "#3ad1c8", "#6c8cff", "#b46cff", "#ff8f4a"]},
				{"id": "pastel", "name": "Pastel", "price": 250, "colors": ["#ffb3c7", "#ffe3a3", "#bff2cf", "#b3f0ff", "#c9d4ff", "#e0c9ff", "#ffd1b3"]},
				{"id": "neon", "name": "Neon", "price": 450, "colors": ["#ff3df2", "#f6ff3d", "#39ff88", "#3dfff0", "#3d8bff", "#b03dff", "#ff7b3d"]},
				{"id": "mono", "name": "Retro mono", "price": 650, "colors": ["#e9f7d6", "#c7e3a8", "#a3cf7d", "#86b55e", "#6a9a47", "#507e34", "#3a6424"]},
			]},
			{"slot": "background", "title": "Backgrounds", "items": [
				{"id": "night", "name": "Night", "price": 0, "colors": ["#141a33", "#252b63"]},
				{"id": "sunset", "name": "Sunset", "price": 200, "colors": ["#2b1433", "#a8445e"]},
				{"id": "ocean", "name": "Ocean", "price": 200, "colors": ["#0b2233", "#1f6f8b"]},
				{"id": "aurora", "name": "Aurora", "price": 400, "colors": ["#0c1f1c", "#2c8c6b"]},
			]},
		],
		"achievements": [
			{"id": "first_stack", "title": "First stack", "desc": "Finish your first game.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "lines_100", "title": "Line worker", "desc": "Clear 100 lines in total.", "coins": 40, "stat": "lines", "goal": 100},
			{"id": "quad", "title": "Four in one", "desc": "Clear 4 rows with one block.", "coins": 40, "stat": "quads", "goal": 1},
			{"id": "combo_5", "title": "Combo artist", "desc": "Reach a x5 combo.", "coins": 40, "stat": "best_combo", "goal": 5},
			{"id": "puzzles_10", "title": "Puzzler", "desc": "Solve 10 puzzles.", "coins": 50, "stat": "puzzles", "goal": 10},
			{"id": "score_20k", "title": "Block master", "desc": "Score 20,000 in one game.", "coins": 60, "stat": "best_score", "goal": 20000},
		],
		"daily": {"title": "Garbage day", "base_target": 3000, "step": 500, "variants": 5, "reward": 50},
		"music": {
			"name": "blocks", "bpm": 136, "root": 64, "lead_wave": "square", "bass_wave": "tri",
			"lead": [12, null, 7, 8, 10, null, 8, 7, 5, null, 5, 8, 12, null, 10, 8,
					7, null, 7, 8, 10, null, 12, null, 8, null, 5, null, 5, -1, -1, null],
			"bass": [0, null, 12, null, 0, null, 12, null, -3, null, 9, null, -3, null, 9, null,
					-4, null, 8, null, -4, null, 8, null, -5, null, 7, null, -1, null, 11, null],
			"drums": "k.h.s.h.k.h.s.h.k.h.s.h.k.kss.h",
		},
	}
