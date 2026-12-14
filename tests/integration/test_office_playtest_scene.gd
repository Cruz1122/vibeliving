extends SceneTree
## Verifies the quick office scene boots with a hired worker already seated at a
## desk with its laptop and chair, payroll covered, and one active contract
## waiting to be assigned. Run:
##   godot --headless --path . -s res://tests/integration/test_office_playtest_scene.gd

const OFFICE_PLAYTEST := preload("res://game/app/office_playtest.tscn")
const ROOM := &"startup_f0_front"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := OFFICE_PLAYTEST.instantiate() as Node
	root.add_child(scene)
	for _frame in 12:
		await process_frame
	var flow := scene.get_node_or_null(^"SessionFlow")
	if flow == null:
		_fail("SessionFlow missing")
		_finish()
		return
	_check(flow.progression.get_stage() == &"startup", "scene unlocks the Startup stage")
	_check(flow.session.clock.get_hour() * 60 + flow.session.clock.get_minute() >= CompanyState.WORK_START_MINUTE,
		"scene starts at the workday start, so the seated worker is on shift")
	_check(flow._office_layout.desks.size() == 1, "scene places exactly one desk")
	if flow._office_layout.desks.is_empty():
		_finish()
		return
	var unit: int = flow._office_layout.desks.keys()[0]
	var desk: Dictionary = flow._office_layout.desks[unit]
	_check(desk.get("room") == ROOM, "desk sits in the Startup front room")
	_check(desk.get("missing", []).is_empty(), "desk has its chair and laptop")
	var station: StringName = flow._office_station_id(unit)
	_check(flow._office_ready.has(station), "desk is a ready station")

	var employees: Array = flow.company.get_employees()
	_check(employees.size() == 1, "one employee is hired")
	if not employees.is_empty():
		var employee: Dictionary = employees[0]
		_check(employee.station_id == station, "employee occupies the desk station")
		_check(employee.can_work, "today's payroll is covered")
		_check(flow.company.get_pay_box(employee.id).paid == flow.session.clock.get_day(),
			"pay box is settled for the current day")

	var marker: Node3D = flow._office_markers.get(unit)
	_check(marker != null, "seated employee marker exists")
	if marker != null:
		var worker := marker.get_node_or_null(^"SeatedEmployee")
		_check(worker != null, "worker avatar is mounted")
		if worker != null:
			_check(worker._state == worker.State.SEATED, "worker is already seated, not walking")
			_check(worker.visible, "seated worker is visible")

	_check(flow._world.office_room_at(flow._player.global_position + Vector3.UP * 0.5) == ROOM,
		"player starts inside the office, facing the desk")
	_check(flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).size() >= 1,
		"one active contract waits in Crews")
	_finish()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	printerr("FAILED test_office_playtest_scene: %s" % message)


func _finish() -> void:
	if _failures > 0:
		quit(1)
		return
	print("PASS test_office_playtest_scene")
	quit(0)
