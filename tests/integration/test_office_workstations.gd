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
	flow.company.set_run_seed(1337)
	var door: Node3D = flow._world.office_entrance(&"startup")
	var startup_fee: int = flow.progression.get_promotion_fee(&"startup")
	var enterprise_door: Node3D = flow._world.office_entrance(&"enterprise")
	var enterprise_fee: int = flow.progression.get_promotion_fee(&"enterprise")
	assert(not door._targets.is_empty() and not enterprise_door._targets.is_empty())
	for target: WorldInteractable in door._targets:
		assert(target.get_prompt_text() == "Comprar Startup" and target.prompt_price == startup_fee)
	for target: WorldInteractable in enterprise_door._targets:
		assert(target.get_prompt_text() == "Comprar Enterprise" and target.prompt_price == enterprise_fee)
	door._toggle(&"playtest_door", flow._player)
	assert(door.access_locked and not door.is_open)
	flow.economy.credit(120000, &"office_workstation_test")
	var balance: int = flow.economy.get_balance()
	door._toggle(&"playtest_door", flow._player)
	# Buying only unlocks the physical door; it stays shut until the next
	# interaction (or the player walks into the passage).
	assert(not door.access_locked and not door.is_open)
	door._toggle(&"playtest_door", flow._player)
	assert(door.is_open and not door.access_locked)
	for target: WorldInteractable in door._targets:
		assert(target.get_prompt_text() == door.OPEN_PROMPT and target.prompt_price == 0)
	assert(enterprise_door._targets[0].prompt_price == enterprise_fee)
	assert(flow.economy.get_balance() == balance - 5000,
		"Startup access balance expected %d, got %d" % [balance - 5000, flow.economy.get_balance()])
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
	var laptop := _place(flow, &"computer_desktop", desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0)))
	var sofa := _place(flow, &"sofa_un_puesto", desk_at + Vector3(0, 0, 0.75))
	assert(flow.company.get_hiring_capacity() == 0 and not flow._office_ready.has(desk_id))
	assert(flow._store_furniture(sofa))
	var chair := _place(flow, &"silla_gaming", desk_at + Vector3(0, 0, 0.75))
	assert(flow.company.get_hiring_capacity() == 1 and flow._office_ready.has(desk_id))

	var developers: Array = flow.company.get_candidates().filter(func(entry: Dictionary) -> bool:
		return entry.role == CompanyState.ROLE_DEVELOPMENT)
	var candidate: StringName = developers[0].id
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
	var marker: Node3D = flow._office_markers[desk]
	assert(marker.get_node_or_null(^"SeatedEmployee") != null)
	await physics_frame
	await physics_frame
	_check_worker_animation(flow, marker.get_node(^"SeatedEmployee"), door, employee.id)
	assert(flow._phone.team_app == &"crews")
	var salary: int = employee.salary
	var wallet: int = flow.economy.get_balance()
	# Accept the offer before opening the pay box so the modal mounts its "Asignar"
	# row (office actions list active/late projects, not offers).
	var project: StringName = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)[0]
	assert(flow.contracts.accept(project, 1))
	flow._open_pay_box(employee.id)
	var actions: Control = flow._office_actions
	assert(flow._view == flow.View.PAY_BOX and actions.visible)
	var amount := _office_control(actions, "SpinBox") as SpinBox
	amount.value = salary * 2 + 1
	_office_button(actions, "Depositar").pressed.emit()
	assert(flow.economy.get_balance() == wallet - salary * 2 - 1)
	assert(flow.company.get_pay_box(employee.id).balance == salary + 1)
	var funded: Dictionary = flow.company.to_save()
	assert(flow.company.from_save(funded))
	_office_button(actions, "Asignar").pressed.emit()
	assert(flow.company.get_employees()[0].project_id == project)
	flow._open_computer_actions(laptop)
	assert(flow._active_computer_station == desk_id)
	assert(actions.visible, "Opening a computer interaction opens the workstation modal")
	var tier_two: Button = _office_tool_button(actions, "OpenVibe")
	tier_two.pressed.emit()
	assert(flow.company.get_tool_tier(desk_id) == 2, "Installing a tool enables workstation production")
	flow._office_actions.close_dialog()
	flow.contracts.add_work(project, flow.contracts.get_remaining_work(project) - 0.01)
	var before_delivery: int = flow.economy.get_balance()
	flow.company.set_player_room(flow._office_ready[desk_id])
	flow.company.advance_hour(10)
	assert(flow.contracts.get_status(project) == ContractsState.STATUS_DELIVERED)
	assert(flow.economy.get_balance() > before_delivery)
	assert(flow._phone.get_crews_messages().any(func(message: Dictionary) -> bool:
		return String(message.id).begins_with("staff_delivered_")))
	flow.company.advance_day(2)
	assert(flow.company.get_pay_box(employee.id).balance == 1)
	flow.company.advance_day(3)
	assert(flow.company.get_pay_box(employee.id).missed == 3)
	assert(flow._phone.get_crews_messages().any(func(message: Dictionary) -> bool:
		return String(message.id).begins_with("pay_notice_")))
	assert(flow.company.deposit_pay(employee.id, salary))
	assert(flow.company.get_pay_box(employee.id).paid == 3)
	assert(flow._store_furniture(chair))
	assert(not flow._office_ready.has(desk_id) and not flow._office_markers.has(desk))

	flow._open_office(&"enterprise")
	assert(flow.progression.has_reached(&"enterprise"))
	assert(flow._enterprise_furniture_missing().contains("mesa de reuniones"))
	var enterprise: Node3D = flow._world.get_node(^"EnterpriseOffice")
	var upper_route: PackedVector3Array = flow._world.office_staff_route(
		&"enterprise_f2_front", enterprise.to_global(Vector3(0.4, 6.58, 2.0)), enterprise.global_basis.z)
	assert(upper_route.size() >= 16 and upper_route[0].y - upper_route[-1].y > 5.0)
	var table_at := enterprise.to_global(Vector3(0.0, 0.12, 1.35))
	_place(flow, &"mesa_reuniones", table_at)
	assert(flow._enterprise_furniture_missing().contains("silla"))
	# A chair counts only when it looks at the table (X-D3): the model front is +Z.
	_place(flow, &"silla", table_at + Vector3(0, 0, 0.95), PI)
	assert(flow._enterprise_furniture_missing().is_empty())
	_check_capacity(flow, &"enterprise_f0_front", 24)
	_place(flow, &"silla", desk_at + Vector3(0, 0, 0.75))
	flow.company.advance_day(4)
	# PR #355: an unseated employee no longer accrues missed days or resigns for
	# unpaid days (the box keeps its settled balance and the employee stays hired).
	assert(flow.company.get_pay_box(employee.id).missed == 0)
	flow.company.advance_day(5)
	assert(not flow.company.get_employees().is_empty())
	_check_staff_notifications(flow)

	print("PASS test_office_workstations: access, furniture, hiring, assignment and meeting seats.")
	quit()


