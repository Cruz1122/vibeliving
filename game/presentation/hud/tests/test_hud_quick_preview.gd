extends SceneTree
## Headless test for the 3D previews of the quick access slots (team decision of 1/12).
## Each occupied slot shows a slowly spinning model in its own small SubViewport;
## without a model it keeps the drawn icon (docs/contracts/presentation_hud.md).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_quick_preview.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/hud/hud_playground.tscn")
const SLOT_IDS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin"]
const PLAYGROUND_MODELS: Dictionary[StringName, String] = {
	&"phone": "products/phone_tier1.glb",
	&"vaper": "products/vape_tier1.glb",
	&"papas": "products/potato_chips.glb",
	&"speedmin": "products/speedmin.glb",
}

var _failures: int = 0


func _initialize() -> void:
	await _test_empty_slots_render_nothing()
	await _test_mesh_preview()
	await _test_scene_preview_and_errors()
	await _test_framing_any_scale()
	await _test_flat_model_stands_up()
	await _test_flat_furniture_keeps_authored_orientation()
	await _test_light_keeps_colors()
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
	var preview: Control = slot.get_node("Shape/Preview")
	_check(preview.visible and not _icon(hud, &"papas").visible, "the model replaces the drawn icon")
	_check(preview.texture != null, "the preview shows the viewport texture")
	_check(slot.get_number_text() == "3" and slot.get_count_text() == "x3" and slot.get_name_text() == "Papas", "number, units and name stay")
	_check(slot.is_selected() and slot.get_outline_color().a == 1.0, "the selection rim stays")
	_check(Rect2(Vector2.ZERO, slot.get_shape_node().size).encloses(preview.get_rect()), "the model stays inside the figure")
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
	early.set_slot_preview(&"speedmin", BoxMesh.new())
	root.add_child(early)
	await process_frame
	_check(early.has_slot_preview(&"speedmin") and not _icon(early, &"speedmin").visible, "a model set before ready is shown")
	early.free()


## A model at x10 scale far from its origin and a tiny one both end up centered, the
## same size, and inside the camera for any spin (bounding sphere within the frame).
func _test_framing_any_scale() -> void:
	var hud: Control = await _make_hud()
	var radii: Array[float] = []
	var cases: Dictionary[String, PackedScene] = {
		"x10": _scene_with(_cylinder_mesh(8.6, 32.7), Vector3(50.0, 16.0, -20.0)),
		"tiny": _scene_with(_box_mesh(Vector3(0.002, 0.004, 0.0005)), Vector3(0.001, 0.5, 0.0)),
	}
	for label in cases:
		hud.set_slot_preview(&"speedmin", cases[label])
		await process_frame
		var slot: Node = _slot(hud, &"speedmin")
		var bounds: AABB = slot.get_preview_model_bounds()
		var camera: Camera3D = hud.find_children("*", "Camera3D", true, false)[0]
		var radius: float = bounds.size.length() * 0.5
		var half_frame: float = camera.size * 0.5
		_check(bounds.get_center().length() < radius * 0.001, "%s: centered on the pivot (%s)" % [label, bounds.get_center()])
		_check(radius <= half_frame, "%s: fits the frame at any spin (radius %.3f, half frame %.3f)" % [label, radius, half_frame])
		_check(radius >= half_frame * 0.8, "%s: fills the frame with only a margin (radius %.3f, half frame %.3f)" % [label, radius, half_frame])
		var depth: float = (-camera.global_position).dot(-camera.global_transform.basis.z)
		_check(camera.near < depth - radius and camera.far > depth + radius, "%s: not clipped by the near or far plane" % label)
		radii.append(radius)
		_check(not slot.is_selected() and slot.size.y <= 188.5, "%s: the preview does not grow the slot (%s)" % [label, slot.size])
	_check(is_equal_approx(radii[0], radii[1]), "both models are shown the same size (%s)" % [radii])
	hud.free()


## A model lying flat (a bag of chips with its print facing up) is stood up so the print
## faces the camera; a standing model (a phone, screen on +Z) keeps its orientation.
## Every new model starts facing the camera.
func _test_flat_model_stands_up() -> void:
	var hud: Control = await _make_hud()
	hud.configure_quick_slot(&"papas", "Papas", HudIcon.Kind.PAPAS, true)
	var slot: Node = _slot(hud, &"papas")
	hud.set_slot_preview(&"papas", _scene_with(_box_mesh(Vector3(2.29, 1.85, 3.65)), Vector3.ZERO))
	await process_frame
	var size: Vector3 = slot.get_preview_model_bounds().size
	_check(size.y > size.x and size.x > size.z, "the flat bag stands up, print to the camera (%s)" % size)
	await create_timer(0.2).timeout
	hud.set_slot_preview(&"papas", _scene_with(_box_mesh(Vector3(0.068, 0.136, 0.016)), Vector3.ZERO))
	await process_frame
	size = slot.get_preview_model_bounds().size
	_check(size.y > size.x and size.x > size.z, "the phone keeps its screen on +Z (%s)" % size)
	_check(is_zero_approx(slot.get_preview_spin()), "a new model starts facing the camera (spin %.3f)" % slot.get_preview_spin())
	hud.free()


