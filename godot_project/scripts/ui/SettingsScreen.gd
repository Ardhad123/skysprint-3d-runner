extends Control
## 10. Settings Screen: Audio, Gameplay, Graphics, Language, Account & Legal navigation.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Settings", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var s := SaveManager.settings

	# Audio
	var audio_card := UITheme.make_card(content, "Audio", "")
	_add_slider(audio_card, "Master Volume", float(s.get("master_volume", 0.85)), func(v): SaveManager.set_setting("master_volume", v))
	_add_slider(audio_card, "Music Volume", float(s.get("music_volume", 0.65)), func(v): SaveManager.set_setting("music_volume", v))
	_add_slider(audio_card, "SFX Volume", float(s.get("sfx_volume", 0.90)), func(v): SaveManager.set_setting("sfx_volume", v))
	_add_toggle(audio_card, "Music Enabled", bool(s.get("music_enabled", true)), func(v): SaveManager.set_setting("music_enabled", v))
	_add_toggle(audio_card, "Sound Effects Enabled", bool(s.get("sfx_enabled", true)), func(v): SaveManager.set_setting("sfx_enabled", v))

	# Gameplay
	var gp_card := UITheme.make_card(content, "Gameplay", "")
	_add_slider(gp_card, "Swipe Sensitivity", float(s.get("swipe_sensitivity", 1.0)), func(v): SaveManager.set_setting("swipe_sensitivity", clampf(v * 2.0, 0.5, 2.0)))
	_add_toggle(gp_card, "Vibration / Haptics", bool(s.get("vibration_enabled", true)), func(v): SaveManager.set_setting("vibration_enabled", v))
	gp_card.add_child(UITheme.make_primary_button("Replay Tutorial (Level 1)", func():
		SaveManager.set_setting("tutorial_completed", false)
		SceneRouter.navigate("gameplay", {"level": 1, "mode": GameConfig.GameMode.LEVEL})
	))

	# Graphics
	var gfx_card := UITheme.make_card(content, "Graphics & Performance", "")
	_add_toggle(gfx_card, "30 FPS Battery / Performance Mode", bool(s.get("performance_mode", false)), func(v):
		SaveManager.set_setting("performance_mode", v)
		Engine.max_fps = 30 if v else 60
	)
	_add_toggle(gfx_card, "Dynamic Shadows", bool(s.get("shadows_enabled", true)), func(v): SaveManager.set_setting("shadows_enabled", v))
	_add_toggle(gfx_card, "Visual Effects", bool(s.get("effects_enabled", true)), func(v): SaveManager.set_setting("effects_enabled", v))

	# Account & Other
	var other_card := UITheme.make_card(content, "Account, Privacy & Info", "App Version: %s" % GameConfig.APP_VERSION)
	other_card.add_child(UITheme.make_primary_button("Account Settings & Recovery", func(): SceneRouter.navigate("account_settings")))
	other_card.add_child(UITheme.make_primary_button("Privacy, Terms & Support", func(): SceneRouter.navigate("privacy_support")))

func _add_slider(parent: Control, label_text: String, initial: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(160, 0)
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = clampf(initial, 0.0, 1.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(cb)
	row.add_child(slider)

func _add_toggle(parent: Control, label_text: String, initial: bool, cb: Callable) -> void:
	var chk := CheckButton.new()
	chk.text = label_text
	chk.button_pressed = initial
	chk.toggled.connect(cb)
	parent.add_child(chk)
