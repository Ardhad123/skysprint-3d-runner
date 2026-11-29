extends Control
## 1. Splash Screen: branding intro & transition to Loading Screen.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "SKYSPRINT 3D"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Android-First Stylized Endless Runner"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color("#38BDF8")
	vbox.add_child(sub)

	await get_tree().create_timer(1.1).timeout
	if is_inside_tree():
		SceneRouter.navigate("loading", {}, false)
