extends "res://tools/benchmark_fps.gd"
## Compares reversible conditions against adjacent gameplay baseline blocks.

class ProcessSentinel extends Node:
	var tick_us := 0

	func _process(_delta: float) -> void:
		tick_us = Time.get_ticks_usec()


var _conditions: Array[String] = ["noop"]
var _cycles := 6
var _block_seconds := 0.4
var _settle_frames := 4
var _first: ProcessSentinel
var _last: ProcessSentinel


func _parse_option(key: String, value: String) -> bool:
	match key:
		"--condition":
			if not _valid_condition(value):
				return false
			if not _conditions.has(value):
				_conditions.append(value)
		"--block":
			if not value.is_valid_float() or not is_finite(value.to_float()) or value.to_float() <= 0:
				return false
			_block_seconds = value.to_float()
		"--cycles", "--settle-frames":
			if not value.is_valid_int() or value.to_int() <= 0:
				return false
			if key == "--cycles":
				_cycles = value.to_int()
			else:
				_settle_frames = value.to_int()
		"--seconds", "--trace-out", "--max-p95-ms":
			return false
		_:
			return super._parse_option(key, value)
	return true


func _valid_condition(spec: String) -> bool:
	var kind := spec.get_slice(":", 0)
	var argument := spec.trim_prefix(kind + ":") if ":" in spec else ""
	match kind:
		"noop", "shadows":
			return spec == kind
		"hide", "script":
			return not argument.is_empty()
		"lights", "vp":
			return true
		"rscale":
			return argument.is_valid_float() and argument.to_float() >= 0.1 and argument.to_float() <= 2.0
		"preset":
			return not Preferences.preset_values(StringName(argument)).is_empty()
	return false


func _run() -> void:
	if not _parse_args():
		quit(1)
		return
	if _preset == &"" or not _lock_view:
		printerr("perf_ab: use --preset and a locked view")
		quit(1)
		return
	if not await _prepare_scene():
		quit(1)
		return
	# Bracket node _process callbacks without the engine's interval-based process monitor.
	_first = ProcessSentinel.new()
	_last = ProcessSentinel.new()
	_first.process_priority = -1_000_000
	_last.process_priority = 1_000_000
	root.add_child(_first)
	root.add_child(_last)
	if not await _wait(_warmup):
		quit(1)
		return

	var report := _metadata()
	var pairs_by_condition := {}
	for condition in _conditions:
		pairs_by_condition[condition] = []
	for cycle in _cycles:
		for index in _conditions.size():
			var condition := _conditions[index]
			var baseline_first := (cycle + index) % 2 == 0
			var first := await _measure_block("noop" if baseline_first else condition)
			if first.is_empty():
				quit(1)
				return
			var second := await _measure_block(condition if baseline_first else "noop")
			if second.is_empty():
				quit(1)
				return
			pairs_by_condition[condition].append({
				"cycle": cycle + 1,
				"baseline_first": baseline_first,
				"baseline": first if baseline_first else second,
				"condition": second if baseline_first else first,
			})

	var results: Array[Dictionary] = []
	for condition in _conditions:
		results.append(_summarize(condition, pairs_by_condition[condition]))
	report.merge({
		"cycles": _cycles,
		"block_seconds": _block_seconds,
		"settle_frames": _settle_frames,
		"warmup_seconds": _warmup,
		"conditions": results,
	})
	quit(0 if _write_report(report) else 1)


func _measure_block(condition: String) -> Dictionary:
	var undo: Array[Callable] = _apply_condition(condition)
	if condition != "noop" and undo.is_empty():
		printerr("perf_ab: no targets for %s" % condition)
		return {}
	for frame in _settle_frames:
		await process_frame
	var block := await _sample_block()
	for index in range(undo.size() - 1, -1, -1):
		undo[index].call()
	if block.is_empty():
		printerr("perf_ab: invalid sample block for %s" % condition)
		return {}
	block["targets"] = undo.size()
	return block


