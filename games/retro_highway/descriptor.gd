extends RefCounted
## Retro Highway — game 04. Top-down endless highway racer.


## The garage: 37 vehicles (12 from v1.2, 8 added in v1.3, 17 in v1.4), each drawn in code (see highway_game._draw_car)
## with its own stats. top = top speed, accel = how fast it reaches it,
## grip = lane-change speed (all x1.0 = the starter coupe), w / len = body
## size as a share of a lane, armor = shield charges at the start of a run.
const VEHICLES := [
	{"id": "zip", "name": "Zip coupe", "price": 0, "shape": "coupe", "colors": ["#ff5a7a", "#ffd6e0"],
		"stats": {"top": 1.0, "accel": 1.0, "grip": 1.0, "w": 0.6, "len": 1.0, "armor": 0}},
	{"id": "bolt", "name": "Bolt muscle", "price": 300, "shape": "muscle", "colors": ["#ffc93c", "#2a1630"],
		"stats": {"top": 1.08, "accel": 1.15, "grip": 0.85, "w": 0.62, "len": 1.05, "armor": 0}},
	{"id": "dune", "name": "Dune buggy", "price": 500, "shape": "buggy", "colors": ["#ff8f4a", "#5ee38a"],
		"stats": {"top": 0.95, "accel": 1.25, "grip": 1.15, "w": 0.58, "len": 0.9, "armor": 0}},
	{"id": "hauler", "name": "Hauler van", "price": 700, "shape": "van", "colors": ["#6c8cff", "#f4f6ff"],
		"stats": {"top": 0.92, "accel": 0.85, "grip": 0.9, "w": 0.66, "len": 1.25, "armor": 0}},
	{"id": "nova", "name": "Nova super", "price": 1200, "shape": "super", "colors": ["#b46cff", "#3dfff0"],
		"stats": {"top": 1.15, "accel": 1.3, "grip": 1.1, "w": 0.6, "len": 1.0, "armor": 0}},
	{"id": "auto", "name": "Auto rickshaw", "price": 400, "shape": "rickshaw", "colors": ["#ffd23c", "#2f9e5a"],
		"stats": {"top": 0.85, "accel": 1.1, "grip": 1.3, "w": 0.5, "len": 0.85, "armor": 0}},
	{"id": "thumper", "name": "Thumper cruiser bike", "price": 650, "shape": "cruiser", "colors": ["#2a2a3a", "#c9a24a"],
		"stats": {"top": 1.05, "accel": 1.2, "grip": 1.4, "w": 0.34, "len": 0.75, "armor": 0}},
	{"id": "heritage", "name": "Heritage taxi", "price": 550, "shape": "taxi", "colors": ["#1b1b2b", "#ffd23c"],
		"stats": {"top": 0.9, "accel": 0.9, "grip": 0.95, "w": 0.62, "len": 1.1, "armor": 0}},
	{"id": "coach", "name": "Intercity coach", "price": 900, "shape": "bus", "colors": ["#ff7a2f", "#f4f6ff"],
		"stats": {"top": 0.88, "accel": 0.75, "grip": 0.8, "w": 0.7, "len": 1.7, "armor": 1}},
	{"id": "ranch", "name": "Ranch pickup", "price": 450, "shape": "pickup", "colors": ["#3a7bd5", "#d9e1ff"],
		"stats": {"top": 1.0, "accel": 1.05, "grip": 0.95, "w": 0.64, "len": 1.2, "armor": 0}},
	{"id": "monsoon", "name": "Monsoon SUV", "price": 800, "shape": "suv", "colors": ["#3d8f6b", "#e9dcc0"],
		"stats": {"top": 0.98, "accel": 0.95, "grip": 1.05, "w": 0.66, "len": 1.15, "armor": 0}},
	{"id": "apex", "name": "Apex racer", "price": 1800, "shape": "racer", "colors": ["#ff3d3d", "#f4f6ff"],
		"stats": {"top": 1.22, "accel": 1.35, "grip": 1.2, "w": 0.56, "len": 1.05, "armor": 0}},
	# v1.3
	{"id": "zippy", "name": "Zippy scooter", "price": 350, "shape": "scooter", "colors": ["#5ee3c8", "#f4f6ff"],
		"stats": {"top": 0.86, "accel": 1.32, "grip": 1.5, "w": 0.3, "len": 0.68, "armor": 0}},
	{"id": "pebble", "name": "Pebble hatchback", "price": 380, "shape": "hatch", "colors": ["#ff9ad5", "#3a2f5a"],
		"stats": {"top": 0.94, "accel": 1.12, "grip": 1.18, "w": 0.54, "len": 0.84, "armor": 0}},
	{"id": "sunset", "name": "Sunset roadster", "price": 1400, "shape": "roadster", "colors": ["#ff7a3d", "#ffe0b3"],
		"stats": {"top": 1.12, "accel": 1.18, "grip": 1.12, "w": 0.58, "len": 0.98, "armor": 0}},
	{"id": "trail", "name": "Trail 4x4", "price": 950, "shape": "jeep", "colors": ["#6b8f3d", "#e9dcc0"],
		"stats": {"top": 0.96, "accel": 1.06, "grip": 1.08, "w": 0.62, "len": 1.0, "armor": 1}},
	{"id": "gala", "name": "Gala limousine", "price": 1300, "shape": "limo", "colors": ["#f4f6ff", "#1b1b2b"],
		"stats": {"top": 1.04, "accel": 0.8, "grip": 0.76, "w": 0.62, "len": 1.62, "armor": 0}},
	{"id": "parcel", "name": "Parcel box truck", "price": 850, "shape": "boxtruck", "colors": ["#ffd23c", "#6b4a2a"],
		"stats": {"top": 0.86, "accel": 0.78, "grip": 0.84, "w": 0.68, "len": 1.45, "armor": 1}},
	{"id": "bastion", "name": "Bastion armored car", "price": 1600, "shape": "armored", "colors": ["#5a6380", "#c9d1e6"],
		"stats": {"top": 0.9, "accel": 0.82, "grip": 0.88, "w": 0.68, "len": 1.25, "armor": 2}},
	{"id": "comet", "name": "Comet hypercar", "price": 2600, "shape": "hyper", "colors": ["#3dfff0", "#1b1b2b"],
		"stats": {"top": 1.3, "accel": 1.45, "grip": 1.25, "w": 0.58, "len": 1.0, "armor": 0}},
	# v1.4
	{"id": "kei", "name": "Kei microvan", "price": 320, "shape": "kei", "colors": ["#9fe3ff", "#f4f6ff"],
		"stats": {"top": 0.84, "accel": 1.0, "grip": 1.22, "w": 0.52, "len": 0.9, "armor": 0}},
	{"id": "bubble", "name": "Bubble classic", "price": 420, "shape": "bubble", "colors": ["#ff8f6b", "#fff1d6"],
		"stats": {"top": 0.9, "accel": 1.04, "grip": 1.1, "w": 0.56, "len": 0.88, "armor": 0}},
	{"id": "kart", "name": "Kart sprint", "price": 450, "shape": "kart", "colors": ["#3dd68c", "#ffd23c"],
		"stats": {"top": 0.92, "accel": 1.38, "grip": 1.44, "w": 0.44, "len": 0.66, "armor": 0}},
	{"id": "wagon", "name": "Estate wagon", "price": 480, "shape": "wagon", "colors": ["#a0522d", "#e9dcc0"],
		"stats": {"top": 0.97, "accel": 0.96, "grip": 1.0, "w": 0.6, "len": 1.18, "armor": 0}},
	{"id": "tractor", "name": "Field tractor", "price": 520, "shape": "tractor", "colors": ["#3d9e4a", "#ffd23c"],
		"stats": {"top": 0.78, "accel": 0.9, "grip": 0.92, "w": 0.64, "len": 0.95, "armor": 1}},
	{"id": "scoop", "name": "Scoop ice-cream truck", "price": 600, "shape": "icecream", "colors": ["#ffb3d9", "#f4f6ff"],
		"stats": {"top": 0.82, "accel": 0.8, "grip": 0.86, "w": 0.66, "len": 1.3, "armor": 0}},
	{"id": "sidecar", "name": "Sidecar bike", "price": 700, "shape": "sidecar", "colors": ["#7a4a2a", "#e9dcc0"],
		"stats": {"top": 0.98, "accel": 1.16, "grip": 1.24, "w": 0.5, "len": 0.8, "armor": 0}},
	{"id": "camper", "name": "Wanderer camper", "price": 750, "shape": "camper", "colors": ["#5ec2b0", "#fff6e0"],
		"stats": {"top": 0.86, "accel": 0.82, "grip": 0.9, "w": 0.66, "len": 1.35, "armor": 0}},
	{"id": "medic", "name": "Rapid ambulance", "price": 1050, "shape": "ambulance", "colors": ["#f4f6ff", "#ff3d3d"],
		"stats": {"top": 1.0, "accel": 0.92, "grip": 0.94, "w": 0.66, "len": 1.3, "armor": 1}},
	{"id": "rally", "name": "Rally hatch", "price": 1100, "shape": "rally", "colors": ["#1f5fbf", "#ffd23c"],
		"stats": {"top": 1.06, "accel": 1.28, "grip": 1.32, "w": 0.56, "len": 0.9, "armor": 0}},
	{"id": "tanker", "name": "Fuel tanker", "price": 1150, "shape": "tanker", "colors": ["#c9d1e6", "#ff7a2f"],
		"stats": {"top": 0.84, "accel": 0.72, "grip": 0.74, "w": 0.7, "len": 1.75, "armor": 1}},
	{"id": "blaze", "name": "Blaze fire engine", "price": 1250, "shape": "fire", "colors": ["#e0262f", "#f4f6ff"],
		"stats": {"top": 0.94, "accel": 0.78, "grip": 0.78, "w": 0.7, "len": 1.6, "armor": 1}},
	{"id": "volt", "name": "Volt EV", "price": 1350, "shape": "ev", "colors": ["#e8ecf8", "#3dbbff"],
		"stats": {"top": 1.02, "accel": 1.4, "grip": 1.0, "w": 0.6, "len": 1.05, "armor": 0}},
	{"id": "stomper", "name": "Stomper monster truck", "price": 1450, "shape": "monster", "colors": ["#8a3dff", "#5ee38a"],
		"stats": {"top": 0.96, "accel": 1.0, "grip": 0.86, "w": 0.7, "len": 1.1, "armor": 1}},
	{"id": "streak", "name": "Streak sport bike", "price": 1500, "shape": "sportbike", "colors": ["#ff3d7f", "#1b1b2b"],
		"stats": {"top": 1.14, "accel": 1.34, "grip": 1.46, "w": 0.32, "len": 0.72, "armor": 0}},
	{"id": "grand", "name": "Grand tourer", "price": 1900, "shape": "gt", "colors": ["#1b4d3e", "#d9c27a"],
		"stats": {"top": 1.18, "accel": 1.22, "grip": 1.08, "w": 0.6, "len": 1.08, "armor": 0}},
	{"id": "nitro", "name": "Nitro dragster", "price": 2200, "shape": "dragster", "colors": ["#ffd23c", "#ff3d3d"],
		"stats": {"top": 1.26, "accel": 1.42, "grip": 0.82, "w": 0.5, "len": 1.2, "armor": 0}},
]


