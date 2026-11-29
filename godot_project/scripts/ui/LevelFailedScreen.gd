extends Control
## 20. Level Failed Screen: crash summary, Revive Token / Rewarded Revive, Retry, Home.

var _params: Dictionary = {}

func setup(params: Dictionary) -> void:
	_params = params

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Run Ended", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var lvl := int(_params.get("level", 1))
	var can_revive := bool(_params.get("canRevive", false))
	var revive_tokens := int(EconomyClient.inventory.get("utilities", {}).get("revive_token", 0))

	UITheme.make_card(
		content,
		"Level %d — Failed" % lvl,
		"Score: %d\nDistance: %d m\nCoins Collected: %d" % [int(_params.get("score", 0)), int(_params.get("distance", 0)), int(_params.get("coins", 0))]
	)

	if can_revive:
		if revive_tokens > 0 and FirebaseClient.is_authenticated:
			content.add_child(UITheme.make_primary_button("Use Revive Token (%d owned)" % revive_tokens, _on_token_revive))
		content.add_child(UITheme.make_primary_button("Rewarded Ad Revive", _on_ad_revive))

	content.add_child(UITheme.make_primary_button("Retry Level %d" % lvl, func():
		SceneRouter.navigate("gameplay", {"level": lvl, "mode": int(_params.get("mode", GameConfig.GameMode.LEVEL))}, false)
	))
	content.add_child(UITheme.make_primary_button("Home", func(): SceneRouter.navigate("home", {}, false)))

func _on_token_revive() -> void:
	var gp: LevelSession = SceneRouter._app_root.get_active_gameplay() if SceneRouter._app_root != null else null
	if gp == null:
		return
	var res := await EconomyClient.consume_utility("revive_token", gp.session_id)
	if res.get("ok", false):
		gp.revive_from_overlay()
		SceneRouter.current_page = "gameplay"
		queue_free()
	else:
		SceneRouter.notify(str(res.get("message", "Could not use Revive Token")), "error")

func _on_ad_revive() -> void:
	var res := MonetizationClient.show_rewarded_ad("revive")
	if not res.get("ok", false):
		SceneRouter.notify(str(res.get("message", "No rewarded ad available")), "warn")
