extends SceneTree
## Headless test for the 3D previews of the quick access slots (team decision of 1/12).
## Each occupied slot shows a slowly spinning model in its own small SubViewport;
## without a model it keeps the drawn icon (docs/contracts/presentation_hud.md).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_quick_preview.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/hud/hud_playground.tscn")
const SLOT_IDS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin", &"human"]

var _failures: int = 0


func _initialize() -> void:
	await _test_empty_slots_render_nothing()
	await _test_mesh_preview()
	await _test_scene_preview_and_errors()
	await _test_spin_and_reduce_motion()
	await _test_hidden_quick_access_stops_rendering()
	await _test_playground()
	if _failures == 0:
		print("PASS test_hud_quick_preview")
	quit(1 if _failures > 0 else 0)


func _test_empty_slots_render_nothing() -> void:
	var hud: Control = await _make_hud()
	_check(hud.find_children("*", "SubViewport", true, false).is_empty(), "no SubViewport while no slot has a model")
	for slot_id in SLOT_IDS:
		_check(not hud.has_slot_preview(slot_id), "%s has no preview at start" % slot_id)
		_check(_icon(hud, slot_id).visible, "%s shows its drawn icon at start" % slot_id)
	hud.free()


func _test_mesh_preview() -> void:
	var hud: Control = await _make_hud()
	hud.set_quick_slot_count(&"papas", 3)
	hud.set_selected_quick_slot(&"papas")
	hud.set_slot_preview(&"papas", BoxMesh.new())
	await process_frame
	var slot: Node = _slot(hud, &"papas")
	_check(hud.has_slot_preview(&"papas"), "the slot has a preview")
	var viewports: Array[Node] = hud.find_children("*", "SubViewport", true, false)
	_check(viewports.size() == 1, "only the occupied slot renders (%d viewports)" % viewports.size())
	var viewport: SubViewport = viewports[0] if not viewports.is_empty() else null
	if viewport != null:
		_check(viewport.own_world_3d, "the preview has its own 3D world")
		_check(viewport.transparent_bg, "the preview background is transparent")
		_check(viewport.size.x <= 128 and viewport.size.y <= 128, "the SubViewport is small (%s)" % viewport.size)
		_check(viewport.size.x == hud.style.quick_preview_resolution, "the resolution comes from the style")
		_check(not viewport.find_children("*", "Camera3D", true, false).is_empty(), "the preview has its own camera")
		_check(not viewport.find_children("*", "Light3D", true, false).is_empty(), "the preview has its own light")
		_check(not viewport.find_children("*", "MeshInstance3D", true, false).is_empty(), "the model is inside the preview")
	var preview: Control = slot.get_node("List/Preview")
	_check(preview.visible and not _icon(hud, &"papas").visible, "the model replaces the drawn icon")
	_check(preview.texture != null, "the preview shows the viewport texture")
	_check(slot.get_number_text() == "3" and slot.get_count_text() == "x3" and slot.get_name_text() == "Papas", "number, units and name stay")
	_check(slot.is_selected() and slot.is_marker_visible(), "the selection marker stays (not only color)")
	hud.set_quick_slot_count(&"papas", 0)
	_check(preview.modulate.a < 1.0, "an empty consumable dims its model too")
	for other in SLOT_IDS:
		if other != &"papas":
			_check(_icon(hud, other).visible and not hud.has_slot_preview(other), "%s keeps its icon" % other)

	hud.set_slot_preview(&"papas", null)
	await process_frame
	_check(not hud.has_slot_preview(&"papas") and _icon(hud, &"papas").visible and not preview.visible, "clearing the model brings the icon back")
	_check(hud.find_children("*", "SubViewport", true, false).is_empty(), "clearing the model frees its SubViewport")
	hud.free()


