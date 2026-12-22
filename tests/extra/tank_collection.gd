extends RefCounted
## Mini Tank Battle v1.4: 17 collectable tanks. 13 are bought with coins, 4 are
## earned by clearing stages 50/100/150/250, and the new ones bring their own
## abilities (bouncing, rear, piercing, blast and freeze shells, long shields,
## self-repair, a rocket start and amphibious driving).

const ID := "tank_battle"
const NEW := ["aegis", "carom", "blaster", "janus", "mender", "lancer", "howitzer", "otter", "frostbite", "titan", "phantom"]
const EARNED := {"otter": 50, "frostbite": 100, "titan": 150, "phantom": 250}


func run(t) -> void:
	await _roster(t)
	await _unlocks(t)
	await _abilities(t)


func _roster(t) -> void:
	t.section("Tank: 17-tank collection")
	var TG = load("res://games/tank_battle/tank_game.gd")
	var C: Dictionary = TG.CHASSIS
	var items: Array = Games.get_game(ID).skin_slot("chassis").items
	var ids: Array = items.map(func(it): return it.id)
	t.check(items.size() == 17 and C.size() == 17, "17 tanks in the shop and in CHASSIS (%d, %d)" % [items.size(), C.size()])
	t.check(NEW.all(func(id): return id in ids), "the 11 new tanks are in the shop")
	var src: String = TG.source_code
	t.check(NEW.all(func(id): return ('\t\t"%s":\n' % id) in src), "every new tank has its own drawing code")
	t.check(items.all(func(it): return str(it.get("desc", "")) != ""), "every tank card explains what it does")
	var shells := {}
	for id in C:
		shells[str(C[id].shell)] = true
	t.check(shells.size() == 9, "9 shell types across the tanks (%s)" % str(shells.keys()))
	# Coin tanks get dearer down the list; earned tanks are never sold.
	var coin: Array = items.filter(func(it): return not it.has("earn"))
	var ascending := true
	for i in range(1, coin.size()):
		ascending = ascending and int(coin[i].price) > int(coin[i - 1].price)
	t.check(coin.size() == 13 and ascending and int(coin.back().price) <= 2000, "13 coin tanks, each dearer than the last, up to 2,000 coins")
	var earned: Array = items.filter(func(it): return it.has("earn"))
	var earn_ok := earned.size() == 4
	for it in earned:
		earn_ok = earn_ok and int(it.price) < 0 and EARNED.has(it.id) and str(it.earn) == "Clear stage %d" % EARNED[it.id] \
			and int(C[it.id].earn_stage) == EARNED[it.id]
	t.check(earn_ok, "4 tanks earned at stages 50, 100, 150 and 250")
	var desc: GameDescriptor = Games.get_game(ID)
	t.check(desc.instructions.any(func(i): return "17 tanks" in str(i.text)), "the tutorial mentions 17 tanks")


func _unlocks(t) -> void:
	t.section("Tank: earning tanks by clearing stages")
	var TG = load("res://games/tank_battle/tank_game.gd")
	t.check(TG.earned_chassis(49).is_empty() and TG.earned_chassis(50) == ["otter"] and TG.earned_chassis(249).size() == 3
		and TG.earned_chassis(250).size() == 4, "earned_chassis follows the stage milestones")
	var prog: Dictionary = SaveManager.section("progression")
	var saved_prog = prog.get(ID, {"unlocked": 1, "stars": {}}).duplicate(true)
	var owned: Dictionary = SaveManager.section("economy")["owned"]
	for id in EARNED:
		owned.erase("%s:%s" % [ID, id])
	prog[ID] = {"unlocked": 50, "stars": {}}
	var g = await t.start_game(ID, "levels", {"level": 50})
	t.check(not Economy.owns(ID, "otter"), "the Otter is locked before stage 50 is cleared")
	g.roster.clear()
	g.enemies.clear()
	await t.until(func(): return Economy.owns(ID, "otter"), 3.0)
	t.check(Economy.owns(ID, "otter") and not Economy.owns(ID, "frostbite"), "clearing stage 50 earns the Otter (and only the Otter)")
	await t.leave_game()
	# Saves that cleared stages before v1.4 get their tanks on the next start.
	prog[ID] = {"unlocked": 160, "stars": {}}
	g = await t.start_game(ID, "levels", {"level": 1})
	t.check(Economy.owns(ID, "frostbite") and Economy.owns(ID, "titan") and not Economy.owns(ID, "phantom"), "a save past stage 150 receives Frostbite and Titan")
	await t.leave_game()
	var skins = await t.goto_and_wait("res://framework/ui/screens/skins_screen.gd", {"game_id": ID})
	var earn_l = t.find(skins, "Earn_phantom")
	t.check(earn_l != null and earn_l.text == "Clear stage 250", "the shop shows how to earn the Phantom")
	var coins0: int = Economy.coins
	t.press(t.find(skins, "Item_phantom"))
	await t.wait(0.2)
	t.check(not Economy.owns(ID, "phantom") and Economy.coins == coins0, "an earned tank can't be bought")
	prog[ID] = saved_prog


func _equip(t, id: String):
	Economy.grant(ID, id)
	Economy.equip(ID, "chassis", id)
	var g = await t.start_game(ID, "test")
	g.set_process(false)
	g.roster.clear()
	g.roster.append("heavy")      # keeps the stage running
	g.enemies.clear()
	g.shells.clear()
	return g


