extends RefCounted
## Retro Highway — game 04. Top-down endless highway racer.


static func make() -> Dictionary:
	return {
		"id": "retro_highway",
		"title": "Retro Highway",
		"tagline": "Weave through traffic, skim past for near-miss bonuses and drive into the night.",
		"color": "#3ad1c8",
		"color2": "#ff5a7a",
		"icon": "car",
		"orientation": "portrait",
		"theme": {"pattern": "stripes"},
		"scene": "res://games/retro_highway/highway_game.gd",
		"coins_per_points": 200,
		"modes": [
			{"id": "endless", "title": "Endless", "icon": "play", "desc": "City, desert, coast and forest, then day turns to night."},
			{"id": "night", "title": "Night drive", "icon": "star", "desc": "Always night, with headlights only. Points x1.5."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Change lanes", "text": "Swipe left or right to switch lanes. Tilt steering can be turned on in Settings.", "icon": "left"},
			{"title": "Boost", "text": "Press and hold the screen to accelerate. Distance points double while boosting.", "icon": "bolt"},
			{"title": "Near misses", "text": "Pass right next to a car without touching it for a +50 bonus.", "icon": "star"},
			{"title": "Coins & upgrades", "text": "Collect coins on the road. Spend them on new vehicles and on Handling, Magnet, Armor and Coin value upgrades.", "icon": "coin"},
		],
		"controls": "Swipe, hold to boost, optional tilt",
		"skin_slots": [
			{"slot": "vehicle", "title": "Vehicles", "items": [
				{"id": "zip", "name": "Zip coupe", "price": 0, "shape": "coupe", "colors": ["#ff5a7a", "#ffd6e0"]},
				{"id": "bolt", "name": "Bolt muscle", "price": 300, "shape": "muscle", "colors": ["#ffc93c", "#2a1630"]},
				{"id": "dune", "name": "Dune buggy", "price": 500, "shape": "buggy", "colors": ["#ff8f4a", "#5ee38a"]},
				{"id": "hauler", "name": "Hauler van", "price": 700, "shape": "van", "colors": ["#6c8cff", "#f4f6ff"]},
				{"id": "nova", "name": "Nova super", "price": 1200, "shape": "super", "colors": ["#b46cff", "#3dfff0"]},
			]},
		],
		"upgrades": [
			{"id": "handling", "name": "Handling", "desc": "Faster lane changes.", "icon": "left", "prices": [100, 200, 350, 500]},
			{"id": "magnet", "name": "Coin magnet", "desc": "Pull in coins from nearby lanes.", "icon": "coin", "prices": [150, 300, 500]},
			{"id": "armor", "name": "Armor", "desc": "Start each run with a shield that absorbs one crash.", "icon": "heart", "prices": [300, 600]},
			{"id": "coin_value", "name": "Coin value", "desc": "+25% coins per pickup.", "icon": "star", "prices": [200, 400, 700]},
		],
		"missions": [
			{"id": "drive_2k", "desc": "Drive 2,000 m in one run", "stat": "distance", "goal": 2000, "per_run": true, "coins": 40},
			{"id": "coins_40", "desc": "Collect 40 coins in one run", "stat": "coins_run", "goal": 40, "per_run": true, "coins": 40},
			{"id": "near_5", "desc": "Get 5 near misses in one run", "stat": "near", "goal": 5, "per_run": true, "coins": 50},
			{"id": "total_10k", "desc": "Drive 10,000 m in total", "stat": "total_distance", "goal": 10000, "coins": 80},
			{"id": "night_1k", "desc": "Drive 1,000 m at night in one run", "stat": "night_distance", "goal": 1000, "per_run": true, "coins": 50},
			{"id": "near_50", "desc": "50 near misses in total", "stat": "near_total", "goal": 50, "coins": 80},
			{"id": "drive_5k", "desc": "Drive 5,000 m in one run", "stat": "distance", "goal": 5000, "per_run": true, "coins": 120},
		],
		"achievements": [
			{"id": "first_drive", "title": "License earned", "desc": "Finish your first drive.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "dist_3k", "title": "Road warrior", "desc": "Drive 3,000 m in one run.", "coins": 40, "stat": "best_distance", "goal": 3000},
			{"id": "near_10", "title": "Close shave", "desc": "10 near misses in one run.", "coins": 40, "stat": "best_near", "goal": 10},
			{"id": "collector", "title": "Garage", "desc": "Own 3 vehicles.", "coins": 50, "stat": "vehicles", "goal": 3},
			{"id": "night_owl", "title": "Night owl", "desc": "Drive 5,000 m at night in total.", "coins": 50, "stat": "night_total", "goal": 5000},
		],
		"daily": {"title": "Rush hour", "base_target": 2500, "step": 400, "variants": 5, "reward": 50},
		"music": {
			"name": "highway", "bpm": 140, "root": 57, "lead_wave": "saw", "bass_wave": "square",
			"lead": [12, null, 12, 14, 15, null, 14, 12, 10, null, 10, 12, 14, -1, 12, null,
					12, null, 12, 14, 15, null, 17, 19, 17, null, 15, 14, 12, -1, -1, null],
			"bass": [0, 0, null, 0, 0, null, 0, 0, -2, -2, null, -2, -2, null, -2, -2,
					-4, -4, null, -4, -4, null, -4, -4, -5, -5, null, -5, -5, null, -5, -5],
			"drums": "k.hhs.hhk.hhs.hhk.hhs.hhk.kks.ss",
		},
	}
