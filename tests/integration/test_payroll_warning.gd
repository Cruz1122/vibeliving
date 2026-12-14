extends SceneTree
## Integration test for the 09:00 pay-box payroll Crews warning (T-506, GDD-D1).
## While an employee's pay box is unpaid at 09:00, Crews posts a warning naming
## the employee and the deadline, without duplicating it at later hours or
## firing for paid employees.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_payroll_warning.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	root.add_child(app)
	var flow: Node = app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	var intro: Control = app.presentation_mount.get_node(^"IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	# Unlock Startup and build one ready workstation.
	flow.economy.credit(20000, &"payroll_warning_test")
	var door: Node3D = flow._world.office_entrance(&"startup")
	door._toggle(&"playtest_door", flow._player)
	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var desk_at := startup.to_global(Vector3(-1.0, 0.12, 1.55))
	var desk: int = _place(flow, &"escritorio", desk_at)
	var desk_model: Node3D = flow._placed_furniture[desk]
	var bounds: AABB = flow._world._bounds(desk_model)
	_place(flow, &"computer_desktop", desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0)))
	_place(flow, &"silla_gaming", desk_at + Vector3(0, 0, 0.75))

	# Hire and seat one employee, leaving their pay box unpaid.
	var candidate: StringName = flow.company.get_candidates()[0]["id"]
	flow._phone.hire_requested.emit(candidate)
	flow._open_office_assignment(desk)
	flow._assign_office_employee(0)
	flow._office_assignment.hide()
	var employee: Dictionary = flow.company.get_employees()[0]
	var emp_id: StringName = employee["id"]
	var emp_name: String = employee["display_name"]
	var salary: int = int(employee["salary"])

	# At 09:00 on day 1 with an unpaid pay box, Crews posts a warning naming
	# the employee and the day deadline.
	flow._on_hour_changed(9)
	var day1_id := StringName("payroll_warning_%s_1" % emp_id)
	var day1_msg := _find_crews_message(flow._phone, day1_id)
	_check(not day1_msg.is_empty(), "09:00 unpaid pay box posts a Crews warning (%s)" % day1_id)
	_check(str(day1_msg.get("body", "")).contains(emp_name),
		"Crews warning names the employee '%s', got '%s'" % [emp_name, day1_msg.get("body", "")])
	_check(str(day1_msg.get("body", "")).contains("día 1"),
		"Crews warning names the deadline (día 1), got '%s'" % day1_msg.get("body", ""))

	# Later hours on the same day do not add another payroll warning.
	var count_after_9: int = _count_payroll_warnings(flow._phone)
	flow._on_hour_changed(12)
	_check(_count_payroll_warnings(flow._phone) == count_after_9,
		"12:00 does not post a duplicate payroll warning")

	# Fund the pay box for day 1 and day 2, advance to day 2, and check 09:00: no warning.
	_check(flow.company.deposit_pay(emp_id, salary * 2), "pay box funded for days 1 and 2")
	flow.session.clock.sleep()
	flow._on_hour_changed(9)
	var day2_id := StringName("payroll_warning_%s_2" % emp_id)
	_check(_find_crews_message(flow._phone, day2_id).is_empty(),
		"paid employee receives no 09:00 payroll warning on day 2")

	# Leave day 3 unpaid, advance to day 3, and check 09:00: warning returns naming day 3.
	flow.session.clock.sleep()
	flow._on_hour_changed(9)
	var day3_id := StringName("payroll_warning_%s_3" % emp_id)
	var day3_msg := _find_crews_message(flow._phone, day3_id)
	_check(not day3_msg.is_empty(), "unpaid day 3 posts a fresh 09:00 Crews warning (%s)" % day3_id)
	_check(str(day3_msg.get("body", "")).contains(emp_name) and str(day3_msg.get("body", "")).contains("día 3"),
		"day 3 warning names employee and deadline, got '%s'" % day3_msg.get("body", ""))
	_check(str(day3_msg.get("body", "")).contains("renuncia"),
		"day 3 warning after missed settlement warns of resignation risk, got '%s'" % day3_msg.get("body", ""))

	app.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS test_payroll_warning")
	else:
		printerr("FAIL test_payroll_warning: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _place(flow: Node, product: StringName, origin: Vector3, yaw := 0.0) -> int:
	assert(flow._inventory.grant(product) == 1)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, Transform3D(Basis(Vector3.UP, yaw), origin))
	assert(flow._placed_furniture.has(unit))
	return unit


func _find_crews_message(phone: Control, target_id: StringName) -> Dictionary:
	for message: Dictionary in phone.get_crews_messages():
		if message.get("id", &"") == target_id:
			return message
	return {}


func _count_payroll_warnings(phone: Control) -> int:
	var count := 0
	for message: Dictionary in phone.get_crews_messages():
		if String(message.get("id", &"")).begins_with("payroll_warning_"):
			count += 1
	return count


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	printerr("  failed: %s" % message)
