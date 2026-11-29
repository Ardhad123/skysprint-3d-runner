extends Control
## 13. Missions Screen: daily, weekly, and event missions with server-validated claims.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Daily & Weekly Missions", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	if LiveOpsClient.missions.is_empty():
		UITheme.make_state_banner(content, "No remote missions loaded. Connect online to sync daily & weekly missions.", "warn")
		return

	for m in LiveOpsClient.missions:
		var mid := str(m.get("missionId", ""))
		var prog := int(m.get("progress", 0))
		var target := int(m.get("target", 1))
		var claimed := bool(m.get("claimed", false))
		var body := "[%s] %s\nProgress: %d / %d\nReward: %d %s" % [
			str(m.get("cadence", "daily")).to_upper(),
			str(m.get("description", "")),
			prog, target,
			int(m.get("rewardAmount", 0)),
			str(m.get("rewardCurrency", "coins"))
		]
		var card := UITheme.make_card(content, str(m.get("title", mid)), body)
		var btn := UITheme.make_primary_button("CLAIMED" if claimed else "Claim Reward", func():
			var r := await LiveOpsClient.claim_mission_reward(mid)
			SceneRouter.notify("Mission reward granted!" if r.get("ok", false) else str(r.get("message", "Not ready")), "ok" if r.get("ok", false) else "error")
		)
		btn.disabled = claimed or prog < target
		card.add_child(btn)
