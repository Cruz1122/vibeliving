extends SceneTree

const MAIN := preload("res://game/app/main.tscn")
const FIXTURE := "res://game/core/save/tests/fixtures/game_v1_0_0.save"
const PROJECT := &"startup_01_rutas_nuberapida"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://v1_0_compat_%d_%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.copy_absolute(FIXTURE, path) != OK:
		printerr("FAIL test_v1_0_save_compat: cannot copy the v1.0.0 fixture")
		quit(1)
		return
	var app := MAIN.instantiate() as AppRoot
	app.save_path = path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"READY", "the title offers Continue for v1.0.0")
	title.continue_requested.emit()
	_check(title.get_save_status() == &"READY", "all providers accept the v1.0.0 save")
	if _failures == 0:
		title.exit_transition_finished.emit()
		_check_run(app.get_node("SessionFlow"))
		var hud: Control = app.presentation_mount.get_node("Hud")
		_check(hud.get_day() == 3 and hud.get_balance() == 13970, "Continue refreshes the HUD")
	app.free()
	DirAccess.remove_absolute(path)
	if _failures == 0:
		print("PASS test_v1_0_save_compat")
	quit(0 if _failures == 0 else 1)


func _check_run(flow: Node) -> void:
	_check(flow.session.clock.get_day() == 3 and flow.session.clock.get_hour() == 8, "day 3 starts at 08:00")
	_check(flow.economy.get_balance() == 13970, "loading does not repeat rent or payroll")
	_check(flow.progression.get_stage() == &"startup", "Startup remains unlocked")
	_check(flow.contracts.get_status(&"intro_dashboard_chispazo") == &"delivered", "intro stays delivered")
	_check(flow.attributes.get_delivered_contracts() == 1, "the delivery counts once")
	_check(flow.contracts.get_clients().get_esteem(&"client_camila_tellez") == 58.0, "client esteem survives")
	_check(flow.contracts.get_status(PROJECT) == &"active", "the assigned project stays active")
	_check(flow.contracts.get_work_done(PROJECT) == 12.0, "the project keeps its progress")
	_check(flow.contracts.get_status(&"startup_02_pagos_finmagica") == &"ready", "the finished work awaits delivery")
	_check(flow.contracts.get_status(&"startup_03_habitos_saludclick") == &"offer", "the offer remains open")

	var placed: Dictionary = flow._inventory.placed_furniture()
	var products := {6: &"escritorio", 7: &"computer_desktop", 8: &"silla_gaming"}
	for unit: int in products:
		_check(placed.has(unit) and flow._inventory.item_product(unit) == products[unit], "%s stays placed" % products[unit])
		_check(flow._placed_furniture.has(unit), "the world mounts %s" % products[unit])
	_check(flow._office_ready.get(&"desk_unit_6") == &"startup_f0_front", "the desk is usable in Startup")
	var employees: Array = flow.company.get_employees()
	_check(employees.size() == 1, "one employee returns")
	if not employees.is_empty():
		var employee: Dictionary = employees[0]
		_check(employee.id == &"employee_1" and employee.station_id == &"desk_unit_6", "the employee keeps the desk")
		_check(employee.project_id == PROJECT and employee.salary == 300, "the employee keeps the project and salary")
		var box: Dictionary = flow.company.to_save().get("pay_boxes", {}).get(employee.id, {})
		_check(box.get("acknowledged", null) == false and int(box.get("missed", -1)) >= 0,
			"a v1.0.0 pay box loads with the acknowledgment defaulted")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_v1_0_save_compat: %s" % message)
