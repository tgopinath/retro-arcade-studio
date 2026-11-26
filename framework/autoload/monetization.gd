extends Node
## Monetization integration points: rewarded ads, optional interstitials,
## one-time "Remove Ads" and cosmetic purchases.
##
## Rules enforced here, not left to each game:
##  * No ad is ever shown while `gameplay_active` is true.
##  * Ads and purchases are never required for progression; every rewarded
##    placement is an optional bonus.
##  * Interstitials are frequency-capped and disabled after "Remove Ads".
##
## The default provider is a stub. In debug builds it simulates ads/purchases
## so every flow can be tested; in release builds it reports "not available"
## and the UI hides the related buttons. To ship real ads, implement an object
## with the same methods as _StubProvider (e.g. wrapping an AdMob / Play
## Billing Android plugin) and pass it to set_provider().

signal purchase_completed(product_id: String)
signal ads_removed_changed(removed: bool)

const INTERSTITIAL_EVERY_N_GAMES := 4
const INTERSTITIAL_MIN_SECONDS := 180

const PRODUCTS := {
	"remove_ads": {"title": "Remove Ads", "price": "$2.99", "kind": "non_consumable"},
	"coins_small": {"title": "Coin Pouch (500)", "price": "$0.99", "kind": "consumable", "coins": 500},
	"cosmetic_bundle": {"title": "Neon Cosmetics Bundle", "price": "$1.99", "kind": "non_consumable"},
}

var gameplay_active := false
var provider: Object
var _m: Dictionary
var _games_since_interstitial := 0
var _last_interstitial := -1e9


func _ready() -> void:
	_bind()
	SaveManager.reset_done.connect(_bind)
	provider = _StubProvider.new(OS.is_debug_build())


func _bind() -> void:
	_m = SaveManager.section("monetization")
	if not _m.has("owned"):
		_m["owned"] = {}


func set_provider(p: Object) -> void:
	provider = p


var ads_removed: bool:
	get: return bool(_m["owned"].get("remove_ads", false))


func owns_product(product_id: String) -> bool:
	return bool(_m["owned"].get(product_id, false))


func rewarded_available() -> bool:
	return not gameplay_active and provider.is_rewarded_ready()


func store_available() -> bool:
	return provider.is_store_ready()


## Shows an optional rewarded ad. callback(granted: bool).
func show_rewarded(placement: String, callback: Callable) -> void:
	if not rewarded_available():
		callback.call(false)
		return
	Analytics.track("rewarded_start", {"placement": placement})
	Audio.duck(true)
	provider.show_rewarded(func(granted: bool):
		Audio.duck(false)
		Analytics.track("rewarded_end", {"placement": placement, "granted": granted})
		callback.call(granted))


## Call when a run ends and the player is on a natural break (game over screen
## dismissed). Shows an interstitial only if all caps allow it, then calls
## `then` (immediately if no ad is shown). Returns true if an ad was shown.
func maybe_show_interstitial(placement: String, then := Callable()) -> bool:
	_games_since_interstitial += 1
	var now := Time.get_ticks_msec() / 1000.0
	var allowed: bool = not ads_removed and not gameplay_active and provider.is_interstitial_ready() \
		and _games_since_interstitial >= INTERSTITIAL_EVERY_N_GAMES and now - _last_interstitial >= INTERSTITIAL_MIN_SECONDS
	if not allowed:
		if then.is_valid():
			then.call()
		return false
	_games_since_interstitial = 0
	_last_interstitial = now
	Analytics.track("interstitial", {"placement": placement})
	Audio.duck(true)
	provider.show_interstitial(func():
		Audio.duck(false)
		if then.is_valid():
			then.call())
	return true


## Starts a purchase. callback(success: bool).
func purchase(product_id: String, callback: Callable) -> void:
	if not PRODUCTS.has(product_id) or not store_available():
		callback.call(false)
		return
	provider.purchase(product_id, func(ok: bool):
		if ok:
			_grant(product_id)
		callback.call(ok))


func restore_purchases(callback: Callable) -> void:
	provider.restore(func(ids: Array):
		for id in ids:
			if PRODUCTS.get(id, {}).get("kind") == "non_consumable":
				_grant(id)
		callback.call(ids))


func _grant(product_id: String) -> void:
	var p: Dictionary = PRODUCTS[product_id]
	if p.kind == "non_consumable":
		_m["owned"][product_id] = true
	if p.has("coins"):
		Economy.add_coins(int(p.coins), "iap")
	SaveManager.mark_dirty()
	Analytics.track("purchase", {"product": product_id})
	purchase_completed.emit(product_id)
	if product_id == "remove_ads":
		ads_removed_changed.emit(true)


## Stub provider. Simulates success in debug builds, unavailable in release.
class _StubProvider:
	extends RefCounted
	var simulate: bool
	var _owned: Array = []

	func _init(sim: bool) -> void:
		simulate = sim

	func is_rewarded_ready() -> bool: return simulate
	func is_interstitial_ready() -> bool: return simulate
	func is_store_ready() -> bool: return simulate

	func show_rewarded(cb: Callable) -> void:
		UI.show_ad_simulation("Rewarded ad (simulated)", func(): cb.call(true))

	func show_interstitial(cb: Callable) -> void:
		UI.show_ad_simulation("Interstitial (simulated)", cb)

	func purchase(product_id: String, cb: Callable) -> void:
		if not product_id in _owned:
			_owned.append(product_id)
		UI.show_ad_simulation("Purchase: %s (simulated)" % product_id, func(): cb.call(true))

	func restore(cb: Callable) -> void:
		cb.call(_owned.duplicate())
