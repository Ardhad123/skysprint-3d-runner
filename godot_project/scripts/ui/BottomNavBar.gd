class_name BottomNavBar
extends PanelContainer
## Persistent bottom navigation bar: Home, Shop, Global Rankings, Events, Profile.

var _buttons: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	custom_minimum_size = Vector2(0, 70)
	offset_top = -70

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0F172A")
	sb.border_color = Color("#1E293B")
	sb.border_width_top = 2
	add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	add_child(hbox)

	var tabs := [
		["home", "Home"],
		["shop", "Shop"],
		["leaderboards", "Rankings"],
		["events", "Events"],
		["profile", "Profile"]
	]
	for t in tabs:
		var page_id: String = t[0]
		var label_text: String = t[1]
		var btn := Button.new()
		btn.text = label_text
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 54)
		btn.pressed.connect(func(): SceneRouter.navigate(page_id))
		hbox.add_child(btn)
		_buttons[page_id] = btn

	SceneRouter.page_changed.connect(_on_page_changed)

func _on_page_changed(page_id: String, _params: Dictionary) -> void:
	visible = page_id in ["home", "shop", "leaderboards", "events", "profile", "upgrades", "skins", "utilities", "missions", "achievements", "friends", "inbox", "settings", "account_settings", "privacy_support"]
	for k in _buttons.keys():
		var b: Button = _buttons[k]
		b.modulate = Color("#38BDF8") if k == page_id else Color("#E2E8F0")
