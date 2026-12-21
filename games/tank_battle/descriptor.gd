extends RefCounted
## Mini Tank Battle — game 07. Top-down arena tank combat with base defence.


static func make() -> Dictionary:
	return {
		"id": "tank_battle",
		"title": "Mini Tank Battle",
		"tagline": "Hold the line! Defend your core against waves of toy tanks. 250 stages, 6 tanks to collect, a map editor, co-op for two.",
		"color": "#6c8cff",
		"color2": "#ffc93c",
		"icon": "tank",
		"orientation": "portrait",
		"theme": {"pattern": "diamonds"},
		"scene": "res://games/tank_battle/tank_game.gd",
		"coins_per_points": 100,
		"level_count": 250,
		"modes": [
			{"id": "levels", "title": "Continue", "icon": "play", "desc": "Resume at your highest unlocked stage."},
			{"id": "coop", "title": "Co-op (2 players)", "icon": "heart", "players": 2, "desc": "Two tanks on one phone. Defend the core together, stage after stage. Shared lives."},
			{"id": "survival", "title": "Survival", "icon": "heart", "desc": "Endless waves that keep getting tougher. How long can the core hold?"},
			{"id": "editor", "title": "Map editor", "icon": "grid", "practice": true, "desc": "Build your own arena, play it, and share it as a code."},
			{"id": "daily", "title": "Daily"},
		],
		"instructions": [
			{"title": "Drive & fire", "text": "Use the joystick to drive. Hold the fire button to shoot in the direction you're facing.", "icon": "tank"},
			{"title": "Protect the core", "text": "Enemies try to blast the glowing core at the bottom. If it's hit, the battle is lost.", "icon": "heart"},
			{"title": "Terrain", "text": "Bricks crumble in 2 hits. Steel needs power shells. Water blocks tanks but not shells. Bushes hide you. Red barrels explode.", "icon": "brick"},
			{"title": "Power-ups", "text": "Flashing enemies drop power-ups: Shield, Star (power shells), Bomb, Freeze, Shovel (steel walls round the core), +1 Life and Boat (drive over water for 20 s, or until it takes a hit for you).", "icon": "star"},
			{"title": "Weapons", "text": "Some wrecks drop crates with a new weapon: Spread, Rapid fire, Rockets (blast area), Ricochet shells and Mines. Ammo is shown under the arena. When it runs out you're back to the cannon.", "icon": "bomb"},
			{"title": "Co-op", "text": "Two players: each has a joystick and fire button on their side of the screen (or WASD + Space and arrows + Enter, or two gamepads). Lives are shared.", "icon": "heart"},
			{"title": "Tanks", "text": "Collect 6 tanks in Skins: Ranger (all-round), Hornet (fast, fast shells), Bulwark (2 extra armour, slow), Viper (quick reload), Mauler (heavy shells break steel) and Twinfang (two shells per shot). Daily always uses the Ranger so scores are fair; in co-op both tanks use player 1's tank.", "icon": "tank"},
			{"title": "Map editor", "text": "Paint bricks, steel, water, bushes and barrels, move the core and your start, and place up to 3 enemy spawns. Enemies must be able to reach the core. Keep 6 maps, play them and copy a TK1- code to share.", "icon": "grid"},
			{"title": "Upgrades", "text": "Spend coins on Armor, Reload, Engine and Power shells in the hub.", "icon": "bolt"},
		],
		"controls": "Joystick + fire button",
		"skin_slots": [
			{"slot": "tank", "title": "Tank paint", "items": [
				{"id": "azure", "name": "Azure", "price": 0, "colors": ["#3dc5ff", "#1f6f8b"]},
				{"id": "jungle", "name": "Jungle", "price": 250, "colors": ["#5ec27a", "#2f6b45"]},
				{"id": "desert", "name": "Desert", "price": 350, "colors": ["#e0b06a", "#8a5a3a"]},
				{"id": "royal", "name": "Royal", "price": 600, "colors": ["#b46cff", "#ffc93c"]},
			]},
			# Chassis stats live in tank_game.gd (CHASSIS); drawn in code in game.
			{"slot": "chassis", "title": "Tanks", "items": [
				{"id": "ranger", "name": "Ranger · all-round", "price": 0, "colors": ["#3dc5ff", "#9aa4c7", "#ffc93c"]},
				{"id": "hornet", "name": "Hornet · fast", "price": 300, "colors": ["#5ee38a", "#7fe7ff"]},
				{"id": "bulwark", "name": "Bulwark · armour", "price": 450, "colors": ["#9aa4c7", "#5f6788", "#c7cde6"]},
				{"id": "viper", "name": "Viper · quick reload", "price": 600, "colors": ["#ff5a7a", "#ffc93c"]},
				{"id": "mauler", "name": "Mauler · heavy shells", "price": 800, "colors": ["#ff8f4a", "#8a5a3a"]},
				{"id": "twinfang", "name": "Twinfang · twin shells", "price": 1000, "colors": ["#b46cff", "#7fe7ff"]},
			]},
		],
		"upgrades": [
			{"id": "armor", "name": "Armor", "desc": "+1 hit point per life.", "icon": "heart", "prices": [300, 700]},
			{"id": "reload", "name": "Reload", "desc": "Fire faster.", "icon": "restart", "prices": [200, 400, 700]},
			{"id": "engine", "name": "Engine", "desc": "Drive faster.", "icon": "right", "prices": [200, 450]},
			{"id": "power", "name": "Power shells", "desc": "Start every stage able to break steel.", "icon": "bolt", "prices": [900]},
		],
		"achievements": [
			{"id": "first_battle", "title": "Enlisted", "desc": "Finish your first battle.", "coins": 10, "stat": "games_played", "goal": 1},
			{"id": "kills_100", "title": "Tank buster", "desc": "Destroy 100 enemy tanks.", "coins": 50, "stat": "kills", "goal": 100},
			{"id": "boss_1", "title": "Giant slayer", "desc": "Defeat a boss tank.", "coins": 60, "stat": "bosses", "goal": 1},
			{"id": "stage_25", "title": "Veteran", "desc": "Clear stage 25.", "coins": 80, "stat": "top_stage", "goal": 25},
			{"id": "barrels_20", "title": "Demolitions", "desc": "Blow up 20 barrels.", "coins": 40, "stat": "barrels", "goal": 20},
		],
		"daily": {"title": "Daily skirmish", "base_target": 2500, "step": 400, "variants": 5, "reward": 50},
		"music": {
			"name": "tanks", "bpm": 132, "root": 55, "lead_wave": "square", "bass_wave": "saw",
			"lead": [0, null, 0, null, 3, null, 5, null, 7, -1, 5, null, 3, null, 0, null,
					-2, null, -2, null, 0, null, 3, null, 5, -1, 3, null, 0, -1, -1, null],
			"bass": [0, null, 0, 0, null, 0, 0, null, 0, null, 0, 0, null, 0, 0, null,
					-4, null, -4, -4, null, -4, -4, null, -5, null, -5, -5, null, -5, -5, null],
			"drums": "k.s.k.s.kks.k.s.k.s.k.s.kks.ksss",
		},
	}
