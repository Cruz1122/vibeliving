extends SceneTree
## Measures real frame pacing of a scene with VSync off.
##
## Usage (the scene must be a runnable main scene):
##   prime-run godot --path . -s res://tools/benchmark_fps.gd -- \
##       --scene res://game/app/model_playtest.tscn --seconds 15 --warmup 3
##
## Optional flags: --width 1920 --height 1080 --out /tmp/bench.json
## --trace-out /tmp/frames.csv (per-frame CSV), --no-lock-view (let the scene
## move its own camera; the default locks the camera and player input so two
## runs measure the same view).
## The JSON report goes to stdout and, when --out is set, to that file.

const DEFAULT_SCENE := "res://game/app/model_playtest.tscn"
const DEFAULT_SECONDS := 15.0
const DEFAULT_WARMUP := 3.0
const DEFAULT_WIDTH := 1920
const DEFAULT_HEIGHT := 1080

var _scene_path := DEFAULT_SCENE
var _seconds := DEFAULT_SECONDS
var _warmup := DEFAULT_WARMUP
var _width := DEFAULT_WIDTH
var _height := DEFAULT_HEIGHT
var _out_path := ""
var _trace_path := ""
var _lock_view := true
var _fullscreen := true
var _render_size := Vector2i.ZERO

var _frame_us: PackedInt64Array = []
var _draw_calls: PackedInt64Array = []
var _primitives: PackedInt64Array = []
var _objects: PackedInt64Array = []
var _locked_camera: Camera3D = null
var _locked_transform := Transform3D()
var _locked_player: Node = null
var _max_camera_drift := 0.0
var _benchmark_ok := true


func _initialize() -> void:
	_parse_args()
	_run.call_deferred()


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var key := args[i]
		var value := args[i + 1] if i + 1 < args.size() else ""
		match key:
			"--scene":
				_scene_path = value
				i += 1
			"--seconds":
				_seconds = maxf(1.0, value.to_float())
				i += 1
			"--warmup":
				_warmup = maxf(0.0, value.to_float())
				i += 1
			"--width":
				_width = maxi(320, value.to_int())
				i += 1
			"--height":
				_height = maxi(200, value.to_int())
				i += 1
			"--out":
				_out_path = value
				i += 1
			"--trace-out":
				_trace_path = value
				i += 1
			"--no-lock-view":
				_lock_view = false
			"--windowed":
				_fullscreen = false
		i += 1


func _run() -> void:
	var packed := load(_scene_path) as PackedScene
	if packed == null:
		printerr("benchmark: cannot load scene %s" % _scene_path)
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if _fullscreen:
		# A tiling compositor is free to shrink a windowed 1920x1080 request;
		# fullscreen is the only way to measure the resolution the user asked for.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_size(Vector2i(_width, _height))
	var instance := packed.instantiate()
	root.add_child(instance)
	if _lock_view:
		# Capture and freeze the spawn view before the first mouse-warp event can
		# rotate it; only then wait for the scene to settle.
		_lock_scene_view(instance)
	await process_frame
	await process_frame
	_render_size = Vector2i(root.get_visible_rect().size)
	if _render_size.x != _width or _render_size.y != _height:
		printerr("benchmark: requested %dx%d but the render viewport is %dx%d" % [
			_width, _height, _render_size.x, _render_size.y,
		])
		_benchmark_ok = false
	if _lock_view and is_instance_valid(_locked_camera):
		_locked_camera.global_transform = _locked_transform
	var started := Time.get_ticks_usec()
	var previous := started
	var sampling := false
	var sampled_start := 0
	var now := started
	while true:
		await process_frame
		now = Time.get_ticks_usec()
		var elapsed := (now - started) / 1_000_000.0
		if not sampling and elapsed >= _warmup:
			sampling = true
			sampled_start = now
			previous = now
			continue
		if sampling:
			if _lock_view and is_instance_valid(_locked_camera):
				var served := _locked_camera.global_transform
				_max_camera_drift = maxf(_max_camera_drift, served.origin.distance_to(_locked_transform.origin))
				_max_camera_drift = maxf(_max_camera_drift, served.basis.z.angle_to(_locked_transform.basis.z))
				_locked_camera.global_transform = _locked_transform
				if _locked_player != null and _locked_player.get(&"input_enabled") == true:
					_locked_player.call(&"set_input_enabled", false)
			_frame_us.append(now - previous)
			_draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			_primitives.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			_objects.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		previous = now
		if elapsed >= _warmup + _seconds:
			break
	_report(now - sampled_start)
	quit(0 if _benchmark_ok else 1)


