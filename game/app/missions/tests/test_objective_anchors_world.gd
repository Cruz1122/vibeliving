extends SceneTree
## Objective anchors against the real world map (T-306, review of P-34): the
## pay box and the meeting table the session builds are found through the real
## `World.interaction_points()`, not through a fake that returns what the test says.
##
## Run with:
##   godot --headless --path . -s res://game/app/missions/tests/test_objective_anchors_world.gd

const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const CHAIN: MissionChainData = preload("res://game/content/missions/mission_chain.tres")
## Pay box mesh bounds, as the session builds it for each employee desk.
const PAY_BOX_BOUNDS := AABB(Vector3(-0.115, 0.0, -0.075), Vector3(0.23, 0.12, 0.15))

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := MAP.instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var anchors := ObjectiveAnchors.new()
	anchors.configure(world)

	_check(not anchors.select(&"pay_box", Vector3.ZERO), "the map has no pay box before an employee gets a desk")
	_check(not anchors.select(&"meeting_table", Vector3.ZERO), "the map has no meeting table before one is placed")

	var near_desk := _desk(world, Vector3(40.0, 0.0, 12.0))
	var far_desk := _desk(world, Vector3(60.0, 0.0, 30.0))
	for desk: Node3D in [near_desk, far_desk]:
		world._target(desk, PAY_BOX_BOUNDS, &"office_pay_box", "Caja de nómina", Vector3.ZERO)
	_check(anchors.select(&"pay_box", near_desk.global_position), "the pay box alias resolves against the real world")
	_check(anchors.get_interactable_id() == &"office_pay_box", "pay_box is the office_pay_box interactable")
	_check(anchors.get_target_position().distance_to(near_desk.global_position) < 1.0,
		"the pay box anchor sits on the nearest desk")
	anchors.select(&"pay_box", far_desk.global_position)
	_check(anchors.get_target_position().distance_to(far_desk.global_position) < 1.0,
		"the pay box anchor follows the player to the desk nearest to them")

	var table := _desk(world, Vector3(44.0, 0.0, 16.0))
	world._target(table, AABB(Vector3(-0.8, 0.0, -0.4), Vector3(1.6, 0.75, 0.8)), &"daily_table",
		"Iniciar reunión diaria · 09:00 a 13:00", Vector3(0.2, 0.2, 0.2))
	_check(anchors.select(&"meeting_table", Vector3.ZERO), "the meeting table alias resolves against the real world")
	_check(anchors.get_interactable_id() == &"daily_table", "meeting_table is the daily_table interactable")
	_check(anchors.get_target_position().distance_to(table.global_position) < 1.5,
		"the meeting table anchor sits on the table")

	var points: Array[Dictionary] = world.interaction_points()
	for task_ref: Array in [[&"m10_people_pretending", &"fund"], [&"m10_people_pretending", &"daily"]]:
		var task := _task(task_ref[0], task_ref[1])
		_check(task != null and not task.target_anchor.is_empty(), "%s/%s has an anchor" % task_ref)
		if task != null:
			_check(anchors.select_task(task, Vector3.ZERO) and _has_point(points, anchors.get_interactable_id()),
				"%s/%s anchor %s is a real interaction point" % [task_ref[0], task_ref[1], task.target_anchor])
	# The company doors are not in the bare map (the session adds them), so only the shops are checked.
	for static_id: StringName in [&"shop_d2", &"shop_ntronix"]:
		_check(_has_point(points, static_id), "the street map builds the %s anchor of the chain" % static_id)
	world.free()
	if _failures == 0:
		print("PASS test_objective_anchors_world")
	else:
		printerr("FAIL test_objective_anchors_world: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _desk(world: Node3D, at: Vector3) -> Node3D:
	var desk := Node3D.new()
	world.add_child(desk)
	desk.global_position = at
	return desk


func _has_point(points: Array[Dictionary], id: StringName) -> bool:
	for point: Dictionary in points:
		if StringName(point.get("id", &"")) == id:
			return true
	return false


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
		printerr("FAIL test_objective_anchors_world: %s" % message)
