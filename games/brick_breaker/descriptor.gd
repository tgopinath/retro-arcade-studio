extends RefCounted
## Brick Breaker — game 03.


static func make() -> Dictionary:
	return {
		"id": "brick_breaker",
		"title": "Brick Breaker",
		"tagline": "1,500 glowing stages in 30 worlds, a level editor with share codes and a boss every 10 levels.",
		"color": "#ff8f4a",
		"color2": "#b46cff",
		"icon": "brick",
		"orientation": "portrait",
		"theme": {"pattern": "bricks"},
		"scene": "res://games/brick_breaker/brick_game.gd",
		"coins_per_points": 100,
		"level_count": 1500,
		"level_screen": "res://games/brick_breaker/brick_worlds_screen.gd",   # world picker -> level select per world
		"online": {"desc": "Versus: the same wall for both of you. Clear rows to send them to the other wall."},
		"modes": [
			{"id": "levels", "title": "Continue", "icon": "play", "desc": "Resume at your highest unlocked stage."},
			{"id": "endless", "title": "Endless", "icon": "restart", "desc": "Stage after stage until your lives run out."},
			{"id": "lotd", "title": "Level of the day", "icon": "calendar", "desc": "A fresh wall every day, the same for everyone and checked to be clearable."},
			{"id": "editor", "title": "Level editor", "icon": "grid", "practice": true, "desc": "Paint your own wall, test it, and share it as a code."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Move the paddle", "text": "Drag anywhere to slide the paddle. Tilt steering can be turned on in Settings.", "icon": "left"},
			{"title": "Launch", "text": "Tap to launch the ball. Where it hits the paddle sets its angle.", "icon": "up"},
			{"title": "Bricks", "text": "Bright bricks take more hits. Steel never breaks. Red-cored bricks explode and break their neighbours.", "icon": "brick"},
			{"title": "Power-ups", "text": "Catch capsules: W widens the paddle, M splits the ball, L fires lasers, S slows the ball, + gives a life.", "icon": "bolt"},
			{"title": "Bosses", "text": "Every 10th stage has a boss. Hit it with the ball and dodge its orbs, which freeze your paddle.", "icon": "trophy"},
			{"title": "Build & share", "text": "In the Level editor, tap or drag to paint bricks, keep up to 6 walls, test-play them and share a code. Import a friend's code to play their wall.", "icon": "grid"},
			{"title": "Level of the day", "text": "Every day brings a new generated wall, the same for every player and checked to be clearable. It gets a little tougher towards the weekend.", "icon": "calendar"},
		],
		"controls": "Drag, tap to launch, optional tilt",
		"skin_slots": [
			{"slot": "paddle", "title": "Paddles", "items": [
				{"id": "classic", "name": "Classic", "price": 0, "colors": ["#3ad1c8", "#f4f6ff"]},
				{"id": "flame", "name": "Flame", "price": 250, "colors": ["#ff6b3d", "#ffc93c"]},
				{"id": "plasma", "name": "Plasma", "price": 450, "colors": ["#b46cff", "#ff3df2"]},
				{"id": "gold", "name": "Gold", "price": 800, "colors": ["#ffc93c", "#fff4c2"]},
			]},
			{"slot": "ball", "title": "Balls", "items": [
				{"id": "pearl", "name": "Pearl", "price": 0, "colors": ["#ffffff"]},
				{"id": "comet", "name": "Comet", "price": 200, "colors": ["#7fe7ff"]},
				{"id": "ember", "name": "Ember", "price": 300, "colors": ["#ff8f4a"]},
				{"id": "lime", "name": "Lime", "price": 350, "colors": ["#b8ff4a"]},
				{"id": "rose", "name": "Rose", "price": 500, "colors": ["#ff5aa8"]},
			]},
			{"slot": "bricks", "title": "Brick themes", "items": [
				{"id": "bt_classic", "name": "Classic", "price": 0, "colors": ["#ff5a7a", "#ffc93c", "#3ad1c8"]},
				{"id": "bt_neon", "name": "Neon", "price": 300, "colors": ["#ff3df2", "#3dfcff", "#7dff3d"]},
				{"id": "bt_candy", "name": "Candy", "price": 400, "colors": ["#ff9ec7", "#ffd36e", "#8fe8bb"]},
				{"id": "bt_temple", "name": "Temple stone", "price": 550, "colors": ["#e0c48e", "#c98f4a", "#4c4f5e"]},
				{"id": "bt_kolam", "name": "Kolam", "price": 700, "colors": ["#b5452f", "#fff6e6", "#2f7a5f"]},
			]},
		],
		"achievements": [
			{"id": "first_break", "title": "First break", "desc": "Finish your first game.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "bricks_500", "title": "Demolition crew", "desc": "Break 500 bricks.", "coins": 40, "stat": "bricks", "goal": 500},
			{"id": "boss_1", "title": "Boss breaker", "desc": "Defeat a boss.", "coins": 60, "stat": "bosses", "goal": 1},
			{"id": "multi_5", "title": "Juggler", "desc": "Have 5 balls in play at once.", "coins": 30, "stat": "max_balls", "goal": 5},
			{"id": "stage_25", "title": "Halfway there", "desc": "Clear stage 25.", "coins": 60, "stat": "top_stage", "goal": 25},
		],
		"daily": {"title": "Daily wall", "base_target": 1500, "step": 250, "variants": 5, "reward": 50},
		"music": {
			"name": "bricks", "bpm": 124, "root": 62, "lead_wave": "pulse", "bass_wave": "saw",
			"lead": [0, null, 0, 7, null, 7, 5, null, 3, null, 3, 5, 7, -1, -1, null,
					0, null, 0, 7, null, 7, 10, null, 12, null, 10, 7, 5, -1, -1, null],
			"bass": [0, null, 0, null, 0, null, 0, null, -4, null, -4, null, -4, null, -4, null,
					-2, null, -2, null, -2, null, -2, null, -5, null, -5, null, -5, null, -5, null],
			"drums": "k.h.s.h.k.h.s.hhk.h.s.h.k.k.s.hs",
		},
	}
