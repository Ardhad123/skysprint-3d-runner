extends Node
## Local settings persistence, cached profile snapshot, and offline session queue.
## Never finalizes offline currency rewards or publishes local scores as global rankings.

const SAVE_PATH := "user://skysprint_local.json"

var settings: Dictionary = {
	"master_volume": 0.85,
	"music_volume": 0.65,
	"sfx_volume": 0.90,
	"music_enabled": true,
	"sfx_enabled": true,
	"swipe_sensitivity": 1.0,
	"vibration_enabled": true,
	"performance_mode": false,
	"graphics_quality": "high",
	"shadows_enabled": true,
	"effects_enabled": true,
	"language": "en",
	"tutorial_completed": false
}

var local_progress: Dictionary = {
	"current_level": 1,
	"highest_local_score": 0,
	"equipped_skin": "sky_runner",
	"pending_offline_runs": [],
	"queued_analytics": []
}

func _ready() -> void:
	load_from_disk()

func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		save_to_disk()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		var loaded_settings: Dictionary = parsed.get("settings", {})
		for k in loaded_settings.keys():
			settings[k] = loaded_settings[k]
		var loaded_prog: Dictionary = parsed.get("local_progress", {})
		for k in loaded_prog.keys():
			local_progress[k] = loaded_prog[k]

func save_to_disk() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"schema_version": GameConfig.SCHEMA_VERSION,
		"settings": settings,
		"local_progress": local_progress
	}, "\t"))

func queue_offline_run(run_payload: Dictionary) -> void:
	var runs: Array = local_progress.get("pending_offline_runs", [])
	run_payload["queuedAtUnix"] = Time.get_unix_time_from_system()
	run_payload["status"] = "pending_server_validation"
	runs.append(run_payload)
	if runs.size() > 25:
		runs.pop_front()
	local_progress["pending_offline_runs"] = runs
	save_to_disk()

func pop_pending_runs() -> Array:
	var runs: Array = local_progress.get("pending_offline_runs", []).duplicate(true)
	local_progress["pending_offline_runs"] = []
	save_to_disk()
	return runs

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_to_disk()
	AudioManager.apply_settings()
