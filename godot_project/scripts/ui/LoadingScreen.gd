extends Control
## 2. Loading Screen: loads local settings, checks Firebase runtime config, and routes to Login or Home.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(360, 0)
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "Initializing SkySprint 3D..."
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	vbox.add_child(lbl)

	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 30.0
	vbox.add_child(bar)

	var detail := Label.new()
	detail.text = "Loading audio, tracks, and runtime configuration..."
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.modulate = Color("#94A3B8")
	vbox.add_child(detail)

	await get_tree().process_frame
	bar.value = 65.0
	AudioManager.apply_settings()

	if FirebaseClient.is_backend_configured():
		detail.text = "Checking remote live configuration..."
		await LiveOpsClient.refresh_live_content()
		MonetizationClient.show_app_open_if_eligible()

	bar.value = 100.0
	await get_tree().create_timer(0.35).timeout
	if not is_inside_tree():
		return
	if FirebaseClient.is_authenticated:
		SceneRouter.navigate("home", {}, false)
	else:
		SceneRouter.navigate("login", {}, false)
