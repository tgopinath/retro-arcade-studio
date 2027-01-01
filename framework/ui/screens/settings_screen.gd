extends Screen
## Studio-wide settings: audio, feel, accessibility, controls, purchases, data.


func _build() -> void:
	add_header("Settings", true, false)
	_render()
	Settings.changed.connect(_on_setting)


func _on_setting(key: String, _v) -> void:
	# Text size changes need fresh label overrides.
	if key == "text_scale":
		_render.call_deferred()


func _render() -> void:
	for c in body.get_children():
		c.queue_free()

	var lang := UIKit.button(Lang.label_of(Lang.chosen()), "Button", "info", func(): Router.goto("res://framework/ui/screens/language_screen.gd"), Tokens.BUTTON_H_SM)
	lang.name = "LanguageButton"
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # language names stay in their own script
	body.add_child(_section("Language", [lang]))
	body.add_child(_section("Sound", [
		UIKit.toggle_row("Music", "music_on", "music"),
		UIKit.volume_row("Volume", "music_volume"),
		UIKit.toggle_row("Sound effects", "sfx_on", "sound"),
		UIKit.volume_row("Volume", "sfx_volume"),
	]))
	body.add_child(_section("Feel", [
		UIKit.toggle_row("Vibration", "vibration", "vibrate", "Haptic taps on supported phones"),
	]))
	body.add_child(_section("Accessibility", [
		UIKit.toggle_row("Reduced motion", "reduced_motion", "bolt", "No screen shake, fewer particles"),
		UIKit.toggle_row("High contrast", "high_contrast", "info", "Stronger panels and text"),
		UIKit.toggle_row("Colour-blind palette", "colorblind", "palette", "Okabe–Ito colours in games"),
		UIKit.choice_row("Text size", "text_scale", [1.0, 1.15, 1.3], ["Normal", "Large", "Larger"], "list"),
		UIKit.choice_row("Game speed", "game_speed", [1.0, 0.85, 0.7], ["100%", "85%", "70%"], "heart"),
	]))
	body.add_child(_section("Controls", [
		UIKit.toggle_row("On-screen controls", "onscreen_controls", "grid", "Show buttons where a game supports them"),
		UIKit.toggle_row("Left-handed layout", "left_handed", "left", "Mirror on-screen controls"),
		UIKit.toggle_row("Tilt steering", "tilt_controls", "vibrate", "Use the accelerometer where supported"),
	]))

	if Monetization.store_available():
		var rows: Array = []
		if Monetization.ads_removed:
			rows.append(UIKit.label("Ads removed — thank you!", "Muted"))
		else:
			var b := UIKit.button("Remove ads  ·  " + Monetization.price("remove_ads"), "AccentButton", "cart", func():
				Monetization.purchase("remove_ads", func(ok: bool):
					if ok:
						UI.toast("Ads removed", "check", Tokens.SUCCESS)
					_render()))
			b.name = "RemoveAds"
			rows.append(b)
		var r := UIKit.button("Restore purchases", "GhostButton", "restart", func():
			Monetization.restore_purchases(func(ids: Array):
				UI.toast("Restored %d purchase(s)" % ids.size(), "check")
				_render()), Tokens.BUTTON_H_SM)
		r.name = "RestorePurchases"
		rows.append(r)
		body.add_child(_section("Purchases", rows))

	var priv: Array = []
	priv.append(UIKit.label("Ads are rated for general audiences. Ad partners may use a device identifier only as allowed by your consent choices.", "Muted", HORIZONTAL_ALIGNMENT_LEFT, true))
	if Monetization.privacy_options_available():
		var pc := UIKit.button("Privacy choices", "Button", "info", func(): Monetization.show_privacy_options(), Tokens.BUTTON_H_SM)
		pc.name = "PrivacyChoices"
		priv.append(pc)
	var pp := UIKit.button("Privacy policy", "GhostButton", "help", func(): OS.shell_open(Monetization.PRIVACY_POLICY_URL), Tokens.BUTTON_H_SM)
	pp.name = "PrivacyPolicy"
	priv.append(pp)
	if OS.is_debug_build() and Monetization.privacy_options_available():
		priv.append(UIKit.label("Consent status: " + Monetization.consent_status(), "Small"))
		var rc := UIKit.button("Reset consent (debug)", "GhostButton", "restart", func():
			Monetization.reset_consent()
			UI.toast("Consent reset — restart the app", "restart"), Tokens.BUTTON_H_SM)
		rc.name = "ResetConsent"
		priv.append(rc)
		var m := SaveManager.section("monetization")
		var eea := UIKit.button("Simulate EEA consent: " + ("on" if m.get("debug_eea", false) else "off"), "GhostButton", "info", func():
			m["debug_eea"] = not bool(m.get("debug_eea", false))
			SaveManager.mark_dirty()
			SaveManager.flush()
			Monetization.reset_consent()
			UI.toast("Restart the app to see the consent form", "restart")
			_render(), Tokens.BUTTON_H_SM)
		eea.name = "SimulateEEA"
		priv.append(eea)
	body.add_child(_section("Privacy", priv))

	var reset_tut := UIKit.button("Show tutorials again", "Button", "help", func():
		SaveManager.section("tutorials").clear()
		SaveManager.mark_dirty()
		UI.toast("Tutorials will show on your next game", "help"), Tokens.BUTTON_H_SM)
	reset_tut.name = "ResetTutorials"
	var defaults := UIKit.button("Restore default settings", "Button", "gear", func():
		Settings.reset_to_defaults()
		_render(), Tokens.BUTTON_H_SM)
	defaults.name = "DefaultSettings"
	var wipe := UIKit.button("Reset all progress", "DangerButton", "close", func():
		UI.confirm("Reset everything?", "Scores, coins, skins and achievements will be erased. This cannot be undone.", "Erase", func():
			SaveManager.reset_all()
			UI.toast("Progress reset", "restart")
			Router.reset_to(Router.MAIN_MENU)), Tokens.BUTTON_H_SM)
	wipe.name = "ResetProgress"
	body.add_child(_section("Data", [reset_tut, defaults, wipe]))

	var about := UIKit.label("Retro Arcade Studio v%s · Godot %s\nAll games, art, music and sounds are original." % [
		ProjectSettings.get_setting("application/config/version"), Engine.get_version_info().string], "Muted", HORIZONTAL_ALIGNMENT_CENTER, true)
	body.add_child(about)
	body.add_child(UIKit.spacer(12))


func _section(title: String, rows: Array) -> Control:
	var v := UIKit.vbox(8)
	v.add_child(section_title(title))
	var card := UIKit.card()
	var inner := UIKit.vbox(10)
	for r in rows:
		inner.add_child(r)
	card.add_child(inner)
	v.add_child(card)
	return v
