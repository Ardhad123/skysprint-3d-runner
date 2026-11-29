class_name Obstacle
extends Area3D
## Stylized 3D obstacle supporting jumpable barriers, slideable arches, full blocks, moving drones, and finish gates.

enum Kind {
	LOW_BARRIER,
	HIGH_OVERHEAD,
	FULL_BLOCK,
	MOVING_DRONE,
	FINISH_GATE
}

var kind: int = Kind.LOW_BARRIER
var move_speed: float = 2.6
var move_phase: float = 0.0
var is_shattered: bool = false

var _mesh_node: MeshInstance3D
var _shape_node: CollisionShape3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

	_mesh_node = MeshInstance3D.new()
	_mesh_node.mesh = BoxMesh.new()
	add_child(_mesh_node)
	_shape_node = CollisionShape3D.new()
	add_child(_shape_node)

func configure(new_kind: int, local_pos: Vector3, phase: float = 0.0) -> void:
	kind = new_kind
	position = local_pos
	move_phase = phase
	is_shattered = false
	visible = true
	set_deferred("monitoring", true)

	var mat := StandardMaterial3D.new()
	var box := BoxShape3D.new()
	var mesh := BoxMesh.new()

	match kind:
		Kind.LOW_BARRIER:
			mesh.size = Vector3(1.85, 0.9, 0.55)
			box.size = Vector3(1.65, 0.85, 0.5)
			_mesh_node.position = Vector3(0, 0.45, 0)
			_shape_node.position = Vector3(0, 0.45, 0)
			mat.albedo_color = Color("#FF5252")
			mat.emission_enabled = true
			mat.emission = Color("#FF1744")
			mat.emission_energy_multiplier = 0.35
		Kind.HIGH_OVERHEAD:
			mesh.size = Vector3(2.05, 1.3, 0.6)
			box.size = Vector3(1.85, 1.25, 0.5)
			_mesh_node.position = Vector3(0, 1.65, 0)
			_shape_node.position = Vector3(0, 1.65, 0)
			mat.albedo_color = Color("#FF9100")
			mat.emission_enabled = true
			mat.emission = Color("#FF6D00")
			mat.emission_energy_multiplier = 0.35
		Kind.FULL_BLOCK:
			mesh.size = Vector3(1.9, 2.3, 1.2)
			box.size = Vector3(1.7, 2.2, 1.05)
			_mesh_node.position = Vector3(0, 1.15, 0)
			_shape_node.position = Vector3(0, 1.15, 0)
			mat.albedo_color = Color("#5E35B1")
			mat.emission_enabled = true
			mat.emission = Color("#7C4DFF")
			mat.emission_energy_multiplier = 0.25
		Kind.MOVING_DRONE:
			mesh.size = Vector3(1.4, 1.1, 1.1)
			box.size = Vector3(1.25, 1.0, 0.95)
			_mesh_node.position = Vector3(0, 0.85, 0)
			_shape_node.position = Vector3(0, 0.85, 0)
			mat.albedo_color = Color("#EC407A")
			mat.emission_enabled = true
			mat.emission = Color("#FF4081")
			mat.emission_energy_multiplier = 0.6
		Kind.FINISH_GATE:
			mesh.size = Vector3(8.2, 0.35, 0.8)
			box.size = Vector3(8.2, 4.0, 1.2)
			_mesh_node.position = Vector3(0, 3.2, 0)
			_shape_node.position = Vector3(0, 1.8, 0)
			mat.albedo_color = Color("#00E676")
			mat.emission_enabled = true
			mat.emission = Color("#00E676")
			mat.emission_energy_multiplier = 1.0

	_mesh_node.mesh = mesh
	_mesh_node.material_override = mat
	_shape_node.shape = box

func _process(delta: float) -> void:
	if not visible or is_shattered:
		return
	if kind == Kind.MOVING_DRONE:
		move_phase += delta * move_speed
		position.x = sin(move_phase) * 2.4

func shatter() -> void:
	is_shattered = true
	visible = false
	set_deferred("monitoring", false)

func _on_body_entered(body: Node3D) -> void:
	if is_shattered or not visible:
		return
	if body is PlayerController:
		if kind == Kind.FINISH_GATE:
			var level_session := get_tree().get_first_node_in_group("level_session")
			if level_session != null and level_session.has_method("on_finish_line_reached"):
				level_session.on_finish_line_reached()
		else:
			(body as PlayerController).on_obstacle_collision(self)
