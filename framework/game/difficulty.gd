class_name Difficulty
extends RefCounted
## Per-game difficulty: Easy, Normal or Hard, picked on the game's hub and
## remembered per game in SaveManager section "difficulty" (game_id -> id).
## Normal is the default, so saves from before difficulty existed play exactly
## as they did. Games read it through BaseGame.difficulty / BaseGame.diff().
##
## High scores: Normal keeps the plain mode key ("classic"), so existing
## tables stay valid. Easy and Hard get their own tables ("classic@hard").
## Daily challenges and two-player matches always play on Normal.

const IDS := ["easy", "normal", "hard"]
const NAMES := {"easy": "Easy", "normal": "Normal", "hard": "Hard"}
const ICONS := {"easy": "heart", "normal": "play", "hard": "bolt"}
## Coins at game over are scaled so Easy isn't the best farm and Hard pays more.
const COIN_MULT := {"easy": 0.75, "normal": 1.0, "hard": 1.35}


static func get_for(game_id: String) -> String:
	var d := str(SaveManager.section("difficulty").get(game_id, "normal"))
	return d if d in IDS else "normal"


static func set_for(game_id: String, d: String) -> void:
	if not d in IDS:
		return
	SaveManager.section("difficulty")[game_id] = d
	SaveManager.mark_dirty()


## Picks one of three values by difficulty.
static func pick(d: String, easy, normal, hard):
	match d:
		"easy": return easy
		"hard": return hard
	return normal


## Score-table key for a mode at a difficulty.
static func score_key(mode: String, d: String) -> String:
	return mode if d == "normal" or d == "" else mode + "@" + d


static func label(d: String) -> String:
	return NAMES.get(d, "Normal")
