extends Node
## Monetization: optional rewarded ads, capped interstitials and the one-time
## "Remove Ads" purchase.
##
## Rules enforced here, not left to each game:
##  * No ad is ever shown while `gameplay_active` is true.
##  * Ads and purchases are never required for progression; every rewarded
##    placement is an optional bonus.
##  * Interstitials only appear on a natural break between runs and are capped:
##    never for a player's first few runs, at most every 4 runs, 3 minutes
##    apart, 3 per session, and never after "Remove Ads".
##
## Providers: on Android with the plugins exported, AdmobProvider (Google
## Mobile Ads + UMP consent) and BillingProvider (Play Billing) are used.
## Elsewhere (desktop, tests) a stub simulates ads/purchases in debug builds
## and reports "not available" in release builds so the UI hides the buttons.

signal purchase_completed(product_id: String)
signal ads_removed_changed(removed: bool)
signal consent_changed(status: String)

const INTERSTITIAL_EVERY_N_GAMES := 4
const INTERSTITIAL_MIN_SECONDS := 180
const INTERSTITIAL_SESSION_CAP := 3
const INTERSTITIAL_GRACE_RUNS := 5   # lifetime runs before the first interstitial
const PRIVACY_POLICY_URL := "https://tgopinath.github.io/retro-arcade-studio/privacy.html"

const PRODUCTS := {
	"remove_ads": {"title": "Remove Ads", "price": "$2.99", "kind": "non_consumable"},
}

var gameplay_active := false
var ads: Object       # is_rewarded_ready / is_interstitial_ready / show_rewarded / show_interstitial
var store: Object     # is_store_ready / purchase / restore / price
var _m: Dictionary
var _games_since_interstitial := 0
var _session_interstitials := 0
var _last_interstitial := -1e9
var _real_store := false


func _ready() -> void:
	_bind()
	SaveManager.reset_done.connect(_bind)
	var stub := _StubProvider.new(OS.is_debug_build())
	ads = stub
	store = stub
	if AdmobProvider.available():
		var a := AdmobProvider.new()
		a.name = "Admob"
		add_child(a)
		a.consent_changed.connect(func(s: String): consent_changed.emit(s))
		a.setup(app_game_id())
		ads = a
	if BillingProvider.available():
		var b := BillingProvider.new()
		b.name = "Billing"
		add_child(b)
		b.setup(PRODUCTS, _grant)
		store = b
		_real_store = true
		# Silent restore on every launch: reinstalls / new devices get their
		# entitlement back, and refunded purchases are revoked.
		b.connected_and_queried.connect(_sync_entitlements)


func _bind() -> void:
	_m = SaveManager.section("monetization")
	if not _m.has("owned"):
		_m["owned"] = {}
	if not _m.has("runs"):
		_m["runs"] = 0


## Game id of a single-game build (feature tag "game_<id>"), else "studio".
static func app_game_id() -> String:
	var g: String = load("res://games/registry.gd").build_game()
	return g if g != "" else "studio"


func set_provider(p: Object) -> void:
	ads = p
	store = p


var ads_removed: bool:
	get: return bool(_m["owned"].get("remove_ads", false))


func owns_product(product_id: String) -> bool:
	return bool(_m["owned"].get(product_id, false))


func rewarded_available() -> bool:
	return not gameplay_active and ads.is_rewarded_ready()


func store_available() -> bool:
	return store.is_store_ready()


## Localised price from Play when known, otherwise the catalogue default.
func price(product_id: String) -> String:
	var p := ""
	if store.has_method("price"):
		p = store.price(product_id)
	return p if p != "" else str(PRODUCTS[product_id].price)


## Shows an optional rewarded ad. callback(granted: bool).
func show_rewarded(placement: String, callback: Callable) -> void:
	if not rewarded_available():
		callback.call(false)
		return
	Analytics.track("rewarded_start", {"placement": placement})
	Audio.duck(true)
	ads.show_rewarded(func(granted: bool):
		Audio.duck(false)
		Analytics.track("rewarded_end", {"placement": placement, "granted": granted})
		callback.call(granted))