## Garage items with a one-line stat summary for the shop card.
static func vehicles() -> Array:
	var out: Array = []
	for v in VEHICLES:
		var it: Dictionary = v.duplicate(true)
		var s: Dictionary = it.stats
		var nums: Array = [int(round(s.top * 100)), int(round(s.accel * 100)), int(round(s.grip * 100))]
		var shield: Variant = [" · +%d shield", [int(s.armor)]] if int(s.armor) > 0 else ""
		it["desc"] = "Spd %d · Acc %d · Grip %d%s" % (nums + [" · +%d shield" % int(s.armor) if int(s.armor) > 0 else ""])
		# The shop card translates this (UIKit.tr_format): the English line above is for code and tests.
		it["desc_format"] = ["Spd %d · Acc %d · Grip %d%s", nums + [shield]]
		out.append(it)
	return out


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
		"hub_extras": "res://games/retro_highway/highway_language.gd",
		"online": {"desc": "Race a friend on the same road, live. First to 2,000 m wins."},
		"modes": [
			{"id": "endless", "title": "Endless", "icon": "play", "desc": "City, desert, coast and forest, then day turns to night."},
			{"id": "night", "title": "Night drive", "icon": "star", "desc": "Always night, with headlights only. Points x1.5."},
			{"id": "trial", "title": "Time trial", "icon": "bolt", "desc": "Race 3,000 m against the clock. Checkpoints add time; crashes cost time. Finish to bank a time bonus."},
			{"id": "police", "title": "Police chase", "icon": "heart", "desc": "A patrol car is on your tail. Near misses and boosting shake it off. Points x1.2."},
			{"id": "twoway", "title": "Two-way", "icon": "right", "desc": "The left lanes carry oncoming traffic. Drive against it for double distance points and bigger near misses."},
			{"id": "career", "title": "Career", "icon": "trophy", "practice": true, "desc": "30 missions in a fixed order across every mode. Coins for each, a new vehicle every 10."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Change lanes", "text": "Swipe left or right to switch lanes. Tilt steering can be turned on in Settings.", "icon": "left"},
			{"title": "Boost", "text": "Press and hold the screen to accelerate. Distance points double while boosting.", "icon": "bolt"},
			{"title": "Near misses", "text": "Pass right next to a car without touching it for a +50 bonus.", "icon": "star"},
			{"title": "Time trial", "text": "Reach the 3,000 m flag before the clock runs out. Each checkpoint gate adds time and a crash costs 5 s. Your score is the distance plus a finish bonus of 2,000 + 50 per second left.", "icon": "bolt"},
			{"title": "Police chase", "text": "The patrol car closes in all the time. Boost and skim past traffic for near misses to pull away. If it catches you, you're busted.", "icon": "heart"},
			{"title": "Two-way", "text": "The two left lanes carry oncoming traffic, which closes in fast. Driving in them doubles distance points and near misses there are worth +100.", "icon": "right"},
			{"title": "Career", "text": "Play 30 missions in order from the Career card. Each mission has one goal in one mode. Clear it to earn coins and open the next one.", "icon": "trophy"},
			{"title": "Coins & upgrades", "text": "Collect coins on the road. Spend them on 37 vehicles in the garage (each with its own top speed, acceleration, grip and size) and on Handling, Magnet, Armor and Coin value upgrades.", "icon": "coin"},
		],
		"controls": "Swipe, hold to boost, optional tilt",
		"skin_slots": [
			{"slot": "vehicle", "title": "Garage", "items": vehicles()},
			{"slot": "paint", "title": "Paint", "items": [
				{"id": "paint_factory", "name": "Factory", "price": 0, "factory": true, "colors": ["#9aa4c7", "#f4f6ff"]},
				{"id": "paint_cherry", "name": "Cherry", "price": 120, "colors": ["#ff3d5a", "#ffe0e6"]},
				{"id": "paint_mint", "name": "Mint", "price": 120, "colors": ["#3dd68c", "#1b3a2a"]},
				{"id": "paint_midnight", "name": "Midnight", "price": 200, "colors": ["#2a2f6b", "#7fe7ff"]},
				{"id": "paint_sunburst", "name": "Sunburst", "price": 250, "colors": ["#ffb13d", "#ff5a3d"]},
				{"id": "paint_chrome", "name": "Chrome", "price": 400, "colors": ["#c9d1e6", "#5a6380"]},
				{"id": "paint_flame", "name": "Flames", "price": 500, "pattern": "flames", "colors": ["#1b1b2b", "#ff8f3d"]},
			]},
			{"slot": "wheels", "title": "Wheels", "items": [
				{"id": "wheel_std", "name": "Standard", "price": 0, "style": "std", "colors": ["#1b1b2b", "#5a6380"]},
				{"id": "wheel_chrome", "name": "Chrome rims", "price": 150, "style": "rim", "colors": ["#1b1b2b", "#d9e1ff"]},
				{"id": "wheel_gold", "name": "Gold rims", "price": 300, "style": "rim", "colors": ["#1b1b2b", "#ffc93c"]},
				{"id": "wheel_white", "name": "Whitewalls", "price": 250, "style": "white", "colors": ["#1b1b2b", "#f4f6ff"]},
				{"id": "wheel_neon", "name": "Neon glow", "price": 450, "style": "neon", "colors": ["#1b1b2b", "#3dfff0"]},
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
			{"id": "trial_finish", "desc": "Finish a time trial", "stat": "trial_finish", "goal": 1, "per_run": true, "coins": 60},
			{"id": "police_1500", "desc": "Stay free for 1,500 m in a police chase", "stat": "police_distance", "goal": 1500, "per_run": true, "coins": 60},
		],
		"achievements": [
			{"id": "first_drive", "title": "License earned", "desc": "Finish your first drive.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "dist_3k", "title": "Road warrior", "desc": "Drive 3,000 m in one run.", "coins": 40, "stat": "best_distance", "goal": 3000},
			{"id": "near_10", "title": "Close shave", "desc": "10 near misses in one run.", "coins": 40, "stat": "best_near", "goal": 10},
			{"id": "collector", "title": "Garage", "desc": "Own 3 vehicles.", "coins": 50, "stat": "vehicles", "goal": 3},
			{"id": "career_10", "title": "Career driver", "desc": "Complete 10 career missions.", "coins": 60, "stat": "career_done", "goal": 10},
			{"id": "wrong_way", "title": "Wrong way hero", "desc": "Drive 1,000 m in oncoming lanes in one run.", "coins": 50, "stat": "best_oncoming", "goal": 1000},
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
