extends Node
## Server-authoritative wallet, shop catalog, upgrades, skins, and utilities state.
## Never modifies currency balances locally; awaits Cloud Function confirmation.

signal wallet_updated(wallet: Dictionary)
signal inventory_updated(inventory: Dictionary)
signal upgrades_updated(upgrades: Dictionary)
signal shop_updated(catalog: Array)

var wallet: Dictionary = {
	"coins": 0,
	"gems": 0,
	"eventTokens": 0,
	"eventTokenExpiryIso": ""
}

var inventory: Dictionary = {
	"ownedSkins": ["sky_runner"],
	"equippedSkin": "sky_runner",
	"utilities": {
		"shield": 0,
		"coin_magnet": 0,
		"score_booster": 0,
		"revive_token": 0,
		"double_coins": 0,
		"temporary_boost": 0
	},
	"entitlements": {
		"noAds": false
	}
}

var upgrades: Dictionary = {
	"coin_magnet": 0,
	"shield_duration": 0,
	"score_multiplier": 0,
	"powerup_duration": 0
}

# Built-in default skin templates supported by CharacterRigBuilder + SkinApplier.
# Remote catalog can add new skins using these supported template keys without an APK update.
var skin_catalog: Array[Dictionary] = [
	{
		"id": "sky_runner",
		"name": "Sky Runner",
		"description": "Default aerodynamic cobalt suit.",
		"rarity": "Common",
		"currency": "coins",
		"price": 0,
		"primaryColor": "#1E88E5",
		"accentColor": "#00E5FF",
		"visorColor": "#FFD54F",
		"available": true
	},
	{
		"id": "solar_flare",
		"name": "Solar Flare",
		"description": "Vibrant sunset orange runner armor.",
		"rarity": "Rare",
		"currency": "coins",
		"price": 1200,
		"primaryColor": "#FB8C00",
		"accentColor": "#FFF176",
		"visorColor": "#263238",
		"available": true
	},
	{
		"id": "neon_cyber",
		"name": "Neon Cyber",
		"description": "Electric magenta street-sprint suit.",
		"rarity": "Epic",
		"currency": "gems",
		"price": 120,
		"primaryColor": "#8E24AA",
		"accentColor": "#00E676",
		"visorColor": "#00E5FF",
		"available": true
	},
	{
		"id": "golden_apex",
		"name": "Golden Apex",
		"description": "Championship gilded carbon chassis.",
		"rarity": "Legendary",
		"currency": "gems",
		"price": 300,
		"primaryColor": "#FFB300",
		"accentColor": "#FFFFFF",
		"visorColor": "#D500F9",
		"available": true
	},
	{
		"id": "frost_festival",
		"name": "Frost Festival",
		"description": "Seasonal glacier spirit armor.",
		"rarity": "Event Exclusive",
		"currency": "eventTokens",
		"price": 250,
		"primaryColor": "#29B6F6",
		"accentColor": "#E1F5FE",
		"visorColor": "#1A237E",
		"available": true
	}
]

var shop_catalog: Array = []

func _generate_idempotency_key(prefix: String) -> String:
	return "%s_%d_%d" % [prefix, Time.get_unix_time_from_system(), randi()]

func apply_server_snapshot(data: Dictionary) -> void:
	if data.has("wallet"):
		wallet = data["wallet"]
		wallet_updated.emit(wallet)
	if data.has("inventory"):
		inventory = data["inventory"]
		SaveManager.local_progress["equipped_skin"] = inventory.get("equippedSkin", "sky_runner")
		SaveManager.save_to_disk()
		inventory_updated.emit(inventory)
	if data.has("upgrades"):
		upgrades = data["upgrades"]
		upgrades_updated.emit(upgrades)
	if data.has("skins"):
		skin_catalog.clear()
		for item in data["skins"]:
			skin_catalog.append(item)
	if data.has("shopCatalog"):
		shop_catalog = data["shopCatalog"]
		shop_updated.emit(shop_catalog)

func get_skin_definition(skin_id: String) -> Dictionary:
	for s in skin_catalog:
		if s.get("id", "") == skin_id:
			return s
	return skin_catalog[0]

func get_upgrade_tier(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 0))

func get_effective_magnet_duration(competitive_mode: bool = false) -> float:
	var def: Dictionary = GameConfig.upgrade_definitions["coin_magnet"]
	if competitive_mode:
		return float(def["base_duration"])
	return float(def["base_duration"]) + float(get_upgrade_tier("coin_magnet")) * float(def["per_tier_bonus"])

func get_effective_shield_duration(competitive_mode: bool = false) -> float:
	var def: Dictionary = GameConfig.upgrade_definitions["shield_duration"]
	if competitive_mode:
		return float(def["base_duration"])
	return float(def["base_duration"]) + float(get_upgrade_tier("shield_duration")) * float(def["per_tier_bonus"])

func get_effective_score_multiplier(competitive_mode: bool = false) -> float:
	var def: Dictionary = GameConfig.upgrade_definitions["score_multiplier"]
	if competitive_mode:
		return float(def["base_mult"])
	return float(def["base_mult"]) + float(get_upgrade_tier("score_multiplier")) * float(def["per_tier_bonus"])

func get_effective_powerup_duration(competitive_mode: bool = false) -> float:
	var def: Dictionary = GameConfig.upgrade_definitions["powerup_duration"]
	if competitive_mode:
		return float(def["base_duration"])
	return float(def["base_duration"]) + float(get_upgrade_tier("powerup_duration")) * float(def["per_tier_bonus"])

func purchase_shop_item(product_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("purchaseItem", {
		"productId": product_id,
		"idempotencyKey": _generate_idempotency_key("buy_" + product_id)
	})
	if res.get("ok", false):
		apply_server_snapshot(res.get("data", {}))
	return res

func purchase_upgrade(upgrade_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("upgradeItem", {
		"upgradeId": upgrade_id,
		"idempotencyKey": _generate_idempotency_key("upg_" + upgrade_id)
	})
	if res.get("ok", false):
		apply_server_snapshot(res.get("data", {}))
	return res

func equip_skin(skin_id: String) -> Dictionary:
	if not FirebaseClient.is_authenticated:
		return {"ok": false, "error": "OFFLINE_REQUIRED", "message": "Sign in online to sync equipped skin."}
	var res := await FirebaseClient.call_function("equipSkin", {"skinId": skin_id})
	if res.get("ok", false):
		apply_server_snapshot(res.get("data", {}))
	return res

func consume_utility(utility_id: String, session_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("consumeUtility", {
		"utilityId": utility_id,
		"sessionId": session_id,
		"idempotencyKey": _generate_idempotency_key("use_" + utility_id)
	})
	if res.get("ok", false):
		apply_server_snapshot(res.get("data", {}))
	return res
