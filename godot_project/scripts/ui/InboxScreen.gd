extends Control
## 16. Inbox Screen: server announcements, friend notifications, and system messages.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Inbox & Announcements", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	content.add_child(UITheme.make_primary_button("Refresh Inbox", func():
		await LiveOpsClient.refresh_live_content()
		SceneRouter.navigate("inbox", {}, false)
	))

	if LiveOpsClient.announcements.is_empty():
		UITheme.make_state_banner(content, "Your inbox is empty.", "info")
		return

	for a in LiveOpsClient.announcements:
		UITheme.make_card(
			content,
			str(a.get("title", "Announcement")),
			"%s\nPublished: %s" % [str(a.get("body", "")), str(a.get("createdAt", ""))]
		)
