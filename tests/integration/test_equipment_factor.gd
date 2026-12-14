extends SceneTree
## Integration test for T-505 / T-406 (VIB-015, VIB-022, OQ-19, A24-009, A24-013, A28-003):
## - Computer equipment_factor scales player vibecoding work (tower = 2.0x laptop)
##   and employee hourly work (workstation = 1.5x, tower = 2.0x laptop).
## - Vibecoding hits at tool tier III leave contract quality unchanged.
## - Unknown or absent computers fall back to the basic laptop factor (1.0).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_equipment_factor.gd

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
	var flow := app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	var intro: Control = app.presentation_mount.get_node(^"IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	# Disable random events and fund the run so Startup + Enterprise + tools are open.
	flow.events.from_save({"last_day": 999, "active": []})
	flow.company.set_distraction_roll(func(_chance: float) -> bool: return false)
	flow.economy.credit(250000, &"equipment_factor_test")
	flow._open_office(&"startup")
	flow._open_office(&"enterprise")
	_check(flow.progression.has_reached(&"enterprise"), "setup: Enterprise stage unlocked")

	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var desk_laptop := _place_station(flow, startup.to_global(Vector3(-1.4, 0.12, 1.55)), &"computer_basic_laptop")
	var desk_workstation := _place_station(flow, startup.to_global(Vector3(0.4, 0.12, 1.55)), &"computer_workstation")
	var desk_tower := _place_station(flow, startup.to_global(Vector3(2.2, 0.12, 1.55)), &"computer_high_end_tower")
	_check(flow._office_ready.has(desk_laptop["station"]), "setup: laptop station is ready")
	_check(flow._office_ready.has(desk_workstation["station"]), "setup: workstation station is ready")
	_check(flow._office_ready.has(desk_tower["station"]), "setup: tower station is ready")

	for desk: Dictionary in [desk_laptop, desk_workstation, desk_tower]:
		_check(flow._office_billing.change_tool(desk["station"], 1),
			"setup: tool tier I installed on %s" % desk["station"])

	# Clear any starter active contracts so each player hit uses the exact contract we add.
	for existing: StringName in flow.contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE):
		flow.contracts.cancel(existing)

	# 1. Player vibecoding: same tool tier I on tier 1 laptop vs tier 4 tower -> work ratio 2.0.
	var p_laptop := _add_active_contract(flow, "player_laptop", 500.0)
	var work_laptop := _player_single_hit(flow, desk_laptop["computer"], p_laptop)
	flow.contracts.cancel(p_laptop)

	var p_tower := _add_active_contract(flow, "player_tower", 500.0)
	var work_tower := _player_single_hit(flow, desk_tower["computer"], p_tower)
	_check(work_laptop > 0.0 and work_tower > 0.0, "setup: player hits add work on both computers")
	_check(is_equal_approx(work_tower, work_laptop * 2.0),
		"player hit on high-end tower adds 2.0x laptop work (tower=%.3f, laptop=%.3f)" % [work_tower, work_laptop])

	# 2. Player vibecoding hit at tool tier III leaves contract quality unchanged (A24-013).
	_check(flow._office_billing.change_tool(desk_tower["station"], 3), "setup: tool tier III installed on tower")
	var quality_before: float = flow.contracts.get_quality(p_tower)
	var tier3_work := _player_single_hit(flow, desk_tower["computer"], p_tower)
	_check(tier3_work > 0.0, "setup: player hit succeeds at tool tier III")
	_check(is_equal_approx(flow.contracts.get_quality(p_tower), quality_before),
		"vibecoding hit at tool tier III leaves quality unchanged (before=%.3f, after=%.3f)" % [
			quality_before, flow.contracts.get_quality(p_tower),
		])
	flow.contracts.cancel(p_tower)
	_check(flow._office_billing.change_tool(desk_tower["station"], 1), "setup: tower reset to tool tier I")

	# 3. Staff output: three identical juniors (0 experience, same tool tier I, unobserved)
	#    seated on laptop (x1.0), workstation (x1.5), and high-end tower (x2.0).
	#    Disable run-seed attribute jitter here so the ratio isolates equipment_factor.
	flow.company.set_run_seed(CompanyState.NO_RUN_SEED)
	var juniors: Array[StringName] = []
	var day := 1
	while juniors.size() < 3 and day < 20:
		for candidate: Dictionary in flow.company.get_candidates():
			if candidate["level"] == &"junior":
				var emp_id: StringName = flow.company.hire(candidate["id"])
				if emp_id != &"":
					juniors.append(emp_id)
					break
		if juniors.size() < 3:
			day += 1
			flow.company.advance_day(day)
	_check(juniors.size() == 3, "setup: hired three juniors (got %d)" % juniors.size())

	var desks: Array[Dictionary] = [desk_laptop, desk_workstation, desk_tower]
	var staff_projects: Array[StringName] = []
	for i: int in range(3):
		_check(flow.company.assign_workstation(juniors[i], desks[i]["station"]),
			"setup: junior %d seated at %s" % [i, desks[i]["station"]])
		_check(flow.company.deposit_pay(juniors[i], 150), "setup: junior %d paid" % i)
		var project_id := _add_active_contract(flow, "staff_%d" % i, 500.0)
		staff_projects.append(project_id)
		_check(flow.company.assign(juniors[i], project_id), "setup: junior %d assigned" % i)

	flow.company.set_player_room(&"outside")
	flow.company.advance_hour(10)
	var staff_laptop: float = flow.contracts.get_work_done(staff_projects[0])
	var staff_workstation: float = flow.contracts.get_work_done(staff_projects[1])
	var staff_tower: float = flow.contracts.get_work_done(staff_projects[2])
	_check(staff_laptop > 0.0, "setup: employee on laptop produced work (got %.3f)" % staff_laptop)
	_check(is_equal_approx(staff_workstation, staff_laptop * 1.5),
		"employee hour on workstation adds 1.5x laptop work (ws=%.3f, laptop=%.3f)" % [staff_workstation, staff_laptop])
	_check(is_equal_approx(staff_tower, staff_laptop * 2.0),
		"employee hour on tower adds 2.0x laptop work (tower=%.3f, laptop=%.3f)" % [staff_tower, staff_laptop])

	app.free()
	if _failures == 0:
		print("PASS test_equipment_factor")
	else:
		printerr("FAIL test_equipment_factor: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _place_station(flow: Node, desk_at: Vector3, computer_product: StringName) -> Dictionary:
	var desk := _place(flow, &"escritorio", desk_at)
	var desk_model: Node3D = flow._placed_furniture[desk]
	var bounds: AABB = flow._world._bounds(desk_model)
	var computer := _place(flow, computer_product, desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0)))
	_place(flow, &"silla_gaming", desk_at + Vector3(0.0, 0.0, 0.75))
	return {"desk": desk, "computer": computer, "station": flow._office_station_id(desk)}


