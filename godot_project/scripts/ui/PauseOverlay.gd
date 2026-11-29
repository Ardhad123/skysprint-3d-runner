extends Control
## 18. Pause Overlay: Resume, Restart Level, Settings, or Quit to Home.

var _params: Dictionary = {}

func setup(params: Dictionary) -> void:
	_params = params

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.07, 0.14, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := UITheme.make_card(center, "GAME PAUSED", "Level %d" % int(_params.get("level", 1)))
	card.custom_minimum_size = Vector2(340, 0)

	card.add_child(UITheme.make_primary_button("Resume", func():
		get_tree().paused = false
		SceneRouter.current_page = "gameplay"
		queue_free()
	))
	card.add_child(UITheme.make_primary_button("Restart Level", func():
		get_tree().paused = false
		SceneRouter.navigate("gameplay", _params, false)
	))
	card.add_child(UITheme.make_primary_button("Exit to Home", func():
		get_tree().paused = false
		SceneRouter.navigate("home", {}, false)
	))
