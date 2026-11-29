class_name CharacterRigBuilder
extends RefCounted
## Builds a stylized 3D cartoon runner rig and generates all 10 required AnimationPlayer clips.

static func build_rig(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CharacterRig"
	parent.add_child(root)

	var primary_mat := StandardMaterial3D.new()
	primary_mat.albedo_color = Color("#1E88E5")
	primary_mat.roughness = 0.35
	primary_mat.metallic = 0.15

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color("#00E5FF")
	accent_mat.emission_enabled = true
	accent_mat.emission = Color("#00E5FF")
	accent_mat.emission_energy_multiplier = 0.65
	accent_mat.roughness = 0.25

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color("#FFD54F")
	visor_mat.emission_enabled = true
	visor_mat.emission = Color("#FFD54F")
	visor_mat.emission_energy_multiplier = 0.45
	visor_mat.roughness = 0.15

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color("#1E293B")
	dark_mat.roughness = 0.6

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	# Torso
	var torso := _make_mesh("Torso", CapsuleMesh.new(), primary_mat, Vector3(0, 1.05, 0))
	(torso.mesh as CapsuleMesh).radius = 0.28
	(torso.mesh as CapsuleMesh).height = 0.85
	body_pivot.add_child(torso)

	# Jetpack / Backpack accent
	var pack := _make_mesh("Backpack", BoxMesh.new(), accent_mat, Vector3(0, 1.08, 0.28))
	(pack.mesh as BoxMesh).size = Vector3(0.36, 0.42, 0.20)
	body_pivot.add_child(pack)

	# Head
	var head := _make_mesh("Head", SphereMesh.new(), primary_mat, Vector3(0, 1.66, 0))
	(head.mesh as SphereMesh).radius = 0.27
	(head.mesh as SphereMesh).height = 0.54
	body_pivot.add_child(head)

	# Stylized Visor (facing -Z forward)
	var visor := _make_mesh("Visor", BoxMesh.new(), visor_mat, Vector3(0, 1.68, -0.22))
	(visor.mesh as BoxMesh).size = Vector3(0.38, 0.16, 0.14)
	body_pivot.add_child(visor)

	# Arms
	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(-0.36, 1.32, 0)
	body_pivot.add_child(arm_l)
	var arm_l_mesh := _make_mesh("ArmLMesh", CapsuleMesh.new(), accent_mat, Vector3(0, -0.22, 0))
	(arm_l_mesh.mesh as CapsuleMesh).radius = 0.09
	(arm_l_mesh.mesh as CapsuleMesh).height = 0.52
	arm_l.add_child(arm_l_mesh)

	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(0.36, 1.32, 0)
	body_pivot.add_child(arm_r)
	var arm_r_mesh := _make_mesh("ArmRMesh", CapsuleMesh.new(), accent_mat, Vector3(0, -0.22, 0))
	(arm_r_mesh.mesh as CapsuleMesh).radius = 0.09
	(arm_r_mesh.mesh as CapsuleMesh).height = 0.52
	arm_r.add_child(arm_r_mesh)

	# Legs
	var leg_l := Node3D.new()
	leg_l.name = "LegL"
	leg_l.position = Vector3(-0.15, 0.66, 0)
	body_pivot.add_child(leg_l)
	var leg_l_mesh := _make_mesh("LegLMesh", CapsuleMesh.new(), dark_mat, Vector3(0, -0.32, 0))
	(leg_l_mesh.mesh as CapsuleMesh).radius = 0.11
	(leg_l_mesh.mesh as CapsuleMesh).height = 0.66
	leg_l.add_child(leg_l_mesh)

	var leg_r := Node3D.new()
	leg_r.name = "LegR"
	leg_r.position = Vector3(0.15, 0.66, 0)
	body_pivot.add_child(leg_r)
	var leg_r_mesh := _make_mesh("LegRMesh", CapsuleMesh.new(), dark_mat, Vector3(0, -0.32, 0))
	(leg_r_mesh.mesh as CapsuleMesh).radius = 0.11
	(leg_r_mesh.mesh as CapsuleMesh).height = 0.66
	leg_r.add_child(leg_r_mesh)

	# Energy Shield VFX Bubble
	var shield_mat := StandardMaterial3D.new()
	shield_mat.albedo_color = Color(0.1, 0.85, 1.0, 0.25)
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.emission_enabled = true
	shield_mat.emission = Color(0.2, 0.9, 1.0)
	shield_mat.emission_energy_multiplier = 0.9
	var shield := _make_mesh("ShieldBubble", SphereMesh.new(), shield_mat, Vector3(0, 1.0, 0))
	(shield.mesh as SphereMesh).radius = 1.1
	(shield.mesh as SphereMesh).height = 2.2
	shield.visible = false
	root.add_child(shield)

	var anim_player := AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	root.add_child(anim_player)
	_build_animations(anim_player)

	return {
		"root": root,
		"body_pivot": body_pivot,
		"anim_player": anim_player,
		"shield_bubble": shield,
		"primary_mat": primary_mat,
		"accent_mat": accent_mat,
		"visor_mat": visor_mat
	}

static func _make_mesh(node_name: String, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi

static func _build_animations(anim_player: AnimationPlayer) -> void:
	var lib := AnimationLibrary.new()

	# 1. idle
	var idle := _make_anim(1.2, true)
	_add_vec3_track(idle, "BodyPivot:position", [[0.0, Vector3(0, 0, 0)], [0.6, Vector3(0, 0.05, 0)], [1.2, Vector3(0, 0, 0)]])
	_add_vec3_track(idle, "BodyPivot:rotation", [[0.0, Vector3.ZERO]])
	_add_vec3_track(idle, "BodyPivot/ArmL:rotation", [[0.0, Vector3(0, 0, 0.12)]])
	_add_vec3_track(idle, "BodyPivot/ArmR:rotation", [[0.0, Vector3(0, 0, -0.12)]])
	_add_vec3_track(idle, "BodyPivot/LegL:rotation", [[0.0, Vector3.ZERO]])
	_add_vec3_track(idle, "BodyPivot/LegR:rotation", [[0.0, Vector3.ZERO]])
	lib.add_animation("idle", idle)

	# 2. running
	var run := _make_anim(0.48, true)
	_add_vec3_track(run, "BodyPivot:position", [[0.0, Vector3(0, 0.0, 0)], [0.12, Vector3(0, 0.09, 0)], [0.24, Vector3(0, 0.0, 0)], [0.36, Vector3(0, 0.09, 0)], [0.48, Vector3(0, 0.0, 0)]])
	_add_vec3_track(run, "BodyPivot:rotation", [[0.0, Vector3(0.16, 0, 0)]])
	_add_vec3_track(run, "BodyPivot/LegL:rotation", [[0.0, Vector3(0.85, 0, 0)], [0.24, Vector3(-0.85, 0, 0)], [0.48, Vector3(0.85, 0, 0)]])
	_add_vec3_track(run, "BodyPivot/LegR:rotation", [[0.0, Vector3(-0.85, 0, 0)], [0.24, Vector3(0.85, 0, 0)], [0.48, Vector3(-0.85, 0, 0)]])
	_add_vec3_track(run, "BodyPivot/ArmL:rotation", [[0.0, Vector3(-0.75, 0, 0.1)], [0.24, Vector3(0.75, 0, 0.1)], [0.48, Vector3(-0.75, 0, 0.1)]])
	_add_vec3_track(run, "BodyPivot/ArmR:rotation", [[0.0, Vector3(0.75, 0, -0.1)], [0.24, Vector3(-0.75, 0, -0.1)], [0.48, Vector3(0.75, 0, -0.1)]])
	lib.add_animation("running", run)

	# 3. jump_start
	var jump_start := _make_anim(0.16, false)
	_add_vec3_track(jump_start, "BodyPivot:position", [[0.0, Vector3(0, -0.12, 0)], [0.16, Vector3(0, 0.08, 0)]])
	_add_vec3_track(jump_start, "BodyPivot:rotation", [[0.0, Vector3(-0.1, 0, 0)], [0.16, Vector3(0.15, 0, 0)]])
	_add_vec3_track(jump_start, "BodyPivot/ArmL:rotation", [[0.0, Vector3(0.4, 0, 0.2)], [0.16, Vector3(-2.1, 0, 0.3)]])
	_add_vec3_track(jump_start, "BodyPivot/ArmR:rotation", [[0.0, Vector3(0.4, 0, -0.2)], [0.16, Vector3(-2.1, 0, -0.3)]])
	lib.add_animation("jump_start", jump_start)

	# 4. jump_loop
	var jump_loop := _make_anim(0.4, true)
	_add_vec3_track(jump_loop, "BodyPivot:rotation", [[0.0, Vector3(0.12, 0, 0)]])
	_add_vec3_track(jump_loop, "BodyPivot/ArmL:rotation", [[0.0, Vector3(-2.0, 0, 0.35)]])
	_add_vec3_track(jump_loop, "BodyPivot/ArmR:rotation", [[0.0, Vector3(-2.0, 0, -0.35)]])
	_add_vec3_track(jump_loop, "BodyPivot/LegL:rotation", [[0.0, Vector3(0.55, 0, 0)]])
	_add_vec3_track(jump_loop, "BodyPivot/LegR:rotation", [[0.0, Vector3(-0.35, 0, 0)]])
	lib.add_animation("jump_loop", jump_loop)

	# 5. landing
	var landing := _make_anim(0.15, false)
	_add_vec3_track(landing, "BodyPivot:position", [[0.0, Vector3(0, -0.18, 0)], [0.15, Vector3.ZERO]])
	_add_vec3_track(landing, "BodyPivot:rotation", [[0.0, Vector3(0.22, 0, 0)], [0.15, Vector3(0.16, 0, 0)]])
	lib.add_animation("landing", landing)

	# 6. sliding
	var sliding := _make_anim(0.3, true)
	_add_vec3_track(sliding, "BodyPivot:position", [[0.0, Vector3(0, -0.45, 0)]])
	_add_vec3_track(sliding, "BodyPivot:rotation", [[0.0, Vector3(-1.12, 0, 0)]])
	_add_vec3_track(sliding, "BodyPivot/LegL:rotation", [[0.0, Vector3(-0.2, 0, 0)]])
	_add_vec3_track(sliding, "BodyPivot/LegR:rotation", [[0.0, Vector3(0.25, 0, 0)]])
	lib.add_animation("sliding", sliding)

	# 7. falling
	var falling := _make_anim(0.6, false)
	_add_vec3_track(falling, "BodyPivot:position", [[0.0, Vector3.ZERO], [0.6, Vector3(0, -0.45, 0.3)]])
	_add_vec3_track(falling, "BodyPivot:rotation", [[0.0, Vector3.ZERO], [0.6, Vector3(-1.45, 0.4, 0.2)]])
	lib.add_animation("falling", falling)

	# 8. hit
	var hit := _make_anim(0.35, false)
	_add_vec3_track(hit, "BodyPivot:position", [[0.0, Vector3(0, 0, 0.25)], [0.35, Vector3.ZERO]])
	_add_vec3_track(hit, "BodyPivot:rotation", [[0.0, Vector3(-0.38, 0, 0.18)], [0.35, Vector3.ZERO]])
	lib.add_animation("hit", hit)

	# 9. victory
	var victory := _make_anim(1.0, true)
	_add_vec3_track(victory, "BodyPivot:position", [[0.0, Vector3.ZERO], [0.5, Vector3(0, 0.28, 0)], [1.0, Vector3.ZERO]])
	_add_vec3_track(victory, "BodyPivot:rotation", [[0.0, Vector3(0, 0, 0)], [1.0, Vector3(0, TAU, 0)]])
	_add_vec3_track(victory, "BodyPivot/ArmL:rotation", [[0.0, Vector3(-2.6, 0, 0.4)]])
	_add_vec3_track(victory, "BodyPivot/ArmR:rotation", [[0.0, Vector3(-2.6, 0, -0.4)]])
	lib.add_animation("victory", victory)

	# 10. preview
	var preview := _make_anim(3.0, true)
	_add_vec3_track(preview, "BodyPivot:position", [[0.0, Vector3.ZERO], [1.5, Vector3(0, 0.06, 0)], [3.0, Vector3.ZERO]])
	_add_vec3_track(preview, "BodyPivot:rotation", [[0.0, Vector3(0, 0, 0)], [3.0, Vector3(0, TAU, 0)]])
	lib.add_animation("preview", preview)

	anim_player.add_animation_library("", lib)

static func _make_anim(len_sec: float, looping: bool) -> Animation:
	var a := Animation.new()
	a.length = len_sec
	a.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	return a

static func _add_vec3_track(anim: Animation, path: String, keys: Array) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, path)
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_LINEAR)
	for k in keys:
		anim.track_insert_key(idx, float(k[0]), k[1])
