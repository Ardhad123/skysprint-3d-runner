extends Control
## 6. Shop Screen: server-controlled catalog across categories + No Ads & IAP boundaries.

var _selected_category := "All"
var _list_box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Shop", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	UITheme.make_card(
		content,
		"Wallet Balances",
		"Coins: %d  |  Gems: %d  |  Event Tokens: %d" % [
			int(EconomyClient.wallet.get("coins", 0)),
			int(EconomyClient.wallet.get("gems", 0)),
			int(EconomyClient.wallet.get("eventTokens", 0))
		]
	)

	var cats_scroll := ScrollContainer.new()
	cats_scroll.custom_minimum_size = Vector2(0, 48)
	cats_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(cats_scroll)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	cats_scroll.add_child(cat_row)
	for cat in ["All", "Featured", "Skins", "Coin Items", "Gem Items", "Utilities", "Event Items", "Bundles", "Special Offers"]:
		var b := Button.new()
		b.text = cat
		b.pressed.connect(func():
			_selected_category = cat
			_render_catalog()
		)
		cat_row.add_child(b)

	var sub_nav := HBoxContainer.new()
	sub_nav.add_theme_constant_override("separation", 8)
	content.add_child(sub_nav)
	sub_nav.add_child(UITheme.make_primary_button("Upgrades", func(): SceneRouter.navigate("upgrades")))
	sub_nav.add_child(UITheme.make_primary_button("Skins", func(): SceneRouter.navigate("skins")))
	sub_nav.add_child(UITheme.make_primary_button("Utilities", func(): SceneRouter.navigate("utilities")))

	var noads_card := UITheme.make_card(
		content,
		"No Ads Entitlement (%s)" % ("ACTIVE" if MonetizationClient.has_no_ads_entitlement() else "Not Owned"),
		"Removes App Open and Interstitial ads permanently across devices. Optional user-initiated Rewarded Ads remain available."
	)
	noads_card.add_child(UITheme.make_primary_button("Buy No Ads (Google Play)", _on_buy_no_ads))
	noads_card.add_child(UITheme.make_primary_button("Restore Purchases", _on_restore))

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	content.add_child(_list_box)
	_render_catalog()

func _render_catalog() -> void:
	for c in _list_box.get_children():
		c.queue_free()

	if EconomyClient.shop_catalog.is_empty():
		UITheme.make_state_banner(_list_box, "Online server catalog not loaded. Connect online to browse live rotating offers.", "warn")
		_list_box.add_child(UITheme.make_primary_button("Refresh Catalog", func():
			await LiveOpsClient.refresh_live_content()
			_render_catalog()
		))
		return

	var shown := 0
	for item in EconomyClient.shop_catalog:
		if _selected_category != "All" and str(item.get("category", "")) != _selected_category:
			continue
		shown += 1
		var expiry := str(item.get("expiresAt", ""))
		var desc := "%s\nPrice: %s %s" % [str(item.get("description", "")), str(item.get("price", 0)), str(item.get("currency", "coins"))]
		if expiry != "":
			desc += "\nExpires: " + expiry
		var card := UITheme.make_card(_list_box, str(item.get("name", item.get("id", "Item"))), desc)
		var pid := str(item.get("id", ""))
		card.add_child(UITheme.make_primary_button("Purchase", func(): _on_buy_item(pid)))

	if shown == 0:
		UITheme.make_state_banner(_list_box, "No items in category: " + _selected_category, "info")

func _on_buy_item(pid: String) -> void:
	var res := await EconomyClient.purchase_shop_item(pid)
	if res.get("ok", false):
		SceneRouter.notify("Purchase completed!", "ok")
		SceneRouter.navigate("shop", {}, false)
	else:
		SceneRouter.notify(str(res.get("message", res.get("error", "Purchase failed"))), "error")

func _on_buy_no_ads() -> void:
	var res := MonetizationClient.purchase_play_product("no_ads_permanent")
	if not res.get("ok", false):
		SceneRouter.notify(str(res.get("message", "Billing unavailable")), "warn")

func _on_restore() -> void:
	var res := await MonetizationClient.restore_purchases()
	if res.get("ok", false):
		SceneRouter.notify("Purchases synchronized.", "ok")
	else:
		SceneRouter.notify(str(res.get("message", "Could not restore purchases")), "error")
