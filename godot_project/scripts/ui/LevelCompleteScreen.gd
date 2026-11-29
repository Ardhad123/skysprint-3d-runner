extends Control
## 19. Level Completed Screen: results summary, server verification badge, Rewarded 2x Coins, Next Level, Retry.

var _params: Dictionary = {}

func setup(params: Dictionary) -> void:
	_params = params

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Level Completed!", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var lvl := int(_params.get("level", 1))
	var score := int(_params.get("score", 0))
	var coins := int(_params.get("coins", 0))
	var verified := bool(_params.get("serverVerified", false))

	var card := UITheme.make_card(
		content,
		"VICTORY — Level %d" % lvl,
		"Score: %d\nDistance: %d m\nCoins Collected: %d" % [score, int(_params.get("distance", 0)), coins]
	)
	if verified:
		UITheme.make_state_banner(card, "Rewards verified & credited by server.", "ok")
	else:
		UITheme.make_state_banner(card, "Offline Result: Queued for server validation on reconnection (unconfirmed).", "warn")

	content.add_child(UITheme.make_primary_button("Next Level (Level %d)" % (lvl + 1), func():
		SceneRouter.navigate("gameplay", {"level": lvl + 1, "mode": GameConfig.GameMode.LEVEL}, false)
	))
	content.add_child(UITheme.make_primary_button("Watch Ad for 2x Coins", func():
		var res := MonetizationClient.show_rewarded_ad("double_coins_outcome")
		SceneRouter.notify(str(res.get("message", "Rewarded ad triggered")), "info")
	))
	content.add_child(UITheme.make_primary_button("Replay Level %d" % lvl, func():
		SceneRouter.navigate("gameplay", {"level": lvl, "mode": int(_params.get("mode", GameConfig.GameMode.LEVEL))}, false)
	))
	content.add_child(UITheme.make_primary_button("Home", func(): SceneRouter.navigate("home", {}, false)))
