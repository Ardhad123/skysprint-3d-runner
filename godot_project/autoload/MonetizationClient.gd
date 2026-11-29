extends Node
## AdMob and Google Play Billing integration boundary.
## Honors No Ads entitlement, frequency caps, user-initiated rewarded ads, and server-side receipt validation.

signal rewarded_ad_completed(placement: String, verified: bool)
signal purchase_completed(product_id: String, ok: bool, message: String)

var outcomes_since_interstitial: int = 0
var _android_ads_plugin: Object = null
var _android_billing_plugin: Object = null

func _ready() -> void:
	if Engine.has_singleton("SkySprintAdMob"):
		_android_ads_plugin = Engine.get_singleton("SkySprintAdMob")
	elif Engine.has_singleton("SkySprintFirebase"):
		_android_ads_plugin = Engine.get_singleton("SkySprintFirebase")
	if Engine.has_singleton("SkySprintBilling"):
		_android_billing_plugin = Engine.get_singleton("SkySprintBilling")
	elif Engine.has_singleton("SkySprintFirebase"):
		_android_billing_plugin = Engine.get_singleton("SkySprintFirebase")

	if _android_ads_plugin != null and _android_ads_plugin.has_signal("rewarded_ad_result"):
		_android_ads_plugin.connect("rewarded_ad_result", _on_rewarded_ad_result)
	if _android_billing_plugin != null and _android_billing_plugin.has_signal("play_purchase_result"):
		_android_billing_plugin.connect("play_purchase_result", _on_play_purchase_result)

func _on_rewarded_ad_result(placement: String, earned: bool) -> void:
	rewarded_ad_completed.emit(placement, earned)

func _on_play_purchase_result(sku: String, purchase_token: String, order_id: String) -> void:
	if purchase_token == "":
		purchase_completed.emit(sku, false, "Purchase cancelled or failed")
		return
	await verify_purchase_with_backend(sku, purchase_token, order_id)

func has_no_ads_entitlement() -> bool:
	return bool(EconomyClient.inventory.get("entitlements", {}).get("noAds", false))

func record_level_outcome_and_maybe_show_interstitial() -> bool:
	if has_no_ads_entitlement():
		return false
	outcomes_since_interstitial += 1
	var freq := int(GameConfig.remote_config.get("interstitialFrequency", 3))
	if outcomes_since_interstitial < maxi(1, freq):
		return false
	outcomes_since_interstitial = 0
	if _android_ads_plugin != null:
		return bool(_android_ads_plugin.call("showInterstitialIfLoaded"))
	# No native AdMob SDK outside Android build; handle no-fill gracefully.
	return false

func show_app_open_if_eligible() -> bool:
	if has_no_ads_entitlement():
		return false
	if _android_ads_plugin != null:
		return bool(_android_ads_plugin.call("showAppOpenIfLoaded"))
	return false

func show_rewarded_ad(placement: String) -> Dictionary:
	# Rewarded ads are explicitly user-initiated and remain available even with No Ads (disclosed to user).
	if _android_ads_plugin != null:
		var started: bool = bool(_android_ads_plugin.call("showRewardedAd", placement))
		if not started:
			return {"ok": false, "error": "AD_NO_FILL", "message": "No rewarded ad available right now. Please try again shortly."}
		return {"ok": true, "pending": true}
	return {
		"ok": false,
		"error": "AD_SDK_UNAVAILABLE",
		"message": "Rewarded ads require the Android AdMob plugin build (handled as no-fill in desktop/offline preview)."
	}

func purchase_play_product(sku: String) -> Dictionary:
	if _android_billing_plugin != null:
		_android_billing_plugin.call("launchBillingFlow", sku)
		return {"ok": true, "pending": true}
	return {
		"ok": false,
		"error": "PLAY_BILLING_UNAVAILABLE",
		"message": "Google Play Billing requires an Android Play-signed build."
	}

func verify_purchase_with_backend(sku: String, purchase_token: String, order_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("verifyGooglePlayPurchase", {
		"productId": sku,
		"purchaseToken": purchase_token,
		"orderId": order_id,
		"idempotencyKey": "iap_" + order_id
	})
	if res.get("ok", false):
		EconomyClient.apply_server_snapshot(res.get("data", {}))
		purchase_completed.emit(sku, true, "Purchase verified")
	else:
		purchase_completed.emit(sku, false, str(res.get("message", "Verification failed")))
	return res

func restore_purchases() -> Dictionary:
	if _android_billing_plugin != null:
		_android_billing_plugin.call("queryPurchasesAndSync")
		return {"ok": true, "pending": true}
	var res := await FirebaseClient.call_function("validateNoAdsEntitlement", {})
	if res.get("ok", false):
		EconomyClient.apply_server_snapshot(res.get("data", {}))
	return res