func _test_flat_furniture_keeps_authored_orientation() -> void:
	var hud: Control = await _make_hud()
	hud.configure_quick_slot(&"papas", "Mesa", HudIcon.Kind.FURNITURE, false)
	hud.set_slot_preview(&"papas", _scene_with(_box_mesh(Vector3(2.29, 1.85, 3.65)), Vector3.ZERO))
	await process_frame
	var size: Vector3 = _slot(hud, &"papas").get_preview_model_bounds().size
	_check(size.y < size.x and size.y < size.z,
		"a flat furniture preview keeps its authored orientation (%s)" % size)
	hud.free()


## The light of the preview shows the albedo of the model as it is: a face turned to
## the camera gets about 1x its color (not burnt, not darkened), with a linear tonemap
## and soft highlights so glossy screens do not turn white.
func _test_light_keeps_colors() -> void:
	var hud: Control = await _make_hud()
	hud.set_slot_preview(&"speedmin", BoxMesh.new())
	await process_frame
	var camera: Camera3D = hud.find_children("*", "Camera3D", true, false)[0]
	var environment: Environment = camera.environment
	_check(environment.tonemap_mode == Environment.TONE_MAPPER_LINEAR and is_equal_approx(environment.tonemap_exposure, 1.0), "linear tonemap, exposure 1")
	var lights: Array[Node] = hud.find_children("*", "DirectionalLight3D", true, false)
	var normal: Vector3 = camera.global_transform.basis.z  # a face looking at the camera
	var light_sum: float = environment.ambient_light_energy * environment.ambient_light_color.get_luminance()
	for node in lights:
		var light: DirectionalLight3D = node
		var to_light: Vector3 = light.global_transform.basis.z
		light_sum += light.light_energy * light.light_color.get_luminance() * maxf(normal.dot(to_light), 0.0)
		_check(light.light_specular <= 0.5, "soft highlights (specular %.2f)" % light.light_specular)
	_check(light_sum > 0.85 and light_sum < 1.1, "a front face gets about its own color (%.2f)" % light_sum)
	hud.free()


func _scene_with(mesh: Mesh, offset: Vector3) -> PackedScene:
	var model := Node3D.new()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = offset
	model.add_child(instance)
	instance.owner = model
	var scene := PackedScene.new()
	scene.pack(model)
	model.free()
	return scene


func _box_mesh(box_size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return mesh


func _cylinder_mesh(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh


func _test_spin_and_reduce_motion() -> void:
	var hud: Control = await _make_hud()
	hud.set_slot_preview(&"phone", BoxMesh.new())
	hud.set_slot_preview(&"vaper", BoxMesh.new())
	hud.set_selected_quick_slot(&"phone")
	var slot: Node = _slot(hud, &"phone")
	var start: float = slot.get_preview_spin()
	await create_timer(0.3).timeout
	var turned: float = slot.get_preview_spin() - start
	_check(turned > 0.0, "the selected model spins")
	_check(is_zero_approx(_slot(hud, &"vaper").get_preview_spin()), "a slot that is not selected stays still (A12-003)")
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
	_check(viewport.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], "an unselected preview is drawn once, not every frame")
	hud.set_selected_quick_slot(&"vaper")
	var slot: Node = _slot(hud, &"vaper")
	hud.set_quick_access_visible(false)
	_check(not (viewport.get_parent() as Control).is_visible_in_tree(), "hiding the quick access hides the preview's slot")
	var hidden_spin: float = slot.get_preview_spin()
	await create_timer(0.3).timeout
	_check(is_equal_approx(slot.get_preview_spin(), hidden_spin), "a hidden quick access does not turn its preview")
	hud.free()


func _test_playground() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var hud: Control = playground.get_node("Hud")
	for slot_id in SLOT_IDS:
		_check(hud.has_slot_preview(slot_id), "the playground puts a placeholder model on %s" % slot_id)
	for slot_id in PLAYGROUND_MODELS:
		var model: Resource = _slot(hud, slot_id).get_preview_model()
		_check(model is PackedScene and model.resource_path.ends_with(PLAYGROUND_MODELS[slot_id]), "the playground injects %s on %s (%s)" % [PLAYGROUND_MODELS[slot_id], slot_id, model])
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
	return _slot(hud, slot_id).get_node("Shape/Icon")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
