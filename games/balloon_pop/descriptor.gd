extends RefCounted
## Balloon Pop — game 05. Hold-to-float survival with targets to pop.


static func make() -> Dictionary:
	return {
		"id": "balloon_pop",
		"title": "Balloon Pop",
		"tagline": "Float through the sky, pop target balloons and dodge the pokey stuff.",
		"color": "#ff5a7a",
		"color2": "#7fe7ff",
		"icon": "balloon",
		"orientation": "portrait",
		"theme": {"pattern": "clouds"},
		"scene": "res://games/balloon_pop/balloon_game.gd",
		"coins_per_points": 25,
		"modes": [
			{"id": "endless", "title": "Endless", "icon": "play", "desc": "Survive as long as you can. The wind picks up over time."},
			{"id": "rush", "title": "Pop rush", "icon": "bolt", "desc": "60 seconds and lots of targets. Chain pops for big combos."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Float", "text": "Hold anywhere to rise. Let go to drift down. Short taps make small hops.", "icon": "up"},
			{"title": "Pop targets", "text": "Fly into striped target balloons to pop them. Pop several quickly for a combo multiplier.", "icon": "balloon"},
			{"title": "Bonuses", "text": "Gold balloons drop coins, rainbow balloons give a bubble shield, and stars are worth extra points.", "icon": "star"},
			{"title": "Stay safe", "text": "Thorny vines, spinning pinwheels and grumpy birds will pop you, and so will the spiky ground.", "icon": "close"},
		],
		"controls": "Hold to rise, release to fall",
		"skin_slots": [
			{"slot": "balloon", "title": "Balloons", "items": [
				{"id": "cherry", "name": "Cherry", "price": 0, "colors": ["#ff5a7a", "#ffd6e0"]},
				{"id": "minty", "name": "Minty", "price": 150, "colors": ["#5ee38a", "#d9ffe6"]},
				{"id": "grape", "name": "Grape", "price": 250, "colors": ["#b46cff", "#eadcff"]},
				{"id": "sunny", "name": "Sunny", "price": 350, "colors": ["#ffc93c", "#fff4c2"]},
				{"id": "sky", "name": "Sky", "price": 450, "colors": ["#3dc5ff", "#d6f3ff"]},
				{"id": "ghost", "name": "Ghosty", "price": 700, "colors": ["#e9ecff", "#9aa4c7"]},
			]},
		],
		"achievements": [
			{"id": "first_float", "title": "Lift off", "desc": "Finish your first flight.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "pop_100", "title": "Pop star", "desc": "Pop 100 target balloons.", "coins": 40, "stat": "pops", "goal": 100},
			{"id": "combo_8", "title": "Pop chain", "desc": "Reach a x8 combo.", "coins": 40, "stat": "best_combo", "goal": 8},
			{"id": "dist_1500", "title": "Long haul", "desc": "Fly 1,500 m in one run.", "coins": 50, "stat": "best_distance", "goal": 1500},
			{"id": "collector", "title": "Balloon collector", "desc": "Own 4 balloon skins.", "coins": 50, "stat": "skins", "goal": 4},
		],
		"daily": {"title": "Sky course", "base_target": 600, "step": 120, "variants": 5, "reward": 50},
		"music": {
			"name": "balloon", "bpm": 116, "root": 65, "lead_wave": "tri", "bass_wave": "tri",
			"lead": [0, null, 4, null, 7, null, 12, -1, 11, null, 7, null, 4, -1, -1, null,
					5, null, 9, null, 12, null, 14, -1, 12, null, 9, null, 7, -1, -1, null],
			"bass": [0, null, null, null, 7, null, null, null, 0, null, null, null, 7, null, null, null,
					5, null, null, null, 12, null, null, null, 7, null, null, null, 2, null, null, null],
			"drums": "k...h...s...h...k...h.k.s...h.h.",
		},
	}