func _sample_block() -> Dictionary:
	var frame_us := PackedInt64Array()
	var nodes_us := PackedInt64Array()
	var calls := PackedInt64Array()
	if not _check_sample_state():
		return {}
	var started := Time.get_ticks_usec()
	var previous := started
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		if not _check_sample_state():
			return {}
		frame_us.append(now - previous)
		nodes_us.append(_last.tick_us - _first.tick_us)
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if now - started >= _block_seconds * 1_000_000.0:
			break
		previous = now
	frame_us.sort()
	nodes_us.sort()
	return {
		"frames": frame_us.size(),
		"p50_frame_ms": _percentile(frame_us, 0.5) / 1000.0,
		"p50_node_process_ms": _percentile(nodes_us, 0.5) / 1000.0,
		"avg_draw_calls": _average(calls),
		"render3d": _size_label(_render_size()),
		"msaa": root.msaa_3d,
	}


func _summarize(name: String, pairs: Array) -> Dictionary:
	var baseline_ms: Array[float] = []
	var condition_ms: Array[float] = []
	var delta_ms: Array[float] = []
	var condition_nodes_ms: Array[float] = []
	var delta_nodes_ms: Array[float] = []
	var condition_calls: Array[float] = []
	for pair: Dictionary in pairs:
		var baseline: Dictionary = pair["baseline"]
		var condition: Dictionary = pair["condition"]
		baseline_ms.append(baseline["p50_frame_ms"])
		condition_ms.append(condition["p50_frame_ms"])
		delta_ms.append(condition["p50_frame_ms"] - baseline["p50_frame_ms"])
		condition_nodes_ms.append(condition["p50_node_process_ms"])
		delta_nodes_ms.append(condition["p50_node_process_ms"] - baseline["p50_node_process_ms"])
		condition_calls.append(condition["avg_draw_calls"])
	return {
		"name": name,
		"baseline_p50_frame_ms": _median(baseline_ms),
		"p50_frame_ms": _median(condition_ms),
		"delta_p50_frame_ms": _median(delta_ms),
		"p50_node_process_ms": _median(condition_nodes_ms),
		"delta_p50_node_process_ms": _median(delta_nodes_ms),
		"avg_draw_calls": _median(condition_calls),
		"pairs": pairs,
	}


func _median(values: Array[float]) -> float:
	values.sort()
	var middle := values.size() >> 1
	if values.size() % 2 == 0:
		return (values[middle - 1] + values[middle]) * 0.5
	return values[middle]


func _apply_condition(spec: String) -> Array[Callable]:
	var kind := spec.get_slice(":", 0)
	var argument := spec.trim_prefix(kind + ":") if ":" in spec else ""
	var undo: Array[Callable] = []
	match kind:
		"hide":
			var target := _instance.get_node_or_null(NodePath(argument))
			if target is Node3D or target is CanvasItem or target is CanvasLayer:
				undo.append(_set_property(target, &"visible", false))
		"script":
			for node in _instance.find_children("*", "", true, false):
				var script: Script = node.get_script()
				if script != null and script.resource_path.contains(argument):
					var process := node.is_processing()
					var physics := node.is_physics_processing()
					node.set_process(false)
					node.set_physics_process(false)
					undo.append(func():
						if is_instance_valid(node):
							node.set_process(process)
							node.set_physics_process(physics))
		"shadows", "lights":
			for light in _instance.find_children("*", "Light3D", true, false):
				if kind == "shadows" or argument.is_empty() or light.is_class(argument):
					var property := &"shadow_enabled" if kind == "shadows" else &"visible"
					undo.append(_set_property(light, property, false))
		"vp":
			for viewport in _instance.find_children("*", "SubViewport", true, false):
				if str(viewport.get_path()).contains(argument) or argument.is_empty():
					undo.append(_set_property(viewport, &"render_target_update_mode", SubViewport.UPDATE_DISABLED))
		"rscale":
			undo.append(_set_property(root, &"scaling_3d_scale", argument.to_float()))
		"preset":
			var baseline: PlayerPreferences = _flow._preferences
			var experimental := Preferences.new()
			var values := Preferences.preset_values(StringName(argument))
			values[&"quality_preset"] = StringName(argument)
			for key: StringName in values:
				experimental._config.set_value(Preferences.SECTION, key, values[key])
			# Apply the production graphics path without persisting an experimental preset.
			_flow._preferences = experimental
			_flow._apply_graphics_preferences()
			_flow._preferences = baseline
			undo.append(func(): _flow._apply_graphics_preferences())
	return undo


func _set_property(target: Node, property: StringName, value: Variant) -> Callable:
	var previous: Variant = target.get(property)
	target.set(property, value)
	return func():
		if is_instance_valid(target):
			target.set(property, previous)
