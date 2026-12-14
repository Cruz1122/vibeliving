extends "res://tools/benchmark_fps.gd"

var _failures := 0


func _initialize() -> void:
	_test_views.call_deferred()


func _test_views() -> void:
	_check(_scaled_render_size(Vector2i(1281, 721), 0.85) == Vector2i(1088, 612),
		"fractional 3D dimensions truncate like the renderer")
	_hour = 22
	_fullscreen = false
	if await _prepare_scene():
		_check(_scene_path == DEFAULT_SCENE, "default uses the model playtest")
		_check_view("spawn")
		_view = "street"
		var street_prepared := await _prepare_view()
		_check(street_prepared, "street prepares successfully")
		if street_prepared:
			_check_view("street")
		_instance.queue_free()
		await process_frame
	else:
		_check(false, "default prepares successfully")

	if _failures == 0:
		print("PASS test_benchmark_scene")
	quit(0 if _failures == 0 else 1)


func _check_view(view: String) -> void:
	var flow := _instance.get_node("SessionFlow")
	_check(flow._view == flow.View.WORLD, "%s enters WORLD" % view)
	_check(not is_instance_valid(flow._creator), "%s closes the creator" % view)
	_check(not root.disable_3d, "%s enables world rendering" % view)
	var clock: GameClock = flow.session.clock
	clock.advance(30.0)
	_check(is_equal_approx(clock.get_hour_float(), 22.0), "%s keeps the game hour pinned" % view)
	var camera := root.get_camera_3d()
	_check(camera != null and not flow._player.input_enabled, "%s locks player input" % view)
	if camera != null and view == "office":
		_check(camera.global_position.distance_to(Vector3(21.6, 1.85, -15.15)) < 0.01,
			"office uses the named camera position")
		_check(String(flow._world.office_room_at(camera.global_position)).begins_with("startup_"),
			"office camera is inside Startup")
	if camera != null and view == "street":
		_check(camera.global_position.distance_to(Vector3(-22.46, 1.83, 13.72)) < 0.01,
			"street uses the named camera position")
		_check((-camera.global_basis.z).is_equal_approx(Vector3.FORWARD),
			"street camera faces north")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAILED test_benchmark_scene: %s" % message)