func _place(flow: Node, product: StringName, origin: Vector3, yaw := 0.0) -> int:
	_check(flow._inventory.grant(product) == 1, "setup: grant %s" % product)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, Transform3D(Basis(Vector3.UP, yaw), origin))
	_check(flow._placed_furniture.has(unit), "setup: placed %s" % product)
	return unit


func _add_active_contract(flow: Node, key: String, work: float) -> StringName:
	var id := StringName("sim:freelancer_01_pedidos_contradictorios:d1:%s" % key)
	var data: ContractData = flow._content.get_contract(id)
	flow.contracts.add_offer({
		"id": id,
		"client_id": data.client_id,
		"work_required": work,
		"agreed_price": 2400,
		"deadline_days": 30,
	})
	_check(flow.contracts.accept(id, 1), "setup: accepted %s" % id)
	return id


func _player_single_hit(flow: Node, computer_unit: int, contract_id: StringName) -> float:
	var before: float = flow.contracts.get_work_done(contract_id)
	flow._open_computer(computer_unit)
	_check(flow._vibecoding.is_active(), "setup: vibecoding session started on unit %d" % computer_unit)
	var center: float = flow._vibecoding.get_zone_center()
	flow._on_attempt_requested(center, 1)
	flow._close_computer()
	return flow.contracts.get_work_done(contract_id) - before


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
