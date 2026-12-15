extends SceneTree
## Objective marker widget (T-305, TUT-001): it paints what it receives, a
## screen position, an on-screen flag and a distance, and never reads the world.
##
## Run with:
##   godot --headless --path . -s res://game/presentation/missions/tests/test_objective_marker.gd

const MARKER_PATH := "res://game/presentation/missions/scripts/objective_marker.gd"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var script: GDScript = load(MARKER_PATH) if ResourceLoader.exists(MARKER_PATH) else null
	_check(script != null, "objective_marker.gd exists")
	if script != null:
		await _test_marker(script)
	if _failures == 0:
		print("PASS test_objective_marker")
	else:
		printerr("FAIL test_objective_marker: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_marker(script: GDScript) -> void:
	var marker: Control = script.new()
	root.add_child(marker)
	marker.position = Vector2.ZERO
	marker.size = Vector2(1280, 720)
	await process_frame
	_check(not marker.is_showing(), "the marker starts hidden")
	_check(marker.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the marker never takes the mouse")

	marker.set_target(Vector2(400, 300), true, 12.4)
	_check(marker.is_showing() and not marker.is_edge_arrow(), "an on-screen target shows the marker, not an arrow")
	_check(marker.get_marker_position() == Vector2(400, 300), "the marker sits on the target")
	_check(marker.get_distance_text() == "12 m", "the distance is shown in whole metres")

	marker.set_target(Vector2(5000, 360), false, 40.0)
	var at: Vector2 = marker.get_marker_position()
	_check(marker.is_edge_arrow(), "an off-screen target shows an edge arrow")
	_check(at.x <= 1280.0 and at.x > 1100.0 and absf(at.y - 360.0) < 1.0, "the arrow is clamped to the right edge")
	_check(absf(marker.get_arrow_angle()) < 0.01, "the arrow points right")

	marker.set_target(Vector2(640, -900), false, 40.0)
	_check(marker.get_marker_position().y >= 0.0 and absf(marker.get_arrow_angle() + PI / 2.0) < 0.01,
		"a target above points up from the top edge")

	marker.set_target(Vector2(-10, -10), true, 3.0)
	_check(marker.get_marker_position().x >= 0.0 and marker.get_marker_position().y >= 0.0,
		"a marker never leaves the screen")

	# The session feeds the marker every frame: an unchanged target must not relayout.
	var label: Label = marker.get_node(^"Distance")
	marker.set_target(Vector2(400, 300), true, 12.4)
	label.size = Vector2(500, 500)
	marker.set_target(Vector2(400, 300), true, 12.3)
	_check(label.size == Vector2(500, 500), "the same position and text skip the label relayout")
	marker.set_target(Vector2(420, 300), true, 12.3)
	_check(label.size != Vector2(500, 500), "a moved target relays the label out")
	label.size = Vector2(500, 500)
	marker.set_target(Vector2(420, 300), true, 25.0)
	_check(label.size != Vector2(500, 500) and marker.get_distance_text() == "25 m", "a new distance text relays the label out")
	marker.clear_target()
	label.size = Vector2(500, 500)
	marker.set_target(Vector2(420, 300), true, 25.0)
	_check(label.size != Vector2(500, 500) and label.visible, "showing the marker again lays it out even at the same spot")

	var base_radius: float = marker.get_marker_radius()
	marker.set_ui_scale(1.5)
	_check(is_equal_approx(marker.get_marker_radius(), base_radius * 1.5), "ui_scale grows the marker")
	marker.set_ui_scale(1.0)

	marker.set_reduce_motion(false)
	var scales: Array[float] = []
	for i in 6:
		await create_timer(0.1).timeout
		scales.append(marker.get_pulse_scale())
	_check(scales.max() - scales.min() > 0.005, "the marker pulses without reduce_motion")
	marker.set_reduce_motion(true)
	await process_frame
	var still: Array[float] = []
	for i in 4:
		await create_timer(0.1).timeout
		still.append(marker.get_pulse_scale())
	_check(still.max() == 1.0 and still.min() == 1.0, "reduce_motion holds the marker still")

	marker.clear_target()
	_check(not marker.is_showing(), "clear_target hides the marker")
	marker.free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_objective_marker: %s" % message)
