extends Control
## 12. Events Screen: displays remotely published live events, missions, expiry timers, and participation.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Live Events", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	content.add_child(UITheme.make_primary_button("Refresh Remote Events", func():
		await LiveOpsClient.refresh_live_content()
		SceneRouter.navigate("events", {}, false)
	))

	if not FirebaseClient.is_authenticated:
		UITheme.make_state_banner(content, "Offline: Connect online to sync live events, participate, and claim Event Tokens.", "warn")

	if LiveOpsClient.active_events.is_empty():
		UITheme.make_state_banner(content, "No published live events currently active.", "info")
		return

	for ev in LiveOpsClient.active_events:
		var ev_id := str(ev.get("eventId", ""))
		var desc := "%s\nType: %s  |  State: %s\nEnds: %s" % [
			str(ev.get("description", "")),
			str(ev.get("type", "Seasonal")),
			str(ev.get("publicationState", "published")),
			str(ev.get("endTimestamp", ""))
		]
		var card := UITheme.make_card(content, str(ev.get("name", ev_id)), desc)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		row.add_child(UITheme.make_primary_button("Play Event", func():
			await LiveOpsClient.join_event(ev_id)
			SceneRouter.navigate("gameplay", {"level": 15, "mode": GameConfig.GameMode.EVENT_CHALLENGE, "eventId": ev_id})
		))
		row.add_child(UITheme.make_primary_button("Claim Milestone", func():
			var r := await LiveOpsClient.claim_event_reward(ev_id, "milestone_1")
			SceneRouter.notify("Reward claimed!" if r.get("ok", false) else str(r.get("message", "Not eligible")), "ok" if r.get("ok", false) else "error")
		))
