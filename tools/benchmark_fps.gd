extends SceneTree
## Measures gameplay frame pacing with VSync off. See tools/README.md.

const Preferences := preload("res://game/core/settings/player_preferences.gd")
const DEFAULT_SCENE := "res://game/app/model_playtest.tscn"
const OFFICE_SCENE := "res://game/app/office_playtest.tscn"
const VIEW_POSES := {
	"office": [Vector3(21.6, 1.85, -15.15), Vector3(-0.78, 0.0, -0.63)],
	"street": [Vector3(-22.46, 1.83, 13.72), Vector3.FORWARD],
}

var _scene_path := ""
var _view := "spawn"
var _seconds := 15.0
var _warmup := 3.0
var _window_size := Vector2i(1920, 1080)
var _out_path := ""
var _trace_path := ""
var _lock_view := true
var _fullscreen := true
var _preset := &""
var _expect_adapter := ""
var _hour := -1
var _max_p95_ms := 0.0

var _instance: Node
var _flow: Node
var _camera: Camera3D
var _locked_transform := Transform3D()
var _max_camera_drift := 0.0
var _startup_ms := 0.0
var _frame_us := PackedInt64Array()
var _draw_calls := PackedInt64Array()
var _primitives := PackedInt64Array()
var _objects := PackedInt64Array()


func _initialize() -> void:
	_run.call_deferred()


func _parse_args() -> bool:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var key := args[i]
		match key:
			"--windowed":
				_fullscreen = false
				i += 1
			"--no-lock-view":
				_lock_view = false
				i += 1
			_:
				if i + 1 >= args.size() or args[i + 1].begins_with("--") \
						or not _parse_option(key, args[i + 1]):
					printerr("benchmark: invalid option or value for %s" % key)
					return false
				i += 2
	if _view != "spawn" and not _lock_view:
		printerr("benchmark: named views require a locked camera")
		return false
	return true


func _parse_option(key: String, value: String) -> bool:
	match key:
		"--scene": _scene_path = value
		"--view":
			if value != "spawn" and not VIEW_POSES.has(value):
				return false
			_view = value
		"--preset":
			if value != "auto" and Preferences.preset_values(StringName(value)).is_empty():
				return false
			_preset = StringName(value)
		"--expect-adapter": _expect_adapter = value
		"--seconds", "--warmup", "--max-p95-ms":
			if not value.is_valid_float() or not is_finite(value.to_float()):
				return false
			var number := value.to_float()
			match key:
				"--seconds": _seconds = number
				"--warmup": _warmup = number
				"--max-p95-ms":
					if number <= 0.0:
						return false
					_max_p95_ms = number
			return _seconds >= 1.0 and _warmup >= 0.0
		"--width", "--height":
			if not value.is_valid_int() or value.to_int() <= 0:
				return false
			if key == "--width":
				_window_size.x = value.to_int()
			else:
				_window_size.y = value.to_int()
		"--hour":
			if not value.is_valid_int():
				return false
			_hour = value.to_int()
			return _hour >= 0 and _hour < GameClock.HOURS_PER_DAY \
				and (_hour <= GameClock.LOCK_HOUR or _hour >= GameClock.WAKE_HOUR)
		"--out": _out_path = value
		"--trace-out": _trace_path = value
		_: return false
	return true


func _run() -> void:
	if not _parse_args() or not await _prepare_scene() or not await _wait(_warmup):
		quit(1)
		return
	var started := Time.get_ticks_usec()
	var previous := started
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		if not _check_sample_state():
			quit(1)
			return
		_frame_us.append(now - previous)
		_draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_primitives.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		_objects.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		if now - started >= _seconds * 1_000_000.0:
			quit(_report(now - started))
			return
		previous = now


func _prepare_scene() -> bool:
	var adapter := RenderingServer.get_video_adapter_name()
	if not _expect_adapter.is_empty() and not adapter.containsn(_expect_adapter):
		printerr("benchmark: adapter '%s' does not contain '%s'" % [adapter, _expect_adapter])
		return false
	if _preset != &"" and not _reset_preferences():
		return false
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if _fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_window_size)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	if _scene_path.is_empty():
		_scene_path = OFFICE_SCENE if _view == "office" else DEFAULT_SCENE
	var started := Time.get_ticks_usec()
	var packed := load(_scene_path) as PackedScene
	if packed == null:
		printerr("benchmark: cannot load scene %s" % _scene_path)
		return false
	_instance = packed.instantiate()
	root.add_child(_instance)
	# The office defers setup and then waits one process frame before placing the player.
	await process_frame
	await process_frame
	_startup_ms = (Time.get_ticks_usec() - started) / 1000.0

	if not await _prepare_view():
		return false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# Flush the previous pose and allow the world to apply the pinned hour.
	await process_frame
	await process_frame
	return true


