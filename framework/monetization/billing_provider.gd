class_name BillingProvider
extends Node
## Real in-app purchases via the official Godot Google Play Billing plugin.
##
##  * Connects on start, queries product details (localised prices) and the
##    user's existing purchases, so Remove Ads / bundles restore automatically
##    on every launch and on reinstall (same Google account).
##  * Non-consumables (remove_ads, cosmetic_bundle) are acknowledged — Play
##    refunds unacknowledged purchases after 3 days. Consumables (coins) are
##    consumed after being granted.
##  * Pending purchases are never granted until they become PURCHASED.

signal owned_changed(product_id: String)
## Fired after each automatic purchases query (connect / reconnect) with the
## authoritative list of owned product ids.
signal connected_and_queried(owned: Array)

var billing: BillingClient
var prices: Dictionary = {}          # product_id -> formatted local price
var _ready_details := false
var _pending_cb: Dictionary = {}      # product_id -> Callable(ok)
var _restore_cb := Callable()
var _kinds: Dictionary                # product_id -> "consumable"/"non_consumable"
var _on_grant: Callable               # func(product_id)


static func available() -> bool:
	return Engine.has_singleton("GodotGooglePlayBilling")


func setup(products: Dictionary, on_grant: Callable) -> void:
	_on_grant = on_grant
	for id in products:
		_kinds[id] = products[id].kind
	billing = BillingClient.new()
	add_child(billing)
	billing.connected.connect(_on_connected)
	billing.disconnected.connect(func(): get_tree().create_timer(10.0).timeout.connect(billing.start_connection))
	billing.connect_error.connect(func(_c, _m): get_tree().create_timer(15.0).timeout.connect(billing.start_connection))
	billing.query_product_details_response.connect(_on_details)
	billing.query_purchases_response.connect(_on_purchases_query)
	billing.on_purchase_updated.connect(_on_purchase_updated)
	billing.acknowledge_purchase_response.connect(func(_r): pass)
	billing.consume_purchase_response.connect(func(_r): pass)
	billing.start_connection()


func _on_connected() -> void:
	billing.query_product_details(PackedStringArray(_kinds.keys()), BillingClient.ProductType.INAPP)
	billing.query_purchases(BillingClient.ProductType.INAPP)


func _on_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		return
	_ready_details = true
	for d in r.get("product_details", []):
		var offers: Array = d.get("one_time_purchase_offer_details_list", [])
		if not offers.is_empty():
			prices[d.product_id] = str(offers[0].get("formatted_price", ""))


func _on_purchases_query(r: Dictionary) -> void:
	var owned: Array = []
	if int(r.get("response_code", -1)) == BillingClient.BillingResponseCode.OK:
		for p in r.get("purchases", []):
			_handle_purchase(p)
			if int(p.purchase_state) == BillingClient.PurchaseState.PURCHASED:
				owned.append_array(p.product_ids)
	if int(r.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		if _restore_cb.is_valid():
			var fail_cb := _restore_cb
			_restore_cb = Callable()
			fail_cb.call(null)   # unknown — callers must not revoke
		return
	if _restore_cb.is_valid():
		var cb := _restore_cb
		_restore_cb = Callable()
		cb.call(owned)
	else:
		connected_and_queried.emit(owned)


func _on_purchase_updated(r: Dictionary) -> void:
	var ok := int(r.get("response_code", -1)) == BillingClient.BillingResponseCode.OK
	if ok:
		for p in r.get("purchases", []):
			_handle_purchase(p)
	else:
		# Cancelled / failed: release any waiting UI.
		for id in _pending_cb.keys():
			_pending_cb[id].call(false)
		_pending_cb.clear()


func _handle_purchase(p: Dictionary) -> void:
	if int(p.get("purchase_state", 0)) != BillingClient.PurchaseState.PURCHASED:
		return   # PENDING: grant later when it completes
	for id in p.get("product_ids", []):
		if not _kinds.has(id):
			continue
		if _kinds[id] == "consumable":
			billing.consume_purchase(p.purchase_token)
		elif not bool(p.get("is_acknowledged", false)):
			billing.acknowledge_purchase(p.purchase_token)
		_on_grant.call(id)
		owned_changed.emit(id)
		if _pending_cb.has(id):
			_pending_cb[id].call(true)
			_pending_cb.erase(id)


# --- provider interface used by Monetization --------------------------------

func is_store_ready() -> bool:
	return billing != null and billing.is_ready() and _ready_details


func purchase(product_id: String, cb: Callable) -> void:
	var res := billing.purchase(product_id)
	if int(res.get("response_code", -1)) != BillingClient.BillingResponseCode.OK:
		cb.call(false)
		return
	_pending_cb[product_id] = cb


func restore(cb: Callable) -> void:
	_restore_cb = cb
	billing.query_purchases(BillingClient.ProductType.INAPP)


func price(product_id: String) -> String:
	return prices.get(product_id, "")