func _test_scene_preview_and_errors() -> void:
	var hud: Control = await _make_hud()
	var model := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = CylinderMesh.new()
	mesh.position = Vector3(5, 3, 0)  # off center: the preview frames it anyway
	model.add_child(mesh)
	mesh.owner = model
	var scene := PackedScene.new()
	scene.pack(model)
	model.free()
	hud.set_slot_preview(&"speedmin", scene)
	await process_frame
	_check(hud.has_slot_preview(&"speedmin"), "a PackedScene works as a model")
	var slot: Node = _slot(hud, &"speedmin")
	var center: Vector3 = slot.get_preview_model_center()
	_check(center.length() < 0.01, "the model is centered in its preview (%s)" % center)
	hud.set_slot_preview(&"speedmin", CylinderMesh.new())
	await process_frame
	_check(hud.find_children("*", "SubViewport", true, false).size() == 1, "replacing a model reuses the slot's viewport")

	var not_3d := PackedScene.new()
	var label := Label.new()
	not_3d.pack(label)
	label.free()
	hud.set_slot_preview(&"vaper", not_3d)
	_check(not hud.has_slot_preview(&"vaper") and _icon(hud, &"vaper").visible, "a scene that is not 3D is ignored")
	hud.set_slot_preview(&"vaper", GradientTexture1D.new())
	_check(not hud.has_slot_preview(&"vaper"), "a resource that is not a model is ignored")
	hud.set_slot_preview(&"sandwich", BoxMesh.new())
	_check(hud.find_children("*", "SubViewport", true, false).size() == 1, "an unknown slot is ignored")
	hud.free()

	var early: Control = HudScene.instantiate()
	early.set_slot_preview(&"human", BoxMesh.new())
	root.add_child(early)
	await process_frame
	_check(early.has_slot_preview(&"human") and not _icon(early, &"human").visible, "a model set before ready is shown")
	early.free()


func _test_spin_and_reduce_motion() -> void:
	var hud: Control = await _make_hud()
	hud.set_slot_preview(&"phone", BoxMesh.new())
	var slot: Node = _slot(hud, &"phone")
	var start: float = slot.get_preview_spin()
	await create_timer(0.3).timeout
	var turned: float = slot.get_preview_spin() - start
	_check(turned > 0.0, "the model spins")
	_check(turned < 0.3 * 1.5, "the model spins slowly (%.3f rad in 0.3 s)" % turned)
	hud.style.reduce_motion = true
	await process_frame
	var still: float = slot.get_preview_spin()
	await create_timer(0.2).timeout
	_check(is_equal_approx(slot.get_preview_spin(), still), "reduce_motion stops the spin")
	hud.free()


func _test_hidden_quick_access_stops_rendering() -> void:
	var hud: Control = await _make_hud()
	hud.set_slot_preview(&"vaper", CylinderMesh.new())
	await process_frame
	var viewport: SubViewport = hud.find_children("*", "SubViewport", true, false)[0]
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_WHEN_PARENT_VISIBLE, "the preview only renders while its slot is visible")
	hud.set_quick_access_visible(false)
	_check(not (viewport.get_parent() as Control).is_visible_in_tree(), "hiding the quick access hides the preview's slot")
	hud.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var hud: Control = playground.get_node("Hud")
	for slot_id in SLOT_IDS:
		_check(hud.has_slot_preview(slot_id), "the playground puts a placeholder model on %s" % slot_id)
	var toggle: CheckButton = playground.get_node("StatusControls/List/PreviewToggle")
	toggle.button_pressed = false
	for slot_id in SLOT_IDS:
		_check(not hud.has_slot_preview(slot_id) and _icon(hud, slot_id).visible, "turning the models off brings back the %s icon" % slot_id)
	var scale_slider: HSlider = playground.get_node("StatusControls/List/ScaleSlider")
	scale_slider.value = 0.6
	_check(is_equal_approx(hud.get_ui_scale(), 0.6), "the playground scale slider drives set_ui_scale")
	playground.free()


func _make_hud() -> Control:
	var hud: Control = HudScene.instantiate()
	hud.style = hud.style.duplicate()
	root.add_child(hud)
	await process_frame
	return hud


func _slot(hud: Control, slot_id: StringName) -> Node:
	return hud.get_node("QuickAccess").get_slot(slot_id)


func _icon(hud: Control, slot_id: StringName) -> Control:
	return _slot(hud, slot_id).get_node("List/Icon")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
