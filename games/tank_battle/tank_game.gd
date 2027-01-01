extends BaseGame
## Mini Tank Battle. 13x13 tile arena, continuous 4-way tank movement with
## axis snapping, shells vs destructible terrain, chain-reacting barrels,
## enemy waves with patrol / detect / aim / dig AI that improves per stage.

const HALF := 0.42                 # tank half-size in cells
const PLAYER_SPEED := 3.4
const PLAYER_SHELL := 11.0
const PLAYER_RELOAD := 0.5
const SPAWN_TIME := 1.0
const POWER_LIFE := 12.0
const POWERS := ["shield", "star", "bomb", "freeze", "shovel", "life", "boat"]
const POWER_COLORS := {"shield": "#7fe7ff", "star": "#ffc93c", "bomb": "#ff5a7a", "freeze": "#bfefff", "shovel": "#c9965a", "life": "#5ee38a", "boat": "#e0b06a"}
const POWER_ICON := {"shield": "heart", "star": "star", "bomb": "bolt", "freeze": "pause", "shovel": "grid", "life": "plus", "boat": "up"}
## Boat power-up (like Battle City's ship): drive over water for BOAT_TIME
## seconds or until the first hit, which the boat absorbs. A tank left on
## water when the boat ends can still drive back to land, but not further in.
const BOAT_TIME := 20.0
## Player chassis (skin slot "chassis", bought and equipped in the Skins shop).
## speed and reload are multipliers, armor is extra hit points, shell is the
## cannon's shell type: standard, fast (+40% shell speed), heavy (power shells
## that break steel, one at a time) or twin (two parallel shells per shot).
## Daily always uses the stock Ranger so scores compare fairly; in co-op both
## tanks share player 1's chassis so the two players are on equal footing.
##
## v1.4 shell types: bounce (ricochets off steel and walls once), rear (one
## shell forward, one backward), pierce (passes through the first tank it
## hits), blast (a slow shell that explodes like a rocket) and stun (freezes
## the enemy it hits for STUN_TIME). Optional passives: spawn_shield (seconds
## of shield at each spawn, default 3), regen (seconds to repair 1 hit point,
## up to the tank's full armour), start_weapon (every life and stage starts
## with that weapon's crate ammo if it's on the cannon) and amphibious (drives
## on water). earn_stage: never sold; granted by clearing that Continue stage.
const CHASSIS := {
	"ranger":   {"speed": 1.0,  "armor": 0, "reload": 1.0,  "shell": "standard"},
	"hornet":   {"speed": 1.3,  "armor": 0, "reload": 1.0,  "shell": "fast"},
	"bulwark":  {"speed": 0.8,  "armor": 2, "reload": 1.2,  "shell": "standard"},
	"viper":    {"speed": 1.1,  "armor": 0, "reload": 0.65, "shell": "standard"},
	"mauler":   {"speed": 0.85, "armor": 1, "reload": 1.35, "shell": "heavy"},
	"twinfang": {"speed": 1.0,  "armor": 0, "reload": 1.15, "shell": "twin"},
	# v1.4: bought with coins
	"aegis":    {"speed": 0.9,  "armor": 1, "reload": 1.1,  "shell": "standard", "spawn_shield": 8.0},
	"carom":    {"speed": 1.0,  "armor": 0, "reload": 1.05, "shell": "bounce"},
	"blaster":  {"speed": 1.05, "armor": 0, "reload": 1.0,  "shell": "standard", "start_weapon": "rocket"},
	"janus":    {"speed": 0.95, "armor": 1, "reload": 1.1,  "shell": "rear"},
	"mender":   {"speed": 0.9,  "armor": 1, "reload": 1.1,  "shell": "standard", "regen": 10.0},
	"lancer":   {"speed": 1.05, "armor": 0, "reload": 1.25, "shell": "pierce"},
	"howitzer": {"speed": 0.75, "armor": 1, "reload": 1.6,  "shell": "blast"},
	# v1.4: earned by clearing stages in Continue
	"otter":    {"speed": 1.15, "armor": 0, "reload": 0.95, "shell": "standard", "amphibious": true, "earn_stage": 50},
	"frostbite": {"speed": 1.0, "armor": 0, "reload": 1.1,  "shell": "stun", "earn_stage": 100},
	"titan":    {"speed": 0.7,  "armor": 3, "reload": 1.3,  "shell": "heavy", "earn_stage": 150},
	"phantom":  {"speed": 1.25, "armor": 0, "reload": 0.8,  "shell": "pierce", "spawn_shield": 5.0, "earn_stage": 250},
}
const STUN_TIME := 2.5


## Chassis ids earned by clearing stage <= top_stage (in stage order).
static func earned_chassis(top_stage: int) -> Array:
	var out: Array = []
	for id in CHASSIS:
		var st := int(CHASSIS[id].get("earn_stage", 0))
		if st > 0 and st <= top_stage:
			out.append(id)
	return out
const DEFAULT_CHASSIS := "ranger"
## Weapon arsenal. "cannon" is the default (endless ammo); the rest come from
## weapon crates dropped by flashing tanks and run out.
const WEAPONS := {
	"cannon": {"name": "Cannon", "ammo": 0, "color": "#ffc93c", "icon": "bolt"},
	"spread": {"name": "Spread", "ammo": 24, "color": "#5ee38a", "icon": "grid"},
	"rapid": {"name": "Rapid", "ammo": 45, "color": "#7fe7ff", "icon": "right"},
	"rocket": {"name": "Rockets", "ammo": 8, "color": "#ff8f4a", "icon": "bomb"},
	"bounce": {"name": "Ricochet", "ammo": 24, "color": "#b46cff", "icon": "restart"},
	"mine": {"name": "Mines", "ammo": 5, "color": "#ff5a7a", "icon": "medal"},
}
const WEAPON_DROPS := ["spread", "rapid", "rocket", "bounce", "mine"]
const MINE_LIFE := 30.0
const P2_COLORS := ["#ff9f5a", "#8a4a1f"]

var grid: Array
var stage_data: Dictionary
var stage := 1
var player: Dictionary = {}
var player2: Dictionary = {}            # co-op only
var mines: Array[Dictionary] = []       # {pos, life}
var base_hp := 1                        # core armour (Easy: 3 hits)
var drops := 0
var enemies: Array[Dictionary] = []
var shells: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var roster: Array[String] = []
var lives := 3
var deaths := 0
var kills := 0
var spawn_t := 0.5
var spawn_i := 0
var freeze_t := 0.0
var shovel_t := 0.0
var base_alive := true
var cell := 52.0
var origin := Vector2.ZERO
var wave := 1
var _stick: TouchControls.Joystick
var _fire: TouchControls.ActionButton
var _stick2: TouchControls.Joystick
var _fire2: TouchControls.ActionButton
var _colors: Array = []
var _t := 0.0
var _armor := 0
var _reload_lv := 0
var _engine := 0
var _power_lv := 0
var chassis_id := DEFAULT_CHASSIS
## Arena layout: the generated stages use TankLevels' fixed cells, custom maps their own.
var base_cell := TankLevels.BASE_CELL
var spawns: Array[Vector2i] = []
var player_spawn := TankLevels.PLAYER_SPAWN
var editing := false          # mode "editor": this node only hosts the map editor
var _editor: Control
const EDITOR := preload("res://games/tank_battle/tank_editor.gd")
const Cup := preload("res://games/tank_battle/tank_cup.gd")
var cup: Dictionary = {}             # Tank Cup: {ok, attempt, week, seed, arena} from Cup.begin_attempt()
var cup_result: Dictionary = {}
const Codes := preload("res://games/tank_battle/tank_codes.gd")


# --- map editor host -----------------------------------------------------------

## The hub's "Map editor" mode starts this scene with mode "editor"; it then
## shows the editor screen instead of a run.
func _ready() -> void:
	if str(Router.params.get("mode", "")) == "editor":
		editing = true
		game_id = str(Router.params.get("game_id", "tank_battle"))
		game = Games.get_game(game_id)
		mode = "editor"
		var layer := CanvasLayer.new()
		add_child(layer)
		_editor = EDITOR.new()
		layer.add_child(_editor)
		return
	super._ready()


func handle_back() -> bool:
	if editing:
		return _editor.handle_back()
	return super.handle_back()


# --- setup -------------------------------------------------------------------

