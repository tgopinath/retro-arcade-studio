extends RefCounted
## Bomb Maze — game 09. Fizz-bomb maze action with chain blasts and bosses.


static func make() -> Dictionary:
	return {
		"id": "bomb_maze",
		"title": "Bomb Maze",
		"tagline": "Pop crates with fizz bombs, chain the blasts and find the hidden exit. 75 levels.",
		"color": "#ff8f4a",
		"color2": "#3ad1c8",
		"icon": "bomb",
		"orientation": "portrait",
		"theme": {"pattern": "dots"},
		"scene": "res://games/bomb_maze/bomb_game.gd",
		"hub_extras": "res://games/bomb_maze/bomb_pass.gd",
		"coins_per_points": 60,
		"level_count": 75,
		"online": {"desc": "2 to 4 bombers online, last one standing wins. Join a clan for weekly points."},
		"modes": [
			{"id": "levels", "title": "Continue", "icon": "play", "desc": "Resume at your highest unlocked level."},
			{"id": "endless", "title": "Endless", "icon": "restart", "desc": "Level after level. Lives and power-ups carry over."},
			{"id": "battle", "title": "Battle", "icon": "bomb", "desc": "Bomber vs bomber! Beat 1-3 CPU bombers (by difficulty). Best of 3 rounds."},
			{"id": "versus", "title": "2 players", "icon": "trophy", "players": 2, "desc": "Two players, one phone: left stick and bomb vs right stick and bomb. Best of 3."},
			{"id": "rush", "title": "Crate rush", "icon": "brick", "desc": "60 seconds, crates everywhere. Smash as many as you can."},
			{"id": "gems", "title": "Gem dash", "icon": "star", "desc": "60 seconds to grab gems while enemies roam. Bombs clear the way."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Move", "text": "Use the joystick or swipe to walk through the maze.", "icon": "right"},
			{"title": "Fizz bombs", "text": "Tap the bomb button to drop a fizz bomb. Its blast cross flashes before it pops, so get out of the way!", "icon": "bomb"},
			{"title": "Blasts", "text": "Blasts break crates, stop at stone walls and set off other bombs in a chain reaction.", "icon": "bolt"},
			{"title": "Hidden stuff", "text": "Crates hide power-ups (+bomb, +range, speed, shield), gems and the exit. The exit opens once every enemy is popped.", "icon": "star"},
			{"title": "Battle & party", "text": "Battle pits you against CPU bombers, 2 players splits the controls left and right on one phone. Last bomber standing wins the round. Crate rush and Gem dash are 60-second mini-games. Controllers work too: stick or d-pad to walk, A to drop a bomb.", "icon": "trophy"},
			{"title": "Season pass", "text": "During each seasonal event every finished run earns pass XP. 30 free tiers pay coins, bomb paints and pass-only bombers. There is nothing to buy.", "icon": "medal"},
			{"title": "Enemies", "text": "Wanderers roam, chasers hunt you, phantoms float through crates and sprinters are quick. Every 15th level has a boss.", "icon": "help"},
		],
		"controls": "Joystick or swipe + bomb button",
		"skin_slots": [
			{"slot": "bomber", "title": "Characters", "items": [
				{"id": "pip", "name": "Pip", "price": 0, "colors": ["#f4f6ff", "#3ad1c8"]},
				{"id": "ember", "name": "Ember", "price": 250, "colors": ["#ffd1b3", "#ff6b3d"]},
				{"id": "mint", "name": "Mint", "price": 400, "colors": ["#d9ffe6", "#2fbf71"]},
				{"id": "noir", "name": "Noir", "price": 650, "colors": ["#3a3a5a", "#ffc93c"]},
				# Season pass only (never sold): see bomb_pass.gd
				{"id": "frost", "name": "Frost", "price": -1, "earn": "Season pass tier 10", "colors": ["#e8f8ff", "#7fe7ff"]},
				{"id": "comet", "name": "Comet", "price": -1, "earn": "Season pass tier 20", "colors": ["#2a1630", "#ff9ad5"]},
				{"id": "royal", "name": "Royal", "price": -1, "earn": "Season pass tier 30", "colors": ["#ffe08a", "#b46cff"]},
			]},
			{"slot": "bombpaint", "title": "Bomb paint", "items": [
				{"id": "bp_classic", "name": "Classic", "price": 0, "colors": ["#3a3f8f", "#ffc93c"]},
				{"id": "bp_candy", "name": "Candy", "price": -1, "earn": "Season pass tier 5", "colors": ["#ff7ab6", "#f4f6ff"]},
				{"id": "bp_neon", "name": "Neon", "price": -1, "earn": "Season pass tier 15", "colors": ["#1b1b2b", "#3dfff0"]},
				{"id": "bp_gold", "name": "Gold", "price": -1, "earn": "Season pass tier 25", "colors": ["#d9a520", "#fff4c2"]},
			]},
		],
		"upgrades": [
			{"id": "bombs", "name": "Bomb bag", "desc": "Start with +1 bomb at once.", "icon": "bomb", "prices": [300, 700]},
			{"id": "range", "name": "Blast range", "desc": "Start with +1 blast range.", "icon": "bolt", "prices": [300, 700]},
			{"id": "boots", "name": "Boots", "desc": "Walk faster.", "icon": "right", "prices": [250]},
		],
		"achievements": [
			{"id": "first_pop", "title": "First fizz", "desc": "Finish your first game.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "crates_300", "title": "Crate smasher", "desc": "Break 300 crates.", "coins": 40, "stat": "crates", "goal": 300},
			{"id": "chain_3", "title": "Chain reaction", "desc": "Set off 3 bombs in one chain.", "coins": 40, "stat": "best_chain", "goal": 3},
			{"id": "boss_1", "title": "Boss popper", "desc": "Defeat a boss.", "coins": 60, "stat": "bosses", "goal": 1},
			{"id": "level_75", "title": "Maze master", "desc": "Clear level 75.", "coins": 200, "stat": "top_level", "goal": 75},
			{"id": "pass_30", "title": "Season legend", "desc": "Reach tier 30 of a season pass.", "coins": 100, "stat": "pass_complete", "goal": 1},
		],
		"daily": {"title": "Daily demolition", "base_target": 2000, "step": 300, "variants": 5, "reward": 50},
		"music": {
			"name": "bomb", "bpm": 128, "root": 60, "lead_wave": "pulse", "bass_wave": "tri",
			"lead": [0, 4, 7, 4, 9, null, 7, null, 5, 9, 12, 9, 7, -1, -1, null,
					0, 4, 7, 4, 9, null, 11, null, 12, null, 7, null, 4, -1, -1, null],
			"bass": [0, null, 0, null, 7, null, 7, null, 5, null, 5, null, 7, null, 7, null,
					0, null, 0, null, 9, null, 9, null, 5, null, 7, null, 0, null, 0, null],
			"drums": "k.hsk.hsk.hsk.hsk.hsk.hskkhshshs",
		},
	}
