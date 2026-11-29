class_name TrackSection
extends Node3D
## Pooled 24m 3D track section supporting 9 procedural section archetypes.

enum SectionType {
	STRAIGHT,
	OBSTACLE,
	JUMP,
	SLIDE,
	COIN_COLLECTION,
	MOVING_OBSTACLE,
	MIXED_OBSTACLE,
	SPECIAL_REWARD,
	FINISH
}

var section_type: int = SectionType.STRAIGHT
var obstacles: Array[Obstacle] = []
var collectibles: Array[Collectible] = []

var _floor_mesh: MeshInstance3D
var _left_curb: MeshInstance3D
var _right_curb: MeshInstance3D
var _deco_pillars: Array[MeshInstance3D] = []

func _ready() -> void:
	_build_static_geometry()
	for i in range(6):
		var ob := Obstacle.new()
		ob.visible = false
		ob.monitoring = false
		add_child(ob)
		obstacles.append(ob)
	for i in range(18):
		var col := Collectible.new()
		col.visible = false
		col.monitoring = false
		add_child(col)
		collectibles.append(col)

func _build_static_geometry() -> void:
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color("#263554")
	road_mat.roughness = 0.75

	_floor_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(8.4, 0.5, GameConfig.SECTION_LENGTH)
	_floor_mesh.mesh = box
	_floor_mesh.position = Vector3(0, -0.25, -GameConfig.SECTION_LENGTH * 0.5)
	_floor_mesh.material_override = road_mat
	add_child(_floor_mesh)

	var lane_mat := StandardMaterial3D.new()
	lane_mat.albedo_color = Color("#39507A")
	for lx in [-1.2, 1.2]:
		var stripe := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.08, 0.02, GameConfig.SECTION_LENGTH - 0.5)
		stripe.mesh = sbox
		stripe.position = Vector3(lx, 0.01, -GameConfig.SECTION_LENGTH * 0.5)
		stripe.material_override = lane_mat
		add_child(stripe)

	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color("#00B0FF")
	curb_mat.emission_enabled = true
	curb_mat.emission = Color("#00B0FF")
	curb_mat.emission_energy_multiplier = 0.4

	_left_curb = _make_curb(curb_mat, Vector3(-4.25, 0.2, -GameConfig.SECTION_LENGTH * 0.5))
	_right_curb = _make_curb(curb_mat, Vector3(4.25, 0.2, -GameConfig.SECTION_LENGTH * 0.5))
	add_child(_left_curb)
	add_child(_right_curb)

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color("#4527A0")
	for z_off in [-4.0, -12.0, -20.0]:
		for side in [-5.2, 5.2]:
			var p := MeshInstance3D.new()
			var pbox := BoxMesh.new()
			pbox.size = Vector3(0.6, 3.2, 0.6)
			p.mesh = pbox
			p.position = Vector3(side, 1.4, z_off)
			p.material_override = pillar_mat
			add_child(p)
			_deco_pillars.append(p)

func _make_curb(mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.25, 0.45, GameConfig.SECTION_LENGTH)
	m.mesh = b
	m.position = pos
	m.material_override = mat
	return m

func reset_contents() -> void:
	for ob in obstacles:
		ob.visible = false
		ob.set_deferred("monitoring", false)
	for c in collectibles:
		c.visible = false
		c.set_deferred("monitoring", false)

