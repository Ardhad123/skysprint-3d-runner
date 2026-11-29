extends Control
## 8. Skins Screen: 5 rarities, live 3D SubViewport preview, remote catalog support, purchase & equip.

var _preview_rig: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Skins & 3D Preview", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	# Live 3D Character Preview Viewport
	var vp_container := SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(0, 240)
	vp_container.stretch = true
	content.add_child(vp_container)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(420, 240)
	vp_container.add_child(vp)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.35, 3.2)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0), Vector3.UP)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 25, 0)
	vp.add_child(light)

	var anchor := Node3D.new()
	vp.add_child(anchor)
	_preview_rig = CharacterRigBuilder.build_rig(anchor)
	var ap: AnimationPlayer = _preview_rig["anim_player"]
	ap.play("preview")

	var equipped_id := str(EconomyClient.inventory.get("equippedSkin", "sky_runner"))
	SkinApplier.apply_skin(_preview_rig, EconomyClient.get_skin_definition(equipped_id))

	var owned: Array = EconomyClient.inventory.get("ownedSkins", ["sky_runner"])
	for skin in EconomyClient.skin_catalog:
		var sid := str(skin.get("id", ""))
		var is_owned := sid in owned
		var is_equipped := sid == equipped_id
		var desc := "[%s] %s\nPrice: %d %s" % [str(skin.get("rarity", "Common")), str(skin.get("description", "")), int(skin.get("price", 0)), str(skin.get("currency", "coins"))]
		var card := UITheme.make_card(content, str(skin.get("name", sid)), desc)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)
		row.add_child(UITheme.make_primary_button("Preview", func(): SkinApplier.apply_skin(_preview_rig, skin)))
		if is_equipped:
			var eq_btn := UITheme.make_primary_button("EQUIPPED", func(): pass)
			eq_btn.disabled = true
			row.add_child(eq_btn)
		elif is_owned:
			row.add_child(UITheme.make_primary_button("Equip", func(): _on_equip(sid)))
		else:
			row.add_child(UITheme.make_primary_button("Unlock", func(): _on_buy_skin(sid)))

func _on_equip(sid: String) -> void:
	var res := await EconomyClient.equip_skin(sid)
	if res.get("ok", false):
		SceneRouter.notify("Skin equipped!", "ok")
		SceneRouter.navigate("skins", {}, false)
	else:
		SceneRouter.notify(str(res.get("message", "Equip failed")), "error")

func _on_buy_skin(sid: String) -> void:
	var res := await EconomyClient.purchase_shop_item("skin_" + sid)
	if res.get("ok", false):
		SceneRouter.notify("Skin unlocked!", "ok")
		SceneRouter.navigate("skins", {}, false)
	else:
		SceneRouter.notify(str(res.get("message", "Unlock failed")), "error")
