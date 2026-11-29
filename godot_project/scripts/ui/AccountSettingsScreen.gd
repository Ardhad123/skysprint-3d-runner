extends Control
## 21. Account Settings Screen: Google link, UID, device management, cloud sync, data export, account deletion.

var _status_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Account Settings", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var info := UITheme.make_card(
		content,
		"Account Identity",
		"UID: %s\nEmail: %s\nAuth State: %s" % [
			FirebaseClient.uid if FirebaseClient.uid != "" else "Not signed in",
			FirebaseClient.email if FirebaseClient.email != "" else "N/A",
			"Signed In" if FirebaseClient.is_authenticated else "Offline / Guest"
		]
	)
	_status_lbl = UITheme.make_state_banner(info, "Cloud recovery is automatic when signed into Google.", "info")

	content.add_child(UITheme.make_primary_button("Sync Pending Offline Runs Now", func():
		await FirebaseClient.sync_pending_offline_runs()
		await FirebaseClient.refresh_profile()
		SceneRouter.notify("Sync attempt complete.", "info")
	))
	content.add_child(UITheme.make_primary_button("Export My Account Data (JSON)", _on_export_data))
	content.add_child(UITheme.make_primary_button("Sign Out", func():
		FirebaseClient.sign_out()
		SceneRouter.navigate("login", {}, false)
	))

	var danger := UITheme.make_card(content, "Danger Zone — Account Deletion", "Permanently deletes your server profile, wallet, friends, and leaderboard entries.")
	var del_btn := UITheme.make_primary_button("Delete My Account Permanently", _on_delete_account)
	del_btn.modulate = Color("#FF8A80")
	danger.add_child(del_btn)

func _on_export_data() -> void:
	var res := await FirebaseClient.call_function("exportPlayerData", {})
	if res.get("ok", false):
		var path := "user://skysprint_data_export.json"
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(res.get("data", {}), "\t"))
		_status_lbl.text = "Export saved to " + path
		_status_lbl.modulate = Color("#80CBC4")
	else:
		_status_lbl.text = str(res.get("message", "Sign in online to export account data."))
		_status_lbl.modulate = Color("#FF8A80")

func _on_delete_account() -> void:
	var res := await FirebaseClient.call_function("deletePlayerAccount", {"confirm": true})
	if res.get("ok", false):
		FirebaseClient.sign_out()
		SceneRouter.notify("Account deleted.", "ok")
		SceneRouter.navigate("login", {}, false)
	else:
		_status_lbl.text = str(res.get("message", "Online sign-in required for account deletion."))
		_status_lbl.modulate = Color("#FF8A80")