## Call when a run ends and the player leaves the result screen. Shows an
## interstitial only if every cap allows it, then calls `then` (immediately if
## no ad is shown). Returns true if an ad was shown.
func maybe_show_interstitial(placement: String, then := Callable()) -> bool:
	_games_since_interstitial += 1
	_m["runs"] = int(_m["runs"]) + 1
	SaveManager.mark_dirty()
	var now := Time.get_ticks_msec() / 1000.0
	var allowed: bool = not ads_removed and not gameplay_active \
		and int(_m["runs"]) > INTERSTITIAL_GRACE_RUNS \
		and _session_interstitials < INTERSTITIAL_SESSION_CAP \
		and _games_since_interstitial >= INTERSTITIAL_EVERY_N_GAMES \
		and now - _last_interstitial >= INTERSTITIAL_MIN_SECONDS \
		and ads.is_interstitial_ready()
	if not allowed:
		if then.is_valid():
			then.call()
		return false
	_games_since_interstitial = 0
	_session_interstitials += 1
	_last_interstitial = now
	Analytics.track("interstitial", {"placement": placement})
	Audio.duck(true)
	ads.show_interstitial(func():
		Audio.duck(false)
		if then.is_valid():
			then.call())
	return true


## Starts a purchase. callback(success: bool). The provider grants the item
## (through _grant) before reporting success.
func purchase(product_id: String, callback: Callable) -> void:
	if not PRODUCTS.has(product_id) or not store_available():
		callback.call(false)
		return
	store.purchase(product_id, callback)


## callback(ids: Array) — empty when the store could not be reached.
func restore_purchases(callback: Callable) -> void:
	store.restore(func(ids):
		if ids == null:
			UI.toast("Couldn't reach Google Play. Try again later.", "info")
			callback.call([])
			return
		_sync_entitlements(ids)
		callback.call(ids))


## `ids` is the authoritative owned list from the store.
func _sync_entitlements(ids: Array) -> void:
	for id in ids:
		if PRODUCTS.has(id) and PRODUCTS[id].kind == "non_consumable":
			_grant(id)
	if not _real_store:
		return
	for id in PRODUCTS:
		if PRODUCTS[id].kind == "non_consumable" and owns_product(id) and not id in ids:
			_m["owned"].erase(id)   # refunded / revoked
			SaveManager.mark_dirty()
			if id == "remove_ads":
				ads_removed_changed.emit(false)


func _grant(product_id: String) -> void:
	if not PRODUCTS.has(product_id):
		return
	var p: Dictionary = PRODUCTS[product_id]
	if p.kind == "non_consumable":
		if owns_product(product_id):
			return
		_m["owned"][product_id] = true
	if p.has("coins"):
		Economy.add_coins(int(p.coins), "iap")
	SaveManager.mark_dirty()
	Analytics.track("purchase", {"product": product_id})
	purchase_completed.emit(product_id)
	if product_id == "remove_ads":
		ads_removed_changed.emit(true)


# --- privacy -----------------------------------------------------------------

## "obtained" | "not_required" | "required" | "error" | "unknown" | "n/a"
func consent_status() -> String:
	return ads.consent_status if ads is AdmobProvider else "n/a"


## Whether the "Privacy choices" entry point must be offered (UMP: required in
## regions where consent applies). Always offered once ads are real.
func privacy_options_available() -> bool:
	return ads is AdmobProvider


func show_privacy_options() -> void:
	if ads is AdmobProvider:
		ads.show_privacy_options()


## Debug only: forget the consent choice so the form shows again next launch.
func reset_consent() -> void:
	if ads is AdmobProvider and OS.is_debug_build():
		ads.admob.reset_consent_info()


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
	func price(_id: String) -> String: return ""

	func show_rewarded(cb: Callable) -> void:
		UI.show_ad_simulation("Rewarded ad (simulated)", func(): cb.call(true))

	func show_interstitial(cb: Callable) -> void:
		UI.show_ad_simulation("Interstitial (simulated)", cb)

	func purchase(product_id: String, cb: Callable) -> void:
		if not product_id in _owned:
			_owned.append(product_id)
		UI.show_ad_simulation("Purchase: %s (simulated)" % product_id, func():
			Monetization._grant(product_id)
			cb.call(true))

	func restore(cb: Callable) -> void:
		cb.call(_owned.duplicate())
