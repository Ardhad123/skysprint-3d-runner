extends Node
## Global configuration, difficulty bands, remote-config parameters, and constants.

signal config_updated

const APP_VERSION := "1.0.0"
const SCHEMA_VERSION := 1
const LANE_POSITIONS := [-2.4, 0.0, 2.4]
const LANE_COUNT := 3
const SECTION_LENGTH := 24.0

enum GameMode {
	LEVEL,
	ENDLESS_PRACTICE,
	DAILY_CHALLENGE,
	EVENT_CHALLENGE
}

const DIFFICULTY_BANDS := [
	{"name": "Beginner", "min_level": 1, "max_level": 10, "speed_mult": 1.0, "hazard_density": 0.30, "moving_ratio": 0.0, "sections": 8},
	{"name": "Easy", "min_level": 11, "max_level": 25, "speed_mult": 1.12, "hazard_density": 0.40, "moving_ratio": 0.10, "sections": 10},
	{"name": "Normal", "min_level": 26, "max_level": 50, "speed_mult": 1.24, "hazard_density": 0.50, "moving_ratio": 0.20, "sections": 12},
	{"name": "Challenging", "min_level": 51, "max_level": 100, "speed_mult": 1.36, "hazard_density": 0.60, "moving_ratio": 0.30, "sections": 14},
	{"name": "Hard", "min_level": 101, "max_level": 250, "speed_mult": 1.48, "hazard_density": 0.68, "moving_ratio": 0.38, "sections": 16},
	{"name": "Expert", "min_level": 251, "max_level": 500, "speed_mult": 1.60, "hazard_density": 0.74, "moving_ratio": 0.45, "sections": 18},
	{"name": "Master", "min_level": 501, "max_level": 1000, "speed_mult": 1.72, "hazard_density": 0.80, "moving_ratio": 0.52, "sections": 20},
	{"name": "Elite", "min_level": 1001, "max_level": 999999, "speed_mult": 1.82, "hazard_density": 0.85, "moving_ratio": 0.60, "sections": 22}
]

var remote_config: Dictionary = {
	"configVersion": 1,
	"maintenanceMode": false,
	"maintenanceMessage": "",
	"baseRunSpeed": 13.5,
	"maxRunSpeed": 28.0,
	"interstitialFrequency": 3,
	"maxRevivesPerRun": 1,
	"rewardedDoubleCoinsEnabled": true,
	"privacyPolicyUrl": "https://skysprint3d.example.com/privacy",
	"termsUrl": "https://skysprint3d.example.com/terms",
	"supportEmail": "support@skysprint3d.example.com"
}

var upgrade_definitions: Dictionary = {
	"coin_magnet": {
		"id": "coin_magnet",
		"name": "Coin Magnet",
		"description": "Extends Coin Magnet attraction duration.",
		"max_tier": 6,
		"base_duration": 6.0,
		"per_tier_bonus": 1.5,
		"prices": [150, 350, 750, 1500, 3000, 6000]
	},
	"shield_duration": {
		"id": "shield_duration",
		"name": "Shield Duration",
		"description": "Extends energy shield protection time.",
		"max_tier": 6,
		"base_duration": 5.0,
		"per_tier_bonus": 1.5,
		"prices": [200, 450, 900, 1800, 3500, 7000]
	},
	"score_multiplier": {
		"id": "score_multiplier",
		"name": "Score Multiplier",
		"description": "Increases base score multiplier across runs.",
		"max_tier": 6,
		"base_mult": 1.0,
		"per_tier_bonus": 0.25,
		"prices": [250, 600, 1200, 2400, 4800, 9500]
	},
	"powerup_duration": {
		"id": "powerup_duration",
		"name": "Power-Up Duration",
		"description": "Extends Boost, Double Coins, and Booster pickups.",
		"max_tier": 6,
		"base_duration": 6.0,
		"per_tier_bonus": 1.25,
		"prices": [180, 400, 850, 1700, 3400, 6800]
	}
}

func get_difficulty_band(level_num: int) -> Dictionary:
	var clamped := maxi(1, level_num)
	for band in DIFFICULTY_BANDS:
		if clamped >= band["min_level"] and clamped <= band["max_level"]:
			return band
	return DIFFICULTY_BANDS[DIFFICULTY_BANDS.size() - 1]

func get_level_seed(level_num: int, mode: int, override_seed: int = 0) -> int:
	if override_seed != 0:
		return override_seed
	if mode == GameMode.DAILY_CHALLENGE:
		var dt := Time.get_date_dict_from_system(true)
		return int(dt["year"]) * 10000 + int(dt["month"]) * 100 + int(dt["day"])
	return 73856093 ^ (level_num * 19349663) ^ (mode * 83492791)

func apply_remote_config(data: Dictionary) -> void:
	for k in data.keys():
		remote_config[k] = data[k]
	config_updated.emit()

func xp_required_for_level(player_level: int) -> int:
	var lvl := maxi(1, player_level)
	return int(100.0 * pow(float(lvl), 1.35))
