class_name LevelSession
extends Node3D
## Orchestrates active 3D gameplay, HUD, utilities, pause, revive, completion, and server validation.

var player: PlayerController
var track_gen: TrackGenerator
var follow_cam: FollowCamera

var level_number: int = 1
var game_mode: int = GameConfig.GameMode.LEVEL
var event_id: String = ""
var session_id: String = ""
var run_active: bool = false
var run_finished: bool = false
var revives_used: int = 0
var elapsed_sec: float = 0.0
var distance_meters: float = 0.0
var coins_collected: int = 0
var current_score: float = 0.0
var powerups_collected: int = 0

var _hud_score: Label
var _hud_coins: Label
var _hud_level: Label
var _hud_powerups: Label
var _hud_progress: ProgressBar
var _intro_banner: Label
var _utility_bar: HBoxContainer

func _ready() -> void:
	add_to_group("level_session")
	_build_3d_world()
	_build_hud()

func _build_3d_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#13203B")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8CB4FF")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_light_color = Color("#1A2E52")
	e.fog_density = 0.012
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = bool(SaveManager.settings.get("shadows_enabled", true))
	add_child(sun)

	track_gen = TrackGenerator.new()
	add_child(track_gen)

	player = PlayerController.new()
	player.add_to_group("player")
	add_child(player)
	player.collected_coin.connect(_on_coin_collected)
	player.hit_obstacle.connect(_on_player_hit)
	player.powerup_activated.connect(_on_powerup_activated)

	follow_cam = FollowCamera.new()
	add_child(follow_cam)
	follow_cam.set_target(player)
	follow_cam.current = true

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)

	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_bottom = 115
	canvas.add_child(top_panel)

	var vbox := VBoxContainer.new()
	top_panel.add_child(vbox)

	var row := HBoxContainer.new()
	vbox.add_child(row)

	_hud_level = Label.new()
	_hud_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_hud_level)

	_hud_score = Label.new()
	_hud_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_hud_score)

	_hud_coins = Label.new()
	_hud_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_hud_coins)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(48, 40)
	pause_btn.pressed.connect(_on_pause_pressed)
	row.add_child(pause_btn)

	_hud_progress = ProgressBar.new()
	_hud_progress.max_value = 100.0
	vbox.add_child(_hud_progress)

	_hud_powerups = Label.new()
	_hud_powerups.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_hud_powerups)

	_intro_banner = Label.new()
	_intro_banner.set_anchors_preset(Control.PRESET_CENTER)
	_intro_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_banner.add_theme_font_size_override("font_size", 28)
	canvas.add_child(_intro_banner)

	_utility_bar = HBoxContainer.new()
	_utility_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_utility_bar.offset_top = -72
	_utility_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	canvas.add_child(_utility_bar)
	_refresh_utility_buttons()

func _refresh_utility_buttons() -> void:
	for c in _utility_bar.get_children():
		c.queue_free()
	var utils: Dictionary = EconomyClient.inventory.get("utilities", {})
	for u_id in ["shield", "coin_magnet", "score_booster", "double_coins", "temporary_boost"]:
		var qty := int(utils.get(u_id, 0))
		var btn := Button.new()
		btn.text = "%s (%d)" % [u_id.capitalize().replace("_", " "), qty]
		btn.disabled = qty <= 0 or not FirebaseClient.is_authenticated
		btn.pressed.connect(func(): _use_utility(u_id))
		_utility_bar.add_child(btn)

func start_session(params: Dictionary) -> void:
	level_number = maxi(1, int(params.get("level", SaveManager.local_progress.get("current_level", 1))))
	game_mode = int(params.get("mode", GameConfig.GameMode.LEVEL))
	event_id = str(params.get("eventId", ""))
	revives_used = 0
	elapsed_sec = 0.0
	distance_meters = 0.0
	coins_collected = 0
	current_score = 0.0
	powerups_collected = 0
	run_finished = false
	run_active = true
	session_id = "local_%d_%d" % [Time.get_unix_time_from_system(), randi()]

	var band := GameConfig.get_difficulty_band(level_number)
	var base_speed := float(GameConfig.remote_config.get("baseRunSpeed", 13.5))
	var max_speed := float(GameConfig.remote_config.get("maxRunSpeed", 28.0))
	var speed := minf(max_speed, base_speed * float(band["speed_mult"]))
	var is_comp := game_mode in [GameConfig.GameMode.DAILY_CHALLENGE, GameConfig.GameMode.EVENT_CHALLENGE]

	track_gen.start_track(level_number, game_mode, int(params.get("seed", 0)))
	player.start_run(speed, is_comp)
	_intro_banner.text = "LEVEL %d (%s)\nSwipe Left/Right/Up/Down" % [level_number, band["name"]]
	_intro_banner.visible = true
	_refresh_utility_buttons()

	# Request server session asynchronously when online
	if FirebaseClient.is_authenticated:
		var res := await FirebaseClient.call_function("startGameplaySession", {
			"levelNumber": level_number,
			"gameMode": game_mode,
			"eventId": event_id,
			"levelSeed": track_gen.level_seed
		})
		if res.get("ok", false):
			session_id = str(res.get("data", {}).get("sessionId", session_id))

