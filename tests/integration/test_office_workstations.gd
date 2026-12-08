extends SceneTree

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	root.add_child(app)
	var flow := app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	var intro: Control = app.presentation_mount.get_node(^"IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	assert(flow.company.get_candidates().is_empty())
	var door: Node3D = flow._world.office_entrance(&"startup")
	door._toggle(&"playtest_door", flow._player)
	assert(door.access_locked and not door.is_open)
	flow.economy.credit(120000, &"office_workstation_test")
	var balance: int = flow.economy.get_balance()
	door._toggle(&"playtest_door", flow._player)
	assert(door.is_open and not door.access_locked)
	assert(flow.economy.get_balance() == balance - 5000)
	flow._open_office(&"startup")
	assert(flow.economy.get_balance() == balance - 5000)
	_check_capacity(flow, &"startup_f0_front", 10)

	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var desk_at := startup.to_global(Vector3(-1.0, 0.12, 1.55))
	var desk := _place(flow, &"escritorio", desk_at)
	var desk_model: Node3D = flow._placed_furniture[desk]
	var bounds: AABB = flow._world._bounds(desk_model)
	var desk_id: StringName = flow._office_station_id(desk)
	assert(flow.company.get_hiring_capacity() == 0)
	_place(flow, &"computer_desktop", desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0)))
	var sofa := _place(flow, &"sofa_un_puesto", desk_at + Vector3(0, 0, 0.75))
	assert(flow.company.get_hiring_capacity() == 0 and not flow._office_ready.has(desk_id))
	assert(flow._store_furniture(sofa))
	var chair := _place(flow, &"silla_gaming", desk_at + Vector3(0, 0, 0.75))
	assert(flow.company.get_hiring_capacity() == 1 and flow._office_ready.has(desk_id))

	var candidate: StringName = flow.company.get_candidates()[0].id
	flow._phone.hire_requested.emit(candidate)
	var employee: Dictionary = flow.company.get_employees()[0]
	assert(employee.station_id == &"" and flow.company.get_hiring_capacity() == 0)
	var saved: Dictionary = flow.company.to_save()
	assert(flow.company.from_save(saved))
	flow._open_office_assignment(desk)
	assert(flow._view == flow.View.OFFICE_ASSIGNMENT)
	flow._assign_office_employee(0)
	flow._office_assignment.hide()
	assert(flow.company.get_employees()[0].station_id == desk_id and flow._office_markers.has(desk))
	assert(flow._store_furniture(chair))
	assert(not flow._office_ready.has(desk_id) and not flow._office_markers.has(desk))

	flow._open_office(&"enterprise")
	assert(flow.progression.has_reached(&"enterprise"))
	assert(flow._enterprise_furniture_missing().contains("mesa de reuniones"))
	var enterprise: Node3D = flow._world.get_node(^"EnterpriseOffice")
	var table_at := enterprise.to_global(Vector3(0.0, 0.12, 1.35))
	_place(flow, &"mesa_reuniones", table_at)
	assert(flow._enterprise_furniture_missing().contains("silla"))
	_place(flow, &"silla", table_at + Vector3(0, 0, 0.95))
	assert(flow._enterprise_furniture_missing().is_empty())
	_check_capacity(flow, &"enterprise_f0_front", 24)

	print("PASS test_office_workstations: access, furniture, hiring, assignment and meeting seats.")
	quit()


func _place(flow: Node, product: StringName, origin: Vector3) -> int:
	assert(flow._inventory.grant(product) == 1)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, Transform3D(Basis.IDENTITY, origin))
	assert(flow._placed_furniture.has(unit))
	return unit


func _check_capacity(flow: Node, room: StringName, expected: int) -> void:
	var desks := {}
	for index in 32:
		desks[StringName("desk_unit_%d" % (10000 + index))] = room
	flow._office_ready = desks
	flow._sync_office_team()
	assert(flow.company.get_hiring_capacity() == expected)
	flow._refresh_office_layout()
