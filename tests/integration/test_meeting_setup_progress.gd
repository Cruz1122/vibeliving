extends SceneTree
## Integration test of the m07 meeting-setup goals through the real session:
## the objective facts, the "meeting ready" check and contract acceptance all
## read one predicate, whatever order the furniture was moved in, and the
## progress is the same after a save and Continue.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_meeting_setup_progress.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYGROUND_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SessionContent := preload("res://game/app/session/session_content.gd")
const FREELANCER_01 := preload("res://game/content/contracts/freelancer/freelancer_01.tres")
const MISSION := &"m07_home_showroom"

var _failures := 0
var _save_path := "user://meeting_setup_progress_%d.save" % OS.get_process_id()
var _offers := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_remove_save()
	var app := await _new_game()
	var flow := app.get_node("SessionFlow")
	_isolate_starting_chairs(flow)
	_check(_chairs(flow) == 0 and not _ready(flow), "a house without chairs is not a meeting room")

	# Chair, chair, table: the table closes the setup, never a chair event.
	var first := _place(flow, &"silla", _beside(flow, -1.0))
	await process_frame
	_check(_chairs(flow) == 0 and not _ready(flow), "a chair with no table counts for nothing yet")
	var second := _place(flow, &"silla", _beside(flow, 1.0))
	var table := _place(flow, &"mesa_reuniones", _table(flow))
	await process_frame
	_check(_chairs(flow) == 2 and _ready(flow), "chair, chair, table is ready")
	_check_acceptance_agrees(flow, "chair, chair, table")
	_check(_progress(flow, &"meeting_chairs") == 2.0 and _progress(flow, &"meeting_ready") == 1.0,
		"the m07 goals complete the first time the setup holds")
	_check(flow._store_furniture(table), "the table goes back to the inventory")
	await process_frame
	_check(_chairs(flow) == 0 and not _ready(flow), "without the table the setup is gone")
	_check(_progress(flow, &"meeting_ready") == 1.0, "a completed goal is not undone")
	_check_acceptance_agrees(flow, "table stored")

	# Table, chair, chair, then a chair taken back and put down again.
	table = _place(flow, &"mesa_reuniones", _table(flow))
	await process_frame
	_check(_chairs(flow) == 2 and _ready(flow), "the same two chairs serve the table again")
	flow._store_furniture(second)
	await process_frame
	_check(_chairs(flow) == 1 and not _ready(flow), "one chair is half of the goal")
	_check_acceptance_agrees(flow, "one chair")
	second = _place(flow, &"silla", _beside(flow, 1.0))
	await process_frame
	_check(_chairs(flow) == 2 and _ready(flow), "store and place again restores it")
	_check_acceptance_agrees(flow, "store and place again")

	# A chair that looks away does not count.
	flow._store_furniture(second)
	second = _place(flow, &"silla", _beside(flow, 1.0, false))
	await process_frame
	_check(_chairs(flow) == 1 and not _ready(flow), "a chair turned away from the table does not count")
	_check(String(flow._meeting_setup(true)["reason"]) == "not_facing", "the setup says the chair is not facing")
	_check_acceptance_agrees(flow, "chair turned away")
	flow._store_furniture(second)
	second = _place(flow, &"silla", _beside(flow, 1.0))
	await process_frame
	_check(_ready(flow), "turning it back makes the setup ready")

	# Save and Continue keep the same progress.
	var before := _chairs(flow)
	flow._store_furniture(second)
	await process_frame
	var saved_chairs := _chairs(flow)
	_check(flow.session.save_service.save_now() == OK, "the run saves with one chair beside the table")
	app.free()
	await process_frame
	app = await _continue_game()
	flow = app.get_node("SessionFlow")
	await process_frame
	_check(before == 2 and saved_chairs == 1 and _chairs(flow) == saved_chairs,
		"Continue reports the same chair count as before saving (%d)" % _chairs(flow))
	_place(flow, &"silla", _beside(flow, 1.0))
	await process_frame
	_check(_chairs(flow) == 2 and _ready(flow), "the second chair completes the setup after Continue")
	app.free()

	# The starting desk and two chairs also make a meeting room.
	app = await _new_game()
	flow = app.get_node("SessionFlow")
	_check(_chairs(flow) == 1 and not _ready(flow), "the starting desk and its chair are one seat")
	var desk := _starting_desk(flow)
	var desk_node: Node3D = flow._placed_furniture[desk]
	_place(flow, &"silla", desk_node.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, 1.0)))
	await process_frame
	_check(_chairs(flow) == 2 and _ready(flow), "the starting desk with two chairs is ready")
	_check_acceptance_agrees(flow, "starting desk and two chairs")
	app.free()

	await create_timer(0.5).timeout
	_remove_save()
	if _failures == 0:
		print("PASS test_meeting_setup_progress")
	else:
		printerr("FAIL test_meeting_setup_progress: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _new_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	app.world_scene = PLAYGROUND_MAP
	app.physical_displays = false
	root.add_child(app)
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	ui.get_node("IntroCinematic").cinematic_finished.emit(&"intro_resignation")
	await process_frame
	return app


func _continue_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	app.world_scene = PLAYGROUND_MAP
	app.physical_displays = false
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"READY", "the save offers Continue")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	return app