func _prepare_view() -> bool:
	_flow = _instance.get_node_or_null(^"SessionFlow")
	if is_instance_valid(_flow):
		if is_instance_valid(_flow._creator) and _flow.skip_intro_after_creation:
			var office: Script = load("res://game/app/office_playtest.gd")
			_flow._confirm_look(office.Mannequin.normalize(office.PLAYER_LOOK))
			await process_frame
		if not _in_world():
			printerr("benchmark: %s did not reach WORLD with the creator closed" % _scene_path)
			return false
	elif _view != "spawn" or _hour >= 0 or _preset != &"":
		printerr("benchmark: this run requires a gameplay scene with SessionFlow")
		return false

	if _hour >= 0:
		var clock: GameClock = _flow.session.clock
		var hours_awake := posmod(_hour - GameClock.WAKE_HOUR, GameClock.HOURS_PER_DAY)
		clock.from_save({
			GameClock.SAVE_KEY_DAY: clock.get_day(),
			GameClock.SAVE_KEY_ELAPSED: hours_awake * GameClock.REAL_SECONDS_PER_GAME_HOUR,
		})
		clock.time_scale = 0.0
		clock.set_process(false)
		_flow._refresh_clock()
	return not _lock_view or _lock_scene_view()

func _in_world() -> bool:
	return _flow._view == _flow.View.WORLD and not is_instance_valid(_flow._creator) \
		and not root.disable_3d


func _reset_preferences() -> bool:
	var home := OS.get_environment("HOME").simplify_path()
	var benchmark_dir := home.path_join(".cache/vl-bench")
	var user_dir := OS.get_user_data_dir().simplify_path()
	if not home.is_absolute_path() or OS.get_environment("XDG_DATA_HOME") != benchmark_dir \
			or not user_dir.begins_with(benchmark_dir + "/"):
		printerr("benchmark: --preset requires XDG_DATA_HOME=\"$HOME/.cache/vl-bench\"")
		return false
	# Reject links below HOME before any bench file is removed or written.
	var path := user_dir
	while path != home:
		var parent := DirAccess.open(path.get_base_dir())
		if parent == null or parent.is_link(path.get_file()):
			printerr("benchmark: unsafe benchmark directory %s" % path)
			return false
		path = path.get_base_dir()
	var dir := DirAccess.open(user_dir)
	if dir == null:
		printerr("benchmark: cannot open %s" % user_dir)
		return false
	for filename in dir.get_files():
		if filename == "settings.cfg" or filename.ends_with(".save") \
				or filename.ends_with(".save.bak") or filename.ends_with(".save.tmp"):
			if dir.remove(filename) != OK:
				printerr("benchmark: cannot reset %s" % filename)
				return false
	var preferences := Preferences.new()
	# T-204 chooses auto from the detected adapter when the preference key is absent.
	if _preset == &"auto" and preferences.has_method(&"has_key"):
		return true
	var fixed_preset := &"low" if _preset == &"auto" else _preset
	preferences.write_preset(fixed_preset)
	if not FileAccess.file_exists(Preferences.DEFAULT_PATH) \
			or Preferences.new().read(&"quality_preset") != fixed_preset:
		printerr("benchmark: could not persist preset %s" % fixed_preset)
		return false
	return true


func _lock_scene_view() -> bool:
	var player: Node = _flow._player if is_instance_valid(_flow) else null
	if not is_instance_valid(player):
		for node in _instance.find_children("*", "CharacterBody3D", true, false):
			if node.has_method(&"set_input_enabled"):
				player = node
				break
	if is_instance_valid(player):
		player.set_input_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera = root.get_camera_3d()
	if _camera == null:
		printerr("benchmark: no active world camera")
		return false
	_locked_transform = _camera.global_transform
	if VIEW_POSES.has(_view):
		var pose: Array = VIEW_POSES[_view]
		var position: Vector3 = pose[0]
		var forward: Vector3 = pose[1]
		if _view == "office" and (not is_instance_valid(player) or not String(
				_flow._world.office_room_at(player.global_position + Vector3.UP * 0.5)).begins_with("startup_")):
			printerr("benchmark: the office setup did not place the player inside Startup")
			return false
		if _view == "street" and is_instance_valid(player):
			var player_position: Vector3 = player.global_position + position - _camera.global_position
			player.reset_pose(Transform3D(Basis.IDENTITY, player_position))
		_locked_transform = Transform3D(Basis.looking_at(forward), position)
	# Gravity and floor contact still run on the player after input is disabled.
	_camera.top_level = true
	_camera.global_transform = _locked_transform
	return true


func _wait(seconds: float) -> bool:
	var end := Time.get_ticks_usec() + seconds * 1_000_000.0
	while Time.get_ticks_usec() < end:
		await process_frame
		if not _check_sample_state():
			return false
	return _check_sample_state()


