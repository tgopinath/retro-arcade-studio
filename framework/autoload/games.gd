extends Node
## Game registry. Loads every descriptor listed in games/registry.gd, registers
## its achievements and grants free (price 0) cosmetics.

var _games: Array[GameDescriptor] = []
var _by_id: Dictionary = {}


func _ready() -> void:
	var registry = load("res://games/registry.gd")
	for path in registry.DESCRIPTORS:
		var g: GameDescriptor = GameDescriptor.from_dict(load(path).make())
		if g.dev_only and not OS.is_debug_build():
			continue
		_games.append(g)
		_by_id[g.id] = g
		Achievements.register(g.id, g.achievements)
		Missions.register(g.id, g.missions)
		_grant_free_items(g)
	SaveManager.reset_done.connect(func():
		for g in _games:
			_grant_free_items(g))


func _grant_free_items(g: GameDescriptor) -> void:
	for slot in g.skin_slots:
		for it in slot.items:
			if int(it.get("price", 0)) == 0:
				Economy.grant(g.id, it.id)


func list() -> Array[GameDescriptor]:
	return _games


func get_game(game_id: String) -> GameDescriptor:
	return _by_id.get(game_id)
