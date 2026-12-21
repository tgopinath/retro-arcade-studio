class_name Profile
extends RefCounted
## Player profile per game: an avatar, a frame and a title, each picked from
## a list the game declares in its descriptor:
##
##   "profile": {
##       "avatars": true,                       # offer the shared avatar set below
##       "frames": [{id, name, style, color, unlock}],   # style: see ProfileCard.FRAME_STYLES
##       "titles": [{id, name, unlock}],
##   }
##
## `unlock` is a rule over real progress (empty = free from the start):
##   {"achievement": "boss_snake"}          that achievement is unlocked
##   {"stat": "top_floor", "goal": 10}      Achievements stat >= goal
##   {"score": 1000}                        best score in any mode >= n
##   {"badge": 1}                           seasonal event badges earned >= n
## A rule may carry "text" to describe it; otherwise one is generated.
##
## Picks are saved in SaveManager section "profile"[game_id] = {avatar, frame, title}.
## A saved pick that is no longer unlocked falls back to the first unlocked item.

const KINDS := ["avatar", "frame", "title"]

## Shared avatar set, drawn in code by ProfileCard.paint_avatar.
const AVATARS := [
	{"id": "fox", "name": "Fox", "colors": ["#3a1f4f", "#ff8f4a", "#fff1e0"]},
	{"id": "cat", "name": "Cat", "colors": ["#1f2a4f", "#aab2e0", "#ffb3c7"]},
	{"id": "robot", "name": "Robot", "colors": ["#12303a", "#7fe7ff", "#ff4f7b"]},
	{"id": "ghost", "name": "Ghost", "colors": ["#2b1a4a", "#f6f7ff", "#6c5cff"]},
	{"id": "alien", "name": "Alien", "colors": ["#0f2a22", "#5ee38a", "#1b1b2b"]},
	{"id": "frog", "name": "Frog", "colors": ["#13324a", "#2fbf71", "#ff5a7a"]},
	{"id": "owl", "name": "Owl", "colors": ["#2a1d14", "#c98a4b", "#ffc93c"]},
	{"id": "astronaut", "name": "Astronaut", "colors": ["#0c0f26", "#f6f7ff", "#3dc5ff"]},
	{"id": "panda", "name": "Panda", "colors": ["#1f3a2a", "#f6f7ff", "#1b1b2b"]},
	{"id": "dragon", "name": "Dragon", "colors": ["#3a0f1f", "#ff3d6e", "#ffc93c"]},
]

const DEFAULT_FRAME := {"id": "ring", "name": "Ring", "style": "ring"}


static func spec(game_id: String) -> Dictionary:
	var g := Games.get_game(game_id)
	return g.profile if g else {}


static func has_profile(game_id: String) -> bool:
	return not spec(game_id).is_empty()


## All items of a kind for a game (locked ones included).
static func items(game_id: String, kind: String) -> Array:
	var s := spec(game_id)
	match kind:
		"avatar":
			return AVATARS if s.get("avatars", false) else []
		"frame":
			var f: Array = s.get("frames", [])
			return f if not f.is_empty() else [DEFAULT_FRAME]
		"title":
			return s.get("titles", [])
	return []


static func find(game_id: String, kind: String, item_id: String) -> Dictionary:
	for it in items(game_id, kind):
		if it.id == item_id:
			return it
	return {}


static func is_unlocked(game_id: String, item: Dictionary) -> bool:
	return rule_met(game_id, item.get("unlock", {}))


static func rule_met(game_id: String, rule: Dictionary) -> bool:
	if rule.is_empty():
		return true
	if rule.has("achievement"):
		return Achievements.is_unlocked(game_id, str(rule.achievement))
	if rule.has("stat"):
		return Achievements.stat(game_id, str(rule.stat)) >= int(rule.get("goal", 1))
	if rule.has("score"):
		return Scores.best(game_id) >= int(rule.score)
	if rule.has("badge"):
		return Achievements.stat(game_id, "event_badges") >= int(rule.badge)
	return false


static func rule_text(game_id: String, rule: Dictionary) -> String:
	if rule.is_empty():
		return "Free"
	if rule.has("text"):
		return str(rule.text)
	if rule.has("achievement"):
		for d in Achievements.defs(game_id):
			if d.id == rule.achievement:
				return "Achievement: %s" % d.title
		return "Achievement: %s" % str(rule.achievement).capitalize()
	if rule.has("stat"):
		return "%s %d" % [str(rule.stat).capitalize(), int(rule.get("goal", 1))]
	if rule.has("score"):
		return "Score %d in one run" % int(rule.score)
	if rule.has("badge"):
		return "Earn a seasonal event badge"
	return "Locked"


static func unlocked_count(game_id: String, kind: String) -> int:
	return items(game_id, kind).filter(func(it): return is_unlocked(game_id, it)).size()


static func _store(game_id: String) -> Dictionary:
	var all := SaveManager.section("profile")
	if typeof(all.get(game_id)) != TYPE_DICTIONARY:
		all[game_id] = {}
	return all[game_id]


## The picked item of a kind, or the first unlocked one ({} if none).
static func selected(game_id: String, kind: String) -> Dictionary:
	var saved := str(SaveManager.section("profile").get(game_id, {}).get(kind, ""))
	var first := {}
	for it in items(game_id, kind):
		if not is_unlocked(game_id, it):
			continue
		if it.id == saved:
			return it
		if first.is_empty():
			first = it
	return first


## Saves a pick. Refuses unknown or locked items.
static func select(game_id: String, kind: String, item_id: String) -> bool:
	var it := find(game_id, kind, item_id)
	if it.is_empty() or not is_unlocked(game_id, it):
		return false
	_store(game_id)[kind] = item_id
	SaveManager.mark_dirty()
	return true
