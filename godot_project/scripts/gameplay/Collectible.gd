class_name Collectible
extends Area3D
## Rotating 3D coins and power-ups with magnetic attraction support.

enum Kind {
	COIN,
	COIN_MAGNET,
	SHIELD,
	DOUBLE_COINS,
	TEMPORARY_BOOST,
	SCORE_BOOSTER
}

var kind: int = Kind.COIN
var collected: bool = false
var _mesh_node: MeshInstance3D
var _shape_node: CollisionShape3D
var _player_ref: PlayerController = null

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)

	_mesh_node = MeshInstance3D.new()
	_mesh_node.mesh = SphereMesh.new()
	add_child(_mesh_node)
	_shape_node = CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.6
	_shape_node.shape = sphere
	add_child(_shape_node)

func configure(new_kind: int, local_pos: Vector3) -> void:
	kind = new_kind
	position = local_pos
	collected = false
	visible = true
	set_deferred("monitoring", true)

	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true

	if kind == Kind.COIN:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 0.10
		_mesh_node.mesh = cyl
		_mesh_node.rotation_degrees = Vector3(90, 0, 0)
		mat.albedo_color = Color("#FFD54F")
		mat.emission = Color("#FFB300")
		mat.emission_energy_multiplier = 0.65
		mat.metallic = 0.65
		mat.roughness = 0.2
	else:
		var oct := SphereMesh.new()
		oct.radius = 0.42
		oct.height = 0.84
		_mesh_node.mesh = oct
		_mesh_node.rotation_degrees = Vector3.ZERO
		var col := _color_for_powerup(kind)
		mat.albedo_color = col
		mat.emission = col
		mat.emission_energy_multiplier = 1.0

	_mesh_node.material_override = mat

func _color_for_powerup(k: int) -> Color:
	match k:
		Kind.COIN_MAGNET: return Color("#FF5252")
		Kind.SHIELD: return Color("#00E5FF")
		Kind.DOUBLE_COINS: return Color("#FFD740")
		Kind.TEMPORARY_BOOST: return Color("#00E676")
		Kind.SCORE_BOOSTER: return Color("#E040FB")
		_: return Color("#FFD54F")

func _process(delta: float) -> void:
	if not visible or collected:
		return
	rotate_y(delta * 3.0)
	if kind == Kind.COIN:
		if _player_ref == null:
			_player_ref = get_tree().get_first_node_in_group("player") as PlayerController
		if _player_ref != null and _player_ref.magnet_timer > 0.0 and _player_ref.is_running:
			var dist := global_position.distance_to(_player_ref.global_position + Vector3(0, 1.0, 0))
			if dist < 11.0:
				global_position = global_position.move_toward(_player_ref.global_position + Vector3(0, 1.0, 0), delta * 26.0)

func _on_body_entered(body: Node3D) -> void:
	if collected or not visible:
		return
	if body is PlayerController:
		collected = true
		visible = false
		set_deferred("monitoring", false)
		var p := body as PlayerController
		match kind:
			Kind.COIN:
				p.on_coin_collected(1)
			Kind.COIN_MAGNET:
				p.activate_powerup("coin_magnet")
			Kind.SHIELD:
				p.activate_powerup("shield")
			Kind.DOUBLE_COINS:
				p.activate_powerup("double_coins")
			Kind.TEMPORARY_BOOST:
				p.activate_powerup("temporary_boost")
			Kind.SCORE_BOOSTER:
				p.activate_powerup("score_booster")
