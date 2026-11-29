class_name SkinApplier
extends RefCounted
## Applies remote-configured or built-in skin palettes to a CharacterRigBuilder rig dictionary.

static func apply_skin(rig: Dictionary, skin_def: Dictionary) -> void:
	if rig.is_empty():
		return
	var primary_hex := str(skin_def.get("primaryColor", "#1E88E5"))
	var accent_hex := str(skin_def.get("accentColor", "#00E5FF"))
	var visor_hex := str(skin_def.get("visorColor", "#FFD54F"))

	var primary_mat: StandardMaterial3D = rig.get("primary_mat")
	var accent_mat: StandardMaterial3D = rig.get("accent_mat")
	var visor_mat: StandardMaterial3D = rig.get("visor_mat")

	if primary_mat != null:
		primary_mat.albedo_color = Color(primary_hex)
	if accent_mat != null:
		var ac := Color(accent_hex)
		accent_mat.albedo_color = ac
		accent_mat.emission = ac
	if visor_mat != null:
		var vc := Color(visor_hex)
		visor_mat.albedo_color = vc
		visor_mat.emission = vc
