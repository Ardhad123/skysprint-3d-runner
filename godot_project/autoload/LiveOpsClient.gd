extends Node
## Manages remote events, missions, daily rewards, announcements, and global leaderboards (online-only).

signal events_updated(events: Array)
signal missions_updated(missions: Array)
signal announcements_updated(announcements: Array)

var active_events: Array = []
var missions: Array = []
var achievements: Array = []
var announcements: Array = []
var active_event_id: String = ""

func refresh_live_content() -> Dictionary:
	if not FirebaseClient.is_backend_configured():
		return {"ok": false, "error": "OFFLINE_OR_UNCONFIGURED"}
	var res := await FirebaseClient.call_function("getLiveContent", {
		"clientVersion": GameConfig.APP_VERSION,
		"schemaVersion": GameConfig.SCHEMA_VERSION
	})
	if res.get("ok", false):
		var data: Dictionary = res.get("data", {})
		if data.has("remoteConfig"):
			GameConfig.apply_remote_config(data["remoteConfig"])
		if data.has("events"):
			active_events = data["events"]
			events_updated.emit(active_events)
		if data.has("missions"):
			missions = data["missions"]
			missions_updated.emit(missions)
		if data.has("achievements"):
			achievements = data["achievements"]
		if data.has("announcements"):
			announcements = data["announcements"]
			announcements_updated.emit(announcements)
		EconomyClient.apply_server_snapshot(data)
	return res

func fetch_leaderboard(category: String, page: int = 0, page_size: int = 25) -> Dictionary:
	# CRITICAL: Never substitute local scores when offline.
	return await FirebaseClient.call_function("retrieveGlobalRanks", {
		"category": category,
		"page": page,
		"pageSize": page_size
	})

func fetch_player_rank(category: String) -> Dictionary:
	return await FirebaseClient.call_function("retrievePlayerRank", {"category": category})

func claim_daily_reward() -> Dictionary:
	var res := await FirebaseClient.call_function("claimDailyReward", {
		"idempotencyKey": "daily_%s_%d" % [FirebaseClient.uid, int(Time.get_unix_time_from_system() / 86400.0)]
	})
	if res.get("ok", false):
		EconomyClient.apply_server_snapshot(res.get("data", {}))
	return res

func claim_mission_reward(mission_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("claimMissionReward", {
		"missionId": mission_id,
		"idempotencyKey": "mission_%s_%s" % [FirebaseClient.uid, mission_id]
	})
	if res.get("ok", false):
		EconomyClient.apply_server_snapshot(res.get("data", {}))
	return res

func claim_event_reward(event_id: String, milestone_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("claimEventReward", {
		"eventId": event_id,
		"milestoneId": milestone_id,
		"idempotencyKey": "ev_%s_%s_%s" % [FirebaseClient.uid, event_id, milestone_id]
	})
	if res.get("ok", false):
		EconomyClient.apply_server_snapshot(res.get("data", {}))
	return res

func join_event(event_id: String) -> Dictionary:
	var res := await FirebaseClient.call_function("joinEvent", {"eventId": event_id})
	if res.get("ok", false):
		active_event_id = event_id
	return res