func populate(s_type: int, rng: RandomNumberGenerator, band: Dictionary) -> void:
	section_type = s_type
	reset_contents()
	var ob_idx := 0
	var col_idx := 0

	match section_type:
		SectionType.STRAIGHT:
			for step in range(4):
				col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[1], 0.75, -4.0 - step * 4.0))
		SectionType.COIN_COLLECTION:
			var lane := rng.randi_range(0, 2)
			for step in range(6):
				col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[lane], 0.75, -3.0 - step * 3.2))
			var bonus_lane := (lane + 1) % 3
			for step in range(3):
				col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[bonus_lane], 0.75, -6.0 - step * 4.0))
		SectionType.JUMP:
			var safe_lane := rng.randi_range(0, 2)
			for l in range(3):
				if l == safe_lane:
					ob_idx = _spawn_obstacle(ob_idx, Obstacle.Kind.LOW_BARRIER, Vector3(GameConfig.LANE_POSITIONS[l], 0, -11.0))
					col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[l], 2.1, -11.0))
				else:
					ob_idx = _spawn_obstacle(ob_idx, Obstacle.Kind.FULL_BLOCK if rng.randf() < float(band["hazard_density"]) else Obstacle.Kind.LOW_BARRIER, Vector3(GameConfig.LANE_POSITIONS[l], 0, -11.0))
		SectionType.SLIDE:
			var slide_lane := rng.randi_range(0, 2)
			for l in range(3):
				if l == slide_lane:
					ob_idx = _spawn_obstacle(ob_idx, Obstacle.Kind.HIGH_OVERHEAD, Vector3(GameConfig.LANE_POSITIONS[l], 0, -12.0))
					col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[l], 0.55, -12.0))
				else:
					ob_idx = _spawn_obstacle(ob_idx, Obstacle.Kind.FULL_BLOCK, Vector3(GameConfig.LANE_POSITIONS[l], 0, -12.0))
		SectionType.OBSTACLE:
			ob_idx = _spawn_fair_row(ob_idx, -9.0, rng, float(band["hazard_density"]))
			col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[rng.randi_range(0, 2)], 0.75, -18.0))
		SectionType.MOVING_OBSTACLE:
			ob_idx = _spawn_obstacle(ob_idx, Obstacle.Kind.MOVING_DRONE, Vector3(0.0, 0, -12.0), rng.randf_range(0.0, TAU))
			for step in range(4):
				col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[rng.randi_range(0, 2)], 0.75, -4.0 - step * 4.0))
		SectionType.MIXED_OBSTACLE:
			ob_idx = _spawn_fair_row(ob_idx, -7.0, rng, float(band["hazard_density"]))
			ob_idx = _spawn_fair_row(ob_idx, -17.0, rng, float(band["hazard_density"]))
		SectionType.SPECIAL_REWARD:
			var p_kinds := [Collectible.Kind.COIN_MAGNET, Collectible.Kind.SHIELD, Collectible.Kind.DOUBLE_COINS, Collectible.Kind.TEMPORARY_BOOST, Collectible.Kind.SCORE_BOOSTER]
			var chosen_p: int = p_kinds[rng.randi_range(0, p_kinds.size() - 1)]
			var p_lane := rng.randi_range(0, 2)
			col_idx = _spawn_coin(col_idx, chosen_p, Vector3(GameConfig.LANE_POSITIONS[p_lane], 0.9, -10.0))
			for step in range(5):
				col_idx = _spawn_coin(col_idx, Collectible.Kind.COIN, Vector3(GameConfig.LANE_POSITIONS[p_lane], 0.75, -13.0 - step * 2.0))
		SectionType.FINISH:
			ob_idx = _spawn_obstacle(ob_idx, Obstacle.Kind.FINISH_GATE, Vector3(0.0, 0.0, -12.0))

func _spawn_fair_row(ob_idx: int, z_pos: float, rng: RandomNumberGenerator, density: float) -> int:
	# Fairness guarantee: at least 1 lane is open or passable (never 3 FULL_BLOCKs in one row).
	var open_lane := rng.randi_range(0, 2)
	for lane in range(3):
		if lane == open_lane:
			continue
		if rng.randf() <= maxf(0.45, density):
			var k := Obstacle.Kind.FULL_BLOCK
			var roll := rng.randf()
			if roll < 0.35:
				k = Obstacle.Kind.LOW_BARRIER
			elif roll < 0.65:
				k = Obstacle.Kind.HIGH_OVERHEAD
			ob_idx = _spawn_obstacle(ob_idx, k, Vector3(GameConfig.LANE_POSITIONS[lane], 0.0, z_pos))
	return ob_idx

func _spawn_obstacle(idx: int, kind: int, pos: Vector3, phase: float = 0.0) -> int:
	if idx >= obstacles.size():
		return idx
	obstacles[idx].configure(kind, pos, phase)
	return idx + 1

func _spawn_coin(idx: int, kind: int, pos: Vector3) -> int:
	if idx >= collectibles.size():
		return idx
	collectibles[idx].configure(kind, pos)
	return idx + 1
