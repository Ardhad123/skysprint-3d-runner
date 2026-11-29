class_name TrackGenerator
extends Node3D
## Deterministic seeded procedural track generator with fairness validation and object pooling.

const POOL_SIZE := 10
const PRE_SPAWN_AHEAD := 6

var level_number: int = 1
var game_mode: int = GameConfig.GameMode.LEVEL
var level_seed: int = 1
var total_sections_for_level: int = 10

var _rng := RandomNumberGenerator.new()
var _band: Dictionary = {}
var _pool: Array[TrackSection] = []
var _active: Array[TrackSection] = []
var _next_spawn_index: int = 0
var _finish_spawned: bool = false
var _last_hazard_type: int = -1

func _ready() -> void:
	for i in range(POOL_SIZE):
		var sec := TrackSection.new()
		sec.name = "PooledTrackSection_%d" % i
		sec.visible = false
		add_child(sec)
		_pool.append(sec)

func start_track(lvl: int, mode: int, override_seed: int = 0) -> void:
	level_number = maxi(1, lvl)
	game_mode = mode
	level_seed = GameConfig.get_level_seed(level_number, game_mode, override_seed)
	_rng.seed = level_seed
	_band = GameConfig.get_difficulty_band(level_number)
	total_sections_for_level = int(_band["sections"])
	_next_spawn_index = 0
	_finish_spawned = false
	_last_hazard_type = -1

	for sec in _active:
		sec.visible = false
		sec.reset_contents()
		_pool.append(sec)
	_active.clear()

	for i in range(PRE_SPAWN_AHEAD):
		_spawn_next_section()

func update_player_progress(player_z: float) -> void:
	while not _active.is_empty():
		var oldest: TrackSection = _active[0]
		if oldest.position.z - GameConfig.SECTION_LENGTH > player_z + 18.0:
			_active.pop_front()
			oldest.visible = false
			oldest.reset_contents()
			_pool.append(oldest)
		else:
			break

	while _active.size() < PRE_SPAWN_AHEAD:
		if game_mode != GameConfig.GameMode.ENDLESS_PRACTICE and _finish_spawned:
			break
		_spawn_next_section()

func _spawn_next_section() -> void:
	if _pool.is_empty():
		return
	var sec: TrackSection = _pool.pop_back()
	var s_type := _choose_section_type(_next_spawn_index)
	sec.position = Vector3(0.0, 0.0, -float(_next_spawn_index) * GameConfig.SECTION_LENGTH)
	sec.visible = true
	sec.populate(s_type, _rng, _band)
	_active.append(sec)
	_next_spawn_index += 1

func _choose_section_type(idx: int) -> int:
	# Finite level pacing: intro -> start -> challenges -> coin collection -> increasing -> final -> finish
	if idx <= 1:
		return TrackSection.SectionType.STRAIGHT

	if game_mode != GameConfig.GameMode.ENDLESS_PRACTICE:
		if idx >= total_sections_for_level - 1:
			_finish_spawned = true
			return TrackSection.SectionType.FINISH
		if idx == total_sections_for_level - 2:
			return TrackSection.SectionType.MIXED_OBSTACLE

	# Mid-level coin & special reward pacing
	if idx % 5 == 2:
		return TrackSection.SectionType.COIN_COLLECTION
	if idx % 6 == 4:
		return TrackSection.SectionType.SPECIAL_REWARD

	var candidates := [
		TrackSection.SectionType.OBSTACLE,
		TrackSection.SectionType.JUMP,
		TrackSection.SectionType.SLIDE
	]
	if float(_band["moving_ratio"]) > 0.0 and _rng.randf() < float(_band["moving_ratio"]):
		candidates.append(TrackSection.SectionType.MOVING_OBSTACLE)
	if idx > int(total_sections_for_level * 0.55):
		candidates.append(TrackSection.SectionType.MIXED_OBSTACLE)

	# Fairness rule: avoid repeating identical high-intensity mixed sections back-to-back
	var chosen: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
	if chosen == TrackSection.SectionType.MIXED_OBSTACLE and _last_hazard_type == TrackSection.SectionType.MIXED_OBSTACLE:
		chosen = TrackSection.SectionType.COIN_COLLECTION
	_last_hazard_type = chosen
	return chosen
