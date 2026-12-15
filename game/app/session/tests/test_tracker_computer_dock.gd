extends SceneTree
## The mission tracker docked beside the computer view never overlaps the monitor (T-322).
## The monitor is ComputerScreen.SCREEN_SIZE wide and centered, so at 1920x1080 only 160 px
## are left on each side: the tracker collapses to its title and current task, and hides
## where even that does not fit.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_tracker_computer_dock.gd

const SessionFlowScript: GDScript = preload("res://game/app/session/session_flow.gd")
const ComputerScript: GDScript = preload("res://game/presentation/computer/scripts/computer_screen.gd")
const TrackerScene: PackedScene = preload("res://game/presentation/missions/mission_tracker.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager := MissionManager.new()
	root.add_child(manager)
	manager.configure_chain(_chain())
	var library := {&"speedmin": BoxMesh.new()}
	var tracker: MissionTracker = TrackerScene.instantiate()
	root.add_child(tracker)
	await process_frame
	tracker.set_model_library(library)
	tracker.set_blocked(false)
	tracker.bind(manager)
	manager.start_new_run()
	await process_frame
	await process_frame
	tracker.set_reduce_motion(true)

	for size: Vector2 in [Vector2(1920, 1080), Vector2(1280, 720), Vector2(2560, 1440)]:
		for scale: float in [0.8, 1.0, 1.25]:
			tracker.set_ui_scale(scale)
			tracker.layout_for_size(size)
			tracker.set_overlay_open(false)
			var free: float = SessionFlowScript.computer_tracker_free_width(size.x, scale)
			tracker.set_overlay_open(true, free)
			await process_frame
			var label := "%dx%d scale %.2f" % [size.x, size.y, scale]
			var monitor := Rect2((size - ComputerScript.SCREEN_SIZE) * 0.5, ComputerScript.SCREEN_SIZE)
			var margin_node: Control = tracker.get_node("Root/Margin")
			var layout := tracker.get_layout_rect()
			# The real right edge: a container never shrinks below its content.
			var real := Rect2(layout.position, Vector2(maxf(layout.size.x, margin_node.get_combined_minimum_size().x), layout.size.y))
			var shown: bool = tracker.get_child(0).visible
			_check(not shown or not real.intersects(monitor),
				"%s: the tracker (%s) does not overlap the monitor (%s)" % [label, real, monitor])
			if size.x == 1920.0:
				_check(shown == (free >= MissionTracker.MIN_COMPACT_WIDTH * scale),
					"%s: shown only when the compact form fits (free %.0f)" % [label, free])
	# Why the limit matters: without one (the old free_width of 0) the docked tracker reaches
	# well into the monitor at 1920x1080.
	tracker.set_ui_scale(1.0)
	tracker.layout_for_size(Vector2(1920, 1080))
	tracker.set_overlay_open(true, 0.0)
	await process_frame
	var unlimited := tracker.get_layout_rect()
	_check(unlimited.end.x > 160.0, "an unlimited docked tracker would overlap the monitor (%s)" % unlimited)
	# At 1920x1080 and scale 1 the strip is too narrow for the regular form but not the compact one.
	tracker.set_ui_scale(1.0)
	tracker.layout_for_size(Vector2(1920, 1080))
	tracker.set_overlay_open(true, SessionFlowScript.computer_tracker_free_width(1920.0, 1.0))
	await process_frame
	_check(tracker.is_compact() and tracker.get_child(0).visible, "1920x1080 shows the compact tracker")
	_check(not tracker.get_model_preview().visible, "the compact tracker drops its model")
	_check(tracker.get_title_text() == "Prueba de misiones", "the compact tracker keeps the title")
	var visible_rows := 0
	for row: MissionTaskRow in tracker.get_task_rows():
		if row.visible:
			visible_rows += 1
	_check(visible_rows == 1, "the compact tracker keeps only the current task (%d rows)" % visible_rows)
	# A monitor wider than the screen leaves nothing: the tracker hides.
	tracker.set_overlay_open(true, SessionFlowScript.computer_tracker_free_width(1280.0, 1.0))
	await process_frame
	_check(tracker.is_hidden_for_lack_of_room() and not tracker.get_child(0).visible, "1280 wide hides the tracker")
	# Leaving the view restores the regular tracker.
	tracker.set_overlay_open(false)
	await process_frame
	_check(not tracker.is_compact() and tracker.get_child(0).visible and tracker.get_model_preview().visible,
		"closing the view restores the regular tracker")
	_check(SessionFlowScript.computer_tracker_free_width(1600.0, 1.0) == 1.0, "a monitor that fills the screen yields 1.0, never 0")

	if _failures == 0:
		print("PASS test_tracker_computer_dock")
	else:
		printerr("FAIL test_tracker_computer_dock: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _chain() -> MissionChainData:
	var task := MissionTaskData.new()
	task.id = &"walk"
	task.text = "Camina con"
	task.key_actions.append(&"move_forward")
	task.fact = &"event:test_walk"
	task.target = 2.0
	var second := MissionTaskData.new()
	second.id = &"look"
	second.text = "Mira alrededor"
	second.fact = &"event:test_look"
	second.target = 1.0
	var mission := MissionData.new()
	mission.id = &"dock_test"
	mission.title = "Prueba de misiones"
	mission.model_id = &"speedmin"
	mission.tasks.append(task)
	mission.tasks.append(second)
	var chain := MissionChainData.new()
	chain.missions.append(mission)
	return chain


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