## The house starts with a desk and two chairs. The permutations use their own.
func _isolate_starting_chairs(flow: Node) -> void:
	for unit: int in flow._placed_furniture.keys():
		if flow._inventory.item_product(unit) == &"silla":
			flow._store_furniture(unit)


func _starting_desk(flow: Node) -> int:
	for unit: int in flow._placed_furniture:
		if flow._inventory.item_product(unit) == &"escritorio":
			return unit
	return 0


## House-local spot of the new table, away from the starting desk.
func _table(flow: Node) -> Transform3D:
	var house := flow._world.get_node(^"House") as Node3D
	return house.global_transform * Transform3D(Basis.IDENTITY, Vector3(-1.2, 0.115, 1.35))


## A chair on the near side of the table: [param side] picks the left or right
## half, [param facing] turns it towards or away from the table.
func _beside(flow: Node, side: float, facing := true) -> Transform3D:
	var yaw := PI if facing else 0.0
	return _table(flow) * Transform3D(Basis(Vector3.UP, yaw), Vector3(side * 0.7, 0.0, 1.05))


func _place(flow: Node, product: StringName, pose: Transform3D) -> int:
	flow._inventory.grant(product)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, pose)
	_check(flow._placed_furniture.has(unit), "%s is placed" % product)
	return unit


func _chairs(flow: Node) -> int:
	return int(flow.get_mission_manager()._read_fact(&"state:meeting_chairs"))


func _ready(flow: Node) -> bool:
	return flow.get_mission_manager()._read_fact(&"state:meeting_ready") >= 1.0


func _progress(flow: Node, task: StringName) -> float:
	return flow.get_mission_manager()._state.get_task_progress(MISSION, task)


## Accepting an offer that needs a meeting succeeds exactly when the goals say
## the setup is ready.
func _check_acceptance_agrees(flow: Node, label: String) -> void:
	_offers += 1
	var definition: Dictionary = SessionContent.new().offer_definition(FREELANCER_01)
	definition["id"] = StringName("meeting_setup:%s:%d" % [FREELANCER_01.id, _offers])
	_check(flow.contracts.add_offer(definition), "%s: the fixture offer is added" % label)
	var ready := _ready(flow)
	flow._phone.contract_accept_requested.emit(definition["id"])
	var accepted: bool = flow.contracts.get_status(definition["id"]) == ContractsState.STATUS_NEGOTIATION
	_check(accepted == ready, "%s: acceptance (%s) agrees with the goals (%s)" % [label, accepted, ready])


func _remove_save() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
