extends SceneTree
## ScreenPointer mesh data cache (T-227): uv_at maps rays to UVs from vertices,
## UVs and indices cached once per mesh instance ID.
## Run: godot --headless --path . -s res://game/app/session/tests/test_screen_pointer_cache.gd

const ScreenPointer := preload("res://game/app/session/screen_pointer.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _maps_uv_from_cached_mesh_data()
	if _failures == 0:
		print("PASS test_screen_pointer_cache")
	quit(1 if _failures > 0 else 0)


func _make_quad_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-1.0, 1.0, 0.0),
		Vector3(1.0, 1.0, 0.0),
		Vector3(1.0, -1.0, 0.0),
		Vector3(-1.0, -1.0, 0.0),
	])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _maps_uv_from_cached_mesh_data() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(400, 400)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 0.0, 3.0)
	camera.fov = 60.0
	viewport.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)

	var screen := MeshInstance3D.new()
	var mesh := _make_quad_mesh()
	screen.mesh = mesh
	viewport.add_child(screen)
	await process_frame

	var center := Vector2(200.0, 200.0)
	var first_uv := ScreenPointer.uv_at(camera, screen, center)
	_check(
		first_uv.distance_to(Vector2(0.5, 0.5)) < 0.02,
		"center ray hits quad center UV (got %s)" % first_uv,
	)
	var miss_uv := ScreenPointer.uv_at(camera, screen, Vector2(2.0, 2.0))
	_check(miss_uv == Vector2(-1.0, -1.0), "off-screen ray returns (-1, -1) (got %s)" % miss_uv)

	# Clear the ArrayMesh surfaces in place: a cached lookup still maps the UV
	# from the mesh data cached on the first call instead of re-reading arrays.
	mesh.clear_surfaces()
	var cached_uv := ScreenPointer.uv_at(camera, screen, center)
	_check(
		cached_uv.distance_to(Vector2(0.5, 0.5)) < 0.02,
		"subsequent uv_at reads cached mesh arrays instead of re-querying the mesh (got %s)" % cached_uv,
	)

	# A second distinct mesh caches independently under its own mesh ID.
	var second_mesh := _make_quad_mesh()
	screen.mesh = second_mesh
	var second_uv := ScreenPointer.uv_at(camera, screen, center)
	_check(
		second_uv.distance_to(Vector2(0.5, 0.5)) < 0.02,
		"a second mesh builds its own cache entry (got %s)" % second_uv,
	)

	viewport.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
