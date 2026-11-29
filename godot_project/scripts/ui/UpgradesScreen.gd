extends Control
## 7. Upgrades Screen: 4 coin-based upgrades with tier progression and server validation.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Upgrades", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	UITheme.make_card(content, "Coins Balance", "%d Coins (Competitive modes normalize upgrades for fairness)" % int(EconomyClient.wallet.get("coins", 0)))

	for u_id in GameConfig.upgrade_definitions.keys():
		var def: Dictionary = GameConfig.upgrade_definitions[u_id]
		var tier := EconomyClient.get_upgrade_tier(u_id)
		var max_tier := int(def["max_tier"])
		var prices: Array = def["prices"]
		var next_price := int(prices[tier]) if tier < prices.size() else 0
		var body := "%s\nTier: %d / %d" % [str(def["description"]), tier, max_tier]
		var card := UITheme.make_card(content, str(def["name"]), body)
		var btn_text := "MAXED" if tier >= max_tier else "Upgrade (%d Coins)" % next_price
		var btn := UITheme.make_primary_button(btn_text, func(): _on_upgrade(u_id))
		btn.disabled = tier >= max_tier
		card.add_child(btn)

func _on_upgrade(u_id: String) -> void:
	var res := await EconomyClient.purchase_upgrade(u_id)
	if res.get("ok", false):
		SceneRouter.notify("Upgrade successful!", "ok")
		SceneRouter.navigate("upgrades", {}, false)
	else:
		SceneRouter.notify(str(res.get("message", res.get("error", "Upgrade failed"))), "error")
