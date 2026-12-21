extends RefCounted
## Maze Runner — game 06. Maze chase with patrol/chase AI, power-ups and secrets.


static func make() -> Dictionary:
	return {
		"id": "maze_runner",
		"title": "Maze Runner",
		"tagline": "Grab the loot, outwit the mazelings and dash for the exit. 100 mazes plus an endless lava run.",
		"color": "#5ec27a",
		"color2": "#ffc93c",
		"icon": "grid",
		"orientation": "portrait",
		"theme": {"pattern": "maze"},
		"scene": "res://games/maze_runner/maze_game.gd",
		"coins_per_points": 40,
		"level_count": 100,
		"modes": [
			{"id": "levels", "title": "Continue", "icon": "play", "desc": "Resume at your highest unlocked maze."},
			{"id": "time", "title": "Time trial", "icon": "bolt", "desc": "Escape as many mazes as you can. Each exit adds time."},
			{"id": "endless", "title": "Endless lava run", "icon": "restart", "desc": "Never-ending fresh mazes while lava rises behind you. How many sections can you escape?"},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Move", "text": "Swipe to run. You keep running until a wall, and you can queue your next turn early.", "icon": "right"},
			{"title": "Collect", "text": "Coins give points. Each maze hides 3 stars, which decide your rating. Chests are worth 250.", "icon": "star"},
			{"title": "Mazelings", "text": "Calm mazelings patrol. When one spots you it turns red with a ! and chases. Break line of sight to lose it.", "icon": "help"},
			{"title": "Power-ups", "text": "Pick one up, then tap the action button to use it: Freeze stops enemies, Ghost lets you pass through them, Boots make you fast, Magnet pulls in coins, Shield survives one catch, X-ray shows the route to the exit and every secret, Doubler doubles coin points, Decoy lures mazelings away, Bomb stuns nearby mazelings and Dash jumps 4 cells ahead.", "icon": "bolt"},
			{"title": "Later power-ups", "text": "From maze 30 more turn up: Slow-mo halves mazeling speed, a Heart gives an extra life (up to 5), a Key opens a secret wall that cuts your route to the exit, Coin rain fills the floor around you with coins, and Reverse makes mazelings flee: tag one for 200 points.", "icon": "bolt"},
			{"title": "Combos & traps", "text": "Grab coins without stopping to build a combo (up to x5). Spikes rise and sink on a timer: they blink red just before rising.", "icon": "coin"},
			{"title": "Endless lava run", "text": "Each exit opens a brand-new maze, but lava creeps along the path behind you. It's slower than you, so keep moving.", "icon": "restart"},
			{"title": "Teleporters", "text": "From the Crypt on, glowing pads come in matching pairs: step on one to pop out of its twin. Mazelings can't use them, so they're a great way to shake a chase.", "icon": "restart"},
			{"title": "Runners", "text": "Each runner has a small passive. Scout: starts every maze holding a Freeze. Ranger: runs 12% faster. Mystic: power-ups last 50% longer. Blaze: coin combos chain 60% longer. Daily runs always use Scout's passive so the board stays fair.", "icon": "palette"},
			{"title": "Secrets", "text": "Cracked walls are secret passages. You can slip through but mazelings can't, and they often hide treasure.", "icon": "lock"},
		],
		"controls": "Swipe or d-pad, action button for power-ups",
		"skin_slots": [
			{"slot": "runner", "title": "Runners", "items": [
				{"id": "scout", "name": "Scout", "price": 0, "colors": ["#ffc93c", "#8a5a3a"], "desc": "Lucky start: begins every maze holding a Freeze"},
				{"id": "ranger", "name": "Ranger", "price": 250, "colors": ["#5ee38a", "#2f6b45"], "desc": "Swift: runs 12% faster"},
				{"id": "mystic", "name": "Mystic", "price": 450, "colors": ["#b46cff", "#3a2f7a"], "desc": "Long charm: power-ups last 50% longer"},
				{"id": "blaze", "name": "Blaze", "price": 650, "colors": ["#ff6b3d", "#ffe08a"], "desc": "Hot streak: coin combos chain 60% longer"},
			]},
		],
		"achievements": [
			{"id": "first_escape", "title": "First escape", "desc": "Finish your first maze run.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "maze_10", "title": "Pathfinder", "desc": "Clear maze 10.", "coins": 40, "stat": "top_level", "goal": 10},
			{"id": "maze_50", "title": "Labyrinth legend", "desc": "Clear maze 50.", "coins": 80, "stat": "top_level", "goal": 50},
			{"id": "maze_100", "title": "Minotaur's nightmare", "desc": "Clear all 100 mazes.", "coins": 200, "stat": "top_level", "goal": 100},
			{"id": "treasure_25", "title": "Treasure hunter", "desc": "Open 25 secret chests.", "coins": 60, "stat": "treasures", "goal": 25},
			{"id": "powers_20", "title": "Trickster", "desc": "Use 20 power-ups.", "coins": 40, "stat": "powers_used", "goal": 20},
			{"id": "tagged_10", "title": "Turn the tables", "desc": "Tag 10 fleeing mazelings with Reverse.", "coins": 50, "stat": "tagged", "goal": 10},
			{"id": "lava_5", "title": "Hot feet", "desc": "Escape 5 sections in one Endless lava run.", "coins": 50, "stat": "best_sections", "goal": 5},
			{"id": "combo_30", "title": "Coin streak", "desc": "Chain 30 coins in a row.", "coins": 40, "stat": "best_combo", "goal": 30},
		],
		"daily": {"title": "Daily labyrinth", "base_target": 1500, "step": 250, "variants": 5, "reward": 50},
		"music": {
			"name": "maze", "bpm": 118, "root": 57, "lead_wave": "square", "bass_wave": "tri",
			"lead": [0, null, 3, null, 7, null, 10, null, 8, null, 7, null, 3, -1, -1, null,
					0, null, 3, null, 7, null, 12, null, 10, null, 8, null, 7, -1, -1, null],
			"bass": [0, null, null, 0, null, null, 0, null, -4, null, null, -4, null, null, -4, null,
					-2, null, null, -2, null, null, -2, null, -5, null, null, -5, null, null, -5, null],
			"drums": "k..hs..hk.khs..hk..hs..hk.khs.sh",
		},
	}
