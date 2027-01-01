class_name GameDescriptor
extends RefCounted
## Everything the shared framework needs to know about one game: its
## identity, look, modes, tutorial, skins, achievements and daily config.
## Each game provides one via games/<id>/descriptor.gd -> static make().

var id := ""
var title := ""
var tagline := ""
var color := Color("#ff5a7a")       # primary brand colour of the game
var color2 := Color("#3ad1c8")      # secondary
var icon := "play"                  # ArcadeIcon name used on cards
var orientation := "portrait"       # "portrait" | "landscape"
var scene := ""                     # res:// path to the gameplay scene or script
var modes: Array = []               # [{id, title, desc, icon}]
var level_count := 0                # >0 enables the level-select screen
var instructions: Array = []        # [{title, text, icon}]  tutorial pages
var controls := ""                  # one-line controls summary
var skin_slots: Array = []          # [{slot, title, items: [{id, name, price, colors: [...]}]}]
var achievements: Array = []        # see Achievements
var daily: Dictionary = {}          # see Daily
var music: Dictionary = {}          # see Audio.play_music
var upgrades: Array = []            # [{id, name, desc, icon, prices: [int...]}] (levels = prices.size())
var missions: Array = []            # [{id, desc, stat, goal, per_run, coins}] see Missions
var theme: Dictionary = {}         # optional per-game skin: {pattern, bg_top, bg_bottom, surface, glow}
var coins_per_points := 10          # points needed for 1 coin at game over
var dev_only := false               # only shown in debug builds
var free_levels := false            # level select opens every level (no unlock order)
var difficulty_modes := true        # hub offers Easy / Normal / Hard (see Difficulty)
var profile: Dictionary = {}        # optional player profile card: avatars, frames, titles (see Profile)
var hub_extras := ""                # optional res:// script with static build(game, theme) -> Array[Control] for the hub
var level_screen := ""              # optional screen the hub's Level select opens instead of the plain grid (e.g. a world picker)
var online: Dictionary = {}         # optional online texts: {desc, crew_title, crew_desc} (see framework/online)
var level_extras := ""              # optional script with static level_note(game_id, level) -> String and
                                    # summary(game_id) -> String, shown on the level select (e.g. collectibles)
## Mode entries may also carry "players": 2 (local two-player on one phone,
## not recorded in high scores) or "practice": true (not recorded either).


static func from_dict(d: Dictionary) -> GameDescriptor:
	var g := GameDescriptor.new()
	for k in d:
		if k in ["color", "color2"]:
			g.set(k, Color(d[k]))
		else:
			g.set(k, d[k])
	return g


func mode(mode_id: String) -> Dictionary:
	for m in modes:
		if m.id == mode_id:
			return m
	return {"id": mode_id, "title": mode_id.capitalize()}


func upgrade(upgrade_id: String) -> Dictionary:
	for u in upgrades:
		if u.id == upgrade_id:
			return u
	return {}


func skin_slot(slot: String) -> Dictionary:
	for s in skin_slots:
		if s.slot == slot:
			return s
	return {}


## Returns the equipped item dictionary for a slot (first item if none chosen).
func equipped_item(slot: String) -> Dictionary:
	var s := skin_slot(slot)
	if s.is_empty() or s.items.is_empty():
		return {}
	var chosen := Economy.equipped(id, slot, s.items[0].id)
	for it in s.items:
		if it.id == chosen:
			return it
	return s.items[0]