func _enemy(g, at: Vector2) -> Dictionary:
	var e := {"pos": at, "dir": Vector2i.DOWN, "kind": "heavy", "hp": 4, "speed": 1.8, "reload": 9.0, "is_player": false,
		"spawn": 0.0, "think": 9.0, "turn": 9.0, "iq": 0.0, "carrier": false, "tread": 0.0}
	g.enemies.append(e)
	return e


func _fly(g) -> void:
	for k in 30:
		g._step_shells(0.05)


func _abilities(t) -> void:
	t.section("Tank: new tank abilities")
	# Lancer: one shell goes through the first tank and hits the second.
	var g = await _equip(t, "lancer")
	var p: Dictionary = g.player
	p.pos = Vector2(6, 10)
	p.dir = Vector2i.UP
	var a := _enemy(g, Vector2(6, 8))
	var b := _enemy(g, Vector2(6, 7))
	g.player_fire(p)
	_fly(g)
	t.check(a.hp == 3 and b.hp == 3 and g.shells.is_empty(), "Lancer: a piercing shell hits two tanks in a row (%d, %d)" % [a.hp, b.hp])
	await t.leave_game()
	# Frostbite: the hit tank is frozen in place.
	g = await _equip(t, "frostbite")
	p = g.player
	p.pos = Vector2(6, 10)
	p.dir = Vector2i.UP
	a = _enemy(g, Vector2(6, 8))
	a.dir = Vector2i.LEFT
	g.player_fire(p)
	_fly(g)
	var at: Vector2 = a.pos
	g._step_enemies(0.5)
	t.check(a.hp == 3 and float(a.get("stun", 0.0)) > 0.0 and a.pos == at, "Frostbite: a freeze shell stops the tank it hits")
	for k in 6:
		g._step_enemies(0.5)
	t.check(float(a.stun) == 0.0, "the freeze wears off after %.1f s" % g.STUN_TIME)
	await t.leave_game()
	# Carom: a shell fired at steel turns instead of stopping.
	g = await _equip(t, "carom")
	p = g.player
	p.pos = Vector2(3, 5)
	p.dir = Vector2i.UP
	g.player_fire(p)
	for k in 6:
		g._step_shells(0.05)
	t.check(g.shells.size() == 1 and g.shells[0].dir != Vector2i.UP and int(g.shells[0].bounces) == 0, "Carom: a shell ricochets off steel once")
	await t.leave_game()
	# Howitzer: blast shells clear steel.
	g = await _equip(t, "howitzer")
	p = g.player
	p.pos = Vector2(3, 5)
	p.dir = Vector2i.UP
	g.player_fire(p)
	_fly(g)
	t.check(GridKit.at(g.grid, Vector2i(3, 3)) == TankLevels.EMPTY, "Howitzer: a blast shell blows up steel")
	await t.leave_game()
	# Janus: one shell each way.
	g = await _equip(t, "janus")
	p = g.player
	p.pos = Vector2(6, 9)
	p.dir = Vector2i.LEFT
	g.player_fire(p)
	t.check(g.shells.size() == 2 and g.shells.any(func(s): return s.dir == Vector2i.LEFT and s.pos.x < 6.0)
		and g.shells.any(func(s): return s.dir == Vector2i.RIGHT and s.pos.x > 6.0), "Janus: fires forward and backward")
	await t.leave_game()
	# Mender: repairs one hit point every 10 s, never above full armour.
	g = await _equip(t, "mender")
	p = g.player
	var full: int = p.hp
	p.hp = 1
	for k in 21:
		g._step_player(0.5)
	t.check(p.hp == 2 and full >= 2, "Mender: repairs 1 armour after 10 s")
	for k in 200:
		g._step_player(0.5)
	t.check(p.hp == full, "Mender: repairs up to full armour and no further (%d)" % full)
	await t.leave_game()
	# Otter: drives onto water; the Ranger can't.
	g = await _equip(t, "otter")
	p = g.player
	p.pos = Vector2(9, 4.5)
	t.check(not g._rect_blocked(Vector2(9, 3.6), g.HALF, p), "Otter: drives onto water")
	await t.leave_game()
	g = await _equip(t, "ranger")
	p = g.player
	p.pos = Vector2(9, 4.5)
	t.check(g._rect_blocked(Vector2(9, 3.6), g.HALF, p), "the Ranger is still stopped by water")
	await t.leave_game()
	# Aegis and Phantom: longer spawn shields. Blaster: starts with rockets.
	g = await _equip(t, "aegis")
	t.check(absf(g.player.shield - 8.0) < 0.01, "Aegis: 8 s spawn shield")
	await t.leave_game()
	g = await _equip(t, "phantom")
	t.check(absf(g.player.shield - 5.0) < 0.01 and g.player.speed > (g.PLAYER_SPEED + g._engine * 0.5) * 1.2, "Phantom: 5 s spawn shield and the fastest tank")
	await t.leave_game()
	g = await _equip(t, "blaster")
	t.check(g.player.weapon == "rocket" and g.player.ammo == g.WEAPONS.rocket.ammo, "Blaster: starts with a full rocket crate")
	g.player.shield = 0.0
	g.player.boat = 0.0
	g.lives = 3
	g._damage_tank(g.player, 99)
	t.check(g.player.weapon == "rocket", "Blaster: a new life starts with rockets again")
	await t.leave_game()
	Economy.equip(ID, "chassis", "ranger")
