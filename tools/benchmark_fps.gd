extends SceneTree
## Measures real frame pacing of a scene with VSync off.
##
## Usage (the scene must be a runnable main scene):
##   prime-run godot --path . -s res://tools/benchmark_fps.gd -- \
##       --scene res://game/app/model_playtest.tscn --seconds 15 --warmup 3
##
## Optional flags: --width 1920 --height 1080 --out /tmp/bench.json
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

var _frame_us: PackedInt64Array = []
var _draw_calls: PackedInt64Array = []
var _primitives: PackedInt64Array = []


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
		i += 1


func _run() -> void:
	var packed := load(_scene_path) as PackedScene
	if packed == null:
		printerr("benchmark: cannot load scene %s" % _scene_path)
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(_width, _height))
	var instance := packed.instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	var started := Time.get_ticks_usec()
	var previous := started
	var sampling := false
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var elapsed := (now - started) / 1_000_000.0
		if not sampling and elapsed >= _warmup:
			sampling = true
			previous = now
			continue
		if sampling:
			_frame_us.append(now - previous)
			_draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			_primitives.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		previous = now
		if elapsed >= _warmup + _seconds:
			break
	_report(Time.get_ticks_usec() - started)
	quit(0)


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
	var report := {
		"scene": _scene_path,
		"resolution": "%dx%d" % [_width, _height],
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
		"stutter_frames_over_2x_p50": _stutters(sorted_us),
	}
	var json := JSON.stringify(report, "  ")
	print(json)
	if not _out_path.is_empty():
		var file := FileAccess.open(_out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(json + "\n")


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
