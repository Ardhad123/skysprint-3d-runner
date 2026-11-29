class_name PlayerController
extends CharacterBody3D
## 3-lane endless runner controller with touch swipe + keyboard controls, jump/slide, and power-ups.

signal hit_obstacle(obstacle: Node)
signal collected_coin(amount: int)
signal powerup_activated(powerup_type: String, duration: float)
signal state_changed(new_state: String)

const GRAVITY := 32.0
const JUMP_VELOCITY := 12.2
const SLIDE_DURATION := 0.68
const LANE_SWITCH_SPEED := 16.0
const SWIPE_THRESHOLD_PX := 42.0

var current_lane: int = 1
var forward_speed: float = 13.5
var base_speed: float = 13.5
var is_running: bool = false
var is_sliding: bool = false
var is_dead: bool = false
var slide_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var competitive_mode: bool = false

# Active power-up timers
var magnet_timer: float = 0.0
var shield_timer: float = 0.0
var double_coins_timer: float = 0.0
var boost_timer: float = 0.0
var score_booster_timer: float = 0.0

# Telemetry counters for anti-cheat validation
var telemetry_lane_changes: int = 0
var telemetry_jumps: int = 0
var telemetry_slides: int = 0

var rig: Dictionary = {}
var anim_player: AnimationPlayer
var collider_stand: CollisionShape3D
var collider_slide: CollisionShape3D

var _touch_start: Vector2 = Vector2.ZERO
var _touch_active: bool = false
var _was_in_air: bool = false
var _current_anim: String = ""

func _ready() -> void:
	_setup_colliders()
	rig = CharacterRigBuilder.build_rig(self)
	anim_player = rig["anim_player"]
	var skin_id := str(EconomyClient.inventory.get("equippedSkin", SaveManager.local_progress.get("equipped_skin", "sky_runner")))
	SkinApplier.apply_skin(rig, EconomyClient.get_skin_definition(skin_id))
	_play_anim("idle")

func _setup_colliders() -> void:
	collider_stand = CollisionShape3D.new()
	collider_stand.name = "StandShape"
	var stand_box := BoxShape3D.new()
	stand_box.size = Vector3(0.7, 1.75, 0.7)
	collider_stand.shape = stand_box
	collider_stand.position = Vector3(0, 0.9, 0)
	add_child(collider_stand)

	collider_slide = CollisionShape3D.new()
	collider_slide.name = "SlideShape"
	var slide_box := BoxShape3D.new()
	slide_box.size = Vector3(0.75, 0.75, 0.9)
	collider_slide.shape = slide_box
	collider_slide.position = Vector3(0, 0.4, 0)
	collider_slide.disabled = true
	add_child(collider_slide)

func start_run(speed: float, is_competitive: bool) -> void:
	base_speed = speed
	forward_speed = speed
	competitive_mode = is_competitive
	current_lane = 1
	position = Vector3(GameConfig.LANE_POSITIONS[current_lane], 0.0, 0.0)
	velocity = Vector3.ZERO
	is_running = true
	is_dead = false
	is_sliding = false
	slide_timer = 0.0
	magnet_timer = 0.0
	shield_timer = 0.0
	double_coins_timer = 0.0
	boost_timer = 0.0
	score_booster_timer = 0.0
	telemetry_lane_changes = 0
	telemetry_jumps = 0
	telemetry_slides = 0
	_set_slide_collider(false)
	_update_shield_visual()
	_play_anim("running")
	state_changed.emit("running")

func revive_run() -> void:
	is_dead = false
	is_running = true
	position.y = 0.0
	velocity.y = 0.0
	is_sliding = false
	_set_slide_collider(false)
	activate_powerup("shield", 3.5)
	_play_anim("running")
	state_changed.emit("revived")

func trigger_victory() -> void:
	is_running = false
	_play_anim("victory")
	state_changed.emit("victory")

func trigger_failure() -> void:
	is_running = false
	is_dead = true
	_play_anim("falling")
	state_changed.emit("failed")

func _unhandled_input(event: InputEvent) -> void:
	if not is_running or is_dead:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_start = event.position
			_touch_active = true
		elif _touch_active:
			_process_swipe(event.position - _touch_start)
			_touch_active = false
	elif event is InputEventScreenDrag and _touch_active:
		var delta: Vector2 = event.position - _touch_start
		var sens := float(SaveManager.settings.get("swipe_sensitivity", 1.0))
		if delta.length() >= (SWIPE_THRESHOLD_PX / maxf(0.4, sens)):
			_process_swipe(delta)
			_touch_active = false
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_start = event.position
			_touch_active = true
		elif _touch_active:
			_process_swipe(event.position - _touch_start)
			_touch_active = false
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_A]:
			_move_lane(-1)
		elif event.keycode in [KEY_RIGHT, KEY_D]:
			_move_lane(1)
		elif event.keycode in [KEY_UP, KEY_W, KEY_SPACE]:
			_request_jump()
		elif event.keycode in [KEY_DOWN, KEY_S]:
			_request_slide()

func _process_swipe(delta: Vector2) -> void:
	var sens := float(SaveManager.settings.get("swipe_sensitivity", 1.0))
	var thresh := SWIPE_THRESHOLD_PX / maxf(0.4, sens)
	if delta.length() < thresh:
		return
	if absf(delta.x) > absf(delta.y):
		_move_lane(-1 if delta.x < 0.0 else 1)
	else:
		if delta.y < 0.0:
			_request_jump()
		else:
			_request_slide()

