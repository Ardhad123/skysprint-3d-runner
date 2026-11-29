extends Control
## 14. Achievements Screen: progression, collection, performance, social, and event achievements.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Achievements", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	if LiveOpsClient.achievements.is_empty():
		UITheme.make_state_banner(content, "Connect online to sync server-validated achievements.", "warn")
		return

	for a in LiveOpsClient.achievements:
		var aid := str(a.get("achievementId", ""))
		var unlocked := bool(a.get("unlocked", false))
		var claimed := bool(a.get("claimed", false))
		var card := UITheme.make_card(
			content,
			"%s (%s)" % [str(a.get("title", aid)), str(a.get("category", "Progression"))],
			"%s\nReward: %d %s" % [str(a.get("description", "")), int(a.get("rewardAmount", 0)), str(a.get("rewardCurrency", "gems"))]
		)
		var btn := UITheme.make_primary_button("CLAIMED" if claimed else ("Claim" if unlocked else "Locked"), func():
			var r := await FirebaseClient.call_function("claimAchievementReward", {"achievementId": aid, "idempotencyKey": "ach_" + FirebaseClient.uid + "_" + aid})
			SceneRouter.notify("Achievement claimed!" if r.get("ok", false) else str(r.get("message", "Locked")), "ok" if r.get("ok", false) else "error")
		)
		btn.disabled = claimed or not unlocked
		card.add_child(btn)
