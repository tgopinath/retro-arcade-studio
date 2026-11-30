class_name AdsConfig
extends RefCounted
## Ad configuration. While USE_TEST_ADS is true every build serves Google's
## public test ads, which is safe to click and required during development.
## Before production: create the apps in AdMob, paste each game's real IDs
## below, set USE_TEST_ADS = false, and set is_real=true plus the real
## app_id in addons/AdmobPlugin/android_export.cfg (or per-game in tools/).

const USE_TEST_ADS := true

# Google's published sample IDs (https://developers.google.com/admob/android/test-ads).
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_REWARDED := "ca-app-pub-3940256099942544/5224354917"
const TEST_INTERSTITIAL := "ca-app-pub-3940256099942544/1033173712"

## Real IDs per game (fill in from the AdMob console; keep empty until then).
const REAL := {
	# "snake_evolution": {"app_id": "ca-app-pub-XXXX~YYYY", "rewarded": "ca-app-pub-XXXX/1", "interstitial": "ca-app-pub-XXXX/2"},
}


static func ids_for(game_id: String) -> Dictionary:
	if USE_TEST_ADS or not REAL.has(game_id):
		return {"app_id": TEST_APP_ID, "rewarded": TEST_REWARDED, "interstitial": TEST_INTERSTITIAL, "test": true}
	var r: Dictionary = REAL[game_id].duplicate()
	r["test"] = false
	return r
