extends Control
## 9. Utilities Screen: displays quantities, activation rules, durations, cooldowns, and shop acquisition.

const UTILITY_SPECS := [
	{"id": "shield", "name": "Energy Shield", "rule": "Absorbs 1 obstacle impact during active gameplay.", "duration": "5.0s + upgrades", "cooldown": "15s", "price": "100 Coins"},
	{"id": "coin_magnet", "name": "Coin Magnet", "rule": "Pulls nearby coins across all 3 lanes.", "duration": "6.0s + upgrades", "cooldown": "15s", "price": "100 Coins"},
	{"id": "score_booster", "name": "Score Booster", "rule": "Doubles score gain rate temporarily.", "duration": "6.0s + upgrades", "cooldown": "20s", "price": "150 Coins"},
	{"id": "revive_token", "name": "Revive Token", "rule": "Continue from crash point on Level Failed screen.", "duration": "Instant + 3.5s Shield", "cooldown": "1 per run", "price": "15 Gems"},
	{"id": "double_coins", "name": "Double Coins", "rule": "Doubles coin value collected in-run.", "duration": "6.0s + upgrades", "cooldown": "20s", "price": "140 Coins"},
	{"id": "temporary_boost", "name": "Temporary Boost", "rule": "High-speed invulnerable sprint burst.", "duration": "4.0s + upgrades", "cooldown": "25s", "price": "160 Coins"}
]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Utilities & Power-Ups", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var inv: Dictionary = EconomyClient.inventory.get("utilities", {})
	for spec in UTILITY_SPECS:
		var uid: String = spec["id"]
		var qty := int(inv.get(uid, 0))
		var body := "Owned: %d\nRule: %s\nDuration: %s  |  Cooldown: %s\nPack Price: %s" % [
			qty, spec["rule"], spec["duration"], spec["cooldown"], spec["price"]
		]
		var card := UITheme.make_card(content, spec["name"], body)
		card.add_child(UITheme.make_primary_button("Buy +1 (%s)" % spec["price"], func(): _on_buy(uid)))

func _on_buy(uid: String) -> void:
	var res := await EconomyClient.purchase_shop_item("util_" + uid)
	if res.get("ok", false):
		SceneRouter.notify("Utility added to inventory!", "ok")
		SceneRouter.navigate("utilities", {}, false)
	else:
		SceneRouter.notify(str(res.get("message", "Online purchase required")), "error")
