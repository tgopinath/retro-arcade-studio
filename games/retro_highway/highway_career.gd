extends RefCounted
## Retro Highway career: 30 fixed missions played in order. Each mission is
## one goal in one mode. Clearing the next mission pays its coins once (and,
## every 10th, a garage vehicle) and opens the one after it. Completed
## missions can be replayed for fun but pay nothing again.
## Save section "highway_career" = {done: int (missions cleared, 0..30)}.
##
## Stats a mission can ask for (read live from the run, see highway_game.gd):
##   distance      metres driven
##   near          near misses
##   coins_run     coins picked up
##   oncoming      metres driven in oncoming lanes (Two-way)
##   trial_finish  1 when the time-trial flag is reached
##   trial_spare   seconds left on the clock at the time-trial flag

const GAME := "retro_highway"
const SECTION := "highway_career"
const MODE_NAMES := {"endless": "Endless", "night": "Night drive", "trial": "Time trial", "police": "Police chase", "twoway": "Two-way"}
const MISSIONS := [
	{"mode": "endless", "stat": "distance", "goal": 500, "coins": 30, "title": "First lap", "desc": "Drive 500 m"},
	{"mode": "endless", "stat": "coins_run", "goal": 10, "coins": 30, "title": "Loose change", "desc": "Pick up 10 coins in one run"},
	{"mode": "endless", "stat": "near", "goal": 3, "coins": 35, "title": "Close call", "desc": "Get 3 near misses"},
	{"mode": "twoway", "stat": "oncoming", "goal": 150, "coins": 40, "title": "Wrong side", "desc": "Drive 150 m in the oncoming lanes"},
	{"mode": "night", "stat": "distance", "goal": 800, "coins": 40, "title": "Headlights on", "desc": "Drive 800 m at night"},
	{"mode": "trial", "stat": "trial_finish", "goal": 1, "coins": 50, "title": "Beat the clock", "desc": "Finish a time trial"},
	{"mode": "police", "stat": "distance", "goal": 800, "coins": 50, "title": "Rookie getaway", "desc": "Stay free for 800 m"},
	{"mode": "endless", "stat": "distance", "goal": 1500, "coins": 55, "title": "City limits", "desc": "Drive 1,500 m"},
	{"mode": "twoway", "stat": "near", "goal": 5, "coins": 60, "title": "Head-on nerves", "desc": "Get 5 near misses in Two-way"},
	{"mode": "night", "stat": "near", "goal": 5, "coins": 70, "title": "Night shadows", "desc": "Get 5 near misses at night", "vehicle": "auto"},
	{"mode": "endless", "stat": "coins_run", "goal": 25, "coins": 70, "title": "Coin run", "desc": "Pick up 25 coins in one run"},
	{"mode": "twoway", "stat": "oncoming", "goal": 400, "coins": 75, "title": "Against the flow", "desc": "Drive 400 m in the oncoming lanes"},
	{"mode": "police", "stat": "near", "goal": 6, "coins": 80, "title": "Shake them off", "desc": "Get 6 near misses with the police behind you"},
	{"mode": "trial", "stat": "trial_spare", "goal": 10, "coins": 85, "title": "Spare seconds", "desc": "Finish a time trial with 10 s left"},
	{"mode": "night", "stat": "distance", "goal": 2000, "coins": 90, "title": "Night shift", "desc": "Drive 2,000 m at night"},
	{"mode": "endless", "stat": "distance", "goal": 3000, "coins": 95, "title": "Road warrior", "desc": "Drive 3,000 m"},
	{"mode": "twoway", "stat": "distance", "goal": 2000, "coins": 100, "title": "Two-way traveller", "desc": "Drive 2,000 m in Two-way"},
	{"mode": "police", "stat": "distance", "goal": 2000, "coins": 110, "title": "Long chase", "desc": "Stay free for 2,000 m"},
	{"mode": "endless", "stat": "near", "goal": 12, "coins": 115, "title": "Thread the needle", "desc": "Get 12 near misses"},
	{"mode": "twoway", "stat": "oncoming", "goal": 800, "coins": 130, "title": "Chicken run", "desc": "Drive 800 m in the oncoming lanes", "vehicle": "heritage"},
	{"mode": "night", "stat": "coins_run", "goal": 30, "coins": 130, "title": "Moonlight money", "desc": "Pick up 30 coins at night"},
	{"mode": "trial", "stat": "trial_spare", "goal": 20, "coins": 140, "title": "Clock crusher", "desc": "Finish a time trial with 20 s left"},
	{"mode": "police", "stat": "near", "goal": 12, "coins": 150, "title": "Untouchable", "desc": "Get 12 near misses with the police behind you"},
	{"mode": "endless", "stat": "distance", "goal": 5000, "coins": 160, "title": "Cross country", "desc": "Drive 5,000 m"},
	{"mode": "twoway", "stat": "near", "goal": 15, "coins": 175, "title": "Daredevil", "desc": "Get 15 near misses in Two-way"},
	{"mode": "night", "stat": "distance", "goal": 4000, "coins": 190, "title": "Until dawn", "desc": "Drive 4,000 m at night"},
	{"mode": "twoway", "stat": "oncoming", "goal": 1500, "coins": 210, "title": "Wrong-way legend", "desc": "Drive 1,500 m in the oncoming lanes"},
	{"mode": "police", "stat": "distance", "goal": 3500, "coins": 230, "title": "Most wanted", "desc": "Stay free for 3,500 m"},
	{"mode": "trial", "stat": "trial_spare", "goal": 30, "coins": 260, "title": "Time lord", "desc": "Finish a time trial with 30 s left"},
	{"mode": "endless", "stat": "distance", "goal": 8000, "coins": 300, "title": "Highway king", "desc": "Drive 8,000 m", "vehicle": "coach"},
]


static func count() -> int:
	return MISSIONS.size()


## Mission n (1-based).
static func mission(n: int) -> Dictionary:
	return MISSIONS[clampi(n, 1, MISSIONS.size()) - 1]


static func done() -> int:
	return clampi(SaveManager.as_int(SaveManager.section(SECTION).get("done", 0)), 0, MISSIONS.size())


## The mission to play next (1-based), or count() + 1 when the career is over.
static func current() -> int:
	return done() + 1


static func is_done(n: int) -> bool:
	return n <= done()


## Cleared missions and the next one can be played; later ones are locked.
static func is_open(n: int) -> bool:
	return n >= 1 and n <= mini(current(), MISSIONS.size())


static func mode_name(n: int) -> String:
	return str(MODE_NAMES.get(mission(n).mode, str(mission(n).mode).capitalize()))


## Records a cleared mission. Only the next mission in order pays out (coins
## and any vehicle) and advances the career; replays return an empty result.
static func complete(n: int) -> Dictionary:
	if n != current() or n > MISSIONS.size():
		return {}
	var m := mission(n)
	SaveManager.section(SECTION)["done"] = n
	SaveManager.mark_dirty()
	Economy.add_coins(int(m.coins), "career:%d" % n)
	var out := {"coins": int(m.coins), "vehicle": ""}
	if m.has("vehicle") and not Economy.owns(GAME, str(m.vehicle)):
		Economy.grant(GAME, str(m.vehicle))
		out.vehicle = str(m.vehicle)
	Achievements.set_stat_max(GAME, "career_done", n)
	Analytics.track("career_mission", {"mission": n})
	return out


static func reset() -> void:
	SaveManager.section(SECTION).erase("done")
	SaveManager.mark_dirty()