func _check_sample_state() -> bool:
	if DisplayServer.window_get_size() != _window_size:
		printerr("benchmark: requested %s, window %s, canvas %s, render3d %s" % [
			_size_label(_window_size), _size_label(DisplayServer.window_get_size()),
			_size_label(Vector2i(root.get_visible_rect().size)), _size_label(_render_size()),
		])
		return false
	if is_instance_valid(_flow) and not _in_world():
		printerr("benchmark: gameplay interrupted (view %s, 3D enabled %s)" % [
			_flow.View.find_key(_flow._view), not root.disable_3d,
		])
		return false
	if _hour >= 0 and not is_equal_approx(_flow.session.clock.get_hour_float(), float(_hour)):
		printerr("benchmark: game clock advanced past the pinned hour")
		return false
	if _lock_view:
		if not is_instance_valid(_camera) or root.get_camera_3d() != _camera:
			printerr("benchmark: active camera changed")
			return false
		var served := _camera.global_transform
		_max_camera_drift = maxf(_max_camera_drift, served.origin.distance_to(_locked_transform.origin))
		_max_camera_drift = maxf(_max_camera_drift, served.basis.z.angle_to(_locked_transform.basis.z))
		if _max_camera_drift >= 0.01:
			printerr("benchmark: camera drifted %.4f from the locked view" % _max_camera_drift)
			return false
	return true


func _render_size() -> Vector2i:
	return _scaled_render_size(DisplayServer.window_get_size(), root.scaling_3d_scale)


static func _scaled_render_size(window: Vector2i, scale: float) -> Vector2i:
	# Godot truncates bilinear render dimensions to whole pixels.
	return Vector2i(Vector2(window) * scale).clamp(Vector2i.ONE, Vector2i(16384, 16384))


func _size_label(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]


func _vector_values(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]


func _metadata() -> Dictionary:
	var camera := root.get_camera_3d()
	var lights: Array[DirectionalLight3D] = _flow._shadow_lights() if is_instance_valid(_flow) else []
	var light: DirectionalLight3D = lights.front() if not lights.is_empty() else null
	return {
		"scene": _scene_path,
		"engine": Engine.get_version_info().get("string", "unknown"),
		"adapter": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"adapter_type": RenderingServer.get_video_adapter_type(),
		"requested_resolution": _size_label(_window_size),
		"resolution": _size_label(_render_size()),
		"window": _size_label(DisplayServer.window_get_size()),
		"canvas": _size_label(Vector2i(root.get_visible_rect().size)),
		"render3d": _size_label(_render_size()),
		"render_scale": root.scaling_3d_scale,
		"fullscreen": _fullscreen,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"requested_preset": _preset,
		"preset": _flow._preferences.read(&"quality_preset") if is_instance_valid(_flow) else null,
		"msaa": root.msaa_3d,
		"shadow_mode": light.directional_shadow_mode if light != null else null,
		"shadow_distance": light.directional_shadow_max_distance if light != null else null,
		"shadows_enabled": light.shadow_enabled if light != null else null,
		"view": _view,
		"session_view": "WORLD" if is_instance_valid(_flow) and _in_world() else null,
		"creator_closed": is_instance_valid(_flow) and not is_instance_valid(_flow._creator),
		"hour": _flow.session.clock.get_hour_float() if is_instance_valid(_flow) else null,
		"fov": camera.fov if camera != null else null,
		"lock_view": _lock_view,
		"lock_view_verified": _lock_view and _max_camera_drift < 0.01,
		"camera_drift": snappedf(_max_camera_drift, 0.0001),
		"camera_position": _vector_values(camera.global_position) if camera != null else [],
		"camera_forward": _vector_values(-camera.global_basis.z) if camera != null else [],
		"startup_ms": snappedf(_startup_ms, 0.01),
	}


func _report(total_us: int) -> int:
	if _frame_us.is_empty():
		printerr("benchmark: no frames sampled")
		return 1
	var sorted_us := _frame_us.duplicate()
	sorted_us.sort()
	var mean_us := _average(_frame_us)
	var p95_ms := _percentile(sorted_us, 0.95) / 1000.0
	var report := _metadata()
	report.merge({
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
	})
	if not _write_report(report):
		return 1
	if not _trace_path.is_empty():
		var trace := FileAccess.open(_trace_path, FileAccess.WRITE)
		if trace == null:
			printerr("benchmark: cannot write trace %s" % _trace_path)
			return 1
		trace.store_line("frame_us,draw_calls,primitives,objects")
		for index in _frame_us.size():
			trace.store_line("%d,%d,%d,%d" % [
				_frame_us[index], _draw_calls[index], _primitives[index], _objects[index],
			])
		if trace.get_error() != OK:
			printerr("benchmark: failed writing trace %s" % _trace_path)
			return 1
	if _max_p95_ms > 0.0 and p95_ms > _max_p95_ms:
		printerr("benchmark: p95 %.3f ms exceeds %.3f ms" % [p95_ms, _max_p95_ms])
		return 2
	return 0


func _write_report(report: Dictionary) -> bool:
	var json := JSON.stringify(report, "  ")
	print(json)
	if _out_path.is_empty():
		return true
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	if file != null:
		file.store_string(json + "\n")
		if file.get_error() == OK:
			return true
	printerr("benchmark: cannot write report %s" % _out_path)
	return false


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