## Keeps input from rotating the first-person camera between runs: the benchmark
## must measure one view, not whatever yaw the cursor happened to produce.
func _lock_scene_view(instance: Node) -> void:
	for node in instance.find_children("*", "CharacterBody3D", true, false):
		if node.has_method(&"set_input_enabled"):
			_locked_player = node
			node.call(&"set_input_enabled", false)
			break
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var viewport := instance.get_viewport()
	if viewport == null:
		return
	var camera := viewport.get_camera_3d()
	if camera == null:
		for node in instance.find_children("*", "Camera3D", true, false):
			if (node as Camera3D).current:
				camera = node as Camera3D
				break
	if camera != null:
		_locked_camera = camera
		_locked_transform = camera.global_transform


func _report(total_us: int) -> void:
	if _frame_us.is_empty():
		printerr("benchmark: no frames sampled")
		return
	var sorted_us := _frame_us.duplicate()
	sorted_us.sort()
	var mean_us := 0.0
	for value in _frame_us:
		mean_us += value
	mean_us /= _frame_us.size()
	var served := _locked_camera.global_transform if is_instance_valid(_locked_camera) else _locked_transform
	var camera_position := served.origin
	var camera_forward := -served.basis.z
	var verified := not _lock_view
	if _lock_view and is_instance_valid(_locked_camera):
		verified = _max_camera_drift < 0.01
	if _lock_view and not verified:
		printerr("benchmark: camera drifted %.4f from the locked view" % _max_camera_drift)
		_benchmark_ok = false
	var report := {
		"scene": _scene_path,
		"engine": Engine.get_version_info().get("string", "unknown"),
		"adapter": RenderingServer.get_video_adapter_name(),
		"requested_resolution": "%dx%d" % [_width, _height],
		"resolution": "%dx%d" % [_render_size.x, _render_size.y],
		"fullscreen": _fullscreen,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"lock_view": _lock_view and _locked_camera != null,
		"lock_view_verified": verified,
		"camera_drift": snappedf(_max_camera_drift, 0.0001),
		"camera_position": [snappedf(camera_position.x, 0.01), snappedf(camera_position.y, 0.01), snappedf(camera_position.z, 0.01)],
		"camera_forward": [snappedf(camera_forward.x, 0.01), snappedf(camera_forward.y, 0.01), snappedf(camera_forward.z, 0.01)],
		"warmup_seconds": _warmup,
		"sampled_seconds": snappedf(total_us / 1_000_000.0, 0.01),
		"frames": _frame_us.size(),
		"avg_fps": snappedf(1_000_000.0 / mean_us, 0.01),
		"min_fps": snappedf(1_000_000.0 / sorted_us[-1], 0.01),
		"p50_frame_ms": snappedf(_percentile(sorted_us, 0.50) / 1000.0, 0.01),
		"p95_frame_ms": snappedf(_percentile(sorted_us, 0.95) / 1000.0, 0.01),
		"p99_frame_ms": snappedf(_percentile(sorted_us, 0.99) / 1000.0, 0.01),
		"p999_frame_ms": snappedf(_percentile(sorted_us, 0.999) / 1000.0, 0.01),
		"max_frame_ms": snappedf(sorted_us[-1] / 1000.0, 0.01),
		"one_percent_low_fps": snappedf(1_000_000.0 / _percentile(sorted_us, 0.99), 0.01),
		"point_one_percent_low_fps": snappedf(1_000_000.0 / _percentile(sorted_us, 0.999), 0.01),
		"avg_draw_calls": snappedf(_average(_draw_calls), 0.01),
		"avg_primitives": snappedf(_average(_primitives), 0.01),
		"avg_objects": snappedf(_average(_objects), 0.01),
		"stutter_frames_over_2x_p50": _stutters(sorted_us),
	}
	var json := JSON.stringify(report, "  ")
	print(json)
	if not _out_path.is_empty():
		var file := FileAccess.open(_out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(json + "\n")
	if not _trace_path.is_empty():
		var trace := FileAccess.open(_trace_path, FileAccess.WRITE)
		if trace != null:
			trace.store_line("frame_us,draw_calls,primitives,objects")
			for index in _frame_us.size():
				trace.store_line("%d,%d,%d,%d" % [
					_frame_us[index], _draw_calls[index], _primitives[index], _objects[index],
				])


func _percentile(sorted_values: PackedInt64Array, ratio: float) -> float:
	var index := clampi(ceili(sorted_values.size() * ratio) - 1, 0, sorted_values.size() - 1)
	return float(sorted_values[index])


func _average(values: PackedInt64Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0
	for value in values:
		total += value
	return float(total) / values.size()


func _stutters(sorted_values: PackedInt64Array) -> int:
	var threshold := _percentile(sorted_values, 0.50) * 2.0
	var count := 0
	for value in sorted_values:
		if value > threshold:
			count += 1
	return count
