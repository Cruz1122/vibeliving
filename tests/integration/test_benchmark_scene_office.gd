extends "res://tests/integration/test_benchmark_scene.gd"


func _test_views() -> void:
	_view = "office"
	_hour = 22
	_fullscreen = false
	if await _prepare_scene():
		_check_view("office")
		_instance.queue_free()
		await process_frame
	else:
		_check(false, "office prepares successfully")
	if _failures == 0:
		print("PASS test_benchmark_scene_office")
	quit(0 if _failures == 0 else 1)
