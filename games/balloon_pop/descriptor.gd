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
		"hub_extras": "res://games/balloon_pop/balloon_events.gd",
		"coins_per_points": 25,
		"level_count": 40,
		"modes": [
			{"id": "endless", "title": "Endless", "icon": "play", "desc": "Survive as long as you can. The wind picks up over time."},
			{"id": "levels", "title": "Sky courses", "icon": "grid", "desc": "40 numbered courses. Reach the finish flag, hit the pop goal and grab stars for 3 stars."},
			{"id": "rush", "title": "Pop rush", "icon": "bolt", "desc": "60 seconds and lots of targets. Chain pops for big combos."},
			# Weekly sky event (balloon_events.gd); started from the Sky events screen, not a hub card.
			{"id": "event", "title": "Sky event", "icon": "calendar", "hidden": true, "desc": "This week's limited-time event."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Float", "text": "Hold anywhere to rise. Let go to drift down. Short taps make small hops.", "icon": "up"},
			{"title": "Pop targets", "text": "Fly into striped target balloons to pop them. Pop several quickly for a combo multiplier.", "icon": "balloon"},
			{"title": "Bonuses", "text": "Gold balloons drop coins, rainbow balloons give a bubble shield, magnet balloons pull nearby pickups to you, and stars are worth extra points.", "icon": "star"},
			{"title": "Sky courses", "text": "Each numbered course ends at a checkered finish line. Finish for 1 star, reach the pop goal for 2 and also collect the star goal for 3.", "icon": "grid"},
			{"title": "Stay safe", "text": "Thorny vines, spinning pinwheels and grumpy birds will pop you, and so will the spiky ground.", "icon": "close"},
			{"title": "Rides", "text": "Unlock rides with coins under Skins. Hot-air basket: survives one hit. Paper glider: falls slowly. Festival kite: pulls pickups in. Rocket pack: rises fast but is bigger. Daily runs always use the Classic balloon.", "icon": "palette"},
			{"title": "Sky events", "text": "A new limited-time event every Monday: Night Flight, Wind Storm, Reverse Gravity, Golden Rush and Boss Kite. Each has its own rules, three coin rewards a week and a badge for the top one.", "icon": "calendar"},
			{"title": "Gadgets", "text": "Buttons at the bottom right: Gust dash (Z) bursts forward through hazards, Slow time (X) slows the sky for 3 s, Pop burst (C, 2 per run) pops every balloon on screen.", "icon": "bolt"},
		],
		"controls": "Hold to rise, release to fall; gadget buttons (Z / X / C)",
		"skin_slots": [
			{"slot": "balloon", "title": "Balloons", "items": [
				{"id": "cherry", "name": "Cherry", "price": 0, "colors": ["#ff5a7a", "#ffd6e0"]},
				{"id": "minty", "name": "Minty", "price": 150, "colors": ["#5ee38a", "#d9ffe6"]},
				{"id": "grape", "name": "Grape", "price": 250, "colors": ["#b46cff", "#eadcff"]},
				{"id": "sunny", "name": "Sunny", "price": 350, "colors": ["#ffc93c", "#fff4c2"]},
				{"id": "sky", "name": "Sky", "price": 450, "colors": ["#3dc5ff", "#d6f3ff"]},
				{"id": "ghost", "name": "Ghosty", "price": 700, "colors": ["#e9ecff", "#9aa4c7"]},
			]},
			# Rides change how the balloon flies (traits live in BalloonGame.RIDES).
			# Daily runs always use the free Classic balloon so everyone flies the same.
			{"slot": "ride", "title": "Rides", "items": [
				{"id": "ride_classic", "name": "Classic", "price": 0, "colors": ["#ff5a7a", "#ffffff"], "desc": "The original. No tricks."},
				{"id": "ride_glider", "name": "Paper glider", "price": 300, "colors": ["#f4f6ff", "#7fe7ff"], "desc": "Falls much more slowly."},
				{"id": "ride_basket", "name": "Hot-air basket", "price": 450, "colors": ["#ff8f4a", "#8a5a3a"], "desc": "Survives one hit per run."},
				{"id": "ride_kite", "name": "Festival kite", "price": 600, "colors": ["#ffc93c", "#ff5a7a"], "desc": "Pulls nearby pickups in."},
				{"id": "ride_rocket", "name": "Rocket pack", "price": 900, "colors": ["#9aa4c7", "#ff7a3d"], "desc": "Rises fast, bigger hitbox."},
			]},
		],
		"missions": [
			{"id": "fly_500", "desc": "Fly 500 m in one run", "stat": "distance", "goal": 500, "per_run": true, "coins": 30},
			{"id": "pop_20", "desc": "Pop 20 balloons in one run", "stat": "pops", "goal": 20, "per_run": true, "coins": 40},
			{"id": "combo_5", "desc": "Reach a x5 combo", "stat": "combo", "goal": 5, "per_run": true, "coins": 40},
			{"id": "courses_5", "desc": "Clear 5 sky courses", "stat": "levels_cleared", "goal": 5, "coins": 60},
			{"id": "stars_8", "desc": "Collect 8 stars in one run", "stat": "stars_run", "goal": 8, "per_run": true, "coins": 50},
			{"id": "pops_300", "desc": "Pop 300 balloons in total", "stat": "pops", "goal": 300, "coins": 80},
			{"id": "fly_1500", "desc": "Fly 1,500 m in one run", "stat": "distance", "goal": 1500, "per_run": true, "coins": 100},
			{"id": "total_10k", "desc": "Fly 10,000 m in total", "stat": "total_distance", "goal": 10000, "coins": 120},
		],
		"achievements": [
			{"id": "first_float", "title": "Lift off", "desc": "Finish your first flight.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "pop_100", "title": "Pop star", "desc": "Pop 100 target balloons.", "coins": 40, "stat": "pops", "goal": 100},
			{"id": "combo_8", "title": "Pop chain", "desc": "Reach a x8 combo.", "coins": 40, "stat": "best_combo", "goal": 8},
			{"id": "dist_1500", "title": "Long haul", "desc": "Fly 1,500 m in one run.", "coins": 50, "stat": "best_distance", "goal": 1500},
			{"id": "course_20", "title": "Course pilot", "desc": "Clear sky course 20.", "coins": 60, "stat": "top_level", "goal": 20},
			{"id": "course_40", "title": "Sky champion", "desc": "Clear all 40 sky courses.", "coins": 150, "stat": "top_level", "goal": 40},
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
