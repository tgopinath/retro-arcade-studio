extends RefCounted
## Circus Jump golden tickets: 3 hidden tickets per level, placed off the main
## path (they need a held jump, a held hop or a risky super bounce) and never
## needed to clear a level. Collected tickets are saved as soon as they are
## picked up, per level, so a later attempt only shows the ones still missing.
## Finding all 24 tickets of one act (its 8 levels) pays ACT_REWARD coins once.
## Save sections: "circus_tickets" = {level: bitmask}, "circus_ticket_acts" = {act: true}.
## Also used by the level select screen (descriptor "level_extras").

const GAME := "circus_jump"
const PER_LEVEL := 3
const LEVELS := 40
const ACTS := 5
const ACT_REWARD := 250
const SECTION := "circus_tickets"
const REWARDS := "circus_ticket_acts"


static func mask(level: int) -> int:
	return SaveManager.as_int(SaveManager.section(SECTION).get(str(level), 0))


static func has(level: int, idx: int) -> bool:
	return (mask(level) & (1 << idx)) != 0


static func count(level: int) -> int:
	var n := 0
	for i in PER_LEVEL:
		if has(level, i):
			n += 1
	return n


static func total() -> int:
	var n := 0
	for l in range(1, LEVELS + 1):
		n += count(l)
	return n


static func max_total() -> int:
	return LEVELS * PER_LEVEL


## Act index (0..4) of a level: level n plays act (n - 1) % 5.
static func act_of(level: int) -> int:
	return (level - 1) % ACTS


static func act_levels(act: int) -> Array:
	var out: Array = []
	for l in range(act + 1, LEVELS + 1, ACTS):
		out.append(l)
	return out


static func act_count(act: int) -> int:
	var n := 0
	for l in act_levels(act):
		n += count(l)
	return n


static func act_max() -> int:
	return (LEVELS / ACTS) * PER_LEVEL


static func act_rewarded(act: int) -> bool:
	return bool(SaveManager.section(REWARDS).get(str(act), false))


static func acts_rewarded() -> int:
	return SaveManager.section(REWARDS).size()


## Records ticket idx of a level. Returns {new: bool, act_reward: coins paid now (0 if none)}.
static func collect(level: int, idx: int) -> Dictionary:
	if level < 1 or level > LEVELS or idx < 0 or idx >= PER_LEVEL or has(level, idx):
		return {"new": false, "act_reward": 0}
	SaveManager.section(SECTION)[str(level)] = mask(level) | (1 << idx)
	SaveManager.mark_dirty()
	Achievements.add_stat(GAME, "tickets")
	var act := act_of(level)
	var paid := 0
	if act_count(act) >= act_max() and not act_rewarded(act):
		SaveManager.section(REWARDS)[str(act)] = true
		Economy.add_coins(ACT_REWARD, "tickets_act:%d" % act)
		Achievements.set_stat_max(GAME, "ticket_acts", acts_rewarded())
		paid = ACT_REWARD
	return {"new": true, "act_reward": paid}


static func reset() -> void:
	SaveManager.section(SECTION).clear()
	SaveManager.section(REWARDS).clear()
	SaveManager.mark_dirty()


# --- level select hooks (GameDescriptor.level_extras) ------------------------

static func level_note(_game_id: String, level: int) -> String:
	return "Tickets %d/%d" % [count(level), PER_LEVEL]


static func summary(_game_id: String) -> String:
	return "Golden tickets %d / %d  ·  full acts %d / %d" % [total(), max_total(), acts_rewarded(), ACTS]