func _move_lane(dir: int) -> void:
	var next_lane := clampi(current_lane + dir, 0, GameConfig.LANE_COUNT - 1)
	if next_lane != current_lane:
		current_lane = next_lane
		telemetry_lane_changes += 1
		AudioManager.play_sfx("lane")

func _request_jump() -> void:
	jump_buffer_timer = 0.14
	if is_on_floor():
		_perform_jump()

func _perform_jump() -> void:
	is_sliding = false
	slide_timer = 0.0
	_set_slide_collider(false)
	velocity.y = JUMP_VELOCITY
	jump_buffer_timer = 0.0
	telemetry_jumps += 1
	AudioManager.play_sfx("jump")
	_play_anim("jump_start")

func _request_slide() -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y, -16.0)
	is_sliding = true
	slide_timer = SLIDE_DURATION
	_set_slide_collider(true)
	telemetry_slides += 1
	AudioManager.play_sfx("slide")
	_play_anim("sliding")

func _set_slide_collider(sliding: bool) -> void:
	collider_stand.disabled = sliding
	collider_slide.disabled = not sliding

func _physics_process(delta: float) -> void:
	if not is_running or is_dead:
		return

	_tick_powerups(delta)
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta

	var active_speed := forward_speed * (1.45 if boost_timer > 0.0 else 1.0)
	velocity.z = -active_speed

	var target_x: float = GameConfig.LANE_POSITIONS[current_lane]
	position.x = lerpf(position.x, target_x, clampf(delta * LANE_SWITCH_SPEED, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		_was_in_air = true
		if velocity.y < 2.0 and not is_sliding:
			_play_anim("jump_loop")
	else:
		if _was_in_air:
			_was_in_air = false
			if jump_buffer_timer > 0.0:
				_perform_jump()
			elif not is_sliding:
				_play_anim("landing")
		elif is_sliding:
			slide_timer -= delta
			if slide_timer <= 0.0:
				is_sliding = false
				_set_slide_collider(false)
				_play_anim("running")
		else:
			if _current_anim not in ["landing", "hit"] or not anim_player.is_playing():
				_play_anim("running")

	move_and_slide()

func _tick_powerups(delta: float) -> void:
	if magnet_timer > 0.0:
		magnet_timer = maxf(0.0, magnet_timer - delta)
	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - delta)
		if shield_timer <= 0.0:
			_update_shield_visual()
	if double_coins_timer > 0.0:
		double_coins_timer = maxf(0.0, double_coins_timer - delta)
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
	if score_booster_timer > 0.0:
		score_booster_timer = maxf(0.0, score_booster_timer - delta)

func activate_powerup(kind: String, custom_duration: float = -1.0) -> void:
	AudioManager.play_sfx("powerup")
	var dur := custom_duration
	match kind:
		"coin_magnet":
			if dur < 0.0:
				dur = EconomyClient.get_effective_magnet_duration(competitive_mode)
			magnet_timer = maxf(magnet_timer, dur)
		"shield":
			if dur < 0.0:
				dur = EconomyClient.get_effective_shield_duration(competitive_mode)
			shield_timer = maxf(shield_timer, dur)
			_update_shield_visual()
		"double_coins":
			if dur < 0.0:
				dur = EconomyClient.get_effective_powerup_duration(competitive_mode)
			double_coins_timer = maxf(double_coins_timer, dur)
		"temporary_boost":
			if dur < 0.0:
				dur = EconomyClient.get_effective_powerup_duration(competitive_mode) * 0.65
			boost_timer = maxf(boost_timer, dur)
		"score_booster":
			if dur < 0.0:
				dur = EconomyClient.get_effective_powerup_duration(competitive_mode)
			score_booster_timer = maxf(score_booster_timer, dur)
	powerup_activated.emit(kind, dur)

func on_obstacle_collision(obstacle: Node) -> void:
	if is_dead or not is_running:
		return
	if shield_timer > 0.0 or boost_timer > 0.0:
		shield_timer = 0.0
		_update_shield_visual()
		_play_anim("hit")
		AudioManager.play_sfx("hit")
		if obstacle != null and obstacle.has_method("shatter"):
			obstacle.shatter()
		return
	AudioManager.play_sfx("hit")
	if bool(SaveManager.settings.get("vibration_enabled", true)):
		Input.vibrate_handheld(120)
	hit_obstacle.emit(obstacle)

func on_coin_collected(base_value: int) -> void:
	var mult := 2 if double_coins_timer > 0.0 else 1
	AudioManager.play_sfx("coin")
	collected_coin.emit(base_value * mult)

func get_score_multiplier() -> float:
	var base_mult := EconomyClient.get_effective_score_multiplier(competitive_mode)
	if score_booster_timer > 0.0:
		base_mult *= 2.0
	return base_mult

func _update_shield_visual() -> void:
	var bubble: MeshInstance3D = rig.get("shield_bubble")
	if bubble != null:
		bubble.visible = shield_timer > 0.0

func _play_anim(anim_name: String) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name and anim_player.is_playing():
		return
	_current_anim = anim_name
	anim_player.play(anim_name, 0.08)