func _process(delta: float) -> void:
	if not run_active or run_finished or get_tree().paused:
		return
	elapsed_sec += delta
	if elapsed_sec > 2.2:
		_intro_banner.visible = false

	distance_meters = maxf(distance_meters, -player.position.z)
	track_gen.update_player_progress(player.position.z)

	var mult := player.get_score_multiplier()
	current_score += delta * 25.0 * mult

	var target_dist := float(track_gen.total_sections_for_level - 1) * GameConfig.SECTION_LENGTH
	_hud_level.text = "Lv.%d" % level_number if game_mode == GameConfig.GameMode.LEVEL else "Endless"
	_hud_score.text = "Score: %d" % int(current_score)
	_hud_coins.text = "Coins: %d" % coins_collected
	_hud_progress.visible = game_mode != GameConfig.GameMode.ENDLESS_PRACTICE
	if _hud_progress.visible and target_dist > 0.0:
		_hud_progress.value = clampf((distance_meters / target_dist) * 100.0, 0.0, 100.0)

	var active_effects: Array[String] = []
	if player.shield_timer > 0.0: active_effects.append("Shield %.1fs" % player.shield_timer)
	if player.magnet_timer > 0.0: active_effects.append("Magnet %.1fs" % player.magnet_timer)
	if player.double_coins_timer > 0.0: active_effects.append("2x Coins %.1fs" % player.double_coins_timer)
	if player.boost_timer > 0.0: active_effects.append("Boost %.1fs" % player.boost_timer)
	if player.score_booster_timer > 0.0: active_effects.append("2x Score %.1fs" % player.score_booster_timer)
	_hud_powerups.text = " | ".join(active_effects)

func _on_coin_collected(amount: int) -> void:
	coins_collected += amount
	current_score += float(amount * 10)

func _on_powerup_activated(_kind: String, _dur: float) -> void:
	powerups_collected += 1

func _on_player_hit(_obstacle: Node) -> void:
	if run_finished:
		return
	run_active = false
	follow_cam.trigger_shake(0.45)
	player.trigger_failure()
	_finish_run(false)

func on_finish_line_reached() -> void:
	if run_finished:
		return
	run_active = false
	run_finished = true
	AudioManager.play_sfx("victory")
	player.trigger_victory()
	_finish_run(true)

func revive_from_overlay() -> void:
	revives_used += 1
	run_finished = false
	run_active = true
	player.revive_run()

func _use_utility(u_id: String) -> void:
	if not run_active:
		return
	var res := await EconomyClient.consume_utility(u_id, session_id)
	if res.get("ok", false):
		player.activate_powerup(u_id)
		_refresh_utility_buttons()
	else:
		SceneRouter.notify(str(res.get("message", "Could not activate utility")), "error")

func _on_pause_pressed() -> void:
	get_tree().paused = true
	SceneRouter.navigate("pause", {"level": level_number, "mode": game_mode}, false)

func _finish_run(won: bool) -> void:
	var final_score := int(current_score)
	if final_score > int(SaveManager.local_progress.get("highest_local_score", 0)):
		SaveManager.local_progress["highest_local_score"] = final_score
	if won and game_mode == GameConfig.GameMode.LEVEL:
		SaveManager.local_progress["current_level"] = maxi(int(SaveManager.local_progress.get("current_level", 1)), level_number + 1)
	SaveManager.save_to_disk()

	var payload := {
		"sessionId": session_id,
		"levelNumber": level_number,
		"gameMode": game_mode,
		"eventId": event_id,
		"levelSeed": track_gen.level_seed,
		"won": won,
		"score": final_score,
		"distanceMeters": snapped(distance_meters, 0.1),
		"coinsCollected": coins_collected,
		"durationMs": int(elapsed_sec * 1000.0),
		"powerupsUsed": powerups_collected,
		"laneChanges": player.telemetry_lane_changes,
		"jumps": player.telemetry_jumps,
		"slides": player.telemetry_slides,
		"revivesUsed": revives_used,
		"idempotencyKey": "run_" + session_id
	}

	var server_verified := false
	var granted_rewards := {}
	if FirebaseClient.is_authenticated:
		var res := await FirebaseClient.call_function("submitGameplayResult", payload)
		if res.get("ok", false):
			server_verified = true
			var data: Dictionary = res.get("data", {})
			EconomyClient.apply_server_snapshot(data)
			granted_rewards = data.get("rewards", {})
			if data.has("profile"):
				FirebaseClient.player_profile = data["profile"]
		elif str(res.get("error", "")) in ["NETWORK_OFFLINE", "NETWORK_REQUEST_FAILED"]:
			SaveManager.queue_offline_run(payload)
	else:
		SaveManager.queue_offline_run(payload)

	MonetizationClient.record_level_outcome_and_maybe_show_interstitial()

	var result_params := {
		"level": level_number,
		"mode": game_mode,
		"score": final_score,
		"coins": coins_collected,
		"distance": int(distance_meters),
		"won": won,
		"serverVerified": server_verified,
		"rewards": granted_rewards,
		"canRevive": (not won) and revives_used < int(GameConfig.remote_config.get("maxRevivesPerRun", 1))
	}
	SceneRouter.navigate("level_complete" if won else "level_failed", result_params, false)
