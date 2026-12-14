extends SceneTree
## Integration test for Crews resignation notices (T-509):
## When an employee resigns (from extreme stress or unpaid payroll), SessionFlow
## posts one Crews message naming the employee and the reason.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_resignation_notice.gd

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

	flow.company.set_run_seed(1337)
	flow.economy.credit(40000, &"resignation_notice_test")
	var door: Node3D = flow._world.office_entrance(&"startup")
	door._toggle(&"playtest_door", flow._player)
	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var desk1: int = _place_workstation(flow, startup.to_global(Vector3(-1.0, 0.12, 1.55)))
	var desk2: int = _place_workstation(flow, startup.to_global(Vector3(1.2, 0.12, 1.55)))

	var candidates: Array[Dictionary] = flow.company.get_candidates()
	flow._phone.hire_requested.emit(candidates[0]["id"])
	flow._phone.hire_requested.emit(candidates[1]["id"])
	flow._open_office_assignment(desk1)
	flow._assign_office_employee(0)
	flow._office_assignment.hide()
	flow._open_office_assignment(desk2)
	flow._assign_office_employee(1)
	flow._office_assignment.hide()
	var employees: Array[Dictionary] = flow.company.get_employees()
	var stressed_emp: Dictionary = employees[0]
	var unpaid_emp: Dictionary = employees[1]

	# Fund stressed_emp so only stress resigns them; leave unpaid_emp unpaid.
	_check(flow.company.deposit_pay(stressed_emp["id"], int(stressed_emp["salary"]) * 3), "stressed_emp funded")
	var saved: Dictionary = flow.company.to_save()
	saved["employees"][stressed_emp["id"]]["vitals"]["bars"][&"stress"] = 1.0
	_check(flow.company.from_save(saved), "stressed_emp stress set to 100")

	# Day change 1 -> 2: stressed_emp resigns from stress; unpaid_emp gets missed=2.
	flow.session.clock.sleep()
	var stress_msg := _find_crews_message(flow._phone, StringName("employee_resigned_%s_2" % stressed_emp["id"]))
	_check(not stress_msg.is_empty(), "stress resignation posts a Crews message")
	_check(str(stress_msg.get("body", "")).contains(stressed_emp["display_name"]),
		"stress resignation message names employee '%s', got '%s'" % [stressed_emp["display_name"], stress_msg.get("body", "")])
	_check(str(stress_msg.get("body", "")).contains("estrés"),
		"stress resignation message gives stress reason, got '%s'" % stress_msg.get("body", ""))

	# Day change 2 -> 3: unpaid_emp resigns from unpaid payroll.
	flow.session.clock.sleep()
	var unpaid_msg := _find_crews_message(flow._phone, StringName("employee_resigned_%s_3" % unpaid_emp["id"]))
	_check(not unpaid_msg.is_empty(), "unpaid payroll resignation posts a Crews message")
	_check(str(unpaid_msg.get("body", "")).contains(unpaid_emp["display_name"]),
		"unpaid resignation message names employee '%s', got '%s'" % [unpaid_emp["display_name"], unpaid_msg.get("body", "")])
	_check(str(unpaid_msg.get("body", "")).contains("pago"),
		"unpaid resignation message gives unpaid reason, got '%s'" % unpaid_msg.get("body", ""))

	app.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS test_resignation_notice")
	else:
		printerr("FAIL test_resignation_notice: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _place_workstation(flow: Node, desk_at: Vector3) -> int:
	var desk: int = _place(flow, &"escritorio", desk_at)
	var desk_model: Node3D = flow._placed_furniture[desk]
	var bounds: AABB = flow._world._bounds(desk_model)
	_place(flow, &"computer_desktop", desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0)))
	_place(flow, &"silla_gaming", desk_at + Vector3(0, 0, 0.75))
	return desk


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


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	printerr("  failed: %s" % message)
