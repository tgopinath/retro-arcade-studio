extends RefCounted
## Snake Evolution — game 01.


static func make() -> Dictionary:
	return {
		"id": "snake_evolution",
		"title": "Snake Evolution",
		"tagline": "Grow your snake, dodge your tail and outrun the speed-up.",
		"color": "#2fbf71",
		"color2": "#ffc93c",
		"icon": "snake",
		"orientation": "portrait",
		"theme": {"pattern": "dots"},
		"scene": "res://games/snake_evolution/snake_game.gd",
		"coins_per_points": 10,
		"level_count": 30,
		"modes": [
			{"id": "classic", "title": "Classic", "icon": "play", "desc": "Walls are deadly. Speed rises as you eat."},
			{"id": "endless", "title": "Endless", "icon": "restart", "desc": "Wrap through the walls. Only your tail can stop you."},
			{"id": "obstacles", "title": "Obstacles", "icon": "grid", "desc": "Rocks are scattered across the field. New layout every run."},
			{"id": "time", "title": "Time challenge", "icon": "bolt", "desc": "60 seconds. Clocks add time. Eat as much as you can."},
			{"id": "rivals", "title": "Rivals", "icon": "snake", "desc": "Rival snakes hunt the same food. Trap them to eat them. A boss snake shows up every 20 bites."},
			{"id": "levels", "title": "Challenge tower", "icon": "trophy", "desc": "30 floors of goals, rivals and a boss every 5th floor. Resume at your highest floor."},
			{"id": "versus", "title": "2 players", "icon": "heart", "players": 2, "desc": "Two snakes, one phone. Left half steers green, right half steers blue. Last snake slithering wins."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Steer", "text": "Swipe up, down, left or right to turn. You can't reverse into yourself. The on-screen d-pad can be switched off in Settings.", "icon": "up"},
			{"title": "Eat & grow", "text": "Apples +10, cherries +20 (grow 2), plums +30 (grow 3). Each bite makes you faster.", "icon": "heart"},
			{"title": "Specials", "text": "Golden stars are worth 50 and a coin but vanish fast. Ice slows time for a moment. Clocks add 5 s in Time challenge.", "icon": "star"},
			{"title": "Don't crash", "text": "Hitting a wall (Classic/Obstacles), a rock or your own body ends the run.", "icon": "close"},
			{"title": "Rivals & bosses", "text": "Rival snakes die if they run into you, and their body turns into food. Touching a rival's body is fatal. The boss snake has hearts: bite its glowing tail or trap it against your body.", "icon": "snake"},
			{"title": "Two players", "text": "In 2 players mode, swipe on your half of the screen (or use your own d-pad). WASD and arrows work on a keyboard, and two gamepads work too.", "icon": "heart"},
		],
		"controls": "Swipe, on-screen d-pad or gamepad",
		"skin_slots": [
			{"slot": "snake", "title": "Snake skins", "items": [
				{"id": "mint", "name": "Mint", "price": 0, "colors": ["#2fbf71", "#5ee38a", "#c8ffd9"]},
				{"id": "sunset", "name": "Sunset", "price": 200, "colors": ["#ff6b3d", "#ffb13d", "#ffe08a"]},
				{"id": "neon", "name": "Neon", "price": 400, "colors": ["#ff3df2", "#3dc5ff", "#f4f6ff"]},
				{"id": "coral", "name": "Coral reef", "price": 600, "colors": ["#ff5a7a", "#3ad1c8", "#ffd6e0"]},
				{"id": "galaxy", "name": "Galaxy", "price": 900, "colors": ["#6c5cff", "#b46cff", "#ffc93c"]},
			]},
		],
		"achievements": [
			{"id": "first_bite", "title": "First bite", "desc": "Finish your first run.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "length_20", "title": "Long boi", "desc": "Reach a length of 20.", "coins": 25, "stat": "max_length", "goal": 20},
			{"id": "length_50", "title": "Serpent king", "desc": "Reach a length of 50.", "coins": 60, "stat": "max_length", "goal": 50},
			{"id": "score_500", "title": "Big appetite", "desc": "Score 500 in one run.", "coins": 40, "stat": "best_score", "goal": 500},
			{"id": "food_200", "title": "Gourmet", "desc": "Eat 200 foods in total.", "coins": 50, "stat": "food", "goal": 200},
			{"id": "stars_10", "title": "Star catcher", "desc": "Catch 10 golden stars.", "coins": 40, "stat": "stars", "goal": 10},
			{"id": "trapper", "title": "Trapper", "desc": "Trap 10 rival snakes.", "coins": 40, "stat": "rivals", "goal": 10},
			{"id": "boss_snake", "title": "Snake charmer", "desc": "Defeat a boss snake.", "coins": 60, "stat": "bosses", "goal": 1},
			{"id": "tower_10", "title": "Tower climber", "desc": "Clear floor 10 of the Challenge tower.", "coins": 60, "stat": "top_floor", "goal": 10},
			{"id": "tower_30", "title": "Top of the tower", "desc": "Clear all 30 floors.", "coins": 150, "stat": "top_floor", "goal": 30},
		],
		"daily": {"title": "Rock garden", "base_target": 150, "step": 30, "variants": 5, "reward": 50},
		"music": {
			"name": "snake", "bpm": 120, "root": 57, "lead_wave": "pulse", "bass_wave": "tri",
			"lead": [12, null, 15, null, 17, null, 19, -1, 17, null, 15, null, 12, -1, -1, null,
					10, null, 12, null, 15, null, 17, -1, 15, null, 12, null, 10, -1, -1, null],
			"bass": [0, null, 0, null, 7, null, 0, null, 0, null, 0, null, 5, null, 7, null,
					-2, null, -2, null, 5, null, -2, null, 3, null, 3, null, 5, null, 7, null],
			"drums": "k.h.s.h.k.hks.h.k.h.s.h.k.hks.hh",
		},
	}