func _game_setup() -> void:
	if mode == Cup.MODE:
		# Same arena and waves for everyone this week, Normal rules, one attempt used.
		difficulty = "normal"
		cup = Cup.begin_attempt()
		seed_value = int(cup.seed)
		rng.seed = seed_value
		if not cup.ok:
			record_score = false
			_cup_refused.call_deferred()
	_colors = equipped("tank").get("colors", ["#3dc5ff", "#1f6f8b"])
	_armor = Economy.upgrade_level(game_id, "armor")
	_reload_lv = Economy.upgrade_level(game_id, "reload")
	_engine = Economy.upgrade_level(game_id, "engine")
	_power_lv = Economy.upgrade_level(game_id, "power")
	if mode == "daily" or mode == Cup.MODE:   # same stage for everyone: starter tank, no upgrades (global boards)
		_armor = 0
		_reload_lv = 0
		_engine = 0
		_power_lv = 0
	if mode == "custom":
		record_score = false     # custom maps are practice: no scores, stars or unlocks
	# Earned tanks for stages already cleared (e.g. saves from before v1.4).
	for id in earned_chassis(Progression.unlocked(game_id) - 1):
		Economy.grant(game_id, id)
	chassis_id = DEFAULT_CHASSIS if mode == "daily" or mode == Cup.MODE else str(equipped("chassis").get("id", DEFAULT_CHASSIS))
	if not CHASSIS.has(chassis_id):
		chassis_id = DEFAULT_CHASSIS
	_stick = TouchControls.Joystick.new()
	_fire = TouchControls.ActionButton.new()
	_fire.icon = "bolt"
	_fire.color = Tokens.PRIMARY
	if two_player:
		# One joystick + fire button per player, each on their own half.
		_stick.custom_minimum_size = Vector2(220, 220)
		_stick.color = Color(_colors[0])
		hud.place_control(_stick, "left", Vector2(8, 70))
		_fire.custom_minimum_size = Vector2(124, 124)
		_fire.color = Color(_colors[0])
		hud.place_control(_fire, "left", Vector2(232, 40))
		_stick2 = TouchControls.Joystick.new()
		_stick2.custom_minimum_size = Vector2(220, 220)
		_stick2.color = Color(P2_COLORS[0])
		hud.place_control(_stick2, "right", Vector2(8, 70))
		_fire2 = TouchControls.ActionButton.new()
		_fire2.icon = "bolt"
		_fire2.color = Color(P2_COLORS[0])
		_fire2.custom_minimum_size = Vector2(124, 124)
		hud.place_control(_fire2, "right", Vector2(232, 40))
	else:
		_stick.custom_minimum_size = Vector2(290, 290)
		hud.place_control(_stick, "left", Vector2(20, 20))
		_fire.custom_minimum_size = Vector2(190, 190)
		hud.place_control(_fire, "right", Vector2(40, 60))
	_layout()


func _layout() -> void:
	var safe := Router.safe_margins()
	var top := 150.0 + safe.y
	var bottom := 330.0 + safe.w
	var side := minf(view_size.x - 20.0, view_size.y - top - bottom)
	cell = floorf(side / TankLevels.W)
	origin = Vector2((view_size.x - cell * TankLevels.W) * 0.5, top + (view_size.y - top - bottom - cell * TankLevels.H) * 0.5)


func _on_resize() -> void:
	_layout()


func _game_reset() -> void:
	lives = 5 if two_player else diff(5, 3, 2)
	deaths = 0
	kills = 0
	wave = 0 if _waves() else 1   # survival's (and the cup's) first wave is announced by the spawner
	stage = level if mode == "levels" else (1 + int(seed_value % 49) if mode == "daily" else 1)
	if mode == Cup.MODE:
		stage = int(cup.get("arena", Cup.arena_for(seed_value)))
	player = {}
	player2 = {}
	_load_stage()


func _load_stage() -> void:
	if mode == "test":
		stage_data = TankLevels.test_stage()
	elif mode == "custom":
		var rows := Codes.decode(str(Router.params.get("code", "")))
		stage_data = Codes.to_stage(rows) if Codes.playable(rows) else TankLevels.build(1)
	else:
		stage_data = TankLevels.build(stage)
	grid = stage_data.grid
	base_cell = stage_data.get("base", base_cell)
	spawns.clear()
	for sp in stage_data.get("spawns", TankLevels.SPAWNS):
		spawns.append(sp)
	player_spawn = stage_data.get("player", TankLevels.PLAYER_SPAWN)
	roster = stage_data.roster.duplicate()
	if _waves():
		roster.clear()
	if mode == Cup.MODE:
		stage_data = stage_data.duplicate()
		stage_data.max_alive = Cup.MAX_ALIVE
	elif mode != "test" and difficulty != "normal":
		roster = _tune_roster(roster)
	if difficulty == "hard" and mode != "test":
		stage_data = stage_data.duplicate()
		stage_data.max_alive = int(stage_data.max_alive) + 1
		stage_data.iq = minf(0.95, float(stage_data.iq) + 0.1)
	enemies.clear()
	shells.clear()
	pickups.clear()
	spawn_t = 0.6
	spawn_i = 0
	freeze_t = 0.0
	shovel_t = 0.0
	base_alive = true
	base_hp = diff(3, 1, 1)
	mines.clear()
	if two_player:
		GridKit.set_tile(grid, TankLevels.PLAYER2_SPAWN, TankLevels.EMPTY)
		GridKit.set_tile(grid, TankLevels.PLAYER2_SPAWN + Vector2i(0, -1), TankLevels.EMPTY)
	_spawn_player(true)
	if two_player:
		_spawn_player(true, 1)
	queue_redraw()
	_update_info()


