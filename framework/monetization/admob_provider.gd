class_name AdmobProvider
extends Node
## Real ads via the official Godot AdMob plugin (addons/AdmobPlugin).
##
## Flow: UMP consent info update -> (consent form if required) -> SDK init ->
## preload one rewarded + one interstitial. Ads are only ever *shown* through
## Monetization, which refuses during active gameplay and applies the caps.
## Content is rated G and tagged as not personalised until consent allows it.

signal consent_changed(status: String)

var admob: Admob
var consent_status := "unknown"      # unknown | required | obtained | not_required | error
var initialized := false
var _rewarded_cb := Callable()
var _rewarded_granted := false
var _interstitial_cb := Callable()
var _ids: Dictionary
var _retry := {"rewarded": 0.0, "interstitial": 0.0}


static func available() -> bool:
	return Engine.has_singleton("AdmobPlugin")


func setup(game_id: String) -> void:
	_ids = AdsConfig.ids_for(game_id)
	admob = Admob.new()
	admob.is_real = not bool(_ids.test)
	admob.max_ad_content_rating = AdmobConfig.ContentRating.G
	admob.auto_configure_on_initialize = true
	if _ids.test:
		admob.android_debug_rewarded_id = _ids.rewarded
		admob.android_debug_interstitial_id = _ids.interstitial
	else:
		admob.android_real_rewarded_id = _ids.rewarded
		admob.android_real_interstitial_id = _ids.interstitial
	# Debug builds can pretend to be in the EEA to exercise the consent form
	# (Settings → Privacy → "Simulate EEA consent").
	if _ids.test and OS.is_debug_build() and bool(SaveManager.section("monetization").get("debug_eea", false)):
		admob.debug_geography = ConsentRequestParameters.DebugGeography.EEA
	add_child(admob)
	admob.consent_info_updated.connect(_on_consent_info_updated)
	admob.consent_info_update_failed.connect(func(_e): _consent_done("error"))
	admob.consent_form_loaded.connect(func(): admob.show_consent_form())
	admob.consent_form_dismissed.connect(func(_e): _consent_done(_status_string()))
	admob.consent_form_failed_to_load.connect(func(_e): _consent_done(_status_string()))
	admob.initialization_completed.connect(func(_s):
		initialized = true
		_load_all())
	admob.rewarded_ad_user_earned_reward.connect(func(_a, _r): _rewarded_granted = true)
	admob.rewarded_ad_dismissed_full_screen_content.connect(func(_a): _finish_rewarded())
	admob.rewarded_ad_failed_to_show_full_screen_content.connect(func(_a, _e):
		_rewarded_granted = false
		_finish_rewarded())
	admob.rewarded_ad_failed_to_load.connect(func(_a, _e): _retry.rewarded = 30.0)
	admob.interstitial_ad_dismissed_full_screen_content.connect(func(_a): _finish_interstitial())
	admob.interstitial_ad_failed_to_show_full_screen_content.connect(func(_a, _e): _finish_interstitial())
	admob.interstitial_ad_failed_to_load.connect(func(_a, _e): _retry.interstitial = 60.0)
	admob.update_consent_info()


func _process(delta: float) -> void:
	for k in _retry:
		if _retry[k] > 0.0:
			_retry[k] -= delta
			if _retry[k] <= 0.0 and initialized:
				if k == "rewarded":
					admob.load_rewarded_ad()
				else:
					admob.load_interstitial_ad()


func _status_string() -> String:
	var c := admob.get_consent_status()
	if c == null:
		return "unknown"
	match UserConsent.status_to_string(c.status):
		"OBTAINED":
			return "obtained"
		"NOT_REQUIRED":
			return "not_required"
		"REQUIRED":
			return "required"
	return "unknown"


func _on_consent_info_updated() -> void:
	var s := _status_string()
	if s == "required" and admob.is_consent_form_available():
		admob.load_consent_form()     # shown as soon as it loads
	else:
		_consent_done(s)


func _consent_done(s: String) -> void:
	consent_status = s
	consent_changed.emit(s)
	# Only request ads when consent is obtained / not required (UMP guidance).
	# "error" still initialises: UMP then serves limited, non-personalised ads.
	if not initialized and s in ["obtained", "not_required", "error"]:
		admob.initialize()


func _load_all() -> void:
	if not admob.is_rewarded_ad_loaded():
		admob.load_rewarded_ad()
	if not admob.is_interstitial_ad_loaded():
		admob.load_interstitial_ad()


## Re-open the consent form (Settings → Privacy choices).
func show_privacy_options() -> void:
	if admob == null:
		return
	admob.update_consent_info()
	if admob.is_consent_form_available():
		admob.load_consent_form()


# --- provider interface used by Monetization --------------------------------

func is_rewarded_ready() -> bool:
	return initialized and admob.is_rewarded_ad_loaded()


func is_interstitial_ready() -> bool:
	return initialized and admob.is_interstitial_ad_loaded()


func show_rewarded(cb: Callable) -> void:
	_rewarded_cb = cb
	_rewarded_granted = false
	admob.show_rewarded_ad()


func show_interstitial(cb: Callable) -> void:
	_interstitial_cb = cb
	admob.show_interstitial_ad()


func _finish_rewarded() -> void:
	var cb := _rewarded_cb
	_rewarded_cb = Callable()
	admob.load_rewarded_ad()
	if cb.is_valid():
		cb.call(_rewarded_granted)


func _finish_interstitial() -> void:
	var cb := _interstitial_cb
	_interstitial_cb = Callable()
	admob.load_interstitial_ad()
	if cb.is_valid():
		cb.call()
