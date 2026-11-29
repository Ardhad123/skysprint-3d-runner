class_name UITheme
extends RefCounted
## Shared stylized mobile UI builders with accessible contrast and consistent portrait spacing.

static func make_scroll_page(title_text: String, show_back: bool = true) -> Dictionary:
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 16)
	root.add_theme_constant_override("margin_right", 16)
	root.add_theme_constant_override("margin_top", 16)
	root.add_theme_constant_override("margin_bottom", 88)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	root.add_child(outer)

	var header := HBoxContainer.new()
	outer.add_child(header)

	if show_back:
		var back_btn := Button.new()
		back_btn.text = "< Back"
		back_btn.custom_minimum_size = Vector2(78, 40)
		back_btn.pressed.connect(func(): SceneRouter.go_back())
		header.add_child(back_btn)

	var title := Label.new()
	title.text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if show_back else HORIZONTAL_ALIGNMENT_LEFT
	header.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	return {"root": root, "header": header, "content": content, "title": title}

static func make_card(parent: Control, heading: String = "", body: String = "") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1B2845")
	sb.border_color = Color("#2F4878")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)

	if heading != "":
		var h := Label.new()
		h.text = heading
		h.add_theme_font_size_override("font_size", 17)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(h)
	if body != "":
		var b := Label.new()
		b.text = body
		b.modulate = Color("#CBD5E1")
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(b)
	return box

static func make_primary_button(text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 46)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(callback)
	return btn

static func make_state_banner(parent: Control, text: String, kind: String = "info") -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	match kind:
		"error": lbl.modulate = Color("#FF8A80")
		"warn": lbl.modulate = Color("#FFD180")
		"ok": lbl.modulate = Color("#80CBC4")
		_: lbl.modulate = Color("#90CAF9")
	parent.add_child(lbl)
	return lbl