func _check_worker_animation(flow: Node, worker: Node3D, door: Node3D, employee_id: StringName) -> void:
	worker.set_process(false)
	if door._motion != null:
		door._motion.kill()
	door._apply(1.0)
	worker.update_shift(true, false, true)
	assert(worker._path.size() > 5)
	for frame in 250:
		worker._process(0.16)
	assert(worker._state == worker.State.SEATED)
	worker.update_shift(true, true, true)
	worker._process(0.2)
	assert(worker._animation.current_animation == &"CelularSentado" and worker.is_showing_phone())
	_check_proximity_startle(flow, worker, employee_id)
	assert(worker._animation.current_animation == &"Pillado")
	for frame in 20:
		worker._process(0.14)
	assert(not worker.is_showing_phone() and worker._pose_clip == &"Sentarse")
	_check_startle_reach(flow, worker)
	worker.update_shift(false, false, false)
	for frame in 270:
		worker._process(0.16)
	assert(worker._state == worker.State.AWAY and not worker.visible)


func _check_proximity_startle(flow: Node, worker: Node3D, employee_id: StringName) -> void:
	# The schedule only keeps a worker on shift from WORK_START_MINUTE (#418); the run
	# reaches this check earlier in the morning, so it sets a working hour and restores it.
	var clock_before: Dictionary = flow.session.clock.to_save()
	flow.session.clock.from_save({
		GameClock.SAVE_KEY_DAY: flow.session.clock.get_day(),
		GameClock.SAVE_KEY_ELAPSED: float(10 - GameClock.WAKE_HOUR) * GameClock.REAL_SECONDS_PER_GAME_HOUR,
	})
	flow.company._employees[employee_id].distracted = true
	flow.company.team_changed.emit()
	flow._room = worker.get_room()
	var original_position: Vector3 = flow._player.global_position
	flow._player.global_position = worker.global_position + Vector3(flow.OFFICE_STARTLE_RADIUS + 0.5, 0.0, 0.0)
	flow._update_office_schedule()
	assert(flow.company.is_employee_distracted(employee_id), "a worker across the room keeps watching ScrollTok")
	flow._player.global_position = worker.global_position + Vector3(1.0, 0.0, 0.0)
	flow._update_office_schedule()
	assert(not flow.company.is_employee_distracted(employee_id), "walking up startles the worker back to work")
	flow._player.global_position = original_position
	flow.session.clock.from_save(clock_before)


func _check_startle_reach(flow: Node, worker: Node3D) -> void:
	var original_room: StringName = flow._room
	var original_position: Vector3 = flow._player.global_position
	flow._room = worker.get_room()
	flow._player.global_position = worker.global_position + Vector3(1.0, 0.0, 0.0)
	assert(flow._within_startle_reach(worker), "a worker on the same floor and within a few metres is startled")
	flow._player.global_position = worker.global_position + Vector3(flow.OFFICE_STARTLE_RADIUS + 0.5, 0.0, 0.0)
	assert(not flow._within_startle_reach(worker), "a worker across the room is not startled")
	flow._player.global_position = worker.global_position + Vector3(0.0, 3.0, 0.0)
	assert(flow._within_startle_reach(worker), "vertical distance alone does not extend the horizontal reach")
	flow._room = &"another_room"
	flow._player.global_position = worker.global_position
	assert(not flow._within_startle_reach(worker), "a worker on another floor is not startled")
	flow._room = original_room
	flow._player.global_position = original_position


