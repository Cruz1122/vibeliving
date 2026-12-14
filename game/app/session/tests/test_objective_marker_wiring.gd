extends SceneTree
## Objective marker wiring (T-306, TUT-001, UX-D6): the driver the session runs
## each frame shows the marker toward the next task's anchor only in the world
## view, hides it when the player focuses that interactable or the task has no
## anchor, and honours the objective_markers preference.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_objective_marker_wiring.gd

const DRIVER_PATH := "res://game/app/missions/objective_marker_driver.gd"
const MARKER_PATH := "res://game/presentation/missions/scripts/objective_marker.gd"
const CHAIN: MissionChainData = preload("res://game/content/missions/mission_chain.tres")
const SESSION_FLOW_PATH := "res://game/app/session/session_flow.gd"
## Location tasks and the interactable each one points at (C-4).
const ANCHORED: Array[Array] = [
	[&"m03_basic_consumerism", &"focus", &"shop_d2"],
	[&"m04_dashboard_nobody_asked", &"sit", &"computer"],
	[&"m05_sleep_for_the_weak", &"sleep_after_delivery", &"bed"],
	[&"m09_startup_pretend", &"buy_startup", &"door_startup"],
	[&"m09_startup_pretend", &"computer", &"shop_ntronix"],
	[&"m10_people_pretending", &"daily", &"meeting_table"],
	[&"m13_enterprise_top_floor", &"buy_enterprise", &"door_enterprise"],
]


class FakeWorld:
	extends Node
	var points: Array[Dictionary] = []
	var calls := 0

	func interaction_points() -> Array[Dictionary]:
		calls += 1
		return points


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_chain_anchors()
	_test_session_mounts_the_driver()
	var script: GDScript = load(DRIVER_PATH) if ResourceLoader.exists(DRIVER_PATH) else null
	_check(script != null, "objective_marker_driver.gd exists")
	if script != null:
		await _test_driver(script)
		await _test_retries_unresolved_anchor(script)
	if _failures == 0:
		print("PASS test_objective_marker_wiring")
	else:
		printerr("FAIL test_objective_marker_wiring: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_chain_anchors() -> void:
	for entry: Array in ANCHORED:
		var task := _task(entry[0], entry[1])
		_check(task != null and task.get("target_anchor") == entry[2],
			"%s/%s points at %s" % [entry[0], entry[1], entry[2]])


func _test_session_mounts_the_driver() -> void:
	var source := FileAccess.get_file_as_string(SESSION_FLOW_PATH)
	_check(source.contains("ObjectiveMarkerDriver") and source.contains("objective_markers"),
		"the session mounts the marker driver and reads the objective_markers preference")


func _test_driver(script: GDScript) -> void:
	var world := FakeWorld.new()
	world.points.assign([{"at": Vector3(0, 0, -10), "id": &"bed"}, {"at": Vector3(30, 0, 0), "id": &"computer"}])
	root.add_child(world)
	var marker: Control = (load(MARKER_PATH) as GDScript).new()
	root.add_child(marker)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	await process_frame
	var focused := WorldInteractable.new()
	root.add_child(focused)

	var driver: RefCounted = script.new()
	driver.setup(marker, world)
	var mission := MissionData.new()
	mission.id = &"m_test"
	var sleep := _new_task(&"sleep", &"bed")
	var sit := _new_task(&"sit", &"computer")
	var chat := _new_task(&"chat", &"")
	mission.tasks.assign([sleep, sit, chat])
	var progress := {}
	var current := func(task_id: StringName) -> float: return float(progress.get(task_id, 0.0))

	driver.select_next(mission, current, Vector3.ZERO)
	driver.update(true, camera, null)
	_check(marker.is_showing() and not marker.is_edge_arrow(), "the world view shows the marker toward the bed")
	_check(marker.get_distance_text() == "10 m", "the marker shows the distance to the bed")
	driver.update(false, camera, null)
	_check(not marker.is_showing(), "the marker hides outside the world view")
	focused.interactable_id = &"bed"
	driver.update(true, camera, focused)
	_check(not marker.is_showing(), "focusing the anchored bed hides the marker")
	focused.interactable_id = &"computer"
	driver.update(true, camera, focused)
	_check(marker.is_showing(), "focusing another object keeps the marker")

	progress[&"sleep"] = 1.0
	driver.select_next(mission, current, Vector3.ZERO)
	driver.update(true, camera, null)
	_check(marker.is_showing() and marker.is_edge_arrow(), "completing the task moves the marker to the next anchor, off screen")
	progress[&"sit"] = 1.0
	driver.select_next(mission, current, Vector3.ZERO)
	driver.update(true, camera, null)
	_check(not marker.is_showing(), "a task without an anchor hides the marker")
	driver.select_next(null, current, Vector3.ZERO)
	driver.update(true, camera, null)
	_check(not marker.is_showing(), "a finished chain hides the marker")

	progress.clear()
	driver.select_next(mission, current, Vector3.ZERO)
	driver.set_enabled(false)
	driver.update(true, camera, null)
	_check(not marker.is_showing(), "turning objective markers off in options hides them")
	driver.set_enabled(true)
	driver.update(true, camera, null)
	_check(marker.is_showing(), "turning them on shows the marker again")
	for node: Node in [world, marker, camera, focused]:
		node.free()


## A pay box or table built after the task was selected (or right after a load)
## still gets its marker: the driver looks the anchor up again about once a second.
func _test_retries_unresolved_anchor(script: GDScript) -> void:
	var world := FakeWorld.new()
	root.add_child(world)
	var marker: Control = (load(MARKER_PATH) as GDScript).new()
	root.add_child(marker)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	await process_frame
	var driver: RefCounted = script.new()
	driver.setup(marker, world)
	var mission := MissionData.new()
	mission.id = &"m_retry"
	mission.tasks.assign([_new_task(&"fund", &"pay_box")])
	var current := func(_task_id: StringName) -> float: return 0.0
	driver.select_next(mission, current, Vector3.ZERO)
	_check(world.calls == 1 and not marker.is_showing(), "an anchor missing from the world leaves the marker hidden")
	driver.update(false, camera, null, 5.0)
	_check(world.calls == 1, "the world view is required to retry")
	driver.update(true, camera, null, 0.4)
	driver.update(true, camera, null, 0.4)
	_check(world.calls == 1, "the anchor is not looked up again before a second")
	world.points.assign([{"at": Vector3(0, 0, -8), "id": &"office_pay_box"}])
	driver.update(true, camera, null, 0.4)
	_check(world.calls == 2 and marker.is_showing() and marker.get_distance_text() == "8 m",
		"the marker appears once the pay box is built")
	driver.update(true, camera, null, 5.0)
	_check(world.calls == 2, "a resolved anchor is not looked up again")
	driver.select_next(mission, func(_task_id: StringName) -> float: return 1.0, Vector3.ZERO)
	driver.update(true, camera, null, 5.0)
	_check(world.calls == 2 and not marker.is_showing(), "a finished mission neither retries nor shows the marker")
	for node: Node in [world, marker, camera]:
		node.free()


func _new_task(id: StringName, anchor: StringName) -> MissionTaskData:
	var task := MissionTaskData.new()
	task.id = id
	task.fact = StringName("event:%s" % id)
	task.set("target_anchor", anchor)
	return task


func _task(mission_id: StringName, task_id: StringName) -> MissionTaskData:
	for mission: MissionData in CHAIN.missions:
		if mission.id == mission_id:
			for task: MissionTaskData in mission.tasks:
				if task.id == task_id:
					return task
	return null


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_objective_marker_wiring: %s" % message)
