extends Node
## Studio-wide coin wallet, cosmetic ownership and equipped items.
## Coins are shared across all games. Items are keyed "game_id:item_id".
## Section "economy" = {coins, lifetime, owned: {key: true}, equipped: {game_id: {slot: item_id}}, last_bonus}

signal coins_changed(total: int, delta: int)
signal item_unlocked(game_id: String, item_id: String)
signal item_equipped(game_id: String, slot: String, item_id: String)

const DAILY_BONUS := 50

var _e: Dictionary


func _ready() -> void:
	_bind()
	SaveManager.reset_done.connect(_bind)


func _bind() -> void:
	_e = SaveManager.section("economy")
	for k in ["owned", "equipped", "upgrades"]:
		if not _e.has(k):
			_e[k] = {}


var coins: int:
	get: return SaveManager.as_int(_e.get("coins", 0))


func add_coins(amount: int, reason := "") -> void:
	if amount <= 0:
		return
	_e["coins"] = coins + amount
	_e["lifetime"] = SaveManager.as_int(_e.get("lifetime", 0)) + amount
	SaveManager.mark_dirty()
	Analytics.track("coins_earned", {"amount": amount, "reason": reason})
	coins_changed.emit(coins, amount)


func can_afford(amount: int) -> bool:
	return coins >= amount


func spend(amount: int, reason := "") -> bool:
	if amount < 0 or coins < amount:
		return false
	_e["coins"] = coins - amount
	SaveManager.mark_dirty()
	Analytics.track("coins_spent", {"amount": amount, "reason": reason})
	coins_changed.emit(coins, -amount)
	return true


func owns(game_id: String, item_id: String) -> bool:
	return bool(_e["owned"].get(game_id + ":" + item_id, false))


func grant(game_id: String, item_id: String) -> void:
	if owns(game_id, item_id):
		return
	_e["owned"][game_id + ":" + item_id] = true
	SaveManager.mark_dirty()
	item_unlocked.emit(game_id, item_id)


## Buys an item with coins. Returns true on success (or if already owned).
func buy(game_id: String, item_id: String, price: int) -> bool:
	if owns(game_id, item_id):
		return true
	if not spend(price, "item:" + game_id + ":" + item_id):
		return false
	grant(game_id, item_id)
	return true


func equipped(game_id: String, slot: String, fallback := "") -> String:
	return str(_e["equipped"].get(game_id, {}).get(slot, fallback))


func equip(game_id: String, slot: String, item_id: String) -> void:
	if not _e["equipped"].has(game_id):
		_e["equipped"][game_id] = {}
	_e["equipped"][game_id][slot] = item_id
	SaveManager.mark_dirty()
	item_equipped.emit(game_id, slot, item_id)


## Upgrade levels (0 = not bought). Prices come from the game's descriptor.
func upgrade_level(game_id: String, upgrade_id: String) -> int:
	if not _e.has("upgrades"):
		_e["upgrades"] = {}
	return SaveManager.as_int(_e["upgrades"].get(game_id + ":" + upgrade_id, 0))


## Buys the next level of an upgrade. Returns true on success.
func buy_upgrade(game_id: String, upgrade_id: String, price: int) -> bool:
	if not spend(price, "upgrade:" + game_id + ":" + upgrade_id):
		return false
	_e["upgrades"][game_id + ":" + upgrade_id] = upgrade_level(game_id, upgrade_id) + 1
	SaveManager.mark_dirty()
	return true


func daily_bonus_available() -> bool:
	return str(_e.get("last_bonus", "")) != Time.get_date_string_from_system()


func claim_daily_bonus() -> int:
	if not daily_bonus_available():
		return 0
	_e["last_bonus"] = Time.get_date_string_from_system()
	add_coins(DAILY_BONUS, "daily_bonus")
	return DAILY_BONUS
