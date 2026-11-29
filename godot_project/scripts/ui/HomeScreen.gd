extends Control
## 4. Home Screen: player avatar/XP, currencies, Play modes, Featured Event, Daily Reward, Missions & shortcuts.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("SkySprint 3D", false)
	add_child(ui["root"])
	var header: HBoxContainer = ui["header"]
	var content: VBoxContainer = ui["content"]

	var inbox_btn := Button.new()
	inbox_btn.text = "Inbox"
	inbox_btn.pressed.connect(func(): SceneRouter.navigate("inbox"))
	header.add_child(inbox_btn)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.pressed.connect(func(): SceneRouter.navigate("settings"))
	header.add_child(settings_btn)

	if bool(GameConfig.remote_config.get("maintenanceMode", false)):
		UITheme.make_state_banner(content, "Maintenance Active: " + str(GameConfig.remote_config.get("maintenanceMessage", "Server maintenance in progress.")), "warn")

	# Player Summary + Currencies
	var p: Dictionary = FirebaseClient.player_profile
	var uname := str(p.get("username", "OfflineRunner"))
	var plvl := int(p.get("playerLevel", 1))
	var pxp := int(p.get("xp", 0))
	var req_xp := GameConfig.xp_required_for_level(plvl)
	var cur_level := int(SaveManager.local_progress.get("current_level", 1))

	var prof_card := UITheme.make_card(
		content,
		"%s  |  Lv.%d  (%d / %d XP)" % [uname, plvl, pxp, req_xp],
		"Coins: %d   |   Gems: %d   |   Event Tokens: %d" % [
			int(EconomyClient.wallet.get("coins", 0)),
			int(EconomyClient.wallet.get("gems", 0)),
			int(EconomyClient.wallet.get("eventTokens", 0))
		]
	)
	var xp_bar := ProgressBar.new()
	xp_bar.max_value = float(maxi(1, req_xp))
	xp_bar.value = float(pxp)
	prof_card.add_child(xp_bar)

	if not FirebaseClient.is_authenticated:
		UITheme.make_state_banner(prof_card, "Offline Mode: Local practice runs are queued and require online sign-in to finalize rewards.", "warn")

	# Play Card
	var band := GameConfig.get_difficulty_band(cur_level)
	var play_card := UITheme.make_card(
		content,
		"Level %d — %s Band" % [cur_level, band["name"]],
		"3-Lane Endless Runner • Swipe Left/Right/Up/Down"
	)
	play_card.add_child(UITheme.make_primary_button("PLAY LEVEL %d" % cur_level, func():
		SceneRouter.navigate("gameplay", {"level": cur_level, "mode": GameConfig.GameMode.LEVEL})
	))

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	play_card.add_child(mode_row)
	var endless_btn := UITheme.make_primary_button("Endless Practice", func():
		SceneRouter.navigate("gameplay", {"level": cur_level, "mode": GameConfig.GameMode.ENDLESS_PRACTICE})
	)
	var daily_btn := UITheme.make_primary_button("Daily Challenge", func():
		SceneRouter.navigate("gameplay", {"level": maxi(10, cur_level), "mode": GameConfig.GameMode.DAILY_CHALLENGE})
	)
	mode_row.add_child(endless_btn)
	mode_row.add_child(daily_btn)

	# Daily Rewards & Missions
	var daily_card := UITheme.make_card(content, "Daily Rewards & Missions", "Claim daily online bonus and track active missions.")
	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 8)
	daily_card.add_child(d_row)
	d_row.add_child(UITheme.make_primary_button("Claim Daily Reward", _on_claim_daily))
	d_row.add_child(UITheme.make_primary_button("Missions", func(): SceneRouter.navigate("missions")))

	# Featured Event
	var ev_title := "Featured Live Event"
	var ev_desc := "No active live event right now. Check Events tab when online."
	if not LiveOpsClient.active_events.is_empty():
		var ev: Dictionary = LiveOpsClient.active_events[0]
		ev_title = str(ev.get("name", ev_title))
		ev_desc = str(ev.get("description", ev_desc))
	var ev_card := UITheme.make_card(content, ev_title, ev_desc)
	ev_card.add_child(UITheme.make_primary_button("Open Events", func(): SceneRouter.navigate("events")))

	# Quick Navigation Grid
	var nav_card := UITheme.make_card(content, "Loadout & Social", "Customize your runner, upgrades, and connect with friends.")
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	r1.add_child(UITheme.make_primary_button("Upgrades", func(): SceneRouter.navigate("upgrades")))
	r1.add_child(UITheme.make_primary_button("Skins", func(): SceneRouter.navigate("skins")))
	r1.add_child(UITheme.make_primary_button("Utilities", func(): SceneRouter.navigate("utilities")))
	nav_card.add_child(r1)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	r2.add_child(UITheme.make_primary_button("Achievements", func(): SceneRouter.navigate("achievements")))
	r2.add_child(UITheme.make_primary_button("Friends", func(): SceneRouter.navigate("friends")))
	nav_card.add_child(r2)

func _on_claim_daily() -> void:
	var res := await LiveOpsClient.claim_daily_reward()
	if res.get("ok", false):
		SceneRouter.notify("Daily reward claimed!", "ok")
		SceneRouter.navigate("home", {}, false)
	else:
		SceneRouter.notify(str(res.get("message", res.get("error", "Online connection required"))), "error")
