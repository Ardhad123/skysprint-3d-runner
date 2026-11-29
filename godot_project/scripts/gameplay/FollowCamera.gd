class_name FollowCamera
extends Camera3D
## Smooth third-person portrait follow camera with boost FOV and impact shake.

@export var target_path: NodePath
var target: Node3D
var offset := Vector3(0.0, 4.4, 7.2)
var look_ahead := Vector3(0.0, 1.3, -6.5)
var base_fov := 62.0
var boost_fov := 76.0
var shake_strength: float = 0.0

func set_target(node: Node3D) -> void:
	target = node

func trigger_shake(amount: float = 0.35) -> void:
	shake_strength = maxf(shake_strength, amount)

func _process(delta: float) -> void:
	if target == null and target_path != NodePath(""):
		target = get_node_or_null(target_path)
	if target == null:
		return

	var desired_pos := Vector3(target.global_position.x * 0.45, target.global_position.y + offset.y, target.global_position.z + offset.z)
	global_position = global_position.lerp(desired_pos, clampf(delta * 10.0, 0.0, 1.0))

	if shake_strength > 0.01:
		global_position += Vector3(randf_range(-shake_strength, shake_strength), randf_range(-shake_strength, shake_strength), 0.0)
		shake_strength = lerpf(shake_strength, 0.0, clampf(delta * 9.0, 0.0, 1.0))

	var look_point := Vector3(target.global_position.x * 0.35, target.global_position.y + look_ahead.y, target.global_position.z + look_ahead.z)
	look_at(look_point, Vector3.UP)

	var is_boosting := false
	if target is PlayerController:
		is_boosting = (target as PlayerController).boost_timer > 0.0
	fov = lerpf(fov, boost_fov if is_boosting else base_fov, clampf(delta * 6.0, 0.0, 1.0))
