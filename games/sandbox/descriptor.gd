extends RefCounted
## Framework sandbox: a tiny but complete tap game used to exercise every
## shared system (modes, levels, daily, skins, achievements, pause, game over).
## Debug builds only — it never ships in a release APK.


static func make() -> Dictionary:
	return {
		"id": "sandbox",
		"title": "Pop Lab",
		"tagline": "Framework test game: pop the bubbles before they fade.",
		"color": "#6c8cff",
		"color2": "#3ad1c8",
		"icon": "bolt",
		"orientation": "portrait",
		"theme": {"pattern": "dots"},
		"scene": "res://games/sandbox/sandbox_game.gd",
		"dev_only": true,
		"difficulty_modes": false,
		"coins_per_points": 20,
		"level_count": 6,
		"modes": [
			{"id": "endless", "title": "Endless", "icon": "play", "desc": "Three lives. It keeps getting faster."},
			{"id": "time", "title": "Time attack", "icon": "bolt", "desc": "Score as much as you can in 30 seconds."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Pop bubbles", "text": "Tap bubbles before they shrink away. Quick pops build a combo multiplier.", "icon": "bolt"},
			{"title": "Avoid bombs", "text": "Dark bubbles with a cross cost a life. Gold bubbles give a coin.", "icon": "heart"},
			{"title": "Pause anytime", "text": "Use the pause button or your phone's back button to pause.", "icon": "pause"},
		],
		"controls": "Tap",
		"skin_slots": [
			{"slot": "bubbles", "title": "Bubble colours", "items": [
				{"id": "classic", "name": "Classic", "price": 0, "colors": ["#ff5a7a", "#ffc93c", "#3ad1c8"]},
				{"id": "neon", "name": "Neon", "price": 150, "colors": ["#39ff88", "#ff3df2", "#3dc5ff"]},
				{"id": "candy", "name": "Candy", "price": 300, "colors": ["#ffb3c7", "#c9b3ff", "#b3f0ff"]},
			]},
		],
		"achievements": [
			{"id": "first_run", "title": "Lab coat", "desc": "Finish your first run.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "score_300", "title": "Bubble boss", "desc": "Score 300 in one run.", "coins": 25, "stat": "best_score", "goal": 300},
			{"id": "pops_100", "title": "Pop culture", "desc": "Pop 100 bubbles in total.", "coins": 25, "stat": "pops", "goal": 100},
			{"id": "combo_8", "title": "Chain reaction", "desc": "Reach a x8 combo.", "coins": 30},
		],
		"daily": {"title": "Seeded pop", "base_target": 200, "step": 40, "variants": 5, "reward": 40},
		"music": {
			"name": "sandbox", "bpm": 128, "root": 62, "lead_wave": "square", "bass_wave": "tri",
			"lead": [0, null, 7, null, 12, null, 7, null, 3, null, 10, null, 15, -1, 12, null,
					0, null, 7, null, 12, null, 14, null, 15, null, 14, null, 12, -1, -1, null],
			"bass": [0, null, null, null, 0, null, null, null, 3, null, null, null, 5, null, 7, null,
					0, null, null, null, 0, null, null, null, 8, null, null, null, 7, null, 5, null],
			"drums": "k.h.s.h.k.h.s.h.k.h.s.h.k.k.s.h.",
		},
	}
