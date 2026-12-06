extends SceneTree
## The hands and held items are world meshes: they live in the host camera's
## World3D with no private light, environment or viewport, so the renderer
## lights and shadows them like any other mesh. Their materials carry the
## viewmodel projection (own FOV, squeezed depth) instead of a separate depth
## buffer. Rendered proof: res://tests/integration/capture_viewmodel_lighting.gd.
## Run: godot --headless --path . -s res://game/world/first_person/tests/test_viewmodel_lighting.gd

const VIEWMODEL_PATH := "res://game/world/first_person/viewmodel.tscn"
const PHONE_FOV := 40.0

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Camera3D.new()
	host.current = true
	root.add_child(host)
	host.position = Vector3(3.0, 1.6, -2.0)
	host.rotation = Vector3(-0.2, 0.7, 0.0)
	var viewmodel := (load(VIEWMODEL_PATH) as PackedScene).instantiate() as CanvasLayer
	host.add_child(viewmodel)
	await process_frame
	await process_frame

	_check(viewmodel.find_children("*", "Viewport", true, false).is_empty(),
		"no private viewport: the viewmodel draws in the world pass")
	_check(viewmodel.find_children("*", "Light3D", true, false).is_empty(),
		"no private light: only world lights reach the hands")
	_check(viewmodel.find_children("*", "WorldEnvironment", true, false).is_empty(),
		"no private environment competes with the world one")
	var camera: Camera3D = viewmodel.get_display_camera()
	_check(host.is_current() and not camera.is_current(), "the display camera never takes over rendering")

	var mount := viewmodel.get_node("Rig/ModelMount") as Node3D
	_check(mount.global_transform.is_equal_approx(host.global_transform),
		"the mount starts at the host camera pose")
	host.position += Vector3(-1.5, 0.2, 4.0)
	host.rotation.y += 1.1
	viewmodel._process(1.0 / 60.0)
	_check(mount.global_transform.is_equal_approx(host.global_transform),
		"the mount follows the moving host camera")

	for item: StringName in viewmodel.MODELS:
		viewmodel.equip(item)
		_audit_projection(viewmodel, item, camera.fov)
	var source := _first_material(viewmodel.MODELS[&"hands"].instantiate())
	_check(source != null and not source.use_fov_override,
		"the imported hand material is not mutated")

	camera.fov = PHONE_FOV
	viewmodel._process(1.0 / 60.0)
	_audit_projection(viewmodel, viewmodel.get_equipped_item(), PHONE_FOV)

	viewmodel.hide()
	_check(not mount.is_visible_in_tree(), "a hidden viewmodel leaves the world pass")
	viewmodel.show()
	_check(mount.is_visible_in_tree(), "a shown viewmodel returns to the world pass")

	await _check_phone_focus(viewmodel, host)

	if _failures.is_empty():
		print("[test_viewmodel_lighting] PASS: world meshes in the host World3D with the viewmodel projection.")
		quit(0)
		return
	for failure in _failures:
		printerr("[test_viewmodel_lighting] FAIL: %s" % failure)
	quit(1)


func _audit_projection(viewmodel: CanvasLayer, item: StringName, fov: float) -> void:
	var mount := viewmodel.get_node("Rig/ModelMount") as Node3D
	var model := mount.get_child(0) as Node3D
	_check(model.get_world_3d() == (viewmodel.get_parent() as Node3D).get_world_3d(),
		"%s lives in the host World3D" % item)
	var surfaces := 0
	for geometry: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		_check(geometry.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"%s/%s casts no world shadow" % [item, geometry.name])
		var mesh := geometry as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			surfaces += 1
			var material := mesh.get_active_material(surface) as BaseMaterial3D
			_check(material != null and material.use_fov_override and is_equal_approx(material.fov_override, fov)
				and material.use_z_clip_scale and material.z_clip_scale < 1.0,
				"%s/%s surface %d uses the viewmodel projection at %.1f deg" % [item, mesh.name, surface, fov])
	_check(surfaces > 0, "%s has projected surfaces" % item)


func _check_phone_focus(viewmodel: CanvasLayer, host: Camera3D) -> void:
	var texture := ImageTexture.create_from_image(Image.create(4, 8, false, Image.FORMAT_RGB8))
	var screen: MeshInstance3D = viewmodel.show_phone_ui(&"phone_tier2", texture)
	var ui := screen.material_override as BaseMaterial3D
	_check(ui != null and ui.use_fov_override and ui.use_z_clip_scale, "the phone UI display keeps the viewmodel projection")
	var camera: Camera3D = viewmodel.get_display_camera()
	var mount := viewmodel.get_node("Rig/ModelMount") as Node3D
	var held := mount.global_transform.affine_inverse() * screen.global_transform
	viewmodel.set_phone_focus(screen, 1.0, false)
	_check(camera.global_transform.is_equal_approx(host.global_transform),
		"the eye stays at the host camera while the phone comes closer")
	_check((mount.global_transform.affine_inverse() * screen.global_transform).is_equal_approx(held),
		"the focus moves the whole mount, not the phone inside it")
	var size := camera.get_viewport().get_visible_rect().size
	var center := camera.unproject_position(screen.global_transform * screen.get_aabb().get_center())
	_check(center.distance_to(size * 0.5) < size.y * 0.02,
		"the focused screen sits at the view center (%.1f px off)" % center.distance_to(size * 0.5))
	var to_screen := (screen.global_transform * screen.get_aabb().get_center()).distance_to(host.global_position)
	_check(to_screen > 0.05, "the focused screen stays beyond the world near plane (%.3f m)" % to_screen)
	var mask := viewmodel.get_node("PhoneFocusMask") as ColorRect
	var parameters := mask.material as ShaderMaterial
	var aperture := Rect2(parameters.get_shader_parameter(&"screen_min"),
		(parameters.get_shader_parameter(&"screen_max") as Vector2) - (parameters.get_shader_parameter(&"screen_min") as Vector2))
	_check(mask.visible and aperture.has_point(Vector2(0.5, 0.5)) and aperture.size.y > 0.8,
		"the focus mask opens around the screen (%s)" % aperture)
	viewmodel.set_phone_focus(null, 0.0, false)
	_check(not mask.visible, "releasing the focus hides the mask")
	_check((host.global_transform.affine_inverse() * mount.global_transform).origin.length() < 0.02,
		"releasing the focus returns the mount to the hands pose")
	viewmodel.lower_phone_ui(screen)
	await process_frame


func _first_material(model: Node) -> BaseMaterial3D:
	var material: BaseMaterial3D = null
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
			material = mesh.mesh.surface_get_material(0) as BaseMaterial3D
			break
	model.free()
	return material


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