## Easy drops every fourth tank; Hard adds a quarter more (bosses stay).
func _tune_roster(r: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for i in r.size():
		if difficulty == "easy" and i % 4 == 3 and r[i] != "boss":
			continue
		out.append(r[i])
	if difficulty == "hard":
		for i in maxi(1, r.size() / 4):
			out.insert(0, r[i % r.size()] if r[i % r.size()] != "boss" else "trooper")
	return out


func _spawn_player(fresh: bool, idx := 0) -> void:
	var ch: Dictionary = CHASSIS[chassis_id]
	var hp := 1 + _armor + int(ch.armor)
	var power := 2 if (_power_lv > 0 or ch.shell == "heavy") else 1
	var old: Dictionary = player if idx == 0 else player2
	# A tank keeps its weapon over stages, but loses it when destroyed.
	var weapon := "cannon"
	var ammo := 0
	if fresh and not old.is_empty() and old.hp > 0:
		weapon = old.get("weapon", "cannon")
		ammo = int(old.get("ammo", 0))
	if weapon == "cannon" and WEAPONS.has(str(ch.get("start_weapon", ""))):
		weapon = str(ch.start_weapon)
		ammo = int(WEAPONS[weapon].ammo)
	var p := {"pos": Vector2(player_spawn if idx == 0 else TankLevels.PLAYER2_SPAWN), "dir": Vector2i.UP, "hp": hp,
		"speed": (PLAYER_SPEED + _engine * 0.5) * float(ch.speed), "reload": 0.0, "shield": float(ch.get("spawn_shield", 3.0)),
		"power": power, "is_player": true,
		"kind": "player", "tread": 0.0, "idx": idx, "weapon": weapon, "ammo": ammo, "boat": 0.0,
		"chassis": chassis_id, "shell": ch.shell, "reload_mult": float(ch.reload),
		"max_hp": hp, "regen": float(ch.get("regen", 0.0)), "regen_t": 0.0, "amphibious": bool(ch.get("amphibious", false))}
	if idx == 0:
		player = p
	else:
		player2 = p


## Living player tanks (one, or two in co-op).
func _players() -> Array:
	var out: Array = []
	for p in [player, player2]:
		if not p.is_empty() and p.hp > 0:
			out.append(p)
	return out


## The player tank an enemy cares about most (nearest).
func _target_for(e: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for p in _players():
		if best.is_empty() or e.pos.distance_to(p.pos) < e.pos.distance_to(best.pos):
			best = p
	return best


func _game_start() -> void:
	if mode == "custom":
		hud.banner("CUSTOM MAP", Tokens.ACCENT)
	elif mode == Cup.MODE and cup.get("ok", false):
		hud.banner("CUP ATTEMPT %d / %d" % [int(cup.attempt), Cup.ATTEMPTS], Tokens.ACCENT, 1.0)
	elif mode == "levels" or mode == "daily" or mode == "coop":
		hud.banner(("BOSS STAGE %d" % stage) if stage_data.boss else ("STAGE %d" % stage), Tokens.ACCENT)


# --- physics helpers ---------------------------------------------------------

func _tile(c: Vector2i) -> int:
	return GridKit.at(grid, c, TankLevels.STEEL)


func _rect_blocked(p: Vector2, half: float, self_tank: Dictionary) -> bool:
	if p.x - half < -0.5 or p.y - half < -0.5 or p.x + half > TankLevels.W - 0.5 or p.y + half > TankLevels.H - 0.5:
		return true
	var boat: bool = float(self_tank.get("boat", 0.0)) > 0.0 or bool(self_tank.get("amphibious", false))
	var under: Array = _cells_under(self_tank.pos, half) if self_tank.has("pos") else []
	for c in _cells_under(p, half):
		var t := _tile(c)
		if t == TankLevels.WATER and (boat or c in under):
			continue     # boats float; a stranded tank may still leave the water
		if TankLevels.tank_blocked(t):
			return true
	for o in enemies:
		if not is_same(o, self_tank) and _overlap(o.pos, p, half):
			return true
	for pl in _players():
		if not is_same(pl, self_tank) and _overlap(pl.pos, p, half):
			return true
	return false


func _cells_under(p: Vector2, half: float) -> Array:
	var out: Array = []
	for y in range(floori(p.y - half + 0.5), floori(p.y + half + 0.5) + 1):
		for x in range(floori(p.x - half + 0.5), floori(p.x + half + 0.5) + 1):
			out.append(Vector2i(x, y))
	return out


func on_water(t: Dictionary) -> bool:
	for c in _cells_under(t.pos, HALF):
		if _tile(c) == TankLevels.WATER:
			return true
	return false


func _overlap(a: Vector2, b: Vector2, half: float) -> bool:
	return absf(a.x - b.x) < half * 2.0 - 0.05 and absf(a.y - b.y) < half * 2.0 - 0.05


func _all_tanks() -> Array:
	var out: Array = enemies.duplicate()
	out.append_array(_players())
	return out


## Moves a tank; returns false if blocked. Turning snaps to the half-grid so
## tanks slide into 1-cell corridors easily.
func _drive(t: Dictionary, d: Vector2i, delta: float) -> bool:
	if d == Vector2i.ZERO:
		return true
	if d != t.dir:
		if d.x != 0:
			t.pos.y = snappedf(t.pos.y, 0.5)
		else:
			t.pos.x = snappedf(t.pos.x, 0.5)
		t.dir = d
	var np: Vector2 = t.pos + Vector2(d) * float(t.speed) * delta
	if _rect_blocked(np, HALF, t):
		return false
	t.pos = np
	t.tread = fmod(float(t.get("tread", 0.0)) + delta * 10.0, 1.0)
	return true


func _fire_from(t: Dictionary, shell_speed: float, power: int, extra := {}) -> void:
	var p: Vector2 = t.pos + Vector2(t.dir) * 0.55 + extra.get("offset", Vector2.ZERO)
	var sh := {"pos": p, "dir": t.dir, "speed": shell_speed, "owner": "player" if t.is_player else "enemy", "power": power,
		"who": int(t.get("idx", -1))}
	sh.merge(extra, true)     # extra may override "dir" (rear-firing shells)
	sh.erase("offset")
	shells.append(sh)
	if t.is_player:
		Audio.play("tick", 0.6, -2.0)
	else:
		Audio.play("tick", 0.45, -9.0)


# --- loop --------------------------------------------------------------------

func _game_update(delta: float) -> void:
	_t += delta
	freeze_t = maxf(0.0, freeze_t - delta)
	if shovel_t > 0.0:
		shovel_t -= delta
		if shovel_t <= 0.0:
			_set_base_walls(TankLevels.BRICK)
	_step_player(delta)
	_step_spawns(delta)
	_step_enemies(delta)
	_step_shells(delta)
	_step_mines(delta)
	_step_pickups(delta)
	if state != State.PLAYING:
		return
	if roster.is_empty() and enemies.is_empty() and not _waves():
		_stage_clear()
	_update_info()
	queue_redraw()


## Keyboard / gamepad action prefix for a player: "game" solo, "p1"/"p2" in co-op.
func _prefix(idx: int) -> String:
	return ("p%d" % (idx + 1)) if two_player else "game"


func _input_dir(idx := 0) -> Vector2i:
	var st: TouchControls.Joystick = _stick if idx == 0 else _stick2
	if st and st.direction != Vector2i.ZERO:
		return st.direction
	var pre := _prefix(idx)
	for pair in [["_up", Vector2i.UP], ["_down", Vector2i.DOWN], ["_left", Vector2i.LEFT], ["_right", Vector2i.RIGHT]]:
		if Input.is_action_pressed(pre + pair[0]):
			return pair[1]
	return Vector2i.ZERO


func _step_player(delta: float) -> void:
	for p in _players():
		var idx: int = p.idx
		p.shield = maxf(0.0, p.shield - delta)
		p.reload = maxf(0.0, p.reload - delta)
		if float(p.get("regen", 0.0)) > 0.0 and p.hp < int(p.get("max_hp", p.hp)):
			# Self-repair: one hit point back every `regen` seconds.
			p.regen_t = float(p.get("regen_t", 0.0)) + delta
			if p.regen_t >= p.regen:
				p.regen_t = 0.0
				p.hp += 1
				fx.ring(_px(p.pos), Color(POWER_COLORS.life), cell * 1.2)
		if p.boat > 0.0:
			p.boat = maxf(0.0, p.boat - delta)
			if p.boat <= 0.0:
				hud.banner("BOAT GONE", Color(POWER_COLORS.boat), 0.5)
		_drive(p, _input_dir(idx), delta)
		var btn: TouchControls.ActionButton = _fire if idx == 0 else _fire2
		var firing: bool = (btn != null and btn.is_down) or Input.is_action_pressed(_prefix(idx) + "_action")
		if firing and p.reload <= 0.0:
			player_fire(p)


## Fires the tank's current weapon (if reloaded and under its shell limit).
func player_fire(p: Dictionary) -> void:
	var own := 0
	for s in shells:
		if s.owner == "player" and s.get("who", 0) == p.idx:
			own += 1
	var w: String = p.get("weapon", "cannon")
	var reload := PLAYER_RELOAD * (1.0 - 0.18 * _reload_lv) * float(p.get("reload_mult", 1.0))
	match w:
		"spread":
			if own >= 6:
				return
			var side := Vector2(-p.dir.y, p.dir.x)
			for k in [-1, 0, 1]:
				_fire_from(p, PLAYER_SHELL, p.power, {"offset": side * 0.32 * k})
		"rapid":
			if own >= 4:
				return
			reload *= 0.35
			_fire_from(p, PLAYER_SHELL * 1.25, p.power)
		"rocket":
			if own >= 1:
				return
			reload *= 1.4
			_fire_from(p, PLAYER_SHELL * 0.8, 2, {"rocket": true})
		"bounce":
			if own >= 2:
				return
			_fire_from(p, PLAYER_SHELL, p.power, {"bounces": 2})
		"mine":
			var c := Vector2(roundi(p.pos.x), roundi(p.pos.y))
			if mines.any(func(m): return m.pos == c):
				return
			reload *= 1.5
			mines.append({"pos": c, "life": MINE_LIFE})
			Audio.play("tick", 0.4, -2.0)
		_:
			# The cannon fires the chassis' shell type.
			var shell: String = p.get("shell", "standard")
			var cap := 2 if p.power >= 2 else 1
			if shell == "heavy" or shell == "blast":
				cap = 1          # one big shell at a time
			elif shell == "twin" or shell == "rear":
				cap *= 2
			if own >= cap:
				return
			match shell:
				"fast":
					_fire_from(p, PLAYER_SHELL * 1.4, p.power)
				"heavy":
					_fire_from(p, PLAYER_SHELL * 0.9, 2)
				"twin":
					var sd := Vector2(-p.dir.y, p.dir.x)
					for k in [-1, 1]:
						_fire_from(p, PLAYER_SHELL, p.power, {"offset": sd * 0.2 * k})
				"bounce":
					_fire_from(p, PLAYER_SHELL, p.power, {"bounces": 1})
				"rear":
					_fire_from(p, PLAYER_SHELL, p.power)
					_fire_from(p, PLAYER_SHELL, p.power, {"dir": -p.dir, "offset": -Vector2(p.dir) * 1.1})
				"pierce":
					_fire_from(p, PLAYER_SHELL, p.power, {"pierce": 1, "hit": []})
				"blast":
					_fire_from(p, PLAYER_SHELL * 0.85, p.power, {"rocket": true})
				"stun":
					_fire_from(p, PLAYER_SHELL, p.power, {"stun": STUN_TIME})
				_:
					_fire_from(p, PLAYER_SHELL, p.power)
	p.reload = reload
	if w != "cannon":
		p.ammo = int(p.ammo) - 1
		if p.ammo <= 0:
			p.weapon = "cannon"
			p.ammo = 0
			hud.banner("CANNON", Color(WEAPONS.cannon.color), 0.5)


func give_weapon(p: Dictionary, w: String) -> void:
	if not WEAPONS.has(w) or p.is_empty():
		return
	p.weapon = w
	p.ammo = int(WEAPONS[w].ammo)
	Achievements.add_stat(game_id, "weapons")
	Audio.play("powerup")
	hud.banner(str(WEAPONS[w].name).to_upper() + "!", Color(WEAPONS[w].color), 0.6)
	fx.ring(_px(p.pos), Color(WEAPONS[w].color), cell * 3)


func _step_mines(delta: float) -> void:
	for i in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[i]
		m.life -= delta
		var boom: bool = m.life <= 0.0
		for e in enemies:
			if e.get("spawn", 0.0) <= 0.0 and e.pos.distance_to(m.pos) < 0.6:
				boom = true
		if boom:
			mines.remove_at(i)
			_blast(Vector2i(m.pos))


## Player rocket / mine blast: 3x3, wrecks bricks and hurts enemies only
## (never the core or the players), sets off barrels.
func _blast(c: Vector2i) -> void:
	Audio.play("explode", 1.3, -2.0)
	shake(8)
	fx.burst(_px(Vector2(c)), Color(WEAPONS.rocket.color), 22, 320)
	fx.ring(_px(Vector2(c)), Color(WEAPONS.rocket.color), cell * 2.2)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var t := _tile(n)
			if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
				GridKit.set_tile(grid, n, TankLevels.EMPTY)
			elif t == TankLevels.BARREL:
				_explode(n)
	for e in enemies.duplicate():
		if e.pos.distance_to(Vector2(c)) < 1.6:
			_damage_tank(e, 2)


func _step_spawns(delta: float) -> void:
	if mode == Cup.MODE and roster.is_empty() and enemies.is_empty():
		_next_cup_wave()
		if state != State.PLAYING:
			return
	elif mode == "survival" and roster.is_empty() and enemies.is_empty():
		wave += 1
		for i in mini(4 + wave * 2, 22):
			roster.append(["scout", "trooper", "trooper", "heavy", "sniper"][(i + wave) % 5] if wave > 2 else ["scout", "trooper"][i % 2])
		if wave % 5 == 0:
			roster.append("boss")
		hud.banner("WAVE %d" % wave, Tokens.ACCENT)
	spawn_t -= delta
	if spawn_t > 0.0 or roster.is_empty() or enemies.size() >= int(stage_data.max_alive):
		return
	var sp: Vector2i = spawns[spawn_i % spawns.size()]
	spawn_i += 1
	if _rect_blocked(Vector2(sp), HALF, {}):
		spawn_t = 0.3
		return
	var kind: String = roster.pop_front()
	var k: Dictionary = TankLevels.KINDS[kind]
	var iq: float = stage_data.iq if not _waves() else clampf(0.25 + wave * 0.06, 0.25, 0.9)
	enemies.append({"pos": Vector2(sp), "dir": Vector2i.DOWN, "kind": kind, "hp": k.hp, "speed": float(k.speed) * diff(0.8, 1.0, 1.15), "reload": 1.0,
		"is_player": false, "spawn": SPAWN_TIME, "think": 0.0, "turn": rng.randf_range(1.5, 3.0), "iq": iq,
		"carrier": spawn_i % 4 == 0, "tread": 0.0})
	spawn_t = maxf(0.8, 2.6 - stage * 0.03)


func _step_enemies(delta: float) -> void:
	for e in enemies:
		if e.spawn > 0.0:
			e.spawn -= delta
			continue
		if freeze_t > 0.0:
			continue
		if float(e.get("stun", 0.0)) > 0.0:
			e.stun = maxf(0.0, float(e.stun) - delta)    # frozen by a stun shell
			continue
		e.reload = maxf(0.0, e.reload - delta)
		e.think -= delta
		e.turn -= delta
		if e.think <= 0.0:
			e.think = lerpf(0.6, 0.15, e.iq)
			_think(e)
		if not _drive(e, e.dir, delta):
			# Obstacle avoidance: dig through bricks sometimes, otherwise turn.
			var ahead: Vector2i = Vector2i(roundi(e.pos.x), roundi(e.pos.y)) + e.dir
			var t := _tile(ahead)
			if (t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED) and e.reload <= 0.0 and rng.randf() < 0.6:
				_enemy_fire(e)
			else:
				e.dir = _free_dir(e)


func _think(e: Dictionary) -> void:
	var k: Dictionary = TankLevels.KINDS[e.kind]
	var ep: Vector2 = e.pos
	var target := _target_for(e)
	# 1) Player detection along rows/columns with line of sight.
	if not target.is_empty() and not _in_bush(target.pos):
		var pp: Vector2 = target.pos
		var rng_cells: float = 20.0 if e.kind == "sniper" else 7.0 + 5.0 * e.iq
		var aligned_x := absf(pp.x - ep.x) < 0.45
		var aligned_y := absf(pp.y - ep.y) < 0.45
		if (aligned_x or aligned_y) and ep.distance_to(pp) <= rng_cells and _clear_line(ep, pp):
			var d := Vector2i(signi(roundi(pp.x - ep.x)), 0) if aligned_y else Vector2i(0, signi(roundi(pp.y - ep.y)))
			if d != Vector2i.ZERO and rng.randf() < 0.35 + 0.6 * e.iq:
				e.dir = d
				_enemy_fire(e)
				return
	# 2) Target the core when lined up with it.
	var bp := Vector2(base_cell)
	var to_core := Vector2i.ZERO
	if absf(bp.x - ep.x) < 0.45:
		to_core = Vector2i.DOWN if ep.y < bp.y else Vector2i.UP
	elif absf(bp.y - ep.y) < 0.45 and mode == "custom":
		to_core = Vector2i.RIGHT if ep.x < bp.x else Vector2i.LEFT
	if to_core != Vector2i.ZERO and rng.randf() < 0.3 + 0.5 * e.iq and _clear_line_or_brick(ep, bp):
		e.dir = to_core
		_enemy_fire(e)
		return
	# 3) Patrol: periodically re-pick a heading, biased toward the core and player.
	if e.turn <= 0.0:
		e.turn = rng.randf_range(1.2, 3.2)
		e.dir = _free_dir(e)
	if rng.randf() < 0.08 + 0.1 * e.iq:
		_enemy_fire(e)


## Line to the core blocked only by things a shell can break through.
func _clear_line_or_brick(a: Vector2, b: Vector2) -> bool:
	var ca := Vector2i(roundi(a.x), roundi(a.y))
	return GridKit.line_of_sight(grid, ca, Vector2i(b), func(t): return t == TankLevels.STEEL)


func _free_dir(e: Dictionary) -> Vector2i:
	var opts: Array[Vector2i] = []
	var weights: Array[float] = []
	var ep: Vector2 = e.pos
	for d in GridKit.DIRS:
		var test: Vector2 = ep + Vector2(d) * 0.3
		if d.x != 0:
			test.y = snappedf(test.y, 0.5)
		else:
			test.x = snappedf(test.x, 0.5)
		if _rect_blocked(test, HALF, e):
			continue
		var w := 1.0
		var to_base := Vector2(base_cell) - ep
		if Vector2(d).dot(to_base.normalized()) > 0.3:
			w += 1.5 + e.iq * 2.0
		var tgt := _target_for(e)
		if not tgt.is_empty() and Vector2(d).dot((tgt.pos - ep).normalized()) > 0.3:
			w += e.iq * 2.0
		opts.append(d)
		weights.append(w)
	if opts.is_empty():
		return -e.dir
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			return opts[i]
	return opts.back()


func _enemy_fire(e: Dictionary) -> void:
	if e.reload > 0.0:
		return
	var k: Dictionary = TankLevels.KINDS[e.kind]
	e.reload = float(k.reload) * lerpf(1.3, 0.8, e.iq) * diff(1.4, 1.0, 0.8)
	if e.kind == "boss":
		var saved: Vector2i = e.dir
		for d in [e.dir, Vector2i(e.dir.y, e.dir.x), -Vector2i(e.dir.y, e.dir.x)]:
			e.dir = d
			_fire_from(e, k.shell, 1)
		e.dir = saved
	else:
		_fire_from(e, k.shell, 1)


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var ca := Vector2i(roundi(a.x), roundi(a.y))
	var cb := Vector2i(roundi(b.x), roundi(b.y))
	return GridKit.line_of_sight(grid, ca, cb, func(t): return TankLevels.shell_blocked(t))


func _in_bush(p: Vector2) -> bool:
	return _tile(Vector2i(roundi(p.x), roundi(p.y))) == TankLevels.BUSH


func _step_shells(delta: float) -> void:
	for i in range(shells.size() - 1, -1, -1):
		if i >= shells.size():
			continue
		var s: Dictionary = shells[i]
		var dist: float = s.speed * delta
		var steps := maxi(1, ceili(dist / 0.25))
		var dead := false
		for k in steps:
			s.pos += Vector2(s.dir) * (dist / steps)
			if _shell_hits(s):
				dead = true
				break
		if dead:
			shells.remove_at(i)
	# Shells cancel each other.
	for a in range(shells.size() - 1, -1, -1):
		for b in range(a - 1, -1, -1):
			if a < shells.size() and b < shells.size() and shells[a].owner != shells[b].owner and shells[a].pos.distance_to(shells[b].pos) < 0.35:
				fx.burst(_px(shells[a].pos), Color.WHITE, 6, 120, 0)
				shells.remove_at(a)
				shells.remove_at(b)
				break


func _shell_hits(s: Dictionary) -> bool:
	var p: Vector2 = s.pos
	if p.x < -0.5 or p.y < -0.5 or p.x > TankLevels.W - 0.5 or p.y > TankLevels.H - 0.5:
		if _ricochet(s):
			return false
		fx.burst(_px(p), Color("#9aa4c7"), 4, 80, 0)
		return true
	var c := Vector2i(roundi(p.x), roundi(p.y))
	var t := _tile(c)
	if s.get("rocket", false) and t != TankLevels.EMPTY and t != TankLevels.BUSH and t != TankLevels.WATER and t != TankLevels.BASE:
		if t == TankLevels.STEEL:
			GridKit.set_tile(grid, c, TankLevels.EMPTY)
		_blast(c)
		return true
	if t == TankLevels.STEEL and s.power < 2 and _ricochet(s):
		return false
	if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
		GridKit.set_tile(grid, c, TankLevels.EMPTY if (t == TankLevels.BRICK_CRACKED or s.power >= 2) else TankLevels.BRICK_CRACKED)
		fx.burst(_px(Vector2(c)), Color("#c0623c"), 10, 160, 300)
		Audio.play("hit", 1.5, -10.0)
		return true
	if t == TankLevels.STEEL:
		if s.power >= 2:
			GridKit.set_tile(grid, c, TankLevels.EMPTY)
			fx.burst(_px(Vector2(c)), Color("#c7cde6"), 12, 200, 200)
		else:
			fx.burst(_px(p), Color("#c7cde6"), 5, 100, 0)
			Audio.play("tick", 1.8, -10.0)
		return true
	if t == TankLevels.BARREL:
		_explode(c)
		return true
	if t == TankLevels.BASE:
		_destroy_base()
		return true
	# Tanks
	for tk in _all_tanks():
		if tk.is_player == (s.owner == "player"):
			continue
		if tk.pos.distance_to(p) < 0.5:
			if s.get("rocket", false):
				_blast(Vector2i(roundi(p.x), roundi(p.y)))
				return true
			if s.has("hit") and (s.hit as Array).any(func(h): return is_same(h, tk)):
				continue     # a piercing shell already went through this tank
			if float(s.get("stun", 0.0)) > 0.0 and not tk.is_player:
				tk["stun"] = float(s.stun)
			_damage_tank(tk, 1)
			if int(s.get("pierce", 0)) > 0:
				s.pierce = int(s.pierce) - 1
				s.hit.append(tk)
				return false   # keeps flying through
			return true
	return false


## Ricochet shells turn 90° off steel and the arena edge (twice).
func _ricochet(s: Dictionary) -> bool:
	if int(s.get("bounces", 0)) <= 0:
		return false
	s.bounces = int(s.bounces) - 1
	var d: Vector2i = s.dir
	s.pos -= Vector2(d) * 0.3
	s.dir = Vector2i(-d.y, d.x)
	# Travel along the new axis through cell centres.
	if s.dir.x != 0:
		s.pos.y = roundf(s.pos.y)
	else:
		s.pos.x = roundf(s.pos.x)
	fx.burst(_px(s.pos), Color(WEAPONS.bounce.color), 5, 100, 0)
	Audio.play("tick", 1.6, -8.0)
	return true


func _explode(c: Vector2i) -> void:
	GridKit.set_tile(grid, c, TankLevels.EMPTY)
	Achievements.add_stat(game_id, "barrels")
	Audio.play("explode")
	shake(12)
	fx.burst(_px(Vector2(c)), Color("#ffc93c"), 28, 380)
	fx.ring(_px(Vector2(c)), Color("#ff8f4a"), cell * 2.5)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var t := _tile(n)
			if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
				GridKit.set_tile(grid, n, TankLevels.EMPTY)
			elif t == TankLevels.BARREL:
				_explode(n)   # chain reaction
			elif t == TankLevels.BASE:
				_destroy_base()
	for tk in _all_tanks():
		if tk.pos.distance_to(Vector2(c)) < 1.6:
			_damage_tank(tk, 2)


func _damage_tank(tk: Dictionary, n: int) -> void:
	if tk.is_player:
		if tk.shield > 0.0 or tk.hp <= 0:
			fx.burst(_px(tk.pos), Color(POWER_COLORS.shield), 8, 140, 0)
			return
		if float(tk.get("boat", 0.0)) > 0.0:
			# The boat takes the hit and is lost.
			tk.boat = 0.0
			fx.burst(_px(tk.pos), Color(POWER_COLORS.boat), 14, 200, 0)
			hud.banner("BOAT SUNK", Color(POWER_COLORS.boat), 0.5)
			Audio.play("hit", 0.8, -4.0)
			return
		tk.hp -= n
		Audio.play("hit")
		shake(10)
		UI.haptic(60)
		if tk.hp <= 0:
			_player_destroyed(tk)
		return
	if tk.get("spawn", 0.0) > 0.0:
		return
	tk.hp -= n
	fx.burst(_px(tk.pos), Color(TankLevels.KINDS[tk.kind].color), 10, 200, 0)
	Audio.play("hit", 1.2, -4.0)
	if tk.hp <= 0:
		_enemy_destroyed(tk)


func _enemy_destroyed(e: Dictionary) -> void:
	enemies.erase(e)
	kills += 1
	Achievements.add_stat(game_id, "kills")
	var k: Dictionary = TankLevels.KINDS[e.kind]
	add_score(int(k.score), _px(e.pos), Color(k.color))
	Audio.play("explode", 1.2, -3.0)
	fx.burst(_px(e.pos), Color(k.color), 24, 340)
	fx.ring(_px(e.pos), Color.WHITE, cell * 1.6)
	if e.kind == "boss":
		Achievements.add_stat(game_id, "bosses")
		hud.banner("BOSS DOWN!", Tokens.ACCENT)
		shake(20)
	if e.carrier or e.kind == "boss":
		var free := _free_cell_near(Vector2i(roundi(e.pos.x), roundi(e.pos.y)))
		drops += 1
		if drops % 3 == 2 and mode != "test":
			pickups.append({"cell": free, "kind": "w_" + WEAPON_DROPS[(drops / 3 + stage) % WEAPON_DROPS.size()], "life": POWER_LIFE})
		else:
			pickups.append({"cell": free, "kind": POWERS[rng.randi() % POWERS.size()], "life": POWER_LIFE})


func _free_cell_near(c: Vector2i) -> Vector2i:
	for r in 4:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if GridKit.in_bounds(grid, n) and _tile(n) in [TankLevels.EMPTY, TankLevels.BUSH]:
					return n
	return c


func _player_destroyed(who: Dictionary = {}) -> void:
	if who.is_empty():
		who = player
	deaths += 1
	lives -= 1
	fx.burst(_px(who.pos), Color(_colors[0] if who.idx == 0 else P2_COLORS[0]), 30, 380)
	fx.ring(_px(who.pos), Tokens.DANGER, cell * 2)
	Audio.play("explode")
	shake(18)
	if lives <= 0:
		who.hp = 0
		end_game({"title": "Tanks lost!" if not two_player else "Co-op over at stage %d" % stage})
		return
	hud.banner(("%d LIVES LEFT" % lives if lives > 1 else "LAST TANK!") if not two_player else ("P%d DOWN · %d LIVES" % [who.idx + 1, lives]), Tokens.DANGER, 0.7)
	_spawn_player(false, who.idx)


func _destroy_base() -> void:
	if not base_alive:
		return
	base_hp -= 1
	if base_hp > 0:
		# Easy: armoured core shrugs off a hit.
		fx.burst(_px(Vector2(base_cell)), Color("#3dfff0"), 14, 220)
		hud.banner("CORE HIT! %d LEFT" % base_hp, Tokens.DANGER, 0.6)
		Audio.play("hit")
		shake(10)
		return
	base_alive = false
	GridKit.set_tile(grid, base_cell, TankLevels.EMPTY)
	Audio.play("explode")
	shake(24)
	UI.haptic(150)
	fx.burst(_px(Vector2(base_cell)), Color("#3dfff0"), 32, 420)
	fx.ring(_px(Vector2(base_cell)), Color.WHITE, cell * 4)
	end_game({"title": "Core destroyed!"})


func _step_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		pk.life -= delta
		if pk.life <= 0.0:
			pickups.remove_at(i)
			continue
		for pl in _players():
			if pl.pos.distance_to(Vector2(pk.cell)) < 0.7:
				pickups.remove_at(i)
				if str(pk.kind).begins_with("w_"):
					give_weapon(pl, str(pk.kind).trim_prefix("w_"))
				else:
					apply_power(pk.kind, pl)
				break


func apply_power(kind: String, who: Dictionary = {}) -> void:
	if who.is_empty():
		who = player
	Audio.play("powerup")
	hud.banner(kind.to_upper() + "!", Color(POWER_COLORS[kind]), 0.6)
	fx.ring(_px(who.pos), Color(POWER_COLORS[kind]), cell * 3)
	match kind:
		"shield":
			who.shield = 8.0
		"star":
			who.power = 2
		"bomb":
			for e in enemies.duplicate():
				if e.get("spawn", 0.0) <= 0.0:
					_enemy_destroyed(e)
		"freeze":
			freeze_t = 5.0
		"shovel":
			shovel_t = 15.0
			_set_base_walls(TankLevels.STEEL)
		"life":
			lives += 1
		"boat":
			who.boat = BOAT_TIME


## The ring of cells around the core (on the stock stages: the 5-brick fort).
func base_walls() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c := base_cell + Vector2i(dx, dy)
			if c == base_cell or not GridKit.in_bounds(grid, c) or c == player_spawn or c in spawns:
				continue
			if two_player and c == TankLevels.PLAYER2_SPAWN:
				continue
			out.append(c)
	return out


func _set_base_walls(t: int) -> void:
	for c in base_walls():
		GridKit.set_tile(grid, c, t)


func _stage_clear() -> void:
	add_score(1000 + lives * 200)
	Audio.play("levelup")
	var stars := 3 if deaths == 0 else (2 if deaths == 1 else 1)
	if mode == "custom":
		end_game({"title": "Your map is cleared!", "won": true, "stars": stars, "lines": [["Tanks destroyed", kills]]})
		return
	if mode == "coop":
		if stage >= TankLevels.COUNT:
			end_game({"title": "Co-op victory!", "won": true, "lines": [["Tanks destroyed", kills]]})
			return
		stage += 1
		hud.banner(("BOSS STAGE %d" % stage) if TankLevels.is_boss(stage) else ("STAGE %d" % stage), Tokens.ACCENT)
		_load_stage()
		return
	if mode == "levels":
		Achievements.set_stat_max(game_id, "top_stage", stage)
		for id in earned_chassis(stage):
			if not Economy.owns(game_id, id):
				Economy.grant(game_id, id)
				UI.toast("New tank: " + _chassis_name(id), "tank", Tokens.SUCCESS)
		complete_level(stars, {"lines": [["Tanks destroyed", kills], ["Lives lost", deaths]]})
	else:
		end_game({"title": "Victory!", "won": true, "lines": [["Tanks destroyed", kills]]})


# --- Tank Cup (tank_cup.gd) ------------------------------------------------------

## Survival and the Tank Cup are played in waves on one arena.
func _waves() -> bool:
	return mode == "survival" or mode == Cup.MODE


## The cup's waves come from the week's seed; clearing one pays its bonus and
## clearing the last ends the run as a win.
func _next_cup_wave() -> void:
	if wave > 0:
		add_score(Cup.wave_bonus(wave))
		if wave >= Cup.WAVES:
			add_score(Cup.win_bonus(lives))
			end_game({"title": "Tank Cup cleared!", "won": true})
			return
	wave += 1
	roster = Cup.wave_roster(seed_value, wave)
	spawn_t = 1.2
	hud.banner(("WAVE %d · BOSS" % wave) if "boss" in roster else ("WAVE %d" % wave), Tokens.ACCENT)


## Tank Cup: the run counts for the week it started in, and the board gets the week's best.
func end_game(extra: Dictionary = {}) -> void:
	if state == State.OVER:
		return
	if mode == Cup.MODE and cup.get("ok", false):
		cup_result = Cup.record(str(cup.week), score)
		var lines: Array = extra.get("lines", [])
		lines.append(["Tank Cup", "attempt %d of %d" % [int(cup.attempt), Cup.ATTEMPTS]])
		lines.append(["Cup best this week", cup_result.best])
		var left := Cup.attempts_left() if str(cup.week) == Cup.cup_for().key else 0
		lines.append(["Attempts left", str(left) if left > 0 else "none, new cup Monday"])
		extra["lines"] = lines
		extra["again_text"] = ("Next attempt (%d left)" % left) if left > 0 else "Back to the cup"
	super.end_game(extra)


func _cup_refused() -> void:
	UI.toast("All %d attempts used. A new cup starts Monday." % Cup.ATTEMPTS, "lock", Tokens.TEXT_MUTED)
	quit_to_menu()


## What GlobalBoards posts for this run: the cup posts the week's best attempt.
func board_value() -> int:
	if mode == Cup.MODE and not cup_result.is_empty():
		return maxi(score, int(cup_result.best))
	return score


## Play again in the cup uses the next attempt; with none left it goes back to the cup screen.
func restart() -> void:
	if mode == Cup.MODE and Cup.attempts_left() <= 0:
		UI.toast("All %d attempts used. A new cup starts Monday." % Cup.ATTEMPTS, "lock", Tokens.TEXT_MUTED)
		quit_to_menu()
		return
	super.restart()


func _chassis_name(id: String) -> String:
	for it in game.skin_slot("chassis").items:
		if it.id == id:
			return str(it.name).get_slice(" · ", 0)
	return id


func _update_info() -> void:
	var left := roster.size() + enemies.size()
	hud.set_info(("Wave %d" % wave) if _waves() else ("%d" % left), "tank")


func _result_lines() -> Array:
	if mode == "custom":
		return [["Custom map", "Slot %d" % int(Router.params.get("slot", 1))], ["Kills", kills]]
	if mode == Cup.MODE:
		return [["Wave", "%d / %d" % [wave, Cup.WAVES]], ["Arena", "Stage %d" % stage], ["Kills", kills]]
	return [["Stage" if mode != "survival" else "Wave", stage if mode != "survival" else wave], ["Kills", kills]]


func weapon_text(p: Dictionary) -> String:
	if p.is_empty():
		return ""
	var w: String = p.get("weapon", "cannon")
	return str(WEAPONS[w].name) + ("" if w == "cannon" else " x%d" % int(p.ammo))


# --- rendering -----------------------------------------------------------------

func _px(c: Vector2) -> Vector2:
	return origin + (c + Vector2(0.5, 0.5)) * cell


func _draw() -> void:
	if editing:
		return
	draw_rect(Rect2(Vector2.ZERO, view_size), Color("#1a2236"))
	if grid.is_empty():
		return
	var arena := Rect2(origin, Vector2(TankLevels.W, TankLevels.H) * cell)
	draw_rect(arena.grow(6), Color("#0e1424"))
	draw_rect(arena, Color("#2a3550"))
	for y in TankLevels.H:
		for x in TankLevels.W:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)), Color(1, 1, 1, 0.02))
	for y in TankLevels.H:
		for x in TankLevels.W:
			var t: int = grid[y][x]
			if t != TankLevels.EMPTY and t != TankLevels.BUSH:
				_draw_tile(t, Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)))
	for s in spawns:
		draw_arc(_px(Vector2(s)), cell * 0.4, 0, TAU, 16, Color(1, 1, 1, 0.08), 2)
	for m in mines:
		var mp := _px(m.pos)
		draw_circle(mp, cell * 0.22, Color("#3a3f52"))
		draw_circle(mp, cell * 0.1, Color(WEAPONS.mine.color) if fmod(_t * 4.0, 2.0) < 1.0 else Color("#7a2a3a"))
	for pk in pickups:
		if pk.life > 3.0 or fmod(_t * 8.0, 2.0) < 1.2:
			var p := _px(Vector2(pk.cell))
			var is_w := str(pk.kind).begins_with("w_")
			var wdef: Dictionary = WEAPONS.get(str(pk.kind).trim_prefix("w_"), {})
			var col := Color(wdef.color) if is_w else Color(POWER_COLORS[pk.kind])
			draw_rect(Rect2(p - Vector2(cell, cell) * 0.38, Vector2(cell, cell) * 0.76), Color(col, 0.35))
			draw_rect(Rect2(p - Vector2(cell, cell) * 0.3, Vector2(cell, cell) * 0.6), col)
			if is_w:
				# Weapon crate: banded box with the weapon's icon.
				draw_rect(Rect2(p - Vector2(cell * 0.3, cell * 0.04), Vector2(cell * 0.6, cell * 0.08)), Color("#1b1b2b", 0.6))
			if pk.kind == "boat":
				_draw_hull(p + Vector2(0, cell * 0.05), cell * 0.5, Vector2i.RIGHT, Color("#1b1b2b"))
				continue
			var ic: String = wdef.icon if is_w else (POWER_ICON[pk.kind] if pk.kind != "life" else "heart")
			ArcadeIcon.paint(self, ic, Rect2(p - Vector2(cell, cell) * 0.22, Vector2(cell, cell) * 0.44), Color("#1b1b2b"))
	for e in enemies:
		_draw_tank(e)
	for pl in _players():
		_draw_tank(pl)
	for s in shells:
		var sp := _px(s.pos)
		draw_line(sp, sp - Vector2(s.dir) * cell * 0.4, Color(1, 1, 1, 0.3), 4)
		var sc := Tokens.ACCENT if s.owner == "player" else Color("#ff8f8f")
		if s.get("rocket", false):
			sc = Color(WEAPONS.rocket.color)
		elif s.get("bounces", 0) > 0:
			sc = Color(WEAPONS.bounce.color)
		draw_circle(sp, cell * (0.15 if s.get("rocket", false) else 0.1), sc)
	# Bushes are drawn over tanks so they really hide them.
	for y in TankLevels.H:
		for x in TankLevels.W:
			if grid[y][x] == TankLevels.BUSH:
				_draw_tile(TankLevels.BUSH, Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(arena.position.x, arena.end.y + 32), tr("Lives %d   ·   %s" % [lives, ("Wave %d" % wave) if _waves() else ("Stage %d" % stage)]),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Tokens.TEXT_MUTED)
	# Current weapon + ammo for each player.
	var wy := arena.end.y + 32
	if two_player:
		draw_string(font, Vector2(arena.position.x, wy + 30), "P1 " + tr(weapon_text(player)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(_colors[0]).lightened(0.2))
		draw_string(font, Vector2(arena.end.x - 260, wy + 30), "P2 " + tr(weapon_text(player2)), HORIZONTAL_ALIGNMENT_RIGHT, 260, 24, Color(P2_COLORS[0]).lightened(0.2))
	elif not player.is_empty():
		var wd: Dictionary = WEAPONS[player.get("weapon", "cannon")]
		draw_string(font, Vector2(arena.end.x - 300, wy), tr(weapon_text(player)), HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color(wd.color))
		if float(player.get("boat", 0.0)) > 0.0:
			draw_string(font, Vector2(arena.end.x - 300, wy + 30), tr("Boat %ds" % ceili(player.boat)), HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color(POWER_COLORS.boat))
	if freeze_t > 0.0:
		draw_rect(arena, Color(0.7, 0.9, 1.0, 0.12))


func _draw_tile(t: int, r: Rect2) -> void:
	if t == TankLevels.BRICK or t == TankLevels.BRICK_CRACKED:
		draw_rect(r, Color("#a8472e"))
		var h := r.size.y / 4.0
		for row in 4:
			var off := (r.size.x * 0.25) if row % 2 == 1 else 0.0
			draw_line(r.position + Vector2(0, row * h), r.position + Vector2(r.size.x, row * h), Color("#6e2a1a"), 2)
			for k in 3:
				var x := r.position.x + off + k * r.size.x * 0.5
				if x < r.end.x:
					draw_line(Vector2(x, r.position.y + row * h), Vector2(x, r.position.y + (row + 1) * h), Color("#6e2a1a"), 2)
		if t == TankLevels.BRICK_CRACKED:
			draw_rect(Rect2(r.position + r.size * 0.3, r.size * 0.4), Color("#2a3550"))
	elif t == TankLevels.STEEL:
		draw_rect(r, Color("#8a93b8"))
		draw_rect(r.grow(-4), Color("#aab2d4"))
		for q in [Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:
			draw_circle(r.position + r.size * q, r.size.x * 0.06, Color("#5f6788"))
	elif t == TankLevels.WATER:
		draw_rect(r, Color("#2f8fb0"))
		var w := sin(_t * 3.0 + r.position.x * 0.05) * 3.0
		draw_line(r.position + Vector2(4, r.size.y * 0.35 + w), r.position + Vector2(r.size.x - 4, r.size.y * 0.35 - w), Color(1, 1, 1, 0.35), 3)
		draw_line(r.position + Vector2(8, r.size.y * 0.7 - w), r.position + Vector2(r.size.x - 8, r.size.y * 0.7 + w), Color(1, 1, 1, 0.25), 3)
	elif t == TankLevels.BUSH:
		for q in [Vector2(0.3, 0.3), Vector2(0.7, 0.35), Vector2(0.35, 0.72), Vector2(0.72, 0.7)]:
			draw_circle(r.position + r.size * q, r.size.x * 0.3, Color("#3f9a5a", 0.92))
	elif t == TankLevels.BARREL:
		var c := r.get_center()
		draw_circle(c, r.size.x * 0.4, Color("#e5483a"))
		draw_rect(Rect2(c - Vector2(r.size.x * 0.4, r.size.y * 0.08), Vector2(r.size.x * 0.8, r.size.y * 0.16)), Color("#ffd24a"))
		draw_circle(c, r.size.x * 0.1, Color("#fff4c2"))
	elif t == TankLevels.BASE:
		var c2 := r.get_center()
		var pulse := 1.0 + 0.08 * sin(_t * 4.0)
		draw_circle(c2, r.size.x * 0.45 * pulse, Color("#3dfff0", 0.25))
		draw_colored_polygon(PackedVector2Array([c2 + Vector2(0, -r.size.y * 0.38), c2 + Vector2(r.size.x * 0.3, 0), c2 + Vector2(0, r.size.y * 0.38), c2 + Vector2(-r.size.x * 0.3, 0)]), Color("#3dfff0"))
		draw_circle(c2 + Vector2(-4, -6), 4, Color.WHITE)


func _draw_tank(t: Dictionary) -> void:
	var p := _px(t.pos)
	var s := cell * 0.86 * (1.25 if t.kind == "boss" else 1.0)
	var body: Color
	var dark: Color
	if t.is_player:
		var pc: Array = _colors if int(t.get("idx", 0)) == 0 else P2_COLORS
		body = Color(pc[0])
		dark = Color(pc[1])
	else:
		body = Color(TankLevels.KINDS[t.kind].color)
		dark = body.darkened(0.45)
		if t.get("spawn", 0.0) > 0.0:
			var k: float = 1.0 - t.spawn / SPAWN_TIME
			ArcadeIcon.paint(self, "star", Rect2(p - Vector2(s, s) * 0.5 * k, Vector2(s, s) * k), Color(1, 1, 1, 0.8))
			return
		if t.carrier and fmod(_t * 6.0, 2.0) < 1.0:
			body = body.lightened(0.5)
		if freeze_t > 0.0 or float(t.get("stun", 0.0)) > 0.0:
			body = body.lerp(Color("#bfefff"), 0.6)
	var d: Vector2 = Vector2(t.dir)
	var side := Vector2(-d.y, d.x)
	if t.is_player and float(t.get("boat", 0.0)) > 0.0 and (t.boat > 3.0 or fmod(_t * 6.0, 2.0) < 1.2):
		_draw_hull(p, s * 1.15, t.dir, Color(POWER_COLORS.boat))
	# Treads
	for sgn in [-1.0, 1.0]:
		var tc: Vector2 = p + side * s * 0.36 * sgn
		var tr := Rect2(tc - (Vector2(absf(side.x), absf(side.y)) * s * 0.14 + Vector2(absf(d.x), absf(d.y)) * s * 0.5), (Vector2(absf(side.x), absf(side.y)) * s * 0.28 + Vector2(absf(d.x), absf(d.y)) * s))
		draw_rect(tr, Color("#1b1b2b"))
		for k in 4:
			var o: float = fposmod(k * 0.25 + float(t.get("tread", 0.0)) * 0.25, 1.0) - 0.5
			var a: Vector2 = tc + d * o * s - side * s * 0.12
			draw_line(a, a + side * s * 0.24, Color("#4a4a5e"), 2)
	if t.is_player:
		_draw_chassis(str(t.get("chassis", DEFAULT_CHASSIS)), p, s, d, side, body, dark)
	else:
		draw_rect(Rect2(p - Vector2(s, s) * 0.32, Vector2(s, s) * 0.64), dark)
		draw_rect(Rect2(p - Vector2(s, s) * 0.27, Vector2(s, s) * 0.54), body)
		draw_line(p, p + d * s * 0.6, dark, s * 0.16)
		draw_circle(p, s * 0.2, dark)
		draw_circle(p, s * 0.14, body.lightened(0.2))
	if not t.is_player and t.hp > 1:
		for k in t.hp:
			draw_circle(p + Vector2(-s * 0.3 + k * 7.0, -s * 0.55), 2.5, Color.WHITE)
	if t.is_player and t.shield > 0.0:
		draw_arc(p, s * 0.72, 0, TAU, 28, Color(POWER_COLORS.shield, 0.4 + 0.3 * sin(_t * 10.0)), 4, true)


## Wooden boat hull under a tank (also the boat pickup's icon).
func _draw_hull(p: Vector2, s: float, dir: Vector2i, col: Color) -> void:
	var d := Vector2(dir)
	var side := Vector2(-d.y, d.x)
	var pts := PackedVector2Array([p + d * s * 0.6, p + d * s * 0.3 + side * s * 0.42, p - d * s * 0.5 + side * s * 0.36,
		p - d * s * 0.5 - side * s * 0.36, p + d * s * 0.3 - side * s * 0.42])
	draw_colored_polygon(pts, col.darkened(0.25))
	pts.append(pts[0])
	draw_polyline(pts, col.lightened(0.2), 2.0)


## Each chassis has its own silhouette, drawn in code (treads are shared).
func _draw_chassis(id: String, p: Vector2, s: float, d: Vector2, side: Vector2, body: Color, dark: Color) -> void:
	var quad := func(f: float, b: float, w: float, col: Color):
		draw_colored_polygon(PackedVector2Array([p + d * s * f + side * s * w, p + d * s * f - side * s * w,
			p - d * s * b - side * s * w, p - d * s * b + side * s * w]), col)
	match id:
		"hornet":
			# Slim wedge with fins: the fast one.
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.42, p - d * s * 0.3 + side * s * 0.3, p - d * s * 0.3 - side * s * 0.3]), dark)
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.32, p - d * s * 0.24 + side * s * 0.22, p - d * s * 0.24 - side * s * 0.22]), body)
			for sg in [-1.0, 1.0]:
				draw_line(p - d * s * 0.3 + side * s * 0.2 * sg, p - d * s * 0.46 + side * s * 0.34 * sg, dark, 3)
			draw_line(p, p + d * s * 0.62, dark, s * 0.1)
			draw_circle(p, s * 0.12, body.lightened(0.25))
		"bulwark":
			# Wide armoured box with bolted plates.
			quad.call(0.38, 0.38, 0.38, dark)
			quad.call(0.32, 0.32, 0.32, body)
			for q in [Vector2(0.2, 0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(-0.2, -0.2)]:
				draw_circle(p + d * s * q.x + side * s * q.y, s * 0.04, dark)
			draw_line(p, p + d * s * 0.55, dark, s * 0.2)
			draw_rect(Rect2(p - Vector2(s, s) * 0.17, Vector2(s, s) * 0.34), dark)
			draw_rect(Rect2(p - Vector2(s, s) * 0.12, Vector2(s, s) * 0.24), body.lightened(0.2))
		"viper":
			# Long narrow hull and a long thin barrel: quick reload.
			quad.call(0.36, 0.34, 0.22, dark)
			quad.call(0.3, 0.28, 0.17, body)
			draw_line(p, p + d * s * 0.75, dark, s * 0.08)
			draw_circle(p - d * s * 0.05, s * 0.14, dark)
			draw_circle(p - d * s * 0.05, s * 0.09, body.lightened(0.25))
		"mauler":
			# Squat hull, huge turret, short fat barrel with a muzzle brake.
			quad.call(0.3, 0.34, 0.32, dark)
			draw_line(p, p + d * s * 0.5, dark, s * 0.26)
			draw_line(p + d * s * 0.42, p + d * s * 0.52, body.darkened(0.2), s * 0.32)
			draw_circle(p, s * 0.27, dark)
			draw_circle(p, s * 0.2, body)
			draw_circle(p, s * 0.08, body.lightened(0.35))
		"twinfang":
			# Two barrels side by side.
			quad.call(0.32, 0.32, 0.3, dark)
			quad.call(0.27, 0.27, 0.25, body)
			for sg in [-1.0, 1.0]:
				draw_line(p + side * s * 0.12 * sg, p + d * s * 0.62 + side * s * 0.12 * sg, dark, s * 0.09)
			draw_circle(p, s * 0.19, dark)
			draw_circle(p, s * 0.13, body.lightened(0.2))
		"aegis":
			# Rounded hull with a glowing shield emitter ring on the turret.
			quad.call(0.34, 0.34, 0.34, dark)
			draw_circle(p, s * 0.3, body)
			draw_arc(p, s * 0.24, 0, TAU, 20, body.lightened(0.45), 3)
			draw_line(p, p + d * s * 0.58, dark, s * 0.14)
			draw_circle(p, s * 0.15, dark)
			draw_circle(p, s * 0.09, Color(POWER_COLORS.shield))
		"carom":
			# Octagonal hull and a barrel with a deflector fork at the tip.
			var oct := PackedVector2Array()
			for k in 8:
				var a: float = TAU * (k + 0.5) / 8.0
				oct.append(p + (d * cos(a) + side * sin(a)) * s * 0.36)
			draw_colored_polygon(oct, dark)
			draw_circle(p, s * 0.24, body)
			draw_line(p, p + d * s * 0.56, dark, s * 0.12)
			for sg in [-1.0, 1.0]:
				draw_line(p + d * s * 0.56, p + d * s * 0.66 + side * s * 0.1 * sg, dark, 3)
			draw_circle(p, s * 0.1, body.lightened(0.3))
		"blaster":
			# Standard hull with a rocket pod on each side of the turret.
			quad.call(0.32, 0.32, 0.3, dark)
			quad.call(0.27, 0.27, 0.25, body)
			for sg in [-1.0, 1.0]:
				var pod: Vector2 = p + side * s * 0.2 * sg
				draw_line(pod - d * s * 0.12, pod + d * s * 0.2, Color("#ff8f4a"), s * 0.1)
				draw_circle(pod + d * s * 0.2, s * 0.05, Color("#ffc93c"))
			draw_line(p, p + d * s * 0.58, dark, s * 0.12)
			draw_circle(p, s * 0.14, dark)
		"janus":
			# Symmetric hull, turret with barrels front and back.
			quad.call(0.32, 0.32, 0.3, dark)
			quad.call(0.27, 0.27, 0.25, body)
			draw_line(p - d * s * 0.6, p + d * s * 0.6, dark, s * 0.12)
			draw_circle(p, s * 0.2, dark)
			draw_circle(p, s * 0.13, body.lightened(0.2))
			draw_circle(p + side * s * 0.06, s * 0.04, Color.WHITE)
			draw_circle(p - side * s * 0.06, s * 0.04, Color.WHITE)
		"mender":
			# Hull with a repair cross on the turret and tool arms.
			quad.call(0.33, 0.33, 0.32, dark)
			quad.call(0.28, 0.28, 0.27, body)
			draw_line(p, p + d * s * 0.56, dark, s * 0.13)
			draw_circle(p, s * 0.19, Color("#f4f6ff"))
			draw_line(p - d * s * 0.11, p + d * s * 0.11, Color(POWER_COLORS.life), s * 0.07)
			draw_line(p - side * s * 0.11, p + side * s * 0.11, Color(POWER_COLORS.life), s * 0.07)
			for sg in [-1.0, 1.0]:
				draw_line(p - d * s * 0.2 + side * s * 0.22 * sg, p - d * s * 0.36 + side * s * 0.3 * sg, dark, 3)
		"lancer":
			# Long pointed prow and a very long, thin lance barrel.
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.44, p + d * s * 0.2 + side * s * 0.3, p - d * s * 0.34 + side * s * 0.3,
				p - d * s * 0.34 - side * s * 0.3, p + d * s * 0.2 - side * s * 0.3]), dark)
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.36, p + d * s * 0.16 + side * s * 0.24, p - d * s * 0.28 + side * s * 0.24,
				p - d * s * 0.28 - side * s * 0.24, p + d * s * 0.16 - side * s * 0.24]), body)
			draw_line(p, p + d * s * 0.82, dark, s * 0.07)
			draw_circle(p, s * 0.13, dark)
			draw_circle(p, s * 0.07, body.lightened(0.35))
		"howitzer":
			# Long hull, open gun deck, huge barrel with a bore evacuator.
			quad.call(0.36, 0.38, 0.33, dark)
			quad.call(0.3, 0.32, 0.28, body.darkened(0.1))
			draw_rect(Rect2(p - Vector2(s, s) * 0.16, Vector2(s, s) * 0.32), dark)
			draw_line(p, p + d * s * 0.7, dark, s * 0.18)
			draw_circle(p + d * s * 0.45, s * 0.13, body.darkened(0.25))
			draw_circle(p - d * s * 0.2, s * 0.07, Color("#ff8f4a"))
		"otter":
			# Boat-shaped amphibious hull with a small turret.
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.42, p + d * s * 0.16 + side * s * 0.34, p - d * s * 0.36 + side * s * 0.3,
				p - d * s * 0.36 - side * s * 0.3, p + d * s * 0.16 - side * s * 0.34]), dark)
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.34, p + d * s * 0.12 + side * s * 0.27, p - d * s * 0.3 + side * s * 0.24,
				p - d * s * 0.3 - side * s * 0.24, p + d * s * 0.12 - side * s * 0.27]), body)
			draw_line(p - d * s * 0.36 + side * s * 0.12, p - d * s * 0.46 + side * s * 0.12, Color("#7fe7ff"), 3)   # propellers
			draw_line(p - d * s * 0.36 - side * s * 0.12, p - d * s * 0.46 - side * s * 0.12, Color("#7fe7ff"), 3)
			draw_line(p, p + d * s * 0.56, dark, s * 0.11)
			draw_circle(p, s * 0.14, dark)
			draw_circle(p, s * 0.08, Color("#7fe7ff"))
		"frostbite":
			# Ice-blue crystal turret on a square hull.
			quad.call(0.32, 0.32, 0.31, dark)
			quad.call(0.27, 0.27, 0.26, body)
			draw_line(p, p + d * s * 0.6, dark, s * 0.12)
			var cr := PackedVector2Array()
			for k in 6:
				var a: float = TAU * k / 6.0
				cr.append(p + (d * cos(a) + side * sin(a)) * s * (0.2 if k % 2 == 0 else 0.13))
			draw_colored_polygon(cr, Color("#bfefff"))
			draw_circle(p + d * s * 0.6, s * 0.06, Color("#bfefff"))
		"titan":
			# Super-heavy: wide double-plated hull, big turret, two short barrels.
			quad.call(0.42, 0.4, 0.4, dark)
			quad.call(0.36, 0.34, 0.34, body)
			quad.call(0.2, 0.3, 0.22, dark)
			for sg in [-1.0, 1.0]:
				draw_line(p + side * s * 0.09 * sg, p + d * s * 0.6 + side * s * 0.09 * sg, dark, s * 0.13)
			draw_circle(p, s * 0.26, dark)
			draw_circle(p, s * 0.19, body.lightened(0.15))
			for q in [0.27, -0.27]:
				draw_circle(p + side * s * q - d * s * 0.27, s * 0.04, body.lightened(0.4))
		"phantom":
			# Low stealth wedge: faceted hull, flat turret, long thin barrel.
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.4, p + side * s * 0.36, p - d * s * 0.38 + side * s * 0.28,
				p - d * s * 0.3, p - d * s * 0.38 - side * s * 0.28, p - side * s * 0.36]), dark)
			draw_colored_polygon(PackedVector2Array([p + d * s * 0.3, p + side * s * 0.26, p - d * s * 0.26, p - side * s * 0.26]), body)
			draw_line(p, p + d * s * 0.72, dark, s * 0.07)
			draw_line(p + side * s * 0.18, p - side * s * 0.18, body.lightened(0.4), 2)
		_:
			# Ranger: the classic square tank.
			draw_rect(Rect2(p - Vector2(s, s) * 0.32, Vector2(s, s) * 0.64), dark)
			draw_rect(Rect2(p - Vector2(s, s) * 0.27, Vector2(s, s) * 0.54), body)
			draw_line(p, p + d * s * 0.6, dark, s * 0.16)
			draw_circle(p, s * 0.2, dark)
			draw_circle(p, s * 0.14, body.lightened(0.2))
