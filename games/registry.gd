extends RefCounted
## The list of games in the portfolio. Add a game by creating
## games/<id>/descriptor.gd (with static make() -> Dictionary) and listing it here.

const DESCRIPTORS := [
	"res://games/snake_evolution/descriptor.gd",
	"res://games/block_master/descriptor.gd",
	"res://games/brick_breaker/descriptor.gd",
	"res://games/retro_highway/descriptor.gd",
	"res://games/balloon_pop/descriptor.gd",
	"res://games/maze_runner/descriptor.gd",
	"res://games/tank_battle/descriptor.gd",
	"res://games/circus_jump/descriptor.gd",
	"res://games/bomb_maze/descriptor.gd",
	"res://games/gold_escape/descriptor.gd",
	"res://games/sandbox/descriptor.gd",
]


## Folder name of the game this build is dedicated to (export feature tag
## "game_<folder>", e.g. game_snake_evolution), or "" for the all-games build.
static func build_game() -> String:
	for path: String in DESCRIPTORS:
		var folder := path.get_base_dir().get_file()
		if OS.has_feature("game_" + folder):
			return folder
	return ""
