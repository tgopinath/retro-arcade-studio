extends RefCounted
## Snake Evolution: the Challenge Tower. 30 floors, each generated
## deterministically from its number. Floors cycle through goals (eat N
## foods, reach a length, survive with rivals) and every 5th floor is a boss
## fight. Rock layouts use a seed derived from the floor number.

const FLOORS := 30
const GOALS := ["eat", "length", "survive", "eat"]


static func seed_for(n: int) -> int:
	return abs(hash("snake_tower_%d" % n))


static func build(n: int) -> Dictionary:
	n = clampi(n, 1, FLOORS)
	var d := {"floor": n, "seed": seed_for(n), "rivals": 0, "rocks": 2 + n / 3, "boss_hp": 0, "boss_len": 0}
	if n % 5 == 0:
		d["goal"] = "boss"
		d["target"] = 1
		d["boss_hp"] = 2 + n / 10            # 2..5
		d["boss_len"] = mini(10 + n / 5, 14)
		d["rivals"] = 0 if n < 15 else 1
		d["par"] = 40.0 + n
	else:
		var g: String = GOALS[(n - 1 - (n - 1) / 5) % GOALS.size()]
		d["goal"] = g
		match g:
			"eat":
				d["target"] = 6 + n / 2
				d["par"] = 3.2 * float(d.target)
			"length":
				d["target"] = 10 + n / 2
				d["par"] = 2.4 * float(d.target)
			"survive":
				d["target"] = 25 + n            # seconds
				d["par"] = 0.0
		d["rivals"] = (1 if n >= 3 else 0) + (1 if n >= 12 else 0) + (1 if n >= 22 else 0)
		if g == "survive":
			d["rivals"] = d.rivals + 1
	return d


## Short goal text for banners and the HUD.
static func goal_text(d: Dictionary) -> String:
	match str(d.goal):
		"eat": return "EAT %d" % int(d.target)
		"length": return "GROW TO %d" % int(d.target)
		"survive": return "SURVIVE %ds" % int(d.target)
		"boss": return "BEAT THE BOSS"
	return ""


## Stars for a cleared floor. Timed goals compare with par; survive floors
## count the food eaten while surviving.
static func stars(d: Dictionary, seconds: float, eaten: int) -> int:
	if str(d.goal) == "survive":
		return 3 if eaten >= 10 else (2 if eaten >= 5 else 1)
	var par: float = d.par
	if seconds <= par:
		return 3
	return 2 if seconds <= par * 1.6 else 1