func _check_staff_notifications(flow: Node) -> void:
	var audio: Node = flow._audio
	var before: int = audio.get_play_count(&"notification")
	var vitals: VitalsState = flow.app.get_player_vitals()
	var stress: float = vitals.get_bar_value(&"stress")
	# A staff message that announces itself plays the notification and adds stress.
	var notify_message: Array[Dictionary] = [{"id": &"test_notify", "author": "Equipo", "body": "Prueba", "unread": true, "notify": true}]
	flow._show_staff_messages(notify_message)
	assert(audio.get_play_count(&"notification") == before + 1)
	assert(vitals.get_bar_value(&"stress") > stress)
	var station := &"desk_unit_5000"
	# Two ready desks: the run's earlier unseated employee still counts as a pending
	# hire, so one spare desk is reserved and the admin needs a second.
	flow._office_ready = {station: &"startup_f0_front", &"desk_unit_5001": &"startup_f0_front"}
	flow._sync_office_team()
	var candidates: Array = flow.company.get_candidates().filter(func(entry: Dictionary) -> bool:
		return entry.role == CompanyState.ROLE_COORDINATION)
	var admin: StringName = flow.company.hire(candidates[0].id)
	assert(flow.company.assign_workstation(admin, station))
	assert(flow.company.assign_admin_duty(admin, &""))
	var salary: int = int(_employee(flow, admin)["salary"])
	assert(flow.company.deposit_pay(admin, salary))
	var wallet: int = flow.economy.get_balance()
	assert(flow.economy.charge_obligation(wallet + 1, &"office_modal_negative_balance_test"))
	flow._open_pay_box(admin)
	assert(flow.economy.get_balance() == -1 and flow._view == flow.View.PAY_BOX and flow._office_actions.visible,
		"A negative wallet balance does not block opening an employee pay box")
	flow._office_actions.close_dialog()
	assert(flow.economy.credit(wallet + 1, &"office_modal_negative_balance_recovery"))
	flow._open_pay_box(admin)
	assert(flow._view == flow.View.PAY_BOX and flow._office_actions.visible)
	_office_button(flow._office_actions, "Asignar a Coordinación de equipo").pressed.emit()
	assert(_employee(flow, admin).get("admin_duty", &"") == &"crews")
	stress = vitals.get_bar_value(&"stress")
	# A silent staff message (an admin reply) adds no notification and no stress.
	var silent_message: Array[Dictionary] = [{"id": &"test_silent", "author": "Equipo", "body": "Otra prueba", "unread": false, "notify": false}]
	flow._show_staff_messages(silent_message)
	assert(audio.get_play_count(&"notification") == before + 1)
	assert(is_equal_approx(vitals.get_bar_value(&"stress"), stress))
	var crews_before: Array[Dictionary] = flow._phone.get_crews_messages()
	assert(not crews_before.is_empty())
	assert(flow.company.from_save(flow.company.to_save()))
	flow._sync_office_team()
	assert(flow._phone.get_crews_messages().size() == crews_before.size(), "Reload does not duplicate Crews messages")


func _place(flow: Node, product: StringName, origin: Vector3, yaw := 0.0) -> int:
	assert(flow._inventory.grant(product) == 1)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, Transform3D(Basis(Vector3.UP, yaw), origin))
	assert(flow._placed_furniture.has(unit))
	return unit


func _office_control(office_actions: Node, type: String) -> Control:
	return office_actions.find_children("*", type, true, false).front() as Control


func _office_button(office_actions: Node, text: String) -> Button:
	for button: Button in office_actions.find_children("*", "Button", true, false):
		if button.text.contains(text):
			return button
	assert(false, "Office action button not found: %s" % text)
	return null


## The computer modal installs tiers through generic "Instalar" buttons; the tool
## name lives in the tooltip (e.g. "Instalar OpenVibe · 150").
func _office_tool_button(office_actions: Node, tool_name: String) -> Button:
	for button: Button in office_actions.find_children("*", "Button", true, false):
		if button.tooltip_text.contains(tool_name):
			return button
	assert(false, "Office tool button not found: %s" % tool_name)
	return null


func _employee(flow: Node, employee_id: StringName) -> Dictionary:
	for entry: Dictionary in flow.company.get_employees():
		if entry["id"] == employee_id:
			return entry
	return {}


func _check_capacity(flow: Node, room: StringName, expected: int) -> void:
	var desks := {}
	for index in 32:
		desks[StringName("desk_unit_%d" % (10000 + index))] = room
	flow._office_ready = desks
	flow._sync_office_team()
	assert(flow.company.get_hiring_capacity() == expected)
	flow._refresh_office_layout()
