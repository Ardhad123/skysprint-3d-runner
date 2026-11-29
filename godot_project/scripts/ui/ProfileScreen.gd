extends Control
## 5. Profile Screen: UID, username editing, avatar selection, stats, season progress, showcase, account links.

var _username_edit: LineEdit
var _status_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Player Profile", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var p: Dictionary = FirebaseClient.player_profile
	var card := UITheme.make_card(
		content,
		"%s (Lv.%d)" % [str(p.get("username", "OfflineRunner")), int(p.get("playerLevel", 1))],
		"UID: %s\nXP: %d  |  Completed Levels: %d\nBest Score: %d\nEquipped Skin: %s" % [
			str(p.get("uid", "offline_local")),
			int(p.get("xp", 0)),
			int(p.get("completedLevels", 0)),
			int(p.get("highestScore", SaveManager.local_progress.get("highest_local_score", 0))),
			str(EconomyClient.inventory.get("equippedSkin", "sky_runner"))
		]
	)
	_status_lbl = UITheme.make_state_banner(card, "Cloud Sync: %s" % ("Active" if FirebaseClient.is_authenticated else "Offline Practice"), "info")

	var edit_card := UITheme.make_card(content, "Edit Username & Avatar", "Usernames are uniquely validated on the server.")
	_username_edit = LineEdit.new()
	_username_edit.placeholder_text = "New unique username (3-18 chars)"
	_username_edit.text = str(p.get("username", ""))
	edit_card.add_child(_username_edit)
	edit_card.add_child(UITheme.make_primary_button("Save Username", _on_save_username))

	var av_row := HBoxContainer.new()
	av_row.add_theme_constant_override("separation", 6)
	edit_card.add_child(av_row)
	for av in ["sky_runner", "solar_flare", "neon_cyber"]:
		av_row.add_child(UITheme.make_primary_button("Avatar: " + av, func(): _on_select_avatar(av)))

	var stats: Dictionary = p.get("stats", {})
	UITheme.make_card(
		content,
		"Gameplay Statistics & Showcase",
		"Total Runs: %d\nTotal Distance: %d m\nTotal Coins Collected: %d\nShowcase Slots: %s" % [
			int(stats.get("totalRuns", 0)),
			int(stats.get("totalDistance", 0)),
			int(stats.get("totalCoinsCollected", 0)),
			str(p.get("showcaseSlots", ["sky_runner"]))
		]
	)

	var actions := UITheme.make_card(content, "Profile & Account Links", "")
	actions.add_child(UITheme.make_primary_button("Achievements", func(): SceneRouter.navigate("achievements")))
	actions.add_child(UITheme.make_primary_button("Friends", func(): SceneRouter.navigate("friends")))
	actions.add_child(UITheme.make_primary_button("Account Settings & Recovery", func(): SceneRouter.navigate("account_settings")))
	actions.add_child(UITheme.make_primary_button("Privacy & Support", func(): SceneRouter.navigate("privacy_support")))

func _on_save_username() -> void:
	var uname := _username_edit.text.strip_edges()
	var res := await FirebaseClient.call_function("changeUsername", {"username": uname})
	if res.get("ok", false):
		await FirebaseClient.refresh_profile()
		SceneRouter.notify("Username updated!", "ok")
		SceneRouter.navigate("profile", {}, false)
	else:
		_status_lbl.text = str(res.get("message", res.get("error", "Update failed")))
		_status_lbl.modulate = Color("#FF8A80")

func _on_select_avatar(av: String) -> void:
	var res := await FirebaseClient.call_function("updateProfileFields", {"avatar": av})
	if res.get("ok", false):
		await FirebaseClient.refresh_profile()
		SceneRouter.notify("Avatar updated: " + av, "ok")
	else:
		SceneRouter.notify(str(res.get("message", "Sign in required")), "error")
